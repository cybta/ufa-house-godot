extends StaticBody3D

func _ready() -> void:
	# All three source LODs must switch at the same distance from the same centre.
	for part: MeshInstance3D in $Model.get_children():
		part.custom_aabb = AABB(Vector3(-.88, 0, -2.22), Vector3(1.76, 1.39, 4.36))
		match part.name:
			"E21_Near":
				part.visibility_range_end = 5.5
			"E21_Middle":
				part.visibility_range_begin = 5.5
				part.visibility_range_end = 12.0
			"E21_Far":
				part.visibility_range_begin = 12.0
		for i in part.mesh.get_surface_count():
			var mat := part.mesh.surface_get_material(i) as StandardMaterial3D
			match mat.resource_name:
				"E21_paint":
					mat.albedo_color = Color("#999999")
				"E21_roundel", "E21_headlamp", "E21_red", "E21_amber":
					var detail := ShaderMaterial.new()
					detail.shader = preload("res://shaders/e21_details.gdshader")
					detail.set_shader_parameter("finish", ["E21_roundel", "E21_headlamp", "E21_red", "E21_amber"].find(mat.resource_name))
					part.set_surface_override_material(i, detail)
				"E21_glass":
					mat.albedo_color.a = .27
					mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					mat.cull_mode = BaseMaterial3D.CULL_BACK
