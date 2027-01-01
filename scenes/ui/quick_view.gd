class_name QuickView
extends Control
## The quick interface: text channels and rooms on the left, the conversation in the middle, and the people on the
## right, under a window into the running game. A click on a room walks us there. The panels of the game's own
## interface move into the slots here, so that both interfaces can do the same.
##
## The office itself is drawn behind this. Nothing covers it at hole().

signal game_requested

const _LEFT_WIDTH := 272.0
const _RIGHT_WIDTH := 336.0
const _HOLE_HEIGHT := 250.0
const _EDGE := 12.0
const _TABS_HEIGHT := 48.0
const _NARROW_HOLE := 0.34
const _VOICE_HEIGHT := 60.0
const _CHECK_SECONDS := 0.2
const _TILE := Vector2(150, 112)
const _MORE_TILES_THAN := 4
const _SMALL_TILE := Vector2(112, 84)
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
var emote_slot := MarginContainer.new()

## Which conversation is open: "nearby", "#" and a text channel, or "@" and the id of a person.
var _open := ""
var _unread: Dictionary[String, int] = {}
var _whispers: Array[int] = []
var _tab := 0
var _shows_plan := false
var _wait := 0.0
var _rooms_shown := ""
var _tiles_shown := ""
var _tiles_by_id: Dictionary[int, Control] = {}

var _left := Panel.new()
var _middle := Panel.new()
var _right := Panel.new()
var _frame := Panel.new()
var _tabs := HBoxContainer.new()
var _middle_margin := MarginContainer.new()
var _channels := VBoxContainer.new()
var _rooms := VBoxContainer.new()
var _plan := FloorPlan.new()
var _plan_switch := Button.new()
var _title := Label.new()
var _subtitle := Label.new()
var _go_back := Button.new()
var _tiles := HFlowContainer.new()
var _to_game := Button.new()
var _state := Label.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	resized.connect(_arrange)
	visibility_changed.connect(_refresh)
	Office.entered.connect(_on_entered)
	Office.chat_received.connect(_on_chat_received)
	Office.person_left.connect(_refresh_channels.unbind(1))
	Office.person_joined.connect(_refresh_channels.unbind(1))
	Voice.changed.connect(_refresh)
	Voice.screens_changed.connect(_refresh)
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


## The part of the window where the game is seen.
func hole() -> Rect2:
	if _is_narrow():
		return Rect2(_EDGE, _EDGE, size.x - _EDGE * 2.0, roundf(size.y * _NARROW_HOLE))
	return Rect2(size.x - _RIGHT_WIDTH + _EDGE, _EDGE, _RIGHT_WIDTH - _EDGE * 2.0, _HOLE_HEIGHT)


## Where the camera pictures go, by person id: x, y, width and height in parts of the window.
func camera_places() -> Dictionary:
	var places := {}
	if not _middle.visible:
		return places
	var whole := get_viewport_rect().size
	for id in Voice.cameras:
		if _tiles_by_id.has(id):
			var area := _tiles_by_id[id].get_global_rect()
			var at := (area.position / whole).snappedf(0.001)
			var extent := (area.size / whole).snappedf(0.001)
			places[str(id)] = [at.x, at.y, extent.x, extent.y]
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
	_clear(_channels)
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
		var badge := Label.new()
		badge.theme_type_variation = "BadgeLabel"
		badge.text = str(mini(unread, 99))
		badge.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		badge.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		badge.grow_vertical = Control.GROW_DIRECTION_BOTH
		badge.offset_right = -8.0
		button.add_child(badge)
	_channels.add_child(button)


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
			signature += "|%d %s %s" % [person.id, zone.id, person.display_name]
	if signature == _rooms_shown:
		return
	_rooms_shown = signature

	_clear(_rooms)
	var mine := Office.map.area_at(Office.me.position)
	for zone in Office.map.zones:
		var people: Array = in_rooms.get(zone.id, [])
		if _HIDDEN_ROOMS.has(zone.id) and people.is_empty():
			continue
		var text := zone.title()
		if not people.is_empty():
			text += "  ·  %d" % people.size()
		if zone == guide.target:
			text += "  ·  " + tr("ROOM_ON_THE_WAY")
		var button := _create_row(text, zone == mine)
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
	var text := _create_label(tr("ROSTER_YOU") % person.display_name if person == Office.me else person.display_name)
	text.theme_type_variation = "MutedLabel"
	row.add_child(text)
	if person.sharing:
		row.add_child(_create_screen_button(person))
	return row


## Shows that this person shares their screen. A click starts or stops watching it.
func _create_screen_button(person: Person) -> Control:
	var button := Button.new()
	button.icon = preload("res://assets/voice/screen.png")
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for color: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_disabled_color"]:
		button.add_theme_color_override(color, Avatar.SPEAKING_COLOR)
	button.disabled = person == Office.me
	button.tooltip_text = "SCREEN_LEAVE" if Voice.watching == person.id else "DO_WATCH"
	button.pressed.connect(Voice.toggle_watch.bind(person), CONNECT_DEFERRED)
	return button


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
	_state.visible = Voice.is_available()
	_state.text = tr("STATE_IN_VOICE") % place if Voice.connected else tr("STATE_NOT_IN_VOICE")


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
	var signature := ""
	for person in people:
		signature += "%d %s %s %s %s %s|" % [
			person.id, person.display_name, person.voice, person.hand_up, person.sharing, Voice.watching == person.id]
	if signature == _tiles_shown:
		return
	_tiles_shown = signature
	_clear(_tiles)
	_tiles_by_id.clear()
	_tiles.visible = not people.is_empty()
	for person in people:
		var tile := _create_tile(person, _SMALL_TILE if people.size() > _MORE_TILES_THAN else _TILE)
		_tiles_by_id[person.id] = tile
		_tiles.add_child(tile)


func _create_tile(person: Person, extent: Vector2) -> Control:
	var tile := PanelContainer.new()
	tile.theme_type_variation = "TilePanel"
	tile.custom_minimum_size = extent
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(Face.new(extent.y * 0.55))
	(column.get_child(0) as Face).person = person
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var text := _create_label(person.display_name)
	text.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	text.clip_text = false
	text.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	text.text = person.display_name.left(14)
	text.add_theme_font_size_override("font_size", 13)
	row.add_child(text)
	for icon: Texture2D in [
			Avatar.VOICE_ICONS.get(person.voice), preload("res://assets/voice/hand.png") if person.hand_up else null]:
		if icon != null:
			var picture := TextureRect.new()
			picture.texture = icon
			picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			row.add_child(picture)
	if person.sharing:
		row.add_child(_create_screen_button(person))
	column.add_child(row)
	tile.add_child(column)
	return tile


func _is_narrow() -> bool:
	return size.x < size.y


func _arrange() -> void:
	var narrow := _is_narrow()
	_tabs.visible = narrow
	_left.visible = not narrow or _tab == 1
	_middle.visible = not narrow or _tab == 0
	_right.visible = not narrow or _tab == 2
	var gap := hole()
	_frame.position = gap.position - Vector2.ONE * _EDGE
	_frame.size = gap.size + Vector2.ONE * _EDGE * 2.0
	if narrow:
		_tabs.position = Vector2(0, _frame.size.y)
		_tabs.size = Vector2(size.x, _TABS_HEIGHT)
		for panel: Control in [_left, _middle, _right]:
			panel.position = Vector2(0, _frame.size.y + _TABS_HEIGHT)
			panel.size = Vector2(size.x, size.y - panel.position.y)
		for i in _tabs.get_child_count():
			(_tabs.get_child(i) as Button).set_pressed_no_signal(i == _tab)
	else:
		_left.position = Vector2.ZERO
		_left.size = Vector2(_LEFT_WIDTH, size.y)
		_middle.position = Vector2(_LEFT_WIDTH, 0)
		_middle.size = Vector2(size.x - _LEFT_WIDTH - _RIGHT_WIDTH, size.y)
		_right.position = Vector2(size.x - _RIGHT_WIDTH, _frame.size.y)
		_right.size = Vector2(_RIGHT_WIDTH, size.y - _frame.size.y)
	_to_game.position = gap.end - _to_game.size - Vector2(8, 8)
	_middle_margin.add_theme_constant_override("margin_bottom", int(_VOICE_HEIGHT) if Voice.is_available() else 4)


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
	people_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(people_slot)
	right.add_child(emote_slot)


func _build_left() -> void:
	var column := _add_column(_left, 12)
	var head := HBoxContainer.new()
	var brand := _create_label("Offichat")
	brand.theme_type_variation = "BrandLabel"
	head.add_child(brand)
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
	_state.theme_type_variation = "MutedLabel"
	_state.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_state.clip_text = true
	_state.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(_state)


func _build_middle() -> void:
	var column := _add_column(_middle, 16, _middle_margin)
	var head := HBoxContainer.new()
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 0)
	_title.theme_type_variation = "HeadLabel"
	_subtitle.theme_type_variation = "MutedLabel"
	for label: Label in [_title, _subtitle]:
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		titles.add_child(label)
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
	_tiles.alignment = FlowContainer.ALIGNMENT_CENTER
	_tiles.add_theme_constant_override("h_separation", 10)
	_tiles.add_theme_constant_override("v_separation", 10)
	column.add_child(_tiles)
	chat_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(chat_slot)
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


func _create_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _clear(rows: Node) -> void:
	for row in rows.get_children():
		rows.remove_child(row)
		row.queue_free()
