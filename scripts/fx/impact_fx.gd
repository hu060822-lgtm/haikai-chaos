class_name ImpactFx
## C16 手感: what a round does to the world, on top of PrintFx's stamped burst.
##
##   dust     a soft puff of the wall's dust, thrown out along the normal and settling
##   chips    a few hard flecks that fly and fall with gravity
##   sparks   bright streaks (now and then on walls, always for heavy rounds)
##   hole     a dark pock with a pale bruise around it that stays HOLE_LIFE s (the
##            oldest go first past MAX_HOLES), so a fight leaves its marks on the map
##   body     a burst of the hit colour off a player, no hole
##
## GPUParticles3D (they never touch the game's seeded random numbers). Local only (each
## machine draws the impacts it sees).

const MAX_HOLES := 90
const HOLE_LIFE := 30.0
const DUST := Color(0.72, 0.69, 0.64)
const SPARK := Color(1.0, 0.78, 0.4)

## Its own dice, so sounds and debris never shift the game's seeded randomness.
static var _fx_rng := RandomNumberGenerator.new()
static var _holes: Array = []
static var _mats := {}


static func _mat(key: String, color: Color, unshaded := true, billboard := true) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if billboard:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m


static func _burst(world: Node, pos: Vector3, normal: Vector3, amount: int, life: float, speed: Vector2,
		gravity: float, size: Vector2, color: Color, mat: Material, spread := 55.0) -> GPUParticles3D:
	# GPU particles: their randomness is the GPU's, so a burst never shifts the game's
	# seeded dice (CPUParticles3D draws from the global random numbers).
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 1.0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.1
	q.material = mat
	p.draw_pass_1 = q
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 0, 1)
	pm.spread = spread
	pm.initial_velocity_min = speed.x
	pm.initial_velocity_max = speed.y
	pm.gravity = Vector3(0, -gravity, 0)
	pm.damping_min = 2.0
	pm.damping_max = 5.0
	pm.scale_min = size.x
	pm.scale_max = size.y
	var grad := Gradient.new()
	grad.set_color(0, color)
	grad.set_color(1, Color(color, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.6))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1, 1.0))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	p.process_material = pm
	world.add_child(p)
	# -Z into the surface, so +Z (the emission) points out along the normal.
	var up := Vector3.UP if absf(normal.y) < 0.95 else Vector3.RIGHT
	p.look_at_from_position(pos + normal * 0.03, pos + normal * 0.03 - normal, up)
	p.emitting = true
	var t := p.create_tween()
	t.tween_interval(life + 0.2)
	t.tween_callback(p.queue_free)
	return p


## A round hit `pos` (facing `normal`). `heavy` rounds throw more.
static func hit(world: Node, pos: Vector3, normal: Vector3, klass: String, on_body: bool) -> void:
	if world == null or not world.is_inside_tree():
		return
	var big := klass == "heavy" or klass == "precise"
	if on_body:
		var c := Faultprint.INFO_HIT
		_burst(world, pos, normal, 10 if big else 6, 0.35, Vector2(1.5, 4.0), 6.0, Vector2(0.4, 0.9),
			Color(c, 0.9), _mat("body", Color.WHITE), 70.0)
		return
	_burst(world, pos, normal, 9 if big else 6, 0.9 if big else 0.7, Vector2(0.4, 1.6), 0.6, Vector2(1.2, 2.6),
		Color(DUST, 0.55), _mat("dust", Color.WHITE, false), 40.0)
	_burst(world, pos, normal, 8 if big else 5, 0.6, Vector2(2.5, 6.0), 14.0, Vector2(0.12, 0.3),
		Color(0.25, 0.24, 0.22, 1.0), _mat("chip", Color.WHITE, false), 60.0)
	if klass == "heavy" or _fx_rng.randf() < 0.35:
		var s := _burst(world, pos, normal, 7, 0.22, Vector2(5.0, 11.0), 9.0, Vector2(0.08, 0.16),
			SPARK, _mat("spark", Color.WHITE), 65.0)
		(s.draw_pass_1 as QuadMesh).size = Vector2(0.06, 0.06)
	hole(world, pos, normal, 0.035 if not big else 0.05)


## A bullet hole that stays a while.
static func hole(world: Node, pos: Vector3, normal: Vector3, radius: float) -> void:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * radius * 2.0
	m.mesh = q
	m.material_override = _hole_mat()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(m)
	var up := Vector3.UP if absf(normal.y) < 0.95 else Vector3.RIGHT
	m.look_at_from_position(pos + normal * (0.006 + _fx_rng.randf() * 0.004), pos - normal, up)
	m.rotate_object_local(Vector3.FORWARD, _fx_rng.randf() * TAU)
	_holes.append(m)
	while _holes.size() > MAX_HOLES:
		var old = _holes.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var t := m.create_tween()
	t.tween_interval(HOLE_LIFE)
	t.tween_property(m, "transparency", 1.0, 2.0)
	t.tween_callback(func() -> void:
		_holes.erase(m)
		m.queue_free())


static func _hole_mat() -> StandardMaterial3D:
	if _mats.has("hole"):
		return _mats.hole
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 32.0
			var a := 0.0
			var c := Color(0.06, 0.055, 0.05)
			if d < 0.32:
				a = 1.0
			elif d < 0.6:
				a = lerpf(0.75, 0.0, (d - 0.32) / 0.28)
				c = Color(0.2, 0.19, 0.17)
			elif d < 1.0:
				a = lerpf(0.25, 0.0, (d - 0.6) / 0.4)
				c = Color(0.8, 0.77, 0.7)
			img.set_pixel(x, y, Color(c, a))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.roughness = 1.0
	_mats.hole = m
	return m


## Forget the holes (a new map).
static func clear() -> void:
	_holes.clear()


## The muzzle lights the room for a frame or two (any shooter; suppressed guns don't).
static func flash(at: Node3D) -> void:
	if not at.is_inside_tree():
		return
	var root: Node = at.get_tree().current_scene
	if root == null:
		return
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.82, 0.55)
	l.light_energy = 2.6
	l.omni_range = 7.0
	l.omni_attenuation = 1.6
	l.shadow_enabled = false
	root.add_child(l)
	var fwd := -at.global_basis.z
	l.global_position = at.global_position + Vector3.UP * 1.45 + fwd * 0.8
	var t := l.create_tween()
	t.tween_property(l, "light_energy", 0.0, 0.07)
	t.tween_callback(l.queue_free)
