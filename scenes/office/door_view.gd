class_name DoorView
extends Node2D
## The sliding door of the office. Opens for whoever comes near. Stands on the bottom edge of its tiles, so that
## people who go through are behind the frame.

const _SIZE := Vector2(32, 32)
const _REACH := Vector2(40, 52)
const _SPEED := 9.0
const SIGN := "OFFICHAT"
## Next to the door, on the wall. It is as wide as the name of the office needs.
const _SIGN_PLACE := Vector2(64, -15)
const _SIGN_HEIGHT := 12.0
const _SIGN_LEAST := 50.0
## As far as the wall goes in the smallest office.
const _SIGN_MOST := 120.0
const _SIGN_MARGIN := 5.0
const _SIGN_DETAIL := 3
const _FRAME := Color("262333")
const _GLASS := Color("7fc0d6")
const _SHINE := Color("a9dbe8")
const _ACCENT := Color("f2c063")
const _FONT := preload("res://assets/fonts/jersey15.ttf")

## The name of the office.
var text := SIGN
## From 0 (closed) to 1.
var open := 0.0


static func sign_area(written: String) -> Rect2:
	var width := _FONT.get_string_size(
		written, HORIZONTAL_ALIGNMENT_LEFT, -1, int(_SIGN_HEIGHT) * _SIGN_DETAIL).x / _SIGN_DETAIL + _SIGN_MARGIN * 2.0
	return Rect2(_SIGN_PLACE, Vector2(ceilf(clampf(width, _SIGN_LEAST, _SIGN_MOST)), _SIGN_HEIGHT))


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
	var shift := roundf(open * 13.0)
	_draw_panel(0.0, shift, true)
	_draw_panel(16.0, shift, false)
	draw_rect(Rect2(-2, -32, 36, 6), _FRAME)
	draw_rect(Rect2(4, -30, 24, 2), _ACCENT)
	draw_rect(Rect2(-2, -32, 2, 32), _FRAME)
	draw_rect(Rect2(32, -32, 2, 32), _FRAME)
	if text == "":
		return
	var area := sign_area(text)
	draw_rect(area, _FRAME)
	# The office is drawn larger, so the letters have to be as well.
	draw_set_transform(Vector2(area.position.x, -5), 0.0, Vector2.ONE / _SIGN_DETAIL)
	draw_string(
		_FONT, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_CENTER, area.size.x * _SIGN_DETAIL,
		int(_SIGN_HEIGHT) * _SIGN_DETAIL, _ACCENT)


## The panels slide into the walls, so only what is left of them in the opening is drawn.
func _draw_panel(x: float, shift: float, to_left: bool) -> void:
	var width := 16.0 - shift
	var left := x if to_left else x + shift
	draw_rect(Rect2(left, -27, width, 27), _FRAME)
	if width > 4.0:
		draw_rect(Rect2(left + 2, -25, width - 4, 23), _GLASS)
		draw_rect(Rect2(left + 3, -23, minf(2, width - 4), 12), _SHINE)
