class_name GunAudio
## C16 手感: the guns' voices. Every shot is built from layers, synthesised once and cached
## (there are still no recordings in the project):
##
##   crack   a few milliseconds of bright noise: the muzzle blast's edge
##   body    a falling, saturated low sweep plus low noise: the boom you feel
##   mech    the action working (three inharmonic pings), a few tens of ms later
##   tail    soft low-passed noise: the space answering
##
## Each weapon class (PrintFx.weapon_class) has its own recipe and VARIANTS takes, so a
## burst never repeats the same sample. Heard from far away (FAR m and more) a shot is
## another sound: no crack, no action, a dull thump with a long tail, arriving late (the
## speed of sound). Shots under a roof go through the ROOM bus (a reverb), so a
## warehouse rings and a yard doesn't. Plus the small things: brass hitting the floor after
## your own shots, the crack and whiz of a round passing close to your head, and the hit,
## headshot and kill confirms.

const RATE := 32000
const VARIANTS := 4
const FAR := 38.0
const SOUND_SPEED := 343.0
const ROOM := "SFXRoom"
## A round passing closer than this to your head is heard.
const WHIZ_RADIUS := 2.6

## crack (gain, decay /s), body (start Hz, end Hz, decay /s, gain), drive (saturation),
## mech (delay s, gain, base Hz), tail (seconds, gain), length s.
const RECIPES := {
	"rapid": {"crack": [0.55, 420.0], "body": [170.0, 70.0, 26.0, 0.9], "drive": 2.6,
		"mech": [0.028, 0.16, 2300.0], "tail": [0.32, 0.16], "len": 0.42},
	"heavy": {"crack": [0.75, 300.0], "body": [105.0, 38.0, 11.0, 1.0], "drive": 3.4,
		"mech": [0.06, 0.22, 1500.0], "tail": [0.7, 0.24], "len": 0.85},
	"precise": {"crack": [0.95, 520.0], "body": [190.0, 55.0, 14.0, 0.85], "drive": 3.0,
		"mech": [0.11, 0.26, 2700.0], "tail": [0.8, 0.22], "len": 0.95},
	"odd": {"crack": [0.35, 220.0], "body": [620.0, 210.0, 16.0, 0.6], "drive": 1.6,
		"mech": [0.04, 0.2, 3600.0], "tail": [0.45, 0.18], "len": 0.6},
	"quiet": {"crack": [0.25, 700.0], "body": [260.0, 120.0, 42.0, 0.45], "drive": 1.2,
		"mech": [0.022, 0.32, 2600.0], "tail": [0.12, 0.05], "len": 0.22},
}

## Its own dice, so sounds and debris never shift the game's seeded randomness.
static var _fx_rng := RandomNumberGenerator.new()
static var _cache := {}
static var _buses := false


static func _wav(s: PackedFloat32Array, top := 0.95) -> AudioStreamWAV:
	var peak := 0.001
	for v in s:
		peak = maxf(peak, absf(v))
	var g := top / peak
	var data := PackedByteArray()
	data.resize(s.size() * 2)
	for i in s.size():
		data.encode_s16(i * 2, int(clampf(s[i] * g, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w


## One take of a class's shot, near or far.
static func shot_stream(klass: String, variant: int, far: bool) -> AudioStreamWAV:
	var key := "%s/%d/%s" % [klass, variant, far]
	if _cache.has(key):
		return _cache[key]
	var r: Dictionary = RECIPES.get(klass, RECIPES.rapid)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var pitch := rng.randf_range(0.93, 1.07)
	var length := float(r.len) * (1.6 if far else 1.0)
	var n := int(length * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var crack: Array = r.crack
	var body: Array = r.body
	var mech: Array = r.mech
	var tail: Array = r.tail
	var drive := float(r.drive)
	var phase := 0.0
	var lo := 0.0
	var lo2 := 0.0
	var hp_prev := 0.0
	var tail_lp := 0.0
	var m_freq := [float(mech[2]) * pitch, float(mech[2]) * 1.63 * pitch, float(mech[2]) * 2.71 * pitch]
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		var attack := minf(t * 4000.0, 1.0)
		var v := 0.0
		# body: a falling sweep with low noise under it, driven into saturation.
		var f := lerpf(float(body[0]), float(body[1]), minf(t / 0.12, 1.0)) * pitch
		phase += TAU * f / RATE
		lo = lerpf(lo, noise, 0.06)
		var b := (sin(phase) * 0.8 + lo * 1.6) * exp(-t * float(body[2]) * (0.8 if far else 1.0)) * float(body[3])
		v += tanh(b * drive) / tanh(drive) * attack
		if not far:
			# crack: high-passed noise, gone in a few milliseconds.
			var hp := noise - hp_prev
			hp_prev = noise
			v += hp * float(crack[0]) * exp(-t * float(crack[1])) * attack
			# mech: the action, a little later.
			var mt := t - float(mech[0])
			if mt > 0.0:
				var ping := 0.0
				for k in 3:
					ping += sin(TAU * float(m_freq[k]) * mt) / (k + 1)
				v += ping * float(mech[1]) * exp(-mt * 95.0)
		# tail: the space.
		tail_lp = lerpf(tail_lp, noise, 0.12 if not far else 0.05)
		v += tail_lp * float(tail[1]) * (1.6 if far else 1.0) * exp(-t * 3.0 / maxf(float(tail[0]) * (1.8 if far else 1.0), 0.05)) * minf(t * 60.0, 1.0)
		s[i] = v
	if far:
		# Far away the highs are gone: two gentle low-passes over everything.
		for i in n:
			lo2 = lerpf(lo2, s[i], 0.09)
			s[i] = lo2
		for i in n:
			lo2 = lerpf(lo2, s[i], 0.18)
			s[i] = lo2
	var w := _wav(s, 0.5 if far else 0.95)
	_cache[key] = w
	return w


## Brass on the floor: two or three small bounces.
static func casing_stream(variant: int) -> AudioStreamWAV:
	var key := "casing/%d" % variant
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + variant
	var n := int(0.5 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var base := rng.randf_range(3400.0, 4600.0)
	var hits := [0.0, rng.randf_range(0.08, 0.12), rng.randf_range(0.17, 0.24)]
	for h in hits.size():
		var at := int(float(hits[h]) * RATE)
		var g: float = [1.0, 0.55, 0.3][h]
		for i in range(at, mini(at + int(0.12 * RATE), n)):
			var t := float(i - at) / RATE
			s[i] += (sin(TAU * base * t) + 0.6 * sin(TAU * base * 2.32 * t) + 0.3 * sin(TAU * base * 3.9 * t)) * g * exp(-t * 60.0)
	var w := _wav(s)
	_cache[key] = w
	return w


## A round going past: a short supersonic snap, then a falling whistle.
static func whiz_stream(variant: int) -> AudioStreamWAV:
	var key := "whiz/%d" % variant
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 313 + variant
	var n := int(0.24 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var bp := 0.0
	var bp2 := 0.0
	var prev := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		var snap := (noise - prev) * exp(-t * 900.0)
		prev = noise
		var centre := lerpf(0.5, 0.12, t / 0.24)
		bp = lerpf(bp, noise, centre)
		bp2 = lerpf(bp2, bp, centre)
		var whistle := (bp - bp2) * 2.5 * sin(PI * minf(t / 0.2, 1.0))
		s[i] = snap * 0.9 + whistle
	var w := _wav(s)
	_cache[key] = w
	return w


## The confirms: "hit" (a dry tick), "head" (a bright ring with a crunch), "kill" (two
## rising notes over a low drop).
static func confirm_stream(id: String) -> AudioStreamWAV:
	var key := "confirm/" + id
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var length: float = {"hit": 0.08, "head": 0.32, "kill": 0.55, "hurt": 0.3}.get(id, 0.1)
	var n := int(float(length) * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lo := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		var v := 0.0
		match id:
			"hit":
				v = sin(TAU * 1900.0 * t) * exp(-t * 70.0) + noise * 0.3 * exp(-t * 300.0)
			"head":
				v = (sin(TAU * 3100.0 * t) + 0.5 * sin(TAU * 4650.0 * t) + 0.25 * sin(TAU * 6900.0 * t)) * exp(-t * 14.0) * 0.7
				lo = lerpf(lo, noise, 0.3)
				v += lo * exp(-t * 60.0) * 1.2
			"hurt":
				lo = lerpf(lo, noise, 0.04)
				v = sin(TAU * lerpf(95.0, 50.0, minf(t / 0.2, 1.0)) * t) * exp(-t * 13.0) + lo * 2.0 * exp(-t * 20.0)
			"kill":
				var note := 880.0 if t < 0.09 else 1318.5
				var nt := t if t < 0.09 else t - 0.09
				v = (sin(TAU * note * t) + 0.3 * sin(TAU * note * 2.0 * t)) * exp(-nt * 9.0) * 0.6
				v += sin(TAU * lerpf(110.0, 45.0, minf(t / 0.3, 1.0)) * t) * exp(-t * 7.0) * 0.8
		s[i] = v
	var w := _wav(s)
	_cache[key] = w
	return w


## Handling: "mag_out" (a click and a slide), "mag_in" (a hard clack), "rack" (the bolt
## or slide going back and slamming home).
static func handling_stream(id: String) -> AudioStreamWAV:
	var key := "handle/" + id
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var clicks: Array = {"mag_out": [[0.0, 2600.0, 1.0], [0.05, 900.0, 0.4]],
		"mag_in": [[0.0, 1800.0, 1.0], [0.012, 3400.0, 0.7]],
		"rack": [[0.0, 2200.0, 0.8], [0.14, 1500.0, 1.0], [0.155, 3900.0, 0.6]]}.get(id, [[0.0, 2000.0, 1.0]])
	var n := int(0.3 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lo := 0.0
	for c in clicks:
		var at := int(float(c[0]) * RATE)
		for i in range(at, mini(at + int(0.09 * RATE), n)):
			var t := float(i - at) / RATE
			lo = lerpf(lo, rng.randf_range(-1.0, 1.0), 0.35)
			s[i] += (sin(TAU * float(c[1]) * t) * 0.6 + sin(TAU * float(c[1]) * 1.47 * t) * 0.3 + lo) * float(c[2]) * exp(-t * 70.0)
	var w := _wav(s, 0.8)
	_cache[key] = w
	return w


## The reverb bus for shots under a roof (made once, next to Music's buses).
static func ensure_buses() -> void:
	if _buses:
		return
	_buses = true
	if AudioServer.get_bus_index("SFX") < 0:
		return
	if AudioServer.get_bus_index(ROOM) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, ROOM)
		AudioServer.set_bus_send(i, "SFX")
		var verb := AudioEffectReverb.new()
		verb.room_size = 0.62
		verb.damping = 0.55
		verb.wet = 0.32
		verb.dry = 0.9
		verb.spread = 0.8
		verb.predelay_msec = 18.0
		AudioServer.add_bus_effect(i, verb)


## Make the common sounds now (a match is loading) so the first shot doesn't hitch.
static func warm() -> void:
	ensure_buses()
	for k in RECIPES:
		for v in VARIANTS:
			shot_stream(k, v, false)
			shot_stream(k, v, true)
	for id in ["hit", "head", "kill", "hurt"]:
		confirm_stream(id)
	for v in 3:
		casing_stream(v)
		whiz_stream(v)
	for id in ["mag_out", "mag_in", "rack"]:
		handling_stream(id)


static func _listener(at: Node) -> Camera3D:
	var vp := at.get_viewport()
	return vp.get_camera_3d() if vp != null else null


## Is `pos` under a roof? (A ray straight up finds the ceiling.)
static func indoors(world: World3D, pos: Vector3) -> bool:
	if world == null:
		return false
	var space := world.direct_space_state
	if space == null:
		return false
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.5, pos + Vector3.UP * 16.0)
	q.collision_mask = 1
	return not space.intersect_ray(q).is_empty()


## A shot of `klass` fired at `at`: near or far, in a room or not, a fresh take.
static func shot(at: Node3D, klass: String, quiet := false) -> void:
	if not at.is_inside_tree():
		return
	ensure_buses()
	var k := "quiet" if quiet else (klass if RECIPES.has(klass) else "rapid")
	var cam := _listener(at)
	var dist := cam.global_position.distance_to(at.global_position) if cam != null else 0.0
	var far := dist >= FAR and k != "quiet"
	var p := AudioStreamPlayer3D.new()
	p.stream = shot_stream(k, _fx_rng.randi() % VARIANTS, far)
	p.volume_db = -3.0 if not quiet else -10.0
	p.unit_size = 14.0 if not far else 30.0
	p.max_distance = 180.0 if not quiet else 45.0
	p.attenuation_filter_cutoff_hz = 9000.0 if not far else 2500.0
	p.attenuation_filter_db = -12.0
	p.pitch_scale = _fx_rng.randf_range(0.97, 1.03)
	var room := indoors(at.get_world_3d(), at.global_position)
	p.bus = ROOM if room and AudioServer.get_bus_index(ROOM) >= 0 else "SFX"
	var root: Node = at.get_tree().current_scene
	(root if root != null else at.get_tree().root).add_child(p)
	p.global_position = at.global_position
	p.finished.connect(p.queue_free)
	# Far away the sound comes late.
	var late := minf(dist / SOUND_SPEED, 0.45) if far else 0.0
	if late > 0.02:
		at.get_tree().create_timer(late).timeout.connect(func() -> void:
			if is_instance_valid(p):
				p.play())
	else:
		p.play()


## Brass from our own gun, a moment after the shot.
static func casing(at: Node3D, delay := 0.38) -> void:
	if not at.is_inside_tree():
		return
	var pos := at.global_position
	var tree := at.get_tree()
	tree.create_timer(delay).timeout.connect(func() -> void:
		if tree.current_scene == null:
			return
		var p := AudioStreamPlayer3D.new()
		p.stream = casing_stream(_fx_rng.randi() % 3)
		p.volume_db = -20.0
		p.max_distance = 14.0
		p.pitch_scale = _fx_rng.randf_range(0.92, 1.1)
		p.bus = "SFX"
		tree.current_scene.add_child(p)
		p.global_position = pos + Vector3(_fx_rng.randf_range(0.3, 0.7), 0.0, _fx_rng.randf_range(-0.3, 0.3))
		p.play()
		p.finished.connect(p.queue_free))


## Where a round from `from` to `to` passes the listener: the whiz, if close and not ours.
static func near_miss(world: Node, from: Vector3, to: Vector3) -> void:
	if world == null or not world.is_inside_tree():
		return
	var cam := _listener(world)
	if cam == null:
		return
	var ear := cam.global_position
	if ear.distance_to(from) < 3.0:
		return
	var seg := to - from
	var len2 := seg.length_squared()
	if len2 < 0.01:
		return
	var k := clampf((ear - from).dot(seg) / len2, 0.0, 1.0)
	if k <= 0.02 or k >= 0.98:
		return
	var close := from + seg * k
	var d := close.distance_to(ear)
	if d > WHIZ_RADIUS:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = whiz_stream(_fx_rng.randi() % 3)
	p.volume_db = lerpf(-2.0, -14.0, d / WHIZ_RADIUS)
	p.max_distance = 20.0
	p.pitch_scale = _fx_rng.randf_range(0.9, 1.15)
	p.bus = "SFX"
	var root: Node = world.get_tree().current_scene
	(root if root != null else world).add_child(p)
	p.global_position = close
	p.play()
	p.finished.connect(p.queue_free)


## Our own gun's handling, flat and quiet.
static func handle(tree: SceneTree, id: String) -> void:
	if tree == null or tree.current_scene == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = handling_stream(id)
	p.volume_db = -15.0
	p.pitch_scale = _fx_rng.randf_range(0.95, 1.05)
	p.bus = "SFX"
	tree.current_scene.add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


## A confirm, flat (not positional).
static func confirm(tree: SceneTree, id: String, volume_db := -6.0, pitch := 1.0) -> void:
	if tree.current_scene == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = confirm_stream(id)
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.bus = "SFX"
	tree.current_scene.add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
