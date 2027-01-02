class_name LayoutDraft
extends RefCounted
## The layout of an office while somebody changes it, with the same rules as LayoutCheck.cs in the server. The door, the
## walls around the office and the street stay as they are, because people come in there.

signal changed

## What can lie under other things.
const FLAT: Array[String] = ["rug", "stage", "doormat"]
const WALL := "#"
const ZONE_NAME_MAX_LENGTH := 24
const MOST_ITEMS := 600
const MOST_ZONES := 30
const _STREET := "_"
const _FIXED_ITEMS: Array[String] = ["door", "doormat"]
const _STAGE := "stage"
## Everything belongs to this one, unless a room is there.
const _WHOLE := "openOffice"
const _OUTSIDE := "outside"
const _ENTRANCE := "entrance"
const _FACINGS: Array[String] = ["down", "left", "up", "right"]
const _PICTURE := "res://assets/furniture/%s_%s.png"
const _MOST_STEPS := 60

var types: Dictionary
var size: Vector2i
var _rows: Array[String] = []
## As in the map: {type, x, y, facing}.
var items: Array[Dictionary] = []
## {id, name, x, y, width, height, private}. Stages are not here, because they follow the thing of that name.
var zones: Array[Dictionary] = []

var _whole_map: Dictionary
var _outside: Rect2i
var _past: Array[Dictionary] = []


func _init(map: Dictionary) -> void:
	_whole_map = map
	types = map["objectTypes"]
	_rows.assign(map["rows"])
	size = Vector2i(_rows[0].length(), _rows.size())
	for item: Dictionary in map["objects"]:
		items.append({"type": item["type"], "x": int(item["x"]), "y": int(item["y"]), "facing": item["facing"]})
	for zone: Dictionary in map["zones"]:
		if zone["id"] == _OUTSIDE:
			_outside = rect_of(zone)
		if zone.get("stageOf") == null:
			zones.append({
				"id": zone["id"], "name": zone["name"], "x": int(zone["x"]), "y": int(zone["y"]),
				"width": int(zone["width"]), "height": int(zone["height"]), "private": zone["private"]})


static func rect_of(zone: Dictionary) -> Rect2i:
	return Rect2i(int(zone["x"]), int(zone["y"]), int(zone["width"]), int(zone["height"]))


func rect_of_item(item: Dictionary) -> Rect2i:
	return Rect2i(Vector2i(item["x"], item["y"]), size_of(item["type"]))


func size_of(type: String) -> Vector2i:
	return Vector2i(int(types[type]["width"]), int(types[type]["height"]))


## Whether this tile is for the office to change.
func is_inside(tile: Vector2i) -> bool:
	return (
		Rect2i(1, 1, size.x - 2, size.y - 2).has_point(tile) and not _outside.has_point(tile)
		and _rows[tile.y][tile.x] != _STREET)


func tile_at(tile: Vector2i) -> String:
	return _rows[tile.y][tile.x]


## Whether a thing could stand there. "moved" is the thing itself, which isn't in its own way.
func fits(type: String, at: Vector2i, moved := {}) -> bool:
	var area := Rect2i(at, size_of(type))
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if not is_inside(Vector2i(x, y)) or _rows[y][x] == WALL:
				return false
	return FLAT.has(type) or not items.any(func(other: Dictionary) -> bool:
		return not is_same(other, moved) and not FLAT.has(other["type"]) and rect_of_item(other).intersects(area))


## The thing on a tile that can be moved, or an empty dictionary. What lies on the floor comes last.
func item_at(tile: Vector2i) -> Dictionary:
	var found := {}
	for item in items:
		if _FIXED_ITEMS.has(item["type"]) or not rect_of_item(item).has_point(tile) or not is_inside(tile):
			continue
		if not FLAT.has(item["type"]):
			return item
		found = item
	return found


## Returns the new thing, or an empty dictionary when it doesn't fit.
func place(type: String, at: Vector2i, facing: String) -> Dictionary:
	if items.size() >= MOST_ITEMS or not fits(type, at):
		return {}
	keep()
	var item := {"type": type, "x": at.x, "y": at.y, "facing": facing}
	items.append(item)
	changed.emit()
	return item


## Without keep(), because somebody who drags a thing goes over many tiles.
func move(item: Dictionary, to: Vector2i) -> bool:
	if to == Vector2i(item["x"], item["y"]) or not fits(item["type"], to, item):
		return false
	item["x"] = to.x
	item["y"] = to.y
	changed.emit()
	return true


func remove(item: Dictionary) -> void:
	keep()
	for i in items.size():
		if is_same(items[i], item):
			items.remove_at(i)
			break
	changed.emit()


static func facings_of(type: String) -> Array[String]:
	return _FACINGS.filter(func(facing: String) -> bool: return ResourceLoader.exists(_PICTURE % [type, facing]))


static func next_facing(type: String, facing: String) -> String:
	var all := facings_of(type)
	return all[(all.find(facing) + 1) % all.size()] if all.size() > 1 else facing


func turn(item: Dictionary) -> void:
	var facing := next_facing(item["type"], item["facing"])
	if facing != item["facing"]:
		keep()
		item["facing"] = facing
		changed.emit()


## A wall or a floor. Without keep(), as for move().
func paint(tile: Vector2i, what: String) -> bool:
	if not is_inside(tile) or _rows[tile.y][tile.x] == what:
		return false
	if what == WALL and items.any(func(item: Dictionary) -> bool: return rect_of_item(item).has_point(tile)):
		return false
	_rows[tile.y] = _rows[tile.y].substr(0, tile.x) + what + _rows[tile.y].substr(tile.x + 1)
	changed.emit()
	return true


## Rooms that people can change. The whole office, its entrance and the street are always there.
func rooms() -> Array[Dictionary]:
	return zones.filter(func(zone: Dictionary) -> bool: return not zone["id"] in [_WHOLE, _OUTSIDE, _ENTRANCE])


func room_at(tile: Vector2i) -> Dictionary:
	for zone in rooms():
		if rect_of(zone).has_point(tile):
			return zone
	return {}


## Two private rooms can't share a tile, and nobody should arrive in one.
func room_fits(area: Rect2i, is_private: bool, moved := {}) -> bool:
	if area.size.x < 2 or area.size.y < 2 or not Rect2i(Vector2i.ZERO, size).encloses(area) or area.intersects(_outside):
		return false
	return not is_private or not zones.any(func(zone: Dictionary) -> bool:
		return (
			not is_same(zone, moved) and (zone["private"] or zone["id"] == _ENTRANCE) and rect_of(zone).intersects(area)))


func add_room(area: Rect2i, title: String) -> Dictionary:
	if zones.size() >= MOST_ZONES - 1 or not room_fits(area, false):
		return {}
	keep()
	var room := {
		"id": _new_id(), "name": title, "x": area.position.x, "y": area.position.y, "width": area.size.x,
		"height": area.size.y, "private": false}
	# The first one that has a tile counts.
	zones.push_front(room)
	changed.emit()
	return room


func resize_room(room: Dictionary, area: Rect2i) -> bool:
	if area == rect_of(room) or not room_fits(area, room["private"], room):
		return false
	room["x"] = area.position.x
	room["y"] = area.position.y
	room["width"] = area.size.x
	room["height"] = area.size.y
	changed.emit()
	return true


func set_private(room: Dictionary, on: bool) -> bool:
	if on and not room_fits(rect_of(room), true, room):
		return false
	keep()
	room["private"] = on
	changed.emit()
	return true


func rename_room(room: Dictionary, title: String) -> void:
	title = title.strip_edges().left(ZONE_NAME_MAX_LENGTH)
	if title == "" or title == title_of(room):
		return
	keep()
	room["name"] = title
	# Names of rooms that we know are translated, and this is another name.
	room["id"] = _new_id()
	changed.emit()


func remove_room(room: Dictionary) -> void:
	keep()
	for i in zones.size():
		if is_same(zones[i], room):
			zones.remove_at(i)
			break
	changed.emit()


static func title_of(room: Dictionary) -> String:
	var zone := OfficeMap.Zone.new()
	zone.id = room["id"]
	zone.name = room["name"]
	return zone.title()


func _new_id() -> String:
	return "zone-%08x" % randi()


## Remembers how it is now, for undo(). Call it before a change.
func keep() -> void:
	_past.append({"rows": _rows.duplicate(), "items": items.duplicate(true), "zones": zones.duplicate(true)})
	if _past.size() > _MOST_STEPS:
		_past.pop_front()


func can_undo() -> bool:
	return not _past.is_empty()


func undo() -> void:
	if _past.is_empty():
		return
	var before: Dictionary = _past.pop_back()
	_rows = before["rows"]
	items = before["items"]
	zones = before["zones"]
	changed.emit()


## The map as the game reads it.
func to_map() -> Dictionary:
	var map := _whole_map.duplicate()
	map.merge(to_layout(), true)
	return map


## What the server wants to get.
func to_layout() -> Dictionary:
	return {"rows": _rows.duplicate(), "zones": _stages() + zones, "objects": items.duplicate(true)}


## Whoever stands on a stage is heard in the whole room around it.
func _stages() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item in items:
		if item["type"] != _STAGE:
			continue
		var area := rect_of_item(item)
		for zone in zones:
			if zone["id"] in [_OUTSIDE, _ENTRANCE] or not rect_of(zone).has_point(area.get_center()):
				continue
			result.append({
				"id": _STAGE if result.is_empty() else "%s-%d" % [_STAGE, result.size() + 1], "name": "Sahne",
				"x": area.position.x, "y": area.position.y, "width": area.size.x, "height": area.size.y,
				"private": false, "stageOf": zone["id"]})
			break
	return result


## Whether everyone who comes in gets past the door.
static func can_be_entered(map: OfficeMap, arrivals: Array) -> bool:
	for arrival: Dictionary in arrivals:
		if map.find_path(map.center_of(map.spawns[0]), Vector2i(int(arrival["x"]), int(arrival["y"]))).is_empty():
			return false
	return true


func arrivals() -> Array:
	return _whole_map.get("arrivals", [])
