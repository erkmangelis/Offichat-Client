class_name EntranceView
extends Control
## The entrance of an office with people who come and go, as a picture behind the sign-in form.

const _ZOOM := 3.0
const _WALK_SPEED := 46.0
const _EVERY_SECONDS := 2.6
## Skin, hair style, hair, top, bottoms, outfit and extra.
const _LOOKS: Array = [
	[0, 4, 4, 3, 1, 2, 0], [2, 7, 0, 9, 1, 3, 1], [1, 0, 1, 5, 0, 1, 0], [4, 5, 0, 2, 0, 0, 2],
	[0, 1, 3, 7, 5, 4, 0], [1, 8, 1, 1, 0, 2, 0], [5, 6, 0, 6, 2, 0, 4], [3, 2, 2, 4, 4, 1, 3]]
const _DOOR_TILE := Vector2i(13, 10)
const _ROWS: Array[String] = [
	"............................", "............................", "............................",
	"............................", "......,,,,,......,,,,,......", "......,,,,,......,,,,,......",
	"......,,,,,......,,,,,......", "............................", "............................",
	"............................", "#############..#############", "#############..#############",
	"____________________________", "____________________________", "____________________________",
	"____________________________", "____________________________",
]
## Type, tile, width, height, and which way it faces.
const _ITEMS: Array = [
	["door", 13, 10, 2, 2, "down"], ["doormat", 13, 9, 2, 1, "down"], ["plant", 11, 12, 1, 1, "down"],
	["plant", 16, 12, 1, 1, "down"], ["sofa", 7, 4, 3, 1, "down"], ["coffeeTable", 7, 6, 2, 1, "down"],
	["plant", 11, 4, 1, 1, "down"], ["desk", 18, 5, 2, 1, "down"], ["chair", 18, 6, 1, 1, "up"],
	["bookshelf", 20, 3, 2, 1, "down"], ["plant", 17, 3, 1, 1, "down"], ["waterCooler", 16, 8, 1, 1, "down"],
	["plant", 5, 8, 1, 1, "down"], ["plant", 22, 8, 1, 1, "down"],
]


class Walk:
	extends RefCounted
	var sprite: AvatarSprite
	var path: Array[Vector2]


var _world := Node2D.new()
var _map_view := MapView.new()
var _light := RoomLight.new()
var _walks: Array[Walk] = []
var _count := 0
var _wait := 0.3


func _ready() -> void:
	clip_contents = true
	_world.scale = Vector2.ONE * _ZOOM
	add_child(_world)
	_world.add_child(_map_view)
	_world.add_child(_light)
	var map := _create_map()
	_map_view.show_map(map)
	_light.show_map(map)
	_map_view.show_lights(_light.lights)
	resized.connect(_arrange)
	_arrange()


## The name of an office that somebody was invited to.
func show_sign(text: String) -> void:
	_map_view.door_sign = text
	_light.door_sign = text


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = _EVERY_SECONDS
		_send_somebody()
	for walk: Walk in _walks.duplicate():
		_step(walk, _WALK_SPEED * delta)


func _arrange() -> void:
	var door := (Vector2(_DOOR_TILE) + Vector2(1, 1)) * 16.0 * _ZOOM
	_world.position = (Vector2(size.x / 2.0, size.y * 0.58) - door).round()


## Everybody comes in through the door, and every third one goes out.
func _send_somebody() -> void:
	var walk := Walk.new()
	walk.sprite = AvatarSprite.create()
	walk.sprite.has_shadow = true
	walk.sprite.lights = _light.lights
	walk.sprite.daylight = _map_view.daylight
	var look := Look.new()
	var choice: Array = _LOOKS[_count % _LOOKS.size()]
	look.skin = choice[0]
	look.hair_style = choice[1]
	look.hair = choice[2]
	look.shirt = choice[3]
	look.pants = choice[4]
	look.outfit = choice[5]
	look.accessory = choice[6]
	var side := -1.0 if _count % 2 == 0 else 1.0
	var door := (Vector2(_DOOR_TILE) + Vector2(1, 1)) * 16.0
	walk.path = [
		door + Vector2(side * 190, 50), door + Vector2(side * 6, 46), door + Vector2(side * 6, -40),
		door + Vector2(side * 30, -72), door + Vector2(side * 30, -210)]
	if _count % 3 == 2:
		walk.path.reverse()
	_count += 1
	walk.sprite.look = look
	walk.sprite.pose = "walk"
	walk.sprite.position = walk.path.pop_front()
	_walks.append(walk)
	_map_view.things.add_child(walk.sprite)


func _step(walk: Walk, distance: float) -> void:
	var to_next := walk.path[0] - walk.sprite.position
	if to_next.length() > distance:
		walk.sprite.facing = Walker.facing_of(to_next)
		walk.sprite.position += to_next.normalized() * distance
		return
	walk.sprite.position = walk.path.pop_front()
	if walk.path.is_empty():
		walk.sprite.queue_free()
		_walks.erase(walk)


static func _create_map() -> OfficeMap:
	var types := {}
	var objects: Array[Dictionary] = []
	for item: Array in _ITEMS:
		types[item[0]] = {"width": item[3], "height": item[4], "solid": false, "seat": item[0] in ["chair", "sofa"]}
		objects.append({"type": item[0], "x": item[1], "y": item[2], "facing": item[5]})
	return OfficeMap.from_message({
		"tileSize": 16, "rows": _ROWS, "zones": [], "objectTypes": types, "objects": objects})
