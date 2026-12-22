class_name Door
extends Node3D
## Swings a door leaf on its hinge. The player opens it with E.

const SECONDS := 0.77

@export var hinge := 1.0

var open := false
var _progress := 0.0

func _ready() -> void:
	add_to_group("doors")
	set_process(false)

func toggle() -> void:
	open = not open
	set_process(true)

func prompt() -> String:
	return "[E] Close door" if open else "[E] Open door"

## Tours need every door open, and put back afterwards.
func hold_open(on: bool) -> void:
	set_process(false)
	swing(1.0 if on or open else 0.0)

func _process(delta: float) -> void:
	swing(move_toward(_progress, 1.0 if open else 0.0, delta / SECONDS))
	if _progress == (1.0 if open else 0.0):
		set_process(false)

func swing(progress: float) -> void:
	_progress = progress
	rotation.y = hinge * PI / 2.0 * smoothstep(0.0, 1.0, progress)
