class_name Desk
extends RefCounted
## A desk on the map: whose it is, and what it looks like. What lies on it belongs to its owner.

const NOTE_MAX_LENGTH := 120
const NOTE_COLORS: Array[Color] = [Color("f7dc6f"), Color("f5a9b8"), Color("9fdcc0")]

var item: OfficeMap.Item
## The id of a person, or 0.
var owner := 0
var owner_name := ""
var owner_status := ""
var owner_look: Look
## When the owner was last in this office, in seconds, or 0.
var last_seen := 0
## For everyone to sit at, and nobody's own.
var is_shared := false
## Null for a desk that nobody has.
var look: DeskLook
## The colours of the notes on it, oldest first.
var notes: Array[int] = []


## All desks of a map. The server only tells about those that aren't free.
static func list_for(map: OfficeMap, data: Array) -> Array[Desk]:
	var told := {}
	for entry: Dictionary in data:
		told[Vector2i(int(entry["x"]), int(entry["y"]))] = entry
	var result: Array[Desk] = []
	for thing in map.items:
		if thing.type == OfficeMap.DESK:
			var desk := Desk.new()
			desk.item = thing
			if told.has(thing.tiles.position):
				desk._read(told[thing.tiles.position])
			result.append(desk)
	return result


func tile() -> Vector2i:
	return item.tiles.position


func is_free() -> bool:
	return owner == 0 and not is_shared


func path() -> String:
	return "/desks/%d/%d" % [tile().x, tile().y]


func _read(data: Dictionary) -> void:
	if not data.get("owner") is Dictionary:
		is_shared = true
		return
	var person: Dictionary = data["owner"]
	owner = int(person["id"])
	owner_name = person["displayName"]
	owner_status = person.get("statusMessage", "")
	owner_look = Look.from_message(person["appearance"])
	if person.get("lastSeen") is String:
		last_seen = int(Time.get_unix_time_from_datetime_string(person["lastSeen"]))
	look = DeskLook.from_message(data["look"] if data.get("look") is Dictionary else {})
	for color: float in data["notes"] if data.get("notes") is Array else []:
		notes.append(clampi(int(color), 0, NOTE_COLORS.size() - 1))
