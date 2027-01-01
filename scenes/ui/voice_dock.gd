class_name VoiceDock
extends PanelContainer
## Our own corner of the quick interface: voice with its buttons, and who and how we are. On phones a single row of
## buttons is under the conversation as well.

signal share_requested
signal reach_requested
signal settings_requested
signal profile_requested
signal sign_out_requested

const _PRESENCES: Array[String] = ["available", "busy", "away"]
const _MICROPHONE := preload("res://assets/voice/microphone.png")
const _MICROPHONE_OFF := preload("res://assets/voice/microphone_off.png")
const _HEADPHONES := preload("res://assets/voice/headphones.png")
const _HEADPHONES_OFF := preload("res://assets/voice/headphones_off.png")
const _CAMERA := preload("res://assets/voice/camera.png")
const _CAMERA_OFF := preload("res://assets/voice/camera_off.png")
const _ICON_COLORS: Array[String] = ["icon_normal_color", "icon_hover_color", "icon_pressed_color"]
const _ON_COLOR := Color("5fcf80")
const _OFF_COLOR := Color("f0716b")
const _PROFILE := 10
const _SIGN_OUT := 11

## Only one row of buttons.
var _is_compact: bool

var _state := UiParts.label("")
var _heard := UiParts.label("", "MutedLabel")
var _join := UiParts.button("VOICE_JOIN", _MICROPHONE, Voice.join, "JoinButton")
var _buttons := UiParts.row(6)
var _camera := _create_button(Voice.toggle_camera)
var _share := _create_button(_on_share)
var _reach := _create_button(reach_requested.emit)
var _announce := _create_button(Voice.toggle_announcing)
var _leave := _create_button(Voice.leave, "IconDangerButton")
var _microphone := _create_button(Callable())
var _sound := _create_button(Voice.toggle_deafened)
var _settings := _create_button(settings_requested.emit)
var _me := Button.new()
var _face := Face.new(34.0)
var _name := UiParts.label("")
var _presence := UiParts.label("", "MutedLabel")
var _menu := PopupMenu.new()


func _init(is_compact := false) -> void:
	_is_compact = is_compact


func _ready() -> void:
	theme_type_variation = "DockPanel"
	# While talking with a held button, a click would be in every sentence.
	for button: Button in [_microphone, _sound]:
		button.add_to_group(Sounds.OWN_SOUND)
	_microphone.button_down.connect(Voice.press_microphone)
	_microphone.button_up.connect(Voice.release_microphone)
	_join.tooltip_text = "VOICE_JOIN_HINT"
	_join.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_leave.icon = preload("res://assets/ui/close.png")
	_leave.tooltip_text = "VOICE_LEAVE"
	_reach.icon = preload("res://assets/voice/reach.png")
	_settings.icon = preload("res://assets/voice/settings.png")
	_settings.tooltip_text = "VOICE_SETTINGS"
	_announce.icon = preload("res://assets/voice/announce.png")
	_share.icon = preload("res://assets/voice/screen.png")
	var column := UiParts.column()
	add_child(column)
	var texts := UiParts.column(0)
	_state.add_theme_color_override("font_color", _ON_COLOR)
	texts.add_child(_state)
	texts.add_child(_heard)
	column.add_child(texts)
	column.add_child(_join)
	column.add_child(_buttons)
	if _is_compact:
		_add_wide(_microphone)
		_add_wide(_sound)
	for button: Button in [_camera, _share, _reach, _announce, _leave]:
		_add_wide(button)
	var me := _create_me()
	column.add_child(me)
	texts.visible = not _is_compact
	me.visible = not _is_compact
	for changed: Signal in [Voice.changed, Voice.recording_changed, Talk.changed, Office.entered]:
		changed.connect(_refresh)
	for changed: Signal in [Office.person_changed, Office.person_joined, Office.person_left]:
		changed.connect(_refresh.unbind(1))
	visibility_changed.connect(_refresh)
	_refresh()


func _add_wide(button: Button) -> void:
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_buttons.add_child(button)


func _create_button(on_press: Callable, variation := "IconButton") -> Button:
	var button := UiParts.button("", null, on_press if on_press.is_valid() else func() -> void: pass, variation)
	button.custom_minimum_size = Vector2(36, 42)
	button.add_theme_constant_override("icon_max_width", 24)
	button.expand_icon = true
	return button


func _create_me() -> Control:
	var row := UiParts.row(2)
	_me.theme_type_variation = "ListButton"
	_me.focus_mode = Control.FOCUS_NONE
	_me.custom_minimum_size.y = 46.0
	_me.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_me.tooltip_text = "ME_HINT"
	_me.pressed.connect(_open_menu)
	var inside := UiParts.row()
	inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inside.offset_left = 4.0
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inside.add_child(_face)
	var texts := UiParts.column(-3)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(_name)
	texts.add_child(_presence)
	inside.add_child(texts)
	_me.add_child(inside)
	row.add_child(_me)
	for button: Button in [_microphone, _sound, _settings]:
		if button.get_parent() == null:
			button.flat = true
			row.add_child(button)
	add_child(_menu)
	_menu.id_pressed.connect(_on_chosen)
	return row


func _refresh() -> void:
	if Office.me == null:
		return
	var has_voice := Voice.is_available()
	_join.visible = has_voice and not Voice.connected
	_join.disabled = Voice.joined
	_join.text = "VOICE_CONNECTING" if Voice.joined else "VOICE_JOIN"
	_buttons.visible = has_voice and Voice.connected
	visible = has_voice or not _is_compact
	var around: Array[Person] = []
	for id in Voice.heard_by:
		if Office.people.has(id):
			around.append(Office.people[id])
	_state.visible = Voice.connected
	_heard.visible = Voice.connected
	_state.text = tr("VOICE_CONNECTED")
	_heard.text = tr("VOICE_HEARD_BY_NOBODY") if around.is_empty() else tr("VOICE_HEARD_BY") % UiParts.join_names(around)
	_heard.tooltip_text = _heard.text
	_heard.mouse_filter = Control.MOUSE_FILTER_PASS

	_show_state(
		_microphone, Voice.microphone_on, _MICROPHONE, _MICROPHONE_OFF,
		"VOICE_MICROPHONE_CLOSE", "VOICE_HOLD_TO_TALK" if Voice.push_to_talk else "VOICE_MICROPHONE_OPEN")
	_show_state(_sound, not Voice.deafened, _HEADPHONES, _HEADPHONES_OFF, "VOICE_DEAFEN", "VOICE_UNDEAFEN")
	_show_state(_camera, Voice.camera_on, _CAMERA, _CAMERA_OFF, "CAMERA_CLOSE", "CAMERA_OPEN")
	for button: Button in [_microphone, _sound, _settings]:
		button.visible = has_voice
		button.disabled = not Voice.connected
	_share.visible = Voice.can_share_screen()
	_share.theme_type_variation = "IconOnButton" if Voice.sharing else "IconButton"
	_share.tooltip_text = "SCREEN_STOP" if Voice.sharing else "SCREEN_SHARE"
	_camera.theme_type_variation = "IconOnButton" if Voice.camera_on else "IconButton"
	_color(_camera, Color.WHITE)
	_reach.tooltip_text = tr("REACH_TITLE") + ": " + TalkPanel.describe_reach()
	_color(_reach, Color.WHITE if TalkPanel.is_usual() else _ON_COLOR)
	_announce.visible = Office.me.admin and not _is_compact
	_announce.tooltip_text = "ANNOUNCE_STOP" if Office.me.announcing else "ANNOUNCE_START"
	_color(_announce, _ON_COLOR if Office.me.announcing else Color.WHITE)
	_face.person = Office.me
	_name.text = Office.me.display_name
	_presence.text = tr("PRESENCE_" + Office.me.presence.to_upper())


func _show_state(
		button: Button, is_on: bool, on_icon: Texture2D, off_icon: Texture2D, on_hint: String,
		off_hint: String) -> void:
	button.icon = on_icon if is_on else off_icon
	button.tooltip_text = on_hint if is_on else off_hint
	_color(button, Color.WHITE if is_on else _OFF_COLOR)


func _color(button: Button, color: Color) -> void:
	for name_: String in _ICON_COLORS:
		button.add_theme_color_override(name_, color)


func _on_share() -> void:
	if Voice.sharing:
		Voice.toggle_sharing()
	else:
		share_requested.emit()


func _open_menu() -> void:
	_menu.clear()
	for i in _PRESENCES.size():
		_menu.add_radio_check_item("PRESENCE_" + _PRESENCES[i].to_upper(), i)
		_menu.set_item_checked(i, Office.me.presence == _PRESENCES[i])
	_menu.add_separator()
	_menu.add_item("PROFILE", _PROFILE)
	_menu.add_item("SIGN_OUT", _SIGN_OUT)
	_menu.reset_size()
	var place := _me.get_global_rect()
	_menu.popup(Rect2i(Vector2i(int(place.position.x), int(place.position.y) - _menu.size.y - 4), Vector2i.ZERO))


func _on_chosen(id: int) -> void:
	match id:
		_PROFILE:
			profile_requested.emit()
		_SIGN_OUT:
			sign_out_requested.emit()
		_:
			Net.send("presence", {"presence": _PRESENCES[id]})
