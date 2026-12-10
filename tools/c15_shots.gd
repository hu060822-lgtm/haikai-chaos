extends SceneTree
## C15 screenshots: the death screen with 觀戰, the spectator over a teammate's shoulder in
## 預算戰, the 超規卡 deathmatch lobby, and a card pick on the death screen.
##   xvfb-run godot --path . --rendering-driver opengl3 --script res://tools/c15_shots.gd -- <out_dir>

var out := "user://"


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	Settings.load_all()
	Settings.look = Faultprint.COUNTERFORM
	Faultprint.set_look(Settings.look)
	change_scene_to_file("res://scenes/main.tscn")
	await frames(10)
	var main := current_scene as Main
	NetSession.my_name = "luz"
	main.net.host(24761)
	main.net.set_config("mode", "rounds")
	main.net.set_config("team_size", 3)
	main.net.set_config("map", "yard")
	main.front_end.visible = false
	main.net.start_match()
	await create_timer(3.0).timeout
	main = current_scene as Main
	var tm := main.team_match
	tm.bots_passive = true
	for b in tm.bots():
		b.passive = true
	tm.rules.phase_left = 0.05
	await create_timer(1.0).timeout
	for b in tm.bots():
		b.frozen = false
		b.passive = true
	var enemy: Bot = null
	for b in tm.bots():
		if b.team != main.player.team:
			enemy = b
	await create_timer(2.0).timeout
	main.player.health = 1.0
	main.player._apply_damage(50.0, {"attacker": enemy, "attacker_id": enemy.id, "attacker_name": enemy.display_name,
		"team": enemy.team, "damage": 50.0, "gun_name": enemy.weapon.name, "build": enemy.weapon.build, "distance": 14.0}, false)
	await create_timer(1.2).timeout
	await shot("c15_death_screen")
	main._spectate()
	await create_timer(1.5).timeout
	await shot("c15_spectate_1")
	main.spectator.cycle(1)
	await create_timer(1.5).timeout
	await shot("c15_spectate_2")
	main.net.leave()
	await create_timer(1.0).timeout
	# The card deathmatch.
	main = current_scene as Main
	main.net.host(24762)
	main.net.set_config("mode", "cards")
	main.net.set_config("team_size", 3)
	main.net.set_config("map", "folded")
	main.front_end.visible = false
	main.lobby.open()
	await frames(10)
	await shot("c15_cards_lobby")
	main.net.start_match()
	await create_timer(3.0).timeout
	main = current_scene as Main
	tm = main.team_match
	tm.bots_passive = true
	for b in tm.bots():
		b.passive = true
	await create_timer(1.0).timeout
	await shot("c15_cards_open")
	var cr := tm.card_rules
	cr._ask_pick(str(cr.my_offer[0]))
	await create_timer(1.0).timeout
	for b in tm.bots():
		if b.team != main.player.team:
			enemy = b
	main.player.health = 1.0
	main.player._apply_damage(50.0, {"attacker": enemy, "attacker_id": enemy.id, "attacker_name": enemy.display_name,
		"team": enemy.team, "damage": 50.0, "gun_name": enemy.weapon.name, "build": enemy.weapon.build, "distance": 9.0}, false)
	await create_timer(1.2).timeout
	await shot("c15_cards_death_pick")
	quit()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("PRINT shot ", name)
