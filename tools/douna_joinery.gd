extends RefCounted
## Section profiles for the apartment. All dimensions in this file are millimetres.
## A profile is a sequence of (inset, depth) pairs. Adjacent runs share the same
## corner coordinates, so the mitres close even on the smallest door.

const CASING_WIDTH := 78

var surface: SurfaceTool
var textured := false
var shade_recesses := false
var cache := {}

func begin(material: StandardMaterial3D, wood_uv := false) -> void:
	surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	# Painted panels and frames can be switched to wood in the materials panel.
	textured = wood_uv
	shade_recesses = material.vertex_color_use_as_albedo

func finish() -> ArrayMesh:
	surface.index()
	return surface.commit()

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, back := false,
		horizontal := false, face_depth := 0.0) -> void:
	var normal := (c - a).cross(b - a).normalized()
	surface.set_normal(-normal if back else normal)
	var points := [a,d,c,a,c,b] if back else [a,b,c,a,c,d]
	for p: Vector3 in points:
		# Subtle contact shading in grooves narrower than the shadow map can resolve.
		if shade_recesses:
			var shade := 1.0 - clampf((face_depth - absf(p.z)) * 0.025, 0, 0.3)
			surface.set_color(Color(shade,shade,shade))
		# The walnut image runs horizontally. Rails and stiles have different grain.
		if textured:
			var uv := Vector2(p.x,p.y) if horizontal else Vector2(p.y,p.x)
			var offset := Vector2(1175,90) if horizontal else Vector2(90,587.5)
			surface.set_uv((uv + offset + Vector2(0,p.z)) / Vector2(2350,1175))
		surface.add_vertex(p * 0.001)

func ring(r: Rect2, inset: float, z: float, open_bottom: bool) -> Array[Vector3]:
	var bottom := r.position.y if open_bottom else r.position.y + inset
	return [Vector3(r.position.x + inset,bottom,z),
			Vector3(r.position.x + inset,r.end.y - inset,z),
			Vector3(r.end.x - inset,r.end.y - inset,z),
			Vector3(r.end.x - inset,bottom,z)]

func mould(r: Rect2, profile: Array, face := 1, open_bottom := false, face_depth := 0.0) -> void:
	var previous := ring(r, profile[0], face * profile[1], open_bottom)
	for i in range(2,profile.size(),2):
		var current := ring(r, profile[i], face * profile[i+1], open_bottom)
		for edge in (3 if open_bottom else 4):
			var next := (edge + 1) % 4
			quad(previous[edge], previous[next], current[next], current[edge],
					face < 0, edge % 2 == 1, face_depth)
		previous = current

func field(r: Rect2, depth: float, face: int, horizontal := false) -> void:
	var corners := ring(r, 0, depth * face, false)
	quad(corners[0], corners[1], corners[2], corners[3], face < 0, horizontal)

func casing(width: float, height: float, jamb: float, depth: float, swing: int,
		paint: StandardMaterial3D) -> ArrayMesh:
	begin(paint, true)
	var d := depth / 2
	var opening := Rect2(-width / 2 + jamb, 0, width - 2 * jamb, height)
	# Rounded back band, stepped flat, ogee and fine bead along the reveal.
	for face: int in [-1,1]:
		mould(opening, [-CASING_WIDTH,d, -CASING_WIDTH,d+16, -77.6,d+17.5, -76.5,d+18.6, -75,d+19,
				-71,d+19, -70,d+18.7, -69.2,d+18, -69,d+17, -69,d+15,
				-67,d+15, -67,d+13, -28,d+13, -28,d+11.5, -26,d+11.5,
				-26,d+13, -25,d+14, -23,d+14, -21.5,d+13.5, -20.5,d+12.5,
				-19,d+10, -17.5,d+8.5, -15.5,d+7.5, -13,d+7, -11,d+7,
				-10.5,d+8.5, -9.5,d+9.5, -8,d+10, -6.5,d+9.5, -5.5,d+8.5,
				-5,d+7, -5,d, -2,d, -0.6,d-0.6, 0,d-2, 0,0], face, true, d+12)
	if swing != 0:
		# Stop against the closed leaf, including a small radius on its exposed edge.
		mould(opening, [0,d-56, 9,d-56, 11,d-55.4, 12,d-54, 12,d-41, 0,d-41], swing, true)
	return finish()

func door_panel(width: float, height: float, material: StandardMaterial3D) -> ArrayMesh:
	var key := [width,height,material]
	if cache.has(key):
		return cache[key]
	begin(material, true)
	var outer := Rect2(-width / 2,0,width,height)
	var stile := 108.0
	for face: int in [-1,1]:
		# Ease the four edges of the 40 mm leaf. Leave real openings for both fields.
		mould(outer, [0,0, 0,18, 0.3,19, 1,19.7, 2,20], face)
		for x: float in [-width / 2 + 2, width / 2 - stile]:
			field(Rect2(x,2,stile-2,height-4),20,face)
		var inner := width - 2 * stile
		for rail: Vector2 in [Vector2(2,148),Vector2(736,874),Vector2(height-108,height-2)]:
			field(Rect2(-inner/2,rail.x,inner,rail.y-rail.x),20,face,true)
		for span: Vector2 in [Vector2(148,736),Vector2(874,height-108)]:
			var r := Rect2(-inner/2,span.x,inner,span.y-span.x)
			# Quirk, rolled sticking, recessed groove and a gently raised centre.
			mould(r, [0,20, 1,19.8, 2,19, 2.5,17, 4,17, 4,20, 4.6,22,
					6,23.5, 8,24, 10,23.6, 11.6,22.4, 13,20, 14,17, 15,15,
					17,13.8, 19,13.3, 21,13.3, 21,11, 23,11, 23,8, 29,8,
					30,8.2, 49,15.5, 51,16, 54,16, 55,16.6, 56,17], face, false, 20)
			field(r.grow(-56),17,face)
	cache[key] = finish()
	return cache[key]

func skirting(length: float, paint: StandardMaterial3D) -> ArrayMesh:
	var key := snappedf(length,0.01)
	if cache.has(key):
		return cache[key]
	begin(paint)
	# Height and projection from the wall. The board runs along local X.
	var profile := [0,0, 0,15, 73,15, 74,14.7, 75,14, 75.5,12, 77.5,12,
			78,14, 79,15, 82,15, 83,14.8, 84,14, 85.5,12, 87.5,10,
			90,9, 93,8.8, 94,9.7, 95,11, 97,11.5, 99,11, 100.5,9.6,
			101,8, 101,0]
	var half := Vector3.RIGHT * length / 2
	for i in range(2,profile.size(),2):
		var a := Vector3(0,profile[i-2],profile[i-1])
		var b := Vector3(0,profile[i],profile[i+1])
		quad(a-half,b-half,b+half,a+half,false,false,15)
	cache[key] = finish()
	return cache[key]

func glazed_frame(width: float, height: float, paint: StandardMaterial3D) -> ArrayMesh:
	begin(paint, true)
	# Keep the deeper bottom rail and put the glass into a rebated frame.
	var glass := Rect2(-width/2+68,124,width-136,height-192)
	var outer := Rect2(-width/2,0,width,height)
	for face: int in [-1,1]:
		mould(outer, [0,0, 0,25, 0.5,26.5, 1.5,27.5, 3,28], face)
		var a := ring(outer,3,28*face,false)
		var b := ring(glass,-19,28*face,false)
		for i in 4:
			quad(a[i-1],a[i],b[i],b[i-1],face<0)
		mould(glass, [-19,28, -18,26, -16,26, -15,28, -13,28, -11,27.5,
				-9.5,26.5, -2,17, -0.5,14, 0,12, 0,5],face,false,28)
	return finish()


# Hardware is swept through circular or elliptical sections. The section normal
# rotates with the lever elbow. Profile breaks stay crisp around the turned rings.
const SEGMENTS := 32

func section(center: Vector3, angle: float, rx: float, ry: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	var across := Vector3(cos(angle),0,-sin(angle))
	for i in SEGMENTS:
		var theta := TAU * i / SEGMENTS
		points.append(center + across * rx * cos(theta) + Vector3.UP * ry * sin(theta))
	return points

func strip_normals(a: PackedVector3Array, b: PackedVector3Array) -> PackedVector3Array:
	var normals := PackedVector3Array()
	for i in SEGMENTS:
		var j := (i+1) % SEGMENTS
		var tangent := (a[j]-a[i-1]) + (b[j]-b[i-1])
		normals.append(tangent.cross(b[i]-a[i]).normalized())
	return normals

func link(a: PackedVector3Array, b: PackedVector3Array,
		start := PackedVector3Array(), end := PackedVector3Array()) -> void:
	if start.is_empty():
		start = strip_normals(a,b)
		end = start
	for i in SEGMENTS:
		var j := (i+1) % SEGMENTS
		if b[i] != b[j]:
			surface.set_normal(start[i])
			surface.add_vertex(a[i]*0.001)
			surface.set_normal(end[i])
			surface.add_vertex(b[i]*0.001)
			surface.set_normal(end[j])
			surface.add_vertex(b[j]*0.001)
		if a[i] != a[j]:
			surface.set_normal(start[i])
			surface.add_vertex(a[i]*0.001)
			surface.set_normal(end[j])
			surface.add_vertex(b[j]*0.001)
			surface.set_normal(start[j])
			surface.add_vertex(a[j]*0.001)

func turned(profile: Array, center := Vector3.ZERO) -> void:
	var prev := PackedVector3Array()
	for i in range(0,profile.size(),2):
		var radius: float = profile[i]
		var current := section(center + Vector3.BACK * profile[i+1],0,radius,radius)
		if i > 0:
			link(prev,current)
		prev = current

func handle(metal: StandardMaterial3D, grip: StandardMaterial3D, lock: bool) -> ArrayMesh:
	if cache.has(lock):
		return cache[lock]
	begin(metal)
	var rose := [25,0.6, 26,1.3, 26,5, 25.7,5.8, 25,6.4, 24.2,6.6, 0,6.6]
	turned(rose)
	turned([15,6.6, 15,8.2, 14.5,9, 12,9.5, 12,14, 11,15, 0,15])
	if lock:
		turned(rose,Vector3.DOWN*86)
		turned([10,6.6, 10,7.3, 9.5,8, 0,8],Vector3.DOWN*86)
	var mesh := finish()
	begin(grip)
	turned([25,-0.5, 25,1.2])
	turned([23.5,6.6, 23.5,7, 23,7.5, 15,7.5])
	if lock:
		turned([25,-0.5, 25,1.2],Vector3.DOWN*86)
		turned([23.5,6.6, 23.5,7, 23,7.5, 10,7.5],Vector3.DOWN*86)
		field(Rect2(-1.3,-92,2.6,12),8.2,1)
	var path: Array[PackedVector3Array] = [section(Vector3(0,0,14),0,10,10)]
	for i in 13:
		var angle := PI / 2 * i / 12
		var center := Vector3(17*(1-cos(angle)),0,36+17*sin(angle))
		path.append(section(center,angle,10,10))
	# Slight swell at the neck, flattened grip and a rounded return at the tip.
	for p: Vector3 in [Vector3(32,10.7,11.3),Vector3(54,10,11.5),Vector3(109,8.2,9.6),
			Vector3(121,8,9.2),Vector3(124,7.6,8.7),Vector3(126,6.3,7.3),
			Vector3(127.5,4,4.7),Vector3(128,0,0)]:
		path.append(section(Vector3(p.x,0,53),PI/2,p.y,p.z))
	# Blend normals across the lever elbow while keeping the turned collars crisp.
	var start := strip_normals(path[0],path[1])
	for i in range(1,path.size()):
		var end := strip_normals(path[i-1],path[i])
		if i+1 < path.size():
			var next := strip_normals(path[i],path[i+1])
			for j in SEGMENTS:
				end[j] = (end[j]+next[j]).normalized()
		else:
			end.fill(Vector3.RIGHT)
		link(path[i-1],path[i],start,end)
		start = end
	surface.index()
	surface.commit(mesh)
	cache[lock] = mesh
	return mesh

func hinge(metal: StandardMaterial3D, grip: StandardMaterial3D) -> ArrayMesh:
	if cache.has("hinge"):
		return cache.hinge
	begin(metal)
	turned([0,-44, 4,-44, 5,-43, 5.5,-42, 5.5,-40, 4.8,-39, 4.8,39,
			5.5,40, 5.5,42, 5,43, 4,44, 0,44])
	var mesh := finish()
	begin(grip)
	for offset: float in [-39,-12,15]:
		turned([4.8,0, 5.6,0.6, 5.6,23.4, 4.8,24],Vector3.BACK*offset)
	surface.index()
	surface.commit(mesh)
	cache.hinge = mesh
	return mesh

