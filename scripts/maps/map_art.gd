class_name MapArt
## Shared helpers for the C14 map art passes (YardArt, FoldedArt, DreamArt): boxes merged
## per material through TestamentArt.Batch, labels, stable twin-safe picks, and the scan
## that finds which faces of a Layout's rock look onto open floor. The rule for every art
## pass: graybox bodies keep their colliders; art only dresses, hides or adds detail that
## is flat, a few centimetres proud of a wall, overhead, or inside a body's own box.

const WOOD := Color("#8A6A48")
const WOOD_DARK := Color("#5E4630")

static var labels := 0
static var _boxes := {}


static func size_of(n: Node) -> Vector3:
	for c in n.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			return ((c as CollisionShape3D).shape as BoxShape3D).size
	return Vector3.ONE


static func tagged(map: Node, tag: String) -> Array:
	var out := []
	for n in map.get_children():
		if n is Node3D and n.has_meta("art") and str(n.get_meta("art")) == tag:
			out.append(n)
	return out


## A box at `pos` in the frame `xf`. Chamfered (44 triangles) only where it is big enough
## for the bevel to show; thin trim, rails and paint are plain 12-triangle boxes, and only
## pieces at least 0.3 m thick cast shadows.
static func box(b: TestamentArt.Batch, xf: Transform3D, size: Vector3, pos: Vector3, kind: String, color: Color,
		rot := Vector3.ZERO, glow := Color.BLACK, shadow := true, bevel := 0.02) -> void:
	var thin := size[size.min_axis_index()] < 0.3
	var mesh: Mesh = plain(size) if thin or bevel <= 0.0 else LowPoly.chamfer_box(size, bevel)
	b.add(mesh, xf * LowPoly.at(pos, rot), kind, color, glow, shadow and not thin)


static func plain(size: Vector3) -> Mesh:
	if not _boxes.has(size):
		var m := BoxMesh.new()
		m.size = size
		_boxes[size] = m
	return _boxes[size]


## A vertical round pipe from y0 to y1 at `pos` (x/z) in the frame `xf`.
static func pipe(b: TestamentArt.Batch, xf: Transform3D, pos: Vector3, y0: float, y1: float, r: float, kind: String, color: Color) -> void:
	b.add(LowPoly.prism(6, r, r, y1 - y0), xf * LowPoly.at(Vector3(pos.x, (y0 + y1) / 2.0, pos.z)), kind, color)


static func label(parent: Node3D, text: String, pos: Vector3, rot_deg: Vector3, height: float, color: Color) -> void:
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
	labels += 1


## A stable pick for a spot that is the same for its twin turned half round.
static func pick(p: Vector3, n: int) -> int:
	return int(absf(p.x) * 3.0 + absf(p.z) * 7.0) % n


## The four edge strips of a rectangle, `w` wide, inside it.
static func ring(r: Rect2, w: float) -> Array:
	return [
		Rect2(r.position.x, r.position.y, r.size.x, w),
		Rect2(r.position.x, r.end.y - w, r.size.x, w),
		Rect2(r.position.x, r.position.y + w, w, r.size.y - w * 2.0),
		Rect2(r.end.x - w, r.position.y + w, w, r.size.y - w * 2.0),
	]


## A wooden crate filling `size` (centred at the frame's origin): boarded faces and a
## frame of battens on every edge.
static func crate(b: TestamentArt.Batch, xf: Transform3D, size: Vector3) -> void:
	box(b, xf, size - Vector3(0.06, 0.06, 0.06), Vector3.ZERO, "wood", WOOD)
	var h := size / 2.0
	var bt := 0.12
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			box(b, xf, Vector3(bt, size.y, bt), Vector3(sx * (h.x - bt / 2.0), 0, sz * (h.z - bt / 2.0)), "wood", WOOD_DARK, Vector3.ZERO, Color.BLACK, false, 0.01)
	for sy in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			box(b, xf, Vector3(size.x, bt, bt), Vector3(0, sy * (h.y - bt / 2.0), sz * (h.z - bt / 2.0)), "wood", WOOD_DARK, Vector3.ZERO, Color.BLACK, false, 0.01)
		for sx in [-1.0, 1.0]:
			box(b, xf, Vector3(bt, bt, size.z), Vector3(sx * (h.x - bt / 2.0), sy * (h.y - bt / 2.0), 0), "wood", WOOD_DARK, Vector3.ZERO, Color.BLACK, false, 0.01)
	# A diagonal brace on the two long faces.
	var ang := rad_to_deg(atan2(size.y - bt * 2.0, size.x - bt * 2.0))
	for sz in [-1.0, 1.0]:
		var ln := Vector2(size.x - bt * 2.0, size.y - bt * 2.0).length()
		box(b, xf, Vector3(ln, 0.1, 0.04), Vector3(0, 0, sz * (h.z + 0.005)), "wood", WOOD_DARK, Vector3(0, 0, ang), Color.BLACK, false, 0.0)




## A body's box size along the world axes (a yawed run wall's length lands on x or z).
static func world_size(n: Node3D) -> Vector3:
	var s := size_of(n)
	var bs := n.transform.basis
	var out := Vector3.ZERO
	for i in 3:
		out += (bs[i] * s[i]).abs()
	return out


## The faces of a wall body that look onto open floor: [transform, length] per run, where
## the transform's origin is the run's middle at y 0 on the face, x runs along the face and
## z points out of it. `open` decides a layout cell (default: inside and not rock).
static func faces(body: Node3D, layout: Layout, min_len := 1.5, blocked := "") -> Array:
	var out := []
	var s := world_size(body)
	var p := body.position
	for side in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var nrm: Vector3 = side
		var t := Vector3.UP.cross(nrm)
		var half_n := absf(nrm.x) * s.x / 2.0 + absf(nrm.z) * s.z / 2.0
		var half_t := absf(t.x) * s.x / 2.0 + absf(t.z) * s.z / 2.0
		var face := Vector3(p.x, 0, p.z) + nrm * half_n
		var runs := []
		var start := -1.0
		var k := 0.0
		while k < half_t * 2.0:
			var q := face - t * half_t + t * (k + 0.5) + nrm * 1.0
			var g := layout.cell_of(q)
			var open := layout.inside(g.x, g.y) and not layout.solid(g.x, g.y) and not layout.at(g.x, g.y) in blocked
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
			if c - a < min_len:
				continue
			var origin := face - t * half_t + t * ((a + c) / 2.0)
			out.append([Transform3D(Basis(t, Vector3.UP, nrm), origin), c - a])
	return out


## The yaw (degrees) that turns +z to the face's outward normal in `xf`.
static func face_yaw(xf: Transform3D) -> float:
	var n := xf.basis.z
	return rad_to_deg(atan2(n.x, n.z))
