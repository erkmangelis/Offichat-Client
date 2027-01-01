class_name RosterPanel
extends PanelContainer
## Who is in the office and what they are up to, plus our own presence and profile.

signal person_chosen(person: Person)
signal visit_requested(person: Person)
signal profile_requested
signal sign_out_requested

const _PRESENCES: Array[String] = ["available", "busy", "away"]
const _LIST_MAX_HEIGHT := 300.0

enum _Action { WATCH, VISIT, WHISPER, CALL, MUTE, UNMUTE, REMOVE }

var _chosen: Person
## In the quick interface the list takes all the height there is.
var fills := false:
	set(value):
		fills = value
		_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL if fills else Control.SIZE_FILL
		_refresh()

@onready var _title: Label = %Title
@onready var _scroll: ScrollContainer = %Scroll
@onready var _list: VBoxContainer = %List
@onready var _presence: OptionButton = %Presence
@onready var _menu: PopupMenu = %Menu
@onready var _confirm: ConfirmationDialog = %Confirm


func _ready() -> void:
	for presence in _PRESENCES:
		_presence.add_item("PRESENCE_" + presence.to_upper())
	_presence.item_selected.connect(
		func(index: int) -> void: Net.send("presence", {"presence": _PRESENCES[index]}))
	(%Profile as Button).pressed.connect(profile_requested.emit)
	(%SignOut as Button).pressed.connect(sign_out_requested.emit)
	_menu.id_pressed.connect(_on_action)
	_confirm.confirmed.connect(func() -> void: _moderate("remove"))
	Office.entered.connect(_refresh)
	Office.person_joined.connect(_refresh.unbind(1))
	Office.person_left.connect(_refresh.unbind(1))
	Office.person_changed.connect(_refresh.unbind(1))
	_refresh()


func _refresh() -> void:
	if Office.me == null:
		return
	_title.text = tr("ROSTER_TITLE") % Office.people.size()
	_presence.select(_PRESENCES.find(Office.me.presence))

	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var people := Office.people.values()
	people.sort_custom(func(a: Person, b: Person) -> bool:
		if (a == Office.me) != (b == Office.me):
			return a == Office.me
		return a.display_name.naturalnocasecmp_to(b.display_name) < 0)
	for person: Person in people:
		_list.add_child(_create_row(person))
	_scroll.custom_minimum_size.y = 60.0 if fills else minf(_list.get_combined_minimum_size().y, _LIST_MAX_HEIGHT)


func _create_row(person: Person) -> Control:
	var is_me := person == Office.me
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(10, 10)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.add_theme_stylebox_override("panel", Avatar.presence_dot(person.presence))
	row.add_child(dot)

	var face := Face.new()
	face.person = person
	row.add_child(face)
	row.move_child(face, 0)

	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", -2)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_child(_create_label(tr("ROSTER_YOU") % person.display_name if is_me else person.display_name))
	var details := PackedStringArray()
	if person.sharing:
		details.append(tr("ROSTER_SHARING"))
	if person.in_call:
		details.append(tr("ROSTER_IN_CALL"))
	if person.hand_up:
		details.append(tr("ROSTER_HAND_UP"))
	if person.bubble >= 0:
		details.append(tr("ROSTER_IN_BUBBLE"))
	if person.channel != "":
		details.append("#" + person.channel)
	if person.muted:
		details.append(tr("ROSTER_MUTED"))
	for detail: String in [person.job_title, person.status_message]:
		if detail != "":
			details.append(detail)
	if not details.is_empty():
		var label := _create_label(" · ".join(details))
		label.theme_type_variation = "MutedLabel"
		texts.add_child(label)
	row.add_child(texts)

	if not is_me:
		row.tooltip_text = "ROSTER_HINT"
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.gui_input.connect(func(event: InputEvent) -> void:
			var click := event as InputEventMouseButton
			if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
				_open_menu(person))
	return row


func _open_menu(person: Person) -> void:
	_chosen = person
	_menu.clear()
	if person.sharing and Voice.is_available():
		_menu.add_item("SCREEN_LEAVE" if Voice.watching == person.id else "DO_WATCH", _Action.WATCH)
	_menu.add_item("ROSTER_VISIT", _Action.VISIT)
	_menu.add_item("ROSTER_WHISPER", _Action.WHISPER)
	if Voice.is_available():
		_menu.add_item("ROSTER_CALL" if Office.call_state == "" else "ROSTER_INVITE", _Action.CALL)
		_menu.set_item_disabled(-1, not Office.can_call() or person.in_call)
	if Office.me.admin and not person.admin:
		_menu.add_separator()
		if person.muted:
			_menu.add_item("ROSTER_UNMUTE", _Action.UNMUTE)
		else:
			_menu.add_item("ROSTER_MUTE", _Action.MUTE)
		_menu.add_item("ROSTER_REMOVE", _Action.REMOVE)
	_menu.reset_size()
	_menu.popup(Rect2i(Vector2i(get_global_mouse_position()), Vector2i.ZERO))


func _on_action(id: int) -> void:
	match id:
		_Action.WATCH:
			Voice.toggle_watch(_chosen)
		_Action.VISIT:
			visit_requested.emit(_chosen)
		_Action.WHISPER:
			person_chosen.emit(_chosen)
		_Action.CALL:
			Office.start_call(_chosen)
		_Action.MUTE:
			_moderate("mute")
		_Action.UNMUTE:
			_moderate("unmute")
		_Action.REMOVE:
			_confirm.dialog_text = tr("ROSTER_REMOVE_SURE") % _chosen.display_name
			_confirm.popup_centered()


func _moderate(action: String) -> void:
	Net.send("moderate", {"id": _chosen.id, "action": action})


func _create_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return label
