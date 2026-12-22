extends MeshInstance3D
## Simplified fixtures on the back wall. Local X runs right from the left
## corner in the photograph, Y up, Z out from the wall. Batch into one mesh.

const WHITE := Color("#e6e2d9")
const STEEL := Color("#535354")
const BRASS := Color("#af8750")
const RED := Color("#aa3431")
const BLUE := Color("#1977a3")
var batch := SurfaceTool.new()

func _ready() -> void:
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var enamel := StandardMaterial3D.new()
	enamel.vertex_color_use_as_albedo = true
	enamel.vertex_color_is_srgb = true
	enamel.roughness = 0.39
	batch.set_material(enamel)

	tank(Vector3(0.19, 0.81, 0.15), 0.21, 0.20, RED)
	tank(Vector3(0.24, 0.46, 0.17), 0.20, 0.30, BLUE)
	box(Vector3(0.24, 0.446, 0.17), Vector3(0.207, 0.021, 0.18), STEEL)
	box(Vector3(0.24, 0.453, 0.272), Vector3(0.111, 0.022, 0.008), RED)
	pipe(Vector3(0.24, 0.12, 0.17), Vector3(0.24, 0.33, 0.17), 0.033, BLUE)
	pipe(Vector3(0.24, 0.275, 0.17), Vector3(0.24, 0.325, 0.17), 0.059, STEEL)
	pipe(Vector3(0.19, 0.9, 0.15), Vector3(0.19, 0.99, 0.15), 0.014, BRASS)
	gauge(Vector3(0.19, 0.998, 0.16))
	gauge(Vector3(0.198, 0.289, 0.24))

	# Boiler, inset control panel and indicator buttons.
	box(Vector3(0.535, 0.575, 0.085), Vector3(0.16, 0.435, 0.166), WHITE)
	box(Vector3(0.51, 0.658, 0.17), Vector3(0.078, 0.059, 0.005), Color("#c4c6c2"))
	box(Vector3(0.51, 0.667, 0.175), Vector3(0.038, 0.021, 0.005), BLUE)
	for i in 4:
		box(Vector3(0.485 + i * 0.016, 0.641, 0.175), Vector3.ONE * 0.007, STEEL)

	for h in [0.863, 0.158, 0.191]:
		var end := 0.55 if h > 0.8 else 0.82
		pipe(Vector3(0.09, h, 0.045), Vector3(end, h, 0.045), 0.011, WHITE)
	pipe(Vector3(0.09, 0.15, 0.045), Vector3(0.09, 0.866, 0.045), 0.011, WHITE)
	pipe(Vector3(0.55, 0.78, 0.045), Vector3(0.55, 0.869, 0.045), 0.012, BRASS)
	pipe(Vector3(0.61, 0.46, 0.09), Vector3(0.70, 0.46, 0.09), 0.013, BRASS)
	for x in [0.70, 0.87]:
		var h := 0.46 if x < 0.8 else 0.54
		pipe(Vector3(x, 0.16, 0.09), Vector3(x, h, 0.09), 0.014, WHITE)
		box(Vector3(x, h - 0.09, 0.09), Vector3(0.081, 0.085, 0.076), STEEL)
		pipe(Vector3(x, h - 0.09, 0.12), Vector3(x, h - 0.09, 0.161), 0.034, RED)
		pipe(Vector3(x, h - 0.09, 0.16), Vector3(x, h - 0.09, 0.166), 0.023, STEEL)
	for h in [0.395, 0.539]:
		pipe(Vector3(0.86, h, 0.06), Vector3(1.135, h, 0.06), 0.02, STEEL)
		for i in 6:
			var x := 0.931 + i * 0.037
			pipe(Vector3(x, h, 0.06), Vector3(x, h + 0.038, 0.06), 0.013, RED if h > 0.5 else WHITE)
			pipe(Vector3(x, h - 0.03, 0.06), Vector3(x, h, 0.06), 0.009, BRASS)
	pipe(Vector3(1.13, 0.395, 0.06), Vector3(1.13, 0.54, 0.06), 0.008, STEEL)
	pipe(Vector3(0.82, 0.158, 0.045), Vector3(0.82, 0.191, 0.045), 0.011, WHITE)
	pipe(Vector3(0.82, 0.158, 0.045), Vector3(0.87, 0.158, 0.09), 0.011, WHITE)
	pipe(Vector3(0.24, 0.12, 0.17), Vector3(0.174, 0.12, 0.09), 0.012, WHITE)
	pipe(Vector3(0.19, 0.855, 0.15), Vector3(0.19, 0.855, 0.045), 0.012, WHITE)
	for x in [0.112, 0.174, 0.58, 0.64, 0.70]:
		pipe(Vector3(x, 0, 0.09), Vector3(x, 0.19, 0.09), 0.013, WHITE)
		pipe(Vector3(x, 0.19, 0.09), Vector3(x, 0.19, 0.045), 0.011, WHITE)
		pipe(Vector3(x, 0, 0.09), Vector3(x, 0.085, 0.09), 0.015, BLUE if x > 0.4 else RED)
		box(Vector3(x, 0.11, 0.106), Vector3(0.041, 0.009, 0.009), RED)
	mesh = batch.commit()
	batch = null

func tank(center: Vector3, diameter: float, height: float, color: Color) -> void:
	var shape := CapsuleMesh.new()
	shape.radius = diameter / 2.0
	shape.height = diameter * 1.48
	shape.radial_segments = 32
	shape.rings = 8
	append(shape, Transform3D(Basis.from_scale(Vector3(1, height / shape.height, 1)), center), color)

func gauge(center: Vector3) -> void:
	pipe(center, center + Vector3.BACK * 0.02, 0.026, STEEL)
	pipe(center + Vector3.BACK * 0.02, center + Vector3.BACK * 0.022, 0.022, WHITE)
	pipe(center + Vector3.BACK * 0.023, center + Vector3(0.009, 0.014, 0.023), 0.002, RED)

func box(center: Vector3, size: Vector3, color: Color) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	append(shape, Transform3D(Basis.IDENTITY, center), color)

func pipe(a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.radial_segments = 16
	shape.height = a.distance_to(b)
	append(shape, Transform3D(Basis(Quaternion(Vector3.UP, a.direction_to(b))), (a + b) / 2), color)

func append(shape: PrimitiveMesh, placement: Transform3D, color: Color) -> void:
	var arrays := shape.get_mesh_arrays()
	var normals := placement.basis.inverse().transposed()
	batch.set_color(color)
	for i in arrays[Mesh.ARRAY_INDEX]:
		batch.set_normal((normals * arrays[Mesh.ARRAY_NORMAL][i]).normalized())
		batch.add_vertex(placement * arrays[Mesh.ARRAY_VERTEX][i])
