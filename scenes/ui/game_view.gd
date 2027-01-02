class_name GameView
extends Control
## The interface inside the game. It is only at the edges: the map at the top, where we are and the chat at the bottom
## left, and one row of buttons. Shared screens hang on the boards in the rooms, and a click makes them large.

signal quick_requested
signal profile_requested
signal settings_requested
signal reach_requested
signal emote_chosen(emote: String)

const _EDGE := 14.0
const _MAP_WIDTH := 224.0
const _NARROW_MAP_WIDTH := 110.0
const _OFFICE_WIDTH := 250.0
const _THEATRE_TOP := 20.0
## What is above and below the picture of a large screen: its controls, and the buttons of the game.
const _THEATRE_REST := 345.0
## The webcams of a room are in a row at the top.
const _CAMERAS_HEIGHT := 130.0
const _CHECK_SECONDS := 0.2

var guide: Guide
## Where the panels around voice go.
var voice_slot := Control.new()
## The menu, the map and the choices for sharing, which are above everything else.
var dialogs := Control.new()
## What else may be in front of a shared screen.
var in_front: Array[Control] = []
## What hides the whole game while it is open.
var covers: Array[Control] = []
var corner := ChatCorner.new()
var map := MapDialog.new()
var menu := GameMenu.new()
## At the top left: which office this is.
var office := OfficeButton.new()
var desk_button := DeskButton.new()
var pet_button := PetButton.new()
var desk_slot := MarginContainer.new()

var _boards := ScreenBoards.new()
var _top := UiParts.row(10)
var _map_panel := PanelContainer.new()
var _mini_map := MiniMap.new()
var _count := UiParts.whole_label("")
var _docked := PanelContainer.new()
var _docked_picture := ColorRect.new()
var _docked_title := UiParts.label("")
var _docked_note := UiParts.column()
var _shade := ColorRect.new()
var _stage := ScreenStage.new()
var _hotbar := Hotbar.new()
var _banner := RoomBanner.new()
var _share := ShareDialog.new()
var _is_theatre := false
## Whose screen we watched a moment ago, to notice a new one.
var _watched := 0
var _wait := 0.0


func _ready() -> void:
	theme = GameTheme.get_theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_top()
	for part: Control in [_boards, _top, office, desk_button, pet_button, desk_slot, _shade, corner, voice_slot, _hotbar, _banner, _stage]:
		add_child(part)
	_shade.color = Color(0.05, 0.055, 0.08, 0.55)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.pressed:
			_open_theatre(false))
	_shade.hide()
	# What is at the bottom gets larger upwards.
	for part: Control in [corner, _hotbar]:
		part.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hotbar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_stage.is_theatre = true
	_stage.hide()
	_stage.size_toggled.connect(_open_theatre.bind(false))
	voice_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desk_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desk_button.clip_text = false
	_boards.opened.connect(func(person: Person) -> void:
		_stage.look_at_own(person == Office.me)
		_open_theatre(true))

	dialogs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_share.theme = GameTheme.get_theme()
	for dialog: Control in [map, menu, _share]:
		dialogs.add_child(dialog)
	covers.append_array([map, menu, _share] as Array[Control])

	_hotbar.share_requested.connect(_share.open)
	_hotbar.reach_requested.connect(reach_requested.emit)
	_hotbar.menu_requested.connect(menu.open)
	_hotbar.emote_chosen.connect(emote_chosen.emit)
	menu.map_requested.connect(map.open)
	menu.profile_requested.connect(profile_requested.emit)
	menu.settings_requested.connect(settings_requested.emit)
	menu.quick_requested.connect(quick_requested.emit)
	map.zone_chosen.connect(func(zone: OfficeMap.Zone) -> void: guide.go_to_zone(zone))
	map.person_chosen.connect(func(person: Person) -> void: guide.go_to_person(person))
	Voice.screens_changed.connect(_on_screens_changed)
	resized.connect(_arrange)
	_arrange()


func _exit_tree() -> void:
	# They are in front of other things, so they aren't below us.
	if dialogs.get_parent() == null:
		dialogs.queue_free()


func share() -> void:
	_share.open()


## Whether something covers the game, so that its keys should do nothing.
func is_covered() -> bool:
	return covers.any(func(cover: Control) -> bool: return cover.is_visible_in_tree())


## Closes what is open, one after the other. The menu comes when there is nothing left.
func handle_escape() -> void:
	for dialog: Control in [_share, map, menu]:
		if dialog.visible:
			dialog.hide()
			return
	if _hotbar.hide_emotes():
		return
	if _is_theatre:
		_open_theatre(false)
	elif corner.is_open():
		corner.close()
	else:
		menu.open()


## For when the other interface takes over.
func close_all() -> void:
	_is_theatre = false
	_hotbar.hide_emotes()
	for dialog: Control in [_share, map, menu]:
		dialog.hide()


## Called for every picture on the screen, after the camera has moved. Says where the pictures go, and what is in
## front of them. See Voice.place_screens().
func screen_places() -> Dictionary:
	_boards.refresh()
	_refresh_theatre()
	_refresh_docked()
	# On a board a picture is a thing in the room, and clicks are for the game.
	var places := {"watched": null, "own": null, "holes": [], "passive": not _stage.visible}
	if is_covered():
		return places
	var hud: Array[Control] = [_hotbar, corner, voice_slot, office, desk_button, pet_button, desk_slot]
	hud.append_array(in_front)
	if _banner.is_shown():
		hud.append(_banner)
	if _stage.visible:
		if _stage.has_picture():
			_place(places, _stage.shown_person(), _stage.picture_rect(), hud)
		return places
	for board in _boards.shown():
		if board.has_picture():
			var front: Array[Control] = [board.live, board.eye, _top]
			_place(places, board.person, board.picture.get_global_rect(), front + hud)
	if _docked_picture.is_visible_in_tree():
		_place(places, Office.people[Voice.watching], _docked_picture.get_global_rect(), hud)
	return places


func _place(places: Dictionary, person: Person, area: Rect2, front: Array[Control]) -> void:
	places["own" if person == Office.me else "watched"] = UiParts.in_parts(area, get_viewport_rect().size)
	var parts: Array[Control] = []
	for control in front:
		# The containers themselves are only room, what is in them is seen.
		if control is PanelContainer or control is Label:
			parts.append(control)
		else:
			for child in control.get_children():
				if child is Control:
					parts.append(child)
	places["holes"].append_array(UiParts.holes_in(area, parts, get_viewport()))


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or Office.me == null or not visible:
		return
	_wait = _CHECK_SECONDS
	_count.text = tr("MAP_COUNT") % Office.people.size()
	_arrange()


func _on_screens_changed() -> void:
	if Voice.watching != _watched and Voice.watching != 0 and visible:
		_stage.look_at_own(false)
		_open_theatre(true)
	_watched = Voice.watching


func _open_theatre(on: bool) -> void:
	_is_theatre = on
	if on:
		_hotbar.hide_emotes()
	_refresh_theatre()


func _refresh_theatre() -> void:
	var person := _stage.shown_person()
	# Ours is only shown when somebody asked for it.
	if person == null:
		_is_theatre = false
	_shade.visible = _is_theatre
	_stage.visible = _is_theatre
	if not _is_theatre:
		return
	var has_board := _boards.board_of(person) != null
	_stage.back_text = "SCREEN_TO_BOARD" if has_board or person == Office.me else "SCREEN_SMALLER"
	_stage.refresh()
	var top := _THEATRE_TOP
	if not Voice.cameras.is_empty() and Office.map.private_room_at(Office.me.position) != null:
		top += _CAMERAS_HEIGHT
	var width := minf(size.x - 32.0, maxf(size.y - _THEATRE_REST - top + _THEATRE_TOP, 120.0) * 16.0 / 9.0)
	_stage.fit_theatre(Vector2(width, width * 9.0 / 16.0))
	_stage.position = Vector2((size.x - _stage.size.x) / 2.0, top).round()


## Where no board can show what we watch, it is small under the map.
func _refresh_docked() -> void:
	var person: Person = Office.people.get(Voice.watching)
	var board := _boards.board_of(person) if person != null else null
	_docked.visible = person != null and not _is_theatre and (board == null or not board.has_picture())
	if not _docked.visible:
		return
	_docked_title.text = ScreenStage.title_of(person)
	_docked_picture.visible = Voice.screens.has(person.id) and not Voice.popped
	_docked_note.visible = not _docked_picture.visible
	var note: Label = _docked_note.get_child(0)
	note.text = tr("SCREEN_POPPED") if Voice.popped else tr("SCREEN_PAUSED") % person.display_name
	(_docked_note.get_child(1) as Control).visible = not Voice.popped
	(_docked_note.get_child(2) as Control).visible = Voice.popped


func _build_top() -> void:
	_top.alignment = BoxContainer.ALIGNMENT_END
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var to_quick := UiParts.button("VIEW_TO_QUICK", preload("res://assets/ui/bring_back.png"), quick_requested.emit)
	to_quick.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_top.add_child(to_quick)
	var column := UiParts.column(10)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_child(column)

	_map_panel.add_theme_stylebox_override("panel", GameTheme.frame(GameTheme.PANEL, 3, Vector2(3, 3)))
	_map_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_map_panel.tooltip_text = "MENU_MAP"
	_map_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_map_panel.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			map.open())
	var parts := UiParts.column(2)
	parts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parts.add_child(_mini_map)
	var foot := MarginContainer.new()
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		foot.add_theme_constant_override("margin_" + side, 8)
	var row := UiParts.row()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := Label.new()
	title.text = "MAP_SHORT"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	row.add_child(title)
	row.add_child(_count)
	foot.add_child(row)
	parts.add_child(foot)
	_map_panel.add_child(parts)
	column.add_child(_map_panel)
	_build_docked()
	column.add_child(_docked)


func _build_docked() -> void:
	_docked.theme_type_variation = "StagePanel"
	_docked.hide()
	var column := UiParts.column(0)
	_docked.add_child(column)
	_docked_picture.color = Color("0b0d13")
	column.add_child(_docked_picture)
	var note := UiParts.whole_label("")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 180.0
	_docked_note.add_child(note)
	_docked_note.add_child(UiParts.button("SCREEN_GO_BACK", null, func() -> void:
		if Office.people.has(Voice.watching):
			guide.go_to_person(Office.people[Voice.watching]), "AccentButton"))
	_docked_note.add_child(UiParts.button(
		"SCREEN_BRING_BACK", preload("res://assets/ui/bring_back.png"), Voice.pop_out, "AccentButton"))
	column.add_child(_with_margin(_docked_note))
	var row := UiParts.row(6)
	row.add_child(UiParts.live_badge())
	row.add_child(_docked_title)
	var bigger := UiParts.button("", preload("res://assets/ui/bigger.png"), _open_theatre.bind(true))
	bigger.tooltip_text = "SCREEN_BIGGER"
	row.add_child(bigger)
	var stop := UiParts.button("", preload("res://assets/ui/close.png"), Voice.watch.bind(0))
	stop.tooltip_text = "SCREEN_STOP_WATCHING"
	row.add_child(stop)
	column.add_child(_with_margin(row))


func _with_margin(content: Control) -> MarginContainer:
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	margin.add_child(content)
	# So that the margin goes away together with what is in it.
	content.visibility_changed.connect(func() -> void: margin.visible = content.visible)
	return margin


func _arrange() -> void:
	var is_narrow := size.x < size.y
	_top.reset_size()
	_top.position = Vector2(size.x - _top.size.x - _EDGE, _EDGE)
	office.custom_minimum_size.x = minf(_OFFICE_WIDTH, _top.position.x - _EDGE * 2.0)
	office.reset_size()
	office.position = Vector2(_EDGE, _EDGE)
	desk_button.size = Vector2(
		maxf(office.size.x, desk_button.get_combined_minimum_size().x), desk_button.custom_minimum_size.y)
	desk_button.position = Vector2(_EDGE, office.position.y + office.size.y + 6.0)
	pet_button.size = Vector2(office.size.x, pet_button.custom_minimum_size.y)
	pet_button.position = Vector2(
		_EDGE, (desk_button if desk_button.visible else office).get_rect().end.y + 6.0)
	desk_slot.reset_size()
	desk_slot.position = Vector2(size.x - desk_slot.size.x - _EDGE, _top.position.y + _top.size.y + 10.0)
	var width := _NARROW_MAP_WIDTH if is_narrow else _MAP_WIDTH
	if Office.map != null:
		_mini_map.custom_minimum_size = Vector2(width, roundf(width * Office.map.size.y / Office.map.size.x))
	_mini_map.dot = 2.0 if is_narrow else 3.0
	_docked_picture.custom_minimum_size = Vector2(_MAP_WIDTH, _MAP_WIDTH * 9.0 / 16.0)

	_hotbar.reset_size()
	_hotbar.position = Vector2((size.x - _hotbar.size.x) / 2.0, size.y - _hotbar.size.y - _EDGE).round()
	var above_hotbar := size.y - _hotbar.position.y + 12.0
	voice_slot.position = Vector2(0, 0)
	voice_slot.size = Vector2(size.x, size.y - above_hotbar)
	corner.reset_size()
	# The chat is beside the buttons where there is room, and otherwise above them.
	var below := _EDGE
	if corner.width_below() + _EDGE * 2.0 > _hotbar.position.x:
		below = above_hotbar if is_narrow else _hotbar.row_height() + _EDGE + 12.0
	corner.position = Vector2(_EDGE, size.y - below - corner.size.y).round()
	_banner.position = Vector2((size.x - _banner.size.x) / 2.0, _EDGE + (_top.size.y + 8.0 if is_narrow else 0.0)).round()
