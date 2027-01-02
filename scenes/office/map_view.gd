class_name MapView
extends Node2D
## Draws the map that the server sent. Avatars go in "things", where whoever stands lower is in front.
## The pictures have twice the detail of the map: 32 pixels to a tile, where the map has 16.

const DETAIL := 2.0
## How many tiles the wall at the back is high. It rises above the map.
const BACK_WALL := 3
const PIXELS := preload("res://scenes/office/pixels.tres")
const _FLOORS: Dictionary[String, Texture2D] = {
	".": preload("res://assets/room/floor_wood.png"),
	",": preload("res://assets/room/floor_carpet.png"),
	":": preload("res://assets/room/floor_kitchen.png"),
	";": preload("res://assets/room/floor_lounge.png"),
	"_": preload("res://assets/room/floor_street.png"),
}
const _TALL_WALL := preload("res://assets/room/wall_tall.png")
const _LOW_WALL := preload("res://assets/room/wall_low.png")
const _WALL_TOP := Color("4d5f66")
const _WALL_EDGE := Color("6b7f86")
const _WALL_LINE := Color("37434c")
const _WALL_SHADE := Color(0.1, 0.06, 0.16, 0.16)
const _FURNITURE_PATH := "res://assets/furniture/%s.png"
## The empty border that pictures of furniture have around the tiles they stand on, for their shadows.
const BORDER := Vector2(32, 8)
const _FLAT_ITEMS: Array[String] = ["rug", "stage", "doormat"]
const _DOOR := "door"
const _STREET := "_"
const _AROUND := 24
const _CHAIR := "chair"
## Texts are larger than the map, like the names above people.
const _PLATE_SCALE := 1.0 / 3.0
const _PLATE_WIDTH := 125.0
const _MISSING_COLOR := Color("8a6a9a")

var things := Node2D.new()
var windows := OfficeWindows.new()
## For the shadows of people.
var daylight: WindowLight
## Whether things have shadows. Set it before this enters the tree.
var has_shadows := true

## What is written next to the door.
var door_sign := DoorView.SIGN:
	set(value):
		door_sign = value
		for thing in things.get_children():
			if thing is DoorView:
				(thing as DoorView).text = value
				(thing as DoorView).queue_redraw()

## Whether the street goes on past the ends of the map, for views that show more than it.
var has_street_around := false

var _map: OfficeMap
## From the floor up: what lies on it, the shadows, and the walls.
var _flat := Node2D.new()
var _shadows: FloorShadows
var _walls := Node2D.new()
## The names at desks, which lie on the floor.
var _plates := Node2D.new()
## The basket and the bowl of the pet.
var _pet_things := Node2D.new()
var _pet: Pet
var _frame := Node2D.new()
var _desks: Dictionary[OfficeMap.Item, DeskView] = {}
var _chairs: Dictionary[OfficeMap.Item, Sprite2D] = {}
## The desk in a frame.
var _marked: OfficeMap.Item


func _ready() -> void:
	things.name = "Things"
	things.y_sort_enabled = true
	# The floor is one step below everything.
	z_index = -1
	things.z_index = 1
	material = PIXELS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	things.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pet_things.material = PIXELS
	_pet_things.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_pet_things.draw.connect(func() -> void:
		if _pet != null:
			PetView.draw_things(_pet_things, _pet, _map.tile_size))
	_walls.material = PIXELS
	_walls.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_walls.draw.connect(_draw_walls)
	add_child(_flat)
	if has_shadows:
		_shadows = FloorShadows.new()
		add_child(_shadows)
	add_child(_pet_things)
	add_child(_walls)
	add_child(windows)
	add_child(_plates)
	add_child(_frame)
	_frame.draw.connect(_draw_mark)
	add_child(things)


func show_map(map: OfficeMap) -> void:
	_map = map
	windows.show_map(map)
	daylight = WindowLight.new(map, windows.panes)
	for child in things.get_children() + _flat.get_children():
		child.queue_free()
	UiParts.clear(_plates)
	_desks.clear()
	_chairs.clear()
	mark(null)
	if _shadows != null:
		_shadows.show_map(map, daylight)
	for item in map.items:
		(_flat if _FLAT_ITEMS.has(item.type) else things).add_child(_create_item(item))
	queue_redraw()
	_walls.queue_redraw()


## Whose desks these are. For the map that is shown.
func show_desks(desks: Array[Desk], my_id: int, has_names := true) -> void:
	UiParts.clear(_plates)
	for desk in desks:
		if not _desks.has(desk.item):
			continue
		_desks[desk.item].desk = desk
		var seats := _map.seats_at(desk.item)
		for seat in seats:
			if _chairs.has(seat):
				_chairs[seat].texture = (
					DeskArt.chair(desk.look.chair, seat.facing) if desk.look != null else _find_texture(seat))
		if has_names and desk.owner != 0:
			_plates.add_child(_create_plate(desk, seats, desk.owner == my_id))


## Where the things of this pet are, or nothing for null. For the map that is shown.
func show_pet_things(pet: Pet) -> void:
	_pet = pet
	_pet_things.queue_redraw()


## Puts a frame around a desk, or none.
func mark(desk: OfficeMap.Item) -> void:
	if desk != _marked:
		_marked = desk
		_frame.queue_redraw()


func _create_plate(desk: Desk, seats: Array[OfficeMap.Item], is_mine: bool) -> Label:
	var plate := UiParts.whole_label(desk.owner_name)
	var box := GameTheme.frame(GameTheme.ACCENT if is_mine else GameTheme.BUTTON, 2, Vector2(8, 1))
	plate.add_theme_stylebox_override("normal", box)
	plate.add_theme_font_size_override("font_size", 15)
	plate.add_theme_color_override("font_color", GameTheme.EDGE if is_mine else Color.WHITE)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.scale = Vector2.ONE * _PLATE_SCALE
	# Next to the chair, where nothing else is, or in front of the desk when nobody sits on this side of it.
	var tiles := desk.item.tiles
	var at := Vector2(tiles.get_center().x, tiles.end.y) * _map.tile_size + Vector2(0, 1)
	var side := 0.5
	for seat in seats:
		if seat.tiles.position.y == tiles.end.y:
			side = 0.0 if seat.tiles.position.x < tiles.end.x - 1 else 1.0
			at = Vector2(seat.tiles.end.x - side, seat.tiles.position.y + 0.3) * _map.tile_size
	if plate.get_minimum_size().x > _PLATE_WIDTH:
		plate.clip_text = true
		plate.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		plate.custom_minimum_size.x = _PLATE_WIDTH
	plate.resized.connect(func() -> void: plate.position = at - Vector2(plate.size.x * side * _PLATE_SCALE, 0))
	return plate


func _draw_mark() -> void:
	if _marked == null:
		return
	var area := Rect2(_marked.tiles.position * _map.tile_size, _marked.tiles.size * _map.tile_size)
	# A desk rises above its tiles.
	area = area.grow_individual(2, 13, 2, 2)
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var at := area.position + area.size * corner
		var inward := Vector2.ONE - corner * 2.0
		_frame.draw_rect(Rect2(at, Vector2(6, 1.5) * inward).abs(), GameTheme.ACCENT)
		_frame.draw_rect(Rect2(at, Vector2(1.5, 6) * inward).abs(), GameTheme.ACCENT)


## Lets these cast shadows too. For the map that is shown.
func show_lights(lights: Array[IndoorLight]) -> void:
	if _shadows != null:
		_shadows.show_lights(lights)


func _draw() -> void:
	if _map == null:
		return
	if has_street_around:
		_draw_street_around()
	for y in _map.size.y:
		for x in _map.size.x:
			var tile := _map.rows[y][x]
			if tile not in [OfficeMap.WALL, OfficeMap.VOID]:
				_draw_floor(x, y, _FLOORS.get(tile, _FLOORS["."]))


func _draw_street_around() -> void:
	var first := 0
	while first < _map.size.y and not _map.rows[first].contains(_STREET):
		first += 1
	if first == _map.size.y:
		return
	var side := float(_map.tile_size)
	var picture := _FLOORS[_STREET]
	var step := picture.get_size() / DETAIL
	# From where a picture begins, so that it goes on where the map's own street ends.
	var x := floorf(-_AROUND * side / step.x) * step.x
	while x < (_map.size.x + _AROUND) * side:
		var y := floorf(first * side / step.y) * step.y
		while y < (_map.size.y + _AROUND) * side:
			var top := maxf(y, first * side)
			draw_texture_rect_region(
				picture, Rect2(x, top, step.x, y + step.y - top),
				Rect2(0, (top - y) * DETAIL, step.x * DETAIL, (y + step.y - top) * DETAIL))
			y += step.y
		x += step.x


func _draw_walls() -> void:
	if _map == null:
		return
	for y in _map.size.y:
		for x in _map.size.x:
			if _map.rows[y][x] == OfficeMap.WALL:
				_draw_wall(x, y)


func _draw_floor(x: int, y: int, picture: Texture2D) -> void:
	var side := float(_map.tile_size)
	var area := Rect2(Vector2(x, y) * side, Vector2.ONE * side)
	draw_texture_rect_region(
		picture, area, Rect2((area.position * DETAIL).posmodv(picture.get_size()), area.size * DETAIL))
	# The foot of a wall takes some light away.
	if _is_wall(x, y - 1):
		draw_rect(Rect2(area.position, Vector2(side, 3)), _WALL_SHADE)
	if _is_wall(x - 1, y):
		draw_rect(Rect2(area.position, Vector2(2, side)), _WALL_SHADE)


## A wall with floor below it shows its front, and otherwise we look down on it.
func _draw_wall(x: int, y: int) -> void:
	var side := float(_map.tile_size)
	var place := Vector2(x, y) * side
	if not _is_wall(x, y + 1) and y + 1 < _map.size.y:
		var front := _TALL_WALL if y == 0 else _LOW_WALL
		var height := side * (BACK_WALL if y == 0 else 1)
		_walls.draw_texture_rect(front, Rect2(place.x, place.y + side - height, side, height), false)
		return
	if y == 0:
		place.y -= side * (BACK_WALL - 1)
	var size := Vector2(side, (y + 1) * side - place.y)
	_walls.draw_rect(Rect2(place, size), _WALL_TOP)
	for step: int in [-1, 1]:
		if not _is_wall(x + step, y) and x + step >= 0 and x + step < _map.size.x:
			var edge := place.x if step < 0 else place.x + side - 1.0
			_walls.draw_rect(Rect2(edge, place.y, 1, size.y), _WALL_EDGE)
			_walls.draw_rect(Rect2(edge + (0.0 if step < 0 else 0.5), place.y, 0.5, size.y), _WALL_LINE)
	if y > 0 and not _is_wall(x, y - 1):
		_walls.draw_rect(Rect2(place, Vector2(side, 1)), _WALL_EDGE)
		_walls.draw_rect(Rect2(place, Vector2(side, 0.5)), _WALL_LINE)


func _is_wall(x: int, y: int) -> bool:
	return Rect2i(Vector2i.ZERO, _map.size).has_point(Vector2i(x, y)) and _map.rows[y][x] == OfficeMap.WALL


## Pictures stand on the bottom edge of the tiles they take up, and may be taller than them.
func _create_item(item: OfficeMap.Item) -> Node2D:
	var area := Rect2(item.tiles.position * _map.tile_size, item.tiles.size * _map.tile_size)
	var node: Node2D = DoorView.new() if item.type == _DOOR else Node2D.new()
	node.position = Vector2(area.position.x, area.end.y)
	if item.is_seat and item.facing != "up":
		# Whoever sits here stands in the middle of the tile and belongs in front of the seat.
		node.position.y = area.get_center().y - 1.0

	if node is DoorView:
		(node as DoorView).text = door_sign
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

	if item.type == OfficeMap.DESK:
		node = DeskView.new(texture)
		node.position = Vector2(area.position.x, area.end.y)
		_desks[item] = node
		if _shadows != null:
			_shadows.add(texture.resource_path.get_file().get_basename(), item)
		return node

	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.material = PIXELS
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.centered = false
	sprite.scale = Vector2.ONE / DETAIL
	sprite.position = Vector2(
		-BORDER.x / DETAIL, area.end.y - node.position.y + (BORDER.y - texture.get_height()) / DETAIL)
	node.add_child(sprite)
	if item.type == _CHAIR:
		_chairs[item] = sprite
	if _shadows != null and not _FLAT_ITEMS.has(item.type):
		_shadows.add(texture.resource_path.get_file().get_basename(), item)
	return node


## Pictures may be for one direction ("chair_up"), and there may be several ("plant", "plant-2"), which take turns.
func _find_texture(item: OfficeMap.Item) -> Texture2D:
	var facing := _FURNITURE_PATH % (item.type + "_" + item.facing)
	if ResourceLoader.exists(facing):
		return load(facing)
	var kinds: Array[String] = []
	var next := _FURNITURE_PATH % item.type
	while ResourceLoader.exists(next):
		kinds.append(next)
		next = _FURNITURE_PATH % ("%s-%d" % [item.type, kinds.size() + 1])
	if kinds.is_empty():
		return null
	return load(kinds[(item.tiles.position.x / 2 + item.tiles.position.y) % kinds.size()])
