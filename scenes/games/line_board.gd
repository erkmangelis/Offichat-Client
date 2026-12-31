extends Control
## The board of tic-tac-toe and connect four.

const _CELLS: Dictionary[String, float] = {"ticTacToe": 88.0, "connectFour": 48.0}
const _FRAME := Color("1b202e")
const _CELL_COLOR := Color("3a425b")
const _HOVER_COLOR := Color("4b5573")
const _LINE_COLOR := Color("5fcf80")
const _COLORS: Array[Color] = [Color("5b8def"), Color("f0716b")]

var _hovered := -1


func _ready() -> void:
	mouse_exited.connect(func() -> void: _hover(-1))
	refresh()


## Call after Games changed.
func refresh() -> void:
	custom_minimum_size = Vector2(_columns(), _rows()) * _cell_size()
	mouse_default_cursor_shape = (
		Control.CURSOR_POINTING_HAND if _is_our_turn() else Control.CURSOR_ARROW)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		_hover(_cell_at(motion.position))
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var cell := _cell_at(click.position)
		if cell >= 0 and _is_our_turn():
			Games.play("place", {"cell": cell})


func _draw() -> void:
	var board: String = Games.state["board"]
	var size_of_cell := _cell_size()
	var falls: bool = Games.state["kind"] == "connectFour"
	draw_rect(Rect2(Vector2.ZERO, custom_minimum_size), _FRAME)
	for cell in board.length():
		var tile := Vector2(cell % _columns(), cell / _columns()) * size_of_cell
		var middle := tile + Vector2.ONE * size_of_cell / 2.0
		var is_hovered := _hovered >= 0 and _is_our_turn() and (
			cell % _columns() == _hovered % _columns() if falls else cell == _hovered)
		var background := _HOVER_COLOR if is_hovered and board[cell] == "." else _CELL_COLOR
		var is_winning: bool = (Games.state.get("line", []) as Array).has(float(cell))
		if falls:
			draw_circle(middle, size_of_cell * 0.42, background, true, -1.0, true)
		else:
			draw_rect(Rect2(tile, Vector2.ONE * size_of_cell).grow(-3), background)
		if board[cell] != ".":
			_draw_piece(middle, int(board[cell]), falls)
		if is_winning:
			draw_arc(middle, size_of_cell * 0.42, 0.0, TAU, 40, _LINE_COLOR, 4.0, true)


func _draw_piece(middle: Vector2, player: int, is_disc: bool) -> void:
	var radius := _cell_size() * 0.42
	if is_disc:
		draw_circle(middle, radius, _COLORS[player], true, -1.0, true)
	elif player == 0:
		var arm := Vector2.ONE * radius * 0.55
		draw_line(middle - arm, middle + arm, _COLORS[0], 9.0, true)
		draw_line(middle - arm * Vector2(1, -1), middle + arm * Vector2(1, -1), _COLORS[0], 9.0, true)
	else:
		draw_arc(middle, radius * 0.58, 0.0, TAU, 40, _COLORS[1], 9.0, true)


func _hover(cell: int) -> void:
	if cell != _hovered:
		_hovered = cell
		queue_redraw()


func _is_our_turn() -> bool:
	return Office.me != null and int(Games.state.get("turn", 0)) == Office.me.id


func _cell_at(point: Vector2) -> int:
	var tile := Vector2i((point / _cell_size()).floor())
	if tile.x < 0 or tile.y < 0 or tile.x >= _columns() or tile.y >= _rows():
		return -1
	return tile.y * _columns() + tile.x


func _columns() -> int:
	return int(Games.state["columns"])


func _rows() -> int:
	return (Games.state["board"] as String).length() / _columns()


func _cell_size() -> float:
	return _CELLS[Games.state["kind"]]
