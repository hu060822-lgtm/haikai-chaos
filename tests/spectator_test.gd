extends SceneTree
## 觀戰 (C15): dead in 預算戰, watch the living. A host alone with bots (three a side):
## we die in the fight, the death screen comes up, F goes to the spectator (a living
## teammate, over their shoulder, the gun's own picture hidden), clicks change who we
## watch, F goes back to the death screen, the spectator takes over by itself after the
## replay, it moves on when the watched one dies, and the next round puts us back in our
## own eyes.
##   godot --headless --path . --script res://tests/spectator_test.gd -- [port]

var failures := 0
var port := NetSession.PORT + 22


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and not args[0].begins_with("--"):
		port = int(args[0])
	change_scene_to_file("res://scenes/main.tscn")
	await _until(func() -> bool: return main() != null and main().is_node_ready(), 5.0)
	await _match()
	print("SPECTATOR TESTS: %s" % ("PASS" if failures == 0 else "%d FAILED" % failures))
	quit(1 if failures > 0 else 0)


func check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		failures += 1


func main() -> Main:
	return root.get_node_or_null("Main") as Main


func _until(cond: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() / 1000.0 + seconds
	while Time.get_ticks_msec() / 1000.0 < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _match() -> void:
	var m := main()
	check(m.net.host(port) == OK, "opened a room")
	m.net.set_config("team_size", 3)
	m.net.set_config("mode", "rounds")
	m.net.set_config("rounds", 3)
	m.net.start_match()
	var started := await _until(func() -> bool: return main() != m and main().team_match != null and main().team_match.running, 15.0)
	check(started, "the match started")
	if not started:
		return
	m = main()
	var tm := m.team_match
	var rules := tm.rules
	tm.bots_passive = true
	for b in tm.bots():
		b.passive = true
	var me := m.player
	check(m.spectator != null and not m.spectator.active, "a team match has a spectator, idle while alive")
	await _until(func() -> bool: return rules.phase == "build", 3.0)
	rules.phase_left = 0.05
	await _until(func() -> bool: return rules.phase == "fight", 2.0)
	var mates := []
	for b in tm.bots():
		if b.team == me.team:
			mates.append(b)
		b.health = 1.0e9
	check(mates.size() == 2, "two teammates")
	me.health = 1.0
	me._apply_damage(50.0, {"attacker": null, "attacker_name": "x", "team": 1 - me.team, "damage": 50.0}, false)
	var up := await _until(func() -> bool: return m.death.visible, 2.0)
	check(up and not me.alive, "we die: the death screen")
	check(m.spectator.candidates().size() == 2 and m.spectator.candidates()[0].team == me.team, "teammates come first")
	m._spectate()
	await _wait(0.2)
	var sp := m.spectator
	check(sp.active and sp.camera.current and not m.death.visible, "F: watching %s" % str(sp.target.display_name))
	check(sp.bar().visible, "the bar says who")
	check(not me.get("_weapon_layer").visible, "our first-person gun is hidden")
	var head: Vector3 = sp.target.global_position + Vector3(0, Spectator.HEAD, 0)
	var d := sp.camera.global_position.distance_to(head)
	check(d > 0.3 and d < 4.5, "the camera rides over their shoulder (%.1f m from the head)" % d)
	var first = sp.target
	sp.cycle(1)
	check(sp.target != first and sp.target in mates, "a click goes to the other teammate")
	sp.cycle(-1)
	check(sp.target == first, "and back")
	sp.back_requested.emit()
	await _wait(0.1)
	check(not sp.active and m.death.visible and me.camera.current, "F again: back to the death screen")
	var auto := await _until(func() -> bool: return sp.active, Main.SPECTATE_AFTER + 1.5)
	check(auto and not m.death.visible, "the spectator takes over by itself after the replay")
	# The watched one dies: on to the next.
	var watched = sp.target
	watched.health = 1.0
	watched._damage(50.0, {"attacker": null, "attacker_name": "x", "team": 1 - me.team, "damage": 50.0})
	await _until(func() -> bool: return not watched.alive, 1.0)
	var moved := await _until(func() -> bool: return sp.target != watched, Spectator.NEXT_AFTER_DEATH + 1.0)
	check(moved and sp.target != null and sp.target.alive, "when they fall, on to %s" % str(sp.target.display_name if sp.target != null else "?"))
	# Next round: our own eyes again.
	rules._round_over(1 - me.team, "test")
	var next := await _until(func() -> bool: return rules.round_no == 2 and me.alive, RoundRules.END_PAUSE + 4.0)
	check(next, "round 2: alive again")
	await _wait(0.1)
	check(not sp.active and me.camera.current and me.get("_weapon_layer").visible and not sp.bar().visible, "the spectator stops, our camera and gun are back")
	m.net.leave()
