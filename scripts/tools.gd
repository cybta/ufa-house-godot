class_name Tools
extends Node
## The house tools (Tab). One is active at a time.
## `-- --tour=<id>` on the command line plays one tour and quits (see tools/record_tour.ps1).

const NAMES := {"sun": "Sun", "wallpapers": "Wallpapers", "materials": "Materials", "measure": "Measure", "tours": "Tours"}
const WALL_REACH := 4.0

@onready var player: Player = $"../Player"
@onready var lighting: Lighting = $"../Lighting"
@onready var walls: Walls = $"../Walls"
@onready var tour: Tour = $"../Tour"
@onready var hud: CanvasLayer = $"../Hud"

var tool := ""
var aimed_wall := ""
var _menu: Control
var _panel: Node # the active tool's own panel
var _wall_menu: Control # WallMenu, or PaperEditor for an imported wallpaper
var _usage: WallUsagePanel
var _tour_hint: Label
var _last_tour := "house"
var _recording := false
var _since_aim := 0.0

func _ready() -> void:
	tour.finished.connect(tour_finished)
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--tour="):
			_recording = true
			lighting.apply("day") # videos look the same at any hour
			if not play_tour(argument.trim_prefix("--tour=")):
				push_error("Unknown tour. Choose one of: " + ", ".join(tour.choices.map(func(c: Dictionary) -> String: return c.id)))
				get_tree().quit(1)

func select(name_of_tool: String) -> void:
	close_menu()
	close_wall_menu()
	if _panel:
		_panel.get_parent().remove_child(_panel) # at once: a playing sun panel would relight the house
		_panel.queue_free()
		_panel = null
	show_usage(false)
	if tool == "sun" and name_of_tool != "sun":
		lighting.go_live()
	tool = name_of_tool
	aimed_wall = ""
	player.tool_hint = ""
	match tool:
		"sun":
			var sun_panel := SunPanel.new()
			sun_panel.lighting = lighting
			open_panel(sun_panel)
		"wallpapers":
			open_panel(Crosshair.new())
		"materials":
			var materials := MaterialsPanel.new()
			materials.finishes = get_parent().finishes
			materials.done.connect(select.bind(""), CONNECT_DEFERRED)
			materials.edit_walls.connect(func() -> void:
				select("wallpapers")
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			, CONNECT_DEFERRED)
			open_panel(materials)
		"measure":
			_panel = MeasureTool.new()
			get_parent().add_child(_panel)
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		"tours":
			open_panel(tour_panel())

func open_panel(panel: Node) -> void:
	_panel = panel
	hud.add_child(panel)

func toggle_menu() -> void:
	if _menu:
		close_menu()
		return
	if tool == "materials":
		select("")
	close_wall_menu()
	player.close_tv()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_menu = Control.new()
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_menu)
	var box := Ui.panel(_menu, Control.PRESET_CENTER)
	Ui.label(box, "House tools")
	var row := Ui.row(box)
	for id: String in NAMES:
		Ui.button(row, NAMES[id], select.bind(id))
	Ui.button(row, "Hide tools", select.bind(""))
	Ui.button(box, "Choose another home", func() -> void:
		get_tree().change_scene_to_file("res://scenes/homes.tscn"))
	var entrance_hint := " · P entrance mirror/print" if get_parent().has_node("Furniture/EntrancePrint") else ""
	Ui.label(box, "WASD walk · E door · L lamps · N night · H furniture\nF floor%s · Shift+L wall materials" % entrance_hint, 12, 0.65)

func close_menu() -> void:
	if _menu:
		_menu.queue_free()
		_menu = null

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	var key: Key = event.physical_keycode
	if tour.playing:
		get_viewport().set_input_as_handled()
		if key in [KEY_ESCAPE, KEY_V]:
			tour.stop()
	elif key == KEY_TAB and event.get_modifiers_mask() == 0:
		get_viewport().set_input_as_handled()
		toggle_menu()
	elif key == KEY_ESCAPE:
		if tool == "measure":
			get_viewport().set_input_as_handled()
			select("")
			toggle_menu()
		else:
			close_menu()
		if tool == "materials":
			select("")
	elif key == KEY_L and event.shift_pressed:
		get_viewport().set_input_as_handled()
		if tool != "wallpapers":
			select("wallpapers")
		show_usage(_usage == null)
	elif key == KEY_M and tool == "measure":
		get_viewport().set_input_as_handled()
		(_panel as MeasureTool).clear()
	elif key == KEY_V and tool == "tours":
		play_tour(_last_tour)
	elif key == KEY_E and aimed_wall != "" and player.aimed_door == null \
			and not player.has_seat_interaction() and not player.has_tv_interaction():
		open_wall_menu(aimed_wall)

func _process(delta: float) -> void:
	_since_aim += delta
	if tool != "wallpapers" or _since_aim < 0.12:
		return
	_since_aim = 0.0
	aimed_wall = ""
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and _wall_menu == null and not tour.playing:
		aimed_wall = walls.at(Picker.pick(player.get_world_3d(), player.camera.global_position,
				-player.camera.global_basis.z, WALL_REACH, true))
	(_panel as Crosshair).active = aimed_wall != ""
	player.tool_hint = "[E] Change this wall" if aimed_wall else ""

func open_wall_menu(wall: String) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.tool_hint = ""
	var menu := WallMenu.new()
	menu.walls = walls
	menu.wall = wall
	menu.closed.connect(back_to_looking)
	menu.edit_paper.connect(open_paper_editor)
	_wall_menu = menu
	hud.add_child(menu)

func open_paper_editor(finish: Dictionary) -> void:
	close_wall_menu()
	var editor := PaperEditor.new()
	editor.walls = walls
	editor.finish = finish
	editor.closed.connect(back_to_looking)
	_wall_menu = editor
	hud.add_child(editor)

func back_to_looking() -> void:
	close_wall_menu()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func close_wall_menu() -> void:
	if _wall_menu:
		_wall_menu.queue_free()
		_wall_menu = null

func show_usage(on: bool) -> void:
	if on and _usage == null:
		_usage = WallUsagePanel.new()
		_usage.walls = walls
		hud.add_child(_usage)
	elif not on and _usage:
		_usage.queue_free()
		_usage = null

func tour_panel() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := Ui.panel(root, Control.PRESET_TOP_LEFT)
	Ui.label(box, "Tours")
	var storey := ""
	for choice in tour.choices:
		if choice.floor != storey:
			storey = choice.floor
			Ui.label(box, storey, 12, 0.65)
		Ui.button(box, "%s · %d s" % [choice.label, roundi(choice.seconds)], play_tour.bind(choice.id))
	Ui.label(box, "V plays the last one again.\nTo record a video: tools/record_tour.ps1", 11, 0.65)
	return root

func play_tour(id: String) -> bool:
	if not tour.start(id):
		return false
	_last_tour = id
	player.close_tv()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.hint.text = ""
	for child in hud.get_children():
		if child is Control and child.name != "Vignette":
			child.hide()
	if not _recording:
		_tour_hint = Ui.label(hud, "Esc ends the tour", 13, 0.7)
		_tour_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	return true

func tour_finished() -> void:
	if _recording:
		get_tree().quit()
		return
	if _tour_hint:
		_tour_hint.queue_free()
		_tour_hint = null
	player.process_mode = Node.PROCESS_MODE_INHERIT
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for child in hud.get_children():
		if child is Control:
			child.show()
