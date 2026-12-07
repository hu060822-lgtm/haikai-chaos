class_name DreamArt
## 夢核之家's art pass (C14) for the dream around the house (the house itself was dressed
## in C3–C4). Same rules as the other passes (MapArt): colliders stay; the art changes
## materials and adds trim that sits flush on walls and floors, or floats overhead.
##
## Look: real back rooms instead of striped blocks. Faded damask wallpaper over a white
## dado and skirting, crown moulding, doors that lead nowhere, outlets, framed pictures of
## nothing, sconces and a green exit sign or two; moist carpet with stains and floor
## vents; a drop ceiling that only half exists, hanging over the corridors at wall height
## with its light panels still on. The poolrooms get tile trim, drains, shallow puddles,
## chrome rails and wall lamps. Everything uses DreamHome's own clean materials, merged
## per material.

const PAPER := Color("#E3D29A")
const PAPER_MOTIF := Color("#DAC88C")
const TRIM := Color("#EFE8D8")
const DOOR := Color("#E6DDCB")
const STAIN := Color("#AE9C68")
const EXIT := Color("#62E08A")
const SCONCE := Color("#FFF0C8")
const TILE_BAND := Color("#5AA9C6")
const CHROME := Color("#D8DDE2")


## Meshes merged per material (DreamHome's materials, not Counterform's).
class DBatch:
	var parts := {}

	func add(mesh: Mesh, xf: Transform3D, m: Material, shadow := false) -> void:
		var key := "%d|%s" % [m.get_instance_id(), shadow]
		if not parts.has(key):
			parts[key] = [m, shadow, []]
		parts[key][2].append([mesh, xf])

	func box(xf: Transform3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> void:
		add(MapArt.plain(size), xf * LowPoly.at(pos, rot), m)

	func flush(parent: Node3D) -> void:
		for key in parts:
			var p: Array = parts[key]
			var list: Array = p[2]
			for i in range(0, list.size(), 400):
				var mi := MeshInstance3D.new()
				mi.mesh = LowPoly.merge(list.slice(i, i + 400))
				mi.material_override = p[0]
				if not p[1]:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				parent.add_child(mi)
		parts.clear()


static func build(map: DreamHome) -> void:
	var root := TestamentArt.group(map, "DreamArt")
	var b := DBatch.new()
	_walls(map, b)
	b.flush(root)
	_floors(map, b)
	b.flush(root)
	_ceiling(map, b)
	b.flush(root)
	_props(map, b)
	b.flush(root)


static func _m(kind: String, color: Color, color_b := Color.WHITE, scale := 1.0) -> Material:
	return DreamHome.mat(kind, color, color_b, scale)


# --- Walls ----------------------------------------------------------------------------------

static func _walls(map: DreamHome, b: DBatch) -> void:
	var paper := _m("damask", PAPER, PAPER_MOTIF)
	var trim := _m("paint", TRIM)
	var door := _m("paint", DOOR)
	var knob := _m("paint", Color("#C8B27A"))
	var dark := _m("paint", Color("#3A3A40"))
	var frame := _m("paint", Color("#8A6E4E"))
	var picture := _m("paint", Color("#BFC9C4"))
	var sconce := _m("glow", SCONCE, Color.WHITE, 0.8)
	var exit := _m("glow", EXIT, Color.WHITE, 0.9)
	var tile_band := _m("paint", TILE_BAND)
	var chrome := _m("paint", CHROME)
	var lamp := _m("glow", Color("#E8FFFF"), Color.WHITE, 0.7)
	var count := 0
	for n in MapArt.tagged(map, "wall"):
		var body: Node3D = n
		var s := MapArt.size_of(body)
		var top := body.position.y + s.y / 2.0
		var bottom := body.position.y - s.y / 2.0
		for c in body.get_children():
			if c is MeshInstance3D:
				(c as MeshInstance3D).material_override = paper
				break
		if bottom > 0.1:
			continue
		for f in MapArt.faces(body, map.layout, 1.5, "o"):
			var xf: Transform3D = f[0]
			var length: float = f[1]
			b.box(xf, Vector3(length, 0.18, 0.05), Vector3(0, 0.09, 0.02), trim)
			if top < 3.0:
				b.box(xf, Vector3(length, 0.08, 0.12), Vector3(0, top - 0.04, 0.02), trim)
				continue
			# A white dado to 1 m, a rail on it, crown moulding at the top.
			b.box(xf, Vector3(length, 0.82, 0.03), Vector3(0, 0.6, 0.012), _m("stripes", TRIM, Color("#E4DCCB")))
			b.box(xf, Vector3(length, 0.07, 0.07), Vector3(0, 1.04, 0.03), trim)
			b.box(xf, Vector3(length, 0.22, 0.14), Vector3(0, top - 0.11, 0.05), trim)
			# Along the face: doors to nowhere, pictures, sconces, outlets.
			var x := -length / 2.0 + 2.5
			var k := MapArt.pick(xf.origin, 5)
			while x < length / 2.0 - 2.0:
				match k % 5:
					0:
						if x + 1.0 < length / 2.0:
							_door(b, xf, x, door, trim, knob)
							if (k + count) % 7 == 0:
								b.box(xf, Vector3(0.7, 0.28, 0.08), Vector3(x, 2.55, 0.04), exit)
					1, 3:
						b.box(xf, Vector3(0.9, 0.7, 0.04), Vector3(x, 1.75, 0.02), frame)
						b.box(xf, Vector3(0.74, 0.54, 0.045), Vector3(x, 1.75, 0.025), picture)
					2:
						b.box(xf, Vector3(0.22, 0.32, 0.12), Vector3(x, 2.3, 0.06), sconce)
						b.box(xf, Vector3(0.12, 0.1, 0.1), Vector3(x, 2.1, 0.05), trim)
					4:
						b.box(xf, Vector3(0.08, 0.12, 0.02), Vector3(x, 0.35, 0.03), trim)
						b.box(xf, Vector3(0.02, 0.04, 0.025), Vector3(x - 0.015, 0.35, 0.035), dark)
				x += 4.0 + float((k * 3 + count) % 4)
				k += 1
				count += 1
	for n in MapArt.tagged(map, "pool_wall"):
		var body: Node3D = n
		var s := MapArt.size_of(body)
		var top := body.position.y + s.y / 2.0
		if body.position.y - s.y / 2.0 > 0.1:
			continue
		for f in MapArt.faces(body, map.layout, 1.5, "o"):
			var xf: Transform3D = f[0]
			var length: float = f[1]
			b.box(xf, Vector3(length, 0.14, 0.03), Vector3(0, 1.2, 0.012), tile_band)
			b.box(xf, Vector3(length, 0.14, 0.03), Vector3(0, 0.07, 0.012), tile_band)
			if top < 3.0:
				continue
			var x := -length / 2.0 + 3.0
			while x < length / 2.0 - 1.0:
				b.box(xf, Vector3(0.5, 0.18, 0.1), Vector3(x, 4.2, 0.05), lamp)
				x += 7.0
			if length >= 6.0:
				# A chrome hand rail on posts.
				b.add(LowPoly.prism(6, 0.03, 0.03, length - 1.0), xf * LowPoly.at(Vector3(0, 0.95, 0.12), Vector3(0, 0, 90)), chrome)
				var px := -length / 2.0 + 0.6
				while px < length / 2.0 - 0.4:
					b.box(xf, Vector3(0.04, 0.95, 0.04), Vector3(px, 0.48, 0.1), chrome)
					px += 2.5
	for n in MapArt.tagged(map, "pillar"):
		var p: Node3D = n
		b.box(Transform3D.IDENTITY, Vector3(2.06, 0.14, 2.06), p.position + Vector3(0, 1.2 - p.position.y, 0), tile_band)
		b.box(Transform3D.IDENTITY, Vector3(2.06, 0.14, 2.06), p.position + Vector3(0, 0.07 - p.position.y, 0), tile_band)


static func _door(b: DBatch, xf: Transform3D, x: float, door: Material, trim: Material, knob: Material) -> void:
	b.box(xf, Vector3(1.0, 2.1, 0.05), Vector3(x, 1.05, 0.025), door)
	for sx in [-0.55, 0.55]:
		b.box(xf, Vector3(0.1, 2.2, 0.08), Vector3(x + sx, 1.1, 0.04), trim)
	b.box(xf, Vector3(1.2, 0.1, 0.08), Vector3(x, 2.2, 0.04), trim)
	for py in [0.55, 1.5]:
		b.box(xf, Vector3(0.7, 0.6 if py > 1.0 else 0.75, 0.02), Vector3(x, py, 0.055), trim)
	b.box(xf, Vector3(0.07, 0.07, 0.08), Vector3(x + 0.38, 1.0, 0.08), knob)


# --- Floors ---------------------------------------------------------------------------------

## Carpet stains and floor vents in the corridors, drains and puddles in the poolrooms,
## a painted border round the sunrooms.
static func _floors(map: DreamHome, b: DBatch) -> void:
	var stain := _m("carpet", STAIN)
	var vent := _m("paint", Color("#BDB6A4"))
	var slot := _m("paint", Color("#4A4640"))
	var drain := _m("paint", CHROME)
	var water := _m("water", Color("#C9F1F4"))
	var layout := map.layout
	var house := Rect2(-DreamHome.HALF.x - 2, -DreamHome.HALF.y - 2, DreamHome.HALF.x * 2 + 4, DreamHome.HALF.y * 2 + 4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2207
	var placed := 0
	var tries := 0
	while placed < 40 and tries < 600:
		tries += 1
		var p := Vector3(rng.randf_range(-78, 78), 0, rng.randf_range(2, 50))
		if house.has_point(Vector2(p.x, p.z)):
			continue
		var g := layout.cell_of(p)
		if not layout.walkable(g.x, g.y):
			continue
		var kind := layout.at(g.x, g.y)
		var r := rng.randf_range(0.5, 1.4)
		var yaw := rng.randf() * 360.0
		var vent_here := rng.randf() < 0.25
		for q in [p, Layout.turn(p)]:
			if kind == "a" or kind == "b":
				if vent_here:
					b.add(LowPoly.prism(10, 0.22, 0.22, 0.012), LowPoly.at(Vector3(q.x, 0.026, q.z)), drain)
				else:
					var pm := PlaneMesh.new()
					pm.size = Vector2(r * 2.2, r * 1.4)
					b.add(pm, LowPoly.at(Vector3(q.x, 0.025, q.z), Vector3(0, yaw, 0)), water)
			elif kind == "s":
				continue
			elif vent_here:
				b.box(Transform3D.IDENTITY, Vector3(0.9, 0.012, 0.4), Vector3(q.x, 0.0, q.z), vent, Vector3(0, yaw, 0))
				for k in 5:
					var off := Basis.from_euler(Vector3(0, deg_to_rad(yaw), 0)) * Vector3(-0.32 + k * 0.16, 0, 0)
					b.box(Transform3D.IDENTITY, Vector3(0.05, 0.014, 0.3), Vector3(q.x, 0.001, q.z) + off, slot, Vector3(0, yaw, 0))
			else:
				for k in 2:
					var off := Vector3(cos(deg_to_rad(yaw)), 0, sin(deg_to_rad(yaw))) * r * 0.8 * k
					b.add(LowPoly.prism(10, r * (1.0 - 0.3 * k), r * (1.0 - 0.3 * k), 0.008), LowPoly.at(Vector3(q.x, 0.002 + 0.001 * k, q.z) + off, Vector3(0, yaw, 0), Vector3(1, 1, 0.65)), stain)
		placed += 1
	var border := _m("paint", Color("#8EC5F0"))
	for n in MapArt.tagged(map, "spawn_floor"):
		var s := MapArt.size_of(n)
		var p: Vector3 = (n as Node3D).position
		var r := Rect2(p.x - s.x / 2.0, p.z - s.z / 2.0, s.x, s.z).grow(-0.4)
		for e in MapArt.ring(r, 0.2):
			var q: Rect2 = e
			b.box(Transform3D.IDENTITY, Vector3(q.size.x, 0.01, q.size.y), Vector3(q.get_center().x, p.y + s.y / 2.0 + 0.005, q.get_center().y), border)


# --- The drop ceiling ---------------------------------------------------------------------------

## A suspended ceiling over the corridors at wall height: a T-bar grid with some tiles still
## in, some fallen out, light panels glowing here and there. No collision, no shadow: the
## sun still comes through, which is the wrong part.
static func _ceiling(map: DreamHome, b: DBatch) -> void:
	var layout := map.layout
	var house := Rect2(-DreamHome.HALF.x - 2, -DreamHome.HALF.y - 2, DreamHome.HALF.x * 2 + 4, DreamHome.HALF.y * 2 + 4)
	var bar := _m("paint", Color("#E9E4D6"))
	var tile := _m("glow", Color("#CFC8B4"), Color.WHITE, 0.22)
	var lit := _m("glow", Color("#F4F8E8"), Color.WHITE, 0.9)
	var y := DreamHome.OUTER_H - 0.06
	for r in layout.rows:
		for c in layout.cols:
			if layout.at(c, r) != ".":
				continue
			var p := layout.centre(c, r, y)
			if house.has_point(Vector2(p.x, p.z)):
				continue
			var pick := MapArt.pick(p + Vector3(0.5, 0, 0.5), 10)
			b.box(Transform3D.IDENTITY, Vector3(2.0, 0.04, 0.05), p + Vector3(0, 0, -1.0), bar)
			b.box(Transform3D.IDENTITY, Vector3(0.05, 0.04, 2.0), p + Vector3(-1.0, 0, 0), bar)
			b.box(Transform3D.IDENTITY, Vector3(0.05, 0.04, 2.0), p, bar)
			b.box(Transform3D.IDENTITY, Vector3(2.0, 0.04, 0.05), p, bar)
			if pick < 4:
				for q in [Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, 0.5)]:
					b.box(Transform3D.IDENTITY, Vector3(0.94, 0.02, 0.94), p + q + Vector3(0, 0.02, 0), tile)
			elif pick < 6:
				b.box(Transform3D.IDENTITY, Vector3(0.94, 0.03, 0.94), p + Vector3(-0.5, 0, 0.5), lit)
				b.box(Transform3D.IDENTITY, Vector3(0.94, 0.02, 0.94), p + Vector3(0.5, 0.02, -0.5), tile)
			elif pick == 6:
				# A tile hanging down by one corner.
				b.box(Transform3D.IDENTITY, Vector3(0.94, 0.02, 0.94), p + Vector3(0.5, -0.32, 0.5), tile, Vector3(0, 0, 38))


# --- Props ----------------------------------------------------------------------------------

## The corridor boxes become taped cardboard boxes (same size, same place).
static func _props(map: DreamHome, b: DBatch) -> void:
	var card := _m("carpet", Color("#C9A877"))
	var tape := _m("paint", Color("#D8C49A"))
	var ink := _m("paint", Color("#6A5A48"))
	for n in MapArt.tagged(map, "basket"):
		var body: Node3D = n
		for c in body.get_children():
			if c is MeshInstance3D:
				(c as MeshInstance3D).material_override = card
				break
		var s := MapArt.size_of(body)
		var xf := body.transform
		b.box(xf, Vector3(s.x + 0.01, 0.02, 0.12), Vector3(0, s.y / 2.0, 0), tape)
		for sz in [-1.0, 1.0]:
			b.box(xf, Vector3(s.x + 0.01, 0.3, 0.01), Vector3(0, s.y / 2.0 - 0.15, sz * (s.z / 2.0 + 0.002)), tape)
			b.box(xf, Vector3(0.5, 0.25, 0.01), Vector3(-0.4, -0.1, sz * (s.z / 2.0 + 0.004)), ink)
