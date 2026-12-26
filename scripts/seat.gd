extends RefCounted

var model: Node3D
var collider: StaticBody3D
var cushion: Vector3
var facing: Vector3
var pull: float
var home: Vector3

func _init(node: Node3D, body: StaticBody3D, point: Vector3, direction: Vector3, travel := 0.0) -> void:
	model = node
	collider = body
	cushion = point
	facing = node.global_basis * direction
	facing = facing.normalized()
	pull = travel
	home = node.position

static func collect(furniture: Node3D) -> Array:
	var seats: Array = []
	var dining := furniture.get_node_or_null("diningSet") as Node3D
	if dining:
		# The imported collider combines all four chairs and the table.
		dining.get_node("Collision").free()
		mesh_collision(dining.get_node("Table"))
		if dining.get_meta("seat_from_open_side", false):
			# The window side has no room to withdraw a chair.
			dining.get_node("Chair").position = Vector3(-0.27, 0, -0.52)
			var wall_chair := dining.get_node("Chair 3") as Node3D
			wall_chair.position = Vector3(0.27, 0, -0.52)
			wall_chair.rotation.y = 0.0
		for chair_name in ["Chair", "Chair 2", "Chair 3", "Chair 4"]:
			var chair := dining.get_node(chair_name) as Node3D
			var travel := 0.57 if chair.position.z < -0.5 else 0.77
			seats.append(new(chair, mesh_collision(chair), Vector3(0, 0.46, 0.015), Vector3.BACK, travel))
	var lounge := furniture.get_node_or_null("livingTvChairWest") as Node3D
	if lounge:
		seats.append(new(lounge, lounge.get_node("Collision"), Vector3(0, 0.46, 0.015), Vector3.BACK, 0.20))
	var office := furniture.get_node_or_null("OfficeTV") as Node3D
	if office:
		var chair := office.get_node("Chair") as Node3D
		var body := StaticBody3D.new()
		chair.add_child(body)
		for shape_name in ["ChairSeat", "ChairBack"]:
			office.get_node("Collision/" + shape_name).reparent(body)
		seats.append(new(chair, body, Vector3(0, 0.51, 0.035), Vector3.FORWARD, 0.24))
	var sofa := furniture.get_node_or_null("livingSofa") as Node3D
	if sofa:
		var body := sofa.get_node("Collision") as StaticBody3D
		var cushions := sofa.get_node("scale") as Node3D
		for x in [-0.74, 0.0]:
			seats.append(new(cushions, body, Vector3(x, 0.49, 0.03), Vector3.BACK))
		seats.append(new(cushions, body, Vector3(1.02, 0.49, 0.78), Vector3.RIGHT))
	return seats

static func mesh_collision(model_root: Node3D) -> StaticBody3D:
	var vertices := PackedVector3Array()
	var inverse := model_root.global_transform.affine_inverse()
	for mesh: MeshInstance3D in model_root.find_children("*", "MeshInstance3D", true, false):
		var to_model := inverse * mesh.global_transform
		for vertex in mesh.mesh.get_faces():
			vertices.append(to_model * vertex)
	var geometry := ConcavePolygonShape3D.new()
	geometry.set_faces(vertices)
	var shape := CollisionShape3D.new()
	shape.shape = geometry
	var body := StaticBody3D.new()
	model_root.add_child(body)
	body.add_child(shape)
	return body

func resting_position() -> Vector3:
	return model.to_global(cushion)

func pull_back(space: PhysicsDirectSpaceState3D, player: RID, mask: int) -> bool:
	if is_zero_approx(pull):
		return true
	var box := BoxShape3D.new()
	box.size = Vector3(0.44, 0.68, 0.45)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = mask
	query.exclude = [collider.get_rid(), player]
	query.transform = Transform3D(Basis.looking_at(-facing), model.global_position + Vector3.UP * 0.40)
	query.motion = -facing * pull
	if space.cast_motion(query)[0] < 0.99:
		return false
	query.transform.origin += query.motion
	query.motion = Vector3.ZERO
	return space.intersect_shape(query, 1).is_empty()

func move_chair(out: bool, tween: Tween) -> void:
	if is_zero_approx(pull):
		return
	var parent := model.get_parent() as Node3D
	var target := home
	if out:
		target -= parent.global_basis.inverse() * facing * pull
	tween.parallel().tween_property(model, "position", target, 0.28)
