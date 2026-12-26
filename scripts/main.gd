extends Node3D
## Scene-wide keys: H furniture, L lamps, N day/night, F floor tone, P entrance mirror/print, B guest bed.

@onready var furniture: Node3D = $Furniture
@onready var lamp_lights: Node3D = $Lamps/Lights
@onready var lighting: Lighting = $Lighting
@onready var entrance_mirror: Node3D = furniture.find_child("EntranceMirror")
@onready var entrance_print: Node3D = get_node_or_null("Furniture/EntrancePrint")

# Trial layout. Keep the authored guest room transforms for comparison.
@export var guest_bed_faces_closet := true
@export var settings_prefix := ""
@export var dark_floor_tint := Color.WHITE
@export_dir var tv_photo_directory := ""
var _guest_originals: Dictionary[Node3D, Transform3D] = {}
var _guest_socket_cover: Node3D

@export var floor_tone := "dark":
	get:
		return finishes.floor_id if finishes else floor_tone
var entrance_finish := "mirror"
var finishes: HouseFinishes

func _ready() -> void:
	setup_tv_albums()
	for part in ["wall", "bed", "bedding"]:
		var piece := furniture.get_node_or_null("guestBedroom-" + part) as Node3D
		if piece:
			_guest_originals[piece] = piece.transform
	setup_guest_room()
	set_guest_layout(guest_bed_faces_closet)
	set_render_scale(OS.get_environment("UFA_RENDER_SCALE").to_float())
	finishes = HouseFinishes.new(self)
	if entrance_mirror and entrance_print:
		set_entrance(Settings.read("entrance_finish", "mirror"))

func setup_tv_albums() -> void:
	if tv_photo_directory.is_empty():
		return
	var photos := ResourceLoader.list_directory(tv_photo_directory)
	photos.sort()
	if photos.is_empty():
		return
	for tv_name in ["livingTvStation", "OfficeTV"]:
		var tv := furniture.get_node_or_null(tv_name)
		if not tv:
			continue
		var screen := tv.find_child("Screen", true, false) as MeshInstance3D
		if screen:
			var album := Player.TvAlbum.new(screen, tv_photo_directory, photos)
			screen.add_child(album)
			$Player.tv_albums.append(album)

# Set by tools/run_game_67.cmd. The menus stay at full resolution.
func set_render_scale(scale_3d: float) -> void:
	if scale_3d > 0.0 and scale_3d < 1.0:
		get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		get_viewport().scaling_3d_scale = maxf(scale_3d, 0.5)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_B:
			# Keep the player outside both furniture footprints during the swap.
			var room := AABB(Vector3(-10.85, 0.6, 6.15), Vector3(2.75, 2.8, 2.7))
			if not _guest_originals.is_empty() and not room.grow(0.26).has_point($Player.position):
				set_guest_layout(not guest_bed_faces_closet)
		KEY_H: set_furniture(not furniture.visible)
		KEY_L: set_lamps(not lamp_lights.visible)
		KEY_N: lighting.toggle()
		KEY_F:
			var tones := finishes.floors.keys()
			finishes.set_floor(tones[(tones.find(finishes.floor_id) + 1) % tones.size()], true)
		KEY_P:
			if not entrance_mirror or not entrance_print:
				return
			set_entrance("print" if entrance_finish == "mirror" else "mirror")
			Settings.write("entrance_finish", entrance_finish)

func set_guest_layout(face_closet: bool) -> void:
	guest_bed_faces_closet = face_closet
	if _guest_socket_cover:
		_guest_socket_cover.visible = face_closet
	var turned := Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-10.85, 0.6, 7.5))
	for piece in _guest_originals:
		piece.transform = turned if face_closet else _guest_originals[piece]
		# Fit the 2.743 m decorative panel between the shorter wall's corners.
		if face_closet and piece.name == &"guestBedroom-wall":
			piece.scale.x = 0.97

func setup_guest_room() -> void:
	var bed := furniture.get_node_or_null("guestBedroom-bed") as Node3D
	var bedding := furniture.get_node_or_null("guestBedroom-bedding") as Node3D
	if bed and bedding:
		# The imported triangle meshes include the rug and overhanging duvet.
		# Give the solid frame and headboard their own walking collision.
		for piece: Node3D in [bed, bedding]:
			var imported := piece.get_node_or_null("Collision")
			if imported:
				imported.free()
		var body := StaticBody3D.new()
		body.name = "BedFrameCollision"
		bed.add_child(body)
		add_guest_bed_box(body, Vector3(1.56, 0.62, 2.17), Vector3(0, 0.31, 1.245))
		add_guest_bed_box(body, Vector3(1.66, 0.65, 0.15), Vector3(0, 0.895, 0.12))
	var socket := get_node_or_null("Fixed/Guest socket 1") as Node3D
	if socket:
		_guest_socket_cover = preload("res://scenes/guest_socket_cover.tscn").instantiate()
		furniture.add_child(_guest_socket_cover)
		_guest_socket_cover.global_position = socket.global_position

func add_guest_bed_box(body: StaticBody3D, size: Vector3, centre: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.position = centre
	shape.shape = box
	body.add_child(shape)

func set_floor(tone: String) -> void:
	finishes.set_floor(tone)

func set_entrance(finish: String) -> void:
	entrance_finish = finish
	entrance_mirror.visible = finish == "mirror"
	entrance_print.visible = finish == "print"

func set_furniture(on: bool) -> void:
	if not on:
		$Player.leave_seat()
	furniture.visible = on
	for shape: CollisionShape3D in furniture.find_children("*", "CollisionShape3D", true, false):
		shape.set_deferred("disabled", not on)

func set_lamps(on: bool) -> void:
	lamp_lights.visible = on
	if $Lamps.has_node("StairLights"):
		for light: Light3D in $Lamps/StairLights.find_children("*", "Light3D", true, false):
			light.visible = on
	for mesh: MeshInstance3D in $Lamps.find_children("*", "MeshInstance3D", true, false):
		var mat := mesh.get_active_material(0) as BaseMaterial3D
		if mat and mat.emission_enabled:
			mat.emission_energy_multiplier = 1.0 if on else 0.0
