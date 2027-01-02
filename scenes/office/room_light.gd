class_name RoomLight
extends Node2D
## The light in the office follows the hour. It darkens what lies under it in the evening, except around lamps. Then the
## light is also on in rooms with somebody in them.

## Above the people, and below their names.
const _LAYER := 5
const _REFRESH_SECONDS := 10.0
const _SWITCH_SPEED := 2.5
## The wall at the back is higher than the map.
const _ABOVE := 40.0
## What shines in the evening: where its light is, from the top left of its tiles, how far it goes, and its colour.
const _LAMPS: Dictionary[String, Array] = {
	"lamp": [Vector2(8, -8), 76.0, Color(1.0, 0.72, 0.42)],
	"desk": [Vector2(14, 4), 34.0, Color(0.42, 0.62, 0.95)],
	"arcade": [Vector2(8, 4), 38.0, Color(0.85, 0.42, 0.85)],
	"counter": [Vector2(16, -2), 50.0, Color(0.85, 0.68, 0.45)],
	"coffeeMachine": [Vector2(8, 0), 44.0, Color(0.9, 0.7, 0.45)],
	"door": [Vector2(16, 26), 78.0, Color(0.95, 0.74, 0.46)],
	"stage": [Vector2(32, 22), 52.0, Color(0.8, 0.6, 0.38)],
}
const _ROOM_LIGHT := Color(0.46, 0.38, 0.24)
const _GLOW := 0.75

## The lamps and ceiling lights that cast shadows, and how bright they are now.
var lights: Array[IndoorLight] = []

## What is written next to the door.
var door_sign := DoorView.SIGN

## Shows the picture of the light, multiplied with what is below.
var _shade := Sprite2D.new()
var _view := SubViewport.new()
var _base := Node2D.new()
var _glow := Node2D.new()
## The bulbs themselves.
var _bulbs := Node2D.new()
var _map: OfficeMap
var _light := Daylight.now()
## How bright the lamps of a room are, from 0 to 1.
var _rooms: Dictionary[OfficeMap.Zone, float] = {}
var _wait := 0.0
var _round: GradientTexture2D


func _ready() -> void:
	z_index = _LAYER
	_round = _create_round()
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_bulbs.material = add
	_base.draw.connect(_draw_base)
	_glow.draw.connect(_draw_glow)
	_bulbs.draw.connect(_draw_bulbs)
	_view.add_child(_base)
	_view.add_child(_glow)
	add_child(_view)
	var multiply := CanvasItemMaterial.new()
	multiply.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_shade.material = multiply
	_shade.texture = _view.get_texture()
	_shade.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_shade.centered = false
	_shade.position = Vector2(0, -_ABOVE)
	add_child(_shade)
	add_child(_bulbs)


func show_map(map: OfficeMap) -> void:
	_map = map
	_rooms.clear()
	lights = IndoorLight.find(map)
	for zone in map.zones:
		if zone.is_private:
			_rooms[zone] = 0.0
	_view.size = Vector2i(map.size * map.tile_size) + Vector2i(0, int(_ABOVE))
	_base.position = Vector2(0, _ABOVE)
	_glow.position = _base.position
	_wait = 0.0


func _process(delta: float) -> void:
	if _map == null:
		return
	_wait -= delta
	var has_changed := _wait <= 0.0
	if has_changed:
		_wait = _REFRESH_SECONDS
		_light = Daylight.now()
	for zone in _rooms:
		var goal := 1.0 if _has_somebody(zone) else 0.0
		if _rooms[zone] != goal:
			_rooms[zone] = move_toward(_rooms[zone], goal, delta * _SWITCH_SPEED)
			has_changed = true
	if has_changed:
		for light in lights:
			light.brightness = _light.lamps * (_rooms[light.zone] if light.zone != null else 1.0)
		for part: Node2D in [_base, _glow, _bulbs]:
			part.queue_redraw()
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _has_somebody(zone: OfficeMap.Zone) -> bool:
	for person: Person in Office.people.values():
		if zone.tiles.has_point(_map.tile_at(person.position)):
			return true
	return false


func _draw_base() -> void:
	var side := _map.tile_size
	_base.draw_rect(Rect2(0, -_ABOVE, _map.size.x * side, _map.size.y * side + _ABOVE), _light.inside)
	# The street, with the front of the building.
	for y in _map.size.y:
		if _map.rows[y].contains("_"):
			var top := (y - 1) * side
			_base.draw_rect(Rect2(0, top, _map.size.x * side, _map.size.y * side - top), _light.outside)
			break


func _draw_glow() -> void:
	if _light.lamps <= 0.0:
		return
	for zone in _rooms:
		if _rooms[zone] > 0.0:
			var area := Rect2(zone.tiles.position * _map.tile_size, zone.tiles.size * _map.tile_size)
			if zone.tiles.position.y <= 1:
				area = area.grow_side(SIDE_TOP, _ABOVE)
			_glow.draw_rect(area, _ROOM_LIGHT * (_rooms[zone] * _light.lamps))
	for item in _map.items:
		if _LAMPS.has(item.type):
			var lamp := _LAMPS[item.type]
			var place: Vector2 = Vector2(item.tiles.position * _map.tile_size) + lamp[0]
			var reach: float = lamp[1]
			_glow.draw_texture_rect(
				_round, Rect2(place - Vector2.ONE * reach, Vector2.ONE * reach * 2.0), false,
				Color(lamp[2] as Color, _GLOW * _light.lamps))
			if item.type == "door":
				# The sign is lit as well.
				var area := DoorView.sign_area(door_sign)
				area.position += Vector2(item.tiles.position.x, item.tiles.end.y) * _map.tile_size
				_glow.draw_rect(area, Color(0.6, 0.55, 0.4) * _light.lamps)


func _draw_bulbs() -> void:
	if _light.lamps <= 0.0:
		return
	for item in _map.items:
		if item.type == "lamp":
			var place: Vector2 = Vector2(item.tiles.position * _map.tile_size) + _LAMPS["lamp"][0]
			_bulbs.draw_texture_rect(
				_round, Rect2(place - Vector2.ONE * 24.0, Vector2.ONE * 48.0), false,
				Color(1.0, 0.78, 0.47, 0.4 * _light.lamps))


static func _create_round() -> GradientTexture2D:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 0.55, 1.0])
	fade.colors = PackedColorArray([
		Color.WHITE, Color(1, 1, 1, 0.62), Color(1, 1, 1, 0.2), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = fade
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture
