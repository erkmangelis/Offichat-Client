class_name ScreenBoards
extends Control
## Shared screens hang on the boards in the meeting rooms, for everyone to see. This draws the frames and the signs
## on them over the running game. The pictures themselves are in the page.

signal opened(person: Person)

const _BOARD := "whiteboard"
## On the map.
const _EXTENT := Vector2(66, 38)
const _BELOW_THE_BOARD := 9.0
const _BORDER := 4.0


class Board:
	extends Panel
	var zone: OfficeMap.Zone
	## The middle of its lower edge, on the map.
	var foot: Vector2
	var person: Person
	var picture := ColorRect.new()
	var live := UiParts.live_badge()
	var eye := PanelContainer.new()
	var count := UiParts.whole_label("")
	var title := UiParts.label("")
	var watch := UiParts.button("SCREEN_WATCH", null, func() -> void: pass, "AccentButton")


	func _ready() -> void:
		add_theme_stylebox_override("panel", GameTheme.frame(GameTheme.EDGE, 0, Vector2.ZERO))
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		picture.color = Color("262c3d")
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		eye.theme_type_variation = "DarkPanel"
		eye.mouse_filter = Control.MOUSE_FILTER_PASS
		var row := UiParts.row(6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(UiParts.picture(preload("res://assets/ui/eye.png")))
		row.add_child(count)
		eye.add_child(row)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		for part: Control in [picture, title, watch, live, eye]:
			add_child(part)


	## Whether its picture is in the page.
	func has_picture() -> bool:
		return is_visible_in_tree() and (
			person == Office.me or (Voice.watching == person.id and not Voice.popped and Voice.screens.has(person.id)))


	func arrange(area: Rect2) -> void:
		position = area.position.round()
		size = area.size.round()
		picture.position = Vector2.ONE * _BORDER
		picture.size = size - picture.position * 2.0
		live.position = Vector2.ONE * (_BORDER + 4.0)
		live.reset_size()
		eye.reset_size()
		eye.position = Vector2(size.x - eye.size.x - _BORDER - 4.0, _BORDER + 4.0)
		watch.reset_size()
		watch.position = ((size - watch.size) / 2.0).round()
		title.position = Vector2(_BORDER + 6.0, size.y - 32.0)
		title.size = Vector2(size.x - title.position.x * 2.0, 24.0)


	func refresh() -> void:
		var watchers := Voice.watchers_of(person)
		count.text = str(watchers.size())
		eye.tooltip_text = UiParts.describe_watchers(watchers)
		title.text = ScreenStage.title_of(person)
		title.visible = not has_picture()
		watch.visible = person != Office.me and Voice.watching != person.id
		tooltip_text = "" if watch.visible else "SCREEN_BIGGER"


var _boards: Array[Board] = []


func _ready() -> void:
	theme = GameTheme.get_theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Office.entered.connect(_show_map)
	Office.rebuilt.connect(_show_map)
	_show_map()


## Once for every picture on the screen, after the camera has moved.
func refresh() -> void:
	var to_window := get_viewport().get_canvas_transform()
	for board in _boards:
		board.person = _sharer_in(board.zone)
		board.visible = board.person != null
		if board.visible:
			board.arrange(to_window * Rect2(
				board.foot - Vector2(_EXTENT.x / 2.0, _EXTENT.y), _EXTENT))
			board.refresh()


## Those that can be seen, at least most of them.
func shown() -> Array[Board]:
	var whole := get_viewport_rect()
	return _boards.filter(func(board: Board) -> bool:
		return board.visible and whole.intersection(board.get_rect()).get_area() > board.get_rect().get_area() / 2.0)


func board_of(person: Person) -> Board:
	for board in shown():
		if board.person == person:
			return board
	return null


func _show_map() -> void:
	for board in _boards:
		board.queue_free()
	_boards.clear()
	if Office.map == null:
		return
	for item in Office.map.items:
		var zone := Office.map.zone_at(item.center(Office.map.tile_size)) if item.type == _BOARD else null
		if zone == null:
			continue
		var board := Board.new()
		board.zone = zone
		board.foot = Vector2(
			item.center(Office.map.tile_size).x, item.tiles.end.y * Office.map.tile_size + _BELOW_THE_BOARD)
		board.hide()
		board.gui_input.connect(func(event: InputEvent) -> void:
			var click := event as InputEventMouseButton
			if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
				_choose(board))
		board.watch.pressed.connect(_choose.bind(board), CONNECT_DEFERRED)
		add_child(board)
		_boards.append(board)


func _choose(board: Board) -> void:
	if board.person == null:
		return
	if board.person != Office.me and Voice.watching != board.person.id:
		Voice.toggle_watch(board.person)
	else:
		opened.emit(board.person)


## Whose screen is on the board of this room: the one that we watch, or else another one, or ours.
func _sharer_in(zone: OfficeMap.Zone) -> Person:
	var found: Person = null
	if not Voice.is_available() or Office.me == null:
		return null
	for person: Person in Office.people.values():
		if not person.sharing or Office.map.zone_at(person.position) != zone:
			continue
		if person.id == Voice.watching:
			return person
		if found == null or found == Office.me:
			found = person
	return found
