class_name WallMenu
extends Control
## Picks a finish for one wall, with the mouse or keys 1-9 and 0. Esc closes without changing.

signal closed
signal edit_paper(finish: Dictionary)

const PICTURES := "*.png,*.jpg,*.jpeg,*.webp,*.bmp,*.tga;Pictures"
const MAX_HEIGHT := 620.0

var walls: Walls
var wall: String

var _files: FileDialog
var _message: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var box := Ui.panel(self, PRESET_CENTER)
	Ui.label(box, "Wall finish     this wall: %s" % Ui.square_metres(walls.area_of(wall)))
	var grid := GridContainer.new()
	grid.columns = 2
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	scroll.add_child(grid)
	var usage := walls.usage()
	for i in walls.finishes.size():
		var finish: Dictionary = walls.finishes[i]
		var button := Ui.button(grid, "", choose.bind(finish.id))
		button.custom_minimum_size = Vector2(250, 44)
		button.toggle_mode = true
		button.set_pressed_no_signal(finish.id == walls.finish_of(wall))
		var row := Ui.row(button)
		row.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
		row.mouse_filter = MOUSE_FILTER_IGNORE
		Ui.swatch(row, finish, 28)
		var text := Ui.label(row, ("%d  " % ((i + 1) % 10) if i < 10 else "    ") + finish.name)
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		var used: Dictionary = usage.get(finish.id, {"inside": 0.0, "facade": 0.0})
		if used.inside + used.facade > 0.05:
			Ui.label(row, Ui.square_metres(used.inside + used.facade), 12, 0.6)
		if CustomPapers.is_custom(finish):
			Ui.button(row, "Edit", edit_paper.emit.bind(finish))
	scroll.custom_minimum_size.y = minf(grid.get_combined_minimum_size().y, MAX_HEIGHT)
	Ui.button(box, "Import a picture from this computer...", open_files)
	_message = Ui.label(box, "", 12)
	_message.hide()
	Ui.label(box, "Click or press a number · Esc to close", 12, 0.6)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			closed.emit()
		elif event.physical_keycode in range(KEY_0, KEY_9 + 1):
			get_viewport().set_input_as_handled()
			var digit: int = event.physical_keycode - KEY_0
			choose(walls.finishes[9 if digit == 0 else digit - 1].id)

func open_files() -> void:
	if _files == null:
		_files = FileDialog.new()
		_files.use_native_dialog = true
		_files.access = FileDialog.ACCESS_FILESYSTEM
		_files.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_files.filters = [PICTURES]
		_files.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
		_files.file_selected.connect(import_file)
		add_child(_files)
	_files.popup_centered_ratio(0.7)

func import_file(path: String) -> void:
	var id := walls.import_paper(path)
	if id == "":
		_message.text = "This file could not be read as a picture: " + path.get_file()
		_message.show()
		return
	walls.apply(wall, id)
	edit_paper.emit(walls.info(id))

func choose(finish: String) -> void:
	walls.apply(wall, finish)
	closed.emit()
