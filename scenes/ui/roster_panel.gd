class_name RosterPanel
extends PanelContainer
## Who is in the office and what they are up to, plus our own presence and profile.

signal person_chosen(person: Person)
signal profile_requested
signal sign_out_requested

const _PRESENCES: Array[String] = ["available", "busy", "away"]
const _LIST_MAX_HEIGHT := 300.0

@onready var _title: Label = %Title
@onready var _scroll: ScrollContainer = %Scroll
@onready var _list: VBoxContainer = %List
@onready var _presence: OptionButton = %Presence


func _ready() -> void:
	for presence in _PRESENCES:
		_presence.add_item("PRESENCE_" + presence.to_upper())
	_presence.item_selected.connect(
		func(index: int) -> void: Net.send("presence", {"presence": _PRESENCES[index]}))
	(%Profile as Button).pressed.connect(profile_requested.emit)
	(%SignOut as Button).pressed.connect(sign_out_requested.emit)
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
	_scroll.custom_minimum_size.y = minf(_list.get_combined_minimum_size().y, _LIST_MAX_HEIGHT)


func _create_row(person: Person) -> Control:
	var is_me := person == Office.me
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(10, 10)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.add_theme_stylebox_override("panel", Avatar.presence_dot(person.presence))
	row.add_child(dot)

	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", -2)
	texts.add_child(_create_label(tr("ROSTER_YOU") % person.display_name if is_me else person.display_name))
	var details := PackedStringArray()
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
				person_chosen.emit(person))
	return row


func _create_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return label
