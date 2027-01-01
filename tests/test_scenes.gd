extends TestCase
## Opens the real scenes without a server.

var _scene: Node


func tear_down() -> void:
	if _scene != null:
		_scene.free()
	Office.leave()


func _open_office() -> void:
	Office.handle_message(load_json("res://tests/fixtures/welcome.json"))
	_scene = load("res://scenes/office/office.tscn").instantiate()
	tree.root.add_child(_scene)
	await frames(2)


func _log_text() -> String:
	var output: RichTextLabel = _scene.get_node("%Chat").get_node("%Log")
	return output.get_parsed_text()


func test_every_map_object_has_a_picture() -> void:
	var data: Dictionary = load_json("res://tests/fixtures/welcome.json")["map"]
	for item: Dictionary in data["objects"]:
		if item["type"] == "door":
			continue # DoorView draws it.
		var path := "res://assets/furniture/%s" % item["type"]
		check(
			ResourceLoader.exists("%s.png" % path) or ResourceLoader.exists("%s_%s.png" % [path, item["facing"]]),
			"no picture for %s" % item["type"])


func test_the_office_shows_everyone() -> void:
	await _open_office()
	(_scene.get_node("%Inside") as GameView).corner.show_chat("#")
	var avatars := _scene.find_children("*", "Avatar", true, false)
	check_equal(avatars.size(), 3)
	check(_log_text().contains("Günaydın"), "history is in the log")


func test_a_nearby_message_gets_a_bubble_and_tags_are_not_formatting() -> void:
	await _open_office()
	Office.handle_message({
		"t": "chat", "from": 2.0, "name": "Ayşe", "scope": "nearby", "text": "[b]selam[/b]", "at": ""})
	await frames(2)
	check(_log_text().contains("[b]selam[/b]"), "tags are shown as typed")
	var bubbles := 0
	for avatar: Avatar in _scene.find_children("*", "Avatar", true, false):
		if (avatar.get_node("%Bubble") as Control).visible:
			bubbles += 1
	check_equal(bubbles, 1)


func test_walking_changes_our_position_and_stops() -> void:
	await _open_office()
	var before := Office.me.position
	Input.action_press("move_up")
	for i in 20:
		await tree.physics_frame
	check_equal(Office.me.pose, "walk")
	Input.action_release("move_up")
	for i in 3:
		await tree.physics_frame
	check(Office.me.position.y < before.y, "moved up")
	check_equal(Office.me.pose, "idle")
	check_equal(Office.me.facing, "up")


func test_a_reconnect_rebuilds_the_office() -> void:
	await _open_office()
	Office.handle_message(load_json("res://tests/fixtures/welcome.json"))
	await frames(3)
	check_equal(_scene.find_children("*", "Avatar", true, false).size(), 3)


func test_the_sign_in_screen_asks_for_missing_details() -> void:
	Settings.token = ""
	_scene = load("res://scenes/auth/auth_screen.tscn").instantiate()
	tree.root.add_child(_scene)
	(_scene.get_node("%Submit") as Button).pressed.emit()
	check_equal((_scene.get_node("%Status") as Label).text, "ERROR_FILL_IN")


func test_the_connection_details_open_and_close() -> void:
	await _open_office()
	var details: Control = _scene.get_node("%Connection").get_node("%Details")
	check(not details.visible, "closed at first")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F3
	key.pressed = true
	tree.root.push_input(key)
	check(details.visible, "F3 opens it")
	(_scene.get_node("%Connection").get_node("%Toggle") as Button).pressed.emit()
	check(not details.visible, "a click closes it")


func test_a_tap_in_the_chat_box_keeps_it_focused() -> void:
	await _open_office()
	var input: LineEdit = _scene.get_node("%Chat").get_node("%Input")
	(_scene.get_node("%Inside") as GameView).corner.open()
	await frames(2)
	check(PhoneKeyboard.field_bottom(tree.root) > 0.8, "the chat box is near the bottom")

	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	tap.position = input.get_global_rect().get_center()
	_scene._unhandled_input(tap)
	check(input.has_focus(), "a tap in the box is not for the map")

	tap.position = tree.root.get_visible_rect().get_center()
	_scene._unhandled_input(tap)
	check(not input.has_focus(), "a tap on the map leaves the box")
	check_equal(PhoneKeyboard.field_bottom(tree.root), 0.0)
