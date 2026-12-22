extends SceneTree
# Renders the views in data/shots.json, to compare with the web app from the same cameras.
# Run: godot --path . --resolution 1600x900 -s res://tools/capture.gd -- <output folder> [night|sunset] [alt] [shot names]
# alt: light floor and entrance print

func _init() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	var scene: PackedScene = load("res://scenes/main.tscn")
	if scene == null:
		quit(1)
		return
	var main: Node3D = scene.instantiate()
	root.add_child(main)
	main.lighting.apply("night" if "night" in args else "day")
	if "sunset" in args: # 21 June 2026, 20:00
		main.lighting.set_time({"year": 2026, "month": 6, "day": 21}, 1200)
	main.set_floor("light" if "alt" in args else "dark")
	main.set_entrance("print" if "alt" in args else "mirror")
	main.get_node("Player").process_mode = Node.PROCESS_MODE_DISABLED
	var camera: Camera3D = main.get_node("Player/Camera")
	camera.top_level = true
	camera.fov = rad_to_deg(2.0 * atan(35.0 / 2.0 / 15.5)) # the web app's 15.5 mm lens, wider than the game's
	var shots: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/shots.json"))
	var wanted := Array(args.slice(1)).filter(func(a: String) -> bool: return shots.has(a))
	for i in 20:
		await process_frame
	for shot: String in shots:
		if not wanted.is_empty() and shot not in wanted:
			continue
		var eye: Array = shots[shot][0]
		var target: Array = shots[shot][1]
		camera.look_at_from_position(Vector3(eye[0], eye[1], eye[2]), Vector3(target[0], target[1], target[2]))
		for i in 6:
			await process_frame
		root.get_texture().get_image().save_png(args[0].path_join(shot + ".png"))
	print("VRAM MB: ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576)
	quit()
