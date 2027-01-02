class_name OfficeMap
extends RefCounted
## The office layout, as the server sent it. Positions are in pixels unless they say tile.

const WALL := "#"
const VOID := " "
const DESK := "desk"
const _AHEAD: Dictionary[String, Vector2i] = {
	"up": Vector2i.UP, "down": Vector2i.DOWN, "left": Vector2i.LEFT, "right": Vector2i.RIGHT}

## Half the size of the box around someone's feet that can't enter walls. The server checks the point
## in the middle, so this keeps us clear of what it would refuse.
const _FEET := Vector2(5, 3)


class Zone:
	extends RefCounted
	var id: String
	var name: String
	var tiles: Rect2i
	var is_private: bool
	## The zone that hears everyone who stands here, or "".
	var stage_of: String

	## The translated name, or the server's own name for rooms this client doesn't know.
	func title() -> String:
		var key := "ZONE_" + id.to_upper()
		var translated := String(TranslationServer.translate(key))
		return name if translated == key else translated


class Item:
	extends RefCounted
	var type: String
	var tiles: Rect2i
	var facing: String
	var is_solid: bool
	var is_seat: bool
	## Which game people can play here, or "".
	var game: String

	func center(size_of_tile: int) -> Vector2:
		return (Vector2(tiles.position) + tiles.size / 2.0) * size_of_tile


var tile_size: int
var size: Vector2i
var rows: PackedStringArray
var zones: Array[Zone] = []
var items: Array[Item] = []
## Where people appear. On a map with a door this is outside, in front of it.
var spawns: Array[Vector2i] = []
var has_door := false

var _paths := AStarGrid2D.new()
## The free tiles of locked rooms.
var _closed: Dictionary[Vector2i, bool] = {}


static func from_message(data: Dictionary) -> OfficeMap:
	var map := OfficeMap.new()
	map.tile_size = int(data["tileSize"])
	map.rows = PackedStringArray(data["rows"])
	map.size = Vector2i(map.rows[0].length(), map.rows.size())
	for zone_data: Dictionary in data["zones"]:
		var zone := Zone.new()
		zone.id = zone_data["id"]
		zone.name = zone_data["name"]
		zone.tiles = _rect_from(zone_data, zone_data)
		zone.is_private = zone_data["private"]
		zone.stage_of = zone_data.get("stageOf", "")
		map.zones.append(zone)
	for item_data: Dictionary in data["objects"]:
		var type: Dictionary = data["objectTypes"][item_data["type"]]
		var item := Item.new()
		item.type = item_data["type"]
		item.tiles = _rect_from(item_data, type)
		item.facing = item_data["facing"]
		item.is_solid = type["solid"]
		item.is_seat = type["seat"]
		item.game = type.get("game", "")
		map.items.append(item)
	for spawn: Dictionary in data.get("spawns", []):
		map.spawns.append(Vector2i(int(spawn["x"]), int(spawn["y"])))
	map.has_door = not data.get("arrivals", []).is_empty() and not map.spawns.is_empty()
	map._build_paths()
	return map


func tile_at(position: Vector2) -> Vector2i:
	return Vector2i((position / tile_size).floor())


func center_of(tile: Vector2i) -> Vector2:
	return (Vector2(tile) + Vector2(0.5, 0.5)) * tile_size


## The floor around a tile as far as the walls, straight to each side.
func room_around(tile: Vector2i) -> Rect2:
	var from := tile
	var to := tile
	while from.x > 0 and rows[tile.y][from.x - 1] != WALL:
		from.x -= 1
	while to.x < size.x - 1 and rows[tile.y][to.x + 1] != WALL:
		to.x += 1
	while from.y > 0 and rows[from.y - 1][tile.x] != WALL:
		from.y -= 1
	while to.y < size.y - 1 and rows[to.y + 1][tile.x] != WALL:
		to.y += 1
	return Rect2(from * tile_size, (to - from + Vector2i.ONE) * tile_size)


func is_solid(tile: Vector2i) -> bool:
	return not _paths.is_in_boundsv(tile) or _paths.is_point_solid(tile)


func zone_at(position: Vector2) -> Zone:
	var tile := tile_at(position)
	for zone in zones:
		if zone.tiles.has_point(tile):
			return zone
	return null


func private_room_at(position: Vector2) -> Zone:
	var zone := zone_at(position)
	return zone if zone != null and zone.is_private else null


## The zone around a position. On a stage, that is the zone which the stage is in.
func area_at(position: Vector2) -> Zone:
	var zone := zone_at(position)
	if zone != null and zone.stage_of != "":
		for other in zones:
			if other.id == zone.stage_of:
				return other
	return zone


## Nobody walks into these zones, until the next call. Whoever is inside must not close it.
func close_zones(ids: Array[String]) -> void:
	for tile in _closed:
		_paths.set_point_solid(tile, false)
	_closed.clear()
	for zone in zones:
		if not ids.has(zone.id):
			continue
		for y in range(zone.tiles.position.y, zone.tiles.end.y):
			for x in range(zone.tiles.position.x, zone.tiles.end.x):
				var tile := Vector2i(x, y)
				if not is_solid(tile):
					_closed[tile] = true
					_paths.set_point_solid(tile)


func seat_at(tile: Vector2i) -> Item:
	for item in items:
		if item.is_seat and item.tiles.has_point(tile):
			return item
	return null


## The desk that somebody on this seat sits at, or null. The server sees it the same way, see Desks.AtSeat() there.
func desk_at(seat: Item) -> Item:
	var ahead := seat.tiles.position + _AHEAD[seat.facing]
	for item in items:
		if item.type == DESK and item.tiles.has_point(ahead):
			return item
	return null


## The seats at a desk.
func seats_at(desk: Item) -> Array[Item]:
	return items.filter(func(item: Item) -> bool: return item.is_seat and desk_at(item) == desk)


## Moves someone, sliding along walls instead of stopping at them.
func slide(from: Vector2, motion: Vector2) -> Vector2:
	var result := from
	if _is_free(result + Vector2(motion.x, 0)):
		result.x += motion.x
	if _is_free(result + Vector2(0, motion.y)):
		result.y += motion.y
	return result


## Whether people could walk here if no room was locked.
func is_floor(tile: Vector2i) -> bool:
	return not is_solid(tile) or _closed.has(tile)


func door_position() -> Vector2:
	for item in items:
		if item.type == "door":
			return item.center(tile_size)
	return center_of(spawns[0])


## How somebody gets out of the office. Locks don't keep anybody in.
func find_way_out(from: Vector2) -> PackedVector2Array:
	for tile in _closed:
		_paths.set_point_solid(tile, false)
	var path := find_path(from, spawns[0]) if has_door else PackedVector2Array()
	for tile in _closed:
		_paths.set_point_solid(tile)
	return path


## The tile centres to walk through, without the one we are on. Empty when there is no way.
func find_path(from: Vector2, to_tile: Vector2i) -> PackedVector2Array:
	var result := PackedVector2Array()
	var from_tile := tile_at(from)
	if is_solid(to_tile) or is_solid(from_tile):
		return result
	for tile in _paths.get_id_path(from_tile, to_tile).slice(1):
		result.append(center_of(tile))
	return result


func _is_free(position: Vector2) -> bool:
	# Our feet may already stick into a room when it gets locked, so only the middle counts.
	if _closed.has(tile_at(position)):
		return false
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var tile := tile_at(position + corner * _FEET)
		if is_solid(tile) and not _closed.has(tile):
			return false
	return true


func _build_paths() -> void:
	_paths.region = Rect2i(Vector2i.ZERO, size)
	_paths.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_paths.update()
	for y in size.y:
		for x in size.x:
			if rows[y][x] in [WALL, VOID]:
				_paths.set_point_solid(Vector2i(x, y))
	for item in items:
		if item.is_solid:
			_paths.fill_solid_region(item.tiles)


static func _rect_from(at: Dictionary, extent: Dictionary) -> Rect2i:
	return Rect2i(int(at["x"]), int(at["y"]), int(extent["width"]), int(extent["height"]))
