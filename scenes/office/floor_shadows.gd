class_name FloorShadows
extends Node2D
## The shadows of the furniture, which fall away from the windows by day, see WindowLight. They are worked out from the
## shape of each thing, all in one picture, so that they don't get darker where they meet. In the evening each lamp has such a picture too.
## People bring their own, see AvatarSprite.

const DARKNESS := 0.34
const _SHAPES := "res://assets/shadows/%s.png"
## As in tools/world_art/make.py: the border at the sides, how far back a thing reaches, and how high it is.
const _EDGE := 16.0
const _BACK := 72.0
const _HEIGHT := 72.0
const _COLOR := Color(0.1, 0.06, 0.16)
const _REFRESH_SECONDS := 10.0
const _SHADER := preload("res://scenes/office/floor_shadow.gdshader")
const _DAY_SHADER := preload("res://scenes/office/day_shadow.gdshader")
const _LAMP_SHADER := preload("res://scenes/office/lamp_shadow.gdshader")
## How far things may stand out from their tiles.
const _OVERHANG := 8.0

var _view := SubViewport.new()
var _sheet := Sprite2D.new()
var _daylight: WindowLight
## What draws the shadow of each thing.
var _casters: Dictionary[OfficeMap.Item, Node2D] = {}
var _map: OfficeMap
## The things, and the names of their pictures.
var _things: Dictionary[OfficeMap.Item, String] = {}
var _lamps: Dictionary[IndoorLight, Sprite2D] = {}
var _shift := Vector2.INF
var _wait := 0.0


func _ready() -> void:
	_view.disable_3d = true
	_view.transparent_bg = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_sheet.texture = _view.get_texture()
	_sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sheet.centered = false
	_sheet.scale = Vector2.ONE / MapView.DETAIL
	_sheet.material = ShaderMaterial.new()
	(_sheet.material as ShaderMaterial).shader = _DAY_SHADER
	add_child(_sheet)


func show_map(map: OfficeMap, daylight: WindowLight) -> void:
	_map = map
	_daylight = daylight
	(_sheet.material as ShaderMaterial).set_shader_parameter("clarity", daylight.clarity_picture())
	for child in _view.get_children():
		child.queue_free()
	_view.size = Vector2i(Vector2(map.size * map.tile_size) * MapView.DETAIL)
	_things.clear()
	_casters.clear()
	show_lights([])
	_shift = Vector2.INF
	_wait = 0.0


## A thing, and the name of its picture.
func add(thing: String, item: OfficeMap.Item) -> void:
	if not ResourceLoader.exists(_SHAPES % thing):
		return
	_things[item] = thing
	var shape: Texture2D = load(_SHAPES % thing)
	var node := Node2D.new()
	# The bottom left corner of its tiles.
	node.position = Vector2(item.tiles.position.x, item.tiles.end.y) * _map.tile_size * MapView.DETAIL
	var material_here := ShaderMaterial.new()
	material_here.shader = _SHADER
	material_here.set_shader_parameter("shape", shape)
	node.material = material_here
	var body := Rect2(Vector2(-_EDGE, -_BACK), shape.get_size())
	# It ends at the walls.
	var room := _map.room_around(item.tiles.position)
	room = Rect2(room.position * MapView.DETAIL - node.position, room.size * MapView.DETAIL)
	node.draw.connect(func() -> void:
		var shift: Vector2 = material_here.get_shader_parameter("shift")
		var end := Rect2(body.position + shift * _HEIGHT, body.size)
		node.draw_rect(body.merge(end).intersection(room), _COLOR))
	material_here.set_shader_parameter("shift", Vector2.ZERO)
	_casters[item] = node
	_view.add_child(node)


## Works out the shadows of things near these lights, once. Add the things first.
func show_lights(lights: Array[IndoorLight]) -> void:
	for sprite: Sprite2D in _lamps.values():
		sprite.queue_free()
	_lamps.clear()
	for light in lights:
		var view := SubViewport.new()
		view.disable_3d = true
		view.transparent_bg = true
		view.size = Vector2i(light.area.size * MapView.DETAIL)
		for item in _things:
			if item != light.item:
				_add_lamp_shadow(view, light, item)
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		var sprite := Sprite2D.new()
		sprite.add_child(view)
		sprite.texture = view.get_texture()
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.centered = false
		sprite.position = light.area.position
		sprite.scale = Vector2.ONE / MapView.DETAIL
		var fading := ShaderMaterial.new()
		fading.shader = _LAMP_SHADER
		fading.set_shader_parameter("lamp", (light.place - light.area.position) * MapView.DETAIL)
		fading.set_shader_parameter("reach", light.reach * MapView.DETAIL)
		sprite.material = fading
		add_child(sprite)
		_lamps[light] = sprite


func _add_lamp_shadow(view: SubViewport, light: IndoorLight, item: OfficeMap.Item) -> void:
	# In pixels of the picture.
	var detail := MapView.DETAIL
	var tiles := Rect2(item.tiles.position * _map.tile_size, item.tiles.size * _map.tile_size)
	var area := light.area.intersection(_map.room_around(item.tiles.position))
	if not area.intersects(tiles):
		return
	# From the thing to the end of the light behind it.
	var lamp := (light.place - light.area.position) * detail
	var body := Rect2((tiles.position - light.area.position) * detail, tiles.size * detail).grow(_OVERHANG)
	var reached := body
	for corner: Vector2 in [body.position, body.end, Vector2(body.position.x, body.end.y), Vector2(body.end.x, body.position.y)]:
		reached = reached.expand(lamp + (corner - lamp) * _HEIGHT)
	var node := Node2D.new()
	node.position = Vector2(body.position.x, body.end.y) + Vector2(_OVERHANG, -_OVERHANG)
	var material_here := ShaderMaterial.new()
	material_here.shader = _SHADER
	material_here.set_shader_parameter("shape", load(_SHAPES % _things[item]))
	var from_corner := lamp - node.position
	material_here.set_shader_parameter("lamp", Vector3(from_corner.x, from_corner.y, light.height * detail))
	node.material = material_here
	var end := Rect2((area.position - light.area.position) * detail, area.size * detail)
	reached = reached.intersection(end)
	reached.position -= node.position
	node.draw.connect(func() -> void: node.draw_rect(reached, _COLOR))
	view.add_child(node)


func _process(delta: float) -> void:
	for light in _lamps:
		_lamps[light].visible = light.brightness > 0.0
		_lamps[light].modulate = Color(Color.WHITE, light.darkness * light.brightness)
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = _REFRESH_SECONDS
	var light := Daylight.now()
	_sheet.modulate = Color(Color.WHITE, DARKNESS * light.strength)
	if light.shift != _shift:
		_shift = light.shift
		for item in _casters:
			(_casters[item].material as ShaderMaterial).set_shader_parameter(
				"shift", _daylight.shift_at(item.center(_map.tile_size), light))
			_casters[item].queue_redraw()
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
