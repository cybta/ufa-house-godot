class_name Lighting
extends Node3D
## Daylight for the house's location. Sky3D draws the sky, moon, stars and clouds; the sun's
## position comes from Sun, which also knows how the plan is turned from north.
## The game follows the house's local time until another time is chosen.

# Fixed times for videos and for the pictures compared with the web app
const DAY := {"year": 2026, "month": 5, "day": 10, "minutes": 684} # sun 47 degrees up, south-east
const NIGHT := {"year": 2026, "month": 12, "day": 24, "minutes": 60} # high full moon
const SUNSET_TINT := Color(0.98, 0.635, 0.463)
const LOW_SUN_TINT := Color(1.0, 0.88, 0.97)
const SUNSET_LIGHT := Color("#ff9e57")
const LOW_SUN_LIGHT := Color("#ffdcb0")
const LIVE_SECONDS := 5.0 # how often the real time is read

const SUN_ENERGY := 1.02
const MOON_ENERGY := 0.1
# Light bounced around the rooms. Sky3D has none, and without it the ceilings turn dark blue.
const SKY_SHARE := 0.4 # the rest is the bounce colour
const DAY_BOUNCE := Color("#d4d5d4")
const NIGHT_BOUNCE := Color("#5a5048")
const DAY_AMBIENT := 1.0
const NIGHT_AMBIENT := 0.35

@export var latitude := Sun.LAT
@export var longitude := Sun.LON
@export var utc_offset_minutes := Sun.UTC_OFFSET_MIN

var live := true
var elevation := 0.0 # of the sun, degrees

var _since_update := 0.0

@onready var sky: Sky3D = get_node_or_null("Sky3D")
@onready var dome: SkyDome = get_node_or_null("Sky3D/SkyDome")
@onready var clock: TimeOfDay = get_node_or_null("Sky3D/TimeOfDay")
@onready var environment: Environment = sky.environment if sky else $WorldEnvironment.environment

func _ready() -> void:
	if clock:
		clock.latitude = deg_to_rad(latitude)
		clock.longitude = deg_to_rad(longitude)
		clock.utc = utc_offset_minutes / 60.0
	go_live()

func _process(delta: float) -> void:
	_since_update += delta
	if live and _since_update >= LIVE_SECONDS:
		go_live()

## Follow the real date and time at this house.
func go_live() -> void:
	live = true
	_since_update = 0.0
	var now := Sun.now(utc_offset_minutes)
	use(now, now.minutes + now.seconds / 60.0)

func set_time(date: Dictionary, minutes: float) -> void:
	live = false
	use(date, minutes)

func apply(id: String) -> void:
	var moment: Dictionary = NIGHT if id == "night" else DAY
	set_time(moment, moment.minutes)

## N key: night by day and day by night, then back to the real time.
func toggle() -> void:
	if live:
		apply("night" if elevation > 0.0 else "day")
	else:
		go_live()

func solar_position(date: Dictionary, minutes: float) -> Dictionary:
	return Sun.at(date, minutes, latitude, longitude, utc_offset_minutes)

func use(date: Dictionary, minutes: float) -> void:
	var sun := solar_position(date, minutes)
	elevation = sun.elevation
	var daylight := smoothstep(-6.0, 8.0, elevation)
	if sky:
		update_sky(date, minutes, sun, daylight)
	else:
		var direct: DirectionalLight3D = $Sun
		direct.look_at(direct.global_position - Sun.direction(sun))
		direct.light_energy = SUN_ENERGY * smoothstep(0.0, 12.0, elevation)
		environment.background_color = Color("#171d26").lerp(Color("#ebe9de"), daylight)
	environment.ambient_light_color = NIGHT_BOUNCE.lerp(DAY_BOUNCE, daylight)
	environment.ambient_light_energy = lerpf(NIGHT_AMBIENT, DAY_AMBIENT, daylight)
	environment.ssao_intensity = lerpf(2.0, 2.5, daylight)
	environment.tonemap_agx_contrast = lerpf(1.22, 1.15, daylight)
	RenderingServer.global_shader_parameter_set("wallpaper_daylight", daylight)

func update_sky(date: Dictionary, minutes: float, sun: Dictionary, daylight: float) -> void:
	var north := deg_to_rad(Sun.PLAN_NORTH)

	# Moon and stars, from Sky3D's own astronomy
	clock.year = date.year
	clock.month = date.month
	clock.day = date.day
	clock.current_time = minutes / 60.0
	clock._update_celestial_coords() # also when nothing changed: the moon is turned below
	dome.celestial_north_pole = dome.celestial_north_pole.rotated(Vector3.UP, north)
	dome.moon_azimuth += north

	tune_low_sun()

	# Sky3D counts from the zenith, and both angles are negative
	dome.sun_light_energy = SUN_ENERGY * smoothstep(-1.0, 12.0, elevation) # dim near the horizon
	dome.sun_altitude = -deg_to_rad(90.0 - elevation)
	dome.sun_azimuth = north - deg_to_rad(sun.azimuth)

	dome.ground_color = Color(0.3, 0.28, 0.25).lerp(Color(1.05, 0.9, 0.72), daylight) # haze below the horizon

## Sky3D paints a deep orange sunset whenever the sun is low, but in Ufa the winter sun stays
## under 12 degrees all day. This keeps the orange for the last few degrees before the horizon.
func tune_low_sun() -> void:
	var up := smoothstep(0.0, 9.0, elevation) # clear of the sunset
	var high := smoothstep(9.0, 35.0, elevation) # Sky3D's own look
	dome.atm_horizon_light_tint = SUNSET_TINT.lerp(LOW_SUN_TINT, up).lerp(SUNSET_TINT, high)
	dome.atm_thickness = lerpf(lerpf(0.4, 0.2, up), 0.7, high)
	dome.exposure = lerpf(lerpf(1.0, 2.2, up), 1.0, high)
	dome.sun_horizon_light_color = SUNSET_LIGHT.lerp(LOW_SUN_LIGHT, up)
