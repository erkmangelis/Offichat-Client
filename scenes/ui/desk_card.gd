class_name DeskCard
extends PanelContainer
## About the desk that we stand or sit at: take it, decorate it, leave a note, or read the notes on our own. Both
## interfaces show the same one.

signal decorate_requested
## We have a place to go to.
signal seat_chosen(desk: Desk)

## In tiles, from the middle of a desk.
const _REACH := 2.3
const _CHECK_SECONDS := 0.15
const _WIDTH := 310.0
const _TEXT_WIDTH := 150.0
const _MOST_NOTES_HEIGHT := 330.0
const _ERROR_COLOR := Color("ff9a94")

enum { _USUAL, _CLAIMED, _WRITING, _SENT, _READING, _LEAVING }

var walker: Walker

var _desk: Desk
## The one that somebody closed this at, until they go elsewhere.
var _closed_at: Variant = null
var _shows := _USUAL
var _draft := ""
var _color := 0
var _trouble := ""
var _is_busy := false
## What the server sent, or null while we wait.
var _notes: Variant = null
var _wait := 0.0
var _rows := UiParts.column(10)
var _field: LineEdit


func _ready() -> void:
	theme = GameTheme.get_theme()
	custom_minimum_size.x = _WIDTH
	add_child(_rows)
	hide()
	Office.desks_changed.connect(_on_desks_changed)
	Office.entered.connect(_forget)
	Office.rebuilt.connect(_forget)
	Office.changed.connect(_refresh)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or Office.me == null or walker == null:
		return
	_wait = _CHECK_SECONDS
	var near := desk_near()
	if near == null or _desk == null or near.tile() != _desk.tile():
		# Whoever only walks past wants nothing from it.
		if near != null and (walker.is_walking() or Office.me.pose == "walk"):
			near = null
		if near == _desk:
			return
		_desk = near
		_shows = _USUAL
		_draft = ""
		_trouble = ""
		_closed_at = null
		_refresh()


## The desk that is meant when we do something here, or null.
static func desk_near() -> Desk:
	if not Office.has_desks:
		return null
	if Office.me.pose == "sit":
		return Office.desk_of_seat(Office.map.tile_at(Office.me.position))
	var closest: Desk = null
	var shortest := _REACH * Office.map.tile_size
	var room := Office.map.zone_at(Office.me.position)
	for desk in Office.desks:
		var middle := desk.item.center(Office.map.tile_size)
		var distance := middle.distance_to(Office.me.position)
		if distance < shortest and Office.map.zone_at(middle) == room:
			closest = desk
			shortest = distance
	return closest


## The desk that this is about, for the frame around it.
func shown_desk() -> Desk:
	return _desk if visible else null


## What the key for everything does at this desk, or null.
func action() -> Interaction.Action:
	if _desk == null or Office.me.pose == "sit" or _is_busy:
		return null
	var place := _desk.item.center(Office.map.tile_size) - Vector2(0, 26)
	if _desk.is_free() and Office.may_claim_desk() and Office.my_desk() == null:
		return Interaction.Action.new(tr("DESK_CLAIM"), preload("res://assets/ui/desk.png"), claim, place)
	if _is_somebody_elses() and _shows != _WRITING and not _is_owner_here():
		return Interaction.Action.new(tr("DESK_WRITE"), preload("res://assets/ui/note.png"), write, place)
	return null


func claim() -> void:
	var place := _desk
	if place == null or not await _do(
			HTTPClient.METHOD_POST, "/desks", {"x": place.tile().x, "y": place.tile().y}):
		return
	_shows = _CLAIMED
	_closed_at = null
	_refresh()
	seat_chosen.emit(place)


func write() -> void:
	_show(_WRITING)
	if _field != null:
		_field.grab_focus()


## Opens it again after somebody closed it.
func open() -> void:
	_closed_at = null
	_wait = 0.0
	_refresh()


func close() -> void:
	_closed_at = _desk.tile() if _desk != null else null
	_shows = _USUAL
	_refresh()


func _forget() -> void:
	_desk = null
	_closed_at = null
	_shows = _USUAL
	_wait = 0.0
	_refresh()


func _show(what: int) -> void:
	_shows = what
	_trouble = ""
	_refresh()


func _is_mine() -> bool:
	return _desk != null and _desk.owner == Office.me.id


func _is_somebody_elses() -> bool:
	return _desk != null and _desk.owner != 0 and not _is_mine()


func _is_owner_here() -> bool:
	var person: Person = Office.people.get(_desk.owner)
	return person != null and person.pose == "sit" and Office.desk_of_seat(Office.map.tile_at(person.position)) == _desk


func _on_desks_changed() -> void:
	if _desk == null:
		return
	# Every desk is a new object now.
	var before := _desk
	_desk = null
	for desk in Office.desks:
		if desk.tile() == before.tile():
			_desk = desk
	if _desk == null or _desk.owner != before.owner:
		_shows = _USUAL
		_draft = ""
	if _shows == _WRITING:
		# Don't take the field away from under somebody's hands.
		return
	if _shows == _READING and _notes != null and (_notes as Array).size() < _desk.notes.size():
		_read()
		return
	_refresh()


## Returns whether it worked.
func _do(method: HTTPClient.Method, path: String, body: Variant = null) -> bool:
	if _is_busy or Office.info == null:
		return false
	_is_busy = true
	_trouble = ""
	var answer := await Offices.change(Office.info.id, method, path, body)
	_is_busy = false
	if not is_inside_tree() or Office.me == null:
		return false
	if answer.has("code"):
		# Here only notes can be too many.
		_trouble = tr("NOTE_TOO_MANY" if answer["code"] == "too_many" else Session.error_key(answer["code"]))
		_refresh()
		return false
	return true


func _refresh() -> void:
	UiParts.clear(_rows)
	_field = null
	visible = _desk != null and Office.me != null and _desk.tile() != _closed_at and _build()
	if not visible:
		return
	if _trouble != "":
		var text := UiParts.paragraph(_trouble)
		text.add_theme_color_override("font_color", _ERROR_COLOR)
		_rows.add_child(text)
	for label: Label in _rows.find_children("*", "Label", true, false):
		if label.autowrap_mode != TextServer.AUTOWRAP_OFF:
			# Without a width yet, they would ask for a line for each letter.
			label.custom_minimum_size.x = _TEXT_WIDTH


## Returns whether there is anything to say about this desk.
func _build() -> bool:
	if _is_mine():
		match _shows:
			_CLAIMED:
				_add_head(tr("DESK_YOURS_NOW"), tr("DESK_YOURS_NOW_ABOUT"))
				_add_buttons([
					UiParts.button("DESK_DECORATE_IT", null, _decorate, "AccentButton"),
					UiParts.button("DESK_LATER", null, close)])
			_READING:
				_build_notes()
			_LEAVING:
				_add_head(tr("DESK_LEAVE_TITLE"), tr("DESK_LEAVE_ABOUT"))
				_add_buttons([
					UiParts.button("DESK_LEAVE", null, _give_up, "DangerButton"),
					UiParts.button("DESK_KEEP", null, _show.bind(_USUAL))])
			_:
				_add_head(tr("DESK_YOURS"), tr("DESK_NO_NOTES") if _desk.notes.is_empty() else "")
				if not _desk.notes.is_empty():
					_add_buttons([UiParts.button(
						describe_notes("DESK_READ", _desk.notes.size()), null, _read,
						"AccentButton")])
				_add_buttons([UiParts.button("DESK_DECORATE", null, _decorate)])
				var leave := UiParts.button("DESK_LEAVE", null, _show.bind(_LEAVING), "PlainButton")
				leave.add_theme_color_override("font_color", Color("ffb3b1"))
				_add_buttons([leave])
	elif _desk.owner != 0:
		_build_visit()
	elif _desk.is_shared:
		_add_head(tr("DESK_SHARED"), tr("DESK_SHARED_ABOUT"))
	elif Office.may_claim_desk():
		var has_one := Office.my_desk() != null
		_add_head(tr("DESK_FREE"), tr("DESK_MOVE_ABOUT" if has_one else "DESK_FREE_ABOUT"))
		_add_buttons([UiParts.button("DESK_MOVE" if has_one else "DESK_CLAIM", null, claim, "AccentButton")])
	else:
		return false
	return true


func _build_visit() -> void:
	var head := UiParts.row(12)
	var face := Face.new(56.0)
	face.show_look(_desk.owner_look)
	head.add_child(face)
	var texts := UiParts.column(0)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_child(UiParts.paragraph(tr("DESK_OF") % _desk.owner_name, "BrandLabel"))
	if _desk.owner_status != "":
		texts.add_child(UiParts.paragraph(_desk.owner_status))
	texts.add_child(UiParts.paragraph(_describe_owner(), "MutedLabel"))
	head.add_child(texts)
	head.add_child(_close_button(close))
	_rows.add_child(head)
	match _shows:
		_WRITING:
			_build_form()
		_SENT:
			_rows.add_child(UiParts.paragraph(tr("NOTE_SENT") % _desk.owner_name))
		_:
			_add_buttons([UiParts.button("DESK_WRITE", null, write, "AccentButton")])
	

func _describe_owner() -> String:
	if _is_owner_here():
		return tr("DESK_OWNER_HERE")
	if Office.people.has(_desk.owner):
		return tr("DESK_OWNER_INSIDE")
	return tr("DESK_LAST_HERE") % Moment.describe_day(_desk.last_seen) if _desk.last_seen > 0 else tr("DESK_OWNER_AWAY")


func _build_form() -> void:
	var paper := StyleBoxFlat.new()
	paper.bg_color = Desk.NOTE_COLORS[_color]
	paper.set_content_margin_all(12)
	_field = LineEdit.new()
	_field.text = _draft
	_field.max_length = Desk.NOTE_MAX_LENGTH
	_field.placeholder_text = tr("NOTE_HINT")
	_field.custom_minimum_size.y = 56.0
	for state: String in ["normal", "focus"]:
		_field.add_theme_stylebox_override(state, paper)
	for name: String in ["font_color", "caret_color"]:
		_field.add_theme_color_override(name, GameTheme.EDGE)
	_field.add_theme_color_override("font_placeholder_color", Color(GameTheme.EDGE, 0.6))
	_rows.add_child(_field)
	var row := UiParts.row(8)
	for i in Desk.NOTE_COLORS.size():
		var swatch := Button.new()
		swatch.focus_mode = Control.FOCUS_NONE
		swatch.custom_minimum_size = Vector2(36, 36)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		swatch.tooltip_text = "NOTE_COLOR_%d" % i
		for state: String in ["normal", "hover", "pressed"]:
			var box := StyleBoxFlat.new()
			box.bg_color = Desk.NOTE_COLORS[i]
			box.border_color = Color.WHITE if i == _color else GameTheme.EDGE
			box.set_border_width_all(3)
			swatch.add_theme_stylebox_override(state, box)
		swatch.pressed.connect(func() -> void:
			_color = i
			write(), CONNECT_DEFERRED)
		row.add_child(swatch)
	var left := UiParts.label("", "MutedLabel")
	left.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(left)
	_rows.add_child(row)
	var send := UiParts.button("NOTE_SEND", null, _send, "AccentButton")
	var count := func(text: String) -> void:
		_draft = text
		left.text = str(Desk.NOTE_MAX_LENGTH - text.length())
		send.disabled = text.strip_edges() == ""
	count.call(_draft)
	_field.caret_column = _draft.length()
	_field.text_changed.connect(count)
	_field.text_submitted.connect(_send.unbind(1), CONNECT_DEFERRED)
	_rows.add_child(UiParts.paragraph(tr("NOTE_PRIVATE") % _desk.owner_name, "MutedLabel"))
	_add_buttons([send, UiParts.button("CANCEL", null, _show.bind(_USUAL))])


func _send() -> void:
	if _draft.strip_edges() == "" or _desk == null:
		return
	if await _do(HTTPClient.METHOD_POST, _desk.path() + "/notes", {"text": _draft.strip_edges(), "color": _color}):
		_draft = ""
		_show(_SENT)


func _read() -> void:
	if _shows != _READING:
		_notes = null
	_show(_READING)
	if Office.info == null:
		return
	var answer := await Offices.change(Office.info.id, HTTPClient.METHOD_GET, "/desks/mine/notes")
	if not is_inside_tree() or _shows != _READING:
		return
	if answer.has("code"):
		_trouble = tr(Session.error_key(answer["code"]))
	show_notes(answer.get("list", []))


func show_notes(notes: Array) -> void:
	_notes = notes
	_shows = _READING
	_refresh()


func _build_notes() -> void:
	var head := UiParts.row(10)
	head.add_child(UiParts.paragraph(tr("NOTES_TITLE"), "BrandLabel"))
	head.add_child(_close_button(_show.bind(_USUAL)))
	_rows.add_child(head)
	if _notes == null or (_notes as Array).is_empty():
		_rows.add_child(UiParts.paragraph(tr("DESK_NO_NOTES") if _notes != null else "…", "MutedLabel"))
		return
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var column := UiParts.column(8)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for note: Dictionary in _notes:
		column.add_child(_create_note(note))
	scroll.add_child(column)
	column.minimum_size_changed.connect(func() -> void:
		scroll.custom_minimum_size.y = minf(column.get_combined_minimum_size().y, _MOST_NOTES_HEIGHT))
	_rows.add_child(scroll)


func _create_note(note: Dictionary) -> Control:
	var paper := StyleBoxFlat.new()
	paper.bg_color = Desk.NOTE_COLORS[clampi(int(note["color"]), 0, Desk.NOTE_COLORS.size() - 1)]
	paper.set_content_margin_all(10)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", paper)
	var column := UiParts.column(6)
	var row := UiParts.row(10)
	var face := Face.new(32.0)
	face.show_look(Look.from_message(note["from"]["appearance"]))
	row.add_child(face)
	var texts := UiParts.column(-4)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_child(UiParts.label(note["from"]["displayName"]))
	texts.add_child(UiParts.label(Moment.describe(Moment.from_server(note["at"])), "MutedLabel"))
	row.add_child(texts)
	var away := UiParts.button("", preload("res://assets/ui/bin.png"), _throw_away.bind(note), "PlainButton")
	away.tooltip_text = "NOTE_THROW_AWAY"
	for state: String in ["normal", "hover", "pressed"]:
		away.add_theme_color_override("icon_%s_color" % state, GameTheme.EDGE)
	row.add_child(away)
	column.add_child(row)
	column.add_child(UiParts.paragraph(note["text"]))
	for label: Label in [texts.get_child(0), texts.get_child(1), column.get_child(1)]:
		label.add_theme_color_override("font_color", GameTheme.EDGE)
	panel.add_child(column)
	return panel


func _throw_away(note: Dictionary) -> void:
	if await _do(HTTPClient.METHOD_DELETE, "/desks/mine/notes/%d" % int(note["id"])):
		_notes = (_notes as Array).filter(func(other: Dictionary) -> bool: return other["id"] != note["id"])
		if _shows == _READING:
			_show(_USUAL if (_notes as Array).is_empty() else _READING)


func _decorate() -> void:
	_show(_USUAL)
	decorate_requested.emit()


func _give_up() -> void:
	await _do(HTTPClient.METHOD_DELETE, "/desks/mine")


func _add_head(title: String, about: String) -> void:
	var head := UiParts.row(10)
	head.add_child(UiParts.paragraph(title, "BrandLabel"))
	head.add_child(_close_button(close))
	_rows.add_child(head)
	if about != "":
		_rows.add_child(UiParts.paragraph(about, "MutedLabel"))


func _close_button(on_press: Callable) -> Button:
	var button := UiParts.button("", preload("res://assets/ui/close.png"), on_press, "PlainButton")
	button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	button.tooltip_text = "DESK_CLOSE"
	return button


func _add_buttons(buttons: Array[Button]) -> void:
	var row := UiParts.row(8)
	for button in buttons:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
	_rows.add_child(row)


static func describe_notes(key: String, count: int) -> String:
	return TranslationServer.translate(key + "_ONE") if count == 1 else TranslationServer.translate(key + "_MANY") % count
