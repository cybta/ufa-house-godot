extends Node3D
var lit := true
var strip: StandardMaterial3D
var cabinet_lights: Array[Light3D] = []

func _ready() -> void:
    for m in $Interior.find_children("*","MeshInstance3D",true,false):
        for i in m.mesh.get_surface_count():
            var mat: Material = m.mesh.surface_get_material(i)
            if mat.resource_name == "Cabinet light":
                strip = mat.duplicate()
                m.set_surface_override_material(i,strip)
    for i in 5:
        var h := 1.93
        var lamp := warm(Vector3(0.235+0.47*i,h-0.09,3.15),0.89,0.62)
        lamp.light_color = Color("#ffad6e") # approximately 2700 K
        # The visible strip supplies the highlight. Suppress point reflections on the runners.
        lamp.light_specular = 0.045
        cabinet_lights.append(lamp)
    for z in [0.37,2.53]:
        var lamp := SpotLight3D.new()
        add_child(lamp)
        lamp.position = Vector3(0.179,1.265,z)
        lamp.rotation.x = -PI/2
        lamp.rotation.z = 0.26
        lamp.light_color = Color("#ffcd91")
        lamp.spot_range = 1.48
        lamp.spot_angle = 38.0
        lamp.shadow_enabled = true
        lamp.light_energy = 2.3
        lamp.distance_fade_enabled = true
        lamp.distance_fade_begin = 5
    for i in 8:
        warm(Vector3(0.119,1.18,0.715+i*0.21),0.40,0.19)
    warm(Vector3(1.95,2.42,1.6),3.7,0.35)

func warm(at: Vector3, reach: float, power: float) -> OmniLight3D:
    var lamp := OmniLight3D.new()
    add_child(lamp)
    lamp.position = at
    lamp.light_color = Color("#ffbc80")
    lamp.light_energy = power
    lamp.omni_range = reach
    lamp.omni_attenuation = 0.72
    lamp.distance_fade_enabled = true
    lamp.distance_fade_begin = 5
    return lamp

func _unhandled_key_input(event: InputEvent) -> void:
    if event.is_pressed() and not event.is_echo() and event.physical_keycode == KEY_K:
        toggle_wardrobe()

func toggle_wardrobe() -> void:
    lit = not lit
    for lamp in cabinet_lights:
        lamp.visible = lit
    if strip:
        strip.emission_enabled = lit
    $Glass.material_override.set_shader_parameter("lit",lit)
