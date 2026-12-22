extends Door
## The curtain shares the door interaction, but stays closed on house tours.

const WIDTH := 0.898
const HEIGHT := 1.30
const COLUMNS := 144
const ROWS := 30

func _ready() -> void:
	set_process(false)
	var linen := StandardMaterial3D.new()
	linen.albedo_color = Color("#89885f")
	linen.roughness = 0.98
	linen.cull_mode = BaseMaterial3D.CULL_DISABLED
	var fabric := SurfaceTool.new()
	fabric.begin(Mesh.PRIMITIVE_TRIANGLES)
	fabric.set_material(linen)
	for row in ROWS + 1:
		var v := float(row) / ROWS
		for col in COLUMNS + 1:
			var u := float(col) / COLUMNS
			var phase := TAU * 9.0 * u + (1.0 - v) * 0.72 * sin(13.0 * u + 3.0 * v)
			var fold := (0.034 - 0.017 * v) * (sin(phase) + 0.17 * sin(2.0 * phase))
			var drop := 0.005 * (1.0 - v) * cos(phase)
			fabric.add_vertex(Vector3(fold, HEIGHT * v + drop, -WIDTH * u))
			if row and col:
				var i := row * (COLUMNS + 1) + col
				for corner in [i - COLUMNS - 2, i - 1, i, i, i - COLUMNS - 1, i - COLUMNS - 2]:
					fabric.add_index(corner)
	fabric.generate_normals()
	$Fabric.mesh = fabric.commit()
	$Body/Shape.shape = $Body/Shape.shape.duplicate()

func swing(progress: float) -> void:
	_progress = progress
	var gather := smoothstep(0.0, 1.0, progress)
	var span := lerpf(WIDTH, 0.123, gather)
	$Fabric.scale = Vector3(1.0 + 0.18 * gather, 1, span / WIDTH)
	$Body/Shape.shape.size.z = span
	$Body/Shape.position.z = -span / 2.0

func prompt() -> String:
	return "[E] Close curtain" if open else "[E] Open curtain"
