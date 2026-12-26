class_name SunPanel
extends Control
## Real sun for a date and time: slider, presets, and a button that plays the day in 20 s.

const PLAY_SECONDS := 20.0
const PRESETS := [["Longest day", 6, 21], ["Equinox", 3, 20], ["Shortest day", 12, 21]]

var lighting: Lighting
var date: Dictionary
var minutes: float
var playing := false

var _day: Dictionary
var _header: Label
var _clock: Label
var _status: Label
var _date_box: LineEdit
var _slider: HSlider
var _play: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var box := Ui.panel(self, PRESET_TOP_LEFT)
	box.custom_minimum_size.x = 470
	_header = Ui.label(box, "")
	var days := Ui.row(box)
	Ui.button(days, "<", step_day.bind(-1))
	_date_box = LineEdit.new()
	_date_box.custom_minimum_size.x = 104
	_date_box.tooltip_text = "Year-month-day, then Enter"
	_date_box.text_submitted.connect(type_date)
	days.add_child(_date_box)
	Ui.button(days, ">", step_day.bind(1))
	for preset: Array in PRESETS:
		Ui.button(days, preset[0], func() -> void:
			set_date({"year": date.year, "month": preset[1], "day": preset[2]}))
	Ui.button(days, "Now", go_now)
	var time := Ui.row(box)
	_clock = Ui.label(time, "", 18)
	_clock.custom_minimum_size.x = 56
	_slider = HSlider.new()
	_slider.max_value = 1439
	_slider.focus_mode = FOCUS_NONE
	_slider.size_flags_horizontal = SIZE_EXPAND_FILL
	_slider.size_flags_vertical = SIZE_SHRINK_CENTER
	_slider.value_changed.connect(func(value: float) -> void:
		set_playing(false)
		set_minutes(value))
	time.add_child(_slider)
	_play = Ui.button(time, "Play day", func() -> void: set_playing(not playing))
	_play.custom_minimum_size.x = 80
	_status = Ui.label(box, "", 12, 0.75)
	go_now()

func go_now() -> void:
	var now := Sun.now(lighting.utc_offset_minutes)
	minutes = now.minutes
	set_date(now)

func step_day(days: int) -> void:
	var noon := Time.get_unix_time_from_datetime_dict({"year": date.year, "month": date.month, "day": date.day,
			"hour": 12, "minute": 0, "second": 0})
	set_date(Time.get_date_dict_from_unix_time(noon + days * 86400))

func type_date(text: String) -> void:
	_date_box.release_focus()
	var parts := text.split("-")
	if parts.size() == 3 and parts[1].to_int() in range(1, 13) and parts[2].to_int() in range(1, 32) \
			and parts[0].to_int() in range(1900, 2101):
		# Through a timestamp, so 31 June becomes 1 July
		var first := Time.get_unix_time_from_datetime_dict({"year": parts[0].to_int(), "month": parts[1].to_int(),
				"day": 1, "hour": 12, "minute": 0, "second": 0})
		set_date(Time.get_date_dict_from_unix_time(first + (parts[2].to_int() - 1) * 86400))
	else:
		set_date(date)

func set_date(value: Dictionary) -> void:
	date = {"year": value.year, "month": value.month, "day": value.day}
	_day = Sun.day(date, lighting.latitude, lighting.longitude, lighting.utc_offset_minutes)
	_date_box.text = "%04d-%02d-%02d" % [date.year, date.month, date.day]
	_header.text = "Real sun     sunrise %s · sunset %s" % [Sun.clock(_day.rise), Sun.clock(_day.set)]
	set_minutes(minutes)

func set_minutes(value: float) -> void:
	minutes = value
	_slider.set_value_no_signal(value)
	_clock.text = Sun.clock(value)
	var sun := lighting.solar_position(date, value)
	_status.text = ("Sun %.1f° high, %s (%d°)" % [sun.elevation, Sun.compass(sun.azimuth), roundi(sun.azimuth)]
			if sun.elevation > 0 else "Sun below the horizon")
	var offset := lighting.utc_offset_minutes
	_status.text += " · UTC%s%s" % ["+" if offset >= 0 else "-", Sun.clock(absi(offset))]
	lighting.set_time(date, value)

func set_playing(on: bool) -> void:
	playing = on
	_play.text = "Pause" if on else "Play day"

func _process(delta: float) -> void:
	if not playing:
		return
	var from: float = (0.0 if is_nan(_day.rise) else _day.rise) - 20.0
	var to: float = (1440.0 if is_nan(_day.set) else _day.set) + 20.0
	var next := from if minutes < from - 1.0 or minutes >= to else minutes + delta * (to - from) / PLAY_SECONDS
	if next >= to:
		set_playing(false)
	set_minutes(minf(next, to))
