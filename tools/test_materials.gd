extends SceneTree
# Godot --headless -s res://tools/test_materials.gd
# Use a private settings file so running this test never alters the player's home.

const HOMES := {"douna_house": ["bikhanov", 48, 12, "oak"], "main": ["saad", 89, 9, "smoke"]}

func _init() -> void:
	run.call_deferred()

func run() -> void:
	DirAccess.make_dir_recursive_absolute("res://captures")
	var prefix := "res://captures/test-materials-%d-" % Time.get_ticks_usec()
	Settings.path = prefix + "settings.cfg"
	var saved := {}
	for scene: String in HOMES:
		var home := load("res://scenes/%s.tscn" % scene).instantiate() as Node
		root.add_child(home)
		var finishes: HouseFinishes = home.finishes
		var expected: Array = HOMES[scene]
		assert(finishes.home_id == expected[0])
		assert(finishes.configuration().walls.size() == expected[1])
		assert(finishes.door_ids.size() == expected[2])
		var tools: Tools = home.get_node("Tools")
		tools.toggle_menu()
		var buttons := tools._menu.find_children("*", "Button", true, false)
		var materials: Button = buttons.filter(func(b: Button) -> bool: return b.text == "Materials")[0]
		materials.pressed.emit()
		var panel := tools._panel as MaterialsPanel
		var cycle := InputEventKey.new()
		cycle.physical_keycode = KEY_F
		cycle.pressed = true
		var initial: String = home.floor_tone
		home._unhandled_key_input(cycle)
		assert(initial != home.floor_tone and panel._floor_buttons[home.floor_tone].button_pressed)
		for id in finishes.floors:
			panel._floor_buttons[id].pressed.emit()
			assert(finishes.floor_id == id and panel._floor_buttons[id].button_pressed)
			assert(finishes.floor_material.albedo_texture == finishes.floors[id].texture)
		panel._floor_buttons[expected[3]].pressed.emit()
		assert(Settings.read(home.settings_prefix + "floor_tone", "") == expected[3])
		var untouched := {}
		for mesh: MeshInstance3D in home.get_node("Doors").find_children("*", "MeshInstance3D", true, false):
			var base := mesh.get_active_material(0)
			if not base.resource_name in HouseFinishes.DOOR_MATERIALS:
				untouched[mesh] = base
		for id in HouseFinishes.DOORS:
			panel._door_buttons[id].pressed.emit()
			assert(finishes.door_ids.values().count(id) == expected[2])
		for mesh in untouched:
			assert(mesh.get_active_material(0) == untouched[mesh])
		panel._target.select(1)
		panel._door_buttons.sage.pressed.emit()
		assert(finishes.door_ids.values().count("sage") == 1)
		assert(finishes.door_ids.values().count("espresso") == expected[2] - 1)
		assert(JSON.parse_string(Settings.read(home.settings_prefix + "doors", "{}")) == finishes.door_ids)
		var walls: Walls = home.get_node("Walls")
		var face: String = walls.choices().keys()[0]
		walls.apply(face, "paint-sage")
		var path := prefix + scene + ".json"
		# Supply a path directly, bypassing only the native file chooser.
		panel._dialog = FileDialog.new()
		panel.add_child(panel._dialog)
		panel._dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
		panel._file_selected(path)
		var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		assert(config.walls[face] == "paint-sage" and config.floor == expected[3])
		var snapshot := finishes.configuration()
		assert(finishes.validate(config).is_empty())
		walls.reset()
		finishes.set_door("", "original")
		finishes.set_floor("light", true)
		var before := finishes.configuration()
		assert(not finishes.validate(null).is_empty())
		assert(not finishes.validate({"version": "bad"}).is_empty())
		for key in ["walls","doors","floor","home","version"]:
			var malformed := config.duplicate(true)
			malformed.erase(key)
			assert(not finishes.restore(malformed).is_empty())
		for key in ["walls","doors"]:
			var malformed := config.duplicate(true)
			malformed[key][malformed[key].keys()[0]] = "invalid"
			assert(not finishes.restore(malformed).is_empty())
		if saved.has("douna_house"):
			assert(not finishes.restore(saved.douna_house).is_empty())
		assert(finishes.configuration() == before)
		panel._dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		panel._file_selected(path)
		assert(panel._confirm.visible and finishes.configuration() == before)
		panel._confirm.confirmed.emit()
		assert(finishes.configuration() == snapshot)
		saved[scene] = snapshot
		DirAccess.remove_absolute(path)
		home.queue_free()
		await process_frame
	for scene: String in HOMES:
		var home := load("res://scenes/%s.tscn" % scene).instantiate() as Node
		root.add_child(home)
		assert(home.finishes.configuration() == saved[scene])
		print("Passed material selection, export, validation and reload for ", scene)
		home.queue_free()
		await process_frame
	DirAccess.remove_absolute(Settings.path)
	quit()
