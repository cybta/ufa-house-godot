class_name Tour
extends Camera3D
## Plays the house tour or a single-room fly-in. Doors stand open while it runs.

signal finished

var choices: Array[Dictionary] = [] # {id, label, floor, shots, seconds}
var playing := false
var _shots: Array = []
var _elapsed := 0.0
var _previous: Camera3D

func _ready() -> void:
	keep_aspect = KEEP_WIDTH
	near = 0.05
	far = 1000.0
	set_process(false)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tours.json"))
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
			_previous = get_viewport().get_camera_3d()
			playing = true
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
		var pose := shot.pose(time / shot.seconds)
		look_at_from_position(pose[0], pose[1])
		fov = rad_to_deg(2.0 * atan(17.5 / shot.focal_length)) # 35 mm film
		return true
	return false
