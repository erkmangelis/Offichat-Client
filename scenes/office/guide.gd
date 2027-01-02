class_name Guide
extends Node
## Walks us to what we clicked in the quick interface: into a room and onto a free seat, or next to a person. On a
## locked door it knocks and waits. Any other way of walking ends it.

signal changed

const _PERSONAL_SPACE := 1.5

var walker: Walker
## The room that we are on the way to, or null.
var target: OfficeMap.Zone

var _tile := Vector2i.ZERO
var _has_knocked := false
## Where we were before we went into a private room.
var _desk: Variant = null


func _ready() -> void:
	Office.entered.connect(cancel)
	Office.rebuilt.connect(cancel)


func _process(_delta: float) -> void:
	if target == null or Office.me == null or walker.is_walking() or Talk.is_waiting:
		return
	if Talk.is_closed(target.id):
		if _has_knocked or Talk.room_ahead() != target:
			cancel()
		else:
			_has_knocked = true
			Talk.knock_on_room(target)
			changed.emit()
		return
	if _has_knocked:
		_has_knocked = false
		_walk_in()
		return
	var is_there := Office.map.tile_at(Office.me.position) == _tile
	if is_there and Office.map.seat_at(_tile) != null and Office.me.pose != "sit":
		# Somebody was faster.
		_walk_in()
	else:
		cancel()


func go_to_zone(zone: OfficeMap.Zone) -> void:
	var here := Office.map.zone_at(Office.me.position)
	if here == zone and Office.me.pose == "sit":
		return
	if zone.is_private and (here == null or not here.is_private):
		_desk = Office.map.tile_at(Office.me.position)
	target = zone
	_has_knocked = false
	if Talk.is_closed(zone.id):
		_tile = _find_doorstep(zone)
		walker.go_to(_tile)
	else:
		_walk_in()
	changed.emit()


## Out of a private room, to where we were before or to a free desk.
func go_back() -> void:
	var tile: Variant = _desk
	_desk = null
	# It can also be outside, when we chose the room while we were still coming in.
	if (
			tile == null or Walker.is_taken(tile) or not Office.map.is_floor(tile)
			or Office.map.find_path(Office.me.position, tile).is_empty()):
		for zone in Office.map.zones:
			if zone.id == "openOffice":
				go_to_zone(zone)
		return
	cancel()
	walker.go_to(tile)


## Onto the chair of a desk, or next to it.
func go_to_desk(desk: Desk) -> void:
	cancel()
	for seat in Office.map.seats_at(desk.item):
		if not Walker.is_taken(seat.tiles.position):
			walker.go_to(seat.tiles.position)
			return
	var around := desk.item.tiles.grow(1)
	var best: Variant = null
	for y in range(around.position.y, around.end.y):
		for x in range(around.position.x, around.end.x):
			var tile := Vector2i(x, y)
			if not Office.map.is_solid(tile) and not _is_occupied(tile) and (
					best == null or _distance_to(tile) < _distance_to(best)):
				best = tile
	if best != null:
		walker.go_to(best)


func go_to_person(person: Person) -> void:
	go_next_to(person.position)


## Next to whatever is there. From the side we don't hide something small.
func go_next_to(place: Vector2, from_side := false) -> void:
	var room := Office.map.private_room_at(place)
	if room != null and room != Office.map.private_room_at(Office.me.position):
		go_to_zone(room)
		return
	cancel()
	var around := Office.map.tile_at(place)
	var best: Variant = null
	for step: Vector2i in [
			Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP, Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2)]:
		if from_side and best != null and step.y != 0:
			break
		var tile := around + step
		if from_side and Office.map.seat_at(tile) != null:
			# We would sit down there.
			continue
		if not Office.map.is_solid(tile) and not _is_occupied(tile) and (
				best == null or _distance_to(tile) < _distance_to(best)):
			best = tile
	if best != null:
		walker.go_to(best)


func cancel() -> void:
	if target != null:
		target = null
		changed.emit()


func _walk_in() -> void:
	_tile = _find_spot(target)
	walker.go_to(_tile)


## A free seat, with a free one next to it if possible. In rooms without seats, a place to stand.
func _find_spot(zone: OfficeMap.Zone) -> Vector2i:
	var best: Variant = null
	var lowest := INF
	for y in range(zone.tiles.position.y, zone.tiles.end.y):
		for x in range(zone.tiles.position.x, zone.tiles.end.x):
			var tile := Vector2i(x, y)
			if Office.map.is_solid(tile) or _is_occupied(tile) or Office.is_kept_seat(tile) or Office.map.zone_at(Office.map.center_of(tile)) != zone:
				continue
			var cost := _distance_to(tile) / Office.map.tile_size
			if Office.map.seat_at(tile) == null:
				# The middle looks better than a corner.
				cost = 1000.0 + Vector2(tile - zone.tiles.get_center()).length()
			elif _has_neighbour(tile):
				cost += 20.0
			if cost < lowest:
				lowest = cost
				best = tile
	return best if best != null else Office.map.tile_at(Office.me.position)


## In front of the door of a room. That is a hole in the wall around it.
func _find_doorstep(zone: OfficeMap.Zone) -> Vector2i:
	var ring := zone.tiles.grow(1)
	var best := Office.map.tile_at(Office.me.position)
	var shortest := INF
	for y in range(ring.position.y, ring.end.y):
		for x in range(ring.position.x, ring.end.x):
			var tile := Vector2i(x, y)
			if zone.tiles.has_point(tile) or Office.map.is_solid(tile):
				continue
			for step: Vector2i in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
				var outside := tile + step
				if not ring.has_point(outside) and not Office.map.is_solid(outside) and _distance_to(outside) < shortest:
					best = outside
					shortest = _distance_to(outside)
	return best


func _distance_to(tile: Vector2i) -> float:
	return Office.map.center_of(tile).distance_to(Office.me.position)


func _is_occupied(tile: Vector2i) -> bool:
	for person: Person in Office.people.values():
		if person != Office.me and Office.map.tile_at(person.position) == tile:
			return true
	return false


func _has_neighbour(tile: Vector2i) -> bool:
	for person: Person in Office.people.values():
		if person != Office.me and Vector2(Office.map.tile_at(person.position) - tile).length() < _PERSONAL_SPACE:
			return true
	return false
