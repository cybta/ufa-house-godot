extends Node3D
## Scene-wide keys: H furniture, L lamps, N day/night, F floor tone, P entrance mirror/print.

const FLOOR_MATERIAL := "tiles-house-wood"

@onready var furniture: Node3D = $Furniture
@onready var lamp_lights: Node3D = $Lamps/Lights
@onready var lighting: Lighting = $Lighting
@onready var entrance_mirror: Node3D = $Furniture/Mirrors.find_child("EntranceMirror")
@onready var entrance_print: Node3D = $Furniture/EntrancePrint

var floor_tone := "dark"
var entrance_finish := "mirror"
var _floor: BaseMaterial3D
var _floor_maps: Dictionary[String, Texture2D] = {}

func _ready() -> void:
	set_render_scale(OS.get_environment("UFA_RENDER_SCALE").to_float())
	_floor = find_floor()
	_floor_maps = {
		"dark": _floor.albedo_texture,
		"light": load("res://textures/floors/house-wood-light-color.jpg"),
	}
	set_floor(Settings.read("floor_tone", "dark"))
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
		KEY_H: set_furniture(not furniture.visible)
		KEY_L: set_lamps(not lamp_lights.visible)
		KEY_N: lighting.toggle()
		KEY_F:
			set_floor("light" if floor_tone == "dark" else "dark")
			Settings.write("floor_tone", floor_tone)
		KEY_P:
			set_entrance("print" if entrance_finish == "mirror" else "mirror")
			Settings.write("entrance_finish", entrance_finish)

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
	for light: Light3D in $Lamps/StairLights.find_children("*", "Light3D", true, false):
		light.visible = on
	for mesh: MeshInstance3D in $Lamps.find_children("*", "MeshInstance3D", true, false):
		var mat := mesh.get_active_material(0) as BaseMaterial3D
		if mat and mat.emission_enabled:
			mat.emission_energy_multiplier = 1.0 if on else 0.0
