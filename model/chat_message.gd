class_name ChatMessage
extends RefCounted

const NEARBY := "nearby"
const OFFICE := "office"
const WHISPER := "whisper"

var from: int
var sender_name: String
var scope: String
var text: String
## Who a whisper is for, or 0.
var to: int
## The text channel of an office message. "" is the first one.
var channel := ""
## Hours and minutes here, or "".
var time := ""


static func from_message(data: Dictionary) -> ChatMessage:
	var message := ChatMessage.new()
	message.from = int(data["from"])
	message.sender_name = data["name"]
	message.scope = data["scope"]
	message.text = data["text"]
	message.to = int(data.get("to", 0))
	message.channel = data.get("channel", "")
	message.time = _local_time(str(data.get("at", "")))
	return message


## Whether it belongs to that conversation. For whispers, with is the other person.
func is_in(in_scope: String, in_channel: String, with: int) -> bool:
	if scope != in_scope:
		return false
	match scope:
		OFFICE:
			return _full(channel) == _full(in_channel)
		WHISPER:
			return from == with or to == with
	return true


## The first channel has no name in messages, but the server also takes its name.
static func _full(name: String) -> String:
	return "" if not Office.text_channels.is_empty() and name == Office.text_channels[0] else name


static func _local_time(utc: String) -> String:
	if utc.length() < 19:
		return ""
	var seconds := Time.get_unix_time_from_datetime_string(utc.left(19))
	seconds += int(Time.get_time_zone_from_system()["bias"]) * 60
	return Time.get_datetime_string_from_unix_time(seconds).substr(11, 5)
