class_name CardRules
extends Node
## 超規卡 OVERRULE (C11; C15 moved it onto 改版死鬥): the team deathmatch (TeamMatch's
## respawns and its version scoring) with rule-breaking cards (Augments). No rounds, no
## money:
##
##   opening   when the match goes, everyone picks one of OFFER cards (OPEN_PICK s).
##   death     every death deals the victim a new hand (OFFER_BEHIND for the team behind
##             on score) to pick while waiting to respawn (DEATH_PICK s). REROLLS fresh
##             hands a match. Not picked in time? One of them at random. Cards stay for
##             the whole match and ride inside the gun (Augments.stamp), so the bench and
##             the referee see them too.
##   steal     a kill takes one card from the victim (one the killer doesn't have, while
##             the killer has room): the kill feed shows it under the kill. So dying gives
##             you cards and killing takes them: the leader is the one worth hunting.
##   resonance three cards of one kind light that kind's 共鳴.
##
## The host owns the cards: it deals the hands, takes the picks, decides the steals and
## sends everyone the whole table (_sync). Each machine keeps the cards on the guns it
## runs (its player; the host its bots), whatever path a new gun came by (bench, copied
## gun, respawn), and says so with the usual loadout message.
## Node path /root/Main/Match/Cards on every machine.

const REROLLS := 2
const OPEN_PICK := 12.0
## Picked before the auto respawn brings you back.
const DEATH_PICK := TeamMatch.AUTO_RESPAWN - 0.8
## 高利貸: cards at once.
const LOAN_CARDS := 2
## 賞金獵人: extra team points a kill.
const BOUNTY := 1

var tm: TeamMatch
## id -> [card ids] (the host's word; everyone gets copies).
var cards := {}
## Host: id -> the hand it may pick from now.
var offers := {}
## Host: id -> rerolls left.
var rerolls := {}
## Local: our hand (empty once picked), its clock.
var my_offer: Array = []
var my_rerolls := REROLLS
var pick_left := 0.0
var picker: CardPicker
var strip: CardStrip
var _card_rng := RandomNumberGenerator.new()


func _init() -> void:
	name = "Cards"
	_card_rng.seed = 7741


func _ready() -> void:
	var ui: CanvasLayer = tm.main._ui
	picker = CardPicker.new()
	picker.picked.connect(_ask_pick)
	picker.reroll.connect(_ask_reroll)
	ui.add_child(picker)
	strip = CardStrip.new()
	tm.main.hud.add_child(strip)


func _exit_tree() -> void:
	if is_instance_valid(picker):
		picker.queue_free()
	if is_instance_valid(strip):
		strip.queue_free()


func cards_of(id: String) -> Array:
	return cards.get(id, [])


func my_cards() -> Array:
	return cards_of(tm.my_id)


## Is the picker up? (Main keeps the cursor out for it and holds the respawn.)
func picking() -> bool:
	return is_instance_valid(picker) and picker.visible


## Extra team points for a kill by `killer` (TeamMatch.score_kill, host).
func kill_bonus(killer: String) -> int:
	return BOUNTY if "bounty_hunter" in cards_of(killer) else 0


# --- Dealing (host) --------------------------------------------------------------------

## Every machine, when the match goes (TeamMatch._go): the host deals the opening hands.
func begin() -> void:
	if not tm.net.is_host():
		return
	for id in tm.entities:
		if not cards.has(id):
			cards[id] = []
		if not rerolls.has(id):
			rerolls[id] = REROLLS
	_sync.rpc(cards, "", "", "")
	for id in tm.entities.keys():
		_deal(str(id), OPEN_PICK)


## Is `id`'s team behind on score? (It picks from one card more.)
func _behind(id: String) -> bool:
	var t := tm.team_of(id)
	return t >= 0 and int(tm.scores[t]) < int(tm.scores[1 - t])


## Host: a new hand for `id` (a bot picks at once).
func _deal(id: String, seconds: float) -> void:
	# A hand still open (it died again before picking): settle it at random first.
	if offers.has(id):
		var old: Array = offers[id]
		if old.is_empty():
			offers.erase(id)
		else:
			_host_pick(id, str(old[_card_rng.randi_range(0, old.size() - 1)]))
	var held: Array = cards.get(id, [])
	if held.size() >= Augments.MAX_CARDS:
		return
	var n := Augments.OFFER_BEHIND if _behind(id) else Augments.OFFER
	if "collector" in held:
		n += 1
	var hand := Augments.offer(_card_rng, held, n)
	if hand.is_empty():
		return
	if tm.entities.get(id) is Bot:
		var pick := Augments.bot_pick(_card_rng, held, hand)
		if pick != "":
			offers[id] = hand
			_host_pick(id, pick)
		return
	offers[id] = hand
	_send_offer(id, seconds)


func _send_offer(id: String, seconds: float) -> void:
	var peer := tm.owner_of(id)
	if peer == tm.net.my_id():
		_offer(offers.get(id, []), int(rerolls.get(id, 0)), seconds)
	elif peer > 0:
		_offer.rpc_id(peer, offers.get(id, []), int(rerolls.get(id, 0)), seconds)


## A hand for us. `seconds` < 0: a reroll, the clock keeps running.
@rpc("authority", "reliable")
func _offer(hand: Array, left: int, seconds: float) -> void:
	my_offer = hand.duplicate()
	my_rerolls = left
	if seconds >= 0.0:
		pick_left = seconds
	if my_offer.is_empty():
		return
	picker.set_dim(0.62 if tm.player.alive else 0.9)
	picker.show_offer(my_offer, my_rerolls, my_cards(), pick_left)
	tm.player.input_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Host: `id` takes `card` from its hand.
func _host_pick(id: String, card: String) -> void:
	var hand: Array = offers.get(id, [])
	if not card in hand:
		return
	offers.erase(id)
	var held: Array = cards.get(id, [])
	if card in held or held.size() >= Augments.MAX_CARDS:
		return
	held.append(card)
	_rule_picked(id, card, held)
	cards[id] = held
	_sync.rpc(cards, "pick", id, card)


## Host: what a 規則卡 does the moment it's taken (C11.1; C15 for the deathmatch).
func _rule_picked(id: String, card: String, held: Array) -> void:
	match card:
		"gambler":
			held.erase("gambler")
			for c in Augments.offer(_card_rng, held + ["gambler"], 2):
				if held.size() < Augments.MAX_CARDS:
					held.append(c)
		"collector":
			rerolls[id] = int(rerolls.get(id, 0)) + 1
		"loan_shark":
			for c in Augments.offer(_card_rng, held, LOAN_CARDS):
				if held.size() < Augments.MAX_CARDS:
					held.append(c)
		"mirror":
			var pool := []
			for other in cards:
				if tm.team_of(str(other)) >= 0 and tm.team_of(str(other)) != tm.team_of(id):
					for c in cards[other]:
						if not c in held and not c in pool:
							pool.append(c)
			if not pool.is_empty() and held.size() < Augments.MAX_CARDS:
				held.append(pool[_card_rng.randi_range(0, pool.size() - 1)])


@rpc("any_peer", "reliable")
func _pick(card: String) -> void:
	if tm.net.is_host():
		_host_pick("p%d" % multiplayer.get_remote_sender_id(), card)


func _host_reroll(id: String) -> void:
	if not offers.has(id) or int(rerolls.get(id, 0)) <= 0:
		return
	rerolls[id] = int(rerolls[id]) - 1
	var n := (offers[id] as Array).size()
	# A fresh hand without the cards just shown.
	var avoid: Array = (cards_of(id) as Array) + (offers[id] as Array)
	var hand := Augments.offer(_card_rng, avoid, n)
	if hand.size() < n:
		hand = Augments.offer(_card_rng, cards_of(id), n)
	offers[id] = hand
	_send_offer(id, -1.0)


@rpc("any_peer", "reliable")
func _reroll() -> void:
	if tm.net.is_host():
		_host_reroll("p%d" % multiplayer.get_remote_sender_id())


func _ask_pick(card: String) -> void:
	my_offer = []
	_close_picker()
	if tm.net.is_host():
		_host_pick(tm.my_id, card)
	else:
		_pick.rpc_id(1, card)


func _ask_reroll() -> void:
	if tm.net.is_host():
		_host_reroll(tm.my_id)
	else:
		_reroll.rpc_id(1)


func _close_picker() -> void:
	if picker.visible:
		picker.close()
		if tm.player.alive and not tm.main.mouse_free():
			tm.main.resume_play()


func _process(delta: float) -> void:
	if picker.visible:
		pick_left = maxf(pick_left - delta, 0.0)
		picker.set_time(pick_left)
		# Too slow (or the match is over): one at random.
		if (pick_left <= 0.0 or tm.over) and not my_offer.is_empty():
			_ask_pick(str(my_offer[randi() % my_offer.size()]))
		elif tm.over:
			_close_picker()
	if tm.running:
		_keep_on_guns()


## The cards stay on the guns we run, whatever path a new gun came by.
func _keep_on_guns() -> void:
	var mine := my_cards()
	var p := tm.player
	if (p.weapon.build.get("cards", []) as Array) != mine:
		p.weapon.set_cards(mine)
		p.mobility = Player.mobility_of(p.weapon.stats)
		p.weapon_changed.emit()
	if tm.net.is_host():
		for b in tm.bots():
			var bc := cards_of(b.id)
			if (b.weapon.build.get("cards", []) as Array) != bc:
				b.weapon.set_cards(bc)
				tm.versions[b.id] = b.weapon.version
				tm._loadout.rpc(b.id, b.weapon.build, b.weapon.name)


# --- Everyone gets the table -----------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func _sync(table: Dictionary, event: String, who: String, card: String, other := "") -> void:
	var before_res := Augments.resonances(my_cards())
	cards = table.duplicate(true)
	var mine := my_cards()
	_keep_on_guns()
	strip.show_cards(mine)
	var hud: Hud = tm.main.hud
	var p := tm.player
	match event:
		"pick":
			if who == tm.my_id:
				var c := Augments.card(card)
				hud.callout(str(c.name), Augments.kind_name(str(c.kind)), Augments.color(str(c.kind)))
		"steal":
			var c := Augments.card(card)
			hud.feed.add_steal(tm._name_of(who), 0 if tm.team_of(who) == p.team else 1, str(c.name),
				Augments.color(str(c.kind)), tm._name_of(other), 0 if tm.team_of(other) == p.team else 1,
				who == tm.my_id or other == tm.my_id)
			if who == tm.my_id:
				hud.callout("奪走【%s】" % c.name, "從 %s 身上" % tm._name_of(other), Augments.color(str(c.kind)))
			elif other == tm.my_id:
				tm.main.death.set_card_note("你的【%s】被 %s 奪走了" % [c.name, tm._name_of(who)])
		"burn":
			var c := Augments.card(card)
			if who == tm.my_id:
				hud.callout("怨靈燒掉了【%s】" % c.name, "%s 死前的詛咒" % tm._name_of(other), Augments.color("rule"))
		"debt":
			var c := Augments.card(card)
			if who == tm.my_id:
				tm.main.death.set_card_note("高利貸收走了【%s】" % c.name)
	for k in Augments.resonances(mine):
		if not k in before_res:
			hud.callout("共鳴：%s" % Augments.RESONANCE[k].name, Augments.RESONANCE[k].desc, Augments.color(k))
	tm.score_changed.emit()


# --- Kills steal, deaths deal ----------------------------------------------------------

## Host, after a death (TeamMatch._died).
func on_death(victim_id: String, wire: Dictionary) -> void:
	if tm.over:
		return
	var killer := str(wire.get("attacker_id", ""))
	var theirs: Array = cards.get(victim_id, [])
	cards[victim_id] = theirs
	# Work it all out first (each _sync replaces the table), then tell everyone.
	var events := []
	# 高利貸: every death pays one card back.
	if "loan_shark" in theirs:
		var can := theirs.filter(func(c) -> bool: return c != "loan_shark")
		if not can.is_empty():
			var paid := str(can[_card_rng.randi_range(0, can.size() - 1)])
			theirs.erase(paid)
			events.append(["debt", victim_id, paid, ""])
	if killer != "" and killer != victim_id and tm.team_of(killer) >= 0 and tm.team_of(killer) != tm.team_of(victim_id):
		var mine: Array = cards.get(killer, [])
		cards[killer] = mine
		# 怨靈: the killer loses one at random (unless it's insured).
		if "grudge" in theirs and not "insured" in mine and not mine.is_empty():
			var burnt := str(mine[_card_rng.randi_range(0, mine.size() - 1)])
			mine.erase(burnt)
			events.append(["burn", killer, burnt, victim_id])
		if not "insured" in theirs:
			for i in (2 if "thief" in mine else 1):
				if mine.size() >= Augments.MAX_CARDS:
					break
				var can := []
				for c in theirs:
					if not c in mine:
						can.append(c)
				if can.is_empty():
					break
				var card := str(can[_card_rng.randi_range(0, can.size() - 1)])
				theirs.erase(card)
				mine.append(card)
				events.append(["steal", killer, card, victim_id])
	for e in events:
		_sync.rpc(cards, str(e[0]), str(e[1]), str(e[2]), str(e[3]))
	if events.is_empty():
		_sync.rpc(cards, "", "", "")
	# Something to pick while waiting to respawn.
	_deal(victim_id, DEATH_PICK)
