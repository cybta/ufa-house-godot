class_name Tour
extends Camera3D
## Plays the house tour or a single-room fly-in. Doors stand open while it runs.

signal finished

const CLEARANCE := 0.2 # m: the lens stays this far from walls, furniture and closed wardrobes

@export_file("*.json") var tour_file := "res://data/tours.json"
var choices: Array[Dictionary] = [] # {id, label, floor, shots, seconds}
var playing := false
var _shots: Array = []
var _elapsed := 0.0
var _previous: Camera3D
var _shot: Shot
var _eye := Vector3.INF # where the lens was last frame; INF on a cut
var _lens := SphereShape3D.new()

func _ready() -> void:
	keep_aspect = KEEP_WIDTH
	near = 0.05
	far = 1000.0
	_lens.radius = CLEARANCE
	set_process(false)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(tour_file))
	add_choice("house", "Whole house", "", data.house.map(Shot.tracking))
	for room: Dictionary in data.rooms:
		add_choice(room.id, room.label, room.floor, [Shot.sweep(room.shot)])

func add_choice(id: String, label: String, storey: String, shots: Array) -> void:
	var total := 0.0
	for shot: Shot in shots:
		total += shot.seconds
	choices.append({"id": id, "label": label, "floor": storey, "shots": shots, "seconds": total})

func start(id: String) -> bool:
	for choice in choices:
		if choice.id == id:
			_shots = choice.shots
			_elapsed = 0.0
			_shot = null
			_previous = get_viewport().get_camera_3d()
			playing = true
			$"../Player".avatar.hide()
			get_tree().call_group("doors", "hold_open", true)
			current = true
			show_frame()
			set_process(true)
			return true
	return false

func stop() -> void:
	if not playing:
		return
	playing = false
	$"../Player".avatar.show()
	set_process(false)
	get_tree().call_group("doors", "hold_open", false)
	if _previous:
		_previous.current = true
	finished.emit()

func _process(delta: float) -> void:
	_elapsed += minf(delta, 0.1)
	if not show_frame():
		stop()

func show_frame() -> bool:
	var time := _elapsed
	for shot: Shot in _shots:
		if time > shot.seconds:
			time -= shot.seconds
			continue
		if shot != _shot:
			_shot = shot
			_eye = Vector3.INF
		var pose := shot.pose(time / shot.seconds)
		look_at_from_position(clear_view(pose[0], shot.pivot(time / shot.seconds)), pose[1])
		fov = rad_to_deg(2.0 * atan(17.5 / shot.focal_length)) # 35 mm film
		return true
	return false

## Moves the lens towards where the shot wants it, but never into a closet, a wall or a
## piece of furniture: it stops in front and slides along the surface instead.
func clear_view(wanted: Vector3, pivot: Vector3) -> Vector3:
	if pivot.is_finite() and not blocked(pivot):
		wanted = sweep(pivot, wanted) # pulled in towards the room's middle, like a boom arm
	_eye = wanted if not _eye.is_finite() else slide(_eye, wanted) # shots start where they were put
	return _eye

func query(from: Vector3, motion := Vector3.ZERO) -> PhysicsShapeQueryParameters3D:
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = _lens
	params.transform = Transform3D(Basis.IDENTITY, from)
	params.motion = motion
	var player := get_node_or_null("../Player") as CollisionObject3D
	if player:
		params.exclude = [player.get_rid()]
	return params

func blocked(at: Vector3) -> bool:
	return not get_world_3d().direct_space_state.intersect_shape(query(at), 1).is_empty()

## As far from `from` towards `to` as the lens fits.
func sweep(from: Vector3, to: Vector3) -> Vector3:
	var fraction := get_world_3d().direct_space_state.cast_motion(query(from, to - from))
	return from.lerp(to, fraction[0])

func slide(from: Vector3, to: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var fraction := space.cast_motion(query(from, to - from))
	if fraction[0] >= 1.0 or fraction[1] <= 0.0: # free, or already stuck inside: don't freeze
		return to
	var reached := from.lerp(to, fraction[0])
	var contact := space.get_rest_info(query(from.lerp(to, fraction[1])))
	if contact.is_empty():
		return reached
	return sweep(reached, reached + (to - reached).slide(contact.normal))
