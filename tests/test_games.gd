extends TestCase
## Game tables without a server: the messages are made up here.

var _node: Node


func set_up() -> void:
	Office.handle_message(load_json("res://tests/fixtures/welcome.json"))


func tear_down() -> void:
	if _node != null:
		_node.free()
	Office.leave()
	Games._forget()


func _show(fields: Dictionary) -> void:
	var game := {"kind": "ticTacToe", "phase": "waiting", "players": [], "minPlayers": 2.0, "maxPlayers": 2.0,
		"board": ".........", "columns": 3.0}
	game.merge(fields, true)
	Games._on_message({"t": "game", "table": 5.0, "game": game})


func _open_panel() -> void:
	_node = load("res://scenes/games/game_panel.tscn").instantiate()
	tree.root.add_child(_node)


func _seat(id: int, name: String) -> Dictionary:
	return {"id": float(id), "name": name, "score": 0.0}


func _is_shown(button: String) -> bool:
	return (_node.get_node("%" + button) as Button).visible


func _status() -> String:
	return (_node.get_node("%Status") as Label).text


func test_the_panel_offers_what_we_can_do() -> void:
	_open_panel()
	check(not (_node as Control).visible, "no table is open")
	_show({})
	check((_node as Control).visible and _is_shown("Sit"), "there is a free seat")
	_show({"phase": "playing", "turn": 1.0, "players": [_seat(1, "Ben"), _seat(2, "Ayşe")]})
	check(not _is_shown("Sit") and not _is_shown("Start") and _is_shown("StandUp"), "we are playing")
	check_equal(_status(), tr("GAME_OUR_TURN"))
	_show({"phase": "over", "winner": 2.0, "line": [0.0, 1.0, 2.0], "board": "111......",
		"players": [_seat(1, "Ben"), _seat(2, "Ayşe")]})
	check(_is_shown("Start"), "we can play again")
	check(_status().contains("Ayşe"), "says who won")
	Games._on_message({"t": "gameClosed", "table": 5.0})
	check(not (_node as Control).visible, "we walked away")


func test_a_button_appears_near_a_table() -> void:
	_node = Interaction.new()
	tree.root.add_child(_node)
	var button: Button = _node.get_child(0)
	_node._process(0.0)
	check(not button.text.contains(tr("GAME_CONNECT_FOUR")), "far away")
	var tables := Office.map.items.filter(func(item: OfficeMap.Item) -> bool: return item.game == "connectFour")
	Office.me.position = (tables[0] as OfficeMap.Item).center(16) + Vector2(0, 20)
	_node._process(0.0)
	check(button.visible and button.text.contains(tr("GAME_CONNECT_FOUR")), "next to it")


func test_every_game_on_the_map_has_a_board_and_a_name() -> void:
	for item in Office.map.items:
		if item.game == "":
			continue
		if Games._WEB_GAMES.has(item.game):
			var page := "res://web/" + Games._WEB_GAMES[item.game]
			check(FileAccess.file_exists(page), "no page for %s" % item.game)
		else:
			check(GamePanel._BOARDS.has(item.game), "no board for %s" % item.game)
		var key := Games.title(item.game)
		check(tr(key) != key, "no name for %s" % item.game)


func test_only_the_drawer_draws_and_lines_come_and_go() -> void:
	_open_panel()
	var seats := [_seat(1, "Ben"), _seat(2, "Ayşe")]
	_show({"kind": "drawing", "phase": "playing", "turn": 2.0, "players": seats, "word": "____ / ___",
		"secondsLeft": 80.0, "guessed": []})
	var board: Control = _node.get_node("%Place").get_child(0)
	check(not board._tools.visible and board._guess.visible, "we guess")
	Games.happened.emit({"kind": "line", "values": [0.0, 0.0, 100.0, 100.0], "color": 1.0, "size": 6.0})
	check_equal(board._picture._lines.size(), 1)
	Games.happened.emit({"kind": "guess", "player": 1.0, "text": "elma"})
	check(board._log.text.contains("elma"), "shows the guess")
	_show({"kind": "drawing", "phase": "playing", "turn": 1.0, "players": seats, "word": "kedi / cat",
		"secondsLeft": 80.0, "guessed": []})
	check(board._tools.visible and not board._guess.visible, "now we draw")
	check_equal(board._picture._lines.size(), 0, "on an empty picture")


func test_pong_follows_the_server_and_keeps_our_keys() -> void:
	_open_panel()
	_show({"kind": "pong", "phase": "playing", "players": [_seat(1, "Ben"), _seat(2, "Ayşe")]})
	check(Games.needs_walking_keys(), "W and S move the bat")
	var board: Control = _node.get_node("%Place").get_child(0)
	Games.happened.emit({"kind": "frame", "values": [40.0, 50.0, 10.0, 0.0, 50.0, 70.0]})
	board._process(0.1)
	check_equal(board._shown, Vector2(41, 50), "goes on by itself between two messages")
	_show({"kind": "pong", "phase": "over", "winner": 1.0, "players": [_seat(1, "Ben"), _seat(2, "Ayşe")]})
	check(not Games.needs_walking_keys(), "we can walk again")


func test_a_drag_draws_and_is_sent_in_parts() -> void:
	_open_panel()
	_show({"kind": "drawing", "phase": "playing", "turn": 1.0, "players": [_seat(1, "Ben"), _seat(2, "Ayşe")],
		"word": "kedi / cat", "secondsLeft": 80.0, "guessed": []})
	var picture: Control = _node.get_node("%Place").get_child(0)._picture
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(10, 10)
	picture._gui_input(click)
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(50, 20)
	picture._gui_input(motion)
	check_equal(picture._lines[0]["points"].size(), 2)
	check_equal(picture._unsent, [20, 20, 100, 40] as Array[int])
	picture._process(0.2)
	check_equal(picture._unsent, [100, 40] as Array[int], "the next part starts where this one ended")
