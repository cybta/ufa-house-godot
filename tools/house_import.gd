@tool
extends "res://tools/model_import.gd"

# F1 uses centimetres. Its local +Z points toward the hall, -X across the flight.
# Move only the sloping underside and its shared edges on the floor, landing
# and plaster. The base importer then builds collision from the revised mesh.
func _post_import(scene: Node) -> Object:
	var floor_mesh: MeshInstance3D = scene.find_child("F1", true, false)
	var source := floor_mesh.mesh as ArrayMesh
	var result := ArrayMesh.new()
	var moved := 0
	for i in source.get_surface_count():
		var arrays := source.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for j in points.size():
			var p := points[j]
			if p.x < -50.1 or p.x > 40.1 or p.y < 59.9 or p.y > 166.6:
				continue
			# Original soffit runs from (Z,Y) = (-210.7,60) to (-317.2,166.5).
			if absf(p.z + p.y + 150.7) < 0.1:
				points[j].z += 68.0
				moved += 1
		arrays[Mesh.ARRAY_VERTEX] = points
		result.add_surface_from_arrays(source.surface_get_primitive_type(i), arrays)
		result.surface_set_material(i, source.surface_get_material(i))
		result.surface_set_name(i, source.surface_get_name(i))
	if moved == 0:
		push_error("Could not locate the lower stair soffit in F1")
	else:
		result.resource_name = source.resource_name
		floor_mesh.mesh = result
	return super._post_import(scene)
