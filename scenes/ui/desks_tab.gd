class_name DesksTab
extends BoxContainer
## Who has which desk, for those who may edit the office: on a map, and in a list where they give desks away, free
## them, or keep them for everyone.

## "path" and "body" for Offices.change().
signal change_requested(method: HTTPClient.Method, path: String, body: Variant)

const _SIDE_WIDTH := 350.0
const _NARROW := 720.0
const _TILE := 16.0
const _GAP := 14.0
const _BAR_WIDTH := 24.0
## How large a tile has to be for names next to each other.
const _NAMES_FROM := 18.0
const _ACCENTS: Dictionary[String, Color] = {
	"free": Color("2f6b4b"), "shared": Color("446ec8"), "owned": Color("10131c")}

var _map := MapPicture.new()
var _marks := Control.new()
var _list := UiParts.column(4)
var _map_size := Vector2i.ONE
var _desks: Array[Desk] = []
## The width that it was arranged for.
var _fitted := -_BAR_WIDTH
var _members := []
## The tile of the desk in a frame, which stays chosen when the page is made again.
var chosen := Vector2i(-1, -1)


func _init(members: Array) -> void:
	_members = members
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", int(_GAP))
	_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_map.mouse_filter = Control.MOUSE_FILTER_STOP
	_map.gui_input.connect(_on_map_input)
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_mark)
	_map.add_child(_marks)
	_map.resized.connect(_show_names)
	add_child(_map)
	add_child(_list)


func show_desks(map_data: Dictionary, desk_data: Array, hands_out: bool) -> void:
	var map := OfficeMap.from_message(map_data)
	_map_size = map.size
	_desks = Desk.list_for(map, desk_data)
	_map.show_office(map, _desks)
	UiParts.clear(_list)
	if _desks.is_empty():
		_list.add_child(UiParts.paragraph(tr("DESKS_NONE"), "MutedLabel"))
	for i in _desks.size():
		_list.add_child(_create_row(i, _desks[i]))
	_list.add_child(UiParts.paragraph(tr("DESKS_RULE"), "HeadLabel"))
	for on: bool in [false, true]:
		var card := PickCard.new(UiParts.paragraph(tr("DESKS_RULE_GIVEN" if on else "DESKS_RULE_ANYONE")))
		card.is_on = on == hands_out
		card.picked.connect(func() -> void:
			if on != hands_out:
				change_requested.emit(HTTPClient.METHOD_PUT, "/desks/rule", {"on": on}))
		_list.add_child(card)
	_fitted = -_BAR_WIDTH
	_fit()
	_show_names.call_deferred()


func _create_row(index: int, desk: Desk) -> Control:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "InsetPanel"
	var row := UiParts.row(10)
	row.custom_minimum_size.y = 40.0
	var number := UiParts.whole_label(tr("DESKS_NUMBER") % (index + 1), "MutedLabel")
	number.custom_minimum_size.x = 64.0
	number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(number)
	if desk.owner != 0:
		var face := Face.new(34.0)
		face.show_look(desk.owner_look)
		row.add_child(face)
		row.add_child(UiParts.label(desk.owner_name))
		var free := UiParts.button("DESKS_FREE_IT", null, func() -> void:
			chosen = desk.tile()
			_assign(desk, 0, false), "PlainButton")
		free.add_theme_color_override("font_color", Color("ffb3b1"))
		row.add_child(free)
	else:
		row.add_child(_create_choice(desk))
	panel.add_child(row)
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.mouse_entered.connect(_choose.bind(desk.tile()))
	return panel


func _create_choice(desk: Desk) -> OptionButton:
	var button := OptionButton.new()
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.focus_mode = Control.FOCUS_NONE
	button.fit_to_longest_item = false
	button.clip_text = true
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_item(tr("DESKS_IS_FREE"))
	button.add_item(tr("DESKS_FOR_EVERYONE"))
	button.select(1 if desk.is_shared else 0)
	var without := _members.filter(func(member: Dictionary) -> bool:
		return _desks.all(func(other: Desk) -> bool: return other.owner != int(member["person"]["id"])))
	for member: Dictionary in without:
		button.add_item(member["person"]["displayName"])
	button.item_selected.connect(func(index: int) -> void:
		chosen = desk.tile()
		_assign(desk, int(without[index - 2]["person"]["id"]) if index > 1 else 0, index == 1))
	return button


func _assign(desk: Desk, owner_id: int, is_shared: bool) -> void:
	change_requested.emit(HTTPClient.METHOD_PUT, desk.path(), {
		"owner": owner_id if owner_id != 0 else null, "shared": is_shared})


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_fit()


func _fit() -> void:
	# A scroll bar that comes and goes must not change the height, or it would do that for ever.
	if absf(size.x - _fitted) < _BAR_WIDTH:
		return
	_fitted = size.x
	var is_narrow := size.x < _NARROW
	vertical = is_narrow
	_list.custom_minimum_size.x = 0.0 if is_narrow else _SIDE_WIDTH
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_narrow else Control.SIZE_FILL
	var width := size.x if is_narrow else size.x - _SIDE_WIDTH - _GAP
	_map.custom_minimum_size.y = roundf(maxf(width, 0.0) * (_map_size.y + 2.0) / _map_size.x)


## The names are as large as all other text, so they aren't part of the map. Where it is small there are numbers.
func _show_names() -> void:
	UiParts.clear(_marks)
	var tile := _map.size.x / _map_size.x
	for i in _desks.size():
		var desk := _desks[i]
		var text := (
			desk.owner_name if desk.owner != 0 else tr("DESKS_FOR_EVERYONE") if desk.is_shared else tr("DESKS_IS_FREE"))
		var tag := UiParts.whole_label(text if tile >= _NAMES_FROM else str(i + 1))
		var box := StyleBoxFlat.new()
		box.bg_color = Color(_ACCENTS["owned" if desk.owner != 0 else "shared" if desk.is_shared else "free"], 0.9)
		box.content_margin_left = 3.0
		box.content_margin_right = 3.0
		tag.add_theme_stylebox_override("normal", box)
		tag.add_theme_font_size_override("font_size", 12)
		_marks.add_child(tag)
		var tiles := desk.item.tiles
		var at := _map.place_of(Vector2(tiles.get_center().x, tiles.end.y) * _TILE)
		if tag.get_minimum_size().x > tile * 3.9:
			tag.clip_text = true
			tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			tag.custom_minimum_size.x = tile * 3.9
		tag.reset_size()
		tag.position = Vector2(at.x - tag.size.x / 2.0, at.y).round()
	_marks.queue_redraw()


func _draw_mark() -> void:
	for desk in _desks:
		if desk.tile() == chosen:
			var from := _map.place_of(Vector2(desk.item.tiles.position) * _TILE - Vector2(3, 14))
			var to := _map.place_of(Vector2(desk.item.tiles.end) * _TILE + Vector2(3, 2))
			_marks.draw_rect(Rect2(from, to - from), GameTheme.ACCENT, false, 3.0)


func _choose(tile: Vector2i) -> void:
	chosen = tile
	_marks.queue_redraw()


func _on_map_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	for desk in _desks:
		var from := _map.place_of(Vector2(desk.item.tiles.position) * _TILE - Vector2(0, 14))
		var to := _map.place_of(Vector2(desk.item.tiles.end) * _TILE + Vector2(0, 16))
		if Rect2(from, to - from).has_point(click.position):
			_choose(desk.tile())
