class_name DeskPicture
extends Control
## A decorated desk with its chair, as large as there is room. Somebody who decorates it can choose a place on it.

signal place_chosen(index: int)

const _FLOOR := preload("res://assets/room/floor_wood.png")
## In pixels of the pictures: what is seen, and where in it the corner of the desk is.
const _FRAME := Vector2(112, 104)
const _CORNER := Vector2(24, 68)
## Where a click means a place, from the corner of the desk.
const _AREAS: Array[Rect2] = [
	Rect2(-3, -55, 23, 21), Rect2(43, -55, 23, 21), Rect2(-3, -32, 23, 21), Rect2(43, -32, 23, 21)]
const _DASH := Color(0.1, 0.12, 0.18, 0.55)

var look: DeskLook:
	set(value):
		look = value
		queue_redraw()
## Whether its places can be chosen, and which one is.
var has_places := false
var chosen := 0:
	set(value):
		chosen = value
		queue_redraw()

var _hovered := -1


func _init(new_look: DeskLook = null) -> void:
	look = new_look
	clip_contents = true
	material = MapView.PIXELS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_exited.connect(_hover.bind(-1))


func _zoom() -> float:
	return minf(size.x / _FRAME.x, size.y / _FRAME.y)


func _corner() -> Vector2:
	return ((size - _FRAME * _zoom()) / 2.0 + _CORNER * _zoom()).round()


func area_of(index: int) -> Rect2:
	return Rect2(_corner() + _AREAS[index].position * _zoom(), _AREAS[index].size * _zoom())


func _draw() -> void:
	var zoom := _zoom()
	if zoom < 0.05:
		# A container may still be making room for it.
		return
	var step := _FLOOR.get_size() * zoom
	var y := 0.0
	while y < size.y:
		var x := 0.0
		while x < size.x:
			draw_texture_rect(_FLOOR, Rect2(Vector2(x, y), step), false)
			x += step.x
		y += step.y
	if look == null:
		return
	DeskArt.draw(self, look, [], _corner(), zoom)
	DeskArt.draw_chair(self, look.chair, _corner() + Vector2(0, 32) * zoom, zoom)
	if not has_places:
		return
	for i in _AREAS.size():
		var area := area_of(i)
		if i == chosen or i == _hovered:
			draw_rect(area, Color(GameTheme.ACCENT, 0.16))
		var color := GameTheme.ACCENT if i == chosen else _DASH
		var corners: Array[Vector2] = [
			area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]
		for side in 4:
			draw_dashed_line(corners[side], corners[(side + 1) % 4], color, 3.0, 8.0)


func _gui_input(event: InputEvent) -> void:
	if not has_places:
		return
	if event is InputEventMouseMotion:
		_hover(_place_at((event as InputEventMouseMotion).position))
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and _place_at(click.position) >= 0:
		accept_event()
		place_chosen.emit(_place_at(click.position))


func _place_at(point: Vector2) -> int:
	for i in _AREAS.size():
		if area_of(i).has_point(point):
			return i
	return -1


func _hover(index: int) -> void:
	if index != _hovered:
		_hovered = index
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if index >= 0 else CURSOR_ARROW
		queue_redraw()
