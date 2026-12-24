extends Control
## Load only the chosen property. Command-line recordings skip the selector.

const APARTMENT := "res://scenes/douna_house.tscn"
const HOUSE := "res://scenes/main.tscn"
const INK := Color("#23362f")
const ACCENT := Color("#446755")
const HINT := "Click to enter   ·   WASD to walk   ·   Tab for house tools"

var destination := ""
var cards: Array[Button] = []
var title: Label
var hint: Label

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tour="):
			# Preserve the original --tour entry point for existing launch commands.
			get_tree().change_scene_to_file.call_deferred(HOUSE)
			return
	title = Ui.label(self, "Choose a home")
	title.add_theme_color_override("font_color", INK)
	hint = Ui.label(self, HINT)
	hint.add_theme_color_override("font_color", Color("#55645e"))
	card("Bikhanov's Appartment", APARTMENT, preload("res://textures/homes/bikhanov.jpg"))
	card("Saad's House", HOUSE, preload("res://textures/homes/saad.jpg"))
	resized.connect(layout)
	layout()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#f3f1ea"))

func card(label: String, path: String, photo: Texture2D) -> void:
	var button := Button.new()
	button.name = path.get_file().get_basename()
	button.accessibility_name = label
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(enter.bind(path))
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(12)
		style.bg_color = Color.WHITE if state in ["normal","disabled"] else INK
		if state == "focus":
			style.draw_center = false
			style.set_border_width_all(3)
			style.border_color = ACCENT
			style.set_expand_margin_all(4)
		button.add_theme_stylebox_override(state, style)
	var preview := TextureRect.new()
	preview.texture = photo
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(preview)
	var caption := Ui.label(button, label)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var arrow := Ui.label(button, "→")
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tint := func(color: Color) -> void:
		caption.add_theme_color_override("font_color", color)
		arrow.add_theme_color_override("font_color", color)
	tint.call(INK)
	button.mouse_entered.connect(tint.bind(Color.WHITE))
	button.mouse_exited.connect(tint.bind(INK))
	cards.append(button)
	add_child(button)

func layout() -> void:
	var stacked := size.x < 750 and size.y > size.x * 0.79
	var width := minf(1140, size.x * 0.86)
	var gap := clampf(width * 0.023, 12, 26)
	var w := width if stacked else (width - gap) / 2
	var h := minf(w * 0.79, size.y * (0.33 if stacked else 0.59))
	var total := 2 * h + gap if stacked else h
	var left := (size.x - width) / 2
	var top := (size.y - total) / 2 + gap * 0.5
	var font := clampi(roundi(w * 0.045), 13, 25)
	title.add_theme_font_size_override("font_size", roundi(font * 1.65))
	title.position = Vector2(left, top - font * 2.95)
	hint.add_theme_font_size_override("font_size", clampi(roundi(font * 0.72), 10, 16))
	hint.position = Vector2(left, top + total + gap)
	for i in cards.size():
		var button := cards[i]
		button.position = Vector2(left, top) + (Vector2(0,h + gap) if stacked else Vector2(w + gap,0)) * i
		button.size = Vector2(w,h)
		var preview: TextureRect = button.get_child(0)
		preview.position = Vector2(8,8)
		preview.size = Vector2(w - 16,h - font * 3.2 - 8)
		var caption: Label = button.get_child(1)
		caption.add_theme_font_size_override("font_size", font)
		caption.position = Vector2(font, h - font * 2.32)
		var arrow: Label = button.get_child(2)
		arrow.add_theme_font_size_override("font_size", roundi(font * 1.25))
		arrow.position = Vector2(w - font * 2.3, h - font * 2.55)

func enter(path: String) -> void:
	if not destination.is_empty():
		return
	destination = path
	hint.text = "Loading…"
	# Allow the loading label to draw before loading geometry on the main thread.
	await get_tree().process_frame
	await get_tree().process_frame
	if get_tree().change_scene_to_file(destination) != OK:
		destination = ""
		hint.text = "Could not open this home. Please try again."
