extends StaticBody3D

func _ready() -> void:
	# Use the same centre for all three meshes so there is no gap at a LOD switch.
	for part: MeshInstance3D in $Model.get_children():
		part.custom_aabb = AABB(Vector3(-1.09, 0, -2.34), Vector3(2.18, 1.65, 4.60))
		match part.name:
			"RAV4_Near":
				part.visibility_range_end = 7.0
			"RAV4_Middle":
				part.visibility_range_begin = 7.0
				part.visibility_range_end = 15.0
			"RAV4_Far":
				part.visibility_range_begin = 15.0
