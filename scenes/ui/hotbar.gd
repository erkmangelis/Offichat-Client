class_name Hotbar
extends VBoxContainer
## The one row of buttons inside the game: voice, reactions and the menu. Above it, what we share.

signal share_requested
signal reach_requested
signal menu_requested
signal emote_chosen(emote: String)

const _MICROPHONE := preload("res://assets/voice/microphone.png")
const _MICROPHONE_OFF := preload("res://assets/voice/microphone_off.png")
const _HEADPHONES := preload("res://assets/voice/headphones.png")
const _HEADPHONES_OFF := preload("res://assets/voice/headphones_off.png")
const _CAMERA := preload("res://assets/voice/camera.png")
const _CAMERA_OFF := preload("res://assets/voice/camera_off.png")
const _SIDE := 52.0
const _SMALL_SIDE := 44.0
const _KEY_COLOR := Color("f2c063")

var _chip := PanelContainer.new()
var _watchers := UiParts.whole_label("")
var _chip_sound: Button
var _emotes := PanelContainer.new()
var _row := UiParts.row(8)
var _join := UiParts.button("VOICE_JOIN", _MICROPHONE, Voice.join, "JoinButton")
var _slots: Array[Button] = []
var _microphone := _create_slot(Callable(), "M")
var _sound := _create_slot(Voice.toggle_deafened)
var _camera := _create_slot(Voice.toggle_camera)
var _share := _create_slot(_on_share)
var _reach := _create_slot(reach_requested.emit)
var _announce := _create_slot(Voice.toggle_announcing)
var _leave := _create_slot(Voice.leave)
var _react := _create_slot(func() -> void: _emotes.visible = not _emotes.visible, "1-6")
var _menu := _create_slot(menu_requested.emit, "Esc")


func _ready() -> void:
	theme = GameTheme.get_theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 12)
	alignment = BoxContainer.ALIGNMENT_END
	_build_chip()
	_build_emotes()
	_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(_row)
	_row.add_child(_join)
	_join.custom_minimum_size.y = _SIDE
	_join.tooltip_text = "VOICE_JOIN_HINT"
	for slot: Button in [_microphone, _sound, _camera, _share, _reach, _announce, _leave]:
		_row.add_child(slot)
	var gap := Control.new()
	gap.custom_minimum_size.x = 2.0
	_row.add_child(gap)
	_row.add_child(_react)
	_row.add_child(_menu)
	# While talking with a held button, a click would be in every sentence.
	for button: Button in [_microphone, _sound]:
		button.add_to_group(Sounds.OWN_SOUND)
	_microphone.button_down.connect(Voice.press_microphone)
	_microphone.button_up.connect(Voice.release_microphone)
	_reach.icon = preload("res://assets/voice/reach.png")
	_share.icon = preload("res://assets/voice/screen.png")
	_announce.icon = preload("res://assets/voice/announce.png")
	_leave.icon = preload("res://assets/voice/leave.png")
	_leave.tooltip_text = "VOICE_LEAVE"
	_react.icon = Avatar.EMOTES["laugh"]
	_react.tooltip_text = "HOTBAR_REACT"
	_menu.icon = preload("res://assets/ui/menu.png")
	_menu.tooltip_text = "HOTBAR_MENU"
	for changed: Signal in [Voice.changed, Voice.screens_changed, Talk.changed, Office.entered]:
		changed.connect(_refresh)
	Office.person_changed.connect(_refresh.unbind(1))
	get_viewport().size_changed.connect(_fit)
	_fit()
	_refresh()


func row_height() -> float:
	return _row.size.y


## Whether they were open.
func hide_emotes() -> bool:
	var was_open := _emotes.visible
	_emotes.hide()
	return was_open


func _build_chip() -> void:
	_chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_chip.hide()
	var row := UiParts.row()
	_chip.add_child(row)
	row.add_child(UiParts.live_badge())
	var text := Label.new()
	text.text = "HOTBAR_SHARING"
	row.add_child(text)
	row.add_child(UiParts.picture(preload("res://assets/ui/eye.png")))
	_watchers.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(_watchers)
	var change := UiParts.button("", preload("res://assets/ui/change.png"), Voice.change_screen)
	change.tooltip_text = "SHARE_CHANGE"
	row.add_child(change)
	_chip_sound = UiParts.button("", null, Voice.toggle_screen_sound)
	row.add_child(_chip_sound)
	row.add_child(UiParts.button("DO_SHARE_STOP", null, Voice.toggle_sharing, "DangerButton"))
	add_child(_chip)


func _build_emotes() -> void:
	var bar := EmoteBar.new()
	bar.emote_chosen.connect(func(emote: String) -> void:
		_emotes.hide()
		emote_chosen.emit(emote))
	_emotes.add_child(bar)
	_emotes.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_emotes.hide()
	add_child(_emotes)


func _create_slot(on_press: Callable, key := "") -> Button:
	var slot := UiParts.button("", null, on_press if on_press.is_valid() else func() -> void: pass, "SlotButton")
	slot.expand_icon = true
	slot.add_theme_constant_override("icon_max_width", 32)
	if key != "":
		slot.add_child(key_sign(key))
	_slots.append(slot)
	return slot


## The key that does the same, in the corner of a button.
static func key_sign(key: String) -> Label:
	var label := UiParts.whole_label(key)
	label.add_theme_font_override("font", preload("res://assets/fonts/jersey15.ttf"))
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", _KEY_COLOR)
	label.add_theme_color_override("font_outline_color", GameTheme.EDGE)
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label.offset_right = -4.0
	label.offset_bottom = 1.0
	return label


func _fit() -> void:
	var whole := get_viewport_rect().size
	var is_narrow := whole.x < whole.y
	for slot in _slots:
		slot.custom_minimum_size = Vector2.ONE * (_SMALL_SIDE if is_narrow else _SIDE)
	_row.add_theme_constant_override("separation", 2 if is_narrow else 8)


func _refresh() -> void:
	if Office.me == null:
		return
	var has_voice := Voice.is_available()
	_join.visible = has_voice and not Voice.connected
	_join.disabled = Voice.joined
	_join.text = "VOICE_CONNECTING" if Voice.joined else "VOICE_JOIN"
	for slot: Button in [_microphone, _sound, _camera, _reach, _leave]:
		slot.visible = has_voice and Voice.connected
	_share.visible = _reach.visible and Voice.can_share_screen()
	_announce.visible = _reach.visible and Office.me.admin
	_show_state(
		_microphone, Voice.microphone_on, _MICROPHONE, _MICROPHONE_OFF, "SlotOnButton", "SlotOffButton",
		"VOICE_MICROPHONE_CLOSE", "VOICE_HOLD_TO_TALK" if Voice.push_to_talk else "VOICE_MICROPHONE_OPEN")
	_show_state(
		_sound, not Voice.deafened, _HEADPHONES, _HEADPHONES_OFF, "SlotButton", "SlotOffButton", "VOICE_DEAFEN",
		"VOICE_UNDEAFEN")
	_show_state(
		_camera, Voice.camera_on, _CAMERA, _CAMERA_OFF, "SlotOnButton", "SlotButton", "CAMERA_CLOSE", "CAMERA_OPEN")
	_share.theme_type_variation = "SlotOnButton" if Voice.sharing else "SlotButton"
	_share.tooltip_text = "SCREEN_STOP" if Voice.sharing else "SCREEN_SHARE"
	_reach.theme_type_variation = "SlotButton" if TalkPanel.is_usual() else "SlotOnButton"
	_reach.tooltip_text = tr("REACH_TITLE") + ": " + TalkPanel.describe_reach()
	_announce.theme_type_variation = "SlotOnButton" if Office.me.announcing else "SlotButton"
	_announce.tooltip_text = "ANNOUNCE_STOP" if Office.me.announcing else "ANNOUNCE_START"
	_chip.visible = Voice.sharing
	if Voice.sharing:
		var watchers := Voice.watchers_of(Office.me)
		_watchers.text = str(watchers.size())
		_watchers.tooltip_text = UiParts.describe_watchers(watchers)
		_chip_sound.icon = (
			preload("res://assets/ui/volume.png") if Voice.screen_sound == "on"
			else preload("res://assets/ui/volume_off.png"))
		_chip_sound.tooltip_text = "SHARE_SOUND_%s_HINT" % Voice.screen_sound.to_upper()


func _show_state(
		slot: Button, is_on: bool, on_icon: Texture2D, off_icon: Texture2D, on_look: String, off_look: String,
		on_hint: String, off_hint: String) -> void:
	slot.icon = on_icon if is_on else off_icon
	slot.theme_type_variation = on_look if is_on else off_look
	slot.tooltip_text = on_hint if is_on else off_hint


func _on_share() -> void:
	if Voice.sharing:
		Voice.toggle_sharing()
	else:
		share_requested.emit()
