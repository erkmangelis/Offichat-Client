class_name ReachView
extends Node2D
## Shows on the floor how far our voice goes, for a moment after we chose it.

const _SECONDS := 2.5
const _COLOR := Color("7fc4ff")

var _left := 0.0
var _reach := "nearby"


func _ready() -> void:
	# On the floor, under the people.
	z_index = -1
	Office.entered.connect(func() -> void: _reach = "nearby")
	Office.person_changed.connect(_on_person_changed)


func _process(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	visible = _left > 0.0 and Office.me != null
	modulate.a = minf(_left, 1.0)
	queue_redraw()


func _draw() -> void:
	if Office.me == null or _left <= 0.0:
		return
	var tile_size := Office.map.tile_size
	var room := Office.map.private_room_at(Office.me.position)
	if room == null and _reach == "room":
		room = Office.map.area_at(Office.me.position)
	if room != null and _reach not in ["whisper", "channel"]:
		var area := Rect2(room.tiles.position * tile_size, room.tiles.size * tile_size)
		draw_rect(area, Color(_COLOR, 0.15))
		draw_rect(area, _COLOR, false, 1.0)
		return
	var radius := Talk.radius_of(_reach)
	if radius > 0.0:
		draw_circle(Office.me.position, radius, Color(_COLOR, 0.15))
		draw_arc(Office.me.position, radius, 0.0, TAU, 96, _COLOR, 1.0)


func _on_person_changed(person: Person) -> void:
	if person == Office.me and person.reach != _reach:
		_reach = person.reach
		_left = _SECONDS
