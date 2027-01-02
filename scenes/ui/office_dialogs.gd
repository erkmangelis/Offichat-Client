class_name OfficeDialogs
extends Control
## What is about the office itself while we are inside: inviting, managing and editing it, and who knocks at the door.
## It is above everything else.

const _MARGIN := 14.0
const _MANAGE_WIDTH := 900.0
const _NOTE_SECONDS := 5.0

var _knocks := UiParts.column(8)
var _note := PanelContainer.new()
var _note_text := UiParts.whole_label("")
var _note_left := 0.0
## The dialog, the office's page or the editor. Only one of them is open.
var _open: Control


func _ready() -> void:
	theme = GameTheme.get_theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_knocks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_knocks)
	_note.add_child(_note_text)
	_note.hide()
	add_child(_note)
	Office.requests_changed.connect(_show_knocks)
	Office.entered.connect(_show_knocks)
	Office.rebuilt.connect(say.bind("OFFICE_REBUILT"))
	_show_knocks()
	resized.connect(_arrange)


func _process(delta: float) -> void:
	_note_left -= delta
	_note.visible = _note_left > 0.0
	_arrange()


func is_open() -> bool:
	return _open != null


## What may be in front of a shared screen.
func panels() -> Array[Control]:
	return [_knocks, _note]


func close() -> void:
	if _open is OfficeEditor:
		(_open as OfficeEditor).cancel()
	elif _open is DeskEditor:
		(_open as DeskEditor).cancel()
	elif _open != null:
		_forget()


func _forget() -> void:
	if _open != null:
		_open.queue_free()
		_open = null


func _show(control: Control) -> void:
	_forget()
	_open = control
	add_child(control)


func invite() -> void:
	if Office.info == null:
		return
	var dialog := InviteDialog.new(Office.info.id)
	dialog.closed.connect(func() -> void: _open = null)
	_show(dialog)


func manage(tab := "people") -> void:
	if Office.info == null:
		return
	var dialog := CenterDialog.new("", _MANAGE_WIDTH)
	var page := ManagePage.new()
	page.office = Office.info.id
	page.tab = tab
	page.offers_way_in = false
	page.edit_requested.connect(edit.unbind(1), CONNECT_DEFERRED)
	# The server sends us out, if we have no business here any more.
	page.gone.connect(dialog.close, CONNECT_DEFERRED)
	dialog.set_title(Office.info.name)
	dialog.body.add_child(page)
	dialog.closed.connect(func() -> void: _open = null)
	_show(dialog)


func edit() -> void:
	if Office.info == null:
		return
	var editor := OfficeEditor.new()
	editor.office = Office.info.id
	editor.closed.connect(_forget)
	editor.saved.connect(_forget)
	_show(editor)


## Our own desk.
func decorate() -> void:
	var desk := Office.my_desk()
	if desk == null:
		return
	var editor := DeskEditor.new()
	editor.office = Office.info.id
	editor.start = desk.look
	editor.closed.connect(_forget)
	_show(editor)


func say(key: String) -> void:
	_note_text.text = tr(key)
	_note.reset_size()
	_note_left = _NOTE_SECONDS


func _show_knocks() -> void:
	UiParts.clear(_knocks)
	# More than that would hide the office. The others are on the page for managing it.
	for request in Office.requests.slice(0, 2):
		var panel := PanelContainer.new()
		var column := UiParts.column(8)
		var row := UiParts.row(10)
		var face := Face.new(40.0)
		face.show_look(request.look)
		row.add_child(face)
		var texts := UiParts.column(0)
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texts.add_child(UiParts.paragraph(tr("AT_THE_DOOR") % request.name))
		if request.note != "":
			texts.add_child(UiParts.paragraph(request.note, "MutedLabel"))
		row.add_child(texts)
		column.add_child(row)
		var buttons := UiParts.row(8)
		for accept: bool in [true, false]:
			var button := UiParts.button(
				"KNOCK_ALLOW" if accept else "NOT_NOW", preload("res://assets/ui/door.png") if accept else null,
				_answer.bind(request, accept), "AccentButton" if accept else "")
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			buttons.add_child(button)
		column.add_child(buttons)
		panel.add_child(column)
		_knocks.add_child(panel)
	_arrange()


func _answer(request: JoinRequest, accept: bool) -> void:
	# The list comes back from the server without this one.
	Office.requests.erase(request)
	Office.requests_changed.emit()
	var answer := await Offices.answer_request(Office.info.id, request.id, accept)
	if answer.has("code") and is_inside_tree():
		say(Session.error_key(answer["code"]))


func _arrange() -> void:
	var is_narrow := size.x < size.y
	var width := minf(300.0, size.x - _MARGIN * 2.0)
	_knocks.custom_minimum_size.x = width
	_knocks.reset_size()
	_knocks.position = Vector2(
		(size.x - width) / 2.0, _MARGIN + 46.0) if is_narrow else Vector2(_MARGIN, _MARGIN + 74.0 + 46.0 + (46.0 if Office.pet != null else 0.0))
	_note.position = Vector2((size.x - _note.size.x) / 2.0, size.y * 0.2).round()
