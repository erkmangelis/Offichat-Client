class_name VoiceSettings
extends PanelContainer
## The devices, a microphone test, how we want to talk and hear, and how loud each person is for us.

const _PEOPLE_MAX_HEIGHT := 120.0

@onready var _devices: Control = %Devices
@onready var _no_names: Control = %NoNames
@onready var _pickers: Dictionary[String, OptionButton] = {
	"audioinput": %Input,
	"audiooutput": %Output,
	"videoinput": %CameraInput,
}
@onready var _test: Button = %TestButton
@onready var _level: ProgressBar = %Level
@onready var _push_to_talk: CheckBox = %PushToTalk
@onready var _stereo: CheckBox = %Stereo
@onready var _blur: CheckBox = %Blur
@onready var _captions: CheckBox = %Captions
@onready var _record: Button = %Record
@onready var _people_title: Control = %PeopleTitle
@onready var _scroll: ScrollContainer = %Scroll
@onready var _people: Control = %People


func _ready() -> void:
	for kind: String in _pickers:
		_pickers[kind].item_selected.connect(func(index: int) -> void:
			Voice.use_device(kind, _pickers[kind].get_item_metadata(index)))
	_test.pressed.connect(func() -> void: Voice.test_microphone(not Voice.testing))
	_push_to_talk.toggled.connect(Voice.set_push_to_talk)
	_stereo.toggled.connect(Voice.set_stereo)
	_blur.toggled.connect(Voice.set_blur)
	_captions.toggled.connect(Voice.set_captions)
	_record.pressed.connect(func() -> void: Voice.set_recording(not Voice.recording))
	Voice.recording_changed.connect(_refresh_record)
	visibility_changed.connect(_on_visibility_changed)
	Voice.devices_changed.connect(_refresh_devices)
	Voice.test_changed.connect(_refresh_test)
	Office.person_joined.connect(_refresh_people.unbind(1))
	Office.person_left.connect(_refresh_people.unbind(1))
	Office.person_changed.connect(_refresh_people.unbind(1))


func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		_push_to_talk.set_pressed_no_signal(Voice.push_to_talk)
		_stereo.set_pressed_no_signal(Voice.stereo)
		_blur.set_pressed_no_signal(Voice.blur)
		_captions.visible = Voice.page.canCaption()
		_captions.set_pressed_no_signal(Voice.captions)
		_refresh_record()
		_refresh_people()
		_refresh_test()
		Voice.ask_for_devices()
	elif Voice.testing:
		Voice.test_microphone(false)


func _refresh_record() -> void:
	_record.visible = Voice.page != null and Voice.page.canRecord()
	_record.text = "RECORD_STOP" if Voice.recording else "RECORD_START"


func _refresh_test() -> void:
	_test.text = "VOICE_TEST_STOP" if Voice.testing else "VOICE_TEST"
	_level.value = Voice.level


## One slider for everyone else who is in voice.
func _refresh_people() -> void:
	if not is_visible_in_tree():
		return
	var shown := Office.people.values().filter(
		func(person: Person) -> bool: return person != Office.me and person.voice != "off")
	var ids := shown.map(func(person: Person) -> int: return person.id)
	_people_title.visible = not shown.is_empty()
	_scroll.visible = not shown.is_empty()
	# Someone may be dragging one of the sliders, so leave those alone.
	for row in _people.get_children():
		if ids.has(row.get_meta("id")):
			ids.erase(row.get_meta("id"))
		else:
			_people.remove_child(row)
			row.queue_free()
	for id: int in ids:
		_people.add_child(_create_row(Office.people[id]))
	_scroll.custom_minimum_size.y = minf(_people.get_combined_minimum_size().y, _PEOPLE_MAX_HEIGHT)


func _create_row(person: Person) -> Control:
	var row := HBoxContainer.new()
	row.set_meta("id", person.id)
	var name_label := Label.new()
	name_label.text = person.display_name
	name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.custom_minimum_size.x = 130
	row.add_child(name_label)
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = Voice.volume_of(person.id)
	slider.focus_mode = Control.FOCUS_NONE
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(value: float) -> void: Voice.set_volume(person.id, value))
	row.add_child(slider)
	return row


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
