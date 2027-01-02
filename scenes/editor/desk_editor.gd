class_name DeskEditor
extends ColorRect
## Decorates our own desk. Everyone sees it once we are done. The looks that we keep are ours in every office, and a
## click puts one on the desk at once.

signal closed

const PRESETS := 3
const PRESET_NAME_MAX_LENGTH := 16
const _TABS: Array[String] = ["things", "top", "screen", "chair"]
const _SIDE_WIDTH := 580.0
const _ERROR_COLOR := Color("ff9a94")

var office: int
## What the desk looks like now.
var start: DeskLook

## What it would look like.
var draft: DeskLook
## For each slot a "name" and a "look", or null. Not known until the server has answered.
var presets: Array = [null, null, null]
var _are_known := false
var _tab := "things"
var _place := 0
var _picture := DeskPicture.new()
var _done: Button
var _parts := BoxContainer.new()
var _margin := MarginContainer.new()
var _side := UiParts.column(12)
var _slots := UiParts.row(10)
var _status := UiParts.row(10)
var _status_text := UiParts.paragraph("")
var _undo: Button
var _tabs := HFlowContainer.new()
var _choices_title := UiParts.paragraph("", "HeadLabel")
var _choices_about := UiParts.paragraph("", "MutedLabel")
var _choices := HFlowContainer.new()
## A slot and what was in it.
var _before := []


func _ready() -> void:
	color = Color("1b202e")
	theme = GameTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	draft = start.copy() if start != null else DeskLook.new()
	_place = maxi(draft.things.find(""), 0)
	_build()
	resized.connect(_arrange)
	_arrange()
	_refresh()
	_load()


func _load() -> void:
	var answer := await Session.request(HTTPClient.METHOD_GET, "/api/desk-presets")
	if not is_inside_tree():
		return
	if answer.has("code"):
		_say(tr(Session.error_key(answer["code"])), true)
		return
	read_presets(answer.get("list", []))


func read_presets(list: Array) -> void:
	presets = [null, null, null]
	for entry: Dictionary in list:
		var slot := int(entry["slot"])
		if slot >= 0 and slot < PRESETS:
			presets[slot] = {"name": entry["name"], "look": DeskLook.from_message(entry["look"])}
	_are_known = true
	_show_presets()


func _build() -> void:
	var column := UiParts.column(0)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(column)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", GameTheme.frame(GameTheme.PANEL, 0, Vector2(18, 10)))
	var head := HFlowContainer.new()
	head.add_theme_constant_override("h_separation", 10)
	head.add_theme_constant_override("v_separation", 8)
	var title := UiParts.label(tr("DECORATE_TITLE"), "BrandLabel")
	title.custom_minimum_size.x = 240.0
	head.add_child(title)
	head.add_child(UiParts.button("DECORATE_SURPRISE", preload("res://assets/ui/star.png"), func() -> void:
		draft = DeskLook.surprise()
		_refresh()))
	head.add_child(UiParts.button("CANCEL", null, cancel))
	_done = UiParts.button("DECORATE_DONE", preload("res://assets/ui/desk.png"), _on_done, "AccentButton")
	head.add_child(_done)
	bar.add_child(head)
	column.add_child(bar)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# The width stays the same while the choices change.
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	column.add_child(scroll)
	_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(_margin)
	_parts.add_theme_constant_override("separation", 24)
	_margin.add_child(_parts)
	var frame := PanelContainer.new()
	frame.theme_type_variation = "StagePanel"
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_picture.has_places = true
	_picture.place_chosen.connect(func(index: int) -> void:
		_place = index
		_tab = "things"
		_refresh())
	frame.add_child(_picture)
	_parts.add_child(frame)
	_parts.add_child(_side)

	_side.add_child(UiParts.paragraph(tr("PRESETS_TITLE"), "HeadLabel"))
	_side.add_child(UiParts.paragraph(tr("PRESETS_ABOUT"), "MutedLabel"))
	_side.add_child(_slots)
	_status.add_child(_status_text)
	_undo = UiParts.button("PRESET_UNDO", preload("res://assets/ui/undo.png"), _on_undo)
	_status.add_child(_undo)
	_status.hide()
	_side.add_child(_status)
	for flow: HFlowContainer in [_tabs, _choices]:
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 8)
	_side.add_child(_tabs)
	_side.add_child(_choices_title)
	_side.add_child(_choices_about)
	_side.add_child(_choices)


func _arrange() -> void:
	var is_narrow := size.x < 900.0
	_parts.vertical = is_narrow
	var margin := 14 if is_narrow else 24
	for side: String in ["left", "right", "top", "bottom"]:
		_margin.add_theme_constant_override("margin_" + side, margin)
	_side.custom_minimum_size.x = 0.0 if is_narrow else minf(_SIDE_WIDTH, size.x * 0.5)
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_narrow else Control.SIZE_FILL
	# On a phone the choices should still be in sight.
	_picture.custom_minimum_size.y = minf(size.x * 0.8, size.y * 0.32) if is_narrow else minf(size.y - 130.0, 640.0)


func _refresh() -> void:
	_picture.look = draft
	_picture.chosen = _place if _tab == "things" else -1
	_show_presets()
	UiParts.clear(_tabs)
	for id in _TABS:
		_tabs.add_child(UiParts.button("DECORATE_TAB_" + id.to_upper(), null, func() -> void:
			_tab = id
			_refresh(), "PrimaryButton" if id == _tab else ""))
	_choices_title.visible = _tab == "things"
	_choices_about.visible = _tab == "things"
	_choices_title.text = tr("DESK_PLACE_%d" % _place)
	_choices_about.text = tr("DECORATE_THINGS_ABOUT")
	UiParts.clear(_choices)
	match _tab:
		"things":
			for thing in DeskLook.THINGS:
				var picture := TextureRect.new()
				picture.texture = DeskArt.icon(thing)
				picture.custom_minimum_size = Vector2(56, 56)
				picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				_add_choice(picture, "THING_" + thing.to_snake_case().to_upper(), draft.things[_place] == thing,
					func() -> void: draft.things[_place] = "" if draft.things[_place] == thing else thing)
		"top":
			_add_looks("top", DeskLook.TOPS)
		"screen":
			_add_looks("screen", DeskLook.SCREENS)
		"chair":
			_add_looks("chair", DeskLook.CHAIRS)


func _add_looks(property: String, names: Array[String]) -> void:
	for name_ in names:
		var look := draft.copy()
		look.set(property, name_)
		var picture := DeskPicture.new(look)
		picture.custom_minimum_size = Vector2(124, 106)
		_add_choice(picture, "DESK_%s_%s" % [property.to_upper(), name_.to_upper()], draft.get(property) == name_,
			func() -> void: draft.set(property, name_))


func _add_choice(picture: Control, title: String, is_on: bool, choose: Callable) -> void:
	var column := UiParts.column(4)
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(picture)
	var text := UiParts.whole_label(tr(title))
	text.add_theme_font_size_override("font_size", 14)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_FILL
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.custom_minimum_size.x = 76.0
	column.add_child(text)
	var card := PickCard.new(column, GameTheme.SLOT, Vector2(5, 6))
	card.is_on = is_on
	card.picked.connect(func() -> void:
		choose.call()
		_refresh())
	_choices.add_child(card)


func _show_presets() -> void:
	UiParts.clear(_slots)
	for slot in PRESETS:
		var preset: Variant = presets[slot]
		var card := _create_preset(slot, preset) if preset != null else _create_empty(slot)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_slots.add_child(card)


func _create_empty(slot: int) -> Control:
	var column := UiParts.column(6)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.custom_minimum_size.y = 176.0
	column.add_child(UiParts.picture(preload("res://assets/ui/plus.png")))
	var text := UiParts.paragraph(tr("PRESET_SAVE"))
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(text)
	var card := PickCard.new(column, GameTheme.PANEL, Vector2(6, 6))
	card.modulate.a = 1.0 if _are_known else 0.5
	card.picked.connect(func() -> void:
		if _are_known:
			_keep(slot, tr("PRESET_NAME") % (slot + 1), draft.copy()))
	return card


func _create_preset(slot: int, preset: Dictionary) -> Control:
	var column := UiParts.column(4)
	var picture := DeskPicture.new(preset["look"])
	picture.custom_minimum_size.y = 110.0
	var card := PickCard.new(picture, GameTheme.PANEL, Vector2(3, 3))
	card.is_on = draft.equals(preset["look"])
	card.tooltip_text = tr("PRESET_APPLY") % preset["name"]
	card.picked.connect(func() -> void:
		draft = (preset["look"] as DeskLook).copy()
		_refresh())
	column.add_child(card)
	var title := LineEdit.new()
	title.text = preset["name"]
	title.max_length = PRESET_NAME_MAX_LENGTH
	title.tooltip_text = "PRESET_RENAME"
	title.custom_minimum_size.x = 60.0
	title.text_submitted.connect(title.release_focus.unbind(1))
	title.focus_exited.connect(func() -> void:
		var text := title.text.strip_edges()
		if text != "" and text != preset["name"] and presets[slot] == preset:
			_keep(slot, text, preset["look"]))
	column.add_child(title)
	var row := UiParts.row(6)
	for action: Array in [
			["save", "PRESET_REPLACE", _replace.bind(slot)], ["bin", "PRESET_REMOVE", _remove.bind(slot)]]:
		var button := UiParts.button("", load("res://assets/ui/%s.png" % action[0]), action[2], "SlotButton")
		button.tooltip_text = action[1]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
	column.add_child(row)
	return column


func _replace(slot: int) -> void:
	var old: Dictionary = presets[slot]
	if draft.equals(old["look"]):
		_say(tr("PRESET_SAME") % old["name"])
	elif await _keep(slot, old["name"], draft.copy()):
		_say(tr("PRESET_REPLACED") % old["name"], false, [slot, old])


func _remove(slot: int) -> void:
	var old: Dictionary = presets[slot]
	presets[slot] = null
	_show_presets()
	var answer := await Session.request(HTTPClient.METHOD_DELETE, "/api/desk-presets/%d" % slot)
	if not is_inside_tree():
		return
	if answer.has("code"):
		presets[slot] = old
		_say(tr(Session.error_key(answer["code"])), true)
		_show_presets()
	else:
		_say(tr("PRESET_REMOVED") % old["name"], false, [slot, old])


## Returns whether the server has it.
func _keep(slot: int, title: String, look: DeskLook) -> bool:
	var old: Variant = presets[slot]
	presets[slot] = {"name": title, "look": look}
	_say("")
	_show_presets()
	var answer := await Session.request(
		HTTPClient.METHOD_PUT, "/api/desk-presets/%d" % slot, {"name": title, "look": look.to_message()})
	if not is_inside_tree():
		return false
	if answer.has("code"):
		presets[slot] = old
		_say(tr(Session.error_key(answer["code"])), true)
		_show_presets()
		return false
	return true


func _on_undo() -> void:
	var slot: int = _before[0]
	var old: Dictionary = _before[1]
	_keep(slot, old["name"], old["look"])


## "before" is what an undo brings back.
func _say(text: String, is_error := false, before := []) -> void:
	_before = before
	_status.visible = text != ""
	_undo.visible = not before.is_empty()
	_status_text.text = text
	_status_text.add_theme_color_override("font_color", _ERROR_COLOR if is_error else Color("9fe0b4"))


func cancel() -> void:
	if start != null and draft.equals(start):
		closed.emit()
		return
	var dialog := CenterDialog.confirm(
		tr("DECORATE_CANCEL_TITLE"), tr("DECORATE_CANCEL_ABOUT"), "DECORATE_CANCEL_YES", closed.emit)
	dialog.z_index = 20
	add_child(dialog)


func _on_done() -> void:
	_done.disabled = true
	var answer := await Offices.change(office, HTTPClient.METHOD_PUT, "/desks/mine", draft.to_message())
	if not is_inside_tree():
		return
	_done.disabled = false
	if answer.has("code"):
		_say(tr(Session.error_key(answer["code"])), true)
	else:
		closed.emit()
