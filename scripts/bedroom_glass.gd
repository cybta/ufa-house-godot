extends "res://scripts/mirror.gd"
# A single reflection shared by the fixed transoms and both sliding tracks.
func _ready() -> void:
    pixels_per_metre = 310
    active_area = AABB(Vector3(-10.86,3.55,0.13),Vector3(3.92,2.85,4.35))
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    # Extend the glass 4 mm into the profiles to hide cut edges at close range.
    for i in 5:
        var a := maxf(0.035,0.027+0.462*i)
        var b := minf(2.315,0.475+0.462*i)
        pane(surface,a,b,1.944,minf(2.795,1.994+a*0.5675)-0.016,
            minf(2.795,1.994+b*0.5675)-0.016,-0.006,-1)
        pane(surface,maxf(a,0.040),minf(b,2.310),0.116,1.896,1.896,-0.012-0.029*(i%2),i)
    mesh = surface.commit()
    super()
    material_override.shader = preload("res://shaders/bedroom_glass.gdshader")
    material_override.set_shader_parameter("reflection",_viewport.get_texture())
    material_override.set_shader_parameter("rect_min",_rect.position)
    material_override.set_shader_parameter("rect_size",_rect.size)

func pane(surface: SurfaceTool,a: float,b: float,bottom: float,left: float,right: float,
        depth: float,index: int) -> void:
    var bl := Vector3(-a,bottom,depth)
    var br := Vector3(-b,bottom,depth)
    var tl := Vector3(-a,left,depth)
    var tr := Vector3(-b,right,depth)
    for p in [bl,br,tr,bl,tr,tl]:
        surface.set_uv(Vector2(index,0))
        surface.set_normal(Vector3.BACK)
        surface.add_vertex(p)
