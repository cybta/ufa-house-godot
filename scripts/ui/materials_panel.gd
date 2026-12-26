class_name MaterialsPanel
extends Control
## Compare finishes against the room, then save or restore the whole home.

signal done
signal edit_walls

const ACCENT := Color("#bde4ce")
var finishes: HouseFinishes
var _target: OptionButton
var _floor_buttons := {}
var _door_buttons := {}
var _status: Label
var _door_label: Label
var _dialog: FileDialog
var _confirm: ConfirmationDialog
var _pending: Dictionary

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var outer := Ui.panel(self, PRESET_TOP_LEFT)
	var panel := outer.get_parent() as PanelContainer
	var style := panel.get_theme_stylebox("panel") as StyleBoxFlat
	style.bg_color = Color("#192523f7")
	style.set_content_margin_all(18)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 9)
	scroll.add_child(box)
	var header := Ui.row(box)
	var title := Ui.label(header, "Materials", 22)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	Ui.button(header, "Done", done.emit)
	Ui.label(box, finishes.home_label, 13, 0.78)
	box.add_child(HSeparator.new())
	Ui.label(box, "Laminate", 16)
	_floor_buttons = _swatches(box, finishes.floors, _choose_floor)
	var doors := Ui.row(box)
	Ui.label(doors, "Doors & frames", 16).size_flags_horizontal = SIZE_EXPAND_FILL
	_door_label = Ui.label(doors, "", 13)
	_door_label.modulate = ACCENT
	_target = OptionButton.new()
	_target.focus_mode = FOCUS_NONE
	_target.add_item("All doors and frames")
	for door: String in finishes.door_ids:
		_target.add_item(door.capitalize())
		_target.set_item_metadata(_target.item_count - 1, door)
	_target.item_selected.connect(func(_index: int) -> void: refresh())
	box.add_child(_target)
	_door_buttons = _swatches(box, HouseFinishes.DOORS, _choose_door)
	box.add_child(HSeparator.new())
	var wallpaper := Ui.row(box)
	Ui.label(wallpaper, "%d wall faces" % finishes.configuration().walls.size(), 14).size_flags_horizontal = SIZE_EXPAND_FILL
	Ui.button(wallpaper, "Edit wallpapers", edit_walls.emit)
	var files := Ui.row(box)
	Ui.button(files, "Export JSON", _open_file.bind(true)).size_flags_horizontal = SIZE_EXPAND_FILL
	Ui.button(files, "Load JSON", _open_file.bind(false)).size_flags_horizontal = SIZE_EXPAND_FILL
	_status = Ui.label(box, "Includes walls, laminate and doors.", 12, 0.8)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 34
	_confirm = ConfirmationDialog.new()
	_confirm.title = "Load materials"
	_confirm.dialog_text = "Replace the walls, laminate and door finishes in %s?" % finishes.home_label
	_confirm.ok_button_text = "Load"
	_confirm.confirmed.connect(_restore)
	add_child(_confirm)
	finishes.changed.connect(refresh)
	refresh()
	var fit := func() -> void:
		var contents := box.get_combined_minimum_size()
		var height := minf(contents.y, size.y - 74)
		scroll.custom_minimum_size = Vector2(contents.x + (18 if height < contents.y else 0), height)
		panel.reset_size()
	resized.connect(fit)
	fit.call()

func _swatches(parent: Node, palette: Dictionary, choose: Callable) -> Dictionary:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 7)
	grid.add_theme_constant_override("v_separation", 7)
	parent.add_child(grid)
	var buttons := {}
	for id: String in palette:
		var finish: Dictionary = palette[id]
		var button := Ui.button(grid, "", choose.bind(id))
		button.accessibility_name = finish.name
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		button.custom_minimum_size = Vector2(102, 62)
		button.toggle_mode = true
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var style := StyleBoxFlat.new()
			style.set_corner_radius_all(7)
			style.bg_color = Color("#394943") if state != "normal" else Color("#293632")
			if state in ["pressed", "hover_pressed"]:
				style.set_border_width_all(2)
				style.border_color = ACCENT
			button.add_theme_stylebox_override(state, style)
		var tile := VBoxContainer.new()
		tile.mouse_filter = MOUSE_FILTER_IGNORE
		button.add_child(tile)
		tile.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 6)
		var tint := Color(finish.get("color", Color.WHITE))
		var sample: Control
		if finish.has("texture"):
			var texture := TextureRect.new()
			texture.texture = finish.texture
			texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			texture.modulate = tint
			sample = texture
		else:
			var paint := ColorRect.new()
			paint.color = tint
			sample = paint
		sample.size_flags_vertical = SIZE_EXPAND_FILL
		sample.mouse_filter = MOUSE_FILTER_IGNORE
		tile.add_child(sample)
		Ui.label(tile, finish.name, 12).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		buttons[id] = button
	return buttons

func target() -> String:
	return "" if _target.selected == 0 else _target.get_selected_metadata()

func refresh() -> void:
	var door := target()
	var choice: String = finishes.door_ids[door] if door else finishes.door_ids.values()[0]
	if not door and finishes.door_ids.values().count(choice) != finishes.door_ids.size():
		choice = ""
	_door_label.text = HouseFinishes.DOORS[choice].name if choice else "Mixed"
	for id in _door_buttons:
		_door_buttons[id].set_pressed_no_signal(id == choice)
	for id in _floor_buttons:
		_floor_buttons[id].set_pressed_no_signal(id == finishes.floor_id)

func _choose_floor(id: String) -> void:
	var result := finishes.set_floor(id, true)
	_status.text = "Laminate saved for this home." if result == OK else "Could not save. " + error_string(result)

func _choose_door(id: String) -> void:
	var result := finishes.set_door(target(), id)
	_status.text = "Door finishes saved for this home." if result == OK else "Could not save. " + error_string(result)

func _open_file(save: bool) -> void:
	if not _dialog:
		_dialog = FileDialog.new()
		_dialog.use_native_dialog = true
		_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_dialog.filters = ["*.json;House materials"]
		_dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
		_dialog.file_selected.connect(_file_selected)
		add_child(_dialog)
	_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE if save else FileDialog.FILE_MODE_OPEN_FILE
	_dialog.title = "Export materials" if save else "Load materials"
	_dialog.current_file = finishes.home_id + "-materials.json" if save else ""
	_dialog.popup_centered_ratio(0.7)

func _file_selected(path: String) -> void:
	if _dialog.file_mode == FileDialog.FILE_MODE_SAVE_FILE:
		if path.get_extension().to_lower() != "json":
			_status.text = "Use a filename ending in .json."
			return
		var error := finishes.export_file(path)
		_status.text = "Saved " + path.get_file() if error == OK else "Export failed. " + error_string(error)
		return
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		_status.text = "Could not read " + path.get_file()
		return
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		_status.text = "Invalid JSON on line %d." % json.get_error_line()
		return
	var problem := finishes.validate(json.data)
	if problem:
		_status.text = problem
		return
	_pending = json.data
	_confirm.popup_centered()

func _restore() -> void:
	var problem := finishes.restore(_pending)
	_status.text = problem if problem else "Materials loaded for this home."
	_pending = {}
