class_name Picker
## Finds the visible surface on a ray, testing the rendered triangles rather than the
## (simplified) collision shapes, so measurements are exact.

const IGNORE := &"no_pick" # group for overlays and markers

## Returns {position, normal (towards the viewer), mesh, surface}, or an empty dictionary.
static func pick(world: World3D, from: Vector3, direction: Vector3, reach: float, skip_transparent := false) -> Dictionary:
	var best := {}
	var nearest := reach
	for id in RenderingServer.instances_cull_ray(from, from + direction * reach, world.scenario):
		var mesh := instance_from_id(id) as MeshInstance3D
		if mesh == null or mesh.mesh == null or not mesh.is_visible_in_tree() or mesh.is_in_group(IGNORE):
			continue
		var to_mesh := mesh.global_transform.affine_inverse()
		var origin := to_mesh * from
		var local_direction := (to_mesh.basis * direction).normalized()
		var triangles := mesh.mesh.generate_triangle_mesh()
		# Step past see-through surfaces of the same mesh
		for attempt in 8:
			var hit := triangles.intersect_ray(origin, local_direction)
			if hit.is_empty():
				break
			var point: Vector3 = mesh.global_transform * hit.position
			var distance := from.distance_to(point)
			if distance >= nearest:
				break
			var surface := surface_of(mesh.mesh, hit.face_index)
			if is_ignored(mesh.get_active_material(surface), skip_transparent):
				origin = hit.position + local_direction * 0.0005
				continue
			var normal: Vector3 = (mesh.global_basis.inverse().transposed() * hit.normal).normalized()
			nearest = distance
			best = {"position": point, "normal": -normal if normal.dot(direction) > 0 else normal,
				"mesh": mesh, "surface": surface}
			break
	return best

static func surface_of(mesh: Mesh, face: int) -> int:
	for i in mesh.get_surface_count():
		var array_mesh := mesh as ArrayMesh
		if array_mesh == null:
			return 0
		var count := array_mesh.surface_get_array_index_len(i)
		if count == 0:
			count = array_mesh.surface_get_array_len(i)
		@warning_ignore("integer_division")
		var faces := count / 3
		if face < faces:
			return i
		face -= faces
	return 0

static func is_ignored(material: Material, skip_transparent: bool) -> bool:
	if material is ShaderMaterial:
		return material.shader.resource_path.ends_with("mirror_wash.gdshader")
	return skip_transparent and material is BaseMaterial3D \
			and material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
