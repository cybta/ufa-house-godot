class_name CustomPapers
## Wallpapers the player imported. Each picture is copied to user://wallpapers, so the original
## file can be moved or deleted. papers.json lists them in the same form as data/scene.json.

const FOLDER := "user://wallpapers"
const LIST := FOLDER + "/papers.json"
const MAX_PIXELS := 2048
const DEFAULT_WIDTH := 0.53 # metres, a common roll width

static var _textures: Dictionary[String, Texture2D] = {}

static func all() -> Array:
	if not FileAccess.file_exists(LIST):
		return []
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(LIST))
	if saved is not Array:
		return []
	return saved.filter(func(f: Dictionary) -> bool: return FileAccess.file_exists(f.file))

static func save(finishes: Array) -> void:
	var file := FileAccess.open(LIST, FileAccess.WRITE)
	if file == null:
		push_error("Could not save the wallpaper list: " + error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(finishes.filter(is_custom), "\t"))

static func is_custom(finish: Dictionary) -> bool:
	return finish.has("file")

## Copies a picture in and returns its finish, or {} if it is not a picture Godot can read.
static func import_picture(path: String) -> Dictionary:
	var image := Image.load_from_file(path)
	if image == null or image.is_empty():
		return {}
	if image.is_compressed() and image.decompress() != OK:
		return {}
	var longest := maxi(image.get_width(), image.get_height())
	if longest > MAX_PIXELS:
		var shrink := float(MAX_PIXELS) / longest
		image.resize(maxi(1, roundi(image.get_width() * shrink)), maxi(1, roundi(image.get_height() * shrink)),
				Image.INTERPOLATE_LANCZOS)
	if image.detect_alpha() != Image.ALPHA_NONE: # see-through parts become white paper
		image.convert(Image.FORMAT_RGBA8)
		var paper := Image.create_empty(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8)
		paper.fill(Color.WHITE)
		paper.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i.ZERO)
		image = paper
	image.convert(Image.FORMAT_RGB8)

	DirAccess.make_dir_recursive_absolute(FOLDER)
	var id := "custom-%d" % int(Time.get_unix_time_from_system() * 1000.0)
	var file := "%s/%s.jpg" % [FOLDER, id]
	if image.save_jpg(file, 0.95) != OK:
		return {}
	var finish := {"id": id, "name": path.get_file().get_basename().left(28), "file": file, "roughness": 0.88}
	set_width(finish, DEFAULT_WIDTH, image.get_size())
	return finish

## Real width of one repeat. The height follows the picture.
static func set_width(finish: Dictionary, width: float, pixels: Vector2) -> void:
	finish.sizeM = [width, width * pixels.y / pixels.x]

static func delete_picture(finish: Dictionary) -> void:
	_textures.erase(finish.file)
	DirAccess.remove_absolute(finish.file)

static func texture(finish: Dictionary) -> Texture2D:
	if not _textures.has(finish.file):
		var image := Image.load_from_file(finish.file)
		if image == null:
			return null
		image.generate_mipmaps()
		_textures[finish.file] = ImageTexture.create_from_image(image)
	return _textures[finish.file]

static func material(finish: Dictionary) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = preload("res://shaders/wallpaper.gdshader")
	result.set_shader_parameter("albedo_map", texture(finish))
	result.set_shader_parameter("tile_size", Vector2(finish.sizeM[0], finish.sizeM[1]))
	result.set_shader_parameter("roughness", finish.roughness)
	return result
