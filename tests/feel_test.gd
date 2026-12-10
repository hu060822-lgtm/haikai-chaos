extends SceneTree
## C16 手感: the layered gun voices (every class, near and far, the takes differ), the
## confirms, brass and whiz sounds; the spray patterns (same gun, same pattern; the first
## rounds climb; a new part, a new pattern); and the impacts (holes capped).
##   godot --headless --path . --script res://tests/feel_test.gd

var failures := 0


func _init() -> void:
	_audio()
	_recoil()
	await _impacts()
	print("FEEL TESTS: %s" % ("PASS" if failures == 0 else "%d FAILED" % failures))
	quit(1 if failures > 0 else 0)


func check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		failures += 1


func _audio() -> void:
	var t0 := Time.get_ticks_msec()
	GunAudio.warm()
	var ms := Time.get_ticks_msec() - t0
	check(ms < 8000, "warming the common sounds takes %d ms" % ms)
	var ok := true
	for k in GunAudio.RECIPES:
		for far in [false, true]:
			var w := GunAudio.shot_stream(k, 1, far)
			ok = ok and w.data.size() > 2000 and w.get_length() > 0.1
	check(ok, "every class has a near and a far shot")
	check(GunAudio.shot_stream("rapid", 0, false).data != GunAudio.shot_stream("rapid", 1, false).data, "two takes of one shot differ")
	check(GunAudio.shot_stream("heavy", 0, true).get_length() > GunAudio.shot_stream("heavy", 0, false).get_length(), "far shots ring longer")
	check(GunAudio.shot_stream("quiet", 0, false).get_length() < GunAudio.shot_stream("precise", 0, false).get_length(), "a suppressed shot is short")
	for id in ["hit", "head", "kill", "hurt"]:
		check(GunAudio.confirm_stream(id).data.size() > 500, "the %s confirm" % id)
	check(GunAudio.casing_stream(0).data.size() > 500 and GunAudio.whiz_stream(0).data.size() > 500, "brass and whiz sounds")
	GunAudio.ensure_buses()
	check(AudioServer.get_bus_index(GunAudio.ROOM) >= 0 or AudioServer.get_bus_index("SFX") < 0, "the room reverb bus exists (when SFX does)")


func _recoil() -> void:
	var a := Arsenal.STARTER.duplicate(true)
	var p1 := RecoilPattern.preview(a, 20)
	var p2 := RecoilPattern.preview(a, 20)
	check(p1 == p2, "the same gun kicks the same way")
	var climb_early := p1[RecoilPattern.CLIMB - 1].y / RecoilPattern.CLIMB
	var climb_late := (p1[19].y - p1[RecoilPattern.CLIMB - 1].y) / (20 - RecoilPattern.CLIMB)
	check(climb_early > climb_late, "the first rounds climb hardest (%.2f > %.2f a round)" % [climb_early, climb_late])
	check(absf(p1[2].x) < 1.0, "the first rounds go nearly straight up (%.2f)" % p1[2].x)
	var sideways := 0.0
	for i in range(8, 20):
		sideways = maxf(sideways, absf(p1[i].x - p1[i - 1].x))
	check(sideways > 0.3, "a long spray wanders sideways")
	var frames := Arsenal.FRAMES.keys()
	var b := {"frame": frames[3], "parts": {}, "tune": {}}
	check(RecoilPattern.preview(b, 12) != RecoilPattern.preview({"frame": frames[5], "parts": {}, "tune": {}}, 12), "another gun, another pattern")


func _impacts() -> void:
	var world := Node3D.new()
	root.add_child(world)
	await process_frame
	for i in ImpactFx.MAX_HOLES + 20:
		ImpactFx.hit(world, Vector3(i * 0.1, 1, 0), Vector3.BACK, "rapid", false)
	await process_frame
	var holes := 0
	for c in world.get_children():
		if c is MeshInstance3D and not c.is_queued_for_deletion():
			holes += 1
	check(holes <= ImpactFx.MAX_HOLES, "bullet holes are capped (%d)" % holes)
	var parts := 0
	for c in world.get_children():
		if c is GPUParticles3D:
			parts += 1
	check(parts > 0, "impacts throw dust and chips")
	ImpactFx.hit(world, Vector3.ZERO, Vector3.UP, "heavy", true)
	world.queue_free()
