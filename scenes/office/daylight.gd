class_name Daylight
extends RefCounted
## The light at an hour of the day: where shadows fall, how bright it is inside and outside, and the sky. The sun rises
## in the east, which is right on the map, is highest at one o'clock, and sets on the left. Shadows fall to the other
## side, and are longest in the morning and the evening. Days are longer in summer.

const _NOON := 13.0
## In hours. About what it is at 40 degrees north.
const _DAY_LENGTH := 12.1
const _SEASON := 2.8
const _DAYS := 365.0
const _SPRING_DAY := 80.0
const _HOUR_ARGUMENT := "--hour="

## For each height of the sun, from deep night to noon.
const _HEIGHTS: Array[float] = [-0.35, -0.12, 0.0, 0.18, 0.5]
const _INSIDE: Array[Color] = [
	Color("888ebf"), Color("9f94ba"), Color("e3c9c2"), Color("f8eee2"), Color("f4f5f9")]
const _OUTSIDE: Array[Color] = [
	Color("4d5592"), Color("6c659b"), Color("c08d95"), Color("f6d3b4"), Color("ffffff")]
const _SKY_TOP: Array[Color] = [
	Color("141a3c"), Color("2c2c5e"), Color("6a5a96"), Color("7fb0dc"), Color("5fb0ec")]
const _SKY_BOTTOM: Array[Color] = [
	Color("2c3466"), Color("7b5484"), Color("ff9d6e"), Color("ffdcae"), Color("cfeaf7")]
## To the side when the sun is low, and away from us all day long.
const LONGEST := 1.45
const _AWAY := 0.5

## From -1 to 1, 0 when the sun rises or sets.
var height := 1.0
## How far a shadow falls on the floor for each pixel of height.
var shift := Vector2.ZERO
## How dark shadows are, from 0 to 1. At night, those of the moon are faint.
var strength := 1.0
var inside := Color.WHITE
var outside := Color.WHITE
var sky_top := Color.WHITE
var sky_bottom := Color.WHITE
## How much the lamps add, from 0 to 1.
var lamps := 0.0


static func now() -> Daylight:
	var time := Time.get_datetime_dict_from_system()
	var hour := fixed_hour()
	if hour < 0.0:
		hour = int(time["hour"]) + int(time["minute"]) / 60.0
	return at(hour, (int(time["month"]) - 1) * 30.4 + int(time["day"]))


static func at(hour: float, day := _SPRING_DAY) -> Daylight:
	var light := Daylight.new()
	var day_length := _DAY_LENGTH + _SEASON * sin(TAU * (day - _SPRING_DAY) / _DAYS)
	# How many hours ago it was noon, from -12 to 12.
	var since_noon := fposmod(hour - _NOON + 12.0, 24.0) - 12.0
	# 0 at sunrise and 1 at sunset, or the same for the night.
	var along: float
	if absf(since_noon) <= day_length / 2.0:
		along = since_noon / day_length + 0.5
		light.height = sin(along * PI)
	else:
		var night := 24.0 - day_length
		along = fposmod(since_noon - day_length / 2.0, 24.0) / night
		light.height = -sin(along * PI)
	var up := absf(light.height)
	light.shift = Vector2(-cos(along * PI) * LONGEST, -_AWAY)
	# They fade between the sun and the moon, as they change sides then.
	light.strength = smoothstep(0.12, 0.45, up) * 0.45 if light.height < 0.0 else smoothstep(0.0, 0.2, up)
	light.inside = _pick(_INSIDE, light.height)
	light.outside = _pick(_OUTSIDE, light.height)
	light.sky_top = _pick(_SKY_TOP, light.height)
	light.sky_bottom = _pick(_SKY_BOTTOM, light.height)
	light.lamps = 1.0 - smoothstep(-0.15, 0.3, light.height)
	return light


## To look at another hour: "-- --hour=18.5" on the command line, or "?hour=18.5" in the browser. Or -1.
static func fixed_hour() -> float:
	if _fixed < -1.0:
		_fixed = -1.0
		for argument in OS.get_cmdline_user_args():
			if argument.begins_with(_HOUR_ARGUMENT):
				_fixed = float(argument.trim_prefix(_HOUR_ARGUMENT))
		if OS.has_feature("web"):
			var wanted := str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('hour') || ''"))
			if wanted.is_valid_float():
				_fixed = float(wanted)
	return _fixed


static var _fixed := -2.0


static func _pick(colors: Array[Color], height_now: float) -> Color:
	for i in range(1, _HEIGHTS.size()):
		if height_now < _HEIGHTS[i]:
			return colors[i - 1].lerp(
				colors[i], clampf(inverse_lerp(_HEIGHTS[i - 1], _HEIGHTS[i], height_now), 0.0, 1.0))
	return colors[-1]
