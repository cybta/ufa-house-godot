class_name PaperEditor
extends Control
## Name and real size of an imported wallpaper. The walls follow while the size changes.

signal closed

var walls: Walls
var finish: Dictionary

var _size: Label
var _delete: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var box := Ui.panel(self, PRESET_TOP_LEFT) # at the side, so the wall stays in view
	Ui.label(box, "Imported wallpaper")
	Ui.swatch(box, finish, 120)
	var title := LineEdit.new()
	title.text = finish.name
	title.max_length = 28
	title.custom_minimum_size.x = 260
	title.text_changed.connect(func(text: String) -> void:
		if text.strip_edges():
			finish.name = text.strip_edges())
	title.text_submitted.connect(func(_text: String) -> void: title.release_focus())
	box.add_child(title)

	var row := Ui.row(box)
	Ui.label(row, "Picture width")
	var width := SpinBox.new()
	width.min_value = 5
	width.max_value = 1000
	width.step = 1
	width.suffix = "cm"
	width.value = finish.sizeM[0] * 100.0
	width.value_changed.connect(resize)
	row.add_child(width)
	_size = Ui.label(box, "", 12, 0.65)
	show_size()

	var buttons := Ui.row(box)
	Ui.button(buttons, "Done", closed.emit)
	_delete = Ui.button(buttons, "Delete", delete)
	Ui.label(box, "Click the wall to look around · Esc when done", 12, 0.6)

func _exit_tree() -> void:
	walls.save_papers()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		closed.emit()

func resize(centimetres: float) -> void:
	CustomPapers.set_width(finish, centimetres / 100.0, CustomPapers.texture(finish).get_size())
	walls.refresh_finish(finish.id)
	show_size()

func show_size() -> void:
	_size.text = "Repeats every %d x %d cm" % [roundi(finish.sizeM[0] * 100.0), roundi(finish.sizeM[1] * 100.0)]

# The second click deletes
func delete() -> void:
	if _delete.text == "Delete":
		_delete.text = "Delete from every wall?"
		return
	walls.remove_paper(finish.id)
	closed.emit()
