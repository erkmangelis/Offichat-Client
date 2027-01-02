class_name EditorCanvas
extends Control
## The office from above while somebody edits it: what is there, and what the mouse or the finger would do.

signal picked

const _TILE := 16.0
const _ABOVE := (MapView.BACK_WALL - 1) * _TILE
const _ZOOM_STEP := 1.25
const _MOST_ZOOM := 6.0
const _GRID := Color(0.06, 0.07, 0.11, 0.16)
const _GOOD := Color(0.37, 0.81, 0.5, 0.38)
const _BAD := Color(0.94, 0.44, 0.42, 0.5)
const _PRIVATE := Color(0.27, 0.43, 0.78, 0.36)
const _PUBLIC := Color(0.95, 0.75, 0.39, 0.3)
## Half of the corner that changes the size of a room.
const _CORNER := 5.0
## How far a mouse may move while it only clicks.
const _SLACK := 6.0

var draft: LayoutDraft
## "select", "wall", "floor", "erase", "place" or "room".
var tool := "select":
	set(value):
		tool = value
		selected = {}
		room = {}
		_drag = ""
		queue_redraw()
var floor_kind := "."
## What to place.
var type := ""
var facing := "down"
var shows_rooms := false
## The thing and the room that are chosen, or empty.
var selected := {}
var room := {}
## Whether people can still come in.
var is_open := true

var _world := Node2D.new()
var _map_view := MapView.new()
var _overlay := Node2D.new()
var _ghost := Sprite2D.new()
var _zoom := 1.0
var _middle := Vector2.ZERO
var _hover := Vector2i(-1, -1)
var _drag := ""
var _from := Vector2i.ZERO
var _grip := Vector2i.ZERO
var _pressed_at := Vector2.ZERO
var _is_kept := false
var _is_dirty := true


func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_ALL
	_map_view.has_shadows = false
	_map_view.door_sign = ""


func _ready() -> void:
	# The map is one step below everything, and has to be above our background.
	_world.z_index = 1
	_world.add_child(_map_view)
	add_child(_world)
	_overlay.z_index = 5
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	_ghost.centered = false
	_ghost.modulate.a = 0.75
	_ghost.z_index = 4
	_ghost.hide()
	add_child(_ghost)
	resized.connect(_arrange)
	mouse_exited.connect(func() -> void:
		_hover = Vector2i(-1, -1)
		_redraw())


func edit(new_draft: LayoutDraft) -> void:
	draft = new_draft
	draft.changed.connect(func() -> void: _is_dirty = true)
	_is_dirty = true
	_zoom = 1.0
	_middle = _whole() / 2.0
	_arrange()


func _process(_delta: float) -> void:
	# Once for everything that happened since the last picture.
	if _is_dirty and draft != null:
		_is_dirty = false
		var map := OfficeMap.from_message(draft.to_map())
		is_open = LayoutDraft.can_be_entered(map, draft.arrivals())
		_map_view.show_map(map)
		_redraw()
		picked.emit()


func forget_choice() -> void:
	selected = {}
	room = {}
	_redraw()
	picked.emit()


func zoom_by(factor: float, around := size / 2.0) -> void:
	var before := _to_map(around)
	_zoom = clampf(_zoom * factor, 1.0, _MOST_ZOOM / _least())
	_middle += before - _to_map(around)
	_arrange()


func zoom_step(closer: bool) -> void:
	zoom_by(_ZOOM_STEP if closer else 1.0 / _ZOOM_STEP)


func _whole() -> Vector2:
	return Vector2(draft.size) * _TILE + Vector2(0, _ABOVE)


## Where the whole office can be seen.
func _least() -> float:
	var whole := _whole()
	return maxf(minf(size.x / whole.x, size.y / whole.y), 0.1)


func _scale_now() -> float:
	return _least() * _zoom


func _arrange() -> void:
	if draft == null:
		return
	var half := size / 2.0 / _scale_now()
	var whole := _whole()
	for axis in 2:
		_middle[axis] = (
			clampf(_middle[axis], half[axis], whole[axis] - half[axis]) if half[axis] * 2.0 < whole[axis]
			else whole[axis] / 2.0)
	var place := (size / 2.0 - (_middle - Vector2(0, _ABOVE)) * _scale_now()).round()
	for part: Node2D in [_world, _overlay]:
		part.position = place
		part.scale = Vector2.ONE * _scale_now()
	_redraw()


## In pixels of the map, from the top of its wall at the back.
func _to_map(at: Vector2) -> Vector2:
	return (at - size / 2.0) / _scale_now() + _middle


func _tile(at: Vector2) -> Vector2i:
	return Vector2i(((_to_map(at) - Vector2(0, _ABOVE)) / _TILE).floor())


func _gui_input(event: InputEvent) -> void:
	if draft == null:
		return
	var click := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	if motion != null:
		_on_moved(motion)
	elif click != null and click.button_index == MOUSE_BUTTON_LEFT:
		if click.pressed:
			grab_focus()
			_pressed_at = click.position
			_is_kept = false
			_on_pressed(_tile(click.position), click.position)
		else:
			_on_released(_tile(click.position))
		_redraw()
		picked.emit()
	elif click != null and click.pressed and click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom_by(_ZOOM_STEP if click.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / _ZOOM_STEP, click.position)
	elif click != null and click.button_index in [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
		_drag = "view" if click.pressed else ""
	else:
		return
	accept_event()


func _on_pressed(tile: Vector2i, at: Vector2) -> void:
	_hover = tile
	_from = tile
	match tool:
		"select":
			selected = draft.item_at(tile)
			_drag = "item" if not selected.is_empty() else "view"
			if not selected.is_empty():
				_grip = tile - Vector2i(selected["x"], selected["y"])
		"place":
			var item := draft.place(type, tile, facing)
			if not item.is_empty():
				selected = item
		"erase":
			var item := draft.item_at(tile)
			if not item.is_empty():
				draft.remove(item)
		"wall", "floor":
			_drag = "paint"
			draft.keep()
			draft.paint(tile, _paint())
		"room":
			if not room.is_empty() and _corner_of(room).has_point(_to_map(at) - Vector2(0, _ABOVE)):
				_drag = "corner"
			else:
				_drag = "room"


func _on_moved(motion: InputEventMouseMotion) -> void:
	var before := _hover
	_hover = _tile(motion.position)
	if _drag == "view":
		_middle -= motion.relative / _scale_now()
		_arrange()
		return
	if _hover == before:
		return
	match _drag:
		"item":
			_keep_once()
			draft.move(selected, _hover - _grip)
		"corner":
			_keep_once()
			var start := Vector2i(room["x"], room["y"])
			draft.resize_room(room, Rect2i(start, (_hover - start + Vector2i.ONE).max(Vector2i(2, 2))))
		"paint":
			# A fast mouse skips tiles.
			var steps := maxi(absi(_hover.x - before.x), absi(_hover.y - before.y))
			for i in range(1, steps + 1):
				draft.paint(Vector2i(Vector2(before).lerp(_hover, i / float(steps)).round()), _paint())
	_redraw()


func _on_released(tile: Vector2i) -> void:
	if _drag == "room":
		var area := Rect2i(_from.min(tile), (_from - tile).abs() + Vector2i.ONE)
		if area.size == Vector2i.ONE:
			room = draft.room_at(tile)
		else:
			var made := draft.add_room(area, tr("EDIT_ROOM_NEW"))
			if not made.is_empty():
				room = made
	_drag = ""


func _keep_once() -> void:
	if not _is_kept:
		_is_kept = true
		draft.keep()


func _paint() -> String:
	return LayoutDraft.WALL if tool == "wall" else floor_kind


func _corner_of(zone: Dictionary) -> Rect2:
	return Rect2(Vector2(LayoutDraft.rect_of(zone).end) * _TILE, Vector2.ZERO).grow(_CORNER * 1.6)


func _redraw() -> void:
	_overlay.queue_redraw()
	_show_ghost()


func _show_ghost() -> void:
	_ghost.visible = tool == "place" and type != "" and draft != null and _hover.x >= 0
	if not _ghost.visible:
		return
	var path := "res://assets/furniture/%s_%s.png" % [type, facing]
	_ghost.texture = load(path if ResourceLoader.exists(path) else "res://assets/furniture/%s.png" % type)
	# As in MapView: a picture stands on the bottom of its tiles, with room for shadows around it.
	var bottom := (_hover.y + draft.size_of(type).y) * _TILE
	_ghost.scale = Vector2.ONE * _scale_now() / MapView.DETAIL
	_ghost.position = _overlay.position + Vector2(
		_hover.x * _TILE - 16.0, bottom + (8.0 - _ghost.texture.get_height()) / MapView.DETAIL) * _scale_now()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), GameTheme.EDGE)


func _draw_overlay() -> void:
	if draft == null:
		return
	var whole := Vector2(draft.size) * _TILE
	var thin := 1.0 / _scale_now()
	for x in range(1, draft.size.x):
		_overlay.draw_line(Vector2(x * _TILE, 0), Vector2(x * _TILE, whole.y), _GRID, thin)
	for y in range(1, draft.size.y):
		_overlay.draw_line(Vector2(0, y * _TILE), Vector2(whole.x, y * _TILE), _GRID, thin)
	if shows_rooms or tool == "room":
		for zone in draft.rooms():
			_draw_room(zone)
	if not selected.is_empty():
		_outline(draft.rect_of_item(selected))
	if _hover.x < 0 or tool == "select":
		return
	if tool == "room":
		if _drag == "room" and _hover != _from:
			var area := Rect2i(_from.min(_hover), (_from - _hover).abs() + Vector2i.ONE)
			_overlay.draw_rect(_pixels(area), _GOOD if draft.room_fits(area, false) else _BAD)
	elif tool == "place":
		if type != "":
			_overlay.draw_rect(
				_pixels(Rect2i(_hover, draft.size_of(type))), _GOOD if draft.fits(type, _hover) else _BAD)
	elif tool == "erase":
		var item := draft.item_at(_hover)
		_overlay.draw_rect(_pixels(draft.rect_of_item(item) if not item.is_empty() else Rect2i(_hover, Vector2i.ONE)), _BAD)
	else:
		_overlay.draw_rect(_pixels(Rect2i(_hover, Vector2i.ONE)), _GOOD if draft.is_inside(_hover) else _BAD)


func _pixels(area: Rect2i) -> Rect2:
	return Rect2(Vector2(area.position) * _TILE, Vector2(area.size) * _TILE)


func _outline(area: Rect2i) -> void:
	_overlay.draw_rect(_pixels(area).grow(1.0), GameTheme.ACCENT, false, 3.0 / _scale_now())


func _draw_room(zone: Dictionary) -> void:
	var area := _pixels(LayoutDraft.rect_of(zone))
	_overlay.draw_rect(area, _PRIVATE if zone["private"] else _PUBLIC)
	# The text has the same size however close we are.
	var font := get_theme_default_font()
	var text := LayoutDraft.title_of(zone) + (" · " + tr("PRIVATE_ROOM") if zone["private"] else "")
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
	var zoom := minf(1.0 / _scale_now(), area.size.x / (wide.x + 16.0))
	_overlay.draw_set_transform(area.get_center(), 0.0, Vector2.ONE * zoom)
	_overlay.draw_rect(Rect2(-wide.x / 2.0 - 8.0, -14, wide.x + 16.0, 26), Color(GameTheme.EDGE, 0.85))
	_overlay.draw_string(font, Vector2(-wide.x / 2.0, 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
	_overlay.draw_set_transform(Vector2.ZERO)
	if not room.is_empty() and is_same(zone, room):
		_outline(LayoutDraft.rect_of(zone))
		_overlay.draw_rect(Rect2(area.end, Vector2.ZERO).grow(_CORNER), GameTheme.ACCENT)
