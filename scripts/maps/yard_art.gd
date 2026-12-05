class_name YardArt
## 斷層貨場's art pass (C14), over the C5 graybox: the graybox keeps every collision box
## (layout walls, containers, the crane, the warehouses), this adds what you see. Nothing
## here moves a wall, a cover box or a route: new pieces are either flat on the floor,
## a few centimetres proud of a wall, overhead out of reach, or dress a graybox body that
## keeps its exact shape. The only new solid pieces are the pipe bridges high over the
## lanes (each with its own collider).
##
## Look: a working container terminal in Counterform Industrial. Board-formed concrete
## retaining walls with a plinth and a steel coping, sheds clad in profiled sheet with
## pilasters and a clerestory band, asphalt lanes with drains, a concrete stacking yard
## with joints and painted bays, ribbed containers with corner castings and locking
## bars, a box-girder gantry crane, trussed warehouse roofs, wooden crates, and the
## foreman's office. Repeated pieces are merged per material (TestamentArt.Batch).

const ASPHALT := Color("#77756F")
const JOINT := Color("#4C4A46")
const PAINT_WHITE := Color("#D9D4C8")
const STAIN := Color("#55534E")
const LAMP := Color("#FFE3B0")
const SKY_LIGHT := Color("#E8EEF0")
const WOOD := Color("#8A6A48")
const WOOD_DARK := Color("#5E4630")
## Cladding colours for the sheds (picked per wall, same on both halves of the map).
const CLAD := [Counterform.GREEN_GREY, Color("#B9B2A4"), Counterform.OXIDE_RUST, Counterform.STEEL, Color("#8E968C")]

static var _labels := 0


static func build(map: FaultYard) -> void:
	_labels = 0
	var root := TestamentArt.group(map, "YardArt")
	var b := TestamentArt.Batch.new()
	_floors(map, b)
	b.flush(root, false)
	_walls(map, b, root)
	b.flush(root)
	_containers(map, b)
	b.flush(root)
	_crane(map, b)
	b.flush(root)
	_warehouses(map, b, root)
	b.flush(root)
	_office(map, b)
	_masts(map, b)
	_bridges(map, b, root)
	b.flush(root)
	_signs(map, root)


# --- Helpers --------------------------------------------------------------------------------

static func _size(n: Node) -> Vector3:
	for c in n.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			return ((c as CollisionShape3D).shape as BoxShape3D).size
	return Vector3.ONE


static func _tagged(map: Node, tag: String) -> Array:
	var out := []
	for n in map.get_children():
		if n is Node3D and n.has_meta("art") and str(n.get_meta("art")) == tag:
			out.append(n)
	return out


## A box at `pos` in the frame `xf`. Chamfered (44 triangles) only where it is big enough
## for the bevel to show; thin trim, rails and paint are plain 12-triangle boxes, and only
## pieces at least 0.3 m thick cast shadows.
static func _ob(b: TestamentArt.Batch, xf: Transform3D, size: Vector3, pos: Vector3, kind: String, color: Color,
		rot := Vector3.ZERO, glow := Color.BLACK, shadow := true, bevel := 0.02) -> void:
	var thin := size[size.min_axis_index()] < 0.3
	var mesh: Mesh = _plain(size) if thin or bevel <= 0.0 else LowPoly.chamfer_box(size, bevel)
	b.add(mesh, xf * LowPoly.at(pos, rot), kind, color, glow, shadow and not thin)


static var _boxes := {}


static func _plain(size: Vector3) -> Mesh:
	if not _boxes.has(size):
		var m := BoxMesh.new()
		m.size = size
		_boxes[size] = m
	return _boxes[size]


## A vertical round pipe from y0 to y1 at `pos` (x/z) in the frame `xf`.
static func _pipe(b: TestamentArt.Batch, xf: Transform3D, pos: Vector3, y0: float, y1: float, r: float, kind: String, color: Color) -> void:
	b.add(LowPoly.prism(6, r, r, y1 - y0), xf * LowPoly.at(Vector3(pos.x, (y0 + y1) / 2.0, pos.z)), kind, color)


static func _label(parent: Node3D, text: String, pos: Vector3, rot_deg: Vector3, height: float, color: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 128
	l.pixel_size = height / 128.0
	l.modulate = color
	l.outline_size = 0
	l.position = pos
	l.rotation_degrees = rot_deg
	l.double_sided = false
	parent.add_child(l)
	_labels += 1


## A stable pick for a spot that is the same for its twin turned half round.
static func _pick(p: Vector3, n: int) -> int:
	return int(absf(p.x) * 3.0 + absf(p.z) * 7.0) % n


# --- Floors ---------------------------------------------------------------------------------

## The ground is asphalt; the stacking yard and the sites are concrete paving with saw-cut
## joints; spawns keep a painted border. Painted bays round the containers, drains along
## the long lanes, oil stains and manhole covers. All of it flat (no new collision).
static func _floors(map: FaultYard, b: TestamentArt.Batch) -> void:
	var zones: Array = []
	for n in _tagged(map, "ground"):
		TestamentArt.dress(n, "asphalt", ASPHALT)
	for tag in ["yard_floor", "site_floor", "spawn_floor"]:
		for n in _tagged(map, tag):
			var s := _size(n)
			var p: Vector3 = n.position
			var r := Rect2(p.x - s.x / 2.0, p.z - s.z / 2.0, s.x, s.z)
			zones.append(r)
			var top := p.y + s.y / 2.0
			var step := 6.0
			match tag:
				"yard_floor":
					TestamentArt.dress(n, "concrete_dark", Counterform.CONCRETE_DARK)
				"site_floor":
					TestamentArt.dress(n, "concrete", Counterform.CONCRETE_MID)
					step = 4.0
				"spawn_floor":
					TestamentArt.dress(n, "concrete", Color("#A8A396"))
					step = 4.0
					# A painted border just inside the edge.
					for e in _ring(r.grow(-0.6), 0.25):
						_ob(b, Transform3D.IDENTITY, Vector3(e.size.x, 0.01, e.size.y), Vector3(e.get_center().x, top + 0.005, e.get_center().y), "paint", Counterform.GREEN_GREY, Vector3.ZERO, Color.BLACK, false, 0.0)
			# Saw-cut joints on a grid that starts at the slab's corner.
			var x := r.position.x + step
			while x < r.end.x - 0.5:
				_ob(b, Transform3D.IDENTITY, Vector3(0.05, 0.01, r.size.y), Vector3(x, top + 0.004, r.get_center().y), "paint", JOINT, Vector3.ZERO, Color.BLACK, false, 0.0)
				x += step
			var z := r.position.y + step
			while z < r.end.y - 0.5:
				_ob(b, Transform3D.IDENTITY, Vector3(r.size.x, 0.01, 0.05), Vector3(r.get_center().x, top + 0.004, z), "paint", JOINT, Vector3.ZERO, Color.BLACK, false, 0.0)
				z += step
	for n in _tagged(map, "lane_line"):
		TestamentArt.dress(n, "paint", Counterform.SULFUR)
	# Painted bays round every container on the ground.
	for n in _tagged(map, "container"):
		var body: Node3D = n
		if body.position.y > 2.0:
			continue
		var yaw := body.rotation_degrees.y
		var long := absf(fposmod(yaw, 180.0)) < 1.0
		var size := Vector2(7.0, 3.4) if long else Vector2(3.4, 7.0)
		var r := Rect2(Vector2(body.position.x, body.position.z) - size / 2.0, size)
		var y := _floor_top(zones, Vector3(r.position.x - 0.2, 0, r.position.y - 0.2)) + 0.006
		for e in _ring(r, 0.12):
			_ob(b, Transform3D.IDENTITY, Vector3(e.size.x, 0.01, e.size.y), Vector3(e.get_center().x, y, e.get_center().y), "paint", PAINT_WHITE, Vector3.ZERO, Color.BLACK, false, 0.0)
	# Drains down the long lanes, along one side (and its twin).
	var drains := [
		[Vector3(-59.6, 0, 19), Vector3(-59.6, 0, 55)],    # A long
		[Vector3(-58, 0, 55.6), Vector3(-17, 0, 55.6)],    # spawn -> west lane
		[Vector3(17, 0, 51.6), Vector3(55, 0, 51.6)],      # the east tunnel
		[Vector3(55.6, 0, 19), Vector3(55.6, 0, 51)],      # B tunnel
	]
	for d in drains:
		for pair in [[d[0], d[1]], [Layout.turn(d[0]), Layout.turn(d[1])]]:
			_drain(b, zones, pair[0], pair[1])
	# Oil stains and manholes on open floor, from a fixed seed (both halves alike).
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var layout := map.layout
	var placed := 0
	var tries := 0
	while placed < 26 and tries < 400:
		tries += 1
		var p := Vector3(rng.randf_range(-88, 88), 0, rng.randf_range(4, 58))
		var g := layout.cell_of(p)
		if not layout.walkable(g.x, g.y) or layout.at(g.x, g.y) in ["a", "b", "s"]:
			continue
		var big := rng.randf() < 0.2
		for q in [p, Layout.turn(p)]:
			var y := _floor_top(zones, q) + 0.007
			if big:
				# A manhole: a ring frame and a cover.
				b.add(LowPoly.prism(12, 0.42, 0.42, 0.012), LowPoly.at(Vector3(q.x, y, q.z)), "paint", Counterform.GRAPHITE, Color.BLACK, false)
				b.add(LowPoly.prism(12, 0.36, 0.36, 0.016), LowPoly.at(Vector3(q.x, y + 0.002, q.z)), "grating", Counterform.STEEL, Color.BLACK, false)
			else:
				# A drip trail: three overlapping ellipses of falling size.
				var rr := rng.randf_range(0.35, 0.8)
				var heading := rng.randf() * TAU
				for k in 3:
					var off := Vector3(cos(heading), 0, sin(heading)) * rr * 0.9 * k
					var r2 := rr * (1.0 - 0.28 * k)
					b.add(LowPoly.prism(10, r2, r2, 0.008), LowPoly.at(Vector3(q.x, y + 0.001 * k, q.z) + off, Vector3(0, rng.randf() * 360.0, 0), Vector3(1, 1, rng.randf_range(0.45, 0.8))),
						"asphalt", STAIN, Color.BLACK, false)
		placed += 1


## The four edge strips of a rectangle, `w` wide, inside it.
static func _ring(r: Rect2, w: float) -> Array:
	return [
		Rect2(r.position.x, r.position.y, r.size.x, w),
		Rect2(r.position.x, r.end.y - w, r.size.x, w),
		Rect2(r.position.x, r.position.y + w, w, r.size.y - w * 2.0),
		Rect2(r.end.x - w, r.position.y + w, w, r.size.y - w * 2.0),
	]


static func _floor_top(zones: Array, p: Vector3) -> float:
	for r in zones:
		if (r as Rect2).has_point(Vector2(p.x, p.z)):
			return 0.03
	return 0.0


static func _drain(b: TestamentArt.Batch, zones: Array, a: Vector3, c: Vector3) -> void:
	var mid := (a + c) / 2.0
	var along_x := absf(c.x - a.x) > absf(c.z - a.z)
	var length := absf(c.x - a.x) if along_x else absf(c.z - a.z)
	var y := _floor_top(zones, mid) + 0.006
	var size := Vector3(length, 0.012, 0.42) if along_x else Vector3(0.42, 0.012, length)
	_ob(b, Transform3D.IDENTITY, size, Vector3(mid.x, y, mid.z), "paint", Counterform.GRAPHITE_DEEP, Vector3.ZERO, Color.BLACK, false, 0.0)
	var inner := Vector3(length - 0.1, 0.014, 0.3) if along_x else Vector3(0.3, 0.014, length - 0.1)
	_ob(b, Transform3D.IDENTITY, inner, Vector3(mid.x, y + 0.002, mid.z), "grating", Counterform.STEEL, Vector3.ZERO, Color.BLACK, false, 0.0)


# --- Walls ----------------------------------------------------------------------------------

## Every face of the rock that looks onto open floor gets a facade: a concrete plinth and a
## steel coping on all of them, then one of two treatments per wall block, the same on its
## twin: retaining concrete (a string course, wall lamps, downpipes) or a clad shed
## (profiled sheet over the plinth, steel pilasters, a clerestory window band, a painted
## bay number). Big blocks also get rooftop plant against the sky.
static func _walls(map: FaultYard, b: TestamentArt.Batch, root: Node3D) -> void:
	var layout := map.layout
	var bay := 1
	for n in _tagged(map, "wall"):
		var body: Node3D = n
		var s := _size(body)
		var p := body.position
		var bottom := p.y - s.y / 2.0
		var top := p.y + s.y / 2.0
		var style := 1 if _pick(p, 2) == 1 else 0   # 0 retaining concrete, 1 a clad shed
		var wall_tone := Counterform.BONE_CONCRETE if _pick(p + Vector3(1, 0, 0), 2) == 0 else Counterform.CONCRETE_MID
		TestamentArt.dress(body, "concrete", wall_tone)
		if bottom > 0.1:
			continue   # a window lintel: the wall round it carries the facade
		var tall := s.y >= 8.0
		var first_face := []
		for side in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			var nrm: Vector3 = side
			var t := Vector3.UP.cross(nrm)
			var half_n := absf(nrm.x) * s.x / 2.0 + absf(nrm.z) * s.z / 2.0
			var half_t := absf(t.x) * s.x / 2.0 + absf(t.z) * s.z / 2.0
			var face := Vector3(p.x, 0, p.z) + nrm * half_n
			# Which metres of this face look onto open floor?
			var runs := []
			var start := -1.0
			var k := 0.0
			while k < half_t * 2.0:
				var q := face - t * half_t + t * (k + 0.5) + nrm * 1.0
				var g := layout.cell_of(q)
				var open := layout.inside(g.x, g.y) and not layout.solid(g.x, g.y)
				if open and start < 0.0:
					start = k
				if not open and start >= 0.0:
					runs.append([start, k])
					start = -1.0
				k += 1.0
			if start >= 0.0:
				runs.append([start, half_t * 2.0])
			for run in runs:
				var a: float = run[0]
				var c: float = run[1]
				if c - a < 1.5:
					continue
				var origin := face - t * half_t + t * ((a + c) / 2.0)
				var xf := Transform3D(Basis(t, Vector3.UP, nrm), origin)
				var length: float = c - a
				_facade(b, xf, length, top, style if tall else 0, tall, p)
				if first_face.is_empty():
					first_face = [xf, length]
				if tall and style == 1 and length >= 12.0 and _labels < 30:
					_label(root, "%02d" % bay, xf * Vector3(-length / 2.0 + 2.2, 4.6, 0.1), Vector3(0, rad_to_deg(atan2(nrm.x, nrm.z)), 0), 1.5, Color(Counterform.DUST_WHITE, 0.85))
					bay += 1
		if tall and s.x >= 8.0 and s.z >= 8.0 and not first_face.is_empty() and _pick(p, 2) == 0:
			_rooftop(b, first_face[0], first_face[1], top, p)


static func _facade(b: TestamentArt.Batch, xf: Transform3D, length: float, top: float, style: int, tall: bool, seed_at: Vector3) -> void:
	var dark := Counterform.CONCRETE_DARK
	_ob(b, xf, Vector3(length, 0.55, 0.14), Vector3(0, 0.275, 0.02), "concrete_dark", dark, Vector3.ZERO, Color.BLACK, false)
	if not tall:
		_ob(b, xf, Vector3(length, 0.12, 0.2), Vector3(0, top - 0.06, 0.04), "paint", Counterform.GRAPHITE, Vector3.ZERO, Color.BLACK, false)
		return
	_ob(b, xf, Vector3(length, 0.34, 0.32), Vector3(0, top - 0.17, 0.08), "paint", Counterform.GRAPHITE)
	if style == 1:
		var clad: Color = CLAD[_pick(seed_at + Vector3(0, 0, 3), CLAD.size())]
		var y0 := 2.7
		var y1 := top - 0.34
		_ob(b, xf, Vector3(length, y1 - y0, 0.1), Vector3(0, (y0 + y1) / 2.0, 0.03), "corrugated", clad, Vector3.ZERO, Color.BLACK, false, 0.01)
		_ob(b, xf, Vector3(length, 0.1, 0.16), Vector3(0, y0, 0.05), "paint", Counterform.GRAPHITE, Vector3.ZERO, Color.BLACK, false)
		var x := -length / 2.0 + 0.3
		while x <= length / 2.0 - 0.2:
			_ob(b, xf, Vector3(0.32, y1 - 0.55, 0.16), Vector3(x, (0.55 + y1) / 2.0, 0.07), "paint", Counterform.GRAPHITE, Vector3.ZERO, Color.BLACK, false)
			x += 6.0
		if length >= 10.0:
			var w := length - 4.0
			_ob(b, xf, Vector3(w, 1.0, 0.06), Vector3(0, 6.6, 0.08), "lens", Color("#2B3236"), Vector3.ZERO, Color.BLACK, false, 0.0)
			_ob(b, xf, Vector3(w + 0.2, 0.1, 0.18), Vector3(0, 6.05, 0.09), "paint", Counterform.GRAPHITE, Vector3.ZERO, Color.BLACK, false)
			_ob(b, xf, Vector3(w + 0.2, 0.1, 0.18), Vector3(0, 7.15, 0.09), "paint", Counterform.GRAPHITE, Vector3.ZERO, Color.BLACK, false)
			var m := -w / 2.0
			while m <= w / 2.0 + 0.01:
				_ob(b, xf, Vector3(0.08, 1.0, 0.14), Vector3(m, 6.6, 0.09), "paint", Counterform.GRAPHITE, Vector3.ZERO, Color.BLACK, false)
				m += 1.5
		# A downpipe at one end.
		_pipe(b, xf, Vector3(length / 2.0 - 0.5, 0, 0.2), 0.3, y1, 0.08, "paint", Counterform.GRAPHITE)
	else:
		# Retaining concrete: a string course, lamps every 12 m, downpipes at the ends.
		_ob(b, xf, Vector3(length, 0.2, 0.1), Vector3(0, 3.1, 0.02), "concrete_dark", dark, Vector3.ZERO, Color.BLACK, false)
		var x := -length / 2.0 + 6.0
		while x <= length / 2.0 - 3.0:
			_ob(b, xf, Vector3(0.1, 0.1, 0.45), Vector3(x, 4.5, 0.22), "paint", Counterform.GRAPHITE, Vector3.ZERO, Color.BLACK, false)
			_ob(b, xf, Vector3(0.55, 0.22, 0.36), Vector3(x, 4.42, 0.5), "paint", Counterform.GRAPHITE, Vector3.ZERO, Color.BLACK, false)
			_ob(b, xf, Vector3(0.46, 0.03, 0.28), Vector3(x, 4.3, 0.5), "paint", LAMP, Vector3.ZERO, LAMP, false, 0.0)
			x += 12.0
		if length >= 8.0:
			_pipe(b, xf, Vector3(-length / 2.0 + 0.6, 0, 0.18), 0.3, top - 0.4, 0.09, "paint", Counterform.STEEL)
		# A run of cable trays / pipes high up on longer walls.
		if length >= 14.0:
			_ob(b, xf, Vector3(length - 1.0, 0.12, 0.3), Vector3(0, 6.2, 0.15), "paint", Counterform.STEEL, Vector3.ZERO, Color.BLACK, false)
			var pipe := LowPoly.prism(8, 0.1, 0.1, length - 1.0)
			b.add(pipe, xf * LowPoly.at(Vector3(0, 6.45, 0.2), Vector3(0, 0, 90)), "paint", Counterform.GREEN_GREY)


## Plant on a roof, near the face it is seen from: ducts and boxes, a tank, vents.
static func _rooftop(b: TestamentArt.Batch, xf: Transform3D, length: float, top: float, seed_at: Vector3) -> void:
	var pick := _pick(seed_at + Vector3(0, 0, 5), 3)
	match pick:
		0:
			for i in 2:
				var x := -length / 4.0 + i * length / 2.0
				_ob(b, xf, Vector3(2.6, 1.6, 2.0), Vector3(x, top + 0.8, -2.6), "paint", Color("#9A9C96"))
				_ob(b, xf, Vector3(1.6, 0.25, 1.2), Vector3(x, top + 1.72, -2.6), "paint", Counterform.GRAPHITE)
			_ob(b, xf, Vector3(minf(length - 2.0, 14.0), 0.6, 0.6), Vector3(0, top + 0.5, -4.6), "paint", Counterform.STEEL)
		1:
			var at := Vector3(0, 0, -4.0)
			for lx in [-1.2, 1.2]:
				for lz in [-1.2, 1.2]:
					_ob(b, xf, Vector3(0.18, 3.0, 0.18), at + Vector3(lx, top + 1.5, lz), "paint", Counterform.GRAPHITE)
			b.add(LowPoly.prism(12, 1.9, 1.9, 3.4), xf * LowPoly.at(at + Vector3(0, top + 4.7, 0)), "oxide", Counterform.OXIDE_RUST)
			b.add(LowPoly.prism(12, 1.9, 0.3, 0.8), xf * LowPoly.at(at + Vector3(0, top + 6.8, 0)), "paint", Counterform.GRAPHITE)
		2:
			for i in 3:
				var x := -length / 3.0 + i * length / 3.0
				b.add(LowPoly.prism(8, 0.25, 0.25, 2.4), xf * LowPoly.at(Vector3(x, top + 1.2, -1.5)), "bare", Counterform.BARE_STEEL)
				b.add(LowPoly.prism(8, 0.4, 0.4, 0.2), xf * LowPoly.at(Vector3(x, top + 2.5, -1.5)), "paint", Counterform.GRAPHITE)
			# A lattice mast with a red light on top.
			_ob(b, xf, Vector3(0.3, 9.0, 0.3), Vector3(length / 2.0 - 2.0, top + 4.5, -2.0), "paint", Counterform.GRAPHITE)
			_ob(b, xf, Vector3(0.3, 0.3, 0.3), Vector3(length / 2.0 - 2.0, top + 9.1, -2.0), "paint", Color("#B83A2C"), Vector3.ZERO, Color("#FF4030"))


# --- Containers ---------------------------------------------------------------------------

## Ribbed sheet bodies (the graybox box, re-skinned), corner posts and castings, rails, and
## a door end with locking bars. The old rib meshes go.
static func _containers(map: FaultYard, b: TestamentArt.Batch) -> void:
	for n in _tagged(map, "container"):
		var body: Node3D = n
		var tint: Color = body.get_meta("tint", Counterform.GREEN_GREY)
		var first := true
		for c in body.get_children():
			if c is MeshInstance3D:
				if first:
					(c as MeshInstance3D).material_override = TestamentArt.mat("corrugated", tint)
					first = false
				else:
					body.remove_child(c)
					c.free()
		var xf := body.transform
		var frame := tint.darkened(0.3)
		for x in [-2.93, 2.93]:
			for z in [-1.13, 1.13]:
				_ob(b, xf, Vector3(0.16, 2.6, 0.16), Vector3(x, 0, z), "paint", frame)
				for y in [-1.22, 1.22]:
					_ob(b, xf, Vector3(0.2, 0.16, 0.2), Vector3(x, y, z), "paint", Counterform.GRAPHITE_DEEP, Vector3.ZERO, Color.BLACK, false)
		for y in [-1.2, 1.2]:
			for z in [-1.15, 1.15]:
				_ob(b, xf, Vector3(5.7, 0.18, 0.12), Vector3(0, y, z), "paint", frame, Vector3.ZERO, Color.BLACK, false)
			for x in [-2.95, 2.95]:
				_ob(b, xf, Vector3(0.12, 0.18, 2.1), Vector3(x, y, 0), "paint", frame, Vector3.ZERO, Color.BLACK, false)
		# The door end: a centre seam, four locking bars with handles, hinge blocks.
		_ob(b, xf, Vector3(0.05, 2.25, 0.05), Vector3(3.01, 0, 0), "paint", Counterform.GRAPHITE_DEEP, Vector3.ZERO, Color.BLACK, false)
		for z in [-0.85, -0.32, 0.32, 0.85]:
			b.add(LowPoly.prism(6, 0.035, 0.035, 2.3), xf * LowPoly.at(Vector3(3.05, 0, z)), "bare", Counterform.BARE_STEEL, Color.BLACK, false)
			_ob(b, xf, Vector3(0.06, 0.05, 0.22), Vector3(3.08, -0.15, z + 0.1 * signf(z)), "paint", Counterform.GRAPHITE, Vector3.ZERO, Color.BLACK, false)
			for y in [-1.0, 1.0]:
				_ob(b, xf, Vector3(0.05, 0.08, 0.1), Vector3(3.04, y, z), "paint", Counterform.GRAPHITE, Vector3.ZERO, Color.BLACK, false)


# --- The crane ------------------------------------------------------------------------------

## A box-girder gantry crane: the legs stay the graybox boxes (now welded box sections with
## stiffener bands), portal girders and bracing high up, a machinery house on top, a cab,
## a trussed boom with a trolley, and a spreader over the hanging container. The base gets
## hazard edges where it drops off.
static func _crane(map: FaultYard, b: TestamentArt.Batch) -> void:
	var orange := Counterform.OXIDE_ORANGE
	for n in _tagged(map, "crane_leg"):
		var leg: Node3D = n
		TestamentArt.dress(leg, "paint", orange)
		var y := 3.2
		while y < 20.0:
			_ob(b, Transform3D.IDENTITY, Vector3(0.78, 0.12, 0.78), leg.position + Vector3(0, y - leg.position.y, 0), "paint", orange.darkened(0.15), Vector3.ZERO, Color.BLACK, false)
			y += 3.0
		_ob(b, Transform3D.IDENTITY, Vector3(1.2, 0.2, 1.2), Vector3(leg.position.x, 2.3, leg.position.z), "paint", Counterform.GRAPHITE)
	# Portal girders between the legs at the top and at 12 m, X bracing on the sides.
	for h in [12.5, 19.6]:
		for z in [-3.4, 3.4]:
			_ob(b, Transform3D.IDENTITY, Vector3(6.1, 0.7, 0.5), Vector3(0, h, z), "paint", orange)
		for x in [-3.4, 3.4]:
			_ob(b, Transform3D.IDENTITY, Vector3(0.5, 0.7, 6.1), Vector3(x, h, 0), "paint", orange)
	var diag := rad_to_deg(atan2(6.8, 7.1))
	for x in [-3.4, 3.4]:
		for sgn in [1.0, -1.0]:
			_ob(b, Transform3D.IDENTITY, Vector3(0.22, 9.8, 0.22), Vector3(x, 16.0, 0), "paint", orange.darkened(0.1), Vector3(diag * sgn, 0, 0))
	for z in [-3.4, 3.4]:
		for sgn in [1.0, -1.0]:
			_ob(b, Transform3D.IDENTITY, Vector3(0.22, 9.8, 0.22), Vector3(0, 16.0, z), "paint", orange.darkened(0.1), Vector3(0, 0, diag * sgn))
	for n in _tagged(map, "crane_top"):
		TestamentArt.dress(n, "paint", Counterform.GRAPHITE)
	# Machinery house, railings and a beacon on top; the cab hanging under one corner.
	_ob(b, Transform3D.IDENTITY, Vector3(6.0, 2.8, 4.4), Vector3(-0.8, 23.0, 1.6), "corrugated", Counterform.DUST_WHITE)
	_ob(b, Transform3D.IDENTITY, Vector3(6.3, 0.2, 4.7), Vector3(-0.8, 24.5, 1.6), "paint", Counterform.GRAPHITE)
	for e in [[Vector3(9, 0.06, 0.06), Vector3(0, 22.7, 4.45)], [Vector3(9, 0.06, 0.06), Vector3(0, 22.7, -4.45)],
			[Vector3(0.06, 0.06, 9), Vector3(4.45, 22.7, 0)], [Vector3(0.06, 0.06, 9), Vector3(-4.45, 22.7, 0)]]:
		_ob(b, Transform3D.IDENTITY, e[0], e[1], "paint", Counterform.SULFUR, Vector3.ZERO, Color.BLACK, false, 0.0)
	_ob(b, Transform3D.IDENTITY, Vector3(0.3, 0.3, 0.3), Vector3(-3.5, 24.8, 3.5), "paint", Color("#B83A2C"), Vector3.ZERO, Color("#FF4030"), false)
	_ob(b, Transform3D.IDENTITY, Vector3(2.4, 2.2, 2.4), Vector3(3.6, 18.6, -3.0), "paint", Counterform.DUST_WHITE)
	_ob(b, Transform3D.IDENTITY, Vector3(2.0, 1.0, 0.06), Vector3(3.6, 18.9, -4.22), "lens", Color("#2B3236"), Vector3.ZERO, Color.BLACK, false, 0.0)
	_ob(b, Transform3D.IDENTITY, Vector3(0.06, 1.0, 2.0), Vector3(4.82, 18.9, -3.0), "lens", Color("#2B3236"), Vector3.ZERO, Color.BLACK, false, 0.0)
	# The boom: a four-chord truss in place of the graybox bar.
	for n in _tagged(map, "boom"):
		var boom: MeshInstance3D = n
		boom.visible = false
		var xf := boom.transform
		for y in [-0.7, 0.7]:
			for z in [-0.9, 0.9]:
				_ob(b, xf, Vector3(70.0, 0.24, 0.24), Vector3(0, y, z), "paint", orange)
		var x := -35.0
		var flip := 1.0
		var ang := rad_to_deg(atan2(1.4, 2.5))
		while x < 35.0:
			for z in [-0.9, 0.9]:
				_ob(b, xf, Vector3(2.9, 0.12, 0.12), Vector3(x + 1.25, 0, z), "paint", orange.darkened(0.1), Vector3(0, 0, ang * flip), Color.BLACK, false)
			_ob(b, xf, Vector3(0.12, 0.12, 1.8), Vector3(x, -0.7, 0), "paint", orange.darkened(0.1), Vector3.ZERO, Color.BLACK, false)
			_ob(b, xf, Vector3(0.12, 0.12, 1.8), Vector3(x, 0.7, 0), "paint", orange.darkened(0.1), Vector3.ZERO, Color.BLACK, false)
			x += 2.5
			flip = -flip
		# Counterweight at the short end, a trolley over the hook.
		_ob(b, xf, Vector3(4.0, 2.6, 2.6), Vector3(-33.0, -1.6, 0), "concrete_dark", Counterform.CONCRETE_DARK)
	for n in _tagged(map, "cable"):
		TestamentArt.dress(n, "paint", Counterform.GRAPHITE_DEEP)
	_ob(b, Transform3D.IDENTITY, Vector3(2.6, 1.0, 2.4), Vector3(30, 21.3, -12), "paint", Counterform.GRAPHITE, Vector3(0, 24, 0))
	_ob(b, Transform3D.IDENTITY, Vector3(6.2, 0.35, 2.5), Vector3(30, 10.2, -12), "paint", Counterform.SULFUR.darkened(0.2), Vector3(0, 30, 0))
	_ob(b, Transform3D.IDENTITY, Vector3(1.0, 0.6, 0.8), Vector3(30, 10.7, -12), "paint", Counterform.GRAPHITE, Vector3(0, 30, 0))
	# The base: hazard bands round the top edge, darker concrete.
	for n in _tagged(map, "crane_base"):
		TestamentArt.dress(n, "concrete_dark", Counterform.CONCRETE_DARK)
	for side in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var nrm: Vector3 = side
		var t := Vector3.UP.cross(nrm)
		var xf := Transform3D(Basis(t, Vector3.UP, nrm), nrm * 4.0)
		var i := 0
		var x := -3.7
		while x < 3.8:
			_ob(b, xf, Vector3(0.5, 0.28, 0.04), Vector3(x + 0.25, 2.04, 0.01), "paint", Counterform.SULFUR if i % 2 == 0 else Counterform.GRAPHITE_DEEP, Vector3.ZERO, Color.BLACK, false, 0.0)
			x += 0.5
			i += 1


# --- Warehouses -----------------------------------------------------------------------------

## Profiled-deck roofs on steel trusses, skylights, high-bay lamps, an eave beam on the
## columns, a grating gantry on hanger rods, wooden crates and the site letter on the floor.
static func _warehouses(map: FaultYard, b: TestamentArt.Batch, root: Node3D) -> void:
	for n in _tagged(map, "roof"):
		TestamentArt.dress(n, "corrugated", Counterform.STEEL)
	for n in _tagged(map, "column"):
		var col: Node3D = n
		TestamentArt.dress(col, "paint", Counterform.GRAPHITE)
		_ob(b, Transform3D.IDENTITY, Vector3(1.0, 0.06, 1.0), Vector3(col.position.x, 0.03, col.position.z), "paint", Counterform.GRAPHITE_DEEP)
	for n in _tagged(map, "gantry"):
		TestamentArt.dress(n, "grating", Counterform.STEEL)
	for flip in [false, true]:
		var t := func(p: Vector3) -> Vector3: return Layout.turn(p) if flip else p
		var yaw := 180.0 if flip else 0.0
		var xf := Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(yaw), 0)), Vector3.ZERO)
		# Trusses across the span, every 6 m.
		var z := -18.0
		while z <= 18.0:
			_ob(b, xf, Vector3(18.0, 0.16, 0.16), Vector3(-75.0, 6.32, z), "paint", Counterform.GRAPHITE)
			_ob(b, xf, Vector3(18.0, 0.16, 0.16), Vector3(-75.0, 6.9, z), "paint", Counterform.GRAPHITE)
			var x := -84.0
			var f := 1.0
			while x < -66.5:
				_ob(b, xf, Vector3(0.08, 0.58, 0.08), Vector3(x + 0.75, 6.61, z), "paint", Counterform.GRAPHITE, Vector3.ZERO, Color.BLACK, false)
				_ob(b, xf, Vector3(0.07, 0.95, 0.07), Vector3(x + 0.375 + 0.75, 6.61, z), "paint", Counterform.GRAPHITE, Vector3(0, 0, 52.0 * f), Color.BLACK, false)
				x += 1.5
				f = -f
			z += 6.0
		# Eave beam over the columns, purlins, skylights.
		_ob(b, xf, Vector3(0.45, 0.6, 40.0), Vector3(-66.3, 6.7, 0), "paint", Counterform.GRAPHITE)
		for px in [-81.0, -78.0, -72.0, -69.0]:
			_ob(b, xf, Vector3(0.12, 0.18, 40.0), Vector3(px, 6.9, 0), "paint", Counterform.STEEL, Vector3.ZERO, Color.BLACK, false)
		for sz in [-15.0, -3.0, 9.0]:
			_ob(b, xf, Vector3(2.0, 0.03, 4.0), Vector3(-75.0, 6.985, sz + 1.5), "paint", SKY_LIGHT, Vector3.ZERO, SKY_LIGHT * 0.9, false, 0.0)
		# High-bay lamps hanging under the trusses, two real lights.
		for lz in [-12.0, -3.0, 6.0, 15.0]:
			var at := Vector3(-73.5, 0, lz)
			_ob(b, xf, Vector3(0.03, 0.6, 0.03), at + Vector3(0, 6.0, 0), "paint", Counterform.GRAPHITE_DEEP, Vector3.ZERO, Color.BLACK, false)
			b.add(LowPoly.prism(10, 0.45, 0.16, 0.4), xf * LowPoly.at(at + Vector3(0, 5.55, 0)), "paint", Counterform.GRAPHITE, Color.BLACK, false)
			b.add(LowPoly.prism(10, 0.4, 0.4, 0.02), xf * LowPoly.at(at + Vector3(0, 5.34, 0)), "paint", LAMP, LAMP, false)
		for lz in [-8.0, 8.0]:
			var light := OmniLight3D.new()
			light.position = t.call(Vector3(-74.0, 5.0, lz))
			light.light_color = LAMP
			light.light_energy = 0.7
			light.omni_range = 16.0
			root.add_child(light)
		# Hanger rods from the roof to the gantry's open edge, and its edge channel.
		var hz := -16.0
		while hz <= 16.0:
			b.add(LowPoly.prism(6, 0.04, 0.04, 3.6), xf * LowPoly.at(Vector3(-81.05, 5.2, hz)), "bare", Counterform.BARE_STEEL, Color.BLACK, false)
			hz += 6.0
		_ob(b, xf, Vector3(0.06, 0.32, 36.0), Vector3(-80.97, 3.24, 0), "paint", Counterform.SULFUR.darkened(0.25), Vector3.ZERO, Color.BLACK, false)
		# The site's letter painted on the floor.
		_label(root, "B" if flip else "A", t.call(Vector3(-56.0, 0.045, 0)), Vector3(-90, yaw + 90.0, 0), 7.0, Color(Counterform.OXIDE_ORANGE, 0.75))
	# Wooden crates and the crate steps up to the gantry.
	for n in _tagged(map, "crate"):
		var crate: Node3D = n
		TestamentArt.hide_mesh(crate)
		_crate(b, crate.transform, _size(crate))
	for n in _tagged(map, "step"):
		var step: Node3D = n
		TestamentArt.hide_mesh(step)
		var s := _size(step)
		var tiers := int(round(s.y / 1.15))
		for k in tiers:
			var xf := step.transform * Transform3D(Basis(), Vector3(0, -s.y / 2.0 + 0.575 + k * 1.15, 0))
			_crate(b, xf, Vector3(s.x, 1.15, s.z))


## A wooden crate filling `size` (centred at the frame's origin): boarded faces and a
## frame of battens on every edge.
static func _crate(b: TestamentArt.Batch, xf: Transform3D, size: Vector3) -> void:
	_ob(b, xf, size - Vector3(0.06, 0.06, 0.06), Vector3.ZERO, "wood", WOOD)
	var h := size / 2.0
	var bt := 0.12
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_ob(b, xf, Vector3(bt, size.y, bt), Vector3(sx * (h.x - bt / 2.0), 0, sz * (h.z - bt / 2.0)), "wood", WOOD_DARK, Vector3.ZERO, Color.BLACK, false, 0.01)
	for sy in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_ob(b, xf, Vector3(size.x, bt, bt), Vector3(0, sy * (h.y - bt / 2.0), sz * (h.z - bt / 2.0)), "wood", WOOD_DARK, Vector3.ZERO, Color.BLACK, false, 0.01)
		for sx in [-1.0, 1.0]:
			_ob(b, xf, Vector3(bt, bt, size.z), Vector3(sx * (h.x - bt / 2.0), sy * (h.y - bt / 2.0), 0), "wood", WOOD_DARK, Vector3.ZERO, Color.BLACK, false, 0.01)
	# A diagonal brace on the two long faces.
	var ang := rad_to_deg(atan2(size.y - bt * 2.0, size.x - bt * 2.0))
	for sz in [-1.0, 1.0]:
		var ln := Vector2(size.x - bt * 2.0, size.y - bt * 2.0).length()
		_ob(b, xf, Vector3(ln, 0.1, 0.04), Vector3(0, 0, sz * (h.z + 0.005)), "wood", WOOD_DARK, Vector3(0, 0, ang), Color.BLACK, false, 0.0)


# --- The office, masts, bridges, signs --------------------------------------------------------

static func _office(map: FaultYard, b: TestamentArt.Batch) -> void:
	for n in _tagged(map, "office_ceiling"):
		var c: Node3D = n
		TestamentArt.dress(c, "concrete", Counterform.BONE_CONCRETE)
		var s := _size(c)
		var bottom := c.position.y - s.y / 2.0
		for dx in [-3.0, 3.0]:
			for dz in [-2.5, 2.5]:
				_ob(b, Transform3D.IDENTITY, Vector3(1.3, 0.08, 0.32), c.position + Vector3(dx, -s.y / 2.0 - 0.04, dz), "paint", Counterform.DUST_WHITE, Vector3.ZERO, LAMP * 0.8, false)
		_ob(b, Transform3D.IDENTITY, Vector3(s.x - 0.2, 0.06, 0.3), Vector3(c.position.x, bottom - 0.03, c.position.z), "paint", Counterform.GRAPHITE, Vector3.ZERO, Color.BLACK, false)
	for n in _tagged(map, "desk"):
		var d: Node3D = n
		TestamentArt.dress(d, "paint", Counterform.GREEN_GREY)
		var xf := d.transform
		_ob(b, xf, Vector3(4.0, 0.05, 1.6), Vector3(0, 0.505, 0), "wood", WOOD_DARK, Vector3.ZERO, Color.BLACK, false, 0.01)
		_ob(b, xf, Vector3(0.62, 0.4, 0.05), Vector3(-0.9, 0.85, -0.2), "paint", Counterform.GRAPHITE_DEEP)
		_ob(b, xf, Vector3(0.56, 0.34, 0.01), Vector3(-0.9, 0.85, -0.17), "lens", Color("#24363A"), Vector3.ZERO, Color("#1E3A3A"), false, 0.0)
		_ob(b, xf, Vector3(0.08, 0.15, 0.08), Vector3(-0.9, 0.6, -0.22), "paint", Counterform.GRAPHITE_DEEP, Vector3.ZERO, Color.BLACK, false)
		_ob(b, xf, Vector3(0.45, 0.02, 0.15), Vector3(-0.9, 0.54, 0.2), "polymer", Counterform.GRAPHITE, Vector3.ZERO, Color.BLACK, false)
		for k in 3:
			_ob(b, xf, Vector3(0.3, 0.006 + k * 0.004, 0.21), Vector3(0.6 + k * 0.35, 0.535, 0.1 * k), "paint", Counterform.DUST_WHITE, Vector3(0, 8.0 * k, 0), Color.BLACK, false, 0.0)
	for n in _tagged(map, "cabinet"):
		var c: Node3D = n
		TestamentArt.dress(c, "paint", Counterform.STEEL)
		var xf := c.transform
		for k in 4:
			var y := -0.82 + k * 0.55
			for sz in [-1.0, 1.0]:
				_ob(b, xf, Vector3(1.1, 0.02, 0.02), Vector3(0, y + 0.27, sz * 0.605), "paint", Counterform.GRAPHITE_DEEP, Vector3.ZERO, Color.BLACK, false, 0.0)
				_ob(b, xf, Vector3(0.24, 0.04, 0.03), Vector3(0, y, sz * 0.61), "bare", Counterform.BARE_STEEL, Vector3.ZERO, Color.BLACK, false, 0.0)


static func _masts(map: FaultYard, b: TestamentArt.Batch) -> void:
	for n in _tagged(map, "mast"):
		TestamentArt.dress(n, "paint", Counterform.GRAPHITE)
	for n in _tagged(map, "mast_head"):
		var h: Node3D = n
		TestamentArt.dress(h, "paint", Counterform.GRAPHITE)
		for sz in [-1.0, 1.0]:
			for k in 3:
				_ob(b, h.transform, Vector3(0.62, 0.62, 0.04), Vector3(-0.75 + k * 0.75, 0, sz * 0.31), "paint", LAMP, Vector3.ZERO, LAMP * 1.2, false, 0.0)


## Pipe bridges high over the long lanes (9 m walls; the bridge sits at 8.2 m, so it
## frames the lane without blocking any line on the ground). Each has its own collider.
static func _bridges(map: FaultYard, b: TestamentArt.Batch, root: Node3D) -> void:
	var layout := map.layout
	var spans := [
		[Vector3(-60.0, 0, 36.0), Vector3(-52.0, 0, 36.0)],     # across A long
		[Vector3(26.0, 0, 46.0), Vector3(26.0, 0, 52.0)],       # across the east tunnel
		[Vector3(50.0, 0, 30.0), Vector3(56.0, 0, 30.0)],       # across B tunnel
	]
	for s in spans:
		for pair in [[s[0], s[1]], [Layout.turn(s[0]), Layout.turn(s[1])]]:
			var a: Vector3 = pair[0]
			var c: Vector3 = pair[1]
			var d := (c - a).normalized()
			# Both ends must land on rock.
			var ga := layout.cell_of(a - d * 1.0)
			var gc := layout.cell_of(c + d * 1.0)
			if not (layout.solid(ga.x, ga.y) and layout.solid(gc.x, gc.y)):
				continue
			var length := a.distance_to(c) + 1.0
			var mid := (a + c) / 2.0
			var along_x := absf(d.x) > 0.5
			var size := Vector3(length, 0.5, 1.6) if along_x else Vector3(1.6, 0.5, length)
			var body := Geo.block(root, size, mid + Vector3(0, 8.2, 0), Counterform.GRAPHITE, Vector3.ZERO, {"bevel": 0.03})
			TestamentArt.dress(body, "grating", Counterform.STEEL)
			var t := d
			var nrm := Vector3.UP.cross(t)
			var xf := Transform3D(Basis(t, Vector3.UP, nrm), mid + Vector3(0, 8.2, 0))
			for z in [-0.4, 0.0, 0.4]:
				b.add(LowPoly.prism(8, 0.16, 0.16, length), xf * LowPoly.at(Vector3(0, 0.5, z), Vector3(0, 0, 90)),
					"paint", Counterform.GREEN_GREY if z != 0.0 else Counterform.OXIDE_RUST)
			for z in [-0.78, 0.78]:
				_ob(b, xf, Vector3(length, 0.05, 0.05), Vector3(0, 1.1, z), "paint", Counterform.SULFUR.darkened(0.2), Vector3.ZERO, Color.BLACK, false, 0.0)
				var x := -length / 2.0 + 0.5
				while x < length / 2.0:
					_ob(b, xf, Vector3(0.05, 0.85, 0.05), Vector3(x, 0.68, z), "paint", Counterform.GRAPHITE, Vector3.ZERO, Color.BLACK, false, 0.0)
					x += 1.5


## The gate signs over each spawn and painted crossings at the spawn exits.
static func _signs(map: FaultYard, root: Node3D) -> void:
	var b := TestamentArt.Batch.new()
	for flip in [false, true]:
		var t := func(p: Vector3) -> Vector3: return Layout.turn(p) if flip else p
		var yaw := 0.0 if flip else 180.0
		var face: Vector3 = t.call(Vector3(0, 0, 57.85))
		var rot := Vector3(0, yaw, 0)
		var xf := Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(yaw), 0)), face)
		_ob(b, xf, Vector3(12.0, 2.6, 0.12), Vector3(0, 6.2, 0.06), "paint", Counterform.GRAPHITE)
		_ob(b, xf, Vector3(12.0, 0.14, 0.14), Vector3(0, 4.85, 0.1), "paint", Counterform.OXIDE_ORANGE, Vector3.ZERO, Color.BLACK, false)
		_label(root, "北門  GATE 01" if flip else "南門  GATE 02", xf * Vector3(0, 6.45, 0.15), rot, 1.1, Counterform.DUST_WHITE)
		_label(root, "FAULT YARD · 斷層貨場", xf * Vector3(0, 5.5, 0.15), rot, 0.55, Color(Counterform.DUST_WHITE, 0.7))
		# Zebra crossings where the two spawn doors lead to mid.
		for dx in [-9.0, 9.0]:
			for k in 5:
				var x: float = dx - 2.4 + k * 1.2
				_ob(b, Transform3D.IDENTITY, Vector3(0.6, 0.01, 2.2), t.call(Vector3(x, 0.006, 42.6)), "paint", PAINT_WHITE, Vector3.ZERO, Color.BLACK, false, 0.0)
	b.flush(root, false)
