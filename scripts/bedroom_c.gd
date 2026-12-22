extends Node3D
# Local warm lighting follows the furniture visibility and fades outside the room.
func _ready() -> void:
    var cloud := warm(Vector3(0.87,2.58,1.76),3.7,1.52)
    cloud.light_color = Color("#ffd4a6")
    cloud.shadow_enabled = true
    cloud.light_size = 0.24
    for h in [0.96,1.28,1.56]:
        warm(Vector3(2.19,h,3.57),0.66,0.39)
    for arch in [[0.335,0.335,0.272],[1.09,0.42,0.407],[2.07,0.56,0.56],[3.228,0.598,0.618]]:
        for i in 4:
            var u := (float(i)-1.5)/2
            var height: float = 0.738+arch[2]*sqrt(1.0-u*u)
            warm(Vector3(2.58,height,arch[0]+u*arch[1]),0.49,0.19)

func warm(at: Vector3, reach: float, power: float) -> OmniLight3D:
    var light := OmniLight3D.new()
    add_child(light)
    light.position = at
    light.light_color = Color("#ffb673")
    light.light_energy = power
    light.light_specular = 0.08
    light.omni_range = reach
    light.omni_attenuation = 0.65
    light.distance_fade_enabled = true
    light.distance_fade_begin = 4
    return light
