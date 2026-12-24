extends Node3D
## Scene-wide keys: H furniture, L lamps, N day/night, F floor tone, P entrance mirror/print, B guest bed.

const FLOOR_MATERIAL := "tiles-house-wood"

@onready var furniture: Node3D = $Furniture
@onready var lamp_lights: Node3D = $Lamps/Lights
@onready var lighting: Lighting = $Lighting
@onready var entrance_mirror: Node3D = furniture.find_child("EntranceMirror")
@onready var entrance_print: Node3D = get_node_or_null("Furniture/EntrancePrint")

# Trial layout. Keep the authored guest room transforms for comparison.
@export var guest_bed_faces_closet := true
@export var settings_prefix := ""
@export var dark_floor_tint := Color.WHITE
var _guest_originals: Dictionary[Node3D, Transform3D] = {}

@export var floor_tone := "dark"
var entrance_finish := "mirror"
var _floor: BaseMaterial3D
var _floor_maps: Dictionary[String, Texture2D] = {}

func _ready() -> void:
	for part in ["wall", "bed", "bedding"]:
		var piece := furniture.get_node_or_null("guestBedroom-" + part) as Node3D
		if piece:
			_guest_originals[piece] = piece.transform
	set_guest_layout(guest_bed_faces_closet)
	set_render_scale(OS.get_environment("UFA_RENDER_SCALE").to_float())
	_floor = find_floor()
	_floor_maps = {
		"dark": _floor.albedo_texture,
		"light": load("res://textures/floors/house-wood-light-color.jpg"),
	}
	set_floor(Settings.read(settings_prefix + "floor_tone", floor_tone))
	if entrance_mirror and entrance_print:
		set_entrance(Settings.read("entrance_finish", "mirror"))

# Set by tools/run_game_67.cmd. The menus stay at full resolution.
func set_render_scale(scale_3d: float) -> void:
	if scale_3d > 0.0 and scale_3d < 1.0:
		get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		get_viewport().scaling_3d_scale = maxf(scale_3d, 0.5)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_B:
			# Keep the player outside both furniture footprints during the swap.
			var room := AABB(Vector3(-10.85, 0.6, 6.15), Vector3(2.75, 2.8, 2.7))
			if not _guest_originals.is_empty() and not room.grow(0.26).has_point($Player.position):
				set_guest_layout(not guest_bed_faces_closet)
		KEY_H: set_furniture(not furniture.visible)
		KEY_L: set_lamps(not lamp_lights.visible)
		KEY_N: lighting.toggle()
		KEY_F:
			set_floor("light" if floor_tone == "dark" else "dark")
			Settings.write(settings_prefix + "floor_tone", floor_tone)
		KEY_P:
			if not entrance_mirror or not entrance_print:
				return
			set_entrance("print" if entrance_finish == "mirror" else "mirror")
			Settings.write("entrance_finish", entrance_finish)

func set_guest_layout(face_closet: bool) -> void:
	guest_bed_faces_closet = face_closet
	var turned := Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-10.85, 0.6, 7.5))
	for piece in _guest_originals:
		piece.transform = turned if face_closet else _guest_originals[piece]
		# Fit the 2.743 m decorative panel between the shorter wall's corners.
		if face_closet and piece.name == &"guestBedroom-wall":
			piece.scale.x = 0.97

func find_floor() -> BaseMaterial3D:
	for mesh: MeshInstance3D in $Fixed/house.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var mat := mesh.mesh.surface_get_material(i)
			if mat and mat.resource_name == FLOOR_MATERIAL:
				return mat
	return null

func set_floor(tone: String) -> void:
	floor_tone = tone
	_floor.albedo_texture = _floor_maps[tone]
	if dark_floor_tint != Color.WHITE:
		_floor.albedo_color = dark_floor_tint if tone == "dark" else Color.WHITE

func set_entrance(finish: String) -> void:
	entrance_finish = finish
	entrance_mirror.visible = finish == "mirror"
	entrance_print.visible = finish == "print"

func set_furniture(on: bool) -> void:
	furniture.visible = on
	for shape: CollisionShape3D in furniture.find_children("*", "CollisionShape3D", true, false):
		shape.set_deferred("disabled", not on)

func set_lamps(on: bool) -> void:
	lamp_lights.visible = on
	if $Lamps.has_node("StairLights"):
		for light: Light3D in $Lamps/StairLights.find_children("*", "Light3D", true, false):
			light.visible = on
	for mesh: MeshInstance3D in $Lamps.find_children("*", "MeshInstance3D", true, false):
		var mat := mesh.get_active_material(0) as BaseMaterial3D
		if mat and mat.emission_enabled:
			mat.emission_energy_multiplier = 1.0 if on else 0.0
