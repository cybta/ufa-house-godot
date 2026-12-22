class_name Shot
## One camera move of a tour: eye and focus for t from 0 to 1.

const ENTRY_SECONDS := 3.0
const EYE_HEIGHT := 1.5
const LOOK_HEIGHT := 1.1
const DWELL := 0.55 # 0 = constant turn, towards 1 = longer pause on each wall

var seconds: float
var focal_length := 18.0
var _eye: CameraPath
var _focus: CameraPath
var _stops := false
# Room sweeps only
var _room := {}

static func tracking(data: Dictionary) -> Shot:
	var shot := Shot.new()
	shot.seconds = data.seconds
	shot._eye = CameraPath.new(data.path)
	shot._focus = CameraPath.new(data.focus)
	shot._stops = data.get("ease", "") == "stop"
	return shot

## Walk in through the door, then turn through all four walls, backing off from each one.
static func sweep(room: Dictionary) -> Shot:
	var shot := Shot.new()
	var b: Array = room.bounds
	var centre := Vector2((b[0] + b[1]) / 2.0, (b[2] + b[3]) / 2.0)
	var eye: Dictionary = room.get("eye", {})
	var middle: Array = eye.get("center", [centre.x, centre.y])
	var radius: Array = eye.get("radius",
			[maxf(0.1, (b[1] - b[0]) / 2.0 - 0.6), maxf(0.1, (b[3] - b[2]) / 2.0 - 0.6)])
	shot.focal_length = room.get("focalLength", 18.0)
	shot.seconds = ENTRY_SECONDS + 4.0 * room.get("wallSeconds", 4.0)
	# Start on the wall across from the door
	var outside: Array = room.door[0]
	var inside: Array = room.door[1]
	var into := centre - Vector2(inside[0], inside[1])
	var start := (0.0 if into.x > 0 else PI) if absf(into.x) > absf(into.y) else (PI / 2.0 if into.y > 0 else -PI / 2.0)
	shot._room = {"bounds": b, "centre": centre, "middle": Vector2(middle[0], middle[1]),
		"radius": Vector2(radius[0], radius[1]), "floor": room.floor, "start": start}
	var height: float = room.floor + EYE_HEIGHT
	shot._eye = CameraPath.new([Vector3(outside[0], height, outside[1]), Vector3(inside[0], height, inside[1]),
			shot.facing(start)[0]])
	return shot

## Returns [eye, focus].
func pose(t: float) -> Array[Vector3]:
	if _room.is_empty():
		# Ease in and out without stopping, or ("ease": "stop") come to rest at both ends,
		# so a turn on the spot can follow without a jolt
		var u := t - (1.0 if _stops else 0.2) * sin(TAU * t) / TAU
		return [_eye.at(u), _focus.at(u)]
	var time := t * seconds
	if time < ENTRY_SECONDS:
		return [_eye.at(smoothstep(0.0, 1.0, time / ENTRY_SECONDS)), facing(_room.start)[1]]
	var k := (time - ENTRY_SECONDS) / (seconds - ENTRY_SECONDS)
	return facing(_room.start + TAU * (k - DWELL * sin(4.0 * TAU * k) / (4.0 * TAU)))

## Where a room sweep turns around, once it is through the door: the camera is kept on the
## near side of anything between here and its eye. INF while entering, and for tracking shots.
func pivot(t: float) -> Vector3:
	if _room.is_empty() or t * seconds < ENTRY_SECONDS:
		return Vector3.INF
	return Vector3(_room.middle.x, _room.floor + EYE_HEIGHT, _room.middle.y)

func facing(angle: float) -> Array[Vector3]:
	var c := cos(angle)
	var s := sin(angle)
	var b: Array = _room.bounds
	var centre: Vector2 = _room.centre
	# The point on the wall straight ahead of the room's centre
	var to_x: float = ((b[1] if c > 0 else b[0]) - centre.x) / c if absf(c) > 1e-6 else INF
	var to_z: float = ((b[3] if s > 0 else b[2]) - centre.y) / s if absf(s) > 1e-6 else INF
	var reach := minf(to_x, to_z)
	return [
		Vector3(_room.middle.x - c * _room.radius.x, _room.floor + EYE_HEIGHT, _room.middle.y - s * _room.radius.y),
		Vector3(centre.x + c * reach, _room.floor + LOOK_HEIGHT, centre.y + s * reach),
	]
