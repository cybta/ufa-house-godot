class_name Player
extends CharacterBody3D
## First-person walk: WASD + mouse, climbs stairs, E opens doors.

const SPEED := 3.0 # m/s, a brisk indoor walk
const ACCELERATION := 9.0 # m/s2, a third of a second to full speed
const BRAKING := 12.0
const TURN_SMOOTHING := 16.0 # the view closes this share of the gap per second; lower is softer
const HEIGHT_SMOOTHING := 11.0 # the same for eye height, so stairs feel like a ramp
const STEP_HEIGHT := 0.32
const REACH := 2.4
const MOUSE_SENSITIVITY := 0.002

@onready var camera: Camera3D = $Camera
@onready var hint: Label = %Hint

var aimed_door: Door
var tool_hint := "" # shown when no door is in reach
var _yaw := 0.0 # where the mouse points; the view eases towards it
var _pitch := 0.0
var _view_yaw := 0.0 # not wrapped at 180 degrees, so a fast spin never turns back
var _before := Vector3.ZERO # position one physics tick ago
var _eye_height := 0.0
var _eye_base := 0.0

func _ready() -> void:
	process_priority = -1 # move the camera before the mirrors and tools read it
	_yaw = rotation.y
	_view_yaw = _yaw
	_pitch = camera.rotation.x
	_before = global_position
	_eye_height = camera.position.y
	_eye_base = global_position.y

func _process(delta: float) -> void:
	var turn := 1.0 - exp(-TURN_SMOOTHING * delta)
	_view_yaw = lerpf(_view_yaw, _yaw, turn)
	rotation.y = _view_yaw
	camera.rotation.x = lerpf(camera.rotation.x, _pitch, turn)
	# Physics runs at 60 Hz: fill in the frames between ticks
	var feet := _before.lerp(global_position, Engine.get_physics_interpolation_fraction())
	_eye_base = lerpf(_eye_base, feet.y, 1.0 - exp(-HEIGHT_SMOOTHING * delta))
	camera.global_position = Vector3(feet.x, _eye_base + _eye_height, feet.z)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * MOUSE_SENSITIVITY
		_pitch = clampf(_pitch - event.relative.y * MOUSE_SENSITIVITY, -1.55, 1.55)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif event.physical_keycode == KEY_E and aimed_door:
			aimed_door.toggle()

func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		input.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		input.y = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	walk(basis * Vector3(input.x, 0, input.y).normalized(), delta)
	aimed_door = find_door()
	hint.text = tool_hint if aimed_door == null else aimed_door.prompt()

func walk(direction: Vector3, delta: float) -> void:
	_before = global_position
	var rate := BRAKING if direction == Vector3.ZERO else ACCELERATION
	var pace := Vector2(velocity.x, velocity.z).move_toward(Vector2(direction.x, direction.z) * SPEED, rate * delta)
	velocity.x = pace.x
	velocity.z = pace.y
	velocity.y = 0.0 if is_on_floor() else velocity.y + get_gravity().y * delta
	if is_on_floor() and direction != Vector3.ZERO:
		step_up(direction * SPEED * delta)
	move_and_slide()

# A stair riser blocks the body: lift it onto the tread if there is a walkable top within reach.
func step_up(motion: Vector3) -> void:
	if not test_move(global_transform, motion):
		return
	var ahead := motion.normalized() * maxf(motion.length(), 0.08)
	var raised := global_transform.translated(Vector3.UP * STEP_HEIGHT)
	if test_move(global_transform, Vector3.UP * STEP_HEIGHT) or test_move(raised, ahead):
		return
	var landing := KinematicCollision3D.new()
	if test_move(raised.translated(ahead), Vector3.DOWN * STEP_HEIGHT, landing) \
			and landing.get_normal().y > 0.7:
		global_position.y += STEP_HEIGHT + landing.get_travel().y + 0.005

func find_door() -> Door:
	var from := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from - camera.global_basis.z * REACH)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.collider.get_parent() as Door if hit else null
