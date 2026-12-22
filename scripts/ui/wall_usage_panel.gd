class_name WallUsagePanel
extends Control
## How much wall each finish covers. Number keys or clicks highlight where it is used.

var walls: Walls
var _box: VBoxContainer
var _confirm: ConfirmationDialog

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_box = Ui.panel(self, PRESET_TOP_LEFT)
	_confirm = ConfirmationDialog.new()
	_confirm.dialog_text = "Put every wall back to the default finishes?"
	_confirm.confirmed.connect(walls.reset)
	add_child(_confirm)
	walls.changed.connect(refresh)
	refresh()

func _exit_tree() -> void:
	walls.changed.disconnect(refresh)
	walls.highlight("")

func refresh() -> void:
	for child in _box.get_children():
		child.queue_free()
	Ui.label(_box, "Wall materials")
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	_box.add_child(grid)
	for title: String in ["", "Finish", "Inside", "Facade"]:
		Ui.label(grid, title, 12, 0.65)
	var usage := walls.usage()
	var total := {"inside": 0.0, "facade": 0.0}
	var number := 0
	for id: String in usage:
		number += 1
		var used: Dictionary = usage[id]
		total.inside += used.inside
		total.facade += used.facade
		var finish := walls.info(id)
		Ui.swatch(grid, finish, 14)
		var button := Ui.button(grid, "%d  %s" % [number, finish.name], toggle.bind(id))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if walls.highlighted == id:
			button.modulate = Color("#ff8df8")
		Ui.label(grid, Ui.square_metres(used.inside))
		Ui.label(grid, Ui.square_metres(used.facade))
	Ui.label(grid, "")
	Ui.label(grid, "Total")
	Ui.label(grid, Ui.square_metres(total.inside))
	Ui.label(grid, Ui.square_metres(total.facade))
	Ui.label(_box, "Net wall area, bathrooms excluded. Add a cutting allowance when buying.", 11, 0.6)
	Ui.label(_box, "Press 1-%d to highlight where a finish is used, 0 to clear." % number, 11, 0.8)
	Ui.button(_box, "Reset to default", _confirm.popup_centered)

func toggle(id: String) -> void:
	walls.highlight("" if walls.highlighted == id else id)

func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.physical_keycode in range(KEY_0, KEY_9 + 1):
		var digit: int = event.physical_keycode - KEY_0
		var ids := walls.usage().keys()
		if digit == 0:
			walls.highlight("")
		elif digit <= ids.size():
			toggle(ids[digit - 1])
