class_name StreetPage
extends VBoxContainer
## Our offices side by side, each with its door, and a free plot for the next one.

signal enter_requested(id: int)
signal manage_requested(id: int)
signal create_requested

const _CARD_WIDTH := 430.0
const _FRONT_HEIGHT := 360.0
const _NARROW_FRONT_HEIGHT := 250.0


class Card:
	extends PanelContainer
	var info: OfficeInfo
	var front: OfficeFront
	var place := UiParts.column(8)
	var about := UiParts.label("", "MutedLabel")
	var title := UiParts.label("", "HeadLabel")
	var gear: Button
	var waiting := UiParts.whole_label("", "LiveLabel")
	var version := 0


var _cards: Dictionary[int, Card] = {}
var _flow := HFlowContainer.new()
var _asked := UiParts.column(6)
var _plot: PanelContainer
var _plot_about := UiParts.label("", "MutedLabel")
var _plot_button: Button
## The office that our character stands in front of.
var _mine := 0


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(UiParts.label(tr("STREET_TITLE"), "BrandLabel"))
	add_child(UiParts.paragraph(tr("STREET_ABOUT"), "MutedLabel"))
	add_child(_asked)
	_flow.add_theme_constant_override("h_separation", 14)
	_flow.add_theme_constant_override("v_separation", 14)
	_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_flow)
	_plot = _create_plot()
	_flow.add_child(_plot)
	Offices.street_changed.connect(_refresh)
	resized.connect(_arrange)
	get_viewport().size_changed.connect(_arrange_later)
	_refresh()


func front_of(id: int) -> OfficeFront:
	return _cards[id].front if _cards.has(id) else null


func _create_plot() -> PanelContainer:
	var panel := PanelContainer.new()
	var column := UiParts.column(8)
	var front := OfficeFront.new()
	front.pressed.connect(create_requested.emit)
	column.add_child(front)
	var row := UiParts.row(10)
	var texts := UiParts.column(-2)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_child(UiParts.label(tr("PLOT_TITLE"), "HeadLabel"))
	texts.add_child(_plot_about)
	row.add_child(texts)
	_plot_button = UiParts.button("PLOT_OPEN", preload("res://assets/ui/plus.png"), create_requested.emit)
	row.add_child(_plot_button)
	column.add_child(row)
	panel.add_child(column)
	panel.set_meta("front", front)
	return panel


func _refresh() -> void:
	var here := {}
	for info in Offices.street:
		here[info.id] = true
		if not _cards.has(info.id):
			_cards[info.id] = _create_card(info)
			_flow.add_child(_cards[info.id])
		_show(_cards[info.id], info)
	for id: int in _cards.keys():
		if not here.has(id):
			_cards[id].queue_free()
			_cards.erase(id)
	for i in Offices.street.size():
		_flow.move_child(_cards[Offices.street[i].id], i)
	_flow.move_child(_plot, -1)
	_plot.visible = Offices.is_loaded
	_plot_button.disabled = Offices.may_open <= 0
	_plot_about.text = tr("PLOT_MORE") % Offices.may_open if Offices.may_open > 0 else tr("PLOT_NONE")
	UiParts.clear(_asked)
	for request in Offices.asked:
		_asked.add_child(UiParts.paragraph(
			tr("ASKED_DECLINED" if request.is_declined else "ASKED_WAITING") % request.name))
	_stand()
	_arrange()


func _create_card(info: OfficeInfo) -> Card:
	var card := Card.new()
	var column := UiParts.column(8)
	card.add_child(column)
	column.add_child(card.place)
	var row := UiParts.row(10)
	var texts := UiParts.column(-2)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_child(card.title)
	texts.add_child(card.about)
	row.add_child(texts)
	card.waiting.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(card.waiting)
	card.gear = UiParts.button("", preload("res://assets/voice/settings.png"), manage_requested.emit.bind(info.id))
	card.gear.tooltip_text = "OFFICE_MANAGE"
	row.add_child(card.gear)
	row.add_child(UiParts.button(
		"OFFICE_GO_IN", preload("res://assets/ui/door.png"), enter_requested.emit.bind(info.id), "AccentButton"))
	column.add_child(row)
	return card


func _show(card: Card, info: OfficeInfo) -> void:
	var has_changed := card.info == null or card.info.name != info.name or card.info.layout_version != info.layout_version
	card.info = info
	card.title.text = info.name
	card.about.text = "%s · %s" % [info.role.title(), describe_count(info.online)]
	card.gear.visible = info.may_manage() or info.role.may("editOffice") or info.role.kind != "owner"
	card.waiting.visible = info.waiting > 0
	card.waiting.text = tr("OFFICE_WAITING") % info.waiting
	if has_changed:
		_build_front(card)
	elif card.front != null:
		card.front.show_people(info.people)


func _build_front(card: Card) -> void:
	var info := card.info
	var data := await Offices.map_of(info.id, info.layout_version)
	# Something else may have happened in the meantime.
	if not is_instance_valid(card) or card.is_queued_for_deletion() or card.info.id != info.id:
		return
	if card.front != null and card.front.is_walking():
		return
	UiParts.clear(card.place)
	var front := OfficeFront.new()
	front.map = OfficeMap.from_message(data) if not data.is_empty() else null
	front.door_sign = info.name
	front.tooltip_text = tr("OFFICE_WALK_INTO") % info.name
	front.pressed.connect(enter_requested.emit.bind(info.id))
	card.front = front
	card.place.add_child(front)
	front.show_people(card.info.people)
	_stand()
	_arrange()


## Our character waits in front of the office where we were last, or the first one.
func _stand() -> void:
	if Offices.street.is_empty():
		return
	if not _cards.has(_mine):
		_mine = Offices.street[0].id
	for id in _cards:
		if _cards[id].front != null:
			_cards[id].front.show_me(Offices.me_look if id == _mine else null, Offices.me_name)


func _arrange_later() -> void:
	_arrange.call_deferred()


func _arrange() -> void:
	if not is_inside_tree():
		return
	var room := UiParts.room_for(self)
	var is_narrow := room < _CARD_WIDTH * 1.5
	var count := maxi(1, int((room + 14.0) / (_CARD_WIDTH + 14.0)))
	var width := room if is_narrow else floorf((room - 14.0 * (count - 1)) / count)
	width = minf(width, 560.0)
	var height := _NARROW_FRONT_HEIGHT if is_narrow else _FRONT_HEIGHT
	_plot.custom_minimum_size.x = width
	(_plot.get_meta("front") as Control).custom_minimum_size.y = height
	for card: Card in _cards.values():
		card.custom_minimum_size.x = width
		card.place.custom_minimum_size.y = height
		if card.front != null:
			card.front.custom_minimum_size.y = height


static func describe_count(count: int) -> String:
	if count == 0:
		return TranslationServer.translate("INSIDE_NOBODY")
	return TranslationServer.translate("INSIDE_ONE") if count == 1 else TranslationServer.translate("INSIDE_MANY") % count
