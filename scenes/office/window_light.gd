class_name WindowLight
extends RefCounted
## Daylight inside comes through the windows, so shadows fall away from the nearest ones. They are clear there and soft
## deeper in the room. The hour decides which side is brighter, and how long they are. Outside it is the sun itself.

const _STREET := "_"
## How high the middle of a window is, and how far behind the wall the light seems to start.
const _HEIGHT := 40.0
const _BEHIND := 10.0
## For each pixel of height, before the hour changes it.
const _SHORTEST := 0.45
const _LONGEST := 1.1
## Longer when the sun is low, and shorter at noon.
const _LOW_SUN := 1.15
const _HIGH_SUN := 0.8
## How much brighter windows on the side of the sun are, and how much it pushes shadows to the other side.
const _SUN_SIDE := 0.7
const _SUN_PUSH := 0.25
## Up to here shadows are clear, and from there on they are as soft as they get.
const _CLEAR := 24.0
const _SOFT := 200.0
const _SOFTEST := 0.6


class Source:
	extends RefCounted
	## On the floor.
	var place: Vector2
	## What it shines on, as far as the walls.
	var area: Rect2
	## -1 on the left, 1 on the right, and 0 at the back.
	var side := 0


var _map: OfficeMap
var _windows: Array[Source] = []


func _init(map: OfficeMap, panes: Array[OfficeWindows.Pane]) -> void:
	_map = map
	for pane in panes:
		var window := Source.new()
		var inward := Vector2.DOWN
		window.place = Vector2(pane.area.get_center().x, map.tile_size)
		if pane.side != "back":
			window.side = -1 if pane.side == "left" else 1
			inward = Vector2(-window.side, 0)
			var wall := map.tile_size if window.side < 0 else (map.size.x - 1) * map.tile_size
			window.place = Vector2(wall, pane.area.get_center().y)
		window.area = map.room_around(map.tile_at(window.place + inward))
		window.place -= inward * _BEHIND
		_windows.append(window)


## How far a shadow falls on the floor at a place, for each pixel of height.
func shift_at(place: Vector2, sun: Daylight) -> Vector2:
	if _is_outside(place):
		return sun.shift
	# 1 when the sun is on the right, in the morning.
	var sun_side := -sun.shift.x / Daylight.LONGEST
	var sum := Vector2.ZERO
	var whole := 0.0
	var nearest := INF
	for window in _windows:
		if window.area.has_point(place):
			var away := place - window.place
			var far := maxf(away.length(), 1.0)
			# The nearest one counts by far the most, but they take over from each other without a jump.
			var weight := (1.0 + _SUN_SIDE * sun_side * window.side) / pow(far, 4.0)
			sum += away / far * weight
			whole += weight
			nearest = minf(nearest, far)
	if whole <= 0.0:
		return sun.shift
	# Between two windows that are as near, the light comes from both sides and the shadow is short.
	var long := clampf(nearest / _HEIGHT, _SHORTEST, _LONGEST) * lerpf(_LOW_SUN, _HIGH_SUN, clampf(sun.height, 0.0, 1.0))
	return (sum / whole * long + Vector2(sun.shift.x * _SUN_PUSH, 0.0)).limit_length(Daylight.LONGEST)


## How clear shadows are at a place, from 0 to 1.
func clarity_at(place: Vector2) -> float:
	if _is_outside(place):
		return 1.0
	var nearest := INF
	for window in _windows:
		if window.area.has_point(place):
			nearest = minf(nearest, place.distance_to(window.place))
	return lerpf(1.0, _SOFTEST, smoothstep(_CLEAR, _SOFT, nearest)) if nearest < INF else _SOFTEST


## The same for the whole map, with a pixel for each tile.
func clarity_picture() -> ImageTexture:
	var image := Image.create_empty(_map.size.x, _map.size.y, false, Image.FORMAT_L8)
	for y in _map.size.y:
		for x in _map.size.x:
			var clarity := clarity_at(_map.center_of(Vector2i(x, y)))
			image.set_pixel(x, y, Color(clarity, clarity, clarity))
	return ImageTexture.create_from_image(image)


func _is_outside(place: Vector2) -> bool:
	if _windows.is_empty():
		return true
	var tile := _map.tile_at(place)
	return tile.y < 0 or tile.y >= _map.size.y or tile.x < 0 or tile.x >= _map.size.x or _map.rows[tile.y][tile.x] == _STREET
