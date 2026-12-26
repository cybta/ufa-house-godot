extends "res://tools/house_builder.gd"
# Step 2 of the build: writes scenes/main.tscn from data/scene.json (exported from the web app).
# Run after importing: godot --headless --path . -s res://tools/build_scene.gd
# This overwrites scenes/main.tscn, including any changes made to it in the editor.

const HOUSE_CENTER := Vector3(-7.5, 0, 4.5)

func _init() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/scene.json"))
	house = Node3D.new()
	house.name = "Main"
	house.set_script(load("res://scripts/main.gd"))
	house.set("tv_photo_directory", "res://textures/tv/saad")
	add_lighting()
	for group: Array in [["Fixed", data.fixed], ["Furniture", data.furniture], ["Switches", data.interactive]]:
		var parent := add(Node3D.new(), group[0])
		for model: Dictionary in group[1]:
			# A and C have custom furniture. Keep B clear for redesign.
			# The closed workshop is part of the garden GLB.
			if model.name in ["bigBed", "second Room bigBed", "third Room bigBed", "container"]:
				continue
			add_model(model, parent)
	for part: String in ["windows", "doors", "entrance_floor"]:
		instance("res://models/generated/%s.glb" % part, part.to_pascal_case(), house)
	add(Node3D.new(), "Porch").set_script(load("res://scripts/porch.gd"))
	instance("res://models/generated/garden.glb", "Garden", house).set_script(load("res://scripts/garden.gd"))
	instance("res://models/generated/intex_pool.glb", "IntexPool", house).position = Vector3(-8.8, 0, -6.5)
	instance("res://scenes/bmw_e21.tscn", "BMW_E21", house).transform = Transform3D(
			Basis(Vector3.UP, PI / 2), Vector3(-1.88, .02, 14.19))
	instance("res://scenes/rav4_xa50.tscn", "Toyota_RAV4", house).transform = Transform3D(
			Basis(Vector3.UP, PI / 2), Vector3(-1.88, .048, 11.55))
	instance("res://models/generated/mirrors.glb", "Mirrors", house.get_node("Furniture"))
	instance("res://models/entry-print.glb", "EntrancePrint", house.get_node("Furniture")).position = Vector3(-4.99, 0.6, 4.1)
	add_window_collision()
	add_lamps()
	instance("res://scenes/understairs.tscn", "Understairs", house.get_node("Furniture"))
	instance("res://scenes/hall_decor.tscn", "HallDecor", house.get_node("Furniture"))
	instance("res://scenes/bedroom_a.tscn", "BedroomA", house.get_node("Furniture")).position = Vector3(-10.85, 3.6, 0.15)
	instance("res://scenes/bedroom_c.tscn", "BedroomC", house.get_node("Furniture")).position = Vector3(-6.85, 3.6, 0.15)
	var office_tv := instance("res://scenes/office_tv.tscn", "OfficeTV", house.get_node("Furniture"))
	office_tv.position = Vector3(-6.85, 4.82, 7.425)
	office_tv.rotation.y = PI / 2.0
	instance("res://scenes/stair_lights.tscn", "StairLights", house.get_node("Lamps"))
	add_player()
	for part: Array in [[Node, "Walls"], [Camera3D, "Tour"], [Node, "Tools"]]:
		add(part[0].new(), part[1]).set_script(load("res://scripts/%s.gd" % part[1].to_lower()))

	var scene := PackedScene.new()
	assert(scene.pack(house) == OK)
	assert(ResourceSaver.save(scene, "res://scenes/main.tscn") == OK)
	print("Saved main.tscn with %d nodes" % house.find_children("*", "", true, true).size())
	house.free()
	quit()

func add_window_collision() -> void:
	var body := add(StaticBody3D.new(), "WindowCollision")
	for w: Dictionary in data.windows:
		if w.get("pane") == "Terrace_Door":
			# Only the fixed pane and centre post. The sash carries its own body.
			add_box(body, Vector3(.877, w.height, .074), Transform3D(Basis.IDENTITY,
					vec(w.position) + Vector3(-.3615, w.height / 2.0, 0)))
			continue
		add_box(body, Vector3(w.width, w.height, 0.074), Transform3D(Basis(Vector3.UP, w.yaw),
				vec(w.position) + Vector3(0, w.height / 2.0, 0)))

func add_lamps() -> void:
	var lamps := add(Node3D.new(), "Lamps")
	instance("res://models/generated/lamps.glb", "Model", lamps)
	var lights := add(Node3D.new(), "Lights", lamps)
	for def: Dictionary in data.lights:
		if def.type != "SpotLight":
			continue
		var spot: SpotLight3D = add(SpotLight3D.new(), "Spot", lights)
		var position := vec(def.pos)
		var direction := (vec(def.target) - position).normalized()
		spot.look_at_from_position(position, position + direction,
				Vector3.FORWARD if absf(direction.y) > 0.99 else Vector3.UP)
		spot.light_color = Color(def.color[0], def.color[1], def.color[2]).linear_to_srgb()
		spot.light_energy = def.intensity / PI
		spot.light_specular = 1.0
		spot.spot_range = def.distance
		spot.spot_attenuation = 2.0
		spot.spot_angle = rad_to_deg(def.angle)
		spot.spot_angle_attenuation = 0.8

func add_lighting() -> void:
	var lighting := add(Node3D.new(), "Lighting")
	lighting.set_script(load("res://scripts/lighting.gd"))
	var sky: Sky3D = load("res://tools/sky_setup.gd").make()
	lighting.add_child(sky)
	sky.owner = house
	for part in sky.get_children():
		part.owner = house
