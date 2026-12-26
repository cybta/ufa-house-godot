class_name MeasureTool
extends Node3D
## Click two surfaces to get the distance between them: wall to wall when they are parallel.
## After the first click the reading follows the aim. M, Backspace or right-click clears.

const REACH := 50.0
const PARALLEL_DEG := 2.0
const GREEN := Color("#34c759")
const YELLOW := Color("#ffcc00")

var picks: Array[Dictionary] = []
var result := {}
var _aim := {}
var _box: VBoxContainer
var _since_aim := 0.0

func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var cross := Crosshair.new()
	cross.ring = true
	layer.add_child(cross)
	_box = Ui.panel(layer, Control.PRESET_CENTER_BOTTOM)
	_box.custom_minimum_size.x = 280
	refresh()

func _process(delta: float) -> void:
	_since_aim += delta
	if picks.size() == 1 and _since_aim > 0.05:
		_since_aim = 0.0
		_aim = aim()
		refresh()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			clear()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			click()
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_BACKSPACE:
		clear()

func aim() -> Dictionary:
	var camera := get_viewport().get_camera_3d()
	return Picker.pick(get_world_3d(), camera.global_position, -camera.global_basis.z, REACH)

func click() -> void:
	var hit := aim()
	if hit.is_empty():
		return
	if picks.size() == 1:
		picks.append(hit)
	else:
		picks = [hit] # a third click starts again
	_aim = {}
	refresh()

func clear() -> void:
	picks.clear()
	_aim = {}
	refresh()

static func measure(a: Dictionary, b: Dictionary) -> Dictionary:
	var offset: Vector3 = b.position - a.position
	var along := offset.dot(a.normal)
	var angle := rad_to_deg(acos(minf(1.0, absf(a.normal.dot(b.normal)))))
	return {"parallel": angle <= PARALLEL_DEG, "distance": absf(along), "direct": offset.length(), "angle": angle,
		"from": b.position - a.normal * along, "to": b.position}

static func centimetres(metres: float) -> String:
	return "%.1f cm" % (metres * 100.0)

func refresh() -> void:
	var live := picks.size() == 1
	var second := picks[1] if picks.size() == 2 else _aim
	result = measure(picks[0], second) if picks.size() > 0 and not second.is_empty() else {}
	draw_markers(second)
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	if result.is_empty():
		Ui.label(_box, "Aim at the second surface…" if live else "Measure: aim at a wall or surface and click")
	else:
		var kind := "Wall to wall" if result.parallel \
				else "From the first surface · surfaces at %d°" % roundi(result.angle)
		Ui.label(_box, kind + (" (aiming)" if live else ""), 13, 0.75)
		Ui.label(_box, centimetres(result.distance), 28).modulate = colour()
		Ui.label(_box, "between the points " + centimetres(result.direct), 13, 0.75)
	var next: String = ["Then click a second surface", "Click to fix the second point", "Click to measure again"][picks.size()]
	Ui.label(_box, next + " · M resets · Esc opens tools", 12, 0.55)
	for child: Label in _box.get_children():
		child.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func colour() -> Color:
	return GREEN if result.parallel else YELLOW

func draw_markers(second: Dictionary) -> void:
	for child in get_children():
		if child is MeshInstance3D:
			child.queue_free()
	if picks.is_empty():
		return
	dot(picks[0].position, 0.02, Color("#ff3b30"))
	if result.is_empty():
		return
	dot(second.position, 0.015, colour())
	line(result.from, result.to, 0.003, colour())
	# Dashes between the two picked points
	var start: Vector3 = picks[0].position
	var along: Vector3 = result.to - start
	var dashes := mini(ceili(along.length() / 0.08), 150)
	for i in dashes:
		var from := start + along * i / dashes
		line(from, from + along * 0.6 / dashes, 0.0012, Color.WHITE)

func dot(at: Vector3, radius: float, tint: Color) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	marker(sphere, tint).position = at

func line(from: Vector3, to: Vector3, radius: float, tint: Color) -> void:
	var length := from.distance_to(to)
	if length < 0.001:
		return
	var box := BoxMesh.new()
	box.size = Vector3(radius * 2.0, radius * 2.0, length)
	var up := Vector3.RIGHT if absf((to - from).normalized().y) > 0.99 else Vector3.UP
	marker(box, tint).look_at_from_position((from + to) / 2.0, to, up)

func marker(shape: Mesh, tint: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.no_depth_test = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA # drawn after the house
	material.albedo_color = tint
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_to_group(Picker.IGNORE)
	add_child(node)
	return node
