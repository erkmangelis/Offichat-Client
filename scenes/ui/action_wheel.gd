class_name ActionWheel
extends Control
## The choices around us while the interaction key was held. A number key or a click takes one.

signal closed

const _RADIUS := 128.0
const _SIZE := Vector2(104, 66)
const _INNER := 62.0
const _OUTER := 196.0
const _COLOR := Color(0.09, 0.105, 0.155, 0.82)
const _ACCENT := Color("f2c063")
const _SECONDS := 0.14
const _ICON_SIZE := 24

var _actions: Array[Interaction.Action] = []
var _middle := Control.new()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_middle.set_anchors_preset(Control.PRESET_CENTER)
	_middle.draw.connect(_draw_ring)
	add_child(_middle)
	hide()


func open(actions: Array[Interaction.Action]) -> void:
	_actions = actions
	for child in _middle.get_children():
		_middle.remove_child(child)
		child.queue_free()
	for i in actions.size():
		_middle.add_child(_create_button(i))
	show()
	_middle.scale = Vector2.ONE * 0.7
	_middle.modulate.a = 0.0
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_middle, "scale", Vector2.ONE, _SECONDS)
	tween.tween_property(_middle, "modulate:a", 1.0, _SECONDS)


func close() -> void:
	if visible:
		hide()
		closed.emit()


## Whether the key was for us.
func handle_key(event: InputEvent) -> bool:
	if not visible:
		return false
	if event.is_action_pressed("leave_chat"):
		close()
		return true
	for i in _actions.size():
		if event.is_action_pressed("emote_%d" % (i + 1)):
			_choose(i)
			return true
	return false


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed:
		close()


func _choose(index: int) -> void:
	var action := _actions[index]
	close()
	action.run.call()


func _create_button(index: int) -> Button:
	var button := Button.new()
	button.text = "%d  %s" % [index + 1, _actions[index].label]
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.icon = _actions[index].icon
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.add_theme_constant_override("icon_max_width", _ICON_SIZE)
	button.add_theme_font_size_override("font_size", 13)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.focus_mode = Control.FOCUS_NONE
	button.theme_type_variation = "WheelButton"
	button.size = _SIZE
	button.position = Vector2.UP.rotated(TAU * index / _actions.size()) * _RADIUS - _SIZE / 2.0
	button.pressed.connect(_choose.bind(index))
	return button


func _draw_ring() -> void:
	var middle := (_INNER + _OUTER) / 2.0
	_middle.draw_arc(Vector2.ZERO, middle, 0.0, TAU, 96, _COLOR, _OUTER - _INNER)
	_middle.draw_arc(Vector2.ZERO, _INNER, 0.0, TAU, 64, Color(_ACCENT, 0.5), 1.5, true)
