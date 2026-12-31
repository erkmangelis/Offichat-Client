extends TestCase
## Voice without a browser: a stand-in takes the place of web/voice.js.


class FakePage:
	extends RefCounted
	var calls: Array[String] = []

	func leave() -> void:
		calls.append("leave")

	func setMicrophone(on: bool) -> void:
		calls.append("microphone %s" % on)

	func setDeafened(on: bool) -> void:
		calls.append("deafened %s" % on)


var _page: FakePage


func set_up() -> void:
	_page = FakePage.new()
	Voice.page = _page
	_enter(true)


func tear_down() -> void:
	Voice.leave()
	Voice.page = null
	Office.leave()


func _enter(with_voice: bool) -> void:
	var welcome: Dictionary = load_json("res://tests/fixtures/welcome.json")
	if with_voice:
		welcome["voice"] = true
	Office.handle_message(welcome)


func _join() -> void:
	Voice.join()
	Voice.handle_report('{"connected":true}')


func test_everyone_joins_with_the_microphone_off() -> void:
	_join()
	check_equal(Voice._sent, "muted")
	Voice.toggle_microphone()
	check_equal(_page.calls, ["microphone true"] as Array[String])
	check_equal(Voice._sent, "muted", "until the browser gave us the microphone")
	Voice.handle_report('{"microphone":true}')
	check_equal(Voice._sent, "live")


func test_deafening_closes_the_microphone_too() -> void:
	_join()
	Voice.toggle_deafened()
	check_equal(_page.calls, ["microphone false", "deafened true"] as Array[String])
	check_equal(Voice._sent, "deafened")
	Voice.toggle_microphone()
	check(not Voice.deafened, "opening the microphone ends it")


func test_a_failed_join_can_be_tried_again() -> void:
	var errors: Array[String] = []
	var on_error := func(key: String) -> void: errors.append(key)
	Office.error_received.connect(on_error)
	Voice.join()
	Voice.handle_report('{"connected":false,"error":"voice_failed"}')
	Office.error_received.disconnect(on_error)
	check_equal(errors, ["ERROR_VOICE_FAILED"] as Array[String])
	check(not Voice.joined, "out again")
	check_equal(Voice._sent, "off")


func test_a_reconnect_joins_again() -> void:
	_join()
	Voice.handle_report('{"connected":false,"microphone":false,"speaking":[]}')
	_enter(true)
	check(Voice.joined, "still wanted")
	check_equal(Voice._sent, "muted")


func test_a_server_without_voice_has_no_voice_bar() -> void:
	_enter(false)
	check(not Voice.is_available(), "an older server says nothing about voice")
	var bar: Control = load("res://scenes/ui/voice_bar.tscn").instantiate()
	tree.root.add_child(bar)
	check(not bar.visible, "hidden")
	_enter(true)
	Voice.changed.emit()
	check(bar.visible, "shown")
	bar.free()


func test_the_person_in_the_office_shows_their_voice() -> void:
	check_equal(Office.people[2].voice, "off", "when the server says nothing")
	var player: Dictionary = load_json("res://tests/fixtures/welcome.json")["players"][1]
	player["id"] = 9.0
	player["voice"] = "live"
	Office.handle_message({"t": "joined", "player": player})
	check_equal(Office.people[9].voice, "live")


func test_every_report_has_a_translation() -> void:
	var source := FileAccess.get_file_as_string("res://web/voice.js")
	var codes := RegEx.create_from_string("'((voice|microphone|device)_[a-z]+)'").search_all(source)
	check(codes.size() > 5, "found the codes")
	for code in codes:
		var key := "ERROR_" + code.get_string(1).to_upper()
		check(tr(key) != key, "no text for %s" % key)


func test_browsers_fetch_the_voice_script_again_after_an_update() -> void:
	var version: String = ProjectSettings.get_setting("application/config/version")
	check(
		FileAccess.get_file_as_string("res://web/shell.html").contains('src="voice.js?v=%s"' % version),
		"web/shell.html names another version than the project")
