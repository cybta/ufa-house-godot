class_name Player
extends CharacterBody3D
## First-person walk: WASD + mouse, climbs stairs, E opens doors.

const SPEED := 3.0 # m/s, a brisk indoor walk
const ACCELERATION := 9.0 # m/s2, a third of a second to full speed
const BRAKING := 12.0
const RUN_SPEED := 5.0
const HEAD_LAYER := 19
const HEAD_PARTS := ["Head", "Hair", "Eyes", "Eyebrows", "Eyelashes", "Teeth", "Tongue"]
const HEAD_SHADOW_PARTS := ["Head", "Hair"]
const AVATAR_BACK_OFFSET := 0.30 # Keep the view ahead of the animated collar and chest.
const IDLE := &"Carpenter_Idle"
const WALK := &"Carpenter_Walk"
const SIT_DOWN := &"Carpenter_SitDown"
const SITTING := &"Carpenter_Sitting"
const STAND_UP := &"Carpenter_StandUp"
const SIT_STEP := 0.459 # Forward displacement between the rig's seated and standing poses.
const SEATED_TURN_LIMIT := 100.0 * PI / 180.0
const Seat := preload("res://scripts/seat.gd")
const TvAlbum := preload("res://scripts/tv_album.gd")
const TURN_SMOOTHING := 16.0 # the view closes this share of the gap per second; lower is softer
const HEIGHT_SMOOTHING := 11.0 # the same for eye height, so stairs feel like a ramp
const STEP_HEIGHT := 0.32
const REACH := 2.4
const MOUSE_SENSITIVITY := 0.002

@onready var camera: Camera3D = $Camera
@onready var hint: Label = %Hint

var aimed_door: Door
var aimed_seat: Seat
var tv_albums: Array[TvAlbum]
var _aimed_tv: TvAlbum
var _open_tv: TvAlbum
var tool_hint := "" # shown when no door is in reach
var _yaw := 0.0 # where the mouse points; the view eases towards it
var _pitch := 0.0
var _view_yaw := 0.0 # not wrapped at 180 degrees, so a fast spin never turns back
var _before := Vector3.ZERO # position one physics tick ago
var _eye_height := 0.0
var _eye_base := 0.0
var avatar: Node3D
var _anim: AnimationPlayer
var _rig: Skeleton3D
var _eye_bone: int
var _seats: Array
var _seat: Seat
var _seat_tween: Tween
var _seat_blend := 0.0
var _seat_offset := 0.0
var _seat_yaw := 0.0
var _use_seat := false

func _ready() -> void:
	process_priority = -1 # move the camera before the mirrors and tools read it
	_yaw = rotation.y
	_view_yaw = _yaw
	_pitch = camera.rotation.x
	_before = global_position
	_eye_height = camera.position.y
	_eye_base = global_position.y
	avatar = preload("res://models/player/carpenter.glb").instantiate()
	add_child(avatar)
	# Rig faces +Z with eyes 1.787 m above the feet.
	avatar.rotation.y = PI
	avatar.scale = Vector3.ONE * (_eye_height / 1.787)
	camera.set_cull_mask_value(HEAD_LAYER, false)
	for mesh: MeshInstance3D in avatar.find_children("*", "MeshInstance3D", true, false):
		mesh.add_to_group(Picker.IGNORE)
		if String(mesh.name) in HEAD_PARTS:
			if String(mesh.name) in HEAD_SHADOW_PARTS:
				# Keep the animated shadow on the same render layers as the body.
				var shadow := mesh.duplicate(0) as MeshInstance3D
				shadow.name = String(mesh.name) + "Shadow"
				shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				shadow.add_to_group(Picker.IGNORE)
				mesh.get_parent().add_child(shadow)
			mesh.layers = 1 << (HEAD_LAYER - 1)
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_anim = avatar.find_child("AnimationPlayer", true, false)
	_rig = avatar.find_child("Skeleton3D", true, false)
	_eye_bone = _rig.find_bone("DEF-eye_master.L")
	for clip in [IDLE, WALK, SITTING]:
		_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_anim.animation_finished.connect(_seat_animation_finished)
	_anim.play(IDLE)
	var furniture := get_node_or_null("../Furniture") as Node3D
	if furniture:
		_seats = Seat.collect(furniture)

func _process(delta: float) -> void:
	var turn := 1.0 - exp(-TURN_SMOOTHING * delta)
	_view_yaw = lerpf(_view_yaw, _yaw, turn)
	rotation.y = _view_yaw
	camera.rotation.x = lerpf(camera.rotation.x, _pitch, turn)
	# Physics runs at 60 Hz: fill in the frames between ticks
	var feet := _before.lerp(global_position, Engine.get_physics_interpolation_fraction())
	_eye_base = lerpf(_eye_base, feet.y, 1.0 - exp(-HEIGHT_SMOOTHING * delta))
	camera.global_position = Vector3(feet.x, _eye_base + _eye_height, feet.z)
	avatar.global_position = feet + global_basis.z * (AVATAR_BACK_OFFSET * avatar.scale.x)
	if _seat:
		var anchor := _seat.resting_position() + _seat.facing * (_seat_offset * avatar.scale.x)
		anchor.y -= 0.51 * avatar.scale.y
		avatar.global_position = avatar.global_position.lerp(anchor, _seat_blend)
		avatar.global_rotation.y = lerp_angle(_view_yaw + PI, _seat_yaw + PI, _seat_blend)
		var eye := _rig.get_bone_global_pose(_eye_bone).origin
		eye.x = 0.0
		# Keep the lens ahead of the collar even as the character leans forward.
		eye.z += 0.14
		camera.global_position = camera.global_position.lerp(_rig.to_global(eye), _seat_blend)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_turn_view(event.relative)
	elif event is InputEventKey and event.pressed and not event.echo:
		if _tv_input(event.physical_keycode):
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif event.physical_keycode == KEY_E:
			if _seat or aimed_seat:
				_use_seat = true
				get_viewport().set_input_as_handled()
			elif aimed_door:
				aimed_door.toggle()

func _turn_view(relative: Vector2) -> void:
	_yaw -= relative.x * MOUSE_SENSITIVITY
	if _seat:
		_yaw = clampf(_yaw, _seat_yaw - SEATED_TURN_LIMIT, _seat_yaw + SEATED_TURN_LIMIT)
	_pitch = clampf(_pitch - relative.y * MOUSE_SENSITIVITY, -1.55, 1.55)

func _physics_process(delta: float) -> void:
	if _use_seat:
		_use_seat = false
		if _seat:
			if _anim.current_animation == SITTING:
				hint.text = ""
				_anim.play(STAND_UP)
		elif aimed_seat and aimed_seat.model.is_visible_in_tree() and is_on_floor():
			_sit(aimed_seat)
	if _seat:
		if not update_tv_hint():
			hint.text = "[E] Stand up" if _anim.current_animation == SITTING else ""
		return
	var input := Vector2.ZERO
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		input.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		input.y = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	walk(basis * Vector3(input.x, 0, input.y).normalized(), delta, Input.is_physical_key_pressed(KEY_SHIFT))
	var hit := _interaction_hit()
	aimed_door = hit.collider.get_parent() as Door if hit else null
	aimed_seat = null
	var nearest := INF
	for seat: Seat in _seats:
		if hit and hit.collider == seat.collider and seat.model.is_visible_in_tree():
			var distance := seat.resting_position().distance_squared_to(hit.position)
			if distance < nearest:
				aimed_seat = seat
				nearest = distance
	if update_tv_hint():
		return
	if aimed_seat:
		hint.text = "[E] Sit down" if aimed_seat.pull_back(
			get_world_3d().direct_space_state, get_rid(), collision_mask) else "Chair needs more room"
	else:
		hint.text = tool_hint if aimed_door == null else aimed_door.prompt()

func _sit(seat: Seat) -> void:
	if not seat.pull_back(get_world_3d().direct_space_state, get_rid(), collision_mask):
		return
	_seat = seat
	aimed_door = null
	aimed_seat = null
	velocity = Vector3.ZERO
	_before = global_position
	var facing_yaw := atan2(-seat.facing.x, -seat.facing.z)
	_seat_yaw = _view_yaw + angle_difference(_view_yaw, facing_yaw)
	_yaw = _seat_yaw
	_pitch = 0.0
	_seat_offset = SIT_STEP
	hint.text = ""
	_anim.speed_scale = 1.0
	_anim.play(IDLE)
	_seat_tween = create_tween()
	seat.move_chair(true, _seat_tween)
	_seat_tween.parallel().tween_property(self, "_seat_blend", 1.0, 0.32).set_trans(Tween.TRANS_SINE)
	_seat_tween.tween_callback(_anim.play.bind(SIT_DOWN))

func _seat_animation_finished(clip: StringName) -> void:
	if not _seat:
		return
	if clip == SIT_DOWN:
		_seat_offset = 0.0
		_anim.play(SITTING)
		hint.text = "[E] Stand up"
	elif clip == STAND_UP:
		hint.text = ""
		# The stand-up clip ends one step ahead of its starting anchor.
		_seat_offset = SIT_STEP
		_anim.play(IDLE)
		_seat_tween = create_tween()
		_seat.move_chair(false, _seat_tween)
		_seat_tween.parallel().tween_property(self, "_seat_blend", 0.0, 0.32).set_trans(Tween.TRANS_SINE)
		_seat_tween.tween_callback(leave_seat)

func leave_seat() -> void:
	if not _seat:
		return
	if _seat_tween and _seat_tween.is_running():
		_seat_tween.kill()
	if _seat.pull > 0.0:
		_seat.model.position = _seat.home
	_seat = null
	_seat_blend = 0.0
	_use_seat = false
	_anim.play(IDLE)

func has_seat_interaction() -> bool:
	return _seat != null or aimed_seat != null

func has_tv_interaction() -> bool:
	return _open_tv != null or _aimed_tv != null

func close_tv() -> void:
	if _open_tv:
		_open_tv.hide()
		_open_tv = null

func _tv_input(key: Key) -> bool:
	if _open_tv:
		match key:
			KEY_LEFT: _open_tv.show_photo(-1)
			KEY_RIGHT: _open_tv.show_photo(1)
			KEY_ESCAPE, KEY_E: close_tv()
			_: return false
		return true
	if key == KEY_E and _aimed_tv:
		_open_tv = _aimed_tv
		_open_tv.show_photo()
		return true
	return false

func update_tv_hint() -> bool:
	_aimed_tv = null
	var eye := camera.global_position
	if _open_tv:
		if _open_tv.is_visible_in_tree() and eye.distance_to(_open_tv.global_position) <= TvAlbum.REACH:
			hint.text = _open_tv.prompt()
			return true
		close_tv()
	var nearest := TvAlbum.REACH
	for album in tv_albums:
		var distance := album.aim_distance(eye, -camera.global_basis.z)
		if distance < nearest and _interaction_hit(maxf(0.001, distance - 0.012)).is_empty():
			_aimed_tv = album
			nearest = distance
	if _aimed_tv:
		hint.text = "[E] View TV photos"
	return _aimed_tv != null

func walk(direction: Vector3, delta: float, running := false) -> void:
	_before = global_position
	var rate := BRAKING if direction == Vector3.ZERO else ACCELERATION
	var speed := RUN_SPEED if running else SPEED
	var pace := Vector2(velocity.x, velocity.z).move_toward(Vector2(direction.x, direction.z) * speed, rate * delta)
	velocity.x = pace.x
	velocity.z = pace.y
	velocity.y = 0.0 if is_on_floor() else velocity.y + get_gravity().y * delta
	if is_on_floor() and direction != Vector3.ZERO:
		step_up(direction * speed * delta)
	move_and_slide()
	var moving := Vector2(velocity.x, velocity.z).length() if is_on_floor() else 0.0
	var clip := WALK if moving > 0.4 else IDLE
	var backwards := velocity.dot(basis.z) > 0.1
	if _anim.current_animation != clip:
		_anim.play(clip, 0.16, 1.0, backwards and clip == WALK)
	# Match the simulator's in-place 1.2 m/s walk to actual speed.
	_anim.speed_scale = 1.0
	if clip == WALK:
		_anim.speed_scale = moving / (1.2 * avatar.scale.x) * (-1.0 if backwards else 1.0)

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
	var hit := _interaction_hit()
	return hit.collider.get_parent() as Door if hit else null

func _interaction_hit(reach := REACH) -> Dictionary:
	var from := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from - camera.global_basis.z * reach)
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)
