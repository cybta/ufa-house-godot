class_name HouseFinishes
extends RefCounted
## Per-instance surface overrides. Keep the imported assets and other homes unchanged.

signal changed

const FLOOR_MATERIAL := "tiles-house-wood"
const DOOR_MATERIALS := [
	"Satin ivory", "Walnut", # Apartment panels, casings and glazed door frames.
	"doors_d3c4b8_46_tex", "doors_523721_68", # Interior doors and exposed edges.
	"doors_575754_52", "doors_eeeae2_43", # Entrance frame and both face plates.
]
const OAK := preload("res://textures/floors/rustic-oak.jpg")
const LIGHT := preload("res://textures/floors/house-wood-light-color.jpg")
const OAK_NORMAL := preload("res://textures/floors/rustic-oak-normal.jpg")
const WALNUT := preload("res://textures/hall/walnut.jpg")
const DOORS := {
	"original": {"name": "Original", "color": "#d3c4b8"},
	"ivory": {"name": "Ivory", "color": "#eee7da"},
	"sage": {"name": "Sage", "color": "#899583"},
	"ink": {"name": "Ink blue", "color": "#384955"},
	"walnut": {"name": "Walnut", "color": "#e0c3a6", "texture": WALNUT},
	"espresso": {"name": "Espresso", "color": "#907e76", "texture": WALNUT},
}

var home_id: String
var home_label: String
var floors: Dictionary
var floor_id: String
var floor_material: StandardMaterial3D
var door_ids := {}
var _prefix: String
var _walls: Walls
var _door_surfaces := {}
var _coatings := {}

func _init(home: Node) -> void:
	_prefix = home.settings_prefix
	home_id = "bikhanov" if _prefix == "douna_" else "saad"
	home_label = "Bikhanov's Appartment" if home_id == "bikhanov" else "Saad's House"
	_walls = home.get_node("Walls")
	_bind_floor(home)
	_bind_doors(home)

func _bind_floor(home: Node) -> void:
	for mesh: MeshInstance3D in home.get_node("Fixed/house").find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var base := mesh.get_active_material(i) as StandardMaterial3D
			if base and base.resource_name == FLOOR_MATERIAL:
				if not floor_material:
					floor_material = base.duplicate()
				mesh.set_surface_override_material(i, floor_material)
	var normal := floor_material.normal_texture
	floors = {
		"light": {"name": "Light walnut", "texture": LIGHT, "normal": normal},
		"dark": {"name": "Dark walnut", "texture": floor_material.albedo_texture, "color": home.dark_floor_tint, "normal": normal},
		"toffee": {"name": "Toffee", "texture": LIGHT, "color": "#e6b486", "normal": normal},
		"oak": {"name": "Rustic oak", "texture": OAK, "normal": OAK_NORMAL},
		"ash": {"name": "Driftwood", "texture": OAK, "color": "#becfea", "normal": OAK_NORMAL},
		"smoke": {"name": "Smoked oak", "texture": OAK, "color": "#826f64", "normal": OAK_NORMAL},
	}
	var tone := Settings.read(_prefix + "floor_tone", home.floor_tone)
	set_floor(tone if tone in floors else home.floor_tone)

func _bind_doors(home: Node) -> void:
	var saved: Variant = JSON.parse_string(Settings.read(_prefix + "doors", "{}"))
	for frame in home.get_node("Doors").get_children():
		var id := String(frame.name).trim_suffix(" door")
		var surfaces := []
		for mesh: MeshInstance3D in frame.find_children("*", "MeshInstance3D", true, false):
			for i in mesh.mesh.get_surface_count():
				var base := mesh.get_active_material(i) as StandardMaterial3D
				if base and base.resource_name in DOOR_MATERIALS:
					surfaces.append({"mesh": mesh, "slot": i, "base": base})
		if surfaces.is_empty():
			continue
		_door_surfaces[id] = surfaces
		var choice: Variant = saved.get(id) if saved is Dictionary else null
		_paint(id, choice if choice in DOORS else "original")

func set_floor(id: String, remember := false) -> Error:
	if not floors.has(id):
		return ERR_INVALID_PARAMETER
	var finish: Dictionary = floors[id]
	floor_id = id
	floor_material.albedo_texture = finish.texture
	floor_material.albedo_color = Color(finish.get("color", Color.WHITE))
	floor_material.normal_texture = finish.normal
	floor_material.normal_enabled = finish.normal != null
	changed.emit()
	return Settings.write(_prefix + "floor_tone", id) if remember else OK

func set_door(target: String, id: String, remember := true) -> Error:
	if not DOORS.has(id) or (target != "" and not door_ids.has(target)):
		return ERR_INVALID_PARAMETER
	for door: String in door_ids:
		if target == "" or target == door:
			_paint(door, id)
	changed.emit()
	return Settings.write(_prefix + "doors", JSON.stringify(door_ids)) if remember else OK

func _paint(door: String, id: String) -> void:
	door_ids[door] = id
	for part: Dictionary in _door_surfaces[door]:
		var coating: StandardMaterial3D
		if id != "original":
			var key := [part.base, id]
			if not _coatings.has(key):
				var finish: Dictionary = DOORS[id]
				coating = part.base.duplicate()
				coating.albedo_texture = finish.get("texture")
				coating.albedo_color = Color(finish.color)
				coating.roughness = 0.43 if coating.albedo_texture else 0.36
				coating.metallic = 0
				_coatings[key] = coating
			coating = _coatings[key]
		part.mesh.set_surface_override_material(part.slot, coating)

func configuration() -> Dictionary:
	var walls := _walls.choices()
	var names := {}
	for id: String in walls.values():
		if not names.has(id):
			var finish := _walls.info(id)
			names[id] = finish.get("name", id)
	return {"version": 1, "home": home_id, "walls": walls, "wall_names": names,
			"floor": floor_id, "doors": door_ids.duplicate()}

func export_file(path: String) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(configuration(), "\t") + "\n")
	file.flush()
	return file.get_error()

## Check every reference before changing the first surface.
func validate(config: Variant) -> String:
	if not config is Dictionary or typeof(config.get("version")) not in [TYPE_INT, TYPE_FLOAT] or config.version != 1:
		return "Choose a version 1 materials file."
	if not config.get("home") is String or config.home != home_id:
		return "This file belongs to a different home."
	if not config.get("floor") is String or not floors.has(config.floor):
		return "Unknown laminate finish."
	var walls := _walls.choices()
	if not config.get("walls") is Dictionary or config.walls.size() != walls.size():
		return "The wall layout does not match this home."
	for wall in walls:
		var id: Variant = config.walls.get(wall)
		if not id is String or _walls.info(id).is_empty():
			return "Missing wallpaper or wall for " + wall
	if not config.get("doors") is Dictionary or config.doors.size() != door_ids.size():
		return "The door layout does not match this home."
	for door in door_ids:
		if not config.doors.get(door) is String or not DOORS.has(config.doors[door]):
			return "Missing door or finish for " + door
	return ""

func restore(config: Dictionary) -> String:
	var error := validate(config)
	if error:
		return error
	var result := Settings.write_many({
		_walls.settings_key: JSON.stringify(config.walls),
		_prefix + "doors": JSON.stringify(config.doors),
		_prefix + "floor_tone": config.floor,
	})
	if result != OK:
		return "Could not save this configuration. " + error_string(result)
	for wall: String in config.walls:
		_walls.wear(wall, config.walls[wall])
	_walls.highlight("")
	for door: String in door_ids:
		_paint(door, config.doors[door])
	set_floor(config.floor)
	return ""
