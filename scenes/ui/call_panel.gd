class_name CallPanel
extends PanelContainer
## A call that comes in, goes out or is going on. Also says who speaks to everyone, and when an admin muted us.

@onready var _call: Control = %Call
@onready var _text: Label = %Text
@onready var _accept: Button = %Accept
@onready var _end: Button = %End
@onready var _announcement: Label = %Announcement
@onready var _muted: Control = %Muted


func _ready() -> void:
	_accept.pressed.connect(func() -> void: Office.answer_call(true))
	_end.pressed.connect(_on_end)
	Office.call_changed.connect(_refresh)
	Office.entered.connect(_refresh)
	Office.person_changed.connect(_refresh.unbind(1))
	Office.person_left.connect(_refresh.unbind(1))
	_refresh()


func _refresh() -> void:
	if Office.me == null:
		return
	var state := Office.call_state
	_call.visible = state != ""
	if state != "":
		_text.text = tr("CALL_" + state.to_upper()) % Office.call_with.display_name
		_accept.visible = state == "ringing"
		_end.text = {"ringing": "CALL_DECLINE", "calling": "CANCEL"}.get(state, "CALL_HANG_UP")

	var names := PackedStringArray()
	for person: Person in Office.people.values():
		if person.announcing:
			names.append(tr("ROSTER_YOU") % person.display_name if person == Office.me else person.display_name)
	_announcement.visible = not names.is_empty()
	_announcement.text = tr("ANNOUNCING") % ", ".join(names)
	_muted.visible = Office.me.muted
	visible = _call.visible or _announcement.visible or _muted.visible


func _on_end() -> void:
	if Office.call_state == "ringing":
		Office.answer_call(false)
	else:
		Office.hang_up()
