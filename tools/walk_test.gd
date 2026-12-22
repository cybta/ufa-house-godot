extends SceneTree
# Walks the player from the garden, through both entrance doors and up the stairs.
# Run: godot --headless --path . --fixed-fps 60 -s res://tools/walk_test.gd

const PATH := [Vector2(-3, 7.5), Vector2(-3, 4.85), Vector2(-5.2, 4.85), Vector2(-7.2, 4.75), Vector2(-7.25, 2.5),
	Vector2(-7.2, 4.7), Vector2(-8.5, 4.55), Vector2(-10.35, 4.55), Vector2(-10.35, 5.45),
	Vector2(-8.0, 5.45), Vector2(-7.3, 5.38)]

func _init() -> void:
	run.call_deferred()

func run() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var player: Player = main.get_node("Player")
	player.set_physics_process(false)
	for i in 60:
		await step(player, Vector3.ZERO)
	print("spawn settled at ", player.position)
	# Closed doors must block
	for target: Vector2 in PATH.slice(0, 2):
		await go(player, target)
	await go(player, Vector2(-5.2, 4.85), 120)
	print("closed door: ", "blocks" if absf(player.position.x + 3.5) < 0.35 else "FAILED", " at ", player.position)
	await go(player, Vector2(-3, 5.75)) # out of the swing
	for leaf: Node3D in main.get_node("Doors").find_children("*Leaf", "Node3D", true, false):
		leaf.toggle()
	for i in 60:
		await step(player, Vector3.ZERO)
	for target: Vector2 in PATH.slice(1):
		if not await go(player, target):
			print("FAILED: stuck on the way to ", target, " at ", player.position)
			quit(1)
			return
		print("reached ", target, " height %.2f" % player.position.y)
	print("OK" if player.position.y > 3.5 else "FAILED: not upstairs")
	quit()

func go(player: Player, target: Vector2, frames := 240) -> bool:
	for i in frames:
		var offset := Vector3(target.x - player.position.x, 0, target.y - player.position.z)
		if offset.length() < 0.12:
			return true
		await step(player, offset.normalized())
	return false

func step(player: Player, direction: Vector3) -> void:
	await physics_frame
	player.walk(direction, 1.0 / 60.0)
