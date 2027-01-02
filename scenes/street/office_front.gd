class_name OfficeFront
extends Control
## An office as it is seen from the street: its front room, its door with the name next to it, and whoever is near.
## A click makes our character walk in.

signal pressed
## Our character went through the door.
signal arrived

const _TILES_HIGH := 14.0
const _WALK_SPEED := 62.0
const _STREET := preload("res://assets/room/floor_street.png")
const _WALL := preload("res://assets/room/wall_low.png")
const _WALL_TOP := Color("4d5f66")
const _SKY := Color("171b27")
const _GRASS: Array[Color] = [Color("3e5a48"), Color("48684f"), Color("56795c")]
const _TILE := 16.0
const _STREET_ROWS := 3
## From the middle of the door, when we wait on the street.
const _WAITING_PLACE := Vector2(-56, 31)

## Null for a place where there is no office yet.
var map: OfficeMap
var door_sign := ""

## These stay empty where there is no office.
var _world: Node2D
var _map_view: MapView
var _light: RoomLight
var _people: Dictionary[int, AvatarSprite] = {}
var _me: AvatarSprite
var _name: Label
var _way: Array[Vector2] = []
var _is_hovered := false


func _ready() -> void:
	clip_contents = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	resized.connect(_arrange)
	mouse_entered.connect(_hover.bind(true))
	mouse_exited.connect(_hover.bind(false))
	if map == null:
		return
	# The map is one step below everything, and has to be above what is drawn here.
	_world = Node2D.new()
	_map_view = MapView.new()
	_light = RoomLight.new()
	_world.z_index = 1
	add_child(_world)
	_map_view.door_sign = door_sign
	_light.door_sign = door_sign
	_world.add_child(_map_view)
	_world.add_child(_light)
	_map_view.show_map(map)
	_light.show_map(map)
	_map_view.show_lights(_light.lights)
	var fog := TextureRect.new()
	var colors := Gradient.new()
	colors.set_color(0, _SKY)
	colors.set_color(1, Color(_SKY, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = colors
	texture.fill_to = Vector2(0, 1)
	texture.width = 4
	fog.texture = texture
	fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fog.set_anchors_preset(Control.PRESET_TOP_WIDE)
	fog.offset_bottom = 90.0
	fog.z_index = 7
	add_child(fog)
	_arrange()


func show_people(people: Array[Person]) -> void:
	if map == null:
		return
	var here := {}
	for person in people:
		here[person.id] = true
		if not _people.has(person.id):
			_people[person.id] = _add_sprite()
		var sprite := _people[person.id]
		sprite.look = person.look
		sprite.position = person.position
		sprite.facing = person.facing
		sprite.pose = person.pose
	for id: int in _people.keys():
		if not here.has(id):
			_people[id].queue_free()
			_people.erase(id)


## We stand here. Null when we are in front of another door.
func show_me(look: Look, title: String) -> void:
	if map == null or is_walking():
		return
	if look == null:
		if _me != null:
			_me.queue_free()
			_me = null
		return
	if _me == null:
		_me = _add_sprite()
		_me.position = map.door_position() + _WAITING_PLACE
		_name = UiParts.whole_label("")
		_name.add_theme_font_size_override("font_size", 20)
		_name.scale = Vector2.ONE / 2.6
		_name.z_index = 8
		_name.add_theme_constant_override("outline_size", 8)
		_name.add_theme_color_override("font_outline_color", Color(GameTheme.EDGE, 0.85))
		_me.add_child(_name)
	_me.look = look
	_name.text = title
	_name.reset_size()
	_name.position = Vector2(-_name.size.x * _name.scale.x / 2.0, -44)


func is_walking() -> bool:
	return not _way.is_empty()


## Our character goes in. Then "arrived" follows.
func walk_in(look: Look, title: String) -> void:
	show_me(look, title)
	if _me == null:
		arrived.emit.call_deferred()
		return
	var door := map.door_position()
	_way = [Vector2(door.x, _me.position.y - 6.0), door + Vector2(0, -34)]
	_me.pose = "walk"


func _add_sprite() -> AvatarSprite:
	var sprite := AvatarSprite.create()
	sprite.has_shadow = true
	sprite.lights = _light.lights
	sprite.daylight = _map_view.daylight
	_map_view.things.add_child(sprite)
	return sprite


func _process(delta: float) -> void:
	if _way.is_empty():
		return
	var to_next := _way[0] - _me.position
	if to_next.length() > _WALK_SPEED * delta:
		_me.facing = Walker.facing_of(to_next)
		_me.position += to_next.normalized() * _WALK_SPEED * delta
		return
	_me.position = _way.pop_front()
	if _way.is_empty():
		_me.pose = "idle"
		arrived.emit()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	# On letting go, so that a finger can scroll here.
	if click != null and not click.pressed and click.button_index == MOUSE_BUTTON_LEFT and get_rect().size > click.position:
		pressed.emit()


func _hover(on: bool) -> void:
	_is_hovered = on
	modulate = Color(1.08, 1.08, 1.08) if on else Color.WHITE


func _zoom() -> float:
	return size.y / (_TILES_HIGH * _TILE)


func _arrange() -> void:
	if map != null:
		_world.scale = Vector2.ONE * _zoom()
		_world.position = Vector2(
			size.x / 2.0 - map.door_position().x * _zoom(), size.y - map.size.y * _TILE * _zoom()).round()
	queue_redraw()


func _draw() -> void:
	var tile := _TILE * _zoom()
	var ground := size.y - _STREET_ROWS * tile
	if map == null:
		_draw_plot(ground)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), _SKY)
		# The houses stand side by side, so the wall goes on past the ends of the map.
		draw_rect(Rect2(0, ground - 2.0 * tile, size.x, tile), _WALL_TOP)
		_draw_tiled(_WALL, Rect2(0, ground - tile, size.x, tile))
	_draw_tiled(_STREET, Rect2(0, ground, size.x, size.y - ground))


func _draw_tiled(picture: Texture2D, area: Rect2) -> void:
	# Two pixels of a picture are one of the map.
	var step := picture.get_size() / MapView.DETAIL * _zoom()
	var x := area.position.x
	while x < area.end.x:
		var part := Vector2(minf(step.x, area.end.x - x), minf(step.y, area.size.y))
		draw_texture_rect_region(picture, Rect2(x, area.position.y, part.x, part.y), Rect2(Vector2.ZERO, part / _zoom() * MapView.DETAIL))
		x += step.x


func _draw_plot(ground: float) -> void:
	draw_rect(Rect2(0, 0, size.x, ground), _GRASS[0])
	for i in 90:
		draw_rect(Rect2(fposmod(i * 97.0, size.x), fposmod(i * 61.0, ground - 6.0), 5, 4), _GRASS[1])
	for i in 50:
		draw_rect(Rect2(fposmod(i * 131.0, size.x), fposmod(i * 83.0, ground - 6.0), 3, 6), _GRASS[2])
	var plot := Rect2(size.x * 0.14, ground * 0.12, size.x * 0.72, ground * 0.8)
	var corners: Array[Vector2] = [
		plot.position, Vector2(plot.end.x, plot.position.y), plot.end, Vector2(plot.position.x, plot.end.y)]
	for i in 4:
		draw_dashed_line(corners[i], corners[(i + 1) % 4], GameTheme.ACCENT, 3.0, 12.0)
