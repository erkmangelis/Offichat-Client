class_name VoiceBar
extends VBoxContainer
## Joining voice, and then the microphone, the sound, who hears us, the camera, screens, the settings and leaving.
## Hidden where there is no voice.

const _MICROPHONE := preload("res://assets/voice/microphone.png")
const _MICROPHONE_OFF := preload("res://assets/voice/microphone_off.png")
const _HEADPHONES := preload("res://assets/voice/headphones.png")
const _HEADPHONES_OFF := preload("res://assets/voice/headphones_off.png")
const _CAMERA := preload("res://assets/voice/camera.png")
const _CAMERA_OFF := preload("res://assets/voice/camera_off.png")
const _ICON_COLORS: Array[String] = ["icon_normal_color", "icon_hover_color", "icon_pressed_color"]
const _ON_COLOR := Color("5fcf80")
const _OFF_COLOR := Color("f0716b")

@onready var _join: Button = %Join
@onready var _controls: Control = %Controls
@onready var _microphone: Button = %Microphone
@onready var _sound: Button = %Sound
@onready var _camera: Button = %Camera
@onready var _share: Button = %Share
@onready var _announce: Button = %Announce
@onready var _screens: Control = %Screens
@onready var _screen_rows: Control = %ScreenRows
@onready var _show_talk: Button = %ShowTalk
@onready var _talk: TalkPanel = %Talk
@onready var _settings: Control = %Settings


func _ready() -> void:
	# While talking with a held button, a click would be in every sentence.
	for button: Button in [_microphone, _sound]:
		button.add_to_group(Sounds.OWN_SOUND)
	_join.pressed.connect(Voice.join)
	_microphone.button_down.connect(Voice.press_microphone)
	_microphone.button_up.connect(Voice.release_microphone)
	_sound.pressed.connect(Voice.toggle_deafened)
	_camera.pressed.connect(Voice.toggle_camera)
	_share.pressed.connect(Voice.toggle_sharing)
	_announce.pressed.connect(Voice.toggle_announcing)
	Office.person_changed.connect(_refresh.unbind(1))
	(%Leave as Button).pressed.connect(Voice.leave)
	(%ShowSettings as Button).pressed.connect(_toggle_settings)
	_show_talk.pressed.connect(_toggle_talk)
	Talk.changed.connect(_refresh)
	Voice.changed.connect(_refresh)
	Voice.screens_changed.connect(_refresh_screens)
	_refresh()
	_refresh_screens()


func _refresh() -> void:
	visible = Voice.is_available()
	_join.visible = not Voice.connected
	_join.disabled = Voice.joined
	_join.text = "VOICE_CONNECTING" if Voice.joined else "VOICE_JOIN"
	_controls.visible = Voice.connected
	if not Voice.connected:
		_settings.hide()
		_talk.hide()
	_show_state(
		_microphone, Voice.microphone_on, _MICROPHONE, _MICROPHONE_OFF,
		"VOICE_MICROPHONE_CLOSE", "VOICE_HOLD_TO_TALK" if Voice.push_to_talk else "VOICE_MICROPHONE_OPEN")
	var is_announcing := Office.me != null and Office.me.announcing
	_announce.visible = Office.me != null and Office.me.admin
	_announce.tooltip_text = "ANNOUNCE_STOP" if is_announcing else "ANNOUNCE_START"
	if Office.me != null:
		_show_talk.tooltip_text = tr("REACH_TITLE") + ": " + TalkPanel.describe_reach()
	_share.visible = Voice.can_share_screen()
	_share.tooltip_text = "SCREEN_STOP" if Voice.sharing else "SCREEN_SHARE"
	for color: String in _ICON_COLORS:
		_share.add_theme_color_override(color, _ON_COLOR if Voice.sharing else Color.WHITE)
		_show_talk.add_theme_color_override(
			color, _ON_COLOR if Office.me != null and not TalkPanel.is_usual() else Color.WHITE)
		_announce.add_theme_color_override(color, _ON_COLOR if is_announcing else Color.WHITE)
	_show_state(_camera, Voice.camera_on, _CAMERA, _CAMERA_OFF, "CAMERA_CLOSE", "CAMERA_OPEN")
	_show_state(_sound, not Voice.deafened, _HEADPHONES, _HEADPHONES_OFF, "VOICE_DEAFEN", "VOICE_UNDEAFEN")


func _show_state(
		button: Button, is_on: bool, on_icon: Texture2D, off_icon: Texture2D,
		on_hint: String, off_hint: String) -> void:
	button.icon = on_icon if is_on else off_icon
	button.tooltip_text = on_hint if is_on else off_hint
	for color: String in _ICON_COLORS:
		button.add_theme_color_override(color, _ON_COLOR if is_on else _OFF_COLOR)


## A row for everyone around us who shares their screen.
func _refresh_screens() -> void:
	_screens.visible = not Voice.screens.is_empty()
	for row in _screen_rows.get_children():
		row.free()
	for id in Voice.screens:
		if not Office.people.has(id):
			continue
		var is_watching := Voice.watching == id
		var row := HBoxContainer.new()
		var text := Label.new()
		text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		text.text = tr("SCREEN_OF") % Office.people[id].display_name
		text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		text.custom_minimum_size.x = 220
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var button := Button.new()
		button.text = "SCREEN_CLOSE" if is_watching else "SCREEN_WATCH"
		button.focus_mode = Control.FOCUS_NONE
		# Later, because this button is replaced as soon as we watch.
		button.pressed.connect(Voice.watch.bind(0 if is_watching else id), CONNECT_DEFERRED)
		row.add_child(text)
		row.add_child(button)
		_screen_rows.add_child(row)


## Opens the choices of who hears us.
func open_talk() -> void:
	if Voice.connected:
		_settings.hide()
		_talk.show()


func _toggle_settings() -> void:
	_talk.hide()
	_settings.visible = not _settings.visible


func _toggle_talk() -> void:
	_settings.hide()
	_talk.visible = not _talk.visible
