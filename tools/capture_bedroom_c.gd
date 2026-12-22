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
    var room: Node3D = main.get_node("Furniture/BedroomC")
    var cupboard: MeshInstance3D = room.get_node("Interior").find_child("Fitted wardrobe",true,false)
    var bounds := cupboard.global_transform * cupboard.get_aabb()
    var heater := AABB()
    for m in main.get_node("Fixed/Small bedroom F2 B radiator").find_children("*","MeshInstance3D",true,false):
        var box: AABB = m.global_transform*m.get_aabb()
        heater = box if heater.size == Vector3.ZERO else heater.merge(box)
    print("Closet ",bounds," radiator ",heater)
    print("Gap mm ",(bounds.position.z-heater.end.z)*1000)
    assert(absf(bounds.position.z-heater.end.z-0.20)<0.001)
    var door = main.get_node("Doors/Bedroom C door/Bedroom CLeaf")
    for step in 61:
        door.swing(step/60.0)
        for m in door.find_children("*","MeshInstance3D",true,false):
            assert(not bounds.intersects(m.global_transform * m.get_aabb()))
    print("Entry swing clear")
    door.hold_open(false)
    if DisplayServer.get_name()=="headless":
        door.hold_open(true)
        var player: Player = main.get_node("Player")
        player.process_mode = Node.PROCESS_MODE_INHERIT
        player.set_physics_process(false)
        player.position = Vector3(-6.34,3.61,4.52)
        for target in [Vector3(-6.34,3.60,3.56),Vector3(-5.84,3.6,3.50),Vector3(-5.74,3.6,2.11),Vector3(-5.61,3.6,0.68)]:
            for frame in 130:
                await physics_frame
                var delta := Vector3(target) - player.position
                delta.y = 0
                if delta.length() < 0.065: break
                player.walk(delta.normalized(),1.0/60)
            if player.position.distance_to(target)>0.12:
                push_error("Walk blocked at %s" % player.position)
                quit(1)
                return
        print("Entry, play area and window walk passed")
        quit()
        return
    var out := "res://ref/Bedrooms/Bedroom-C/game/"
    DirAccess.make_dir_recursive_absolute(out)
    for i in 12: await process_frame
    for v in [
        ["01-from-entry",Vector3(0.91,1.235,3.56),Vector3(1.44,1.01,1.47),100],
        ["02-reading-corner",Vector3(1.47,1.24,0.22),Vector3(1.39,1.08,2.77),92],
        ["03-wardrobe",Vector3(2.54,1.39,2.03),Vector3(0,1.4,2.03),108],
        ["04-bed",Vector3(0.67,1.05,0.36),Vector3(2.19,0.79,2.10),89],
        ["05-radiator",Vector3(1.68,1.05,0.42),Vector3(0.12,0.69,1.10),83],
        ["06-bookcase",Vector3(1.47,1.30,1.93),Vector3(2.17,1.13,3.67),88],
        ["08-cloud-light",Vector3(1.1,0.98,3.48),Vector3(1.42,2.05,1.33),98],
        ["09-play-area",Vector3(1.14,1.48,3.45),Vector3(1.22,0.23,1.51),91],
        ["07-evening",Vector3(0.84,1.22,3.58),Vector3(1.52,0.99,1.72),101]]:
        if v[0] == "07-evening": main.lighting.apply("night")
        c.fov=v[3]
        c.look_at_from_position(room.position+v[1],room.position+v[2])
        for i in 13: await process_frame
        root.get_texture().get_image().save_png(out+v[0]+".png")
    quit()
