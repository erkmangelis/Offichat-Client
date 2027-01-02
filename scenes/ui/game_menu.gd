class_name GameMenu
extends ColorRect
## What Esc opens inside the game: how we are, and the ways to everything else.

signal map_requested
signal profile_requested
signal settings_requested
signal quick_requested
signal invite_requested
signal manage_requested
signal edit_requested
signal leave_requested

const _PRESENCES: Array[String] = ["available", "busy", "away"]
const _WIDTH := 380.0

var _face := Face.new(64.0)
var _name := UiParts.label("", "BrandLabel")
var _where := UiParts.label("", "MutedLabel")
var _presences := UiParts.row(8)
var _settings: Button
var _invite: Button
var _manage: Button
var _edit: Button


func _ready() -> void:
	color = Color(0.05, 0.055, 0.08, 0.66)
	theme = GameTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(middle)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = _WIDTH
	middle.add_child(panel)
	var column := UiParts.column(10)
	panel.add_child(column)
	var head := UiParts.row(14)
	head.add_child(_face)
	var texts := UiParts.column(0)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_child(_name)
	texts.add_child(_where)
	head.add_child(texts)
	var sound := SoundButton.new()
	sound.custom_minimum_size = Vector2(40, 40)
	sound.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.add_child(sound)
	column.add_child(head)
	for presence in _PRESENCES:
		var button := UiParts.button(
			"PRESENCE_" + presence.to_upper(), load("res://assets/ui/%s.png" % presence),
			func() -> void: Net.send("presence", {"presence": presence}))
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_presences.add_child(button)
	column.add_child(_presences)
	_add(column, "MENU_BACK", func() -> void: pass)
	_add(column, "MENU_MAP", map_requested.emit)
	_invite = _add(column, "OFFICE_INVITE", invite_requested.emit)
	_manage = _add(column, "OFFICE_MANAGE", manage_requested.emit)
	_edit = _add(column, "OFFICE_EDIT", edit_requested.emit)
	_add(column, "PROFILE", profile_requested.emit)
	_settings = _add(column, "VOICE_SETTINGS", settings_requested.emit)
	_add(column, "VIEW_TO_QUICK", quick_requested.emit)
	_add(column, "OFFICE_LEAVE", leave_requested.emit).add_theme_color_override("font_color", Color("ffb3b1"))
	Office.person_changed.connect(_refresh.unbind(1))


func open() -> void:
	show()
	_refresh()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed:
		hide()


func _add(column: Control, text: String, on_press: Callable) -> Button:
	var button := UiParts.button(text, null, func() -> void:
		hide()
		on_press.call(), "MenuButton2")
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(button)
	return button


func _refresh() -> void:
	if not visible or Office.me == null:
		return
	_face.person = Office.me
	_name.text = Office.me.display_name
	var zone := Office.map.area_at(Office.me.position)
	_where.text = tr("PRESENCE_" + Office.me.presence.to_upper()) + (" · " + zone.title() if zone != null else "")
	_invite.visible = Office.may("invite")
	_manage.visible = Office.info != null and Office.info.may_manage()
	_edit.visible = Office.may("editOffice")
	_settings.visible = Voice.is_available()
	_settings.disabled = not Voice.connected
	for i in _PRESENCES.size():
		(_presences.get_child(i) as Button).set_pressed_no_signal(Office.me.presence == _PRESENCES[i])
