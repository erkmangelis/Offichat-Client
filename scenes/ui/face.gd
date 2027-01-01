class_name Face
extends Control
## The head of a person in a round frame. The ring turns green while they talk.

const _BACKGROUND := Color("39425a")
## How much of the picture of a person is shown: the head and the shoulders, in its own pixels.
const _SHOWN := 17.0
const _NECK := Vector2(0, 20.5)

var person: Person:
	set(value):
		person = value
		refresh()

var _sprite := AvatarSprite.create()
var _frame := Panel.new()


func _init(side := 30.0) -> void:
	custom_minimum_size = Vector2(side, side)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.size = custom_minimum_size
	var style := StyleBoxFlat.new()
	style.bg_color = _BACKGROUND
	style.set_corner_radius_all(int(side / 2.0))
	_frame.add_theme_stylebox_override("panel", style)
	_frame.add_child(_sprite)
	_sprite.scale = Vector2.ONE * side / _SHOWN
	_sprite.position = Vector2(side, side) / 2.0 + _NECK * _sprite.scale
	add_child(_frame)


func _ready() -> void:
	Voice.speaking_changed.connect(queue_redraw)


func _draw() -> void:
	if person != null and Voice.speaking.has(person.id):
		draw_arc(size / 2.0, custom_minimum_size.x / 2.0 + 1.5, 0.0, TAU, 40, Avatar.SPEAKING_COLOR, 2.5, true)


func refresh() -> void:
	if person != null:
		_sprite.look = person.look
