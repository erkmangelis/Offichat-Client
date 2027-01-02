class_name QuickView
extends Control
## The quick interface: text channels, rooms and our own voice on the left, the shared screen and the conversation in
## the middle, and the people on the right, under a window into the running game. A click on a room walks us there.
## The panels of the game's own interface move into the slots here, so that both interfaces can do the same.
##
## The office itself is drawn behind this. Nothing covers it at hole(), except while a screen needs the place.

signal game_requested

const _LEFT_WIDTH := 272.0
const _RIGHT_WIDTH := 336.0
const _HOLE_HEIGHT := 250.0
const _EDGE := 12.0
const _TABS_HEIGHT := 48.0
const _NARROW_HOLE := 0.34
const _CHECK_SECONDS := 0.2
const _TILE := Vector2(150, 60)
const _CAMERA_TILE := Vector2(190, 130)
const _DOCKED_HEIGHT := 172.0
const _ICON_LOCK := preload("res://assets/ui/lock.png")
## Only in the list while somebody is there.
const _HIDDEN_ROOMS: Array[String] = ["outside", "entrance", "stage"]
const _NEARBY := "nearby"

var chat: ChatPanel
var guide: Guide

var connection_slot := Control.new()
var chat_slot := MarginContainer.new()
var voice_slot := Control.new()
var people_slot := MarginContainer.new()
## What may be in front of a shared screen, so that the picture leaves room for it.
var in_front: Array[Control] = []
var dock := VoiceDock.new()
var phone_dock := VoiceDock.new(true)

## Which conversation is open: "nearby", "#" and a text channel, or "@" and the id of a person.
## Which office this is, and what we may do about it.
var office := OfficeButton.new()
var desk_button := DeskButton.new()
var pet_button := PetButton.new()
## For what is about the desk that we are at. On phones it is in front of the panels.
var desk_slot := MarginContainer.new()
var _open := ""
var _unread: Dictionary[String, int] = {}
var _whispers: Array[int] = []
var _tab := 0
var _shows_plan := false
var _wait := 0.0
var _rooms_shown := ""
var _tiles_shown := ""
var _tiles_by_id: Dictionary[int, Control] = {}
var _activities: Dictionary[int, Label] = {}

var _left := Panel.new()
var _middle := Panel.new()
var _right := Panel.new()
var _right_rows: VBoxContainer
var _frame := Panel.new()
var _tabs := HBoxContainer.new()
var _channels := VBoxContainer.new()
var _rooms := VBoxContainer.new()
var _plan := FloorPlan.new()
var _plan_switch := Button.new()
var _title := Label.new()
var _subtitle := Label.new()
var _go_back := Button.new()
var _tiles := HFlowContainer.new()
var _to_game := Button.new()
var _stage_place := VBoxContainer.new()
var _stage := ScreenStage.new()
var _share := ShareDialog.new()
var _docked := PanelContainer.new()
var _docked_picture := ColorRect.new()
var _docked_title := UiParts.label("")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	resized.connect(_arrange)
	visibility_changed.connect(_refresh)
	Office.entered.connect(_on_entered)
	Office.rebuilt.connect(_on_entered)
	Office.chat_received.connect(_on_chat_received)
	Office.person_left.connect(_refresh_channels.unbind(1))
	Office.person_joined.connect(_refresh_channels.unbind(1))
	Voice.changed.connect(_refresh)
	Voice.screens_changed.connect(_refresh)
	Voice.speaking_changed.connect(_refresh_activities)
	_on_entered()
	_arrange()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or not visible or Office.me == null:
		return
	_wait = _CHECK_SECONDS
	_plan.target = guide.target
	_refresh_rooms()
	_refresh_header()
	_refresh_tiles()
	_refresh_stage()


## The part of the window where the game is seen.
func hole() -> Rect2:
	if _is_narrow():
		return Rect2(_EDGE, _EDGE, size.x - _EDGE * 2.0, roundf(size.y * _NARROW_HOLE))
	return Rect2(size.x - _RIGHT_WIDTH + _EDGE, _EDGE, _RIGHT_WIDTH - _EDGE * 2.0, _HOLE_HEIGHT)


## Where the camera pictures go, by person id: x, y, width and height in parts of the window.
func camera_places() -> Dictionary:
	var places := {}
	if not _middle.visible or not _tiles.visible:
		return places
	var whole := get_viewport_rect().size
	for id in Voice.cameras:
		if _tiles_by_id.has(id):
			places[str(id)] = UiParts.in_parts(_tiles_by_id[id].get_global_rect(), whole)
	return places


## Where the picture of a screen goes, and what is in front of it. See Voice.place_screens().
func screen_places() -> Dictionary:
	var places := {"watched": null, "own": null, "holes": []}
	var person := _stage.shown_person()
	var at: Control = _docked_picture if _docked.visible else _stage
	if person == null or not _stage.has_picture() or not at.is_visible_in_tree():
		return places
	var whole := get_viewport_rect().size
	var area := _docked_picture.get_global_rect() if _docked.visible else _stage.picture_rect()
	places["own" if person == Office.me else "watched"] = UiParts.in_parts(area, whole)
	places["holes"] = UiParts.holes_in(area, in_front + ([_share] as Array[Control]), get_viewport())
	return places


func open_whisper(person: Person) -> void:
	if not _whispers.has(person.id):
		_whispers.append(person.id)
	_show_conversation("@%d" % person.id)
	_show_tab(0)
	chat.focus_input()


## Shows the conversation again after the chat panel showed something else.
func show_again() -> void:
	_show_conversation(_open if _open != "" else "#")


func _on_entered() -> void:
	# After a reconnect everyone is a new object.
	_rooms_shown = ""
	_tiles_shown = ""
	if visible:
		show_again()


func _on_chat_received(message: ChatMessage) -> void:
	var key := _NEARBY
	if message.scope == ChatMessage.OFFICE:
		key = "#" if Office.text_channels.is_empty() else "#" + message.channel
	elif message.scope == ChatMessage.WHISPER:
		var other := message.to if message.from == Office.me.id else message.from
		if not _whispers.has(other):
			_whispers.append(other)
		key = "@%d" % other
	if key != _open or not visible or not _middle.visible:
		_unread[key] = _unread.get(key, 0) + 1
	_refresh_channels()


func _choose_room(zone: OfficeMap.Zone) -> void:
	guide.go_to_zone(zone)
	# As in other apps, a click on a room is enough to talk there. The microphone starts off.
	if zone.is_private:
		Voice.join()
	_show_conversation(_NEARBY)
	_show_tab(0)
	_wait = 0.0


func _show_conversation(key: String) -> void:
	if key.begins_with("@") and not Office.people.has(int(key.substr(1))):
		key = "#"
	_open = key
	_unread.erase(key)
	if key == _NEARBY:
		chat.show_only(ChatMessage.NEARBY)
	elif key.begins_with("@"):
		chat.show_only(ChatMessage.WHISPER, "", Office.people[int(key.substr(1))])
	else:
		chat.show_only(ChatMessage.OFFICE, key.substr(1))
	_wait = 0.0
	_refresh_channels()


func _show_tab(index: int) -> void:
	_tab = index
	if index == 0:
		_unread.erase(_open)
		_refresh_channels()
	_arrange()


func _refresh() -> void:
	if not is_node_ready() or not visible:
		return
	_wait = 0.0
	_to_game.text = tr("VIEW_TO_GAME")
	_refresh_channels()
	_arrange()


func _refresh_channels() -> void:
	if Office.me == null or not visible:
		return
	UiParts.clear(_channels)
	for i in maxi(Office.text_channels.size(), 1):
		# The first channel has no name in messages.
		var channel := "" if i == 0 else Office.text_channels[i]
		_add_conversation("#" + channel, ChatPanel.channel_title(channel), null)
	_add_conversation(_NEARBY, tr("SCOPE_NEARBY"), null)
	for id in _whispers:
		if Office.people.has(id):
			_add_conversation("@%d" % id, Office.people[id].display_name, Office.people[id])


func _add_conversation(key: String, text: String, person: Person) -> void:
	var button := _create_row(text, key == _open)
	button.pressed.connect(func() -> void:
		_show_conversation(key)
		_show_tab(0), CONNECT_DEFERRED)
	if person != null:
		button.text = "      " + text
		var face := Face.new(22.0)
		face.person = person
		face.position = Vector2(8, 6)
		button.add_child(face)
	var unread: int = _unread.get(key, 0)
	if unread > 0:
		_add_at_end(button, UiParts.whole_label(str(mini(unread, 99)), "BadgeLabel"))
	_channels.add_child(button)


func _add_at_end(button: Button, label: Label) -> void:
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	label.grow_vertical = Control.GROW_DIRECTION_BOTH
	label.offset_right = -8.0
	button.add_child(label)


func _refresh_rooms() -> void:
	_plan.visible = _shows_plan
	_rooms.visible = not _shows_plan
	_plan_switch.text = tr("PLAN_SHOW_LIST" if _shows_plan else "PLAN_SHOW")
	var in_rooms: Dictionary[String, Array] = {}
	var signature := TranslationServer.get_locale() + str(Talk.locked) + (guide.target.id if guide.target != null else "")
	for person: Person in Office.people.values():
		var zone := Office.map.area_at(person.position)
		if zone != null:
			in_rooms.get_or_add(zone.id, []).append(person)
			signature += "|%d %s %s %s %s" % [
				person.id, zone.id, person.display_name, person.voice, person.sharing]
	if signature == _rooms_shown:
		return
	_rooms_shown = signature

	UiParts.clear(_rooms)
	var mine := Office.map.area_at(Office.me.position)
	for zone in Office.map.zones:
		var people: Array = in_rooms.get(zone.id, [])
		if _HIDDEN_ROOMS.has(zone.id) and people.is_empty():
			continue
		var text := zone.title()
		if zone == guide.target:
			text += "  ·  " + tr("ROOM_ON_THE_WAY")
		var button := _create_row(text, zone == mine)
		if not people.is_empty():
			_add_at_end(button, UiParts.whole_label(str(people.size()), "MutedLabel"))
		if Talk.locked.has(zone.id):
			button.icon = _ICON_LOCK
		button.tooltip_text = tr("ROOM_GO_LOCKED" if Talk.is_closed(zone.id) else "ROOM_GO")
		button.pressed.connect(_choose_room.bind(zone), CONNECT_DEFERRED)
		_rooms.add_child(button)
		for person: Person in people:
			_rooms.add_child(_create_person(person))


func _create_person(person: Person) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var gap := Control.new()
	gap.custom_minimum_size.x = 14.0
	row.add_child(gap)
	var face := Face.new(22.0)
	face.person = person
	row.add_child(face)
	var text := UiParts.label(tr("ROSTER_YOU") % person.display_name if person == Office.me else person.display_name)
	text.theme_type_variation = "MutedLabel"
	row.add_child(text)
	if person.sharing:
		row.add_child(_create_live_badge(person))
	if Avatar.VOICE_ICONS.has(person.voice) and person.voice != "live":
		row.add_child(UiParts.picture(Avatar.VOICE_ICONS[person.voice]))
	return row


## Shows that this person shares their screen. A click starts or stops watching it.
func _create_live_badge(person: Person) -> Control:
	var badge := UiParts.live_badge()
	if person == Office.me:
		return badge
	badge.mouse_filter = Control.MOUSE_FILTER_STOP
	badge.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	badge.tooltip_text = "DO_WATCH"
	badge.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_INHERIT
	badge.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			_show_conversation(_NEARBY)
			if Voice.watching != person.id:
				Voice.toggle_watch(person))
	return badge


func _refresh_header() -> void:
	var zone := Office.map.area_at(Office.me.position)
	var place := zone.title() if zone != null else ""
	if _open == _NEARBY:
		_title.text = guide.target.title() if guide.target != null else place
		if guide.target != null:
			_subtitle.text = tr("ROOM_WAITING" if Talk.is_waiting else "ROOM_WALKING")
		elif Office.map.private_room_at(Office.me.position) != null:
			_subtitle.text = tr("PRIVATE_ROOM") + (" · " + tr("ROOM_LOCKED") if Talk.locked.has(zone.id) else "")
		else:
			_subtitle.text = tr("NEARBY_HINT")
	elif _open.begins_with("@"):
		var person: Person = Office.people.get(int(_open.substr(1)))
		_title.text = person.display_name if person != null else ""
		_subtitle.text = tr("WHISPER_HINT")
	else:
		_title.text = ChatPanel.channel_title(_open.substr(1))
		_subtitle.text = tr("CHANNEL_HINT")
	_go_back.visible = Office.map.private_room_at(Office.me.position) != null
	_subtitle.visible = not _is_narrow()
	chat.set_hint(tr("CHAT_TO") % _title.text)


## The people in our room, like in a video call. Elsewhere only those with a camera.
func _refresh_tiles() -> void:
	var people: Array[Person] = []
	if _open == _NEARBY and guide.target != null:
		for person: Person in Office.people.values():
			if person != Office.me and Office.map.zone_at(person.position) == guide.target:
				people.append(person)
	else:
		people.append(Office.me)
		people.append_array(Office.listeners())
		if _open != _NEARBY:
			people = people.filter(func(person: Person) -> bool: return Voice.cameras.has(person.id))
	var signature := TranslationServer.get_locale()
	for person in people:
		signature += "%d %s %s %s %s|" % [
			person.id, person.display_name, person.voice, person.hand_up, Voice.cameras.has(person.id)]
	if signature != _tiles_shown:
		_tiles_shown = signature
		UiParts.clear(_tiles)
		_tiles_by_id.clear()
		_activities.clear()
		for person in people:
			var tile := _create_tile(person)
			_tiles_by_id[person.id] = tile
			_tiles.add_child(tile)
	_refresh_activities()


func _create_tile(person: Person) -> Control:
	var tile := PanelContainer.new()
	tile.custom_minimum_size = _CAMERA_TILE if Voice.cameras.has(person.id) else _TILE
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := UiParts.row(10)
	var face := Face.new(40.0)
	face.person = person
	row.add_child(face)
	var texts := UiParts.column(-3)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_child(UiParts.label(tr("TILE_YOU") if person == Office.me else person.display_name))
	var activity := UiParts.label("", "MutedLabel")
	texts.add_child(activity)
	_activities[person.id] = activity
	row.add_child(texts)
	if person.hand_up:
		row.add_child(UiParts.picture(preload("res://assets/voice/hand.png")))
	if Avatar.VOICE_ICONS.has(person.voice) and person.voice != "live":
		row.add_child(UiParts.picture(Avatar.VOICE_ICONS[person.voice]))
	tile.add_child(row)
	return tile


## What each person in the tiles does right now, and a green frame for those who talk.
func _refresh_activities() -> void:
	for id in _tiles_by_id:
		var person: Person = Office.people.get(id)
		if person == null:
			continue
		var is_talking := Voice.speaking.has(id)
		_tiles_by_id[id].theme_type_variation = "TalkingPanel" if is_talking else "TilePanel"
		var activity := UiParts.describe_activity(person)
		if activity == "":
			activity = tr("DOES_TALK" if is_talking else "DOES_NOTHING" if person.voice == "off" else "DOES_LISTEN")
		_activities[id].text = activity


## The screen is above the conversation of the room. While we read another one it waits below the game.
func _refresh_stage() -> void:
	_stage.refresh()
	var is_here := _open == _NEARBY or _is_narrow()
	if not is_here:
		_stage.is_big = false
	var person := _stage.shown_person()
	_stage_place.visible = is_here and _stage.visible
	_docked.visible = not is_here and person != null and person != Office.me and _stage.has_picture()
	_docked_title.text = ScreenStage.title_of(person)
	_tiles.visible = not _tiles_by_id.is_empty() and not _stage.is_big
	chat_slot.visible = not _stage.is_big
	_arrange()


func _is_narrow() -> bool:
	return size.x < size.y


## On phones the picture needs the place of the game.
func _shows_game() -> bool:
	return not _stage.is_big and not (_is_narrow() and _tab == 0 and _stage.shown_person() != null)


func _arrange() -> void:
	var narrow := _is_narrow()
	var shows_game := _shows_game()
	_tabs.visible = narrow
	_left.visible = not narrow or _tab == 1
	_middle.visible = not narrow or _tab == 0
	_right.visible = (not narrow or _tab == 2) and not _stage.is_big
	_frame.visible = shows_game
	_to_game.visible = shows_game
	phone_dock.get_parent().visible = narrow and Voice.is_available()
	var gap := hole()
	_frame.position = gap.position - Vector2.ONE * _EDGE
	_frame.size = gap.size + Vector2.ONE * _EDGE * 2.0
	var place: Control = self if narrow else _right_rows
	if desk_slot.get_parent() != place:
		desk_slot.reparent(place, false)
		if not narrow:
			_right_rows.move_child(desk_slot, _docked.get_index() + 1)
	if narrow:
		var top := _frame.size.y if shows_game else 0.0
		_tabs.position = Vector2(0, top)
		_tabs.size = Vector2(size.x, _TABS_HEIGHT)
		for panel: Control in [_left, _middle, _right]:
			panel.position = Vector2(0, top + _TABS_HEIGHT)
			panel.size = Vector2(size.x, size.y - panel.position.y)
		desk_slot.reset_size()
		desk_slot.position = Vector2(roundf((size.x - desk_slot.size.x) / 2.0), top + _TABS_HEIGHT + 8.0)
		for i in _tabs.get_child_count():
			(_tabs.get_child(i) as Button).set_pressed_no_signal(i == _tab)
	else:
		_left.position = Vector2.ZERO
		_left.size = Vector2(_LEFT_WIDTH, size.y)
		_middle.position = Vector2(_LEFT_WIDTH, 0)
		_middle.size = Vector2(size.x - _LEFT_WIDTH - (0.0 if _stage.is_big else _RIGHT_WIDTH), size.y)
		_right.position = Vector2(size.x - _RIGHT_WIDTH, _frame.size.y)
		_right.size = Vector2(_RIGHT_WIDTH, size.y - _frame.size.y)
	_to_game.position = gap.end - _to_game.size - Vector2(8, 8)
	_stage.fit(size.y)
	_stage_place.size_flags_vertical = _stage.size_flags_vertical


func _build() -> void:
	_frame.theme_type_variation = "HoleFrame"
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left.theme_type_variation = "SidePanel"
	_middle.theme_type_variation = "MiddlePanel"
	_right.theme_type_variation = "SidePanel"
	for part: Control in [_left, _middle, _right, _frame, _tabs, _to_game]:
		add_child(part)
	_to_game.focus_mode = Control.FOCUS_NONE
	_to_game.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_to_game.pressed.connect(game_requested.emit)
	_to_game.resized.connect(_arrange)

	var names: Array[String] = ["TAB_CHAT", "TAB_ROOMS", "TAB_PEOPLE"]
	_tabs.add_theme_constant_override("separation", 0)
	for i in names.size():
		var tab := Button.new()
		tab.text = names[i]
		tab.toggle_mode = true
		tab.focus_mode = Control.FOCUS_NONE
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.theme_type_variation = "TabButton"
		tab.pressed.connect(_show_tab.bind(i))
		_tabs.add_child(tab)

	_build_left()
	_build_middle()
	var right := _add_column(_right, 12)
	right.add_child(_docked)
	_right_rows = right
	desk_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(desk_slot)
	_build_docked()
	people_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(people_slot)
	add_child(_share)
	for each: VoiceDock in [dock, phone_dock]:
		each.share_requested.connect(_share.open)
	_stage.size_toggled.connect(func() -> void:
		_stage.is_big = not _stage.is_big
		_refresh_stage())


func _build_docked() -> void:
	_docked.theme_type_variation = "StagePanel"
	_docked.hide()
	var column := UiParts.column(0)
	_docked.add_child(column)
	_docked_picture.color = Color("0b0d13")
	_docked_picture.custom_minimum_size.y = _DOCKED_HEIGHT
	column.add_child(_docked_picture)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	var row := UiParts.row()
	row.add_child(UiParts.live_badge())
	row.add_child(_docked_title)
	row.add_child(UiParts.button("SCREEN_BACK_TO", null, _show_conversation.bind(_NEARBY)))
	margin.add_child(row)
	column.add_child(margin)


func _build_left() -> void:
	var column := _add_column(_left, 12)
	var head := HBoxContainer.new()
	office.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(office)
	connection_slot.custom_minimum_size = Vector2(100, 40)
	connection_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	connection_slot.z_index = 5
	head.add_child(connection_slot)
	column.add_child(head)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	desk_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(desk_button)
	pet_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(pet_button)
	list.add_child(_create_heading("QUICK_CHANNELS"))
	_channels.add_theme_constant_override("separation", 2)
	list.add_child(_channels)
	var rooms_head := HBoxContainer.new()
	var heading := _create_heading("QUICK_ROOMS")
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rooms_head.add_child(heading)
	_plan_switch.flat = true
	_plan_switch.focus_mode = Control.FOCUS_NONE
	_plan_switch.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_plan_switch.add_theme_font_size_override("font_size", 13)
	_plan_switch.pressed.connect(func() -> void:
		_shows_plan = not _shows_plan
		_wait = 0.0)
	rooms_head.add_child(_plan_switch)
	list.add_child(rooms_head)
	_rooms.add_theme_constant_override("separation", 3)
	list.add_child(_rooms)
	_plan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_plan.zone_chosen.connect(_choose_room)
	list.add_child(_plan)
	# It fills the corner, without the margin of the rest.
	var whole := column.get_parent() as Control
	_left.remove_child(whole)
	var parts := UiParts.column(0)
	parts.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	whole.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parts.add_child(whole)
	parts.add_child(dock)
	_left.add_child(parts)


func _build_middle() -> void:
	var column := _add_column(_middle, 16)
	var head := HBoxContainer.new()
	head.custom_minimum_size.y = 40.0
	var titles := UiParts.row(12)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.theme_type_variation = "HeadLabel"
	_subtitle.theme_type_variation = "MutedLabel"
	for label: Label in [_title, _subtitle]:
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.size_flags_vertical = Control.SIZE_FILL
		titles.add_child(label)
	_title.clip_text = false
	_title.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_subtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	_go_back.text = "ROOM_GO_BACK"
	_go_back.icon = preload("res://assets/ui/seat.png")
	_go_back.focus_mode = Control.FOCUS_NONE
	_go_back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_go_back.pressed.connect(func() -> void: guide.go_back())
	head.add_child(_go_back)
	var sound := SoundButton.new()
	sound.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(sound)
	column.add_child(head)
	_stage_place.add_child(_stage)
	column.add_child(_stage_place)
	_tiles.add_theme_constant_override("h_separation", 10)
	_tiles.add_theme_constant_override("v_separation", 10)
	column.add_child(_tiles)
	chat_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(chat_slot)
	var phone := MarginContainer.new()
	phone.add_child(phone_dock)
	column.add_child(phone)
	voice_slot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	voice_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_middle.add_child(voice_slot)


func _add_column(panel: Control, margin: int, holder := MarginContainer.new()) -> VBoxContainer:
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		holder.add_theme_constant_override("margin_" + side, margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	holder.add_child(column)
	panel.add_child(holder)
	return column


func _create_row(text: String, is_chosen: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.theme_type_variation = "ListButton"
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.toggle_mode = is_chosen
	button.set_pressed_no_signal(is_chosen)
	button.clip_text = true
	return button


func _create_heading(key: String) -> Label:
	var label := Label.new()
	label.text = key
	label.theme_type_variation = "HeadingLabel"
	return label
