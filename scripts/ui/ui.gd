class_name Ui
## Small helpers so every panel looks the same.

static func panel(parent: Node, preset: Control.LayoutPreset, margin := 16) -> VBoxContainer:
	var frame := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.08, 0.095, 0.9)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(14)
	frame.add_theme_stylebox_override("panel", style)
	parent.add_child(frame)
	frame.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, margin)
	frame.grow_horizontal = Control.GROW_DIRECTION_BOTH if preset in [Control.PRESET_CENTER, Control.PRESET_CENTER_BOTTOM] else Control.GROW_DIRECTION_END
	frame.grow_vertical = {Control.PRESET_CENTER: Control.GROW_DIRECTION_BOTH,
		Control.PRESET_CENTER_BOTTOM: Control.GROW_DIRECTION_BEGIN}.get(preset, Control.GROW_DIRECTION_END)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	frame.add_child(box)
	return box

static func label(parent: Node, text: String, size := 14, alpha := 1.0) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", size)
	node.modulate.a = alpha
	parent.add_child(node)
	return node

static func button(parent: Node, text: String, pressed: Callable) -> Button:
	var node := Button.new()
	node.text = text
	node.focus_mode = Control.FOCUS_NONE # keys belong to the house
	node.pressed.connect(pressed)
	parent.add_child(node)
	return node

static func row(parent: Node) -> HBoxContainer:
	var node := HBoxContainer.new()
	node.add_theme_constant_override("separation", 8)
	parent.add_child(node)
	return node

static func swatch(parent: Node, finish: Dictionary, size: int) -> void:
	var node: Control
	if finish.has("map") or CustomPapers.is_custom(finish):
		var picture := TextureRect.new()
		picture.texture = load("res:/" + finish.map) if finish.has("map") else CustomPapers.texture(finish)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		node = picture
	else:
		var colour := ColorRect.new()
		colour.color = Color(finish.get("color", "#cccccc"))
		node = colour
	node.custom_minimum_size = Vector2(size, size)
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)

static func square_metres(value: float) -> String:
	return "%.1f m²" % value if value > 0.005 else "–"
