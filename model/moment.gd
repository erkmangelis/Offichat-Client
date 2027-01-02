class_name Moment
extends RefCounted
## When something was, in words.

const _DAY := 86400


static func from_server(utc: String) -> int:
	return int(Time.get_unix_time_from_datetime_string(utc.left(19))) if utc.length() >= 19 else 0


## "today", "Thursday", or a date. "now" and "seconds" are in seconds.
static func describe_day(seconds: int, now := int(Time.get_unix_time_from_system())) -> String:
	var here := _local(seconds)
	@warning_ignore("integer_division")
	var days := _local(now) / _DAY - here / _DAY
	if days <= 0:
		return TranslationServer.translate("DAY_TODAY")
	if days == 1:
		return TranslationServer.translate("DAY_YESTERDAY")
	var date := Time.get_datetime_dict_from_unix_time(here)
	if days < 7:
		return TranslationServer.translate("DAY_%d" % date["weekday"])
	return "%02d.%02d.%d" % [date["day"], date["month"], date["year"]]


## With the time of day.
static func describe(seconds: int) -> String:
	var day := describe_day(seconds)
	return "%s, %s" % [day.left(1).to_upper() + day.substr(1), Time.get_datetime_string_from_unix_time(_local(seconds)).substr(11, 5)]


static func _local(seconds: int) -> int:
	return seconds + int(Time.get_time_zone_from_system()["bias"]) * 60
