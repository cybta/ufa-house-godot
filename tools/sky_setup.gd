# Makes the Sky3D node for main.tscn. Used by build_scene.gd.
# Sky3D's own clock stays off: scripts/lighting.gd sets the time and the sun.

static func make() -> Sky3D:
	var sky := Sky3D.new()
	sky.name = "Sky3D"
	var dome := SkyDome.new()
	sky.sky = dome # Sky3D passes the environment on to it
	sky.environment = make_environment()
	sky.camera_attributes = CameraAttributesPractical.new()
	sky.fog_enabled = false
	sky.night_ambient_boost = false
	sky.sky_contribution = Lighting.SKY_SHARE

	# The sun must be the first light: the sky shader reads it as LIGHT0
	var sun := make_light("SunLight")
	sun.look_at_from_position(Vector3(12, 16, 9), Vector3.ZERO)
	sky.add_child(sun)
	sky.add_child(make_light("MoonLight"))

	dome.name = "SkyDome"
	dome.fog_visible = false
	dome.sun_light_color = Color("#fff2de")
	dome.sun_horizon_light_color = Lighting.SUNSET_LIGHT
	dome.moon_light_color = Color("#b9c9ff")
	dome.moon_light_energy = Lighting.MOON_ENERGY
	sky.add_child(dome)

	var clock := TimeOfDay.new()
	clock.name = "TimeOfDay"
	clock.editor_time_enabled = false
	clock.game_time_enabled = false
	clock.latitude = deg_to_rad(Sun.LAT)
	clock.longitude = deg_to_rad(Sun.LON)
	clock.utc = Sun.UTC_OFFSET_MIN / 60.0
	clock.year = Lighting.DAY.year
	clock.month = Lighting.DAY.month
	clock.day = Lighting.DAY.day
	clock.current_time = Lighting.DAY.minutes / 60.0
	clock.dome_path = NodePath("../SkyDome")
	sky.add_child(clock)
	return sky

static func make_light(light_name: String) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.name = light_name
	light.shadow_enabled = true
	light.shadow_bias = 0.03
	light.shadow_normal_bias = 1.0
	light.shadow_blur = 1.0
	light.directional_shadow_max_distance = 50.0
	light.directional_shadow_blend_splits = true
	return light

static func make_environment() -> Environment:
	var material := ShaderMaterial.new()
	material.shader = load(Sky3D.SKY_SHADER)
	var sky := Sky.new()
	sky.sky_material = material
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_REALTIME # the clouds move
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_agx_contrast = 1.15
	env.ssao_enabled = true
	env.ssao_radius = 1.0
	env.ssao_light_affect = 1.0
	env.ssao_detail = 0.0 # fine detail blotches the 2 mm gaps between cabinet doors
	env.glow_enabled = true
	env.glow_hdr_threshold = 4.0
	env.glow_intensity = 0.4
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	return env
