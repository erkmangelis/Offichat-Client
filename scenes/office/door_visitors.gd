class_name DoorVisitors
extends Node2D
## Those who ask to come in stand in front of the door, with what they say. They are only pictures: they aren't inside,
## and hear nothing.

const _MOST := 3
## From the middle of the door.
const _PLACES: Array[Vector2] = [Vector2(-30, 34), Vector2(30, 36), Vector2(-54, 38)]
const _BUBBLE_WIDTH := 210.0
const _NOTE_LENGTH := 60

var map_view: MapView
var light: RoomLight
var _sprites: Array[Node2D] = []


func _ready() -> void:
	Office.requests_changed.connect(refresh)


func refresh() -> void:
	for sprite in _sprites:
		if is_instance_valid(sprite):
			sprite.queue_free()
	_sprites.clear()
	if Office.map == null or not Office.map.has_door:
		return
	for i in mini(Office.requests.size(), _MOST):
		var request := Office.requests[i]
		var sprite := AvatarSprite.create()
		sprite.has_shadow = true
		sprite.lights = light.lights
		sprite.daylight = map_view.daylight
		sprite.look = request.look
		sprite.facing = "up"
		sprite.position = Office.map.door_position() + _PLACES[i]
		map_view.things.add_child(sprite)
		_sprites.append(sprite)
		var said := UiParts.column(2)
		said.alignment = BoxContainer.ALIGNMENT_END
		if request.note != "":
			said.add_child(_plate(request.note.left(_NOTE_LENGTH) + ("…" if request.note.length() > _NOTE_LENGTH else ""), true))
		said.add_child(_plate(request.name, false))
		# The map is drawn three times as large as the interface.
		said.scale = Vector2.ONE / 3.0
		said.z_index = 10
		sprite.add_child(said)
		said.reset_size()
		said.position = Vector2(-said.size.x / 6.0, -36.0 - said.size.y / 3.0)


static func _plate(text: String, is_said: bool) -> Control:
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override(
		"panel", GameTheme.frame(Color("eef1f7") if is_said else Color(GameTheme.EDGE, 0.84), 0, Vector2(10, 4)))
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := UiParts.whole_label(text)
	label.add_theme_color_override("font_color", Color("1b202e") if is_said else Color.WHITE)
	if is_said and label.get_minimum_size().x > _BUBBLE_WIDTH:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = _BUBBLE_WIDTH
	plate.add_child(label)
	return plate
