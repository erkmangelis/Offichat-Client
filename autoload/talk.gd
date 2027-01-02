extends Node
## The new ways of talking: how far our voice goes, channels, bubbles, locked rooms and the stage. Admins
## switch them on and off, so nothing here may count on being available. The server decides everything.

signal changed

## In the order in which people see them, with the lab feature that each one needs.
const REACHES: Dictionary[String, String] = {
	"whisper": "whisper",
	"nearby": "",
	"shout": "shout",
	"room": "roomVoice",
	"office": "officeVoice",
}
const FEATURES: Array[String] = [
	"whisper", "shout", "roomVoice", "officeVoice", "channels", "groupCalls", "bubbles", "knocking", "stage",
	"raiseHand",
]
const CHANNEL_MAX_LENGTH := 20
const _WHISPER_REACH := 1 / 3.0
const _SHOUT_REACH := 2.5
## From where somebody sees that a room is locked, in tiles.
const _DOOR_REACH := 3.0


class Knock:
	extends RefCounted
	var person: Person
	## The room's zone id, or "" for our bubble.
	var room: String


var features: Array[String] = []
var locked: Array[String] = []
## Who wants to come in to us.
var knocks: Array[Knock] = []
## Whether we wait for somebody to let us in.
var is_waiting := false

## A locked room that we may enter, and whether we did by now.
var _allowed := ""
var _was_inside := false
var _closed: Array[String] = []


func _ready() -> void:
	Net.message_received.connect(handle_message)
	# Nothing is closed in a new map yet.
	Office.rebuilt.connect(func() -> void: _closed.clear())
	Office.person_left.connect(func(person: Person) -> void: _forget_knock(person.id))


func _physics_process(_delta: float) -> void:
	if Office.me != null:
		close_doors()


func has(feature: String) -> bool:
	return features.has(feature)


func handle_message(message: Dictionary) -> void:
	match message.get("t"):
		"welcome":
			features.assign(message.get("lab", []))
			locked.assign(message.get("lockedRooms", []))
			knocks.clear()
			is_waiting = false
			_allowed = ""
			_closed.clear()
		"lab":
			features.assign(message["on"])
		"rooms":
			locked.assign(message["locked"])
		"knock":
			if not Office.people.has(int(message["id"])):
				return
			var knock := Knock.new()
			knock.person = Office.people[int(message["id"])]
			knock.room = message.get("room", "")
			knocks.append(knock)
		"knockEnded":
			_on_knock_ended(message)
		_:
			return
	if Office.me != null:
		close_doors()
	changed.emit()


func set_reach(reach: String) -> void:
	Net.send("reach", {"reach": reach})


func join_channel(channel: String) -> void:
	Net.send("channel", {"name": channel})


func set_bubble(on: bool) -> void:
	Net.send("bubble", {"on": on})


func raise_hand(on: bool) -> void:
	Net.send("raiseHand", {"on": on})


func lock_room(on: bool) -> void:
	Net.send("lockRoom", {"on": on})


func knock_on_room(room: OfficeMap.Zone) -> void:
	is_waiting = true
	Net.send("knock", {"room": room.id})
	changed.emit()


func ask_to_join(bubble: int) -> void:
	is_waiting = true
	Net.send("knock", {"bubble": bubble})
	changed.emit()


func answer(knock: Knock, allow: bool) -> void:
	Net.send("letIn", {"id": knock.person.id, "allow": allow})
	knocks.erase(knock)
	changed.emit()


## Only for admins.
func set_feature(feature: String, on: bool) -> void:
	Net.send("lab", {"feature": feature, "on": on})


## The channels that somebody is in, by name.
func channels() -> Array[String]:
	var result: Array[String] = []
	for person: Person in Office.people.values():
		if person.channel != "" and not result.has(person.channel):
			result.append(person.channel)
	result.sort()
	return result


## A locked room that we stand in front of, or null.
func room_ahead() -> OfficeMap.Zone:
	var tile_size := Office.map.tile_size
	for zone in Office.map.zones:
		if not _closed.has(zone.id):
			continue
		var area := Rect2(zone.tiles.position * tile_size, zone.tiles.size * tile_size)
		if area.grow(_DOOR_REACH * tile_size).has_point(Office.me.position):
			return zone
	return null


func is_closed(room: String) -> bool:
	return _closed.has(room)


## Someone in a bubble next to us that we could join, or null.
func bubble_ahead() -> Person:
	if Office.me.bubble >= 0 or Office.me.voice == "off" or Office.me.in_call:
		return null
	for person in Office.listeners():
		if person.bubble >= 0:
			return person
	return null


## How far we are heard on the open floor, in pixels. 0 when it isn't about the distance.
func radius_of(reach: String) -> float:
	match reach:
		"whisper":
			return Office.nearby_radius * _WHISPER_REACH
		"nearby":
			return Office.nearby_radius
		"shout":
			return Office.nearby_radius * _SHOUT_REACH
	return 0.0


## Keeps us from walking into rooms that the server wouldn't let us enter.
func close_doors() -> void:
	var zone := Office.map.private_room_at(Office.me.position)
	var here := zone.id if zone != null else ""
	if not locked.has(_allowed) or (_was_inside and here != _allowed):
		_allowed = ""
	_was_inside = _allowed != "" and here == _allowed
	var closed: Array[String] = []
	for id in locked:
		if id != here and id != _allowed:
			closed.append(id)
	if closed != _closed:
		_closed = closed
		Office.map.close_zones(closed)
		changed.emit()


func _on_knock_ended(message: Dictionary) -> void:
	var id := int(message["id"])
	if Office.me == null or id != Office.me.id:
		_forget_knock(id)
		return
	is_waiting = false
	if message["allowed"]:
		_allowed = message.get("room", "")
		_was_inside = false
	else:
		Office.error_received.emit("KNOCK_REFUSED")


func _forget_knock(id: int) -> void:
	knocks = knocks.filter(func(knock: Knock) -> bool: return knock.person.id != id)
	changed.emit()
