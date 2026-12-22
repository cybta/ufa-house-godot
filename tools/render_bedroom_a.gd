extends SceneTree
# Game captures from the existing second-floor room, with the HUD hidden.
func _init() -> void:
    run.call_deferred()

func run() -> void:
    var main = load("res://scenes/main.tscn").instantiate()
    root.add_child(main)
    main.get_node("Player").process_mode = Node.PROCESS_MODE_DISABLED
    main.get_node("Hud").hide()
    var c: Camera3D = main.get_node("Player/Camera")
    var room = main.get_node("Furniture/BedroomA")
    c.top_level = true
    main.lighting.apply("day")
    var out := "res://ref/Bedrooms/Bedroom-A/game/"
    DirAccess.make_dir_recursive_absolute(out)
    for i in 12: await process_frame
    print("LED material ",room.strip)
    for v in [
        ["01-oak-wall",Vector3(3.47,1.26,2.85),Vector3(1.54,0.90,1.08),91],
        ["02-window",Vector3(2.42,1.30,2.95),Vector3(1.81,1.12,0.15),92],
        ["03-wardrobe",Vector3(1.98,1.39,0.22),Vector3(1.98,1.365,3.1),92],
        ["04-smoked-glass",Vector3(1.98,1.39,0.22),Vector3(1.98,1.365,3.1),92],
        ["05-media",Vector3(0.47,1.35,0.34),Vector3(3.22,1.12,2.04),90],
        ["07-radiator",Vector3(2.94,1.38,1.05),Vector3(0.82,0.64,0.26),69],
        ["08-bedside",Vector3(2.94,1.14,1.45),Vector3(0.15,0.79,1.45),72],
        ["12-pillows",Vector3(1.95,1.10,1.34),Vector3(0.39,0.77,1.45),69],
        ["13-bedding",Vector3(2.84,1.28,2.89),Vector3(1.44,0.54,1.49),74],
        ["10-oak-jamb",Vector3(2.82,1.63,2.53),Vector3(2.30,1.91,3.04),53],
        ["11-frame",Vector3(1.33,1.64,2.39),Vector3(0.94,1.89,3.05),56],
        ["09-sliding",Vector3(1.46,1.26,0.45),Vector3(1.175,1.29,3.01),72],
        ["06-evening",Vector3(3.54,1.32,0.49),Vector3(0.99,1.12,1.91),95]]:
        if v[0] in ["04-smoked-glass","05-media"]: room.toggle_wardrobe()
        if v[0] == "06-evening":
            room.get_node("Wardrobe").swing(0.0)
            main.lighting.apply("night")
        if v[0] == "09-sliding":
            room.get_node("Wardrobe").bay = 1
            room.get_node("Wardrobe").swing(1.0)
        c.fov = v[3]
        c.look_at_from_position(room.position+v[1],room.position+v[2])
        for i in 14: await process_frame
        root.get_texture().get_image().save_png(out+v[0]+".png")
    quit()
