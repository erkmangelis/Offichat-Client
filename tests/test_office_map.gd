extends TestCase

var _map: OfficeMap


func set_up() -> void:
	_map = OfficeMap.from_message(load_json("res://tests/fixtures/welcome.json")["map"])


func test_knows_walls_furniture_and_floor() -> void:
	check(_map.is_solid(Vector2i(0, 0)), "outer wall")
	check(_map.is_solid(Vector2i(4, 4)), "meeting table")
	check(_map.is_solid(Vector2i(-1, 5)), "outside")
	check(not _map.is_solid(Vector2i(20, 25)), "entrance")
	check(not _map.is_solid(Vector2i(34, 20)), "sofa")


func test_finds_zones_and_seats() -> void:
	check_equal(_map.zone_at(_map.center_of(Vector2i(2, 2))).id, "meetingA")
	check(_map.private_room_at(_map.center_of(Vector2i(2, 2))) != null, "meeting room is private")
	check(_map.private_room_at(_map.center_of(Vector2i(20, 25))) == null, "entrance is not private")
	check_equal(_map.seat_at(Vector2i(35, 20)).type, "sofa")
	check(_map.seat_at(Vector2i(20, 25)) == null, "floor is not a seat")


func test_a_room_ends_at_its_walls() -> void:
	var room := _map.room_around(Vector2i(2, 2))
	check(room.has_point(_map.center_of(Vector2i(4, 4))), "the table is in the room")
	check(not room.has_point(_map.center_of(Vector2i(0, 2))), "the wall is not")
	check(not room.has_point(_map.center_of(Vector2i(20, 25))), "the entrance is not")


func test_walking_into_a_wall_slides_along_it() -> void:
	var start := _map.center_of(Vector2i(1, 12))
	var position := start
	for i in 40:
		position = _map.slide(position, Vector2(-1, 1))
	check(position.x < start.x and position.x > _map.tile_size, "stopped by the wall")
	check_equal(position.y, start.y + 40.0, "kept moving along it")


func test_finds_a_way_through_the_door() -> void:
	var from := _map.center_of(Vector2i(20, 25))
	var path := _map.find_path(from, Vector2i(2, 2))
	check(not path.is_empty(), "there is a way")
	check_equal(_map.tile_at(path[-1]), Vector2i(2, 2))
	for point in path:
		check(not _map.is_solid(_map.tile_at(point)), "path crosses %s" % point)
	check(_map.find_path(from, Vector2i(4, 4)).is_empty(), "no way onto a table")


func test_unknown_zones_keep_the_name_from_the_server() -> void:
	var zone := OfficeMap.Zone.new()
	zone.id = "rooftop"
	zone.name = "Teras"
	check_equal(zone.title(), "Teras")
