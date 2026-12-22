class_name CameraPath
## Smooth path through points at constant speed: three.js' centripetal CatmullRomCurve3.

const DIVISIONS := 200

var _points: Array[Vector3] = []
var _lengths := PackedFloat32Array([0.0])

func _init(points: Array) -> void:
	for p: Variant in points:
		_points.append(p if p is Vector3 else Vector3(p[0], p[1], p[2]))
	var last := raw(0.0)
	for i in range(1, DIVISIONS + 1):
		var next := raw(float(i) / DIVISIONS)
		_lengths.append(_lengths[-1] + next.distance_to(last))
		last = next

## Position at a fraction (0-1) of the path's length.
func at(u: float) -> Vector3:
	var target := u * _lengths[-1]
	var i := clampi(_lengths.bsearch(target, false) - 1, 0, DIVISIONS - 1)
	var span := _lengths[i + 1] - _lengths[i]
	return raw((i + (clampf((target - _lengths[i]) / span, 0, 1) if span > 0 else 0.0)) / DIVISIONS)

func raw(t: float) -> Vector3:
	var last := _points.size() - 1
	var i := mini(int(t * last), last - 1)
	var w := t * last - i
	var p1 := _points[i]
	var p2 := _points[i + 1]
	var p0 := _points[i - 1] if i > 0 else 2.0 * _points[0] - _points[1]
	var p3 := _points[i + 2] if i + 2 <= last else 2.0 * _points[last] - _points[last - 1]
	var d1 := sqrt(p1.distance_to(p2))
	if d1 < 1e-4:
		d1 = 1.0
	var d0 := sqrt(p0.distance_to(p1))
	if d0 < 1e-4:
		d0 = d1
	var d2 := sqrt(p2.distance_to(p3))
	if d2 < 1e-4:
		d2 = d1
	var t1 := ((p1 - p0) / d0 - (p2 - p0) / (d0 + d1) + (p2 - p1) / d1) * d1
	var t2 := ((p2 - p1) / d1 - (p3 - p1) / (d1 + d2) + (p3 - p2) / d2) * d1
	return p1 + t1 * w + (-3.0 * p1 + 3.0 * p2 - 2.0 * t1 - t2) * w * w + (2.0 * p1 - 2.0 * p2 + t1 + t2) * w * w * w
