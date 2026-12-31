class_name CallPanel
extends PanelContainer
## A call that comes in, goes out or is going on. Also says who speaks to everyone, and when an admin muted us.
## Nobody is recorded without seeing it here.

const _LONG_TEXT := 60

@onready var _call: Control = %Call
@onready var _text: Label = %Text
@onready var _accept: Button = %Accept
@onready var _end: Button = %End
@onready var _announcement: Label = %Announcement
@onready var _muted: Control = %Muted
@onready var _recordings: Control = %Recordings


func _ready() -> void:
	_accept.pressed.connect(func() -> void: Office.answer_call(true))
	_end.pressed.connect(_on_end)
	Office.call_changed.connect(_refresh)
	Office.entered.connect(_refresh)
	Office.person_changed.connect(_refresh.unbind(1))
	Office.person_left.connect(_refresh.unbind(1))
	Voice.recording_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	if Office.me == null:
		return
	var state := Office.call_state
	_call.visible = state != ""
	if state != "":
		var names := PackedStringArray()
		for person in Office.call_people:
			names.append(person.display_name)
		_text.text = tr("CALL_" + state.to_upper()) % ", ".join(names)
		if Office.call_inviting != null:
			_text.text += "\n" + tr("CALL_CALLING") % Office.call_inviting.display_name
		# Many names go below each other instead of over the chat.
		var is_long := _text.text.length() > _LONG_TEXT
		_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if is_long else TextServer.AUTOWRAP_OFF
		_text.custom_minimum_size.x = 340.0 if is_long else 0.0
		_accept.visible = state == "ringing"
		_end.text = {"ringing": "CALL_DECLINE", "calling": "CANCEL"}.get(state, "CALL_HANG_UP")

	var speakers := PackedStringArray()
	for person: Person in Office.people.values():
		if person.announcing:
			speakers.append(tr("ROSTER_YOU") % person.display_name if person == Office.me else person.display_name)
	_announcement.visible = not speakers.is_empty()
	_announcement.text = tr("ANNOUNCING") % ", ".join(speakers)
	_muted.visible = Office.me.muted
	_refresh_recordings()
	visible = (
		_call.visible or _announcement.visible or _muted.visible or _recordings.get_child_count() > 0)


func _refresh_recordings() -> void:
	for row in _recordings.get_children():
		_recordings.remove_child(row)
		row.queue_free()
	if Voice.recording:
		var names := PackedStringArray()
		for id in Voice.recorded:
			if Office.people.has(id):
				names.append(Office.people[id].display_name)
		var text := tr("RECORDING_ALONE") if names.is_empty() else tr("RECORDING_WITH") % ", ".join(names)
		_add_recording(text, "RECORD_STOP", Voice.set_recording.bind(false))
	for person in Voice.recorders():
		if Voice.allowed_recorders.has(person.id):
			_add_recording(
				tr("RECORDED_BY") % person.display_name, "RECORDING_FORBID",
				Voice.allow_recording.bind(person, false))
		else:
			_add_recording(
				tr("RECORDED_WITHOUT") % person.display_name, "RECORDING_ALLOW",
				Voice.allow_recording.bind(person, true))


func _add_recording(text: String, action: String, on_pressed: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(10, 10)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.add_theme_stylebox_override("panel", Avatar.presence_dot("busy"))
	row.add_child(dot)
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var button := Button.new()
	button.text = action
	button.focus_mode = Control.FOCUS_NONE
	# Later, because this button is replaced by what it does.
	button.pressed.connect(on_pressed, CONNECT_DEFERRED)
	row.add_child(button)
	_recordings.add_child(row)


func _on_end() -> void:
	if Office.call_state == "ringing":
		Office.answer_call(false)
	else:
		Office.hang_up()
