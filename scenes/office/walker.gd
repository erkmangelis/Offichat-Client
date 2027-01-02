class_name Walker
extends Node
## Moves us around: keyboard, clicks on the floor, and sitting down. Tells the server where we are.

## The person took over with the keys.
signal steered

const _SEND_SECONDS := 0.1
## In a game of tag. The server allows whoever is "it" the same, see OfficeWorld.Games.cs.
const _IT_SPEED := 1.2
## How far a chair may be from our feet, in tiles, to sit on it with a key press.
const _SEAT_REACH := 1.6

var _path := PackedVector2Array()
var _seat_at_end := false
## Where go_to() last went.
var goal := Vector2i(-1, -1)
var _send_wait := 0.0
var _last_sent := ""
## Off in the quick interface, where the keys are for writing.
var keys_on := true


func _physics_process(delta: float) -> void:
	var me := Office.me
	if me == null:
		return

	var direction := Vector2.ZERO
	if keys_on and not _is_typing() and not Games.needs_walking_keys():
		direction = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if direction != Vector2.ZERO:
		_path.clear()
		steered.emit()
		_walk(me, direction * _speed(me) * delta)
	elif not _path.is_empty():
		_follow_path(me, _speed(me) * delta)
	elif me.pose == "walk":
		me.pose = "idle"

	_send_wait -= delta
	if _send_wait <= 0.0:
		_send(me)


## Walks to a tile, and sits down if it is a seat.
func go_to(tile: Vector2i) -> void:
	goal = tile
	_path = Office.map.find_path(Office.me.position, tile)
	_seat_at_end = Office.map.seat_at(tile) != null
	if (
			_path.is_empty() and tile == Office.map.tile_at(Office.me.position) and _seat_at_end
			and not Office.is_kept_seat(tile)):
		_sit(Office.me, tile)


func is_walking() -> bool:
	return not _path.is_empty()


func stand_up() -> void:
	Office.me.pose = "idle"


## The closest free seat within reach, or null.
static func seat_near() -> Variant:
	var me := Office.me
	var closest: Variant = null
	var closest_distance := _SEAT_REACH * Office.map.tile_size
	for item in Office.map.items:
		if not item.is_seat:
			continue
		for x in item.tiles.size.x:
			var tile := item.tiles.position + Vector2i(x, 0)
			var distance := me.position.distance_to(Office.map.center_of(tile))
			if distance < closest_distance and not is_taken(tile):
				closest = tile
				closest_distance = distance
	return closest


func stop() -> void:
	_path.clear()
	if Office.me.pose != "sit":
		Office.me.pose = "idle"


## Forget what was sent, for a new connection or after the server refused a move.
func resend() -> void:
	_last_sent = ""


func _walk(me: Person, motion: Vector2) -> void:
	me.pose = "walk"
	me.facing = facing_of(motion)
	me.position = Office.map.slide(me.position, motion)


func _follow_path(me: Person, distance: float) -> void:
	var before := me.position
	var to_next := _path[0] - me.position
	if to_next.length() > distance:
		_walk(me, to_next.normalized() * distance)
		if me.position.distance_to(before) < distance * 0.2:
			stop()
		return

	if to_next != Vector2.ZERO:
		me.facing = facing_of(to_next)
	me.position = _path[0]
	_path.remove_at(0)
	if _path.is_empty():
		var tile := Office.map.tile_at(me.position)
		if _seat_at_end and not is_taken(tile):
			_sit(me, tile)
		else:
			me.pose = "idle"


func _sit(me: Person, tile: Vector2i) -> void:
	me.position = Office.map.center_of(tile)
	me.facing = Office.map.seat_at(tile).facing
	me.pose = "sit"


## Whether somebody sits there, or nobody else should.
static func is_taken(tile: Vector2i) -> bool:
	if Office.is_kept_seat(tile):
		return true
	for person: Person in Office.people.values():
		if person != Office.me and person.pose == "sit" and Office.map.tile_at(person.position) == tile:
			return true
	return false


func _send(me: Person) -> void:
	var move := {
		"x": snappedf(me.position.x, 0.01),
		"y": snappedf(me.position.y, 0.01),
		"facing": me.facing,
		"pose": me.pose,
	}
	var signature := str(move)
	if signature == _last_sent:
		return
	_last_sent = signature
	_send_wait = _SEND_SECONDS
	Net.send("move", move)


static func _speed(me: Person) -> float:
	return Office.walk_speed * (_IT_SPEED if me.is_it else 1.0)


func _is_typing() -> bool:
	return get_viewport().gui_get_focus_owner() is LineEdit


static func facing_of(motion: Vector2) -> String:
	if absf(motion.x) > absf(motion.y):
		return "right" if motion.x > 0.0 else "left"
	return "down" if motion.y > 0.0 else "up"
