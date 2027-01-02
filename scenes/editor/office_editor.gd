class_name OfficeEditor
extends ColorRect
## Changes what an office looks like: walls, floors, furniture and rooms. Nobody sees anything of it until it is saved.

signal closed
signal saved

const _SIDE_WIDTH := 330.0
const _TOOLS: Array = [["select", "move"], ["wall", "wall"], ["floor", "floor"], ["erase", "bin"], ["room", "rooms"]]
const _FLOORS: Array = [
	[".", "FLOOR_WOOD", "floor_wood"], [",", "FLOOR_CARPET", "floor_carpet"],
	[":", "FLOOR_TILES", "floor_kitchen"], [";", "FLOOR_LOUNGE", "floor_lounge"]]
const _GOODS: Dictionary[String, Array] = {
	"WORK": ["desk", "chair", "bookshelf", "whiteboard", "meetingTable", "roundTable"],
	"REST": ["sofa", "armchair", "coffeeTable", "rug", "stage", "plant", "lamp"],
	"KITCHEN": ["counter", "coffeeMachine", "fridge", "waterCooler"],
	"GAMES": ["ticTacToeTable", "connectFourTable", "pongTable", "drawingBoard", "arcade", "tagFlag"],
}
const _NUDGES: Dictionary[int, Vector2i] = {
	KEY_LEFT: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT, KEY_UP: Vector2i.UP, KEY_DOWN: Vector2i.DOWN}
const _ERROR_COLOR := Color("ff9a94")

var office: int

var _canvas := EditorCanvas.new()
var _version := 0
var _category := "WORK"
var _title := UiParts.label("", "BrandLabel")
var _undo: Button
var _save: Button
var _parts := BoxContainer.new()
var _side := PanelContainer.new()
var _side_rows := UiParts.column(10)
var _tools := HFlowContainer.new()
var _floors := HFlowContainer.new()
var _categories := HFlowContainer.new()
var _goods := HFlowContainer.new()
var _goods_scroll := ScrollContainer.new()
var _room := UiParts.column(8)
var _room_name: LineEdit
var _room_private := CheckBox.new()
var _room_shown := {}
var _hint := UiParts.paragraph("")
var _turn: Button
var _remove: Button
var _show_rooms: Button
## What went wrong with the last click, until the next one.
var _trouble := ""


func _ready() -> void:
	color = Color("1b202e")
	theme = GameTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	resized.connect(_arrange)
	_canvas.picked.connect(_refresh)
	_arrange()
	_choose_tool("select")
	_load()


func _load() -> void:
	_save.disabled = true
	_title.text = tr("EDIT_LOADING")
	var answer := await Offices.load_layout(office)
	if not is_inside_tree():
		return
	if answer.has("code"):
		_trouble = tr(Session.error_key(answer["code"]))
		_refresh()
		return
	edit(answer)


## Takes the answer of Offices.load_layout().
func edit(layout: Dictionary) -> void:
	_version = int(layout["layoutVersion"])
	_title.text = tr("EDIT_TITLE") % layout["name"]
	_trouble = ""
	_canvas.edit(LayoutDraft.new(layout["map"]))
	_canvas.forget_choice()
	_show_goods()


func _build() -> void:
	var column := UiParts.column(0)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(column)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", GameTheme.frame(GameTheme.PANEL, 0, Vector2(18, 10)))
	var head := UiParts.row(10)
	head.add_child(_title)
	_undo = UiParts.button("", preload("res://assets/ui/undo.png"), _on_undo)
	_undo.tooltip_text = "EDIT_UNDO"
	head.add_child(_undo)
	head.add_child(UiParts.button("CANCEL", null, cancel))
	_save = UiParts.button("EDIT_SAVE", preload("res://assets/ui/door.png"), _on_save, "AccentButton")
	head.add_child(_save)
	bar.add_child(head)
	column.add_child(bar)

	_parts.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_parts.add_theme_constant_override("separation", 0)
	column.add_child(_parts)
	_side.add_theme_stylebox_override("panel", GameTheme.frame(GameTheme.PANEL, 0, Vector2(14, 12)))
	_side.add_child(_side_rows)
	_parts.add_child(_side)
	for flow: HFlowContainer in [_tools, _floors, _categories, _goods]:
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
	for tool: Array in _TOOLS:
		_tools.add_child(UiParts.button(
			"TOOL_" + str(tool[0]).to_upper(), load("res://assets/ui/%s.png" % tool[1]), _choose_tool.bind(tool[0])))
	_side_rows.add_child(_tools)
	for kind: Array in _FLOORS:
		var inside := UiParts.column(4)
		var picture := TextureRect.new()
		picture.texture = load("res://assets/room/%s.png" % kind[2])
		picture.stretch_mode = TextureRect.STRETCH_TILE
		picture.custom_minimum_size = Vector2(62, 34)
		picture.clip_contents = true
		inside.add_child(picture)
		inside.add_child(UiParts.whole_label(tr(kind[1]), "MutedLabel"))
		var card := PickCard.new(inside, GameTheme.PANEL, Vector2(5, 5))
		card.picked.connect(func() -> void:
			_canvas.floor_kind = kind[0]
			_refresh())
		card.set_meta("kind", kind[0])
		_floors.add_child(card)
	_side_rows.add_child(_floors)
	_build_room()
	for category in _GOODS:
		_categories.add_child(UiParts.button("GOODS_" + category, null, func() -> void:
			_category = category
			_show_goods()
			_refresh()))
	_side_rows.add_child(_categories)
	_goods_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_goods_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_goods.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_goods_scroll.add_child(_goods)
	_side_rows.add_child(_goods_scroll)

	var right := UiParts.column(0)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_canvas)
	var foot := PanelContainer.new()
	foot.add_theme_stylebox_override("panel", GameTheme.frame(GameTheme.PANEL, 0, Vector2(14, 8)))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	_hint.custom_minimum_size = Vector2(240, 40)
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_hint)
	_turn = UiParts.button("EDIT_TURN", preload("res://assets/ui/turn.png"), _on_turn)
	row.add_child(_turn)
	_remove = UiParts.button("EDIT_REMOVE", preload("res://assets/ui/bin.png"), _on_remove, "DangerButton")
	row.add_child(_remove)
	_show_rooms = UiParts.button("EDIT_SHOW_ROOMS", preload("res://assets/ui/rooms.png"), func() -> void:
		_canvas.shows_rooms = not _canvas.shows_rooms
		_canvas.queue_redraw()
		_refresh())
	row.add_child(_show_rooms)
	for closer: bool in [true, false]:
		row.add_child(UiParts.button(
			"", preload("res://assets/ui/bigger.png") if closer else preload("res://assets/ui/smaller.png"),
			_canvas.zoom_step.bind(closer)))
		(row.get_child(-1) as Button).tooltip_text = "EDIT_CLOSER" if closer else "EDIT_FARTHER"
	foot.add_child(row)
	right.add_child(foot)
	_parts.add_child(right)


func _build_room() -> void:
	var field := UiParts.field("EDIT_ROOM_NAME", "", LayoutDraft.ZONE_NAME_MAX_LENGTH, _on_renamed)
	_room_name = field.get_child(-1)
	_room_name.focus_exited.connect(_on_renamed)
	_room.add_child(field)
	_room_private.text = "EDIT_ROOM_PRIVATE"
	_room_private.focus_mode = Control.FOCUS_NONE
	_room_private.toggled.connect(func(on: bool) -> void:
		if not _canvas.room.is_empty() and not _canvas.draft.set_private(_canvas.room, on):
			_trouble = tr("EDIT_ROOM_OVERLAPS")
			_refresh())
	_room.add_child(_room_private)
	_room.add_child(UiParts.paragraph(tr("EDIT_ROOM_PRIVATE_ABOUT"), "MutedLabel"))
	_side_rows.add_child(_room)


func _show_goods() -> void:
	UiParts.clear(_goods)
	if _canvas.draft == null:
		return
	for type: String in _GOODS[_category]:
		if not _canvas.draft.types.has(type):
			continue
		var inside := UiParts.column(2)
		var picture := TextureRect.new()
		picture.texture = _picture_of(type)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.custom_minimum_size = Vector2(126, 62)
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		inside.add_child(picture)
		var label := UiParts.label(tr("ITEM_" + type.to_snake_case().to_upper()), "MutedLabel")
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inside.add_child(label)
		var card := PickCard.new(inside, GameTheme.SLOT, Vector2(8, 6))
		card.set_meta("type", type)
		card.picked.connect(_choose_type.bind(type))
		_goods.add_child(card)
	_refresh()


## Without the empty border that the pictures have for shadows.
static func _picture_of(type: String) -> Texture2D:
	var all := LayoutDraft.facings_of(type)
	var whole: Texture2D = load("res://assets/furniture/%s.png" % (type if all.is_empty() else type + "_" + all[0]))
	var part := AtlasTexture.new()
	part.atlas = whole
	part.region = Rect2(24, 0, whole.get_width() - 48, whole.get_height())
	return part


func _choose_type(type: String) -> void:
	var all := LayoutDraft.facings_of(type)
	_canvas.tool = "place"
	_canvas.type = type
	_canvas.facing = "down" if all.is_empty() else all[0]
	_trouble = ""
	_refresh()


func _choose_tool(tool: String) -> void:
	_canvas.tool = tool
	_trouble = ""
	_refresh()


func _refresh() -> void:
	var tool := _canvas.tool
	for i in _TOOLS.size():
		(_tools.get_child(i) as Button).theme_type_variation = "PrimaryButton" if _TOOLS[i][0] == tool else ""
	for i in _GOODS.size():
		(_categories.get_child(i) as Button).theme_type_variation = (
			"PrimaryButton" if _GOODS.keys()[i] == _category else "")
	_show_rooms.theme_type_variation = "PrimaryButton" if _canvas.shows_rooms or tool == "room" else ""
	_floors.visible = tool == "floor"
	for card: PickCard in _floors.get_children():
		card.is_on = card.get_meta("kind") == _canvas.floor_kind
	for card: PickCard in _goods.get_children():
		card.is_on = tool == "place" and card.get_meta("type") == _canvas.type
	var room := _canvas.room
	_room.visible = tool == "room" and not room.is_empty()
	_categories.visible = not _room.visible
	_goods_scroll.visible = not _room.visible
	if _room.visible:
		_room_private.set_pressed_no_signal(room["private"])
		if not is_same(room, _room_shown):
			_room_name.text = LayoutDraft.title_of(room)
	_room_shown = room
	var item := _canvas.selected
	var turnable: String = item["type"] if not item.is_empty() else _canvas.type if tool == "place" else ""
	_turn.visible = turnable != "" and LayoutDraft.facings_of(turnable).size() > 1
	_remove.visible = not item.is_empty() or _room.visible
	_undo.disabled = _canvas.draft == null or not _canvas.draft.can_undo()
	_save.disabled = _canvas.draft == null or not _canvas.is_open
	_hint.text = _trouble
	if _trouble == "":
		_hint.text = tr("EDIT_BLOCKED") if not _canvas.is_open else tr("EDIT_HINT_" + (
			"SELECTED" if tool == "select" and not item.is_empty() else tool.to_upper()))
	_hint.add_theme_color_override(
		"font_color", _ERROR_COLOR if _trouble != "" or not _canvas.is_open else Color.WHITE)


func _arrange() -> void:
	var is_narrow := size.x < size.y
	_parts.vertical = is_narrow
	# The tools are below the picture then.
	_parts.move_child(_side, 1 if is_narrow else 0)
	_side.custom_minimum_size = Vector2(0, size.y * 0.42) if is_narrow else Vector2(_SIDE_WIDTH, 0)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not is_visible_in_tree() or _canvas.draft == null:
		return
	# Nothing behind the editor should hear of keys.
	get_viewport().set_input_as_handled()
	if not key.pressed:
		return
	var item := _canvas.selected
	if _NUDGES.has(key.keycode) and not item.is_empty():
		var to := Vector2i(item["x"], item["y"]) + _NUDGES[key.keycode]
		if _canvas.draft.fits(item["type"], to, item):
			_canvas.draft.keep()
			_canvas.draft.move(item, to)
	elif key.keycode == KEY_R:
		_on_turn()
	elif key.keycode in [KEY_DELETE, KEY_BACKSPACE]:
		_on_remove()
	elif key.keycode == KEY_Z and key.is_command_or_control_pressed():
		_on_undo()
	elif key.keycode == KEY_ESCAPE and not key.echo:
		if _canvas.tool != "select" or not item.is_empty():
			_choose_tool("select")
		else:
			cancel()


func _on_turn() -> void:
	if _canvas.tool == "place":
		_canvas.facing = LayoutDraft.next_facing(_canvas.type, _canvas.facing)
		_canvas.queue_redraw()
	if not _canvas.selected.is_empty():
		_canvas.draft.turn(_canvas.selected)
		_canvas.facing = _canvas.selected["facing"]
	_refresh()


func _on_remove() -> void:
	if _canvas.tool == "room" and not _canvas.room.is_empty():
		_canvas.draft.remove_room(_canvas.room)
	elif not _canvas.selected.is_empty():
		_canvas.draft.remove(_canvas.selected)
	_canvas.forget_choice()


func _on_undo() -> void:
	if _canvas.draft != null:
		_canvas.draft.undo()
		# What was chosen is another object now.
		_canvas.forget_choice()


func _on_renamed() -> void:
	if not _canvas.room.is_empty() and _canvas.draft != null:
		_canvas.draft.rename_room(_canvas.room, _room_name.text)


func cancel() -> void:
	if _canvas.draft == null or not _canvas.draft.can_undo():
		closed.emit()
		return
	var dialog := CenterDialog.confirm(
		tr("EDIT_CANCEL_TITLE"), tr("EDIT_CANCEL_ABOUT"), "EDIT_CANCEL_YES", closed.emit)
	dialog.z_index = 20
	add_child(dialog)


func _on_save() -> void:
	if _save.disabled:
		return
	# A name that somebody is still typing counts too.
	_on_renamed()
	_save.disabled = true
	var layout := _canvas.draft.to_layout()
	layout["layoutVersion"] = _version
	var answer := await Offices.save_layout(office, layout)
	if not is_inside_tree():
		return
	_save.disabled = false
	if not answer.has("code"):
		saved.emit()
		return
	_trouble = tr(Session.error_key(answer["code"]))
	_refresh()
	if answer["code"] == "layout_changed":
		var dialog := CenterDialog.confirm(
			tr("EDIT_CHANGED_TITLE"), tr("EDIT_CHANGED_ABOUT"), "EDIT_CHANGED_LOAD", _load)
		dialog.z_index = 20
		add_child(dialog)
