extends Door
## Aim at a bay to open it. Closing first keeps same-track neighbours apart.
const PITCH := 0.462
const TRAVEL := 0.436 # 4 mm stop before the next panel on this track
var bay := 0
var panels: Array[Node3D] = []

func _ready() -> void:
    # Exclude furniture from the tour's automatic opening of passage doors.
    set_process(false)
    for i in 5:
        panels.append($"../Interior".find_child("Slider%d" % i,true,false))

func prompt() -> String:
    return "[E] Close wardrobe" if open else "[E] Slide wardrobe door"

func toggle() -> void:
    if _progress <= 0.0:
        var camera := get_viewport().get_camera_3d()
        var eye := to_local(camera.global_position)
        var direction := global_basis.inverse() * (-camera.global_basis.z)
        if absf(direction.z) < 0.001:
            return
        var x := eye.x + direction.x * (3.01-eye.z) / direction.z
        bay = clampi(floori((x - 0.02) / PITCH),0,4)
    super()

func swing(progress: float) -> void:
    _progress = progress
    var offset := TRAVEL * smoothstep(0.0,1.0,progress)
    if bay >= 3:
        offset = -offset
    panels[bay].position.x = offset
    var material: ShaderMaterial = $"../Glass".material_override
    material.set_shader_parameter("moving_bay",bay)
    material.set_shader_parameter("slide",offset)
