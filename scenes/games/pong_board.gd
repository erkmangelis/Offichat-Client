extends Control
## Pong. The ball is on the server, which tells us many times a second where it is. In between it goes on here
## by itself, and our own bat moves at once instead of waiting for the answer.

## From PongGame.cs.
const _FIELD := Vector2(160, 100)
const _BAT := Vector2(3, 22)
const _BAT_X := 8.0
const _BAT_SPEED := 130.0
const _BALL := 3.0

const _SCALE := 3.0
const _SEND_SECONDS := 0.05
## Farther off than this it was a new serve, and not a small mistake.
const _JUMP := 25.0
const _BACKGROUND := Color("1b202e")
const _LINE := Color("3a425b")
const _COLORS: Array[Color] = [Color("5b8def"), Color("f0716b")]

## Where the ball should be, and where we show it, which follows softly.
var _ball := _FIELD / 2.0
var _shown := _FIELD / 2.0
var _speed := Vector2.ZERO
var _bats: Array[float] = [50.0, 50.0]
var _shown_bats: Array[float] = [50.0, 50.0]
## Where we want our bat, and what the server knows about that.
var _target := 50.0
var _sent := 50.0
var _send_wait := 0.0


func _ready() -> void:
	custom_minimum_size = _FIELD * _SCALE
	refresh()


func refresh() -> void:
	queue_redraw()


func handle(event: Dictionary) -> void:
	if event["kind"] != "frame":
		return
	var values: Array = event["values"]
	_ball = Vector2(values[0], values[1])
	_speed = Vector2(values[2], values[3])
	_bats = [values[4], values[5]]


func _process(delta: float) -> void:
	if not Games.is_playing():
		return
	_ball += _speed * delta
	if (_ball.y < _BALL / 2.0 and _speed.y < 0.0) or (_ball.y > _FIELD.y - _BALL / 2.0 and _speed.y > 0.0):
		_speed.y = -_speed.y
	_shown += _speed * delta
	var softly := 1.0 - exp(-20.0 * delta)
	_shown = _ball if _shown.distance_to(_ball) > _JUMP else _shown.lerp(_ball, softly)

	var mine := _my_side()
	for side in 2:
		if side != mine:
			_shown_bats[side] = lerpf(_shown_bats[side], _bats[side], softly)
	if mine >= 0:
		_move_our_bat(mine, delta)
	queue_redraw()


func _move_our_bat(side: int, delta: float) -> void:
	var direction := Input.get_axis("move_up", "move_down")
	if direction != 0.0:
		_target = _shown_bats[side] + direction * _BAT_SPEED * delta
	_target = clampf(_target, _BAT.y / 2.0, _FIELD.y - _BAT.y / 2.0)
	_shown_bats[side] = move_toward(_shown_bats[side], _target, _BAT_SPEED * delta)
	_send_wait -= delta
	if _send_wait <= 0.0 and not is_equal_approx(_target, _sent):
		_send_wait = _SEND_SECONDS
		_sent = _target
		Games.play("bat", {"position": snappedf(_target, 0.1)})


## Also outside the field, so that nobody loses the bat at its edge.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		_target = (get_global_transform_with_canvas().affine_inverse() * event.position as Vector2).y / _SCALE


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _SCALE)
	draw_rect(Rect2(Vector2.ZERO, _FIELD), _BACKGROUND)
	for y in range(2, int(_FIELD.y), 8):
		draw_rect(Rect2(_FIELD.x / 2.0 - 0.5, y, 1, 4), _LINE)
	draw_rect(Rect2(Vector2(_BAT_X - _BAT.x, _shown_bats[0] - _BAT.y / 2.0), _BAT), _COLORS[0])
	draw_rect(Rect2(Vector2(_FIELD.x - _BAT_X, _shown_bats[1] - _BAT.y / 2.0), _BAT), _COLORS[1])
	if Games.is_playing():
		draw_rect(Rect2(_shown - Vector2.ONE * _BALL / 2.0, Vector2.ONE * _BALL), Color.WHITE)


## 0 for left, 1 for right, and -1 when we only watch.
func _my_side() -> int:
	var players: Array = Games.state.get("players", [])
	for side in players.size():
		if Office.me != null and int(players[side]["id"]) == Office.me.id:
			return side
	return -1
