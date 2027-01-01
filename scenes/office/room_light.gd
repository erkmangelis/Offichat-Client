class_name RoomLight
extends Node2D
## The light in the office. It darkens what lies under it, except where the sun falls in through a window or a lamp is
## on. The sun moves with the hour. In the evening the light is on in rooms with somebody in them.

## Above the people, and below their names.
const _LAYER := 5
const _REFRESH_SECONDS := 10.0
const _SWITCH_SPEED := 2.5
## The wall at the back is higher than the map.
const _ABOVE := 40.0
## How high the glass begins and ends above the floor, for the length of the light.
const _SILL := 10.0
const _TOP := 46.0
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
const _BEAM := 0.16
const _PATCH := 0.11

## Shows the picture of the light, multiplied with what is below.
var _shade := Sprite2D.new()
var _view := SubViewport.new()
var _base := Node2D.new()
var _glow := Node2D.new()
var _rays := Node2D.new()
var _map: OfficeMap
var _panes: Array[OfficeWindows.Pane] = []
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
	_rays.material = add
	_base.draw.connect(_draw_base)
	_glow.draw.connect(_draw_glow)
	_rays.draw.connect(_draw_rays)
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
	add_child(_rays)


func show_map(map: OfficeMap) -> void:
	_map = map
	_panes = OfficeWindows.find(map)
	_rooms.clear()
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
		for part: Node2D in [_base, _glow, _rays]:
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
	for pane in _panes:
		for patch in patches(pane, _light):
			_glow.draw_colored_polygon(patch, _light.beam * (0.30 * _light.strength))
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
				_glow.draw_rect(Rect2(DoorView.SIGN_AREA.position + Vector2(
					item.tiles.position.x, item.tiles.end.y) * _map.tile_size, DoorView.SIGN_AREA.size), Color(0.6, 0.55, 0.4) * _light.lamps)


## What can be seen of the light itself: from the glass to the floor, and where it lands.
func _draw_rays() -> void:
	var color := _light.beam
	for pane in _panes:
		for patch in patches(pane, _light):
			_rays.draw_colored_polygon(patch, Color(color, _PATCH * _light.strength))
		if pane.side == "roof" or not _reaches(pane, _light):
			continue
		var start: PackedVector2Array
		if pane.side == "back":
			start = [Vector2(pane.area.position.x, pane.area.get_center().y), Vector2(pane.area.end.x, pane.area.get_center().y)]
		else:
			var x := pane.room.position.x if pane.side == "left" else pane.room.end.x
			start = [Vector2(x, pane.area.end.y), Vector2(x, pane.area.position.y)]
		var far := _light.shift * _TOP
		var foot := _foot(pane)
		var bright := Color(color, _BEAM * _light.strength)
		var none := Color(color, 0.0)
		# In strips, as the colour between corners of a large shape isn't even.
		var steps := 8
		for i in steps:
			var a := float(i) / steps
			var b := float(i + 1) / steps
			var strip := PackedVector2Array([
				start[0].lerp(foot[0] + far, a), start[1].lerp(foot[1] + far, a),
				start[1].lerp(foot[1] + far, b), start[0].lerp(foot[0] + far, b)])
			for part in Geometry2D.intersect_polygons(strip, _reach_of(pane)):
				_rays.draw_colored_polygon(part, bright.lerp(none, (a + b) / 2.0))
	if _light.lamps > 0.0:
		for item in _map.items:
			if item.type == "lamp":
				var place: Vector2 = Vector2(item.tiles.position * _map.tile_size) + _LAMPS["lamp"][0]
				_rays.draw_texture_rect(
					_round, Rect2(place - Vector2.ONE * 24.0, Vector2.ONE * 48.0), false,
					Color(1.0, 0.78, 0.47, 0.4 * _light.lamps))


## The ends of the lower edge of a window, on the floor.
static func _foot(pane: OfficeWindows.Pane) -> PackedVector2Array:
	match pane.side:
		"back":
			return [Vector2(pane.area.position.x, pane.room.position.y), Vector2(pane.area.end.x, pane.room.position.y)]
		"left":
			return [Vector2(pane.room.position.x, pane.area.end.y), Vector2(pane.room.position.x, pane.area.position.y)]
		_:
			return [Vector2(pane.room.end.x, pane.area.end.y), Vector2(pane.room.end.x, pane.area.position.y)]


static func _reaches(pane: OfficeWindows.Pane, light: Daylight) -> bool:
	if light.strength <= 0.0:
		return false
	match pane.side:
		"left":
			return light.shift.x > 0.3
		"right":
			return light.shift.x < -0.3
	return true


## The floor that a window lights, and the wall that it is in.
static func _reach_of(pane: OfficeWindows.Pane) -> PackedVector2Array:
	var room := pane.room
	if pane.side == "back":
		room = room.grow_side(SIDE_TOP, _ABOVE)
	return [room.position, Vector2(room.end.x, room.position.y), room.end, Vector2(room.position.x, room.end.y)]


## Where the sun lands on the floor: a piece for each part of the glass between the bars.
static func patches(pane: OfficeWindows.Pane, light: Daylight) -> Array[PackedVector2Array]:
	var found: Array[PackedVector2Array] = []
	if not _reaches(pane, light):
		return found
	var bar := 0.05
	var spans: Array[Vector2] = [Vector2(0.0, 0.5 - bar / 2.0), Vector2(0.5 + bar / 2.0, 1.0)]
	# From the sill up. The bar across is in the upper half of a window.
	var rows: Array[Vector2] = [Vector2(0.0, 0.62), Vector2(0.67, 1.0)]
	for span in spans:
		for row in rows:
			var piece: PackedVector2Array
			if pane.side == "roof":
				# The light comes from high above, so it wanders across the floor.
				var area := pane.area
				area.position += light.shift * Vector2(34.0, 12.0)
				var lean := light.shift.x * area.size.y * 0.35
				for corner: Vector2 in [Vector2(span.x, row.x), Vector2(span.y, row.x), Vector2(span.y, row.y), Vector2(span.x, row.y)]:
					piece.append(area.position + corner * area.size + Vector2(lean * (corner.y - 0.5), 0))
			else:
				var foot := _foot(pane)
				var near := light.shift * lerpf(_SILL, _TOP, row.x)
				var far := light.shift * lerpf(_SILL, _TOP, row.y)
				var a := foot[0].lerp(foot[1], span.x)
				var b := foot[0].lerp(foot[1], span.y)
				piece = [a + near, b + near, b + far, a + far]
			found.append_array(Geometry2D.intersect_polygons(piece, _reach_of(pane)))
	return found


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
