extends SceneTree
# Shared scene assembly for main.tscn and douna_house.tscn.

var house: Node3D
var data: Dictionary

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
