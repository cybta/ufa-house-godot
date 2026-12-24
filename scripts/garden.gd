extends Node3D

const PLASTER := ["wall-f1-x+380--58", "wall-f1-x-1120--56", "wall-f1-y+20--67", "wall-f1-y-920--67"]
const LEAVES := ["leaf", "lime", "dark", "sage"]
const LOUNGE := {
	"ledgestone": Vector3(0,0,1.52), "coping": Vector3(.5,0,.95),
	"hearthTile": Vector3(.5,0,1.8), "linen": Vector3(.5,.5,.32),
	"louvers": Vector3(0,.5,1.0)
}

func surface(offset: Vector2, scale_m: float, tone: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/garden.gdshader")
	mat.set_shader_parameter("atlas", preload("res://textures/ground/garden.png"))
	mat.set_shader_parameter("quadrant", offset)
	mat.set_shader_parameter("scale_m", scale_m)
	mat.set_shader_parameter("tint", tone)
	return mat

func _ready() -> void:
	add_occluders()
	for pos: Vector3 in [Vector3(-17.10,.7,-11.26),Vector3(-21.01,.7,-8.09),Vector3(-18.925,.75,-9.38)]:
		var light := OmniLight3D.new()
		var hearth := pos.y > .72
		light.position = pos
		light.light_color = Color("ff843e" if hearth else "ffcf8e")
		light.light_energy = 1.65 if hearth else .48
		light.omni_range = 2.45 if hearth else 1.24
		light.distance_fade_enabled = true
		light.distance_fade_begin = 11
		light.distance_fade_length = 5
		add_child(light)
	# Keep the surveyed ground and perimeter colliders.
	get_node("../Fixed/land").hide()
	var exterior := surface(Vector2(.5,.5), 1.42, Color("f5f7fa"))
	var roof := surface(Vector2(.5,.5), 1.8, Color("35383c"))
	for mesh: MeshInstance3D in get_node("../Fixed/house").find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var base := mesh.mesh.surface_get_material(i)
			if base and base.resource_name in PLASTER:
				mesh.set_surface_override_material(i, exterior)
			elif mesh.name == "roof":
				mesh.set_surface_override_material(i, roof)
	var finishes := {}
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var crown := mesh.name.begins_with("Crown")
		if mesh.name.begins_with("Orchard blossom"):
			mesh.visibility_range_end = 15.0
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mesh.mesh.get_surface_count():
			var base := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if not base:
				continue
			var key := base.resource_name
			if crown and key in LEAVES:
				var leaf_key := "crown_" + key
				if not finishes.has(leaf_key):
					var leaves := ShaderMaterial.new()
					leaves.shader = preload("res://shaders/orchard.gdshader")
					leaves.set_shader_parameter("spray",preload("res://textures/ground/apple.png"))
					leaves.set_shader_parameter("tint",base.albedo_color)
					finishes[leaf_key] = leaves
				mesh.set_surface_override_material(i,finishes[leaf_key])
				continue
			if not finishes.has(key):
				var mat: StandardMaterial3D = base.duplicate()
				finishes[key] = mat
				if key in LEAVES:
					mat.albedo_texture = preload("res://textures/ground/apple.png")
					mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					mat.alpha_scissor_threshold = .38
					mat.cull_mode = BaseMaterial3D.CULL_DISABLED
					mat.backlight_enabled = true
					mat.backlight = Color(.34,.38,.2)
				elif key in ["lawn","meadow"]:
					finishes[key] = surface(Vector2.ZERO,1.8,mat.albedo_color)
					finishes[key].set_shader_parameter("lawn",true)
				elif key in LOUNGE:
					var tile: Vector3 = LOUNGE[key]
					var finish := surface(Vector2(tile.x,tile.y),tile.z,mat.albedo_color)
					finish.set_shader_parameter("atlas",preload("res://textures/ground/lounge.png"))
					finish.set_shader_parameter("board_uv",key == "louvers")
					finishes[key] = finish
				elif key == "stepLamp":
					mat.emission_enabled = true
					mat.emission = Color("ffe6b9")
					mat.emission_energy_multiplier = 3.0
				elif key in ["flame","core"]:
					var fire := ShaderMaterial.new()
					fire.shader = preload("res://shaders/hearth.gdshader")
					fire.set_shader_parameter("core",key == "core")
					finishes[key] = fire
					mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				elif key in ["larch","teak","chestnut"]:
					var board := surface(Vector2(0,.5),1.0,mat.albedo_color)
					board.set_shader_parameter("board_uv", true)
					finishes[key] = board
				elif key == "OrchardBark":
					# Keep the plugin's tangent-space relief and branch UVs.
					mat.albedo_color = Color("a39b92")
					mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				elif key in ["timber","oak","cedar"]:
					finishes[key] = surface(Vector2(0,.5),1.25,mat.albedo_color)
				elif key in ["gravel","sand","chips"]:
					finishes[key] = surface(Vector2(.5,0),1.2,mat.albedo_color)
				elif key in ["playMat","matEdge"]:
					finishes[key] = surface(Vector2(.5,.5),.75,mat.albedo_color)
				elif key in ["tile","paving","stone","slate"]:
					finishes[key] = surface(Vector2(.5,.5),1.6,mat.albedo_color)
				elif key == "glass":
					mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					mat.albedo_color = Color(.68,.86,.89,.21)
					mat.roughness = .12
			mesh.set_surface_override_material(i, finishes[key])

# Keep occluders inside opaque geometry. Use the actual wall triangles so the
# window and entrance openings stay clear for both main and reflection cameras.
func add_occluders() -> void:
	var walls: MeshInstance3D = get_node("../Fixed/house").find_child("F1", true, false)
	var points := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in walls.mesh.get_surface_count():
		var material := walls.mesh.surface_get_material(i)
		if not material or material.resource_name not in PLASTER:
			continue
		var arrays := walls.mesh.surface_get_arrays(i)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var start := points.size()
		if arrays[Mesh.ARRAY_INDEX] == null:
			for j in vertices.size():
				indices.append(start + j)
		else:
			for j in arrays[Mesh.ARRAY_INDEX]:
				indices.append(start + j)
		points.append_array((global_transform.affine_inverse() * walls.global_transform) * vertices)
	var shell := ArrayOccluder3D.new()
	shell.set_arrays(points, indices)
	var outside := OccluderInstance3D.new()
	outside.occluder = shell
	add_child(outside)
	# Stay between the metal skin and timber soffit.
	var canopy := QuadOccluder3D.new()
	canopy.size = Vector2(6.89, 6.08)
	var roof := OccluderInstance3D.new()
	roof.occluder = canopy
	roof.position = Vector3(-1.775, 2.92, 12.55)
	roof.rotation = Vector3(-PI / 2, 0, atan(.041))
	add_child(roof)
