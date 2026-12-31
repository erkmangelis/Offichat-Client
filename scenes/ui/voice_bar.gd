class_name VoiceBar
extends VBoxContainer
## Joining voice, and then the microphone, the sound, the camera, screens, the devices and leaving. Hidden where
## there is no voice.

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
@onready var _screens: Control = %Screens
@onready var _screen_rows: Control = %ScreenRows
@onready var _settings: Control = %Settings
@onready var _devices: Control = %Devices
@onready var _no_names: Control = %NoNames
@onready var _pickers: Dictionary[String, OptionButton] = {
	"audioinput": %Input,
	"audiooutput": %Output,
	"videoinput": %CameraInput,
}


func _ready() -> void:
	_join.pressed.connect(Voice.join)
	_microphone.pressed.connect(Voice.toggle_microphone)
	_sound.pressed.connect(Voice.toggle_deafened)
	_camera.pressed.connect(Voice.toggle_camera)
	_share.pressed.connect(Voice.toggle_sharing)
	(%Leave as Button).pressed.connect(Voice.leave)
	(%ShowSettings as Button).pressed.connect(_toggle_settings)
	for kind: String in _pickers:
		_pickers[kind].item_selected.connect(func(index: int) -> void:
			Voice.use_device(kind, _pickers[kind].get_item_metadata(index)))
	Voice.changed.connect(_refresh)
	Voice.devices_changed.connect(_refresh_devices)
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
	_show_state(
		_microphone, Voice.microphone_on, _MICROPHONE, _MICROPHONE_OFF,
		"VOICE_MICROPHONE_CLOSE", "VOICE_MICROPHONE_OPEN")
	_share.visible = Voice.can_share_screen()
	_share.tooltip_text = "SCREEN_STOP" if Voice.sharing else "SCREEN_SHARE"
	for color: String in _ICON_COLORS:
		_share.add_theme_color_override(color, _ON_COLOR if Voice.sharing else Color.WHITE)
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


func _toggle_settings() -> void:
	_settings.visible = not _settings.visible
	if _settings.visible:
		Voice.ask_for_devices()


func _refresh_devices() -> void:
	_no_names.visible = Voice.devices.is_empty()
	_devices.visible = not Voice.devices.is_empty()
	for kind: String in _pickers:
		var picker := _pickers[kind]
		picker.clear()
		picker.add_item(tr("VOICE_DEFAULT_DEVICE"))
		picker.set_item_metadata(0, "")
		for device in Voice.devices:
			# Chrome lists its own "default" entry, which is the one above.
			if device["kind"] != kind or device["id"] == "default":
				continue
			picker.add_item(device["label"])
			picker.set_item_metadata(-1, device["id"])
			if device["id"] == Voice.chosen_devices.get(kind):
				picker.select(picker.item_count - 1)
		# Some browsers don't let pages choose the speaker.
		picker.disabled = picker.item_count == 1
