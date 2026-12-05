class_name FoldedArt
## 折疊工廠's art pass (C14), over the C1/C5 graybox: a test facility of poured concrete
## modules and exposed steel. Same rules as YardArt (MapArt): colliders stay, the art dresses
## and adds detail that never changes a line of sight or a route.
##
## Look: the hall is the test floor (polished concrete, a teal epoxy court, structural
## steel columns and a crane rail on its walls, portal frames high over it with hanging
## lamps); the wings are poured concrete blocks with formwork joints, a teal wayfinding
## band, LED strips and stencilled sector codes, or steel-framed composite panelling with a
## window band. Cover is concrete modules with lifting anchors and wooden crates.

const TEAL := Color("#4F6E6B")        # the map's own colour, toned down to Counterform
const TEAL_DARK := Color("#3E5552")
const LED := Color("#E4F0F0")
const JOINT := Color("#4C4A46")
const PANEL := Color("#C8C2B5")


static func build(map: FoldedWorks) -> void:
	MapArt.labels = 0
	var root := TestamentArt.group(map, "FoldedArt")
	var b := TestamentArt.Batch.new()
	_floors(map, b)
	b.flush(root, false)
	_walls(map, b, root)
	b.flush(root)
	_hall(map, b, root)
	b.flush(root)
	_pieces(map, b)
	b.flush(root)


# --- Floors ---------------------------------------------------------------------------------

static func _floors(map: FoldedWorks, b: TestamentArt.Batch) -> void:
	for n in MapArt.tagged(map, "ground"):
		TestamentArt.dress(n, "concrete_dark", Counterform.CONCRETE_DARK)
		_joints(b, n, 6.0)
	for n in MapArt.tagged(map, "hall_floor"):
		TestamentArt.dress(n, "concrete", Counterform.CONCRETE_MID)
		_joints(b, n, 4.0)
	for n in MapArt.tagged(map, "plate"):
		TestamentArt.dress(n, "concrete", Counterform.BONE_CONCRETE)
		_border(b, n, 0.15, Counterform.SULFUR.darkened(0.15))
	for n in MapArt.tagged(map, "court"):
		TestamentArt.dress(n, "panel", TEAL)
		_border(b, n, 0.2, Counterform.DUST_WHITE)
		_joints(b, n, 6.0)
	for n in MapArt.tagged(map, "spawn_floor"):
		TestamentArt.dress(n, "panel", TEAL_DARK)
		_border(b, n, 0.25, Counterform.DUST_WHITE)
	for n in MapArt.tagged(map, "site_floor"):
		TestamentArt.dress(n, "concrete", Counterform.BONE_CONCRETE)
		_joints(b, n, 4.0)


static func _rect(n: Node3D) -> Array:
	var s := MapArt.size_of(n)
	var p := n.position
	return [Rect2(p.x - s.x / 2.0, p.z - s.z / 2.0, s.x, s.z), p.y + s.y / 2.0]


static func _joints(b: TestamentArt.Batch, n: Node3D, step: float) -> void:
	var rt := _rect(n)
	var r: Rect2 = rt[0]
	var top: float = rt[1]
	var x := r.position.x + step
	while x < r.end.x - 0.5:
		MapArt.box(b, Transform3D.IDENTITY, Vector3(0.05, 0.01, r.size.y), Vector3(x, top + 0.004, r.get_center().y), "paint", JOINT, Vector3.ZERO, Color.BLACK, false, 0.0)
		x += step
	var z := r.position.y + step
	while z < r.end.y - 0.5:
		MapArt.box(b, Transform3D.IDENTITY, Vector3(r.size.x, 0.01, 0.05), Vector3(r.get_center().x, top + 0.004, z), "paint", JOINT, Vector3.ZERO, Color.BLACK, false, 0.0)
		z += step


static func _border(b: TestamentArt.Batch, n: Node3D, w: float, color: Color) -> void:
	var rt := _rect(n)
	var r: Rect2 = rt[0]
	for e in MapArt.ring(r.grow(-0.3), w):
		var q: Rect2 = e
		MapArt.box(b, Transform3D.IDENTITY, Vector3(q.size.x, 0.01, q.size.y), Vector3(q.get_center().x, float(rt[1]) + 0.005, q.get_center().y), "paint", color, Vector3.ZERO, Color.BLACK, false, 0.0)


# --- Walls ----------------------------------------------------------------------------------

## The wings' rock: poured concrete modules (formwork joints every 6 m, a reveal, a teal
## band, LED strips under the cap, sector codes) or steel-framed composite panels with a
## window band, picked per block and the same on its twin. The hall's own walls get steel
## columns, a crane rail and the plinth on both faces.
static func _walls(map: FoldedWorks, b: TestamentArt.Batch, root: Node3D) -> void:
	var sector := 1
	for n in MapArt.tagged(map, "wall"):
		var body: Node3D = n
		var s := MapArt.size_of(body)
		var p := body.position
		var bottom := p.y - s.y / 2.0
		var top := p.y + s.y / 2.0
		var style := MapArt.pick(p, 2)
		TestamentArt.dress(body, "concrete", Counterform.BONE_CONCRETE if MapArt.pick(p + Vector3(2, 0, 0), 2) == 0 else Counterform.CONCRETE_MID)
		if bottom > 0.1:
			continue
		var tall := s.y >= 6.0
		for f in MapArt.faces(body, map.layout):
			var xf: Transform3D = f[0]
			var length: float = f[1]
			_facade(b, xf, length, top, style if tall else -1)
			if tall and style == 0 and length >= 10.0 and MapArt.labels < 26:
				MapArt.label(root, "W-%02d" % sector, xf * Vector3(-length / 2.0 + 2.0, 3.2, 0.05), Vector3(0, MapArt.face_yaw(xf), 0), 0.7, Color(Counterform.GRAPHITE, 0.9))
				sector += 1
	for n in MapArt.tagged(map, "hall_wall"):
		var body: Node3D = n
		var s := MapArt.world_size(body)
		var top := body.position.y + s.y / 2.0
		TestamentArt.dress(body, "concrete", Counterform.BONE_CONCRETE)
		for f in MapArt.faces(body, map.layout, 1.5, "o"):
			var xf: Transform3D = f[0]
			var length: float = f[1]
			MapArt.box(b, xf, Vector3(length, 0.6, 0.14), Vector3(0, 0.3, 0.02), "concrete_dark", Counterform.CONCRETE_DARK, Vector3.ZERO, Color.BLACK, false)
			MapArt.box(b, xf, Vector3(length, 0.4, 0.3), Vector3(0, top - 0.2, 0.08), "concrete", Counterform.CONCRETE_MID)
			# Steel columns every 9 m with a crane rail on brackets at 12 m.
			var x := -length / 2.0 + 1.0
			while x <= length / 2.0 - 0.5:
				MapArt.box(b, xf, Vector3(0.5, top - 0.6, 0.12), Vector3(x, (top + 0.6) / 2.0, 0.06), "paint", Counterform.GRAPHITE, Vector3.ZERO, Color.BLACK, false)
				MapArt.box(b, xf, Vector3(0.4, 0.5, 0.6), Vector3(x, 11.6, 0.3), "paint", Counterform.GRAPHITE)
				x += 9.0
			MapArt.box(b, xf, Vector3(length, 0.45, 0.35), Vector3(0, 12.05, 0.45), "paint", Counterform.OXIDE_ORANGE.darkened(0.1))
			MapArt.box(b, xf, Vector3(length, 0.08, 0.08), Vector3(0, 12.32, 0.45), "bare", Counterform.BARE_STEEL, Vector3.ZERO, Color.BLACK, false, 0.0)
	for n in MapArt.tagged(map, "lintel"):
		TestamentArt.dress(n, "concrete", Counterform.CONCRETE_MID)
	for n in MapArt.tagged(map, "panel"):
		TestamentArt.dress(n, "paint", Counterform.GRAPHITE)
	for n in MapArt.tagged(map, "door_post"):
		(n as MeshInstance3D).material_override = TestamentArt.mat("panel", Counterform.SULFUR.darkened(0.1))


static func _facade(b: TestamentArt.Batch, xf: Transform3D, length: float, top: float, style: int) -> void:
	MapArt.box(b, xf, Vector3(length, 0.5, 0.14), Vector3(0, 0.25, 0.02), "concrete_dark", Counterform.CONCRETE_DARK, Vector3.ZERO, Color.BLACK, false)
	if style < 0:
		MapArt.box(b, xf, Vector3(length, 0.12, 0.2), Vector3(0, top - 0.06, 0.04), "paint", Counterform.GRAPHITE, Vector3.ZERO, Color.BLACK, false)
		return
	# A concrete cap on every block.
	MapArt.box(b, xf, Vector3(length, 0.4, 0.34), Vector3(0, top - 0.2, 0.1), "concrete", Counterform.CONCRETE_MID)
	if style == 0:
		# Poured modules: formwork joints, a reveal at 4 m, the teal band, LED strips.
		var x := -length / 2.0 + 3.0
		while x < length / 2.0 - 1.0:
			MapArt.box(b, xf, Vector3(0.08, top - 0.9, 0.04), Vector3(x, (top + 0.1) / 2.0, 0.01), "paint", JOINT, Vector3.ZERO, Color.BLACK, false, 0.0)
			x += 6.0
		MapArt.box(b, xf, Vector3(length, 0.12, 0.05), Vector3(0, 4.0, 0.01), "paint", JOINT, Vector3.ZERO, Color.BLACK, false, 0.0)
		MapArt.box(b, xf, Vector3(length, 0.45, 0.04), Vector3(0, 1.2, 0.02), "panel", TEAL, Vector3.ZERO, Color.BLACK, false, 0.0)
		if length >= 8.0:
			MapArt.box(b, xf, Vector3(length - 3.0, 0.06, 0.1), Vector3(0, top - 0.5, 0.15), "paint", LED, Vector3.ZERO, LED, false, 0.0)
	else:
		# Steel-framed composite panels over the plinth, a window band, framing every 3 m.
		var y0 := 1.6
		var y1 := top - 0.4
		MapArt.box(b, xf, Vector3(length, y1 - y0, 0.08), Vector3(0, (y0 + y1) / 2.0, 0.03), "panel", PANEL, Vector3.ZERO, Color.BLACK, false, 0.0)
		var x := -length / 2.0
		while x <= length / 2.0 + 0.01:
			MapArt.box(b, xf, Vector3(0.18, y1 - 0.5, 0.14), Vector3(x, (y1 + 0.5) / 2.0, 0.06), "paint", Counterform.GRAPHITE, Vector3.ZERO, Color.BLACK, false)
			x += 3.0
		for y in [y0, 4.2]:
			MapArt.box(b, xf, Vector3(length, 0.12, 0.14), Vector3(0, y, 0.06), "paint", Counterform.GRAPHITE, Vector3.ZERO, Color.BLACK, false)
		if length >= 8.0:
			MapArt.box(b, xf, Vector3(length - 1.0, 1.2, 0.05), Vector3(0, 5.4, 0.08), "lens", Color("#2B3236"), Vector3.ZERO, Color.BLACK, false, 0.0)
			MapArt.box(b, xf, Vector3(length, 0.12, 0.14), Vector3(0, 6.06, 0.06), "paint", Counterform.GRAPHITE, Vector3.ZERO, Color.BLACK, false)


# --- The hall -------------------------------------------------------------------------------

## Portal frames high over the test floor (above every reachable height, no collision),
## lamps hanging from them, and the galleries' steel: edge beams and concrete columns.
static func _hall(map: FoldedWorks, b: TestamentArt.Batch, root: Node3D) -> void:
	var hx := FoldedWorks.HALF.x
	var hz := FoldedWorks.HALF.y
	var x := -hx + 6.0
	var k := 0
	while x <= hx - 5.0:
		if absf(x + 2.0) < 12.0:
			x += 12.0
			continue   # the hanging ring's airspace
		MapArt.box(b, Transform3D.IDENTITY, Vector3(0.6, 1.4, hz * 2.0 + 2.0), Vector3(x, 17.2, 0), "paint", Counterform.GRAPHITE)
		MapArt.box(b, Transform3D.IDENTITY, Vector3(0.4, 2.6, 0.6), Vector3(x, 15.4, -hz - 0.1), "paint", Counterform.GRAPHITE)
		MapArt.box(b, Transform3D.IDENTITY, Vector3(0.4, 2.6, 0.6), Vector3(x, 15.4, hz + 0.1), "paint", Counterform.GRAPHITE)
		for lz in [-14.0, 0.0, 14.0]:
			MapArt.box(b, Transform3D.IDENTITY, Vector3(0.03, 2.6, 0.03), Vector3(x, 15.2, lz), "paint", Counterform.GRAPHITE_DEEP, Vector3.ZERO, Color.BLACK, false)
			b.add(LowPoly.prism(10, 0.55, 0.2, 0.45), LowPoly.at(Vector3(x, 13.7, lz)), "paint", Counterform.GRAPHITE, Color.BLACK, false)
			b.add(LowPoly.prism(10, 0.5, 0.5, 0.02), LowPoly.at(Vector3(x, 13.46, lz)), "paint", LED, LED, false)
		k += 1
		x += 12.0
	# Purlins between the frames.
	for z in [-hz + 1.0, -9.0, 9.0, hz - 1.0]:
		MapArt.box(b, Transform3D.IDENTITY, Vector3(hx * 2.0 - 10.0, 0.3, 0.2), Vector3(0, 17.95, z), "paint", Counterform.STEEL, Vector3.ZERO, Color.BLACK, false)
	for lx in [-18.0, 18.0]:
		var l := OmniLight3D.new()
		l.position = Vector3(lx, 11.0, 0)
		l.light_color = LED
		l.light_energy = 0.6
		l.omni_range = 26.0
		root.add_child(l)
	for n in MapArt.tagged(map, "gallery"):
		var g: Node3D = n
		TestamentArt.dress(g, "concrete", Counterform.CONCRETE_MID)
		var s := MapArt.size_of(g)
		# A steel edge beam under each long open side.
		if s.x > s.z:
			for sz in [-1.0, 1.0]:
				MapArt.box(b, Transform3D.IDENTITY, Vector3(s.x, 0.35, 0.25), g.position + Vector3(0, -s.y / 2.0 - 0.17, sz * (s.z / 2.0 - 0.13)), "paint", Counterform.GRAPHITE)
		else:
			for sx in [-1.0, 1.0]:
				MapArt.box(b, Transform3D.IDENTITY, Vector3(0.25, 0.35, s.z), g.position + Vector3(sx * (s.x / 2.0 - 0.13), -s.y / 2.0 - 0.17, 0), "paint", Counterform.GRAPHITE)
	for n in MapArt.tagged(map, "column"):
		var c: Node3D = n
		TestamentArt.dress(c, "concrete", Counterform.CONCRETE_MID)
		var s := MapArt.size_of(c)
		MapArt.box(b, Transform3D.IDENTITY, Vector3(s.x + 0.3, 0.3, s.z + 0.3), c.position + Vector3(0, s.y / 2.0 - 0.15, 0), "concrete", Counterform.CONCRETE_MID)
	for n in MapArt.tagged(map, "edge"):
		(n as MeshInstance3D).material_override = TestamentArt.mat("panel", Counterform.SULFUR.darkened(0.1))
	for n in MapArt.tagged(map, "shelf"):
		TestamentArt.dress(n, "grating", Counterform.STEEL)
	for n in MapArt.tagged(map, "teal_wall"):
		TestamentArt.dress(n, "corrugated", TEAL)
	for n in MapArt.tagged(map, "tower"):
		var t: Node3D = n
		TestamentArt.dress(t, "corrugated", TEAL)
		var s := MapArt.size_of(t)
		# Corner angles and floor bands on the tower's cladding.
		for cx in [-1.0, 1.0]:
			for cz in [-1.0, 1.0]:
				MapArt.box(b, Transform3D.IDENTITY, Vector3(0.22, s.y, 0.22), t.position + Vector3(cx * (s.x / 2.0 - 0.05), 0, cz * (s.z / 2.0 - 0.05)), "paint", Counterform.GRAPHITE, Vector3.ZERO, Color.BLACK, false)
		for y in [FoldedWorks.MID, 7.0]:
			MapArt.box(b, Transform3D.IDENTITY, Vector3(s.x + 0.1, 0.2, s.z + 0.1), Vector3(t.position.x, y, t.position.z), "paint", Counterform.GRAPHITE, Vector3.ZERO, Color.BLACK, false)
	for n in MapArt.tagged(map, "tower_cap"):
		TestamentArt.dress(n, "grating", Counterform.STEEL)
	for n in MapArt.tagged(map, "climb"):
		TestamentArt.dress(n, "concrete", Counterform.BONE_CONCRETE)
	for n in MapArt.tagged(map, "beam"):
		TestamentArt.dress(n, "paint", Counterform.GRAPHITE)
	for n in MapArt.tagged(map, "duct_top"):
		TestamentArt.dress(n, "panel", TEAL)


# --- Cover ----------------------------------------------------------------------------------

## Concrete modules with lifting anchors on top, teal-banded big modules, wooden crates in
## place of the yellow boxes (the mantle crates included: same box, same height).
static func _pieces(map: FoldedWorks, b: TestamentArt.Batch) -> void:
	for tag in ["module", "teal_module"]:
		for n in MapArt.tagged(map, tag):
			var m: Node3D = n
			TestamentArt.dress(m, "concrete", Counterform.CONCRETE_MID if tag == "module" else Counterform.BONE_CONCRETE)
			var s := MapArt.size_of(m)
			var xf := m.transform
			for ax in [-1.0, 1.0]:
				for az in [-1.0, 1.0]:
					MapArt.box(b, xf, Vector3(0.16, 0.08, 0.16), Vector3(ax * s.x * 0.3, s.y / 2.0 + 0.03, az * s.z * 0.3), "bare", Counterform.BARE_STEEL, Vector3.ZERO, Color.BLACK, false, 0.0)
			if tag == "teal_module":
				MapArt.box(b, xf, Vector3(s.x + 0.04, 0.4, s.z + 0.04), Vector3(0, -s.y / 2.0 + 1.0, 0), "panel", TEAL, Vector3.ZERO, Color.BLACK, false, 0.0)
	for n in MapArt.tagged(map, "crate"):
		var c: Node3D = n
		TestamentArt.hide_mesh(c)
		MapArt.crate(b, c.transform, MapArt.size_of(c))
