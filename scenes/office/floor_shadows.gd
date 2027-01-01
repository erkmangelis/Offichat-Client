class_name FloorShadows
extends Node2D
## The shadows of the furniture, which turn and grow with the hour. They are worked out from the shape of each thing,
## all in one picture, so that they don't get darker where they meet. People bring their own, see AvatarSprite.

const DARKNESS := 0.34
const _SHAPES := "res://assets/shadows/%s.png"
## As in tools/world_art/make.py: the border at the sides, how far back a thing reaches, and how high it is.
const _EDGE := 16.0
const _BACK := 72.0
const _HEIGHT := 72.0
const _COLOR := Color(0.1, 0.06, 0.16)
const _REFRESH_SECONDS := 10.0
const _SHADER := preload("res://scenes/office/floor_shadow.gdshader")

var _view := SubViewport.new()
var _sheet := Sprite2D.new()
var _materials: Dictionary[String, ShaderMaterial] = {}
var _map: OfficeMap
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
	add_child(_sheet)


func show_map(map: OfficeMap) -> void:
	_map = map
	for child in _view.get_children():
		child.queue_free()
	_view.size = Vector2i(Vector2(map.size * map.tile_size) * MapView.DETAIL)
	_shift = Vector2.INF
	_wait = 0.0


## A thing, and the name of its picture.
func add(thing: String, item: OfficeMap.Item) -> void:
	if not ResourceLoader.exists(_SHAPES % thing):
		return
	if not _materials.has(thing):
		var material_of_thing := ShaderMaterial.new()
		material_of_thing.shader = _SHADER
		material_of_thing.set_shader_parameter("shape", load(_SHAPES % thing))
		_materials[thing] = material_of_thing
	var shape: Texture2D = _materials[thing].get_shader_parameter("shape")
	var node := Node2D.new()
	# The bottom left corner of its tiles.
	node.position = Vector2(item.tiles.position.x, item.tiles.end.y) * _map.tile_size * MapView.DETAIL
	node.material = _materials[thing]
	# Large enough for the longest shadow to each side.
	var reach := Daylight.LONGEST * _HEIGHT
	var area := Rect2(
		-_EDGE - reach, -_BACK - reach / 2.0, shape.get_width() + reach * 2.0, shape.get_height() + reach / 2.0)
	# It ends at the walls.
	var room := _map.room_around(item.tiles.position)
	room = Rect2(room.position * MapView.DETAIL - node.position, room.size * MapView.DETAIL)
	node.draw.connect(func() -> void: node.draw_rect(area.intersection(room), _COLOR))
	_view.add_child(node)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = _REFRESH_SECONDS
	var light := Daylight.now()
	_sheet.modulate = Color(Color.WHITE, DARKNESS * light.strength)
	if light.shift != _shift:
		_shift = light.shift
		for each: ShaderMaterial in _materials.values():
			each.set_shader_parameter("shift", _shift)
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
