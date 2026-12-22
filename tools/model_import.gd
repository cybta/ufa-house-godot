@tool
extends EditorScenePostImport
# Runs on every .glb import. Matches three.js' reading of the file (light units, specular),
# applies the web app's material swaps, and adds collision.

const EXTERIOR_PLASTER := ["wall-f1-x+380--58", "wall-f1-x-1120--56", "wall-f1-y+20--67", "wall-f1-y-920--67"]
# Plaster runs that continue into the open dining area get a warm tint
const LIVING_PLASTER := ["wall-f1-x+1085--17", "wall-f1-y-15--67", "wall-f1-y+375--91",
	"wall-f1-x-835-0", "wall-f1-x+975-0"]

# Bathroom chrome and gold look washed out at the brightness stored in the models
const FITTINGS := ["rain-shower.glb", "rain-shower-chrome.glb", "bathroom-vanity.glb", "utility-vanity.glb",
	"utility-heater.glb", "mirrors.glb"]
const FITTING_METALS := ["Champagne gold | satin PVD", "Polished chrome", "Polished trim", "Satin spray plates",
	"Flexible metal hose", "Brushed gold", "Champagne brass", "mirrors_c5a36d_31"]
const FITTING_BRIGHTNESS := 0.6 # 1 = as in the model; lower is darker

var data: Dictionary
var gltf: Dictionary
var materials := {}
var textures := {}

func _post_import(scene: Node) -> Object:
	var path := get_source_file()
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/scene.json"))
	gltf = read_gltf(path)
	var web_path := path.replace("res://models/", "/3dmodels/")
	var placement := {}
	for model: Dictionary in data.fixed + data.furniture + data.interactive:
		if model.model == web_path:
			placement = model
			break

	if path.ends_with("house-finished.glb"):
		remove_cad_openings(scene)
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D"):
		for i in mesh.mesh.get_surface_count():
			mesh.mesh.surface_set_material(i, convert_material(mesh.mesh.surface_get_material(i), placement))
		setup_wall(mesh)
	for light: Light3D in scene.find_children("*", "Light3D"):
		convert_light(light)
	for node_name: String in placement.get("nodeOffsets", {}):
		var o: Array = placement.nodeOffsets[node_name]
		(scene.find_child(node_name) as Node3D).position += Vector3(o[0], o[1], o[2])

	if path.ends_with("/mirrors.glb"):
		setup_mirrors(scene)
	if path.ends_with("/doors.glb"):
		setup_doors(scene)
	elif not placement.is_empty() and not placement.has("collisionBoxes"):
		add_mesh_collision(scene)
	return scene

func read_gltf(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	file.seek(12)
	var length := file.get_32()
	file.seek(20)
	return JSON.parse_string(file.get_buffer(length).get_string_from_utf8())

# The rebuilt windows and doors replace the CAD ones
func remove_cad_openings(scene: Node) -> void:
	var names := ["Main_Door"]
	for window: Dictionary in data.windows:
		names.append(window.frame)
		if window.has("pane"):
			names.append(window.pane)
	var found := 0
	for node in scene.find_children("*", "Node3D"):
		if String(node.name).replace(" ", "_") in names:
			node.get_parent().remove_child(node)
			node.free()
			found += 1
	if found != names.size():
		push_error("House openings: removed %d of %d" % [found, names.size()])

func convert_material(source: Material, placement: Dictionary) -> Material:
	if source == null:
		return null
	if materials.has(source):
		return materials[source]
	var mat := source as BaseMaterial3D
	var result: Material = source
	var swap: String = placement.get("surfaces", {}).get(source.resource_name, "")
	if swap:
		result = load("res://materials/%s.tres" % swap)
	elif mat and mat.resource_name == "MirrorWash":
		result = ShaderMaterial.new()
		result.shader = load("res://shaders/mirror_wash.gdshader")
	elif mat:
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		add_mipmaps(mat)
		if get_source_file().get_file() in FITTINGS and mat.resource_name in FITTING_METALS:
			var tone := mat.albedo_color.srgb_to_linear() * FITTING_BRIGHTNESS
			mat.albedo_color = Color(tone, mat.albedo_color.a).linear_to_srgb()
		# The importer's depth pre-pass makes glass cast shadows, which keeps the sun out
		if mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var extensions := gltf_material_extensions(mat.resource_name)
		var specular: Dictionary = extensions.get("KHR_materials_specular", {})
		var tint: Array = specular.get("specularColorFactor", [1, 1, 1])
		# F0 is 0.04 * factor in glTF and 0.16 * specular^2 in Godot
		mat.metallic_specular = clampf(0.5 * sqrt(float(specular.get("specularFactor", 1.0)) * float(tint.max())), 0.0, 1.0)
		if extensions.has("KHR_materials_sheen"):
			result = cloth(mat, extensions.KHR_materials_sheen)
		if mat.resource_name in EXTERIOR_PLASTER:
			mat.albedo_texture = null
	materials[source] = result
	return result

func gltf_material_extensions(material_name: String) -> Dictionary:
	for info: Dictionary in gltf.get("materials", []):
		if info.get("name", "") == material_name:
			return info.get("extensions", {})
	return {}

func add_mipmaps(mat: BaseMaterial3D) -> void:
	for slot in BaseMaterial3D.TEXTURE_MAX:
		var texture := mat.get_texture(slot)
		if texture == null:
			continue
		if not textures.has(texture):
			var image := texture.get_image()
			if not image.has_mipmaps():
				image.generate_mipmaps(slot == BaseMaterial3D.TEXTURE_NORMAL)
			textures[texture] = ImageTexture.create_from_image(image)
		mat.set_texture(slot, textures[texture])

func cloth(mat: BaseMaterial3D, sheen: Dictionary) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.resource_name = mat.resource_name
	result.shader = load("res://shaders/cloth.gdshader")
	result.set_shader_parameter("base_color", mat.albedo_color)
	result.set_shader_parameter("albedo_map", mat.albedo_texture)
	if mat.normal_enabled:
		result.set_shader_parameter("normal_map", mat.normal_texture)
		result.set_shader_parameter("normal_depth", mat.normal_scale)
	result.set_shader_parameter("roughness", mat.roughness)
	var tint: Array = sheen.get("sheenColorFactor", [0, 0, 0])
	result.set_shader_parameter("sheen_color", Vector3(tint[0], tint[1], tint[2]))
	result.set_shader_parameter("sheen_roughness", sheen.get("sheenRoughnessFactor", 0.0))
	return result

func setup_wall(mesh: MeshInstance3D) -> void:
	for i in mesh.mesh.get_surface_count():
		var mat := mesh.mesh.surface_get_material(i)
		if mat == null or not mat.resource_name.begins_with("wall-"):
			continue
		if mat.resource_name in LIVING_PLASTER:
			(mat as BaseMaterial3D).albedo_color = Color("#ffe2c3")
		mesh.set_meta("wall_%d" % i, mat.resource_name)
		var finish: String = data.wall_defaults.get(mat.resource_name, "")
		if finish:
			mesh.set_surface_override_material(i, load("res://materials/finish-%s.tres" % finish))

# three.js: candela, inverse square with a smooth cut-off. Godot's energy is 1/PI of that.
func convert_light(light: Light3D) -> void:
	var defs: Array = gltf.extensions.KHR_lights_punctual.lights
	for node: Dictionary in gltf.nodes:
		if not node.get("extensions", {}).has("KHR_lights_punctual"):
			continue
		if String(node.name).validate_node_name() != String(light.name) and defs.size() > 1:
			continue
		var def: Dictionary = defs[node.extensions.KHR_lights_punctual.light]
		light.light_energy = def.get("intensity", 1.0) / PI
		light.light_specular = 1.0
		if light is OmniLight3D:
			light.omni_attenuation = 2.0
			light.omni_range = def.get("range", 5.0)
		return

# Reflections are only needed around the room each mirror hangs in (same limits as the web app)
func setup_mirrors(scene: Node) -> void:
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D"):
		if mesh.mesh.surface_get_material(0).resource_name != "MirrorGlass":
			continue
		mesh.set_script(load("res://scripts/mirror.gd"))
		if scene.find_child("EntranceMirror").is_ancestor_of(mesh):
			mesh.set("active_area", AABB(Vector3(-8.7, 0, 4.1), Vector3(6.7, 3.4, 1.81)))
		else:
			mesh.set("active_area", AABB(Vector3(-6.98, 0, 4), Vector3(2.88, 3.4, 4.9)))

func setup_doors(scene: Node) -> void:
	for opening: Dictionary in data.doors:
		var leaf := scene.find_child(opening.name + "Leaf") as Node3D
		var steel: bool = opening.get("steel", false)
		var jamb := 0.047 if steel else 0.035
		var thickness := 0.104 if steel else 0.04
		var width: float = opening.width - 2.0 * (jamb + (0.008 if steel else 0.004))
		var height := 2.1 - jamb - 0.014
		var shape := BoxShape3D.new()
		shape.size = Vector3(width, height, thickness)
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position = Vector3(-opening.hinge * width / 2.0, height / 2.0 + 0.01, -thickness / 2.0)
		var body := AnimatableBody3D.new()
		body.name = "Body"
		body.sync_to_physics = false
		leaf.add_child(body)
		body.add_child(collision)
		body.owner = scene
		collision.owner = scene
		leaf.set_script(load("res://scripts/door.gd"))
		leaf.set("hinge", opening.hinge)

func add_mesh_collision(scene: Node) -> void:
	var faces := PackedVector3Array()
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D"):
		if is_visual_only(mesh, scene):
			continue
		var xform := mesh.transform
		var parent := mesh.get_parent()
		while parent != scene and parent is Node3D:
			xform = parent.transform * xform
			parent = parent.get_parent()
		faces.append_array(xform * mesh.mesh.get_faces())
	if faces.is_empty():
		return
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var body := StaticBody3D.new()
	body.name = "Collision"
	var collision := CollisionShape3D.new()
	collision.name = "Shape"
	collision.shape = shape
	scene.add_child(body)
	body.add_child(collision)
	body.owner = scene
	collision.owner = scene

func is_visual_only(node: Node, scene: Node) -> bool:
	while node != scene:
		if node.has_meta("extras") and node.get_meta("extras").get("visualOnly", false):
			return true
		node = node.get_parent()
	return false
