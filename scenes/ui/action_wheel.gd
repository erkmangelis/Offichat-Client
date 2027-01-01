class_name ActionWheel
extends Control
## The choices around us while the interaction key was held. A click or a number key takes one.

signal closed

const _INNER := 66.0
const _OUTER := 190.0
const _MIDDLE := 130.0
## Half the gap between two choices, in pixels.
const _GAP := 2.5
const _STEPS := 16
const _COLOR := Color(0.09, 0.105, 0.155, 0.94)
const _ICON_SIZE := 26.0
const _TEXT_WIDTH := 92.0
const _FONT_SIZE := 14
const _EDGE := 8.0
const _SECONDS := 0.14

var _actions: Array[Interaction.Action] = []
var _hovered := -1
var _middle := Control.new()
var _plate := PanelContainer.new()
var _name := UiParts.whole_label("")


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = GameTheme.get_theme()
	_middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_middle.draw.connect(_draw_choices)
	add_child(_middle)
	_plate.theme_type_variation = "DarkPanel"
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.add_child(_name)
	_middle.add_child(_plate)
	hide()


## The middle is where we are in the window. The name is of the person whom the choices are about, or "".
func open(actions: Array[Interaction.Action], middle := size / 2.0, person_name := "") -> void:
	_actions = actions
	_hovered = -1
	show()
	var factor := minf(1.0, (minf(size.x, size.y) / 2.0 - _EDGE) / _OUTER)
	var room := Vector2.ONE * (_OUTER * factor + _EDGE)
	_middle.position = middle.clamp(room, (size - room).max(room))
	_name.text = person_name
	_plate.visible = person_name != ""
	_plate.reset_size()
	_plate.position = Vector2(-_plate.size.x / 2.0, _OUTER + 10.0)
	_middle.queue_redraw()
	_middle.scale = Vector2.ONE * 0.7 * factor
	_middle.modulate.a = 0.0
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_middle, "scale", Vector2.ONE * factor, _SECONDS)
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
	if event is InputEventMouseMotion:
		var hovered := _choice_at(event.position)
		if hovered != _hovered:
			_hovered = hovered
			_middle.queue_redraw()
	var click := event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	accept_event()
	var index := _choice_at(click.position)
	if index >= 0:
		_choose(index)
	else:
		close()


func _choose(index: int) -> void:
	var action := _actions[index]
	close()
	action.run.call()


## The index of the choice at this place, or -1.
func _choice_at(place: Vector2) -> int:
	var at := (place - _middle.position) / _middle.scale
	if _actions.is_empty() or at.length() < _INNER or at.length() > _OUTER:
		return -1
	var part := TAU / _actions.size()
	return int(fposmod(at.angle() + PI / 2.0 + part / 2.0, TAU) / part) % _actions.size()


## The first one is above us, and the others follow like on a clock.
func _draw_choices() -> void:
	for i in _actions.size():
		var half := PI / _actions.size()
		var middle := TAU * i / _actions.size() - PI / 2.0
		var outline := PackedVector2Array()
		for step in _STEPS + 1:
			var angle := lerpf(middle - half + _GAP / _OUTER, middle + half - _GAP / _OUTER, float(step) / _STEPS)
			outline.append(Vector2.from_angle(angle) * _OUTER)
		for step in _STEPS + 1:
			var angle := lerpf(middle + half - _GAP / _INNER, middle - half + _GAP / _INNER, float(step) / _STEPS)
			outline.append(Vector2.from_angle(angle) * _INNER)
		var is_hovered := i == _hovered
		_middle.draw_colored_polygon(outline, GameTheme.ACCENT if is_hovered else _COLOR)
		_draw_choice(i, Vector2.from_angle(middle) * _MIDDLE, GameTheme.EDGE if is_hovered else Color.WHITE)


func _draw_choice(index: int, place: Vector2, color: Color) -> void:
	var action := _actions[index]
	var icon_place := place - Vector2(_ICON_SIZE / 2.0, _ICON_SIZE + 4.0)
	_middle.draw_texture_rect(action.icon, Rect2(icon_place.round(), Vector2.ONE * _ICON_SIZE), false, color)
	var font := get_theme_default_font()
	var number_color := GameTheme.EDGE if color == GameTheme.EDGE else GameTheme.ACCENT
	_middle.draw_string(
		font, icon_place.round() + Vector2(_ICON_SIZE + 5.0, 11.0), str(index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
		number_color)
	_middle.draw_multiline_string(
		font, place + Vector2(-_TEXT_WIDTH / 2.0, 16.0), action.label, HORIZONTAL_ALIGNMENT_CENTER, _TEXT_WIDTH,
		_FONT_SIZE, 2, color)
