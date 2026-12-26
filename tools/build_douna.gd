extends "res://tools/house_builder.gd"
# Rebuild with Godot 4.8 --headless -s res://tools/build_douna.gd.
# Plan dimensions in millimetres, X right and Z down the page.
# Fit-out, lights and camera positions use Godot metres.

const HEIGHT := 2.8
const DOOR_TOP := 2.13
const HALL_EAST := 5860 # mm, continuous past the balcony bedroom door
const SILL := 0.79
const HEAD := 2.34
const EAST_WALL_DEPTH := 0.34
const TRACK_DEPTH := 0.124
const BALCONY_JAMB := 46 # mm
const LINEN := "89410917"
const N := Vector3.FORWARD
const S := Vector3.BACK
const W := Vector3.LEFT
const E := Vector3.RIGHT

var shell: Node3D
var trim: Node3D
var doors: Node3D
var windows: Node3D
var structure: StaticBody3D
var joinery := preload("res://tools/douna_joinery.gd").new()
var defaults := {}
var ivory := finish("Fitted joinery", "#f4efe5")
var bronze := finish("Bronze", "#785536", 0.32, 0.63)
var enamel := finish("Satin ivory", "#eee7da", 0.36)
var brass := finish("Brushed brass", "#c89d60", 0.29, 0.7)
var blackened := finish("Blackened bronze", "#433a34", 0.34, 0.42)
var graphite := finish("Graphite", "#373737", 0.37, 0.45)
var plaster := finish("Plaster", "#f5f2eb")
var concrete := finish("Limestone", "#c5beb0")
var glass := finish("Clear glazing", "#b2dbec", 0.09)
var timber := finish("Walnut", "#e0c3a6", 0.43)
var boxes := {}

func _init() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/scene.json"))
	house = Node3D.new()
	house.name = "DounaHouse"
	house.set_script(load("res://scripts/main.gd"))
	house.settings_prefix = "douna_"
	house.floor_tone = "light"
	house.dark_floor_tint = Color("#936f5d")
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.13
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	timber.albedo_texture = load("res://textures/hall/walnut.jpg")
	enamel.vertex_color_use_as_albedo = true
	timber.vertex_color_use_as_albedo = true
	add_lighting()
	shell = add(Node3D.new(), "house", add(Node3D.new(), "Fixed"))
	trim = add(Node3D.new(), "Joinery")
	structure = add(StaticBody3D.new(), "Structure", shell)
	doors = add(Node3D.new(), "Doors")
	windows = add(Node3D.new(), "Windows")
	slabs()
	plan()
	openings()
	exterior()
	add_lamps()
	living_room()
	add_player()
	var player: Player = house.get_node("Player")
	player.position = Vector3(5.03, 0.015, 1.32)
	player.rotation.y = PI
	player.get_node("Camera").rotation.x = -0.19
	var walls: Walls = add(Walls.new(), "Walls")
	walls.defaults = defaults
	walls.settings_key = "douna_walls"
	walls.area_note = "Net wall faces, including small rooms. Openings deducted."
	var tour: Tour = add(Tour.new(), "Tour")
	tour.tour_file = "res://data/douna_tours.json"
	add(Tools.new(), "Tools")
	var scene := PackedScene.new()
	var result := scene.pack(house)
	if result == OK:
		result = ResourceSaver.save(scene, "res://scenes/douna_house.tscn")
	if result != OK:
		push_error(error_string(result))
	else:
		print("Saved douna_house.tscn with %d wall faces" % defaults.size())
	house.free()
	quit(result)

func finish(label: String, tint: String, rough := 0.72, metal := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = label
	mat.albedo_color = Color(tint)
	mat.roughness = rough
	mat.metallic = metal
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat

func piece(parent: Node, label: String, mesh: Mesh, pos := Vector3.ZERO) -> MeshInstance3D:
	var node: MeshInstance3D = add(MeshInstance3D.new(), label, parent)
	node.mesh = mesh
	node.position = pos
	return node

func box(parent: Node, label: String, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var library: Dictionary = boxes.get_or_add(mat, {})
	if not library.has(size):
		var mesh := BoxMesh.new()
		mesh.size = size
		mesh.material = mat
		library[size] = mesh
	return piece(parent, label, library[size], pos)

func solid(pos: Vector3, size: Vector3) -> void:
	add_box(structure, size, Transform3D(Basis.IDENTITY, pos))

func slabs() -> void:
	# Keep boards aligned across the wings, ending under the balcony tracks.
	var oak := finish("tiles-house-wood", "#ffffff", 0.45)
	oak.albedo_texture = load("res://textures/floors/house-wood-light-color.jpg")
	oak.resource_local_to_scene = true
	var floor_mesh := SurfaceTool.new()
	floor_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	floor_mesh.set_material(oak)
	var roof := add(Node3D.new(), "Roof", shell)
	for rect: Rect2 in [Rect2(4.01, -0.18, 8.18, 7.2),
			Rect2(-0.34, 7.02, 10.74, 3.675), Rect2(10.4, 7.02, 1.79, 0.36)]:
		var boards := rect.size - Vector2(EAST_WALL_DEPTH - TRACK_DEPTH, 0)
		for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE,
				Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
			var p := rect.position + boards * corner
			floor_mesh.set_uv(p / Vector2(2.76, 2.47))
			floor_mesh.set_normal(Vector3.UP)
			floor_mesh.add_vertex(Vector3(p.x, 0, p.y))
		var c := rect.get_center()
		var base := Vector3(c.x, -0.096, c.y)
		var size := Vector3(rect.size.x, 0.19, rect.size.y)
		box(shell, "Foundation", base, size, concrete)
		solid(base + Vector3.UP * 0.001, size)
		var cap := Vector3(c.x, HEIGHT + 0.095, c.y)
		box(roof, "Ceiling", cap, size, plaster)
		solid(cap, size)
	piece(shell, "Laminate", floor_mesh.commit())

func plan() -> void:
	# Face, plane coordinate, span, then cuts [start, end, bottom, top].
	# Two openings without a door symbol are left as cased passageways.
	var entry := [[4530,5530,0,DOOR_TOP]]
	var upper := [6040,6930,0,DOOR_TOP]
	var arch := [9940,11260,0,2.4]
	var passage := [[3810,4890,0,2.4]]
	var middle := [[3900,4690,0,DOOR_TOP]]
	var small := [6720,7340,0,DOOR_TOP]
	var narrow := [8010,8790,0,DOOR_TOP]
	var lower := [[7390,8270,0,DOOR_TOP]]
	var store := [[4670,5350,0,DOOR_TOP]]
	var win_a := [1100,2900,SILL,HEAD]
	var side_balcony := [4180,5870,0,HEAD]
	var win_c := [[8050,9850,SILL,HEAD]]
	var bedroom_balcony := [[8580,10240,0,HEAD]]

	wall("LivingNorth", S, 0, 6040,11850)
	wall("LivingEast", W, 11850, 0,3430, [win_a])
	wall("LivingSouth", N, 3430, 6040,11850, [upper,arch])
	wall("LivingWest", E, 6040, 0,3430)
	wall("DiningNorth", S, 3600, 9120,11850, [arch])
	wall("DiningEast", W, 11850, 3600,7020, [side_balcony])
	wall("DiningSouth", N, 7020, 9120,11850)
	wall("DiningWest", E, 9120, 3600,7020, middle)

	wall("Entry", S, 3600, 4200,HALL_EAST, entry)
	wall("HallWest", E, 4200, 3600,8510, lower)
	wall("HallEast", W, HALL_EAST, 3600,8510, passage + lower)
	wall("HallEnd", N, 8510, 4200,HALL_EAST, store)
	wall("LobbyNorth", S, 3600, 6040,9020, [upper])
	wall("LobbyWest", E, 6040, 3600,4890, passage)
	wall("LobbyEast", W, 9020, 3600,4890, middle)
	wall("LobbySouth", N, 4890, 6040,9020, [small,narrow])

	wall("SmallNorth", S, 4970, 6040,7910, [small])
	wall("SmallEast", W, 7910, 4970,7020)
	wall("SmallSouth", N, 7020, 6040,7910)
	wall("SmallWest", E, 6040, 4970,7020)
	wall("WCFront", S, 4970, 8010,9020, [narrow])
	wall("WCEast", W, 9020, 4970,7020)
	wall("WCBack", N, 7020, 8010,9020)
	wall("WCWest", E, 8010, 4970,7020)

	wall("GuestNorth", S, 7200, 0,4010)
	wall("GuestEast", W, 4010, 7200,10630, lower)
	wall("GuestSouth", N, 10630, 0,4010)
	wall("GuestWest", E, 0, 7200,10630, win_c)
	wall("StoreNorth", S, 8590, 4200,5840, store)
	wall("StoreEast", W, 5840, 8590,10630)
	wall("StoreSouth", N, 10630, 4200,5840)
	wall("StoreWest", E, 4200, 8590,10630)
	wall("BedroomNorth", S, 7200, 6040,10060)
	wall("BedroomEast", W, 10060, 7200,10640, bedroom_balcony)
	wall("BedroomSouth", N, 10640, 6040,10060)
	wall("BedroomWest", E, 6040, 7200,10640, lower)

	# Enclosed landing outside the original entrance, flush with the upper room.
	wall("LandingNorth", S, 0, 4200,5860)
	wall("LandingWest", E, 4200, 0,3430)
	wall("LandingEast", W, 5860, 0,3430)
	wall("FrontDoor", N, 3430, 4200,5860, entry)
	wall("FrontWest", W, 4010, -180,7020, [], true)
	wall("UpperNorth", N, -180, 4010,12190, [], true)
	wall("UpperEast", E, 12190, -180,7380, [win_a,side_balcony], true)
	wall("BayReturn", S, 7380, 10400,12190, [], true)
	wall("LowerEast", E, 10400, 7380,10695, bedroom_balcony, true)
	wall("Rear", S, 10695, -340,10400, [], true)
	wall("LowerWest", W, -340, 7020,10695, win_c, true)
	wall("LowerNorth", N, 7020, -340,4010, [], true)

func jamb_mm(width_mm: int) -> int:
	return 18 if width_mm < 700 else 27

func wall(id: String, face: Vector3, plane: int, start: int, end: int, cuts := [], facade := false) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(plaster)
	var origin := face.abs() * (plane * 0.001)
	var inside := not facade
	var cursor := start
	var last_trim := 0
	for cut: Array in cuts:
		# Skirting ends against the outer casing, not underneath its moulding.
		var jamb := BALCONY_JAMB if cut[3] == HEAD else jamb_mm(cut[1]-cut[0])
		var casing := 0 if cut[2] > 0 else joinery.CASING_WIDTH - jamb
		panel(surface, origin, face, cursor, cut[0], 0, HEIGHT, inside, last_trim, casing)
		panel(surface, origin, face, cut[0], cut[1], 0, cut[2], inside)
		panel(surface, origin, face, cut[0], cut[1], cut[3], HEIGHT, inside)
		cursor = cut[1]
		last_trim = casing
	panel(surface, origin, face, cursor, end, 0, HEIGHT, inside, last_trim, 0)
	var mesh := piece(shell, id, surface.commit())
	mesh.set_meta("wall_0", id)
	mesh.set_meta("facade", facade)
	mesh.set_surface_override_material(0, load("res://materials/finish-%s.tres" % LINEN))
	defaults[id] = LINEN

func panel(surface: SurfaceTool, origin: Vector3, face: Vector3, a: int, b: int,
		low: float, high: float, inside: bool, trim_start := 0, trim_end := 0) -> void:
	if a >= b or low >= high:
		return
	var right := Vector3.UP.cross(face)
	var span := right.abs() * ((b - a) * 0.001)
	var center := origin + right.abs() * ((a + b) * 0.0005)
	for uv: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE,
			Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
		var point := center + right * span.length() * (uv.x - 0.5)
		point.y = lerpf(high, low, uv.y)
		var metres := Vector2(point.dot(right), HEIGHT - point.y)
		surface.set_uv(metres)
		surface.set_uv2(metres)
		surface.set_normal(face)
		surface.add_vertex(point)
	solid(center + Vector3.UP * ((low + high) / 2) - face * 0.012,
			span + Vector3.UP * (high - low) + face.abs() * 0.024)
	var length := b - a - trim_start - trim_end
	if inside and low == 0 and length > 0:
		var pos := center + right.abs() * ((trim_start - trim_end) * 0.0005)
		var board := piece(trim, "Skirting", joinery.skirting(length, enamel), pos)
		board.basis = Basis(right, Vector3.UP, face)

func openings() -> void:
	# Positive swing opens towards +Z, or -X when the jamb runs north/south.
	door("Entry", 4530,5530, 3430,3600, false, true, -1)
	door("Living", 6040,6930, 3430,3600, false, false, -1)
	door("Dining", 3900,4690, 9020,9120, true, true, -1)
	door("Small", 6720,7340, 4890,4970, false, true, 1)
	door("Compartment", 8010,8790, 4890,4970, false, false, 1)
	door("Guest", 7390,8270, 4010,4200, true, true, 1)
	door("Bedroom", 7390,8270, HALL_EAST,6040, true, true, -1)
	door("Store", 4670,5350, 8510,8590, false, true, 1)
	door("Passage", 3810,4890, HALL_EAST,6040, true, false, 0)
	door("Arch", 9940,11260, 3430,3600, false, false, 0)
	window("Living", 11850,12190, 1100,2900)
	balcony_doors("SideBalcony", 11850,12190, 4180,5870)
	window("Guest", -340,0, 8050,9850)
	balcony_doors("BedroomBalcony", 10060,10400, 8580,10240)

func door(id: String, a: int, b: int, near: int, far: int, vertical: bool, hinge_right: bool, swing: int) -> void:
	var frame: Node3D = add(Node3D.new(), id, doors)
	var center := (a + b) * 0.0005
	var mid := (near + far) * 0.0005
	frame.position = Vector3(mid, 0, center) if vertical else Vector3(center, 0, mid)
	frame.rotation.y = -PI / 2 if vertical else 0.0
	var depth := (far - near) * 0.001
	var width := (b - a) * 0.001
	var top := DOOR_TOP if swing else 2.4
	var jamb := jamb_mm(b - a)
	piece(frame, "Casing", joinery.casing(b-a, top*1000 - 27, jamb, far-near, swing, enamel))
	if not swing:
		return
	var sign_x := -1 if hinge_right else 1
	var span := width - 2 * (jamb * 0.001 + 0.004)
	# Pivot at the exposed hinge barrel so the leaf clears the casing as it turns.
	var leaf: Door = add(Door.new(), "Leaf", frame)
	leaf.hinge = -sign_x * swing
	leaf.position = Vector3(-sign_x * span / 2, 0, swing * (depth / 2 + 0.004))
	var middle := Vector3(sign_x * span / 2, 1.055, -swing * 0.024)
	var body: AnimatableBody3D = add(AnimatableBody3D.new(), "Body", leaf)
	body.sync_to_physics = false
	add_box(body, Vector3(span, 2.088, 0.04), Transform3D(Basis.IDENTITY, middle))
	var stain := timber if id == "Entry" else enamel
	piece(leaf, "Door", joinery.door_panel(span * 1000, 2088, stain),
			Vector3(middle.x,0.011,middle.z))
	fittings(leaf, sign_x, span, middle.z, 0.02, 0.063, true)
	var edge := Vector3(sign_x * span, 1.004, middle.z)
	box(leaf, "LatchPlate", edge, Vector3(0.002,0.153,0.022), brass)
	box(leaf, "Latch", edge + E * sign_x * 0.002, Vector3(0.003,0.022,0.014), blackened)
	var strike := leaf.position + edge + E * sign_x * 0.0035
	box(frame, "StrikePlate", strike, Vector3(0.002,0.105,0.04), brass)
	box(frame, "Keeper", strike - E * sign_x * 0.001, Vector3(0.001,0.03,0.016), blackened)

func fittings(leaf: Door, sign_x: int, span: float, z: float, half_depth: float,
		backset: float, lock: bool) -> void:
	for y: float in [0.23,1.055,1.875]:
		var pin := piece(leaf, "Hinge", joinery.hinge(brass, blackened), Vector3(0,y,0))
		pin.rotation.x = PI / 2
	for face: int in [-1,1]:
		var handle := Vector3(sign_x * (span - backset),1.004,z + face * half_depth)
		var lever := piece(leaf, "Lever", joinery.handle(brass, blackened, lock), handle)
		# Mirroring about X keeps the lock below the lever on both sides.
		lever.basis = Basis(-sign_x * E, Vector3.UP, face * S)

func balcony_doors(id: String, x0: int, x1: int, start: int, end: int) -> void:
	# Local +Z faces the room. Only the left panel swings inward.
	var frame: Node3D = add(Node3D.new(), id, doors)
	frame.position = Vector3(x0 * 0.001, 0, (start + end) * 0.0005)
	frame.rotation.y = -PI / 2
	var width := (end - start) * 0.001
	var depth := (x1 - x0) * 0.001
	var jamb := BALCONY_JAMB * 0.001
	var span := width / 2 - jamb - 0.006
	var height := HEAD - jamb - 0.024
	piece(frame, "Casing", joinery.casing(end-start, (HEAD-jamb)*1000, BALCONY_JAMB,
			x1-x0, 0, enamel), Vector3(0,0,-depth/2))
	box(frame, "Threshold", Vector3(0,0.008,-TRACK_DEPTH / 2), Vector3(width-2*jamb,0.016,TRACK_DEPTH), graphite)
	# Continue the balcony finish flush from the outer wall to the door track.
	var apron := PlaneMesh.new()
	apron.size = Vector2(width, depth - TRACK_DEPTH)
	apron.material = concrete
	piece(frame, "BalconyApron", apron, Vector3(0,0,-(depth + TRACK_DEPTH) / 2))
	for side: int in [-1,1]:
		var post := Vector3(side * (width - jamb) / 2, (HEAD - jamb) / 2, -depth / 2)
		var size := Vector3(jamb,HEAD - jamb,depth)
		add_box(structure, size, frame.transform * Transform3D(Basis.IDENTITY, post))
		var leaf: Node3D
		var body: StaticBody3D
		if side < 0:
			var moving := Door.new()
			moving.hinge = -1
			leaf = add(moving, "Left", frame)
			var swing_body := AnimatableBody3D.new()
			swing_body.sync_to_physics = false
			body = add(swing_body, "Body", leaf)
		else:
			leaf = add(Node3D.new(), "Right", frame)
			body = add(StaticBody3D.new(), "Body", leaf)
		# The pivot sits just inside the room, clear of the jamb during the swing.
		leaf.position = Vector3(side * (span + 0.002),0.02,0.004)
		var mid := Vector3(-side * span / 2,height / 2,-0.032)
		add_box(body, Vector3(span,height,0.056), Transform3D(Basis.IDENTITY, mid))
		piece(leaf, "Sash", joinery.glazed_frame(span*1000, height*1000, enamel), Vector3(mid.x,0,mid.z))
		var pane := box(leaf, "Glass", mid + Vector3.UP * 0.028, Vector3(span - 0.136,height - 0.192,0.012), glass)
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if leaf is Door:
			fittings(leaf, -side, span, mid.z, 0.028, 0.034, false)

func window(id: String, x0: int, x1: int, start: int, end: int) -> void:
	var group: Node3D = add(Node3D.new(), id, windows)
	var width := (end - start) * 0.001
	var mid := (start + end) * 0.0005
	var depth := (x1 - x0) * 0.001
	var height := HEAD - SILL
	group.position = Vector3((x0 + x1) * 0.0005, (SILL + HEAD) / 2, mid)
	box(group, "Sill", Vector3(0,-height / 2 + 0.016,0), Vector3(depth + 0.094,0.032,width + 0.07), ivory)
	box(group, "Head", Vector3(0,height / 2 - 0.005,0), Vector3(depth,0.01,width), plaster)
	for s: int in [-1,1]:
		box(group, "Reveal", Vector3(0,0,s * (width / 2 - 0.005)), Vector3(depth,height,0.01), plaster)
		box(group, "Frame", Vector3(0,0,s * (width / 2 - 0.044)), Vector3(0.112,height,0.073), ivory)
		box(group, "Rail", Vector3(0,s * (height / 2 - 0.055),0), Vector3(0.112,0.088,width - 0.04), ivory)
		box(group, "Latch", Vector3(-0.078 if x0 > 0 else 0.078, -0.07, s * 0.037),
				Vector3(0.042,0.142,0.014), graphite)
		var pane := box(group, "Glass", Vector3(0,0,s * width / 4),
				Vector3(0.008,height - 0.16,width / 2 - 0.1), glass)
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box(group, "Mullion", Vector3.ZERO, Vector3(0.12,height,0.104), ivory)
	solid(group.position, Vector3(0.11,height,width))


func exterior() -> void:
	var site := add(Node3D.new(), "Site")
	balcony(site, [Vector2(12.19,3.565), Vector2(12.68,3.565), Vector2(13.175,4.11),
			Vector2(13.175,6.66), Vector2(12.67,7.095), Vector2(12.19,7.095)])
	balcony(site, [Vector2(10.4,7.445), Vector2(11.37,7.445), Vector2(11.37,10.5), Vector2(10.4,10.5)])

func balcony(parent: Node, points: Array) -> void:
	# Both footprints are convex. Use the same perimeter for the deck and parapet.
	var top := PackedVector3Array()
	var deck := SurfaceTool.new()
	deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	deck.set_material(concrete)
	for point: Vector2 in points:
		top.append(Vector3(point.x,0,point.y))
	var drop := Vector3.DOWN * 0.17
	for i in range(1, top.size() - 1):
		for p in [top[0],top[i],top[i+1],top[0]+drop,top[i+1]+drop,top[i]+drop]:
			deck.add_vertex(p)
	for i in top.size():
		var a := top[i-1]
		var b := top[i]
		for p in [a+drop,b+drop,b,a+drop,b,a]:
			deck.add_vertex(p)
	deck.generate_normals()
	var slab := piece(parent, "BalconyFloor", deck.commit())
	var collision := CollisionShape3D.new()
	collision.shape = slab.mesh.create_convex_shape()
	add(collision, "BalconyFloor", structure)
	for i in range(1, points.size()):
		var d: Vector2 = points[i] - points[i-1]
		var mid: Vector2 = (points[i] + points[i-1]) / 2
		var size := Vector3(d.length() + 0.049,0.9,0.13)
		var panel := box(parent, "Parapet", Vector3(mid.x,0.28,mid.y), size, concrete)
		panel.rotation.y = -d.angle()
		add_box(structure, size, panel.transform)
		box(parent, "Cap", Vector3(mid.x,0.747,mid.y),
				Vector3(size.x,0.034,0.16), graphite).rotation.y = panel.rotation.y

func add_lighting() -> void:
	var controller: Lighting = add(Lighting.new(), "Lighting")
	controller.latitude = 55.753113
	controller.longitude = 37.884673
	controller.utc_offset_minutes = 180
	var world: WorldEnvironment = add(WorldEnvironment.new(), "WorldEnvironment", controller)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.ssao_light_affect = 1.0
	world.environment = env
	var sun: DirectionalLight3D = add(DirectionalLight3D.new(), "Sun", controller)
	sun.light_color = Color("#fff2df")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0

func add_lamps() -> void:
	var lamps := add(Node3D.new(), "Lamps")
	var lights := add(Node3D.new(), "Lights", lamps)
	var diffuser := finish("Opal glass", "#ffedce")
	diffuser.emission_enabled = true
	diffuser.emission = Color("#ffdaae")
	var rim := CylinderMesh.new()
	rim.top_radius = 0.17
	rim.bottom_radius = 0.17
	rim.height = 0.056
	rim.material = bronze
	var disc := CylinderMesh.new()
	disc.top_radius = 0.152
	disc.bottom_radius = 0.152
	disc.height = 0.018
	disc.material = diffuser
	for p: Vector2 in [Vector2(5.03,1.71),Vector2(7.6,1.71),Vector2(10.44,1.71),Vector2(10.48,5.31),
			Vector2(5.03,4.57),Vector2(5.03,7.17),Vector2(7.54,4.245),Vector2(6.97,6),
			Vector2(8.52,6),Vector2(2,8.92),Vector2(5.02,9.61),Vector2(8.05,8.92)]:
		var mount := Vector3(p.x, HEIGHT - 0.028, p.y)
		piece(lamps, "Rim", rim, mount)
		piece(lamps, "Diffuser", disc, mount - Vector3.UP * 0.034)
		var light: OmniLight3D = add(OmniLight3D.new(), "CeilingLight", lights)
		light.position = mount - Vector3.UP * 0.25
		light.light_color = Color("#ffdfb8")
		light.light_energy = 1.5
		light.light_specular = 0.18
		light.omni_range = 4.3
		light.omni_attenuation = 1.38
		light.shadow_enabled = true
		light.shadow_bias = 0.035

func living_room() -> void:
	var furniture := add(Node3D.new(), "Furniture")
	for item: Dictionary in data.furniture:
		var model := item.duplicate()
		match item.name:
			"livingSofa":
				model.position = [8.44,0,0.46]
				model.rotation = [0,0,0]
			"livingTvStation":
				model.position = [8.44,0,3.429]
			"diningSet":
				model.position = [10.95,0,1.77]
				model.rotation = [0,PI / 2,0]
			_:
				continue
		add_model(model, furniture)
		if item.name == "diningSet":
			furniture.get_node("diningSet").set_meta("seat_from_open_side", true)
	var artwork := finish("Hill study", "#ffffff")
	artwork.albedo_texture = load("res://textures/hall/paintings.png")
	box(furniture, "Frame", Vector3(8.44,1.58,0.022), Vector3(1.88,1.26,0.044), timber)
	var print_mesh := QuadMesh.new()
	print_mesh.size = Vector2(1.84,1.22)
	print_mesh.material = artwork
	piece(furniture, "Hills", print_mesh, Vector3(8.44,1.58,0.046))

