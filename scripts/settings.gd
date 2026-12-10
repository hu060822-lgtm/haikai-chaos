class_name Settings
## The player's settings, kept in user://settings.cfg: mouse sensitivity, field of view,
## V-Sync, the FPS counter. Key bindings live in the same file (InputSetup) and so does the
## camera effects level (CameraFx).

const FILE := "user://settings.cfg"

static var sens := 1.0          # × the base mouse sensitivity
static var fov := 100.0         # horizontal-ish degrees (Godot's vertical FOV keeps aspect)
static var vsync := false       # off by default: V-Sync adds frames of input delay
static var show_fps := true
static var ink_lines := true    # outlines on every edge
static var pixels := 0          # Faultprint.PIXEL_SIZES index: chunky low-res pixels
static var music_vol := 0.7     # 0..1
static var sfx_vol := 1.0
static var relay_url := ""      # the relay server (wss://…); empty = the built-in one
static var kit := "anchor"     # the class (C6), Kit ids
static var melee := Melee.DEFAULT
static var look := 3            # Faultprint.LOOKS: 0-2 the print looks, 3 Counterform (official)
static var aim_assist := true  # C7: a light aim assist (Player._aim_assist)
static var bot_level := 1       # C9: practice bots' difficulty (BotLevel: 0 簡單, 1 中等, 2 困難)
static var gfx := 2             # C16: Graphics level (0 低, 1 中, 2 高, 3 極致)
static var _loaded := false


static func load_all() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(FILE) == OK:
		sens = float(cfg.get_value("game", "sens", sens))
		fov = float(cfg.get_value("game", "fov", fov))
		vsync = bool(cfg.get_value("game", "vsync", vsync))
		show_fps = bool(cfg.get_value("game", "show_fps", show_fps))
		ink_lines = bool(cfg.get_value("game", "ink_lines", ink_lines))
		pixels = clampi(int(cfg.get_value("game", "pixels", pixels)), 0, 3)
		look = clampi(int(cfg.get_value("game", "look_v2", look)), 0, 3)
		music_vol = clampf(float(cfg.get_value("audio", "music", music_vol)), 0.0, 1.0)
		sfx_vol = clampf(float(cfg.get_value("audio", "sfx", sfx_vol)), 0.0, 1.0)
		relay_url = str(cfg.get_value("net", "relay", relay_url))
		kit = Kit.valid(str(cfg.get_value("game", "kit", kit)))
		melee = Melee.valid(str(cfg.get_value("game", "melee", melee)))
		aim_assist = bool(cfg.get_value("game", "aim_assist", aim_assist))
		bot_level = clampi(int(cfg.get_value("game", "bot_level", bot_level)), 0, 2)
		gfx = clampi(int(cfg.get_value("video", "gfx", gfx)), 0, 3)
	CameraFx.load_settings()
	apply_display()


static func save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(FILE)
	cfg.set_value("game", "sens", sens)
	cfg.set_value("game", "fov", fov)
	cfg.set_value("game", "vsync", vsync)
	cfg.set_value("game", "show_fps", show_fps)
	cfg.set_value("game", "look_v2", look)
	cfg.set_value("game", "ink_lines", ink_lines)
	cfg.set_value("game", "pixels", pixels)
	cfg.set_value("audio", "music", music_vol)
	cfg.set_value("audio", "sfx", sfx_vol)
	cfg.set_value("net", "relay", relay_url)
	cfg.set_value("game", "kit", kit)
	cfg.set_value("game", "melee", melee)
	cfg.set_value("game", "aim_assist", aim_assist)
	cfg.set_value("game", "bot_level", bot_level)
	cfg.set_value("video", "gfx", gfx)
	cfg.save(FILE)


static func apply_display() -> void:
	Faultprint.set_look(look)
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
