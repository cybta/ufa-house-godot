@tool
extends "res://tools/model_import.gd"
## The exporter batches the terrace frame and moving sash by material.
## Split connected parts at import so the original glazing and hardware stay intact.
const PIVOT := Vector3(.781, 0, .063)

func _post_import(scene: Node) -> Object:
	super._post_import(scene)
	var opening := scene.find_child("Window Body58", true, false) as Node3D
	var leaf := Node3D.new()
	leaf.name = "TerraceLeaf"
	leaf.position = PIVOT
	for part: MeshInstance3D in opening.find_children("*", "MeshInstance3D", true, false):
		split_part(part, leaf)
	opening.add_child(leaf)
	leaf.owner = scene
	for child in leaf.get_children():
		child.owner = scene
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	leaf.add_child(body)
	body.owner = scene
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(.72, 1.98, .10)
	collision.shape = shape
	collision.position = Vector3(.412, 1.085, .028) - PIVOT
	body.add_child(collision)
	collision.owner = scene
	leaf.set_script(load("res://scripts/door.gd"))
	return scene

func split_part(part: MeshInstance3D, leaf: Node3D) -> void:
	var arrays := part.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
	# Link triangles across UV seams and hard normals by shared positions.
	var neighbours := {}
	for i in range(0, index.size(), 3):
		for j in 3:
			neighbours.get_or_add(points[index[i+j]], []).append(i)
	var visited := {}
	var fixed := PackedInt32Array()
	var moving := PackedInt32Array()
	for i in range(0, index.size(), 3):
		if visited.has(i):
			continue
		var queue: Array[int] = [i]
		visited[i] = true
		var component := PackedInt32Array()
		var bounds := AABB(points[index[i]], Vector3.ZERO)
		while not queue.is_empty():
			var first: int = queue.pop_back()
			for j in 3:
				var k := index[first+j]
				component.append(k)
				bounds = bounds.expand(points[k])
				for other in neighbours[points[k]]:
					if not visited.has(other):
						visited[other] = true
						queue.append(other)
		# The centre post, perimeter lining and hinge pins remain on the jamb.
		if bounds.position.x > .045 and bounds.position.x < .75 and bounds.position.y > .09 and bounds.end.y < 2.08:
			moving.append_array(component)
		else:
			fixed.append_array(component)
	if moving.is_empty():
		return
	var material := part.mesh.surface_get_material(0)
	var sash := MeshInstance3D.new()
	sash.mesh = section(arrays, moving, material)
	sash.position = -PIVOT
	leaf.add_child(sash)
	if fixed.is_empty():
		part.free()
	else:
		part.mesh = section(arrays, fixed, material)

func section(arrays: Array, indices: PackedInt32Array, material: Material) -> ArrayMesh:
	arrays[Mesh.ARRAY_INDEX] = indices
	var surface := SurfaceTool.new()
	surface.create_from_arrays(arrays)
	surface.deindex()
	surface.index()
	var result := ImporterMesh.new()
	result.add_surface(Mesh.PRIMITIVE_TRIANGLES, surface.commit_to_arrays(), [], {}, material)
	result.generate_lods(25.0, 60.0, [])
	return result.get_mesh()
