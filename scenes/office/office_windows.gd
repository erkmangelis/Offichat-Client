class_name OfficeWindows
extends Node2D
## The windows of the office and the sky behind them. The map has no windows, so they go where the outer walls are
## free. RoomLight lets the sun in through them.

const _PICTURE := preload("res://assets/room/window.png")
## Of the glass in the picture, and where it is in there.
const _GLASS := Vector2(64, 46)
const _GLASS_PLACE := Vector2(8, 6)
## Of the glass on the wall at the back, above the floor.
const _BOTTOM := 15.0
const _TILES_WIDE := 2
## Of windows in the walls at the sides, in tiles.
const _SIDE_LENGTH := 2
const _SIDE_EVERY := 5
const _SIDE_LEAST := 4
## The open floor is far from any window at the back, so light falls in from above as well.
const _ROOF_EVERY := Vector2i(11, 9)
const _ROOF_LEAST := Vector2i(14, 10)
## Things that are so tall that they would stand in front of a window.
const _TALL: Array[String] = ["whiteboard", "bookshelf", "fridge", "arcade", "drawingBoard"]
const _FRAMES_PER_SECOND := 4.0
const _CITY_HEIGHT := 9.0
const _FRAME_COLOR := Color("f4efe4")
const _LINE_COLOR := Color("37434c")


class Pane:
	extends RefCounted
	## "back", "left", "right" or "roof".
	var side: String
	## The glass, as we see it on the wall. For the roof, the place on the floor right below.
	var area: Rect2
	## The floor that its light can reach.
	var room: Rect2


var panes: Array[Pane] = []
var light := Daylight.now()
var _time := 0.0
var _wait := 0.0


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	material = MapView.PIXELS


func show_map(map: OfficeMap) -> void:
	panes = find(map)
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	_wait -= delta
	if _wait <= 0.0:
		_wait = 1.0 / _FRAMES_PER_SECOND
		light = Daylight.now()
		queue_redraw()


static func find(map: OfficeMap) -> Array[Pane]:
	var found: Array[Pane] = []
	var side := float(map.tile_size)
	_find_back(map, side, found)
	for x: int in [0, map.size.x - 1]:
		_find_side(map, x, side, found)
	_find_roof(map, side, found)
	return found


static func _find_back(map: OfficeMap, side: float, found: Array[Pane]) -> void:
	var taken: Dictionary[int, bool] = {}
	for item in map.items:
		if item.type in _TALL and item.tiles.position.y <= 1:
			for x in range(item.tiles.position.x, item.tiles.end.x):
				taken[x] = true
	var start := -1
	for x in map.size.x + 1:
		var is_free := x < map.size.x and _is_wall(map, x, 0) and not _is_wall(map, x, 1) and not taken.has(x)
		if is_free and start < 0:
			start = x
		elif not is_free and start >= 0:
			# As many as fit with a tile between them, in the middle of the free part.
			var count := (x - start + 1) / (_TILES_WIDE + 1)
			var gap := (x - start - count * _TILES_WIDE) * side / (count + 1)
			for i in count:
				var pane := Pane.new()
				pane.side = "back"
				var size := _GLASS / MapView.DETAIL
				pane.area = Rect2(
					roundf(start * side + gap * (i + 1) + _TILES_WIDE * side * i), side - _BOTTOM - size.y, size.x, size.y)
				pane.room = _room(map, Vector2i(start, 1), side)
				found.append(pane)
			start = -1


static func _find_side(map: OfficeMap, x: int, side: float, found: Array[Pane]) -> void:
	var inner := x + 1 if x == 0 else x - 1
	var start := -1
	for y in map.size.y + 1:
		var is_free := y < map.size.y and _is_wall(map, x, y) and not _is_wall(map, inner, y)
		if is_free and start < 0:
			start = y
		elif not is_free and start >= 0:
			var length := y - start
			if length >= _SIDE_LEAST:
				var count := maxi(length / _SIDE_EVERY, 1)
				var gap := float(length - count * _SIDE_LENGTH) / (count + 1)
				for i in count:
					var pane := Pane.new()
					pane.side = "left" if x == 0 else "right"
					var top := (start + gap * (i + 1) + _SIDE_LENGTH * i) * side
					pane.area = Rect2(x * side + side / 2.0 - 2.0, roundf(top), 4.0, _SIDE_LENGTH * side)
					pane.room = _room(map, Vector2i(inner, start), side)
					found.append(pane)
			start = -1


static func _find_roof(map: OfficeMap, side: float, found: Array[Pane]) -> void:
	var done: Array[Rect2] = []
	for y in range(1, map.size.y):
		for x in map.size.x:
			if _is_wall(map, x, y) or not _is_wall(map, x, y - 1) or y == 1 or map.rows[y][x] != ".":
				continue
			var room := _room(map, Vector2i(x, y), side)
			if done.any(func(other: Rect2) -> bool: return other.intersects(room)):
				continue
			done.append(room)
			var size := Vector2i(room.size / side)
			if size.x < _ROOF_LEAST.x or size.y < _ROOF_LEAST.y:
				continue
			var count := size / _ROOF_EVERY
			for i in count.x * count.y:
				var pane := Pane.new()
				pane.side = "roof"
				var middle := room.position + room.size * (Vector2(i % count.x, i / count.x) + Vector2.ONE * 0.5) / Vector2(count)
				pane.area = Rect2(middle - Vector2(26, 15), Vector2(52, 30))
				pane.room = room
				# The light wanders this far to both sides.
				if _is_open(map, Rect2i((pane.area.grow_individual(60, 4, 60, 20)).abs().intersection(room)), side):
					found.append(pane)


static func _is_open(map: OfficeMap, area: Rect2i, side: float) -> bool:
	for y in range(int(area.position.y / side), ceili(area.end.y / side)):
		for x in range(int(area.position.x / side), ceili(area.end.x / side)):
			if _is_wall(map, x, y):
				return false
	return true


## The floor around a tile, as far as the walls.
static func _room(map: OfficeMap, tile: Vector2i, side: float) -> Rect2:
	var from := tile
	var to := tile + Vector2i.ONE
	while to.y < map.size.y and not _is_wall(map, tile.x, to.y):
		to.y += 1
	while from.x > 0 and not _is_wall(map, from.x - 1, tile.y):
		from.x -= 1
	while to.x < map.size.x and not _is_wall(map, to.x, tile.y):
		to.x += 1
	return Rect2(Vector2(from) * side, Vector2(to - from) * side)


static func _is_wall(map: OfficeMap, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < map.size.x and y < map.size.y and map.rows[y][x] == OfficeMap.WALL


func _draw() -> void:
	for i in panes.size():
		match panes[i].side:
			"back":
				_draw_back(panes[i].area, i)
			"left", "right":
				_draw_side(panes[i])


func _draw_back(glass: Rect2, number: int) -> void:
	var top := light.sky_top
	var bottom := light.sky_bottom
	# In steps, like the rest of the picture.
	for i in 6:
		draw_rect(
			Rect2(glass.position + Vector2(0, glass.size.y * i / 6.0), Vector2(glass.size.x, glass.size.y / 6.0 + 0.1)),
			top.lerp(bottom, i / 5.0))
	if light.height < -0.1:
		for i in 9:
			if fmod(_time * 0.7 + i + number, 5.0) > 0.4:
				draw_rect(Rect2(glass.position + Vector2(
					fmod(i * 11.5 + number * 7.0, glass.size.x - 1.0), 1.0 + fmod(i * 4.5 + number * 3.0, 10.0)), Vector2(0.5, 0.5)),
					Color("dfe6ff"))
	var cloud := Color(light.sky_bottom.lightened(0.45), 0.75 if light.height > 0.0 else 0.18)
	var wide := glass.size.x + 30.0
	for i in 2:
		var x := fmod(i * 31.0 + number * 17.0 + _time * 0.9, wide) - 15.0
		_draw_inside(glass, Rect2(x, 3.0 + i * 4.0 + number % 3, 12, 2.5), cloud)
		_draw_inside(glass, Rect2(x + 2.5, 1.5 + i * 4.0 + number % 3, 6, 1.5), cloud)
	# The city in the distance, with lights in the evening.
	var city := light.sky_bottom.lerp(light.sky_top, 0.55).darkened(0.18)
	for i in 6:
		var high := 3.5 + fmod((i + number * 5) * 3.7, _CITY_HEIGHT - 3.0)
		var house := Rect2(i * 5.5, glass.size.y - high, 5.0, high)
		_draw_inside(glass, house, city)
		if light.lamps > 0.3:
			for j in 3:
				if (i * 7 + j * 3 + number) % 4 < 2:
					_draw_inside(glass, Rect2(house.position + Vector2(1.0 + j % 2 * 2.0, 1.5 + j * 2.0), Vector2(0.5, 1)), Color("ffd37a"))
	draw_texture_rect(
		_PICTURE, Rect2(glass.position - _GLASS_PLACE / MapView.DETAIL, _PICTURE.get_size() / MapView.DETAIL), false)


func _draw_inside(glass: Rect2, part: Rect2, color: Color) -> void:
	part.position += glass.position
	var seen := glass.intersection(part)
	if seen.has_area():
		draw_rect(seen, color)


## We look down on the walls at the sides, and see only the edge of the glass.
func _draw_side(pane: Pane) -> void:
	draw_rect(pane.area.grow(1.5), _LINE_COLOR)
	draw_rect(pane.area.grow(1.0), _FRAME_COLOR)
	draw_rect(pane.area, light.sky_bottom.lerp(light.sky_top, 0.3))
	draw_rect(Rect2(pane.area.position + Vector2(0, pane.area.size.y / 2.0 - 0.5), Vector2(pane.area.size.x, 1)), _FRAME_COLOR)
