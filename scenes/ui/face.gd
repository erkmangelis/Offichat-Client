class_name Face
extends Control
## The portrait of a person in a round frame. The ring turns green while they talk.

## Smaller ones only show the head.
const _LARGE := 56.0

var person: Person:
	set(value):
		person = value
		refresh()

var _picture := TextureRect.new()
var _portrait := AtlasTexture.new()
var _frame := Panel.new()


func _init(side := 30.0) -> void:
	custom_minimum_size = Vector2(side, side)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.size = custom_minimum_size
	var style := StyleBoxFlat.new()
	style.bg_color = Color.WHITE
	style.set_corner_radius_all(int(side / 2.0))
	_frame.add_theme_stylebox_override("panel", style)
	_portrait.region = Portrait.HEAD if side < _LARGE else Rect2(0, 0, Portrait.SIDE, Portrait.SIDE)
	_picture.texture = _portrait
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.size = custom_minimum_size
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_picture)
	add_child(_frame)


func _ready() -> void:
	Voice.speaking_changed.connect(queue_redraw)


func _draw() -> void:
	if person != null and Voice.speaking.has(person.id):
		draw_arc(size / 2.0, custom_minimum_size.x / 2.0 + 1.5, 0.0, TAU, 40, Avatar.SPEAKING_COLOR, 2.5, true)


func refresh() -> void:
	if person != null:
		show_look(person.look)


func show_look(look: Look) -> void:
	_portrait.atlas = Portrait.of(look)
