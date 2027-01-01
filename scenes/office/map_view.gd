class_name MapView
extends Node2D
## Draws the map that the server sent. Avatars go in "things", where whoever stands lower is in front.

const _TILES: Texture2D = preload("res://assets/tiles/tiles.png")
const _FURNITURE_PATH := "res://assets/furniture/%s.png"
const _TILE_COLUMNS: Dictionary[String, int] = {".": 0, ",": 1, ":": 2, ";": 3, "_": 6}
const _WALL_TOP := 4
const _WALL_FRONT := 5
const _FLAT_ITEMS: Array[String] = ["rug", "stage", "doormat"]
const _DOOR := "door"
const _MISSING_COLOR := Color("8a6a9a")

var things := Node2D.new()

var _map: OfficeMap


func _ready() -> void:
	things.name = "Things"
	things.y_sort_enabled = true
	# The floor is one step below everything, and flat things lie on it.
	z_index = -1
	things.z_index = 1
	add_child(things)


func show_map(map: OfficeMap) -> void:
	_map = map
	for child in things.get_children():
		child.queue_free()
	for item in map.items:
		things.add_child(_create_item(item))
	queue_redraw()


func _draw() -> void:
	if _map == null:
		return
	var tile_size := Vector2.ONE * _map.tile_size
	for y in _map.size.y:
		for x in _map.size.x:
			var tile := _map.rows[y][x]
			if tile == OfficeMap.VOID:
				continue
			var column: int = _TILE_COLUMNS.get(tile, 0)
			if tile == OfficeMap.WALL:
				# A wall with floor below it shows its front.
				var below := _map.rows[y + 1][x] if y + 1 < _map.size.y else OfficeMap.WALL
				column = _WALL_TOP if below == OfficeMap.WALL else _WALL_FRONT
			draw_texture_rect_region(
				_TILES,
				Rect2(Vector2(x, y) * tile_size, tile_size),
				Rect2(Vector2(column * _TILES.get_height(), 0), Vector2.ONE * _TILES.get_height()))


## Pictures stand on the bottom edge of the tiles they take up, and may be taller than them.
func _create_item(item: OfficeMap.Item) -> Node2D:
	var area := Rect2(item.tiles.position * _map.tile_size, item.tiles.size * _map.tile_size)
	var node := DoorView.new() if item.type == _DOOR else Node2D.new()
	node.position = Vector2(area.position.x, area.end.y)
	if _FLAT_ITEMS.has(item.type):
		node.z_index = -1
	elif item.is_seat and item.facing != "up":
		# Whoever sits here stands in the middle of the tile and belongs in front of the seat.
		node.position.y = area.get_center().y - 1.0

	if node is DoorView:
		return node
	var texture := _find_texture(item)
	if texture == null:
		push_warning("No picture for map object '%s'." % item.type)
		var box := ColorRect.new()
		box.color = _MISSING_COLOR
		box.size = area.size
		box.position = area.position - node.position
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node.add_child(box)
		return node

	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.position = Vector2(
		(area.size.x - texture.get_width()) / 2.0,
		area.end.y - node.position.y - texture.get_height())
	node.add_child(sprite)
	return node


func _find_texture(item: OfficeMap.Item) -> Texture2D:
	for file: String in [item.type + "_" + item.facing, item.type]:
		if ResourceLoader.exists(_FURNITURE_PATH % file):
			return load(_FURNITURE_PATH % file)
	return null
