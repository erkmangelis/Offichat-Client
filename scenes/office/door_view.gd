class_name DoorView
extends Node2D
## The sliding door of the office. Opens for whoever comes near. Stands on the bottom edge of its tiles, so that
## people who go through are behind the frame.

const _SIZE := Vector2(32, 32)
const _REACH := Vector2(40, 52)
const _SPEED := 9.0
const _SIGN := "OFFICHAT"
## Next to the door, on the wall.
const SIGN_AREA := Rect2(64, -15, 50, 12)
const _SIGN_DETAIL := 3
const _FRAME := Color("262333")
const _GLASS := Color("7fc0d6")
const _SHINE := Color("a9dbe8")
const _ACCENT := Color("f2c063")
const _LIGHT := Color(1.0, 0.84, 0.55, 0.22)
const _FONT := preload("res://assets/fonts/jersey15.ttf")

## From 0 (closed) to 1.
var open := 0.0


func _process(delta: float) -> void:
	var goal := 1.0 if _is_someone_near() else 0.0
	if is_equal_approx(open, goal):
		return
	open = lerpf(open, goal, minf(delta * _SPEED, 1.0))
	if absf(open - goal) < 0.01:
		open = goal
	queue_redraw()


func _is_someone_near() -> bool:
	var middle := position + Vector2(_SIZE.x, -_SIZE.y) / 2.0
	for other in get_parent().get_children():
		if other is Avatar or other is AvatarSprite:
			var away: Vector2 = ((other as Node2D).position - middle).abs()
			if away.x < _REACH.x and away.y < _REACH.y:
				return true
	return false


func _draw() -> void:
	# The light that falls out onto the street in the evening.
	var wide := 22.0 * (0.4 + 0.6 * open)
	draw_colored_polygon(
		PackedVector2Array([Vector2(0, 0), Vector2(_SIZE.x, 0), Vector2(_SIZE.x + wide, 44), Vector2(-wide, 44)]),
		Color(_LIGHT, _LIGHT.a * Daylight.now().lamps))
	var shift := roundf(open * 13.0)
	_draw_panel(0.0, shift, true)
	_draw_panel(16.0, shift, false)
	draw_rect(Rect2(-2, -32, 36, 6), _FRAME)
	draw_rect(Rect2(4, -30, 24, 2), _ACCENT)
	draw_rect(Rect2(-2, -32, 2, 32), _FRAME)
	draw_rect(Rect2(32, -32, 2, 32), _FRAME)
	draw_rect(SIGN_AREA, _FRAME)
	# The office is drawn larger, so the letters have to be as well.
	draw_set_transform(Vector2(64, -5), 0.0, Vector2.ONE / _SIGN_DETAIL)
	draw_string(
		_FONT, Vector2.ZERO, _SIGN, HORIZONTAL_ALIGNMENT_CENTER, 50 * _SIGN_DETAIL, 12 * _SIGN_DETAIL, _ACCENT)


## The panels slide into the walls, so only what is left of them in the opening is drawn.
func _draw_panel(x: float, shift: float, to_left: bool) -> void:
	var width := 16.0 - shift
	var left := x if to_left else x + shift
	draw_rect(Rect2(left, -27, width, 27), _FRAME)
	if width > 4.0:
		draw_rect(Rect2(left + 2, -25, width - 4, 23), _GLASS)
		draw_rect(Rect2(left + 3, -23, minf(2, width - 4), 12), _SHINE)
