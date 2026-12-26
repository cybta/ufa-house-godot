class_name Sun
## Solar position for the plot (NOAA algorithm), ported from the web app's lib/sun/solar.ts.
## Dates are {year, month, day}; minutes count from local midnight.

# City level on purpose: no exact address in the project
const LAT := 54.7
const LON := 56.2
const UTC_OFFSET_MIN := 300 # UTC+5 all year
const PLAN_NORTH := 17.0 # true bearing of the plan's "up" (-z)
const COMPASS := ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE", "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"]

## Returns {elevation (with refraction), geometric, azimuth} in degrees.
static func at(date: Dictionary, minutes: float, site_lat := LAT, site_lon := LON,
		utc_offset_minutes := UTC_OFFSET_MIN) -> Dictionary:
	var midnight := Time.get_unix_time_from_datetime_dict({"year": date.year, "month": date.month, "day": date.day,
			"hour": 0, "minute": 0, "second": 0})
	var utc := float(midnight) + (minutes - utc_offset_minutes) * 60.0
	var jc := (utc / 86400.0 + 2440587.5 - 2451545.0) / 36525.0
	var l0 := deg_to_rad(fposmod(280.46646 + jc * (36000.76983 + jc * 0.0003032), 360.0))
	var m := deg_to_rad(357.52911 + jc * (35999.05029 - 0.0001537 * jc))
	var e := 0.016708634 - jc * (0.000042037 + 0.0000001267 * jc)
	var c := sin(m) * (1.914602 - jc * (0.004817 + 0.000014 * jc)) \
			+ sin(2 * m) * (0.019993 - 0.000101 * jc) + sin(3 * m) * 0.000289
	var omega := deg_to_rad(125.04 - 1934.136 * jc)
	var longitude := deg_to_rad(rad_to_deg(l0) + c - 0.00569 - 0.00478 * sin(omega))
	var obliquity := deg_to_rad(23.0 + (26.0 + (21.448 - jc * (46.815 + jc * (0.00059 - jc * 0.001813))) / 60.0) / 60.0
			+ 0.00256 * cos(omega))
	var declination := asin(sin(obliquity) * sin(longitude))
	var y := pow(tan(obliquity / 2.0), 2)
	var eq_time := 4.0 * rad_to_deg(y * sin(2 * l0) - 2 * e * sin(m) + 4 * e * y * sin(m) * cos(2 * l0)
			- 0.5 * y * y * sin(4 * l0) - 1.25 * e * e * sin(2 * m))
	var solar_time := fposmod(fposmod(utc, 86400.0) / 60.0 + eq_time + 4.0 * site_lon, 1440.0)
	var hour_angle := solar_time / 4.0 - 180.0
	var lat := deg_to_rad(site_lat)
	var zenith := acos(clampf(sin(lat) * sin(declination)
			+ cos(lat) * cos(declination) * cos(deg_to_rad(hour_angle)), -1, 1))
	var geometric := 90.0 - rad_to_deg(zenith)
	var a := rad_to_deg(acos(clampf((sin(lat) * cos(zenith) - sin(declination)) / (cos(lat) * sin(zenith)), -1, 1)))
	var azimuth := fmod(a + 180.0, 360.0) if hour_angle > 0 else fmod(540.0 - a, 360.0)
	return {"elevation": geometric + refraction(geometric) / 3600.0, "geometric": geometric, "azimuth": azimuth}

# Atmospheric refraction in arc-seconds
static func refraction(g: float) -> float:
	var t := tan(deg_to_rad(g))
	if g > 85.0:
		return 0.0
	if g > 5.0:
		return 58.1 / t - 0.07 / pow(t, 3) + 0.000086 / pow(t, 5)
	if g > -0.575:
		return 1735.0 + g * (-518.2 + g * (103.4 + g * (-12.79 + g * 0.711)))
	return -20.772 / t

## Sunrise and sunset in minutes after midnight (NAN if none).
static func day(date: Dictionary, site_lat := LAT, site_lon := LON,
		utc_offset_minutes := UTC_OFFSET_MIN) -> Dictionary:
	const HORIZON := -0.833 # upper limb, with refraction
	var result := {"rise": NAN, "set": NAN}
	var previous: float = at(date, 0, site_lat, site_lon, utc_offset_minutes).geometric
	for minute in range(1, 1441):
		var now: float = at(date, minute, site_lat, site_lon, utc_offset_minutes).geometric
		if previous < HORIZON and now >= HORIZON and is_nan(result.rise):
			result.rise = minute - 1 + (HORIZON - previous) / (now - previous)
		if previous >= HORIZON and now < HORIZON:
			result.set = minute - 1 + (previous - HORIZON) / (previous - now)
		previous = now
	return result

## Unit vector towards the sun, in scene coordinates.
static func direction(sun: Dictionary) -> Vector3:
	var bearing := deg_to_rad(sun.azimuth - PLAN_NORTH)
	var elevation := deg_to_rad(sun.elevation)
	return Vector3(sin(bearing) * cos(elevation), sin(elevation), -cos(bearing) * cos(elevation))

## Current date and time at the site: {year, month, day, minutes, seconds}.
static func now(utc_offset_minutes := UTC_OFFSET_MIN) -> Dictionary:
	var t := Time.get_datetime_dict_from_unix_time(int(Time.get_unix_time_from_system()) + utc_offset_minutes * 60)
	return {"year": t.year, "month": t.month, "day": t.day, "minutes": t.hour * 60 + t.minute, "seconds": t.second}

static func clock(minutes: float) -> String:
	if is_nan(minutes):
		return "--:--"
	var t := roundi(minutes)
	@warning_ignore("integer_division")
	return "%02d:%02d" % [t / 60 % 24, t % 60]

static func compass(azimuth: float) -> String:
	return COMPASS[roundi(azimuth / 22.5) % 16]
