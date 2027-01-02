class_name MiniMap
extends Control
## The real office from above, small, with a square for everyone in it.

const _ME := Color("f2c063")
const _EDGE := Color("10131c")
## Around those who share their screen.
const _LIVE := Color("e5484d")
const _COLORS: Dictionary[String, Color] = {
	"available": Color("5fcf80"), "busy": Color("f0716b"), "away": Color("f2a33c"),
}
const _EVERY_SECONDS := 0.1

## Half the side of a square. Ours is a little larger.
var dot := 3.0
var _view := SubViewport.new()
var _map_view := MapView.new()
var _wait := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_map_view.has_shadows = false
	_view.add_child(_map_view)
	add_child(_view)
	Office.entered.connect(_show_map)
	Office.rebuilt.connect(_show_map)
	_show_map()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0 and is_visible_in_tree():
		_wait = _EVERY_SECONDS
		queue_redraw()


## The office doesn't change, so its picture is taken once.
func _show_map() -> void:
	if Office.map == null:
		return
	_view.size = Office.map.size * Office.map.tile_size
	# The letters would be too small to read.
	_map_view.door_sign = ""
	_map_view.show_map(Office.map)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _draw() -> void:
	if Office.me == null:
		return
	draw_texture_rect(_view.get_texture(), Rect2(Vector2.ZERO, size), false)
	var people := Office.people.values()
	# We are on top of the others.
	people.sort_custom(func(a: Person, b: Person) -> bool: return a != Office.me and b == Office.me)
	var whole := Vector2(Office.map.size * Office.map.tile_size)
	for person: Person in people:
		var half := dot + 1.0 if person == Office.me else dot
		var place := (person.position / whole * size).round()
		draw_rect(Rect2(place, Vector2.ZERO).grow(half + (2.5 if person.sharing else 1.5)), _LIVE if person.sharing else _EDGE)
		draw_rect(Rect2(place, Vector2.ZERO).grow(half), _ME if person == Office.me else _COLORS[person.presence])
