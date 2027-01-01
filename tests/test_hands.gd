extends TestCase
## Rock paper scissors without a server. In the fixture we are 1, Ayşe (2) is near and Mehmet Ali (3) is not.

var _scene: Node


func set_up() -> void:
	Office.handle_message(load_json("res://tests/fixtures/welcome.json"))
	_scene = load("res://scenes/office/office.tscn").instantiate()
	tree.root.add_child(_scene)
	# The wheel of the E key starts a round in the game's interface.
	_scene.get_node("%Hands").offers_start = true


func tear_down() -> void:
	_scene.free()
	Hands._forget()
	Office.leave()


func _is_shown(name: String) -> bool:
	var panel: Control = _scene.get_node("%Hands")
	panel._process(0.0)
	return (panel.get_node("%" + name) as Control).visible


func _press(keycode: Key) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = keycode
	key.pressed = true
	_scene._unhandled_input(key)


func _round(chosen: Array) -> void:
	Hands.handle_message({"t": "handRound", "by": 2.0, "chosen": chosen, "secondsLeft": 10.0})


func _bubble_of(id: int) -> PanelContainer:
	return _scene._avatars[id].get_node("%Bubble")


func test_the_button_is_there_while_somebody_can_play() -> void:
	check(_is_shown("Start") and not _is_shown("Panel"), "Ayşe is near")
	_scene.get_node("%Hands").toggle()
	check(_is_shown("Panel") and not _is_shown("Start"), "opens the hands")
	Office.people[2].presence = "busy"
	check(not _is_shown("Start") and not _is_shown("Panel"), "she is busy")


func test_a_round_opens_by_itself_and_the_first_choice_counts() -> void:
	_round([2.0])
	check(_is_shown("Panel"), "Ayşe asks us")
	check((_scene.get_node("%Hands").get_node("%Title") as Label).text.contains("Ayşe"), "says who asks")
	_press(KEY_2)
	check_equal(Hands.mine, "paper")
	_round([2.0, 1.0])
	Hands.choose("rock")
	check_equal(Hands.mine, "paper")
	Hands.handle_message({"t": "handRoundClosed"})
	check(not _is_shown("Panel"), "the round is over")


func test_a_closed_round_stays_closed() -> void:
	_round([2.0])
	_scene.get_node("%Hands").toggle()
	_round([2.0, 3.0])
	check(not _is_shown("Panel") and _is_shown("Start"), "we don't want to play")


func test_only_the_bubble_of_a_winner_is_green() -> void:
	_round([2.0, 1.0])
	Hands.handle_message({"t": "handResult", "by": 2.0, "hands": [
		{"id": 2.0, "hand": "rock", "outcome": "lose"}, {"id": 1.0, "hand": "paper", "outcome": "win"}]})
	check(not _is_shown("Panel"), "the round is over")
	check(_bubble_of(1).visible and _bubble_of(2).visible and not _bubble_of(3).visible, "both hands are shown")
	check_equal((_bubble_of(1).get_theme_stylebox("panel") as StyleBoxFlat).bg_color, Avatar._HAND_COLORS["win"])
	(_scene.get_node("%Inside") as GameView).corner.show_chat("#")
	check((_scene.get_node("%Chat").get_node("%Log") as RichTextLabel).get_parsed_text().contains("Ben"), "the log says who won")
	check_equal((_bubble_of(2).get_theme_stylebox("panel") as StyleBoxFlat).bg_color, Avatar._HAND_COLORS["lose"])

	_scene._avatars[1].say("selam")
	check(not _bubble_of(1).has_theme_stylebox_override("panel"), "a message looks as always")
