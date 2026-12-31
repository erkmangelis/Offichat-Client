class_name DoorPanel
extends PanelContainer
## People who want to come in to us, and a locked room or a talk bubble next to us that we could ask to enter.

var _rows := VBoxContainer.new()
var _room: OfficeMap.Zone
var _bubble: Person


func _ready() -> void:
	add_child(_rows)
	Talk.changed.connect(_refresh)


func _process(_delta: float) -> void:
	if Office.me == null:
		return
	var room := Talk.room_ahead()
	var bubble := Talk.bubble_ahead()
	if room != _room or bubble != _bubble:
		_room = room
		_bubble = bubble
		_refresh()


func _refresh() -> void:
	for row in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	for knock in Talk.knocks:
		var text := tr("BUBBLE_KNOCK" if knock.room == "" else "ROOM_KNOCKING") % knock.person.display_name
		_add_row(text, {
			"KNOCK_ALLOW": Talk.answer.bind(knock, true), "KNOCK_REFUSE": Talk.answer.bind(knock, false)})
	if _room != null:
		_add_ask(tr("ROOM_IS_LOCKED") % _room.title(), "ROOM_KNOCK", Talk.knock_on_room.bind(_room))
	if _bubble != null:
		_add_ask(tr("BUBBLE_NEAR") % _bubble.display_name, "BUBBLE_ASK", Talk.ask_to_join.bind(_bubble.bubble))
	visible = _rows.get_child_count() > 0


func _add_ask(text: String, action: String, on_pressed: Callable) -> void:
	_add_row(text, {"KNOCK_WAITING": Callable()} if Talk.is_waiting else {action: on_pressed})


func _add_row(text: String, actions: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	for action: String in actions:
		var button := Button.new()
		button.text = action
		button.focus_mode = Control.FOCUS_NONE
		var on_pressed: Callable = actions[action]
		button.disabled = not on_pressed.is_valid()
		if on_pressed.is_valid():
			# Later, because this button is replaced by what it does.
			button.pressed.connect(on_pressed, CONNECT_DEFERRED)
		row.add_child(button)
	_rows.add_child(row)
