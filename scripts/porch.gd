extends Node3D
## The front porch: a landing outside the entrance door with steps down its side, clad in the
## entrance's grey 60 cm tiles. It sits over the house model's smaller concrete porch and hides it.

const WALL_X := -3.8 # the house front
const DEPTH := 2.0 # m out from the wall (the model's porch: 1.4)
const LANDING_Z := Vector2(3.3, 6.0) # along the wall (the model's porch: 3.8 to 5.9)
const TOP := 0.605 # 5 mm over the model's porch and the hall floor, so the two never flicker
const RISE := 0.15
const TREAD := 0.3
const STEPS := 3 # down towards +z, as on the model
const TILE := 0.6
const GROUT := 0.003

var _tiles: Material
var _grout: Material
var _tool: SurfaceTool

func _ready() -> void:
	var floor_scene: Node3D = load("res://models/generated/entrance_floor.glb").instantiate()
	_grout = (floor_scene.find_child("Mesh", true, false) as MeshInstance3D).get_active_material(0)
	_tiles = (floor_scene.find_child("Mesh2", true, false) as MeshInstance3D).get_active_material(0)
	floor_scene.free()
	var body := StaticBody3D.new()
	body.name = "Collision"
	add_child(body)
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	add_block(AABB(Vector3(WALL_X, -0.02, LANDING_Z.x), Vector3(DEPTH, TOP + 0.02, LANDING_Z.y - LANDING_Z.x)), body)
	for i in STEPS:
		var top := TOP - RISE * (i + 1)
		var z := LANDING_Z.y + TREAD * i
		add_block(AABB(Vector3(WALL_X, -0.02, z), Vector3(DEPTH, top + 0.02, TREAD)), body)
	_tool.generate_tangents()
	var tiles := MeshInstance3D.new()
	tiles.name = "Tiles"
	tiles.mesh = _tool.commit()
	tiles.material_override = _tiles
	add_child(tiles)

## One solid block: grout-coloured core, tiles on every face but the bottom and the house side.
func add_block(box: AABB, body: StaticBody3D) -> void:
	var core := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = box.size
	core.mesh = shape
	core.material_override = _grout
	core.position = box.get_center()
	add_child(core)
	var collision := CollisionShape3D.new()
	var solid := BoxShape3D.new()
	solid.size = box.size
	collision.shape = solid
	collision.position = box.get_center()
	body.add_child(collision)
	var lo := box.position
	var hi := box.end
	var out := 0.001 # tiles sit just proud of the grout
	add_face(Vector3(0, hi.y + out, 0), Vector3.UP, Vector3.RIGHT, Vector3.BACK, Vector2(lo.x, hi.x), Vector2(lo.z, hi.z))
	add_face(Vector3(hi.x + out, 0, 0), Vector3.RIGHT, Vector3.BACK, Vector3.UP, Vector2(lo.z, hi.z), Vector2(lo.y, hi.y))
	add_face(Vector3(0, 0, hi.z + out), Vector3.BACK, Vector3.RIGHT, Vector3.UP, Vector2(lo.x, hi.x), Vector2(lo.y, hi.y))
	add_face(Vector3(0, 0, lo.z - out), Vector3.FORWARD, Vector3.RIGHT, Vector3.UP, Vector2(lo.x, hi.x), Vector2(lo.y, hi.y))

## Tiles a face on a world-aligned 60 cm grid, cutting the edge tiles as a tiler would.
## `plane` holds the face's fixed coordinate; `u` and `v` are the axes across it.
func add_face(plane: Vector3, normal: Vector3, u: Vector3, v: Vector3, us: Vector2, vs: Vector2) -> void:
	var half := GROUT / 2.0
	var gu := floorf(us.x / TILE) * TILE
	while gu < us.y:
		var gv := floorf(vs.x / TILE) * TILE
		while gv < vs.y:
			var a := Vector2(maxf(us.x, gu + half), maxf(vs.x, gv + half))
			var b := Vector2(minf(us.y, gu + TILE - half), minf(vs.y, gv + TILE - half))
			if b.x > a.x and b.y > a.y:
				add_quad(plane, normal, u, v, a, b, Vector2(gu, gv))
			gv += TILE
		gu += TILE

func add_quad(plane: Vector3, normal: Vector3, u: Vector3, v: Vector3, a: Vector2, b: Vector2, origin: Vector2) -> void:
	var corners := [Vector2(a.x, a.y), Vector2(b.x, a.y), Vector2(b.x, b.y), Vector2(a.x, b.y)]
	var points: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	for c: Vector2 in corners:
		points.append(plane + u * c.x + v * c.y)
		uvs.append((c - origin) / TILE)
	# Godot draws clockwise triangles as seen from the front
	var order := [0, 2, 1, 0, 3, 2] if u.cross(v).dot(normal) > 0.0 else [0, 1, 2, 0, 2, 3]
	for i: int in order:
		_tool.set_normal(normal)
		_tool.set_uv(uvs[i])
		_tool.add_vertex(points[i])
