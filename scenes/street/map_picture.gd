class_name MapPicture
extends Control
## A whole office from above, as a picture that fits into this control.

const _DETAIL := 2
## The wall at the back rises above the map.
const _ABOVE := (MapView.BACK_WALL - 1) * 16

## Whether the picture fills the control, and loses something at the sides.
var covers := false:
	set(value):
		covers = value
		queue_redraw()

var _view := SubViewport.new()
var _map_view := MapView.new()
var _has_map := false


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_map_view.scale = Vector2.ONE * _DETAIL
	_map_view.position = Vector2(0, _ABOVE * _DETAIL)
	_map_view.door_sign = ""
	_view.add_child(_map_view)
	add_child(_view)


func show_map(data: Dictionary) -> void:
	_has_map = not data.is_empty()
	if _has_map:
		show_office(OfficeMap.from_message(data), [])
	queue_redraw()


func show_office(map: OfficeMap, desks: Array[Desk]) -> void:
	_has_map = true
	_view.size = (map.size * map.tile_size + Vector2i(0, _ABOVE)) * _DETAIL
	_map_view.show_map(map)
	_map_view.show_desks(desks, 0, false)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()


## Where a position on the map is in this control.
func place_of(position_there: Vector2) -> Vector2:
	var area := _area()
	return area.position + (position_there + Vector2(0, _ABOVE)) * _DETAIL * area.size.x / _view.size.x


func _area() -> Rect2:
	var whole := Vector2(_view.size)
	var zoom := size / whole
	var extent := whole * (maxf(zoom.x, zoom.y) if covers else minf(zoom.x, zoom.y))
	return Rect2(((size - extent) / 2.0).round(), extent)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), GameTheme.EDGE)
	if not _has_map:
		return
	draw_texture_rect(_view.get_texture(), _area(), false)
