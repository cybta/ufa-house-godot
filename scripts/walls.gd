class_name Walls
extends Node
## Wall finishes: which wall wears what, net areas, highlighting, and saving the choices.

signal changed

const ORIGINAL := "original"
# Inside faces of the outer walls. A wall outside this box is part of the facade.
const INSIDE_X := Vector2(-10.86, -4.14)
const INSIDE_Z := Vector2(0.14, 8.86)

var finishes: Array = []
@export var defaults: Dictionary = {}
@export var settings_key := "walls"
@export var area_note := "Net wall area, bathrooms excluded. Add a cutting allowance when buying."
var highlighted := ""

# wall name -> {mesh, surface, finish, area, facade}
var _walls := {}
var _overlays: Array[Node] = []

func _ready() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/scene.json"))
	finishes = data.finishes + CustomPapers.all()
	if defaults.is_empty():
		defaults = data.wall_defaults
	var saved: Variant = JSON.parse_string(Settings.read(settings_key, "null"))
	var choices: Dictionary = saved if saved is Dictionary else defaults
	for mesh: MeshInstance3D in get_node("../Fixed/house").find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			if mesh.has_meta("wall_%d" % i):
				var wall: String = mesh.get_meta("wall_%d" % i)
				_walls[wall] = measure(mesh, i)
				# Preserve the original exterior render when reverting a wallpaper.
				_walls[wall].original_material = mesh.get_surface_override_material(i)
				wear(wall, choices.get(wall, ORIGINAL))

## Name of the wall at a Picker hit, or "".
func at(hit: Dictionary) -> String:
	return "" if hit.is_empty() else hit.mesh.get_meta("wall_%d" % hit.surface, "")

func finish_of(wall: String) -> String:
	return _walls[wall].finish

func area_of(wall: String) -> float:
	return _walls[wall].area

func info(finish: String) -> Dictionary:
	for f: Dictionary in finishes:
		if f.id == finish:
			return f
	return {}

func apply(wall: String, finish: String) -> void:
	wear(wall, finish)
	save()
	highlight(highlighted)

func reset() -> void:
	for wall: String in _walls:
		wear(wall, defaults.get(wall, ORIGINAL))
	save()
	highlight(highlighted)

func wear(wall: String, finish: String) -> void:
	var w: Dictionary = _walls[wall]
	if info(finish).is_empty():
		finish = ORIGINAL
	w.finish = finish
	w.mesh.set_surface_override_material(w.surface,
			w.original_material if finish == ORIGINAL else material_of(finish))

func material_of(finish: String) -> Material:
	var paper := info(finish)
	if CustomPapers.is_custom(paper):
		return CustomPapers.material(paper)
	return load("res://materials/finish-%s.tres" % finish)

## Adds a picture from the computer to the finishes. Returns its id, or "" if it cannot be read.
func import_paper(path: String) -> String:
	var paper := CustomPapers.import_picture(path)
	if paper.is_empty():
		return ""
	finishes.append(paper)
	save_papers()
	return paper.id

func save_papers() -> void:
	CustomPapers.save(finishes)

func refresh_finish(finish: String) -> void:
	for wall: String in _walls:
		if _walls[wall].finish == finish:
			wear(wall, finish)

func remove_paper(finish: String) -> void:
	var paper := info(finish)
	finishes.erase(paper)
	for wall: String in _walls:
		if _walls[wall].finish == finish:
			wear(wall, defaults.get(wall, ORIGINAL))
	CustomPapers.delete_picture(paper)
	save_papers()
	save()
	highlight("" if highlighted == finish else highlighted)

func choices() -> Dictionary:
	var result := {}
	for wall: String in _walls:
		result[wall] = _walls[wall].finish
	return result

func save() -> void:
	Settings.write(settings_key, JSON.stringify(choices()))

## finish -> {inside, facade} in m2, in the order of the finish list
func usage() -> Dictionary:
	var result := {}
	for f: Dictionary in finishes:
		for w: Dictionary in _walls.values():
			if w.finish == f.id:
				var u: Dictionary = result.get_or_add(f.id, {"inside": 0.0, "facade": 0.0})
				u["facade" if w.facade else "inside"] += w.area
	return result

## Tints every wall with this finish, seen through other walls. "" clears.
func highlight(finish: String) -> void:
	highlighted = finish
	for overlay in _overlays:
		overlay.queue_free()
	_overlays.clear()
	for w: Dictionary in _walls.values():
		if finish != "" and w.finish == finish:
			var shape := ArrayMesh.new()
			shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, w.mesh.mesh.surface_get_arrays(w.surface))
			var tint := StandardMaterial3D.new()
			tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			tint.albedo_color = Color("#ff3df5", 0.6)
			tint.no_depth_test = true
			tint.cull_mode = BaseMaterial3D.CULL_DISABLED
			var overlay := MeshInstance3D.new()
			overlay.mesh = shape
			overlay.material_override = tint
			overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			overlay.add_to_group(Picker.IGNORE)
			w.mesh.add_child(overlay)
			_overlays.append(overlay)
	changed.emit()

func measure(mesh: MeshInstance3D, surface: int) -> Dictionary:
	var arrays := mesh.mesh.surface_get_arrays(surface)
	var points: PackedVector3Array = mesh.global_transform * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(points.size()))
	var area := 0.0
	var box := AABB(points[0], Vector3.ZERO)
	for i in range(0, index.size(), 3):
		var a := points[index[i]]
		area += (points[index[i + 1]] - a).cross(points[index[i + 2]] - a).length() / 2.0
	for p in points:
		box = box.expand(p)
	# A wall is flat: the thin side of its box tells which way it faces
	var centre := box.get_center()
	var facade := (centre.x < INSIDE_X.x or centre.x > INSIDE_X.y) if box.size.x < box.size.z \
			else (centre.z < INSIDE_Z.x or centre.z > INSIDE_Z.y)
	return {"mesh": mesh, "surface": surface, "finish": ORIGINAL, "area": area,
			"facade": mesh.get_meta("facade", facade)}
