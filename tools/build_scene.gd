extends SceneTree
# Step 2 of the build: writes scenes/main.tscn from data/scene.json (exported from the web app).
# Run after importing: godot --headless --path . -s res://tools/build_scene.gd
# This overwrites scenes/main.tscn, including any changes made to it in the editor.

const HOUSE_CENTER := Vector3(-7.5, 0, 4.5)

var house: Node3D
var data: Dictionary

func _init() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/scene.json"))
	house = Node3D.new()
	house.name = "Main"
	house.set_script(load("res://scripts/main.gd"))
	add_lighting()
	for group: Array in [["Fixed", data.fixed], ["Furniture", data.furniture], ["Switches", data.interactive]]:
		var parent := add(Node3D.new(), group[0])
		for model: Dictionary in group[1]:
			# A and C have custom furniture. Keep B clear for redesign.
			if model.name in ["bigBed", "second Room bigBed", "third Room bigBed"]:
				continue
			add_model(model, parent)
	for part: String in ["windows", "doors", "entrance_floor"]:
		instance("res://models/generated/%s.glb" % part, part.to_pascal_case(), house)
	add(Node3D.new(), "Porch").set_script(load("res://scripts/porch.gd"))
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

func add(node: Node, node_name: String, parent: Node = house) -> Node:
	node.name = node_name
	parent.add_child(node, true)
	node.owner = house
	return node

func instance(path: String, node_name: String, parent: Node) -> Node3D:
	return add((load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE), node_name, parent)

func vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func add_model(model: Dictionary, parent: Node) -> void:
	var node := instance(model.model.replace("/3dmodels/", "res://models/"), model.name, parent)
	# three.js applies Euler angles in XYZ order
	node.transform = Transform3D(Basis.from_euler(vec(model.get("rotation", [0, 0, 0])), EULER_ORDER_XYZ),
			vec(model.position))
	if model.has("collisionBoxes"):
		var body := add(StaticBody3D.new(), "Collision", node)
		for box: Dictionary in model.collisionBoxes:
			add_box(body, vec(box.args), Transform3D(Basis(), vec(box.position)))

func add_box(body: Node, size: Vector3, xform: Transform3D) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.transform = xform
	add(collision, "Box", body)

func add_window_collision() -> void:
	var body := add(StaticBody3D.new(), "WindowCollision")
	for w: Dictionary in data.windows:
		add_box(body, Vector3(w.width, w.height, 0.074), Transform3D(Basis(Vector3.UP, w.yaw),
				vec(w.position) + Vector3(0, w.height / 2.0, 0)))

func add_lighting() -> void:
	var lighting := add(Node3D.new(), "Lighting")
	lighting.set_script(load("res://scripts/lighting.gd"))
	var sky: Sky3D = load("res://tools/sky_setup.gd").make()
	lighting.add_child(sky)
	sky.owner = house
	for part in sky.get_children():
		part.owner = house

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

func add_player() -> void:
	var player: CharacterBody3D = add(CharacterBody3D.new(), "Player")
	player.set_script(load("res://scripts/player.gd"))
	player.position = Vector3(-3, 0.3, 8)
	player.floor_snap_length = 0.3
	var cylinder := CylinderShape3D.new() # flat foot: a capsule slips off stair edges
	cylinder.radius = 0.25
	cylinder.height = 1.67
	var collision := CollisionShape3D.new()
	collision.shape = cylinder
	collision.position.y = cylinder.height / 2.0
	add(collision, "Body", player)
	var camera: Camera3D = add(Camera3D.new(), "Camera", player)
	camera.position.y = 1.56 # eyes 11 cm below the top of a 1.67 m person
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = rad_to_deg(2.0 * atan(35.0 / 2.0 / 20.0)) # 20 mm lens on 35 mm film; wider makes rooms look too small
	camera.near = 0.05
	camera.far = 1000.0
	camera.current = true

	var hud := add(CanvasLayer.new(), "Hud")
	var vignette: ColorRect = add(ColorRect.new(), "Vignette", hud)
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.material = ShaderMaterial.new()
	vignette.material.shader = load("res://shaders/vignette.gdshader")
	var hint: Label = add(Label.new(), "Hint", hud)
	hint.unique_name_in_owner = true
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.position.y -= 60
	hint.add_theme_constant_override("outline_size", 6)
	hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
