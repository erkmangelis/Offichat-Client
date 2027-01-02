class_name FindPage
extends VBoxContainer
## Finds offices that let themselves be found, to walk in or to ask at the door.

signal enter_requested(id: int)

const _CARD_WIDTH := 340.0
const _SEARCH_AFTER_SECONDS := 0.35
const _REFRESH_SECONDS := 15.0
const _NOTE_MAX_LENGTH := 120

var _words: LineEdit
var _flow := HFlowContainer.new()
var _nothing := UiParts.paragraph("", "MutedLabel")
var _search_in := 0.0
var _count := 0
## The office whose question "Who are you?" is open.
var _writing := 0
var _shown: Array[OfficeInfo] = []


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 14)
	add_child(UiParts.label(tr("FIND_TITLE"), "BrandLabel"))
	var field := UiParts.field("", tr("FIND_HINT"), 40, _search)
	_words = field.get_child(-1)
	_words.text_changed.connect(func(_text: String) -> void: _search_in = _SEARCH_AFTER_SECONDS)
	field.size_flags_horizontal = Control.SIZE_FILL
	add_child(field)
	_flow.add_theme_constant_override("h_separation", 14)
	_flow.add_theme_constant_override("v_separation", 14)
	add_child(_flow)
	_nothing.hide()
	add_child(_nothing)
	resized.connect(_arrange)
	get_viewport().size_changed.connect(_arrange_later)
	_words.grab_focus()


func _process(delta: float) -> void:
	_search_in -= delta
	# What somebody is writing would be lost.
	if _search_in <= 0.0 and (_writing == 0 or _count == 0):
		_search()


## Unless somebody is writing.
func search_again() -> void:
	if _writing == 0:
		_search_in = 0.0


func _search() -> void:
	_search_in = _REFRESH_SECONDS
	_count += 1
	var count := _count
	var found := await Offices.search(_words.text.strip_edges())
	if count == _count and is_inside_tree():
		_writing = 0
		_show(found)


func _show(found: Array[OfficeInfo]) -> void:
	_shown = found
	UiParts.clear(_flow)
	for info in found:
		_flow.add_child(_create_card(info))
	_nothing.visible = found.is_empty()
	_nothing.text = tr("FIND_NOTHING")
	_arrange()


func _create_card(info: OfficeInfo) -> Control:
	var panel := PanelContainer.new()
	var column := UiParts.column(8)
	panel.add_child(column)
	var picture := MapPicture.new()
	picture.covers = true
	picture.custom_minimum_size.y = 150.0
	column.add_child(picture)
	_load_picture(picture, info)
	column.add_child(UiParts.label(info.name, "HeadLabel"))
	if info.topic != "":
		column.add_child(UiParts.paragraph(info.topic))
	column.add_child(UiParts.paragraph("%s, %s" % [
		StreetPage.describe_count(info.online),
		tr("FIND_MEMBER" if info.is_member else "FIND_OPEN" if info.entry == "open" else "FIND_ASK")], "MutedLabel"))
	if info.is_member or info.entry == "open":
		column.add_child(UiParts.button(
			"OFFICE_WALK_IN", preload("res://assets/ui/door.png"), enter_requested.emit.bind(info.id), "AccentButton"))
	elif info.is_waiting:
		var row := UiParts.row(8)
		row.add_child(UiParts.paragraph(tr("KNOCKED")))
		row.add_child(UiParts.button("CANCEL", null, func() -> void:
			await Offices.stop_asking(info.id)
			_search()))
		column.add_child(row)
	elif _writing == info.id:
		column.add_child(_create_question(info))
	else:
		column.add_child(UiParts.button("OFFICE_ASK", preload("res://assets/voice/hand.png"), func() -> void:
			_writing = info.id
			_show(_shown)))
	return panel


func _create_question(info: OfficeInfo) -> Control:
	var column := UiParts.column(8)
	var status := UiParts.paragraph("")
	status.add_theme_color_override("font_color", Color("ff9a94"))
	status.hide()
	var knock := UiParts.button("OFFICE_KNOCK", null, func() -> void: pass, "AccentButton")
	var field := UiParts.field("ASK_WHO", "", _NOTE_MAX_LENGTH, func() -> void: knock.pressed.emit())
	var note: LineEdit = field.get_child(-1)
	knock.pressed.connect(func() -> void:
		knock.disabled = true
		var answer := await Offices.ask(info.id, note.text)
		if not is_instance_valid(knock):
			return
		knock.disabled = false
		if answer.has("code"):
			status.text = tr(Session.error_key(answer["code"]))
			status.show()
		else:
			_writing = 0
			_search())
	column.add_child(field)
	column.add_child(knock)
	column.add_child(status)
	note.ready.connect(note.grab_focus)
	return column


func _load_picture(picture: MapPicture, info: OfficeInfo) -> void:
	var data := await Offices.map_of(info.id, info.layout_version)
	if is_instance_valid(picture):
		picture.show_map(data)


func _arrange_later() -> void:
	_arrange.call_deferred()


func _arrange() -> void:
	if not is_inside_tree():
		return
	var room := UiParts.room_for(self)
	var count := maxi(1, int((room + 14.0) / (_CARD_WIDTH + 14.0)))
	for card: Control in _flow.get_children():
		card.custom_minimum_size.x = minf(floorf((room - 14.0 * (count - 1)) / count), 460.0)
