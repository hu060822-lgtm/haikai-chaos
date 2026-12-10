extends SceneTree
## 超規卡 (C11): the cards on their own (every card on every frame, cleaning, the
## resonances, the trade resonance halving prices, the card-only effects), then a real
## match: a host alone with bots in card mode, which since C15 is the deathmatch (no
## rounds, no money). The opening pick, a reroll, bots picking, cards kept through a new
## gun from the bench, a kill stealing a card (and the feed line), a death dealing a new
## hand that holds the respawn, the random pick when time runs out, watching the living
## while dead, and the 規則卡 reworked for the deathmatch.
##   godot --headless --path . --script res://tests/cards_test.gd -- [port]

var failures := 0
var port := NetSession.PORT + 14


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and not args[0].begins_with("--"):
		port = int(args[0])
	_cards()
	change_scene_to_file("res://scenes/main.tscn")
	await _until(func() -> bool: return main() != null and main().is_node_ready(), 5.0)
	await _match()
	print("CARDS TESTS: %s" % ("PASS" if failures == 0 else "%d FAILED" % failures))
	quit(1 if failures > 0 else 0)


func _map_arg() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			return a.substr(6)
	return ""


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


func _cards() -> void:
	var kinds := Augments.counts(Augments.CARDS.keys())
	check(Augments.CARDS.size() == 100, "%d cards (槍 %d／身法 %d／交易 %d／規則 %d)" % [Augments.CARDS.size(), kinds.gun, kinds.move, kinds.trade, kinds.rule])
	var trades_priced := true
	for id in Augments.CARDS:
		var c: Dictionary = Augments.CARDS[id]
		if c.kind == "trade" and not c.has("cost"):
			trades_priced = false
	check(trades_priced, "every trade card says its price")
	# Every card on every frame: sane numbers.
	var bad := []
	for f in Arsenal.FRAMES:
		for id in Augments.CARDS:
			var s := Arsenal.stats({"frame": f, "parts": {}, "tune": {}, "cards": [id]})
			if int(s.mag) < 1 or float(s.rate) <= 0.0 or float(s.damage) <= 0.0 or float(s.reload) <= 0.0 \
					or not (s.cards as Array) == [id]:
				bad.append("%s+%s" % [f, id])
	check(bad.is_empty(), "every card fits every frame with sane stats %s" % str(bad.slice(0, 4)))
	var base := Arsenal.stats(Arsenal.STARTER)
	var b := Augments.stamp(Arsenal.STARTER, ["deep_pockets", "nope", "deep_pockets", "bounce_rounds"])
	check(b.cards == ["deep_pockets", "bounce_rounds"], "stamping drops unknown and repeated cards")
	check(Arsenal.clean(b).get("cards", []) == b.cards, "cards survive Arsenal.clean")
	check(Weapon.version_of(b) == Weapon.version_of(Arsenal.STARTER), "cards don't make a new gun version")
	var s := Arsenal.stats(b)
	check(int(s.mag) == int(base.mag) * 2 and int(s.effects.get("ricochet", 0)) == 2, "deep pockets doubles the magazine, bounce adds two ricochets")
	check(Augments.stamp(b, []).has("cards") == false, "an empty hand takes the cards off")
	# Resonances.
	var guns := ["bounce_rounds", "needle", "arc_link"]
	check(Augments.resonances(guns) == ["gun"], "three gun cards light the gun resonance")
	var g := Arsenal.stats(Augments.stamp(Arsenal.STARTER, guns))
	check(int(g.effects.ricochet) == 3 and g.effects.get("pierce", false) and float(g.damage) > float(base.damage),
		"異形化: one more bounce, pierce, more damage")
	var moves := ["featherweight", "third_dash", "spring_legs"]
	var mv := Arsenal.stats(Augments.stamp(Arsenal.STARTER, moves))
	check(is_equal_approx(Player.mobility_of(mv), 1.15 * 1.1) and int(mv.effects.extra_dash) == 2, "無重力: faster and two extra dashes")
	var brute := Arsenal.stats(Augments.stamp(Arsenal.STARTER, ["brute"]))
	check(brute.effects.get("no_aim", false), "莽夫 can't aim")
	var soft := Arsenal.stats(Augments.stamp(Arsenal.STARTER, ["brute", "last_word", "tank"]))
	check(not soft.effects.has("no_aim"), "債務重組 lifts 莽夫's no-aim")
	var hard := Arsenal.stats(Augments.stamp(Arsenal.STARTER, ["last_word"]))
	check(int(soft.mag) > int(hard.mag), "債務重組 halves 遺言's smaller magazine (%d > %d)" % [soft.mag, hard.mag])
	check(Player.mobility_of(soft) > 0.82 and Player.mobility_of(soft) < 1.0, "債務重組 halves 鐵皮's slow (%.2f)" % Player.mobility_of(soft))
	# The card-only defence and the referee's count agree.
	var tank := Arsenal.stats(Augments.stamp(Arsenal.STARTER, ["tank"]))
	check(is_equal_approx(Augments.taken(100.0, tank.effects), 65.0), "鐵皮 takes 65 of 100")
	var j := HitJudge.new()
	j.spawned("p9")
	j.took("p9", 100.0, tank.effects, {}, 0.0)
	check(is_equal_approx(float(j.ledger.p9), 35.0), "the host's ledger counts 鐵皮 too")
	var one := Arsenal.stats(Augments.stamp(Arsenal.STARTER, ["one_and_done"]))
	check(int(one.mag) == 1, "一發入魂 leaves one round")
	# C11.1: cards that change what the gun is.
	var gren := Arsenal.stats(Augments.stamp(Arsenal.STARTER, ["grenadier"]))
	check(gren.kind == "lob" and gren.effects.has("explode"), "榴彈化 turns the revolver into a grenade launcher")
	var auto := Arsenal.stats(Augments.stamp(Arsenal.STARTER, ["full_auto"]))
	check(auto.modes[0] == "auto" and auto.auto, "全自動化 makes any gun hold-to-fire")
	check(Arsenal.stats(Augments.stamp(Arsenal.STARTER, ["railgun"])).kind == "charge", "電磁砲 charges")
	check(Augments.resonances(["bounce_rounds", "needle", "chameleon"]) == ["gun"], "百變 counts toward every resonance")
	var air := Arsenal.stats(Augments.stamp(Arsenal.STARTER, ["double_jump", "triple_jump", "moonwalk"]))
	check(int(air.effects.air_jump) == 3 and is_equal_approx(float(air.effects.gravity), 0.6), "air jumps add up, gravity multiplies")
	# Offers never repeat a held card.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var held := Augments.CARDS.keys().slice(0, 40)
	var ok := true
	for i in 50:
		for id in Augments.offer(rng, held, 3):
			ok = ok and not id in held
	check(ok, "a hand never holds a card you already have")


func _kill(tm: TeamMatch, id: String) -> void:
	var me := main().player
	tm.send_hit(id, {"attacker": me, "attacker_name": me.display_name, "team": me.team, "damage": 500.0, "zone": "body",
		"dir": Vector3(0, 0, -1), "distance": 10.0, "gun_name": me.weapon.name, "build": me.weapon.build.duplicate(true),
		"effects": {}, "moves": [], "version": me.weapon.version, "zone_hit": true})


func _match() -> void:
	var m := main()
	check(m.net.host(port) == OK, "opened a room")
	if _map_arg() != "":
		m.net.set_config("map", _map_arg())
	m.net.set_config("team_size", 2)
	m.net.set_config("mode", "cards")
	m.net.set_config("score", 500)
	m.net.start_match()
	var started := await _until(func() -> bool: return main() != m and main().team_match != null and main().team_match.running, 15.0)
	check(started, "the match started")
	if not started:
		return
	m = main()
	var tm := m.team_match
	var rules := tm.card_rules
	check(rules != null and tm.rules == null, "card mode runs CardRules on the deathmatch (no rounds)")
	tm.bots_passive = true
	for b in tm.bots():
		b.passive = true
	var me := m.player
	me.health = 1.0e9
	var up := await _until(func() -> bool: return rules.picking(), 3.0)
	check(up, "the match opens with the card pick")
	check(rules.my_offer.size() == Augments.OFFER, "a hand of %d" % Augments.OFFER)
	check(m.mouse_free() and not me.input_enabled, "the cursor is out and the player waits while picking")
	var bots_ok := true
	for b in tm.bots():
		bots_ok = bots_ok and rules.cards_of(b.id).size() >= 1 and (b.weapon.build.get("cards", []) as Array).size() >= 1
	check(bots_ok, "every bot picked a card and carries it")
	# Reroll.
	var first := rules.my_offer.duplicate()
	var clock := rules.pick_left
	rules._ask_reroll()
	await _until(func() -> bool: return rules.my_offer != first, 1.0)
	check(rules.my_offer != first and rules.my_rerolls == CardRules.REROLLS - 1, "a reroll deals a new hand (%d left)" % rules.my_rerolls)
	check(rules.pick_left <= clock, "and the clock keeps running")
	var pick := str(rules.my_offer[0])
	rules._ask_pick(pick)
	await _until(func() -> bool: return pick in rules.my_cards(), 1.0)
	await _wait(0.1)
	check(rules.my_cards() == [pick], "the pick is ours: %s" % Augments.card(pick).name)
	check((me.weapon.build.get("cards", []) as Array) == [pick], "and on the gun")
	check(not rules.picking() and me.input_enabled, "the picker closes and play resumes")
	check(rules.strip.get_child_count() >= 1, "the card shows on the HUD strip")
	# A new gun (as from the bench) keeps the cards.
	var other := ""
	for id in Arsenal.FRAMES:
		if id != me.weapon.build.frame:
			other = id
			break
	me.equip({"frame": other, "parts": {}, "tune": {}}, "新槍")
	await _wait(0.1)
	check(me.weapon.build.frame == other and (me.weapon.build.get("cards", []) as Array) == [pick], "a new gun keeps the cards")
	# Kill an enemy: take its card, it gets a new hand (a bot picks at once).
	var enemies := []
	for b in tm.bots():
		if b.team != me.team:
			enemies.append(b)
	var victim: Bot = enemies[0]
	var their := rules.cards_of(victim.id).duplicate()
	var feed_before := m.hud.feed.get_child_count()
	var score_before := int(tm.scores[me.team])
	_kill(tm, victim.id)
	await _until(func() -> bool: return not victim.alive, 1.0)
	await _wait(0.2)
	check(int(tm.scores[me.team]) > score_before, "the kill scores like 改版死鬥 (%d -> %d)" % [score_before, tm.scores[me.team]])
	var stole := false
	for c in their:
		if c in rules.my_cards() and str(c) != pick:
			stole = true
	check(stole or their == [pick], "the kill took a card from %s (%s -> ours %s)" % [victim.display_name, str(their), str(rules.my_cards())])
	if stole:
		check(m.hud.feed.get_child_count() >= feed_before + 2, "the kill feed shows the kill and the steal")
	check(rules.cards_of(victim.id).size() >= their.size(), "the victim got a new card for dying (%d -> %d)" % [their.size(), rules.cards_of(victim.id).size()])
	var back := await _until(func() -> bool: return victim.alive, TeamMatch.RESPAWN + 2.0)
	check(back, "the bot respawns (a deathmatch)")
	await _rules(tm, rules, enemies)
	# Our death: a new hand while we wait; it holds the respawn; spectate meanwhile.
	await _until(func() -> bool: return enemies[0].alive and enemies[1].alive, TeamMatch.RESPAWN + 2.0)
	var held := rules.my_cards().size()
	me.health = 1.0
	me._apply_damage(50.0, {"attacker": enemies[0], "attacker_id": enemies[0].id, "attacker_name": "x", "team": enemies[0].team, "damage": 50.0}, false)
	var dealt := await _until(func() -> bool: return rules.picking(), 2.0)
	check(dealt or held >= Augments.MAX_CARDS, "dying deals us a hand to pick while we wait")
	await _wait(TeamMatch.RESPAWN + 0.2)
	m._respawn()
	await _wait(0.1)
	check(not me.alive, "no respawn while the pick is open")
	var spect := await _until(func() -> bool: return m.death.visible, 2.0)
	check(spect, "the death screen is up")
	m._spectate()
	await _wait(0.2)
	check(m.spectator.active and m.spectator.camera.current and not m.death.visible, "F on the death screen: watching %s" % str(m.spectator.target.display_name if m.spectator.target != null else "?"))
	var n := rules.my_cards().size()
	var timed := await _until(func() -> bool: return not rules.picking(), CardRules.DEATH_PICK + 1.0)
	check(timed and rules.my_cards().size() == n + 1, "no pick in time: one at random (%d -> %d)" % [n, rules.my_cards().size()])
	var alive := await _until(func() -> bool: return me.alive, TeamMatch.AUTO_RESPAWN)
	check(alive, "then the respawn comes by itself")
	await _wait(0.1)
	check(not m.spectator.active and me.camera.current, "back in our own eyes")
	m.net.leave()


## The 規則卡 (C11.1, reworked for the deathmatch in C15), driven on the host directly.
func _rules(tm: TeamMatch, rules: CardRules, enemies: Array) -> void:
	var me := tm.my_id
	(rules.cards[me] as Array).clear()
	(rules.cards[me] as Array).append_array(["bounce_rounds"])
	var n := rules.my_cards().size()
	rules.offers[me] = ["gambler"]
	rules._host_pick(me, "gambler")
	await process_frame
	check(rules.my_cards().size() == n + 2 and not "gambler" in rules.my_cards(), "賭桌 turns into two random cards")
	n = rules.my_cards().size()
	rules.offers[me] = ["loan_shark"]
	rules._host_pick(me, "loan_shark")
	await process_frame
	check(rules.my_cards().size() == n + 1 + CardRules.LOAN_CARDS, "高利貸 gives %d cards at once (%s)" % [CardRules.LOAN_CARDS, str(rules.my_cards())])
	var a: Bot = enemies[0]
	var b: Bot = enemies[1]
	# 高利貸 on a victim: its death pays a card back.
	rules.cards[a.id] = ["loan_shark", "frost", "needle"]
	rules._sync.rpc(rules.cards, "", "", "")
	rules.on_death(a.id, {})
	check(rules.cards_of(a.id).size() >= 2 and "loan_shark" in rules.cards_of(a.id) and rules.cards_of(a.id).size() <= 3,
		"a death with 高利貸 costs a card (then a new pick): %s" % str(rules.cards_of(a.id)))
	# 慣竊: two cards from one kill.
	rules.cards[me] = ["thief"]
	var loot := []
	for id in Augments.CARDS:
		if Augments.kind_of(id) == "gun" and loot.size() < 2:
			loot.append(id)
	rules.cards[a.id] = loot.duplicate()
	rules.cards[b.id] = []
	rules._sync.rpc(rules.cards, "", "", "")
	await _until(func() -> bool: return a.alive, TeamMatch.RESPAWN + 2.0)
	_kill(tm, a.id)
	await _until(func() -> bool: return rules.my_cards().size() == 3, 1.5)
	var took := 0
	for c in loot:
		if c in rules.my_cards():
			took += 1
	check(took == 2, "慣竊 takes two cards with one kill (%s)" % str(rules.my_cards()))
	# 保險箱 + 怨靈: nothing taken, and we lose one.
	await _until(func() -> bool: return b.alive, TeamMatch.RESPAWN + 2.0)
	rules.cards[b.id] = ["insured", "grudge", "frost"]
	rules._sync.rpc(rules.cards, "", "", "")
	var before := rules.my_cards().size()
	_kill(tm, b.id)
	await _until(func() -> bool: return rules.my_cards().size() != before, 1.5)
	check(rules.my_cards().size() == before - 1 and "insured" in rules.cards_of(b.id) and "frost" in rules.cards_of(b.id), "保險箱 keeps the victim's cards, 怨靈 burns one of ours")
	# 賞金獵人: a point more a kill.
	check(rules.kill_bonus(me) == 0, "no bounty without the card")
	(rules.cards[me] as Array).append("bounty_hunter")
	check(rules.kill_bonus(me) == CardRules.BOUNTY, "賞金獵人: +%d a kill" % CardRules.BOUNTY)
	(rules.cards[me] as Array).erase("bounty_hunter")
