extends SceneTree
# Godot --headless --fixed-fps 60 -s res://tools/test_douna.gd
# Exercise both menu choices, then walk through every opening of the apartment.

func _init() -> void:
	run.call_deferred()

func run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	if DisplayServer.get_name() != "headless":
		for i in 12:
			await process_frame
		root.get_texture().get_image().save_png("res://captures/homes.png")
	for id: int in [0,1]:
		var picker := current_scene
		assert(picker.name == "Homes")
		var button: Button = picker.cards[id]
		print("Selecting ", button.accessibility_name)
		button.pressed.emit()
		await scene_changed
		var home := current_scene
		assert(home.name == ("DounaHouse" if id == 0 else "Main"))
		if id == 0:
			if not await check_apartment(home):
				quit(1)
				return
		else:
			assert(home.get_node("Lighting/Sky3D") != null)
			assert(home.get_node("Walls").settings_key == "walls")
		var tools: Tools = home.get_node("Tools")
		var tab := InputEventKey.new()
		tab.keycode = KEY_TAB
		tab.physical_keycode = KEY_TAB
		tab.pressed = true
		root.push_input(tab)
		assert(tools._menu != null, "Tab should open house tools")
		root.push_input(tab)
		assert(tools._menu == null, "Tab should close house tools")
		root.push_input(tab)
		var buttons := tools._menu.find_children("*", "Button", true, false)
		var back: Button = buttons.filter(func(b: Button) -> bool: return b.text == "Choose another home")[0]
		back.pressed.emit()
		await scene_changed
		assert(current_scene.name == "Homes")
	print("Both homes and return buttons passed")
	quit()

func check_apartment(home: Node) -> bool:
	assert(not home.has_node("Lighting/Sky3D"))
	var walls: Walls = home.get_node("Walls")
	assert(walls.settings_key == "douna_walls")
	assert(walls.defaults.size() == 48)
	for id: String in walls.defaults:
		assert(walls.defaults[id] == "89410917", "Unexpected wall finish on " + id)
	assert(is_equal_approx(walls.area_of("LivingEast"), 3.43 * 2.8 - 1.8 * 1.55))
	assert(is_equal_approx(walls.area_of("DiningEast"), 3.42 * 2.8 - 1.69 * 2.34))
	assert(is_equal_approx(walls.area_of("BedroomEast"), 3.44 * 2.8 - 1.66 * 2.34))
	assert(home.get_node("Windows").get_child_count() == 2)
	assert(is_equal_approx(walls.area_of("HallWest"), 4.91 * 2.8 - 0.88 * 2.13))
	# The bedroom doorway needs a finished face above the trim on both sides.
	var hall := home.get_node("Fixed/house/HallEast") as MeshInstance3D
	assert(is_equal_approx(hall.get_aabb().position.x, 5.86))
	assert(hall.get_aabb().size.x < 0.0001)
	var casing: MeshInstance3D = home.get_node("Doors/Bedroom/Casing")
	var bounds := casing.global_transform * casing.get_aabb()
	# Only the 19 mm moulding projects past the finished wall on either side.
	assert(is_equal_approx(bounds.position.x, 5.86 - 0.019))
	assert(is_equal_approx(bounds.end.x, 6.04 + 0.019))
	assert(is_equal_approx(walls.area_of("HallEast"), 4.91 * 2.8 - 1.08 * 2.4 - 0.88 * 2.13))
	for id in ["HallEast", "BedroomWest"]:
		var wall: MeshInstance3D = home.get_node("Fixed/house/" + id)
		var triangles := wall.mesh.generate_triangle_mesh()
		var side := Vector3.RIGHT if id == "HallEast" else Vector3.LEFT
		for z in [7.4, 7.83, 8.26]:
			var eye := Vector3(5.94, 2.79, z) - side
			assert(not triangles.intersect_ray(eye, side).is_empty(), "Missing wall above door on " + id)
			eye.y = 1.5
			assert(triangles.intersect_ray(eye, side).is_empty(), "Blocked doorway on " + id)
	var saved := walls.finish_of("LivingNorth")
	walls.wear("LivingNorth", "paint-sage")
	assert(walls.finish_of("LivingNorth") == "paint-sage")
	walls.wear("LivingNorth", saved)
	home.set_floor("dark")
	assert(home.finishes.floor_material.albedo_color != Color.WHITE)
	home.set_floor("light")
	assert(home.finishes.floor_material.albedo_color == Color.WHITE)
	home.set_lamps(false)
	assert(not home.lamp_lights.visible)
	home.set_lamps(true)
	home.lighting.apply("night")
	assert(home.get_node("Lighting/Sun").light_energy == 0)
	home.lighting.apply("day")
	assert(home.get_node("Lighting/Sun").light_energy > 0)
	assert(home.get_node("Furniture").get_child_count() == 5)
	assert(home.has_node("Furniture/diningSet"))
	assert(home.has_node("Furniture/livingSofa") and home.has_node("Furniture/livingTvStation"))
	var player: Player = home.get_node("Player")
	player.set_process(false)
	player.set_physics_process(false)
	player.camera.top_level = true
	for i in 6:
		await physics_frame
	assert(player.find_door() == home.get_node("Doors/Entry/Leaf"), "Entrance should be in reach at spawn")
	for axis: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3.UP, Vector3.DOWN]:
		assert(player.test_move(player.transform, axis * 4.0), "Landing is open towards " + str(axis))
	home.set_furniture(false)
	await physics_frame
	await physics_frame
	assert(not home.furniture.is_visible_in_tree())
	home.set_furniture(true)
	assert(get_nodes_in_group("doors").size() == 10)
	var routes := {
		"Entry": [Vector2(player.position.x,player.position.z),Vector2(5.03,4.35)],
		"Exit": [Vector2(5.03,4.35),Vector2(player.position.x,player.position.z)],
		"Living": [Vector2(6.51,4.26),Vector2(6.51,2.55)],
		"Dining": [Vector2(8.34,4.29),Vector2(9.95,4.29)],
		"Small": [Vector2(7.03,4.19),Vector2(7.03,5.75)],
		"Compartment": [Vector2(8.4,4.19),Vector2(8.4,5.75)],
		"Guest": [Vector2(5,7.81),Vector2(3.43,7.81)],
		"Bedroom": [Vector2(5,7.81),Vector2(6.99,7.81)],
		"Store": [Vector2(5.01,7.77),Vector2(5.01,9.42)],
		"Passage": [Vector2(5.06,4.35),Vector2(6.94,4.35)],
		"Table": [Vector2(9.93,0.87),Vector2(10.03,2.88)],
		"Arch": [Vector2(10.03,2.88),Vector2(10.63,4.6)]
	}
	for id: String in routes:
		var route: Array = routes[id]
		var start := Vector3(route[0].x, 0.01, route[0].y)
		var end := Vector3(route[1].x, 0.01, route[1].y)
		player.position = start
		player.velocity = Vector3.ZERO
		player.camera.look_at_from_position(start + Vector3.UP * 1.55, end + Vector3.UP * 1.55)
		await physics_frame
		var opening := "Entry" if id == "Exit" else id
		var door := home.get_node_or_null("Doors/" + opening + "/Leaf") as Door
		if door:
			assert(player.find_door() == door, "Cannot aim at " + id)
			door.toggle()
			for i in 55:
				await process_frame
			if opening == "Entry":
				var center := (door.get_node("Body/Box") as CollisionShape3D).global_position
				assert(center.z < 3.43, "Main door must swing out onto the landing")
		for i in 90:
			await physics_frame
			if player.position.distance_to(end) < 0.09:
				break
			player.walk((end - start).normalized(), 1.0 / 60)
		print("Walk ", id, " to ", player.position)
		assert(player.position.distance_to(end) < 0.1, "Blocked at " + id)
		if door:
			door.toggle()
			if opening == "Entry":
				for i in 55:
					await process_frame
				assert(player.test_move(player.transform, start - end), "Closed entry should block passage")
	for id in ["SideBalcony","BedroomBalcony"]:
		if not await check_balcony(player, home.get_node("Doors/" + id)):
			return false
	var tour: Tour = home.get_node("Tour")
	for choice in tour.choices:
		assert(tour.start(choice.id))
		for i in 51:
			tour._elapsed = choice.seconds * i / 51.0
			assert(tour.show_frame())
			assert(tour.position.is_finite())
		tour.stop()
	print("Apartment finishes, lighting, landing, openings and tours passed")
	return true

func check_balcony(player: Player, frame: Node3D) -> bool:
	var leaf: Door = frame.get_node("Left")
	var fixed: Node3D = frame.get_node("Right")
	assert(not (fixed is Door) and not fixed.has_node("Lever"))
	assert(leaf.has_node("Lever"))
	var fixed_center := (fixed.get_node("Body/Box") as CollisionShape3D).global_position
	player.position = Vector3(frame.position.x - 1.36,0.01,fixed_center.z)
	player.camera.look_at_from_position(player.position + Vector3.UP * 1.55, fixed_center)
	await physics_frame
	assert(player.find_door() == null, "Fixed panel should not offer an interaction")
	call_group("doors", "hold_open", true)
	await physics_frame
	assert(leaf.rotation.y < -1.5 and fixed.rotation.is_zero_approx())
	assert(player.test_move(player.transform, Vector3.RIGHT * 2.0), "Right panel must block passage")
	call_group("doors", "hold_open", false)
	await physics_frame
	var center := (leaf.get_node("Body/Box") as CollisionShape3D).global_position
	var room := Vector3(frame.position.x - 1.36,0.01,center.z)
	var deck := Vector3(frame.position.x + 0.81,0.01,center.z)
	player.position = room
	for target: Vector3 in [deck,room]:
		var eye := player.position + Vector3.UP * 1.55
		player.camera.look_at_from_position(eye, center)
		await physics_frame
		assert(player.find_door() == leaf, "Cannot aim at " + str(leaf.get_path()))
		assert(player.test_move(player.transform, target - player.position))
		leaf.toggle()
		for i in 55:
			await process_frame
		player.velocity = Vector3.ZERO
		for i in 70:
			await physics_frame
			if player.position.distance_to(target) < 0.08:
				break
			player.walk(Vector3.RIGHT if target == deck else Vector3.LEFT, 1.0 / 60)
		assert(player.position.distance_to(target) < 0.1, "Blocked at " + str(leaf.get_path()))
		if target == deck:
			assert(player.is_on_floor())
			assert(player.test_move(player.transform, Vector3.RIGHT), "Missing parapet")
		leaf.toggle()
		for i in 55:
			await process_frame
	print("Walked out and back through ", leaf.get_path())
	return true

