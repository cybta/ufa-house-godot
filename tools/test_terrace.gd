extends SceneTree
# Run with --headless --fixed-fps 60 -s tools/test_terrace.gd
var player: Player
var leaf: Door

func _init() -> void:
	run.call_deferred()

func run() -> void:
	var main := load("res://scenes/main.tscn").instantiate() as Node3D
	root.add_child(main)
	player = main.get_node("Player")
	player.set_physics_process(false)
	player.set_process(false)
	leaf = main.get_node("Windows").find_child("TerraceLeaf", true, false)
	player.position = Vector3(-5.65, .61, -1.5)
	await walk(20, 0)
	if not aimed():
		return
	await walk(40, 1)
	if player.position.z > -.23:
		fail("Closed door did not block entry")
		return
	leaf.toggle()
	await walk(55, 0)
	await walk(40, 1)
	if player.position.z < .88:
		fail("Could not enter kitchen")
		return
	await walk(14, 0)
	if not aimed():
		return
	leaf.toggle()
	await walk(55, 0)
	if not aimed():
		return
	await walk(50, -1)
	if player.position.z < .23 or player.position.z > .32:
		fail("Closed door did not block exit")
		return
	await walk(20, 1)
	leaf.toggle()
	await walk(55, 0)
	await walk(50, -1)
	if player.position.z > -.62:
		fail("Could not exit kitchen")
		return
	if not aimed():
		return
	leaf.toggle()
	await walk(55, 0)
	print("OK terrace door")
	quit()

func walk(frames: int, direction: float) -> void:
	for i in frames:
		await physics_frame
		player.walk(Vector3(0,0,direction), 1.0/60)
	print(player.position)

func aimed() -> bool:
	player.camera.look_at(leaf.to_global(Vector3(-.4,1.3,-.035)))
	if player.find_door() != leaf:
		fail("Cannot target door")
		return false
	print(leaf.prompt())
	return true

func fail(reason: String) -> void:
	push_error(reason + " at " + str(player.position))
	quit(1)
