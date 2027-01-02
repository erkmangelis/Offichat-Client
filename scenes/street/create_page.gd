class_name CreatePage
extends VBoxContainer
## Opening an office: its name, who may come in, and what it looks like at first.

signal created(id: int)

const _FORM_WIDTH := 400.0
const _PICTURE_HEIGHT := 420.0

var _parts := BoxContainer.new()
var _form := UiParts.column(14)
var _name: LineEdit
var _entry := EntryChoice.new()
var _submit: Button
var _status := UiParts.paragraph("")
var _picture := MapPicture.new()
var _template_title := UiParts.label("", "HeadLabel")
var _template_about := UiParts.paragraph("", "MutedLabel")
var _cards: Dictionary[String, PickCard] = {}
var _pictures: Dictionary[String, MapPicture] = {}
var _template := OfficeInfo.TEMPLATES[0]
var _maps := {}


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 14)
	add_child(UiParts.label(tr("CREATE_TITLE"), "BrandLabel"))
	_parts.add_theme_constant_override("separation", 24)
	add_child(_parts)
	var title := UiParts.field("CREATE_NAME", tr("CREATE_NAME_HINT"), OfficeInfo.NAME_MAX_LENGTH, _on_submit)
	_name = title.get_child(-1)
	_name.text_changed.connect(_refresh.unbind(1))
	_form.add_child(title)
	_form.add_child(_entry)
	_submit = UiParts.button("", preload("res://assets/ui/door.png"), _on_submit, "AccentButton")
	_submit.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_submit.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_submit.custom_minimum_size.y = 48.0
	_submit.clip_text = true
	_form.add_child(_submit)
	_status.add_theme_color_override("font_color", Color("ff9a94"))
	_form.add_child(_status)
	_parts.add_child(_form)

	var side := UiParts.column(12)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_child(_picture)
	side.add_child(_template_title)
	side.add_child(_template_about)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 10)
	row.add_theme_constant_override("v_separation", 10)
	for id in OfficeInfo.TEMPLATES:
		var column := UiParts.column(4)
		var small := MapPicture.new()
		small.covers = true
		small.custom_minimum_size = Vector2(128, 84)
		column.add_child(small)
		column.add_child(UiParts.label(tr("TEMPLATE_" + id.to_upper())))
		var card := PickCard.new(column, GameTheme.PANEL, Vector2(6, 6))
		card.picked.connect(_choose.bind(id))
		_pictures[id] = small
		_cards[id] = card
		row.add_child(card)
	side.add_child(row)
	_parts.add_child(side)
	resized.connect(_arrange)
	get_viewport().size_changed.connect(_arrange_later)
	_arrange()
	_choose(_template)
	_name.grab_focus()
	_maps = await Offices.templates()
	if not is_inside_tree():
		return
	for id in _pictures:
		_pictures[id].show_map(_maps.get(id, {}))
	_choose(_template)


func _arrange_later() -> void:
	_arrange.call_deferred()


func _arrange() -> void:
	if not is_inside_tree():
		return
	var is_narrow := UiParts.room_for(self) < _FORM_WIDTH * 1.8
	_parts.vertical = is_narrow
	# The button comes last, after the templates, where they are below each other.
	_form.custom_minimum_size.x = 0.0 if is_narrow else _FORM_WIDTH
	_picture.custom_minimum_size.y = 240.0 if is_narrow else _PICTURE_HEIGHT


func _choose(id: String) -> void:
	_template = id
	for other in _cards:
		_cards[other].is_on = other == id
	_template_title.text = tr("TEMPLATE_" + id.to_upper())
	_template_about.text = tr("TEMPLATE_%s_ABOUT" % id.to_upper()) + " " + tr("TEMPLATE_LATER")
	_picture.show_map(_maps.get(id, {}))
	_refresh()


func _refresh() -> void:
	var title := _name.text.strip_edges()
	_submit.text = tr("CREATE_OPEN") % title if title != "" else tr("CREATE_OPEN_NAMELESS")


func _on_submit() -> void:
	if _submit.disabled:
		return
	if _name.text.strip_edges() == "":
		_status.text = tr("ERROR_INVALID_OFFICE_NAME")
		_name.grab_focus()
		return
	_submit.disabled = true
	_status.text = ""
	var answer := await Offices.create(_name.text, _entry.entry, _template)
	_submit.disabled = false
	if answer.has("code"):
		_status.text = tr(Session.error_key(answer["code"]))
	else:
		created.emit(int(answer["id"]))
