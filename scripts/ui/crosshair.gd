class_name Crosshair
extends Control
## Aim mark at the screen centre: a cross for walls, a ring for measuring.

var ring := false
var active := false:
	set(value):
		if active != value:
			active = value
			queue_redraw()

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_CENTER)
	mouse_filter = MOUSE_FILTER_IGNORE

func _draw() -> void:
	if ring:
		draw_arc(Vector2.ZERO, 7, 0, TAU, 32, Color("#ffcc00"), 2, true)
		return
	var colour := Color("#ffc94d") if active else Color(1, 1, 1, 0.85)
	for r: Rect2 in [Rect2(-1, -9, 2, 18), Rect2(-9, -1, 18, 2)]:
		draw_rect(r.grow(1), Color(0, 0, 0, 0.35))
		draw_rect(r, colour)
