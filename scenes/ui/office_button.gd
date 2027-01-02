class_name OfficeButton
extends PanelContainer
## The name of the office that we are in. A click opens what we may do about it.

signal invite_requested
signal manage_requested(tab: String)
signal edit_requested
signal leave_requested

enum { _INVITE, _MANAGE, _REQUESTS, _EDIT, _LEAVE }

var _name := UiParts.label("", "HeadLabel")
var _about := UiParts.label("", "MutedLabel")
var _waiting := UiParts.whole_label("", "LiveLabel")
var _menu := PopupMenu.new()
var _wait := 0.0


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var row := UiParts.row(8)
	var texts := UiParts.column(-4)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_child(_name)
	texts.add_child(_about)
	row.add_child(texts)
	_waiting.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_waiting)
	row.add_child(UiParts.picture(preload("res://assets/ui/menu.png")))
	for control: Control in [row, texts, _name, _about, _waiting]:
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	add_child(_menu)
	_menu.id_pressed.connect(_on_chosen)
	for changed: Signal in [Office.entered, Office.changed, Office.requests_changed]:
		changed.connect(_refresh)
	_refresh()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0 and is_visible_in_tree():
		_wait = 1.0
		_refresh()


func _refresh() -> void:
	if Office.me == null:
		return
	_name.text = Office.title()
	tooltip_text = _name.text
	var inside := StreetPage.describe_count(Office.people.size())
	_about.text = "%s · %s" % [Office.info.role.title(), inside] if Office.info != null else inside
	_waiting.visible = not Office.requests.is_empty()
	_waiting.text = str(Office.requests.size())


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_open()


func _open() -> void:
	_menu.clear()
	if Office.may("invite"):
		_menu.add_icon_item(preload("res://assets/ui/link.png"), "OFFICE_INVITE", _INVITE)
	if not Office.requests.is_empty():
		_menu.add_icon_item(preload("res://assets/ui/door.png"), "MANAGE_REQUESTS", _REQUESTS)
	if Office.info != null:
		_menu.add_icon_item(
			preload("res://assets/voice/settings.png"),
			"OFFICE_MANAGE" if Office.info.may_manage() else "OFFICE_PEOPLE", _MANAGE)
	if Office.may("editOffice"):
		_menu.add_icon_item(preload("res://assets/ui/edit.png"), "OFFICE_EDIT", _EDIT)
	_menu.add_icon_item(preload("res://assets/ui/bring_back.png"), "OFFICE_LEAVE", _LEAVE)
	_menu.reset_size()
	var place := get_global_rect()
	_menu.popup(Rect2i(Vector2i(int(place.position.x), int(place.end.y) + 4), Vector2i.ZERO))


func _on_chosen(id: int) -> void:
	match id:
		_INVITE:
			invite_requested.emit()
		_MANAGE:
			manage_requested.emit("people")
		_REQUESTS:
			manage_requested.emit("requests")
		_EDIT:
			edit_requested.emit()
		_LEAVE:
			leave_requested.emit()
