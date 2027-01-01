class_name MapDialog
extends ColorRect
## The whole office and everyone in it. A click on a room, or on "Go" beside a person, makes us walk there.

signal zone_chosen(zone: OfficeMap.Zone)
signal person_chosen(person: Person)
signal more_requested(person: Person)

const _WIDTH := 1080.0
const _PEOPLE_WIDTH := 290.0
const _HIDDEN: Array[String] = ["outside", "entrance", "stage"]
const _CHECK_SECONDS := 0.3

var _panel := PanelContainer.new()
var _map := MiniMap.new()
var _rooms: Dictionary[String, Button] = {}
var _hint := Label.new()
var _parts := BoxContainer.new()
var _scroll := ScrollContainer.new()
var _people := UiParts.column(4)
var _wait := 0.0
var _shown := ""


func _ready() -> void:
	color = Color(0.05, 0.055, 0.08, 0.66)
	theme = GameTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(middle)
	middle.add_child(_panel)
	var column := UiParts.column(14)
	_panel.add_child(column)
	var head := UiParts.row(14)
	var title := Label.new()
	title.text = "MAP_TITLE"
	title.theme_type_variation = "BrandLabel"
	head.add_child(title)
	_hint.text = "MAP_HINT"
	_hint.theme_type_variation = "MutedLabel"
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.clip_text = true
	head.add_child(_hint)
	head.add_child(UiParts.button("", preload("res://assets/ui/close.png"), hide))
	column.add_child(head)
	_parts.add_theme_constant_override("separation", 16)
	column.add_child(_parts)
	_map.dot = 6.0
	_parts.add_child(_map)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_people.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_people)
	_parts.add_child(_scroll)
	get_viewport().size_changed.connect(_arrange)


func open() -> void:
	show()
	_arrange()
	_refresh()


func _process(delta: float) -> void:
	_wait -= delta
	if visible and _wait <= 0.0:
		_wait = _CHECK_SECONDS
		_refresh()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed:
		hide()


func _arrange() -> void:
	if not visible or Office.map == null:
		return
	var whole := get_viewport_rect().size
	var is_narrow := whole.x < whole.y
	_parts.vertical = is_narrow
	_hint.self_modulate.a = 0.0 if is_narrow else 1.0
	var width := minf(_WIDTH, whole.x - 40.0) - 28.0 - (0.0 if is_narrow else _PEOPLE_WIDTH + 16.0)
	width = minf(width, (whole.y - 140.0) * Office.map.size.x / Office.map.size.y)
	_map.custom_minimum_size = Vector2(width, width * Office.map.size.y / Office.map.size.x)
	_scroll.custom_minimum_size = Vector2(0.0 if is_narrow else _PEOPLE_WIDTH, 220.0 if is_narrow else 0.0)
	for button: Button in _rooms.values():
		button.queue_free()
	_rooms.clear()
	# The open office is the largest and would cover the others.
	var zones := Office.map.zones.duplicate()
	zones.reverse()
	for zone: OfficeMap.Zone in zones:
		if not _HIDDEN.has(zone.id):
			_rooms[zone.id] = _create_room(zone, _map.custom_minimum_size / Vector2(Office.map.size))


func _create_room(zone: OfficeMap.Zone, tile: Vector2) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.position = Vector2(zone.tiles.position) * tile
	button.size = Vector2(zone.tiles.size) * tile
	button.tooltip_text = "ROOM_GO"
	for state: String in ["normal", "hover", "pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(1, 1, 1, 0.0 if state == "normal" else 0.12)
		box.border_color = Color(0, 0, 0, 0.35) if state == "normal" else GameTheme.ACCENT
		box.set_border_width_all(2)
		button.add_theme_stylebox_override(state, box)
	button.pressed.connect(func() -> void:
		hide()
		zone_chosen.emit(zone))
	var plate := PanelContainer.new()
	plate.theme_type_variation = "DarkPanel"
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UiParts.row(6)
	var text := UiParts.whole_label(zone.title())
	text.add_theme_font_override("font", preload("res://assets/fonts/jersey15.ttf"))
	text.add_theme_font_size_override("font_size", 12 if _parts.vertical else 18)
	row.add_child(text)
	var live := UiParts.live_badge()
	live.name = "Live"
	live.hide()
	row.add_child(live)
	plate.add_child(row)
	button.add_child(plate)
	plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_map.add_child(button)
	# Only now the plate knows how large its text is.
	plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	button.set_meta("live", live)
	return button


func _refresh() -> void:
	if Office.me == null or not visible:
		return
	var people := Office.people.values().filter(func(person: Person) -> bool: return person != Office.me)
	people.sort_custom(func(a: Person, b: Person) -> bool:
		return a.display_name.naturalnocasecmp_to(b.display_name) < 0)
	var live := {}
	var now := TranslationServer.get_locale() + str(Office.can_call())
	for person: Person in Office.people.values():
		var zone := Office.map.area_at(person.position)
		if person.sharing and zone != null:
			live[zone.id] = true
		now += "|%d %s %s %s" % [
			person.id, person.display_name, zone.id if zone != null else "", UiParts.describe_activity(person)]
	if now == _shown:
		return
	_shown = now
	for id in _rooms:
		(_rooms[id].get_meta("live") as Control).visible = live.has(id) and not _parts.vertical
	UiParts.clear(_people)
	if people.is_empty():
		_people.add_child(UiParts.label(tr("MAP_ALONE"), "MutedLabel"))
	for person: Person in people:
		_people.add_child(_create_person(person))


func _create_person(person: Person) -> Control:
	var row := UiParts.row(6)
	var face := Face.new(34.0)
	face.person = person
	row.add_child(face)
	var texts := UiParts.column(-3)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_child(UiParts.label(person.display_name))
	var zone := Office.map.area_at(person.position)
	var activity := UiParts.describe_activity(person)
	texts.add_child(UiParts.label(
		activity if activity != "" else zone.title() if zone != null else "", "MutedLabel"))
	row.add_child(texts)
	row.add_child(UiParts.button("MAP_GO", null, func() -> void:
		hide()
		person_chosen.emit(person), "PrimaryButton"))
	if person.sharing and Voice.is_available() and Voice.watching != person.id:
		row.add_child(UiParts.button("SCREEN_WATCH_SHORT", null, func() -> void:
			hide()
			Voice.toggle_watch(person), "AccentButton"))
	elif Voice.is_available():
		var call := UiParts.button("", preload("res://assets/voice/call.png"), Office.start_call.bind(person))
		call.tooltip_text = "ROSTER_CALL"
		call.disabled = not Office.can_call() or person.in_call
		row.add_child(call)
	var more := UiParts.button("…", null, more_requested.emit.bind(person))
	more.tooltip_text = "ROSTER_HINT"
	row.add_child(more)
	return row
