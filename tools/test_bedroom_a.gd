extends SceneTree
func _init():
    run.call_deferred()

func run():
    var main = load("res://scenes/main.tscn").instantiate()
    root.add_child(main)
    var room = main.get_node("Furniture/BedroomA")
    var player = main.get_node("Player")
    player.set_physics_process(false)
    player.position = Vector3(-7.49,3.61,4.55)
    for door in get_nodes_in_group("doors"):
        if "Bedroom A" in str(door.get_path()): door.hold_open(true)
    for i in 12: await physics_frame
    for target in [Vector3(-7.52,3.6,3.4),Vector3(-7.93,3.6,2.795),Vector3(-9.85,3.6,2.795),Vector3(-7.95,3.6,2.795),Vector3(-7.95,3.6,0.48),Vector3(-9.91,3.6,0.48)]:
        for i in 200:
            await physics_frame
            var delta = target - player.position
            delta.y=0
            if delta.length()<0.065:break
            player.walk(delta.normalized(),1./60)
        print("walk ",target," reached ",player.position)
        if player.position.distance_to(target)>0.12:
            quit(1)
            return
    var slider = room.get_node("Wardrobe")
    var camera = player.get_node("Camera")
    player.process_mode = Node.PROCESS_MODE_DISABLED
    camera.top_level = true
    # Check closed overlap and the worst-case travel on each bypass track.
    for i in 5:
        var bounds: AABB = slider.panels[i].get_aabb()
        assert(bounds.position.x >= 0.021 and bounds.end.x <= 2.329)
        assert(bounds.position.z > 3.010 and bounds.end.z < 3.09)
        if i < 4:
            var other: AABB = slider.panels[i+1].get_aabb()
            assert(bounds.end.x - other.position.x > 0.021)
        var neighbour := i+2 if i<3 else i-2
        bounds.position.x += slider.TRAVEL if i<3 else -slider.TRAVEL
        assert(not bounds.intersects(slider.panels[neighbour].get_aabb()))
    for i in 5:
        var target = room.position + Vector3(0.235+0.47*i,1.3,3.01)
        camera.look_at_from_position(target-Vector3(0,0,1.3),target)
        await physics_frame
        assert(player.find_door() == slider)
        slider.toggle()
        for frame in 55: await process_frame
        assert(slider.bay == i and slider.open)
        assert(is_equal_approx(absf(slider.panels[i].position.x),0.436))
        assert(is_equal_approx(room.get_node("Glass").material_override.get_shader_parameter("slide"),slider.panels[i].position.x))
        slider.toggle()
        for frame in 55: await process_frame
        assert(slider.panels[i].position.is_zero_approx())
        print("Slider ",i+1," opened and closed")
    room.toggle_wardrobe()
    assert(not room.strip.emission_enabled)
    assert(not room.get_node("Glass").material_override.get_shader_parameter("lit"))
    room.toggle_wardrobe()
    assert(room.strip.emission_enabled)
    main.set_furniture(false)
    await physics_frame
    await physics_frame
    assert(not room.is_visible_in_tree())
    assert(room.get_node("Collision/Bed").disabled)
    print("Bedroom A walk, light and collision checks passed.")
    quit()
