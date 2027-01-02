class_name PetPicture
extends Control
## A pet from close by, as large as there is room.

const _FLOOR := preload("res://assets/room/floor_lounge.png")
## In pixels of the pictures: what is seen of it, and where its feet are in that.
const _FRAME := Vector2(38, 42)
const _FEET := Vector2(18, 33)

var _sprite := PetSprite.new()


func _init(kind: String, coat: int, pose := "sit") -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	material = MapView.PIXELS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sprite.pose = pose
	_sprite.dress(kind, coat)
	add_child(_sprite)


func show_pet(kind: String, coat: int, pose := "sit") -> void:
	_sprite.pose = pose
	_sprite.dress(kind, coat)


func _zoom() -> float:
	return maxf(1.0, floorf(minf(size.x / _FRAME.x, size.y / _FRAME.y)))


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_sprite.scale = Vector2.ONE * _zoom() * MapView.DETAIL
		_sprite.position = ((size - _FRAME * _zoom()) / 2.0 + _FEET * _zoom()).round()
		queue_redraw()


func _draw() -> void:
	var step := _FLOOR.get_size() * _zoom()
	var y := 0.0
	while y < size.y:
		var x := 0.0
		while x < size.x:
			draw_texture_rect(_FLOOR, Rect2(Vector2(x, y), step), false)
			x += step.x
		y += step.y
