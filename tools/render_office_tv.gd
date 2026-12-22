extends SceneTree

func _init() -> void:
    run.call_deferred()

func run() -> void:
    var main = load("res://scenes/main.tscn").instantiate()
    root.add_child(main)
    main.get_node("Player").process_mode = Node.PROCESS_MODE_DISABLED
    main.get_node("Hud").hide()
    var c: Camera3D = main.get_node("Player/Camera")
    c.top_level = true
    main.lighting.apply("day")
    var tv = main.get_node("Furniture/OfficeTV")
    var panel = tv.get_node("Collision/Panel")
    var bounds: AABB = panel.global_transform * AABB(-panel.shape.size/2,panel.shape.size)
    print("Panel ",bounds)
    for m in main.get_node("Fixed/Desk window Sockets").find_children("*","MeshInstance3D",true,false):
        assert(bounds.grow(0.001).encloses(m.global_transform * m.get_aabb()))
    var door = main.get_node("Doors/Office door/OfficeLeaf")
    for step in 61:
        door.swing(step/60.0)
        for m in door.find_children("*","MeshInstance3D",true,false):
            assert(not bounds.intersects(m.global_transform * m.get_aabb()))
    print("Outlet covered, door clear")
    # Check the sightline to the lower bezel at the nearest edge of the Mi.
    var bottom: float = tv.get_node("Collision/TV").global_position.y - 0.26
    for eye in [4.75,4.82]:
        var clearance := lerpf(eye,bottom,(1.99-1.17)/(1.99-0.158)) - (4.82-0.04)
        assert(clearance > 0.025)
        print("Mi clearance in mm ",roundi(clearance*1000))
    var out := "res://ref/Models/Office/"
    for i in 12: await process_frame
    for v in [
        ["TV - seated",Vector3(-4.86,4.82,7.425),Vector3(-5.71,4.70,7.425),103],
        ["TV - low eye",Vector3(-4.86,4.75,7.425),Vector3(-5.71,4.70,7.425),103],
        ["Chair - office",Vector3(-5.67,4.96,8.73),Vector3(-4.87,4.26,7.43),84],
        ["Desk - setup",Vector3(-4.59,5.08,7.43),Vector3(-5.67,4.57,7.43),86],
        ["Desk - arm",Vector3(-6.46,4.98,8.52),Vector3(-5.63,4.55,7.81),71],
        ["TV - shelves",Vector3(-5.32,5.00,8.49),Vector3(-6.78,4.81,8.20),81],
        ["TV - window",Vector3(-4.72,5.08,8.48),Vector3(-6.85,4.62,7.57),73],
        ["TV - doorway",Vector3(-5.96,5.05,6.42),Vector3(-6.69,4.62,7.59),93],
        ["TV - wall",Vector3(-4.58,4.78,7.765),Vector3(-6.85,4.55,7.765),78],
        ["Chair - detail",Vector3(-6.34,4.53,8.12),Vector3(-4.88,4.15,7.425),82]]:
        if v[0] == "Chair - detail":
            main.get_node("Furniture/officeDesk").hide()
            tv.get_node("Assembly").hide()
            tv.get_node("Screen").hide()
        if v[0] == "TV - wall": door.hold_open(false)
        c.fov = v[3]
        c.look_at_from_position(v[1],v[2])
        for i in 13: await process_frame
        root.get_texture().get_image().save_png(out+v[0]+".png")
    quit()
