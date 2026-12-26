extends MeshInstance3D
## Photo overlay for a TV screen whose local front points along +Z.

const REACH := 5.0
const PHOTO_SHADER := preload("res://shaders/tv_photo.gdshader")

var photos: PackedStringArray
var _directory: String
var _index := 0

func _init(screen: MeshInstance3D, directory: String, album: PackedStringArray) -> void:
	_directory = directory
	photos = album
	var bounds := screen.get_aabb()
	var quad := QuadMesh.new()
	quad.size = Vector2(bounds.size.x, bounds.size.y) - Vector2(0.008, 0.008)
	mesh = quad
	position = Vector3(bounds.get_center().x, bounds.get_center().y, bounds.end.z + 0.002)
	var photo_material := ShaderMaterial.new()
	photo_material.shader = PHOTO_SHADER
	photo_material.set_shader_parameter("screen_aspect", quad.size.aspect())
	material_override = photo_material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_to_group(Picker.IGNORE)
	hide()

func aim_distance(eye: Vector3, direction: Vector3) -> float:
	if not get_parent().is_visible_in_tree() or photos.is_empty():
		return INF
	var point := to_local(eye)
	var ray := global_basis.inverse() * direction
	if point.z <= 0.0 or ray.z >= -0.001:
		return INF
	var distance := -point.z / ray.z
	var target := point + ray * distance
	var half_size: Vector2 = mesh.size * 0.5
	if absf(target.x) > half_size.x or absf(target.y) > half_size.y:
		return INF
	return distance

func show_photo(step := 0) -> void:
	_index = posmod(_index + step, photos.size())
	var photo := load(_directory.path_join(photos[_index])) as Texture2D
	var photo_material := material_override as ShaderMaterial
	photo_material.set_shader_parameter("photo", photo)
	photo_material.set_shader_parameter("photo_aspect", photo.get_size().aspect())
	show()

func prompt() -> String:
	return "← / → Browse   %d / %d   ·   Esc Close" % [_index + 1, photos.size()]
