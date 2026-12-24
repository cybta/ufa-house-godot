extends SceneTree
# Run with --windowed --resolution 1152x864 -s tools/render_garden.gd
const VIEWS := {
	"orchard": [Vector3(-12.51,1.5,-3.04),Vector3(-18.47,1.88,3.22)],
	"bark": [Vector3(-16.02,1.1,2.38),Vector3(-17.05,1.28,3.4)],
	"trees": [Vector3(-10.68,1.65,-1.85),Vector3(-10.65,2.46,-11.31)],
	"e21": [Vector3(1.52,1.08,11.36), Vector3(-1.69,.67,14.18)],
	"e21-rear": [Vector3(-5.09,1.22,11.42), Vector3(-2.28,.72,14.19)],
	"play": [Vector3(-4.25,1.82,-2.73),Vector3(-1.28,1.03,-8.56)],
	"swings": [Vector3(-2.2,1.38,-8.12),Vector3(-1.8,1.25,-10.78)],
	"workshop": [Vector3(-13.96,1.7,9.43),Vector3(-18.85,1.03,13.01)],
	"yard": [Vector3(-15.53,1.6,10.43),Vector3(-13.94,1.04,5.32)],
	"hearth": [Vector3(-15.27,2.38,-6.04),Vector3(-19.35,.29,-9.56)],
	"bowl": [Vector3(-18.27,1.08,-8.60),Vector3(-19.42,.37,-9.60)],
	"lounge": [Vector3(-18.14,7.36,-7.78),Vector3(-19.42,0,-9.6)],
	"dusk": [Vector3(-14.97,1.63,-7.35),Vector3(-19.4,.35,-9.6)],
	"patio": [Vector3(-11.59,1.58,2.24),Vector3(-14.16,.68,4.48)],
	"bench": [Vector3(-13.49,1.16,6.83),Vector3(-14.6,.68,5.04)],
	"fence": [Vector3(-.72,1.55,3.54),Vector3(1.84,1.32,-.63)],
	"north": [Vector3(-16,1.67,-10),Vector3(-7.7,2.4,-1)],
	"terrace": [Vector3(-7.6,2.1,-.8),Vector3(-11,1,-9)],
	"beds": [Vector3(-15.84,1.85,14.95),Vector3(-8.1,1.17,12.61)],
	"entry": [Vector3(0.64,1.65,10.05),Vector3(-4.4,2.05,4.7)],
	"parking": [Vector3(-2,1.67,6.99),Vector3(-1,1.4,13)],
	"bins": [Vector3(-.84,1.32,7.36),Vector3(.51,.58,8.85)],
	"carport": [Vector3(-.79,3.71,2.4),Vector3(-1.8,1.56,12.95)],
	"walkway": [Vector3(-3.35,1.62,9.81),Vector3(-7.23,.62,9.83)],
	"plan": [Vector3(-11,42,1.01),Vector3(-11,0,1)]
}
func _init() -> void:
	run.call_deferred()

func run() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.get_node("Player").process_mode = Node.PROCESS_MODE_DISABLED
	main.get_node("Hud").hide()
	var camera: Camera3D = main.get_node("Player/Camera")
	camera.top_level = true
	camera.fov = 62
	main.lighting.apply("day")
	for view: String in VIEWS:
		if view == "dusk":
			main.lighting.set_time({"year":2026,"month":5,"day":10},1284)
		elif view == "patio":
			main.lighting.apply("day")
		if view == "plan":
			camera.keep_aspect = Camera3D.KEEP_HEIGHT
			camera.set_orthogonal(33,.1,120)
		camera.look_at_from_position(VIEWS[view][0], VIEWS[view][1])
		for i in 12:
			await process_frame
		print(view, " visible primitives ", root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
				" draws ", root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
				" video memory ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
		root.get_texture().get_image().save_jpg("res://captures/garden-%s.jpg" % view,.96)
	quit()
