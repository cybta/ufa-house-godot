extends SceneTree
# Renders both halls and the staircase from fixed spots, to compare designs before and after a change.
# Run: tools\run_game.cmd --windowed --resolution 1920x1080 -s res://tools/render_halls.gd -- <output folder>

const LENS := 16.0 # mm on 35 mm film: wide, because the halls are narrow
# name: [eye, target]; the first floor is at 0.6 m, the second at 3.6 m
const VIEWS := {
	"hall1-a-from-entrance": [Vector3(-6.15, 2.1, 4.85), Vector3(-9.0, 1.75, 5.0)],
	"hall1-b-to-entrance": [Vector3(-8.45, 2.1, 5.0), Vector3(-6.0, 1.75, 4.9)],
	"hall1-c-to-living-room": [Vector3(-6.2, 2.1, 5.85), Vector3(-7.9, 1.75, 4.1)],
	"hall1-d-from-living-room": [Vector3(-7.2, 2.1, 3.2), Vector3(-7.3, 1.8, 6.0)],
	"hall2-a-from-stairs": [Vector3(-8.0, 5.1, 5.5), Vector3(-6.0, 4.75, 4.7)],
	"hall2-b-to-stairs": [Vector3(-5.9, 5.1, 4.5), Vector3(-8.6, 4.5, 5.1)],
	"hall2-c-bedroom-doors": [Vector3(-6.0, 5.1, 5.8), Vector3(-7.4, 4.75, 4.0)],
	"hall2-d-office-doors": [Vector3(-6.0, 5.1, 4.25), Vector3(-7.4, 4.75, 6.0)],
	"stairs-a-from-hall": [Vector3(-7.3, 2.1, 4.75), Vector3(-10.0, 2.2, 5.0)],
	"stairs-b-lower-flight": [Vector3(-8.3, 2.1, 4.45), Vector3(-10.6, 2.3, 4.9)],
	"stairs-c-landing": [Vector3(-10.5, 3.4, 4.4), Vector3(-8.3, 3.5, 5.4)],
	"stairs-d-from-above": [Vector3(-8.15, 5.2, 5.5), Vector3(-10.3, 2.9, 4.85)],
}
const NIGHT := ["hall1-a-from-entrance", "hall2-b-to-stairs", "stairs-a-from-hall"]

func _init() -> void:
	run.call_deferred()

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.get_node("Player").process_mode = Node.PROCESS_MODE_DISABLED
	main.get_node("Hud").hide()
	var camera: Camera3D = main.get_node("Player/Camera")
	camera.top_level = true
	camera.fov = rad_to_deg(2.0 * atan(17.5 / LENS))
	for time: String in ["day", "night"]:
		main.lighting.apply(time)
		for i in 20:
			await process_frame
		for view: String in VIEWS:
			if time == "night" and view not in NIGHT:
				continue
			camera.look_at_from_position(VIEWS[view][0], VIEWS[view][1])
			for i in 8:
				await process_frame
			root.get_texture().get_image().save_png(out.path_join("%s-%s.png" % [view, time]))
	quit()
