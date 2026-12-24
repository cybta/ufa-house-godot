class_name Mirror
extends MeshInstance3D
## Planar mirror. The mesh lies in its local XY plane and faces +Z.
## A second camera sits at the mirrored eye position and uses the mirror's rectangle as its
## window, so its near plane is the glass itself and nothing behind the wall is drawn.

const GLASS_LAYER := 1 << 19 # hidden from the reflection cameras

## The reflection is only rendered while the viewer is inside this box.
@export var active_area := AABB(Vector3(-100, -100, -100), Vector3(200, 200, 200))
@export var pixels_per_metre := 1200.0
@export_range(0.0, 1.0) var reflectance := 1.0

var _viewport: SubViewport
var _camera: Camera3D
var _rect: Rect2
var _reflection_size: Vector2i
var _idle_seconds := 0.0
const IDLE_SIZE := Vector2i(2, 2)

func _ready() -> void:
	process_priority = 100 # after the player has moved the camera
	layers = GLASS_LAYER
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := mesh.get_aabb()
	_rect = Rect2(box.position.x, box.position.y, box.size.x, box.size.y)
	_viewport = SubViewport.new()
	_camera = Camera3D.new()
	_reflection_size = Vector2i((_rect.size * pixels_per_metre).round())
	_viewport.size = IDLE_SIZE
	_viewport.use_hdr_2d = true # linear colour: the main view does the tone mapping
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_viewport.add_child(_camera)
	_camera.cull_mask &= ~GLASS_LAYER
	_camera.environment = linear_environment()

	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/mirror.gdshader")
	material.set_shader_parameter("reflection", _viewport.get_texture())
	material.set_shader_parameter("reflectance", reflectance)
	material.set_shader_parameter("rect_min", _rect.position)
	material.set_shader_parameter("rect_size", _rect.size)
	material_override = material

func linear_environment() -> Environment:
	var env := get_world_3d().environment.duplicate() as Environment
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = false
	env.ssao_enabled = false # wrong at the edges of an off-centre view
	return env

func _process(delta: float) -> void:
	var viewer := get_viewport().get_camera_3d()
	var eye := to_local(viewer.global_position)
	var active := is_visible_in_tree() and eye.z > 0.02 and active_area.has_point(viewer.global_position) \
			and in_view(viewer)
	_viewport.render_target_update_mode = \
			SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if not active:
		# Allow quick turns without reallocating the reflection every frame.
		_idle_seconds += delta
		if _idle_seconds > 3.0 and _viewport.size != IDLE_SIZE:
			_viewport.size = IDLE_SIZE
		return
	_idle_seconds = 0.0
	if _viewport.size != _reflection_size:
		_viewport.size = _reflection_size
	var room := get_world_3d().environment # its light follows the time of day
	_camera.environment.ambient_light_energy = room.ambient_light_energy
	_camera.environment.ambient_light_color = room.ambient_light_color
	# Looking out of the glass along local +Z, so the camera's right is local -X
	_camera.global_transform = global_transform * Transform3D(
			Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD), Vector3(eye.x, eye.y, -eye.z))
	var centre := _rect.get_center()
	_camera.set_frustum(_rect.size.y, Vector2(eye.x - centre.x, centre.y - eye.y), eye.z, viewer.far)

func in_view(viewer: Camera3D) -> bool:
	var corners := [_rect.position, _rect.end, Vector2(_rect.position.x, _rect.end.y),
			Vector2(_rect.end.x, _rect.position.y)]
	for plane: Plane in viewer.get_frustum():
		if corners.all(func(c: Vector2) -> bool: return plane.is_point_over(to_global(Vector3(c.x, c.y, 0)))):
			return false
	return true
