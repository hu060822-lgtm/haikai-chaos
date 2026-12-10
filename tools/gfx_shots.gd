extends SceneTree
## C16 畫面: the same views at 低 (the old light) and at a chosen level, for before/after
## sheets. Needs the Forward+ renderer (Vulkan; lavapipe works, slowly).
##   xvfb-run godot --path . --script res://tools/gfx_shots.gd -- <out_dir> <map> <level>

const VIEWS := {
	"folded": {"hall": [Vector3(0, 1.7, 26), Vector3(0, 3, 0)], "court": [Vector3(14, 1.7, 14), Vector3(-6, 2.5, -6)]},
	"dream": {"house_door": [Vector3(-8, 1.7, 36), Vector3(-8, 1.5, 10)], "poolroom": [Vector3(-46, 1.7, -20), Vector3(-66, 1.5, 6)]},
	"yard": {"warehouse_in": [Vector3(-68, 1.7, -17), Vector3(-80, 4.5, 8)], "mid": [Vector3(-9, 1.7, 26), Vector3(0, 2, 0)]},
	"testament": {"nave": [Vector3(-34, 1.7, -2), Vector3(40, 2.5, 0)], "aisle": [Vector3(38, 1.7, 14), Vector3(-40, 2.5, 14)]},
}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://"
	var id: String = args[1] if args.size() > 1 else "folded"
	var level := int(args[2]) if args.size() > 2 else Graphics.HIGH
	Settings.load_all()
	Settings.look = Faultprint.COUNTERFORM
	Faultprint.set_look(Settings.look)
	var map: Node3D
	match id:
		"dream": map = DreamHome.new()
		"testament": map = LastTestament.new()
		"yard": map = load("res://scripts/maps/fault_yard.gd").new()
		_: map = FoldedWorks.new()
	root.add_child(map)
	var cam := Camera3D.new()
	cam.fov = 80
	cam.far = 600
	map.add_child(cam)
	print("renderer full: ", Graphics.full_renderer())
	var views: Dictionary = VIEWS.get(id, {})
	for lv in [Graphics.LOW, level]:
		Graphics.apply(map, lv)
		for view in views:
			cam.look_at_from_position(views[view][0], views[view][1], Vector3.UP)
			cam.make_current()
			# GI and the volumetric fog settle over a few dozen frames.
			for i in (60 if lv >= Graphics.HIGH else 12):
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_viewport().get_texture().get_image().save_png("%s/%s_%s_%d.png" % [out, id, view, lv])
			print("PRINT shot ", id, " ", view, " ", lv)
	quit()
