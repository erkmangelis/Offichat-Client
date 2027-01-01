extends TestCase
## Voice without a browser: a stand-in takes the place of web/voice.js.


class FakePage:
	extends RefCounted
	var calls: Array[String] = []
	var names := {}
	var places := {}
	var screens: Variant = null

	func getPreferences() -> String:
		return '{"pushToTalk":false,"stereo":false,"blur":false,"captions":false,"volumes":{"2":0.5}}'

	func setPreference(preference: String, on: Variant) -> void:
		calls.append("%s %s" % [preference, on])

	func setPersonVolume(id: int, volume: float) -> void:
		calls.append("volume %s %.1f" % [id, volume])

	func placeCameras(json: String) -> void:
		places = JSON.parse_string(json)

	func testMicrophone(on: bool) -> void:
		calls.append("test %s" % on)

	func canCaption() -> bool:
		return true

	func canRecord() -> bool:
		return true

	func setLanguage(_code: String) -> void:
		pass

	func setRecording(on: bool) -> void:
		calls.append("record %s" % on)

	func measure() -> void:
		calls.append("measure")

	func reportDevices() -> void:
		pass

	func leave() -> void:
		calls.append("leave")

	func setMicrophone(on: bool) -> void:
		calls.append("microphone %s" % on)

	func setCamera(on: bool) -> void:
		calls.append("camera %s" % on)

	func setNames(json: String) -> void:
		names = JSON.parse_string(json)

	func canShareScreen() -> bool:
		return true

	func shareScreen(on: bool) -> void:
		calls.append("share %s" % on)

	func watch(id: int, title: String, _enlarge: String, _close: String, _away: String) -> void:
		calls.append("watch %s %s" % [id, title])

	func coverScreen(_on: bool) -> void:
		pass

	func placeScreens(json: String) -> void:
		screens = JSON.parse_string(json)

	func changeScreen() -> void:
		calls.append("change")

	func setScreenSound(on: bool) -> void:
		calls.append("sound %s" % on)

	func setScreenVolume(volume: float) -> void:
		calls.append("volume %s" % volume)

	func canPopOut() -> bool:
		return true

	func setDeafened(on: bool) -> void:
		calls.append("deafened %s" % on)


var _page: FakePage


func set_up() -> void:
	_page = FakePage.new()
	Voice.page = _page
	Voice.load_preferences()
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
	Voice.handle_report('{"error":"screen_lost"}')
	check(Voice.joined, "still wanted")
	check_equal(Voice._sent, "muted")


func test_a_shared_screen_can_be_watched_and_closed() -> void:
	_join()
	var bar: Control = load("res://scenes/ui/voice_bar.tscn").instantiate()
	tree.root.add_child(bar)
	var panel: Control = bar.get_node("%Screens")
	check(not panel.visible, "nobody shares")
	_share(true)
	check(panel.visible, "Ayşe shares, even if it is too far away to watch")
	Voice.handle_report('{"screens":[2]}')
	check_equal(_screen_buttons(bar), ["SCREEN_WATCH"])
	_press_screen_button(bar, 0)
	await frames(2)
	check_equal(_page.calls, ["watch 2 " + tr("SCREEN_OF") % "Ayşe"] as Array[String])
	Voice.handle_report('{"watching":2}')
	check_equal(_screen_buttons(bar), ["SCREEN_LEAVE"])
	Voice.handle_report('{"screens":[]}')
	check_equal(_screen_buttons(bar), ["ROSTER_VISIT", "SCREEN_LEAVE"])
	_press_screen_button(bar, 1)
	await frames(2)
	check_equal(_page.calls[1], "watch 0 ")
	Voice.handle_report('{"watching":0}')
	_share(false)
	check(not panel.visible, "over")
	bar.free()


func test_watching_from_outside_joins_voice_first() -> void:
	_share(true)
	Voice.toggle_watch(Office.people[2])
	check(Voice.joined, "on the way into voice")
	check(not _page.calls.any(func(call: String) -> bool: return call.begins_with("watch")), "not yet")
	Voice.handle_report('{"connected":true}')
	check(_page.calls.has("watch 2 " + tr("SCREEN_OF") % "Ayşe"), "now")
	_share(false)


func _share(on: bool) -> void:
	Office.people[2].sharing = on
	Office.person_changed.emit(Office.people[2])


func _screen_buttons(bar: Control) -> Array:
	return bar.get_node("%ScreenRows").find_children("*", "Button", true, false).map(
		func(button: Button) -> String: return button.text)


func _press_screen_button(bar: Control, index: int) -> void:
	(bar.get_node("%ScreenRows").find_children("*", "Button", true, false)[index] as Button).pressed.emit()


func test_the_camera_and_the_names_under_the_pictures() -> void:
	check_equal(_page.names["2"], "Ayşe")
	Voice.toggle_camera()
	check_equal(_page.calls.size(), 0, "not before we are in voice")
	_join()
	Voice.toggle_camera()
	Voice.handle_report('{"camera":true}')
	Voice.toggle_camera()
	check_equal(_page.calls, ["camera true", "camera false"] as Array[String])


func test_every_device_has_a_text() -> void:
	for device: String in ["MICROPHONE", "CAMERA"]:
		for problem: String in ["BLOCKED", "MISSING", "FAILED"]:
			var key := "ERROR_%s_%s" % [device, problem]
			check(tr(key) != key, "no text for %s" % key)


func test_push_to_talk() -> void:
	_join()
	Voice.set_push_to_talk(true)
	_page.calls.clear()
	Voice.press_microphone()
	Voice.handle_report('{"microphone":true}')
	check_equal(Voice._sent, "muted", "others don't get to know every press")
	Voice.release_microphone()
	check_equal(_page.calls, ["microphone true", "microphone false"] as Array[String])
	Voice.toggle_deafened()
	_page.calls.clear()
	Voice.press_microphone()
	check_equal(_page.calls.size(), 0, "deafened people don't talk")
	Voice.set_push_to_talk(false)


func test_the_key_of_the_desktop_app() -> void:
	Voice.handle_report('{"talkKey":true}')
	check(not Voice.joined, "does not bring anybody into voice")
	_join()
	Voice.set_push_to_talk(true)
	_page.calls.clear()
	Voice.handle_report('{"talkKey":true}')
	Voice.handle_report('{"talkKey":false}')
	check_equal(_page.calls, ["microphone true", "microphone false"] as Array[String])
	Voice.set_push_to_talk(false)


func test_the_settings_show_people_in_voice() -> void:
	_join()
	var player: Dictionary = load_json("res://tests/fixtures/welcome.json")["players"][1]
	player["voice"] = "live"
	Office.handle_message({"t": "player", "player": player})
	var settings: Control = load("res://scenes/ui/voice_settings.tscn").instantiate()
	settings.hide()
	tree.root.add_child(settings)
	settings.show()
	var sliders := settings.find_children("*", "HSlider", true, false)
	check_equal(sliders.size(), 1)
	check_equal((sliders[0] as HSlider).value, 0.5, "remembered")
	(sliders[0] as HSlider).value = 0.2
	check_equal(_page.calls, ["volume 2 0.2"] as Array[String])
	settings.free()


func test_the_quality_of_voice() -> void:
	_join()
	Voice.handle_report('{"quality":{"loss":1.5,"delay":null}}')
	check_equal(Voice.loss, 1.5)
	check_equal(Voice.delay, -1)


func test_sharing_our_screen() -> void:
	Voice.toggle_sharing()
	check_equal(_page.calls.size(), 0, "not before we are in voice")
	_join()
	Voice.toggle_sharing()
	Voice.handle_report('{"sharing":true}')
	Voice.toggle_sharing()
	check_equal(_page.calls, ["share true", "share false"] as Array[String])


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
	var codes := RegEx.create_from_string("'((voice|microphone|camera|device|screen|blur)_[a-z]+)'").search_all(source)
	check(codes.size() > 3, "found the codes")
	for code in codes:
		var key := "ERROR_" + code.get_string(1).to_upper()
		if not key.begins_with("ERROR_SCREEN_SHARE"):  # LiveKit's name for the picture itself
			check(tr(key) != key, "no text for %s" % key)


func test_browsers_fetch_the_voice_script_again_after_an_update() -> void:
	var version: String = ProjectSettings.get_setting("application/config/version")
	var shell := FileAccess.get_file_as_string("res://web/shell.html")
	for script: String in ["voice.js", "screen_view.js", "camera_view.js", "recorder.js", "captions.js", "web_game.js"]:
		check(
			shell.contains('src="%s?v=%s"' % [script, version]),
			"web/shell.html names another version of %s than the project" % script)


func _call(state: String) -> void:
	Office.handle_message({"t": "call", "state": state, "with": 2.0})


func test_a_call_opens_the_microphone_and_leaves_voice_as_it_was() -> void:
	_call("ringing")
	check_equal(Office.call_with.display_name, "Ayşe")
	check(not Voice.joined, "not before we answer")
	_call("active")
	check(Voice.joined, "joined for the call")
	check_equal(_page.calls, ["microphone true"] as Array[String])
	_call("ended")
	check(not Voice.joined, "and left after it")

	_join()
	_page.calls.clear()
	_call("active")
	Voice.handle_report('{"microphone":true}')
	Voice.handle_report('{"microphone":false}')
	_page.calls.clear()
	Office.handle_message({"t": "call", "state": "active", "with": 2.0, "people": [2.0, 3.0]})
	check_equal(_page.calls, [] as Array[String], "one more person leaves our microphone alone")
	_call("ended")
	check(Voice.joined, "still in voice")
	check_equal(_page.calls, ["microphone false"] as Array[String])


func test_only_calls_that_we_did_not_decline_are_missed() -> void:
	var missed: Array[String] = []
	var note := func(person: Person) -> void: missed.append(person.display_name)
	Office.call_missed.connect(note)
	_call("ringing")
	Office.answer_call(false)
	_call("ended")
	check_equal(missed, [] as Array[String])
	_call("ringing")
	_call("ended")
	check_equal(missed, ["Ayşe"] as Array[String])
	_call("active")
	_call("ended")
	check_equal(missed.size(), 1)
	Office.call_missed.disconnect(note)


func test_the_call_panel_says_what_is_going_on() -> void:
	var panel: CallPanel = load("res://scenes/ui/call_panel.tscn").instantiate()
	tree.root.add_child(panel)
	check(not panel.visible, "nothing to say")
	_call("ringing")
	check(panel.visible and (panel.get_node("%Accept") as Button).visible, "a call can be answered")
	check((panel.get_node("%Text") as Label).text.contains("Ayşe"), "says who calls")
	_call("ended")
	check(not panel.visible, "gone after the call")
	var players: Array = load_json("res://tests/fixtures/welcome.json")["players"]
	players[1]["announcing"] = true
	Office.handle_message({"t": "player", "player": players[1]})
	check((panel.get_node("%Announcement") as Label).text.contains("Ayşe"), "says who speaks to everyone")
	panel.free()


func test_a_recording_is_shown_and_needs_a_yes_each_time() -> void:
	_join()
	var panel: CallPanel = load("res://scenes/ui/call_panel.tscn").instantiate()
	tree.root.add_child(panel)
	var players: Array = load_json("res://tests/fixtures/welcome.json")["players"]
	players[1]["recording"] = true
	Office.handle_message({"t": "player", "player": players[1]})
	check(not panel.visible, "too far away to hear us")
	Voice.handle_report('{"heardBy":[2]}')
	check(panel.visible, "we see that we could be recorded")
	Voice.allow_recording(Office.people[2], true)
	check_equal(Voice.allowed_recorders, [2] as Array[int])
	players[1]["recording"] = false
	Office.handle_message({"t": "player", "player": players[1]})
	check(not panel.visible, "it is over")
	check_equal(Voice.allowed_recorders, [] as Array[int])
	panel.free()


func test_captions_replace_unfinished_ones() -> void:
	var panel: CaptionsPanel = load("res://scenes/ui/captions_panel.tscn").instantiate()
	tree.root.add_child(panel)
	for text: String in ["good", "good mor", "Good morning."]:
		Voice._on_message({"t": "caption", "id": 2.0, "text": text, "final": text.ends_with(".")})
	Voice._on_message({"t": "caption", "id": 2.0, "text": "How", "final": false})
	check_equal((panel.get_node("%Text") as Label).text, "Ayşe: Good morning.\nAyşe: How")
	panel._process(10.0)
	check(not panel.visible, "gone after a while")
	panel.free()


func test_what_goes_along_with_our_screen() -> void:
	_join()
	_page.calls.clear()
	Voice.handle_report('{"sharing":true,"surface":"browser","screenSound":"on"}')
	Voice.toggle_screen_sound()
	Voice.handle_report('{"surface":"browser","screenSound":"none"}')
	Voice.toggle_screen_sound()
	check_equal(_page.calls, ["sound false", "screenSound true", "change"] as Array[String], "has to be chosen again")


func test_muting_a_screen_remembers_how_loud_it_was() -> void:
	_join()
	_page.calls.clear()
	Voice.set_screen_volume(0.4)
	Voice.toggle_screen_muted()
	Voice.toggle_screen_muted()
	check_equal(_page.calls, ["volume 0.4", "volume 0.0", "volume 0.4"] as Array[String])
