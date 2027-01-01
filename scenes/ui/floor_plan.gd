class_name FloorPlan
extends Control
## The office from above, small: every room with the people in it. A click on a room goes there.

signal zone_chosen(zone: OfficeMap.Zone)

const _FLOOR := Color("2d3549")
const _ROOM := Color("39425a")
const _PRIVATE := Color("3f4a6c")
const _OURS := Color("4a5f96")
const _WALL := Color("171b27")
const _HOVER := Color(1, 1, 1, 0.12)
const _ACCENT := Color("f2c063")
const _TEXT := Color("dfe5f2")
const _HIDDEN: Array[String] = ["outside", "entrance"]
## Taller than it really is, so that there is room for the names and the people.
const _STRETCH := 1.5
const _EVERY_SECONDS := 0.1

## Where we are going, or null.
var target: OfficeMap.Zone

var _hovered: OfficeMap.Zone
var _wait := 0.0


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_exited.connect(func() -> void: _hovered = null)


func _process(delta: float) -> void:
	_wait -= delta
	if Office.map == null or _wait > 0.0 or not is_visible_in_tree():
		return
	_wait = _EVERY_SECONDS
	custom_minimum_size.y = ceilf(Office.map.size.y * _tile().y)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_hovered = _zone_under((event as InputEventMouse).position)
		tooltip_text = _hovered.title() if _hovered != null else ""
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and _hovered != null:
		zone_chosen.emit(_hovered)


func _draw() -> void:
	if Office.map == null or Office.me == null:
		return
	var tile := _tile()
	var mine := Office.map.zone_at(Office.me.position)
	draw_rect(Rect2(Vector2.ZERO, Vector2(Office.map.size) * tile), _WALL)
	for y in Office.map.size.y:
		for x in Office.map.size.x:
			if not Office.map.rows[y][x] in [OfficeMap.WALL, OfficeMap.VOID]:
				draw_rect(Rect2(Vector2(x, y) * tile, tile + Vector2(0.5, 0.5)), _FLOOR)
	# Where zones overlap the first one counts, so it is drawn last.
	for i in range(Office.map.zones.size() - 1, -1, -1):
		var zone := Office.map.zones[i]
		if _HIDDEN.has(zone.id):
			continue
		var area := Rect2(Vector2(zone.tiles.position) * tile, Vector2(zone.tiles.size) * tile)
		draw_rect(area, _OURS if zone == mine else _PRIVATE if zone.is_private else _ROOM)
		if zone == _hovered:
			draw_rect(area, _HOVER)
		if zone == target:
			draw_rect(area.grow(-1), _ACCENT, false, 2.0)
	for zone in Office.map.zones:
		if not _HIDDEN.has(zone.id) and zone.stage_of == "":
			_write_name(zone, tile)
	for person: Person in Office.people.values():
		var place := person.position / Office.map.tile_size * tile
		if person == Office.me:
			draw_circle(place, tile.x * 0.95, _ACCENT)
		elif Voice.speaking.has(person.id):
			draw_circle(place, tile.x * 0.95, Avatar.SPEAKING_COLOR)
		draw_circle(place, tile.x * 0.65, Look.SHIRT_COLORS[person.look.shirt])


func _write_name(zone: OfficeMap.Zone, tile: Vector2) -> void:
	var text := zone.title() + (" · " + tr("ROOM_LOCKED") if Talk.locked.has(zone.id) else "")
	var width := zone.tiles.size.x * tile.x - 4.0
	draw_multiline_string(
		get_theme_font("font", "Label"), Vector2(zone.tiles.position) * tile + Vector2(2, 11), text,
		HORIZONTAL_ALIGNMENT_CENTER, width, 10, 3, _TEXT)


func _zone_under(place: Vector2) -> OfficeMap.Zone:
	if Office.map == null:
		return null
	var zone := Office.map.zone_at(place / _tile() * Office.map.tile_size)
	return zone if zone != null and not _HIDDEN.has(zone.id) else null


func _tile() -> Vector2:
	return Vector2(1.0, _STRETCH) * size.x / Office.map.size.x
