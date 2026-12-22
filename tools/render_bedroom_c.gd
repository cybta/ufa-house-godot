extends SceneTree
# Bed-free design references, with local measurements taken from interior faces.
func _init() -> void:
    run.call_deferred()

func run() -> void:
    var main = load("res://scenes/main.tscn").instantiate()
    root.add_child(main)
    for bed in ["second Room bigBed","third Room bigBed"]:
        assert(not main.has_node("Furniture/"+bed))
    main.get_node("Furniture/BedroomC").hide()
    main.get_node("Player").process_mode = Node.PROCESS_MODE_DISABLED
    main.get_node("Hud").hide()
    var c: Camera3D = main.get_node("Player/Camera")
    c.top_level = true
    main.lighting.apply("day")
    var out := "res://ref/Bedrooms/Bedroom-C/ref/"
    DirAccess.make_dir_recursive_absolute(out)
    for i in 12: await process_frame
    for v in [
        ["01-window-wall",Vector3(-5.50,4.91,3.54),Vector3(-5.50,4.97,0.15),80],
        ["02-low-wall",Vector3(-6.64,4.91,3.63),Vector3(-4.46,4.83,1.66),97],
        ["03-entry",Vector3(-5.52,4.9,0.37),Vector3(-5.52,4.95,3.98),79],
        ["04-ceiling",Vector3(-6.60,4.35,0.50),Vector3(-4.71,5.50,2.38),99],
        ["05-radiator",Vector3(-5.11,4.34,1.65),Vector3(-6.81,4.04,0.78),59],
        ["06-entry-detail",Vector3(-4.42,4.85,1.92),Vector3(-5.60,4.79,3.78),89],
        ["07-radiator-wall",Vector3(-4.32,4.90,3.50),Vector3(-6.49,4.83,1.72),95],
        ["08-door-open",Vector3(-4.37,4.81,0.65),Vector3(-5.82,4.77,3.58),78]]:
        if v[0] == "08-door-open": main.get_node("Doors/Bedroom C door/Bedroom CLeaf").hold_open(true)
        c.fov = v[3]
        c.look_at_from_position(v[1],v[2])
        for i in 11: await process_frame
        root.get_texture().get_image().save_png(out+v[0]+".png")
    quit()

