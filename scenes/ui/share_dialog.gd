class_name ShareDialog
extends ColorRect
## Before we share our screen: what matters most in the picture, and whether the sound goes along. What exactly is
## shared is then chosen in the browser's own window, because pages may not know what is on the computer.

const _QUALITIES: Array[String] = ["text", "balanced", "smooth"]
const _WIDTH := 600.0

var _panel := PanelContainer.new()
var _choices := GridContainer.new()
var _sound := CheckButton.new()
var _watchers := UiParts.label("")


func _ready() -> void:
	color = Color(0.03, 0.04, 0.07, 0.72)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(middle)
	middle.add_child(_panel)
	var column := UiParts.column(14)
	_panel.add_child(column)
	var head := UiParts.row()
	var title := UiParts.label("SHARE_TITLE", "HeadLabel")
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_INHERIT
	head.add_child(title)
	var close := UiParts.button("", preload("res://assets/ui/close.png"), hide)
	close.tooltip_text = "SCREEN_CLOSE"
	head.add_child(close)
	column.add_child(head)
	var question := Label.new()
	question.text = "QUALITY_TITLE"
	column.add_child(question)
	_choices.add_theme_constant_override("h_separation", 10)
	_choices.add_theme_constant_override("v_separation", 10)
	column.add_child(_choices)
	for quality in _QUALITIES:
		_choices.add_child(_create_choice(quality))
	_sound.text = "SHARE_SOUND"
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		_sound.add_theme_stylebox_override(state, _panel.get_theme_stylebox("panel", "InsetPanel"))
	_sound.focus_mode = Control.FOCUS_NONE
	_sound.toggled.connect(Voice.set_wants_screen_sound)
	column.add_child(_sound)
	var hint := _create_wrapped("SHARE_SOUND_HINT")
	column.add_child(hint)
	var who := UiParts.row()
	who.add_child(UiParts.picture(preload("res://assets/ui/eye.png")))
	who.add_child(_watchers)
	column.add_child(who)
	var start := UiParts.button("SHARE_CHOOSE", null, _start, "AccentButton")
	start.custom_minimum_size.y = 48.0
	column.add_child(start)


func open() -> void:
	_sound.set_pressed_no_signal(Voice.wants_screen_sound)
	for i in _QUALITIES.size():
		(_choices.get_child(i) as Button).set_pressed_no_signal(_QUALITIES[i] == Voice.screen_quality)
	var people := Office.listeners().filter(func(person: Person) -> bool: return person.voice != "off")
	_watchers.text = tr("SHARE_ALONE") if people.is_empty() else tr("SHARE_WHO") % UiParts.join_names(people)
	_panel.custom_minimum_size.x = minf(_WIDTH, get_viewport_rect().size.x - 24.0)
	_choices.columns = 3 if get_viewport_rect().size.x > _WIDTH else 1
	show()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed:
		hide()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		hide()
		get_viewport().set_input_as_handled()


func _start() -> void:
	hide()
	if not Voice.sharing:
		Voice.toggle_sharing()


func _create_choice(quality: String) -> Button:
	var choice := Button.new()
	choice.theme_type_variation = "ChoiceButton"
	choice.toggle_mode = true
	choice.focus_mode = Control.FOCUS_NONE
	choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choice.custom_minimum_size.y = 96.0
	var column := UiParts.column(2)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := Label.new()
	title.text = "QUALITY_" + quality.to_upper()
	column.add_child(title)
	column.add_child(_create_wrapped("QUALITY_%s_HINT" % quality.to_upper()))
	choice.add_child(column)
	choice.pressed.connect(func() -> void:
		Voice.set_screen_quality(quality)
		for i in _QUALITIES.size():
			(_choices.get_child(i) as Button).set_pressed_no_signal(_QUALITIES[i] == quality))
	return choice


func _create_wrapped(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = "MutedLabel"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
