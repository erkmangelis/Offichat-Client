extends TestCase
## Feeds messages from the server to the Office autoload.


func set_up() -> void:
	Office.handle_message(load_json("res://tests/fixtures/welcome.json"))


func tear_down() -> void:
	Office.leave()


func test_welcome_fills_the_office() -> void:
	check_equal(Office.people.size(), 3)
	check_equal(Office.me.display_name, "Ben")
	check_equal(Office.history[0].text, "Günaydın")


func test_people_come_and_go() -> void:
	var player: Dictionary = load_json("res://tests/fixtures/welcome.json")["players"][1]
	player["id"] = 9.0
	Office.handle_message({"t": "joined", "player": player})
	check(Office.people.has(9), "joined")
	Office.handle_message({"t": "left", "id": 9.0})
	check(not Office.people.has(9), "left")


func test_others_move_but_our_own_echo_is_ignored() -> void:
	var before := Office.me.position
	var move := {"x": 50.0, "y": 60.0, "facing": "up", "pose": "walk"}
	Office.handle_message({"t": "moves", "moves": [
		move.merged({"id": 1.0}), move.merged({"id": 2.0}), move.merged({"id": 77.0})]})
	check_equal(Office.me.position, before, "own position")
	check_equal(Office.people[2].position, Vector2(50, 60))
	check_equal(Office.people[2].facing, "up")


func test_a_correction_moves_us() -> void:
	Office.handle_message({"t": "correct", "x": 24.0, "y": 200.0})
	check_equal(Office.me.position, Vector2(24, 200))


func test_only_people_close_by_are_listening() -> void:
	check_equal(Office.listeners().size(), 1)
	check_equal(Office.listeners()[0].display_name, "Ayşe")


func test_a_private_room_is_heard_only_inside_it() -> void:
	# Mehmet Ali sits in meeting room A.
	Office.me.position = Office.map.center_of(Vector2i(10, 2))
	check_equal(Office.listeners().size(), 1)
	check_equal(Office.listeners()[0].display_name, "Mehmet Ali")


func test_finds_people_by_name() -> void:
	check_equal(Office.find_person("mehmet ali").id, 3)
	check(Office.find_person("Ben") == null, "never ourselves")
	check(Office.find_person("nobody") == null, "unknown name")


func test_every_error_has_a_translation() -> void:
	for code: String in [
		"rate_limited", "invalid_message", "invalid_profile", "message_too_long", "player_offline",
		"invalid_username", "invalid_password", "invalid_display_name", "username_taken",
		"wrong_credentials", "no_server", "voice_unavailable",
	]:
		check_equal(Session.error_key(code), "ERROR_" + code.to_upper())
	check_equal(Session.error_key("something_new"), "ERROR_UNKNOWN")
