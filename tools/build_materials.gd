extends SceneTree
# Step 1 of the build: saves the shared materials that tools/model_import.gd puts on the models.
# Run: godot --headless --path . -s res://tools/build_materials.gd

func _init() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/scene.json"))
	for finish: Dictionary in data.finishes:
		if finish.id == "original":
			continue
		var mat: Material
		if finish.has("map"):
			mat = ShaderMaterial.new()
			mat.shader = load("res://shaders/wallpaper.gdshader")
			mat.set_shader_parameter("albedo_map", load("res:/" + finish.map))
			if finish.has("normalMap"):
				mat.set_shader_parameter("normal_map", load("res:/" + finish.normalMap))
			mat.set_shader_parameter("tile_size", Vector2(finish.sizeM[0], finish.sizeM[1]) * 0.75)
			mat.set_shader_parameter("roughness", finish.roughness)
		else:
			mat = StandardMaterial3D.new()
			mat.albedo_color = Color(finish.color)
			mat.roughness = finish.roughness
		save(mat, "finish-" + finish.id)

	var beige := StandardMaterial3D.new()
	beige.albedo_color = Color("#ffe0b9")
	beige.roughness = 0.53
	beige.cull_mode = BaseMaterial3D.CULL_DISABLED
	save(beige, "kitchenBeige")

	var ground := StandardMaterial3D.new()
	ground.albedo_texture = load("res://textures/ground/mud-leaves-color.jpg")
	ground.normal_enabled = true
	ground.normal_texture = load("res://textures/ground/mud-leaves-normal.jpg")
	ground.roughness_texture = load("res://textures/ground/mud-leaves-rough.jpg")
	ground.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	ground.uv1_scale = Vector3(16.2, 19.5, 1) # 32.4 x 39 m garden, one scan per 2 m
	ground.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	save(ground, "gardenGround")
	quit()

func save(mat: Material, id: String) -> void:
	mat.resource_name = id
	assert(ResourceSaver.save(mat, "res://materials/%s.tres" % id) == OK)
