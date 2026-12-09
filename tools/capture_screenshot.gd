extends SceneTree
## Capture d'écran d'une scène pour la relecture (nécessite un affichage, pas --headless).
## Usage : godot4 --path . -s tools/capture_screenshot.gd -- <scene.tscn> <sortie.png> [frames]

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var scene_path: String = args[0] if args.size() > 0 else "res://scenes/battle/Battle.tscn"
	var out_path: String = args[1] if args.size() > 1 else "res://docs/preview/battle.png"
	var frames: int = int(args[2]) if args.size() > 2 else 90
	var scene: PackedScene = load(scene_path) as PackedScene
	if scene == null:
		push_error("Scène introuvable : %s" % scene_path)
		quit(1)
		return
	root.add_child(scene.instantiate())
	for i: int in range(frames):
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	var err: Error = img.save_png(ProjectSettings.globalize_path(out_path) if out_path.begins_with("res://") else out_path)
	print("Capture %s -> %s (%s)" % [scene_path, out_path, error_string(err)])
	quit(0 if err == OK else 1)
