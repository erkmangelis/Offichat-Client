class_name IndoorLight
extends RefCounted
## A lamp on the floor, or the light on the ceiling of a private room. Things and people cast shadows away from it when
## it is on, see FloorShadows and AvatarSprite. RoomLight switches it.

const _LAMP := "lamp"
## From the top left of the tile of a lamp to its foot, and how high its bulb is.
const _FOOT := Vector2(8, 9)
const _BULB := 27.0
const _CEILING := 56.0
## How far the shadows of a lamp reach.
const _REACH := 130.0
const _LAMP_DARKNESS := 0.6
const _CEILING_DARKNESS := 0.38
## Shadows of people for each pixel of their height, at least and at most.
const _SHORTEST := 0.2
const _LONGEST := 1.3

## On the floor below the light.
var place: Vector2
var height: float
## 0 if it is the same in the whole room.
var reach := 0.0
var darkness: float
## Where it shines, as far as the walls.
var area: Rect2
## The lamp itself, which casts no shadow of its own light, or null.
var item: OfficeMap.Item
## The room with this light on its ceiling, or null.
var zone: OfficeMap.Zone
## From 0 to 1.
var brightness := 0.0


static func find(map: OfficeMap) -> Array[IndoorLight]:
	var lights: Array[IndoorLight] = []
	var side := map.tile_size
	for each in map.items:
		if each.type == _LAMP:
			var lamp := IndoorLight.new()
			lamp.item = each
			lamp.place = Vector2(each.tiles.position * side) + _FOOT
			lamp.height = _BULB
			lamp.reach = _REACH
			lamp.darkness = _LAMP_DARKNESS
			lamp.area = map.room_around(each.tiles.position).intersection(
				Rect2(lamp.place, Vector2.ZERO).grow(_REACH))
			lights.append(lamp)
	for each in map.zones:
		if each.is_private:
			var ceiling := IndoorLight.new()
			ceiling.zone = each
			ceiling.area = Rect2(each.tiles.position * side, each.tiles.size * side)
			ceiling.place = ceiling.area.get_center()
			ceiling.height = _CEILING
			ceiling.darkness = _CEILING_DARKNESS
			lights.append(ceiling)
	return lights


## How dark a shadow is at a place, from 0 to 1. The same as in lamp_shadow.gdshader.
func darkness_at(where: Vector2) -> float:
	if brightness <= 0.0 or not area.has_point(where):
		return 0.0
	var fade := 1.0
	if reach > 0.0:
		fade = maxf(1.0 - where.distance_squared_to(place) / (reach * reach), 0.0)
	return darkness * brightness * fade * fade


## How far the shadow of somebody at a place falls for each pixel of their height.
func shift_at(where: Vector2) -> Vector2:
	var away := (where - place) / height
	if away.is_zero_approx():
		away = Vector2.UP
	return away.normalized() * clampf(away.length(), _SHORTEST, _LONGEST)
