class_name Spectator
extends Node3D
## 觀戰 (C15): while you're dead in a team match, watch the living. A chase camera rides
## over a teammate's shoulder (their facing and their aim pitch, smoothed, pulled in
## where a wall is behind them); left / right click goes to the next / previous one.
## Teammates first; once your team is all down, anyone still alive. A watched player who
## dies is followed for a moment, then the camera moves on.
##
## Main starts it from the death screen (F, or by itself after the kill replay in the
## one-life modes) and it stops on its own the moment our player is alive again (a
## respawn, a new round). The bottom bar says who you watch, their health and gun, and
## what you're waiting for.

signal back_requested()
signal respawn_requested()

## Behind and above the head, then a little to the right: over the shoulder.
const BACK := 3.2
const UP := 0.55
const SIDE := 0.7
const HEAD := 1.55
const FOLLOW := 10.0
const NEXT_AFTER_DEATH := 1.4
const WALL_MARGIN := 0.25

var main: Main
var active := false
## The one we watch (an Avatar, or a Bot on the host).
var target = null
var camera: Camera3D
var _bar: Control
var _who: Label
var _gun: Label
var _wait: Label
var _hp: ColorRect
var _hp_back: ColorRect
var _dead_t := 0.0
var _yaw := 0.0
var _pitch := 0.0


func _init() -> void:
	name = "Spectator"


func _ready() -> void:
	camera = Camera3D.new()
	camera.fov = 78.0
	camera.near = 0.05
	camera.cull_mask &= ~KillCam.GHOST_LAYER
	add_child(camera)
	_build_bar()


func _build_bar() -> void:
	_bar = Control.new()
	_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.visible = false
	var plate := PanelContainer.new()
	plate.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	plate.offset_bottom = -36
	plate.custom_minimum_size = Vector2(620, 0)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Counterform.GRAPHITE_DEEP, 0.78)
	sb.border_color = Color(Counterform.SULFUR, 0.9)
	sb.border_width_top = 3
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	plate.add_theme_stylebox_override("panel", sb)
	_bar.add_child(plate)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	col.add_child(top)
	var tag := FpUi.label("觀戰", 18, Counterform.SULFUR, FpUi.display())
	top.add_child(tag)
	_who = FpUi.label("", 26, Counterform.DUST_WHITE, FpUi.display())
	_who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_who)
	_gun = FpUi.label("", 16, Color(Counterform.DUST_WHITE, 0.8), FpUi.body())
	top.add_child(_gun)
	_hp_back = ColorRect.new()
	_hp_back.color = Color(Counterform.DUST_WHITE, 0.15)
	_hp_back.custom_minimum_size = Vector2(0, 8)
	col.add_child(_hp_back)
	_hp = ColorRect.new()
	_hp.color = Counterform.DUST_WHITE
	_hp.size = Vector2(0, 8)
	_hp_back.add_child(_hp)
	_wait = FpUi.label("", 15, Color(Counterform.DUST_WHITE, 0.75), FpUi.body())
	col.add_child(_wait)


## The bar lives on the UI layer (Main hands it over).
func bar() -> Control:
	return _bar


## Living players we may watch: teammates first, then (once they're all down) anyone.
func candidates() -> Array:
	var tm := main.team_match
	if tm == null:
		return []
	var mates := []
	var others := []
	var ids := tm.entities.keys()
	ids.sort()
	for id in ids:
		var e = tm.entities[id]
		if e == null or not is_instance_valid(e) or e == main.player or not e.alive:
			continue
		if int(e.team) == main.player.team:
			mates.append(e)
		else:
			others.append(e)
	return mates if not mates.is_empty() else others


func start() -> bool:
	if main.player.alive:
		return false
	var list := candidates()
	if list.is_empty():
		return false
	active = true
	_dead_t = 0.0
	_watch(list[0], true)
	camera.make_current()
	_set_weapon_layer(false)
	main.hud.set_spectating(true)
	_bar.visible = true
	return true


func stop() -> void:
	if not active:
		return
	active = false
	target = null
	_bar.visible = false
	_set_weapon_layer(true)
	main.hud.set_spectating(false)
	if is_instance_valid(main.player) and main.player.camera != null:
		main.player.camera.make_current()


func cycle(step: int) -> void:
	var list := candidates()
	if list.is_empty():
		return
	var i := list.find(target)
	i = 0 if i < 0 else posmod(i + step, list.size())
	_watch(list[i], false)


func _watch(e, snap: bool) -> void:
	target = e
	_dead_t = 0.0
	_yaw = float(e.rotation.y)
	if snap:
		_place(1.0)


func _set_weapon_layer(on: bool) -> void:
	var layer = main.player.get("_weapon_layer")
	if layer is CanvasLayer:
		(layer as CanvasLayer).visible = on


static func pitch_of(e: Node) -> float:
	var p = e.get("_pitch")
	if p == null:
		p = e.get("_look_pitch")
	return float(p) if p != null else 0.0


func _process(delta: float) -> void:
	if not active:
		return
	if main.player.alive or main.team_match == null or main.results != null or main.lobby.visible or main._title.visible:
		stop()
		return
	if target == null or not is_instance_valid(target):
		if not _next_or_stop():
			return
	elif not target.alive:
		_dead_t += delta
		if _dead_t >= NEXT_AFTER_DEATH and not _next_or_stop():
			return
	_place(1.0 - exp(-FOLLOW * delta))
	_update_bar()


func _next_or_stop() -> bool:
	var list := candidates()
	if list.is_empty():
		# Nobody left to watch: keep the last view until the round ends.
		return false
	_watch(list[0], true)
	return true


## The camera over the shoulder, `k` of the way from where it is.
func _place(k: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	_yaw = lerp_angle(_yaw, float(target.rotation.y), k)
	_pitch = lerpf(_pitch, clampf(pitch_of(target), -1.1, 1.1), k)
	var head: Vector3 = (target as Node3D).global_position + Vector3(0, HEAD, 0)
	var basis := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _pitch * 0.85)
	var back := basis.z
	var right := basis.x
	var want := head + back * BACK + Vector3.UP * UP + right * SIDE
	# Pull in where a wall is behind them.
	var space := get_world_3d().direct_space_state
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(head, want)
		q.collision_mask = 1
		q.exclude = _rids(target)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var to: Vector3 = hit.position
			want = head + (to - head) * maxf((head.distance_to(to) - WALL_MARGIN) / maxf(head.distance_to(to), 0.001), 0.0)
	camera.global_position = camera.global_position.lerp(want, k) if k < 1.0 else want
	var aim := head - basis.z * 30.0
	if camera.global_position.distance_to(aim) > 0.1:
		camera.look_at(aim, Vector3.UP)


static func _rids(e: Node) -> Array[RID]:
	var out: Array[RID] = []
	if e is CollisionObject3D:
		out.append((e as CollisionObject3D).get_rid())
	return out


func _update_bar() -> void:
	if target == null or not is_instance_valid(target):
		return
	var tm := main.team_match
	var ally := int(target.team) == main.player.team
	_who.text = "%s%s" % [str(target.get("display_name")), "" if ally else "（敵方）"]
	_who.add_theme_color_override("font_color", Counterform.DUST_WHITE if ally else FpUi.enemy_color())
	var gun = target.get("gun_name")
	if gun == null and target.get("weapon") != null:
		gun = target.weapon.name
	_gun.text = str(gun) if gun != null else ""
	var hp := clampf(float(target.get("health")) / 100.0, 0.0, 1.0) if target.alive else 0.0
	_hp.size = Vector2(_hp_back.size.x * hp, 8)
	_hp.color = Counterform.DUST_WHITE if hp > 0.35 else FpUi.enemy_color()
	var keys := "滑鼠左／右鍵 換人　F 擊殺資訊"
	if tm.rules != null:
		_wait.text = "這回合只有一條命：等下一回合　　" + keys
	elif tm.over:
		_wait.text = keys
	elif tm.card_rules != null and tm.card_rules.picking():
		_wait.text = "先選一張超規卡　　" + keys
	elif tm.respawn_wait() > 0.0:
		_wait.text = "%.0f 秒後可重生　　%s" % [ceilf(tm.respawn_wait()), keys]
	else:
		_wait.text = "Space 重生　　" + keys


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			cycle(1)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			cycle(-1)
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ability"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
	elif event.is_action_pressed("jump") or event.is_action_pressed("respawn"):
		get_viewport().set_input_as_handled()
		respawn_requested.emit()
