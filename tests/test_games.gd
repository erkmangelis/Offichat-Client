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
	_node = TablePrompts.new()
	tree.root.add_child(_node)
	var button: Button = _node.get_child(0)
	_node._process(0.0)
	check(not button.visible, "far away")
	var tables := Office.map.items.filter(func(item: OfficeMap.Item) -> bool: return item.game == "connectFour")
	Office.me.position = (tables[0] as OfficeMap.Item).center(16) + Vector2(0, 20)
	_node._process(0.0)
	check(button.visible and button.text.contains(tr("GAME_CONNECT_FOUR")), "next to it")


func test_every_game_on_the_map_has_a_board_and_a_name() -> void:
	for item in Office.map.items:
		if item.game == "":
			continue
		check(GamePanel._BOARDS.has(item.game), "no board for %s" % item.game)
		var key := Games.title(item.game)
		check(tr(key) != key, "no name for %s" % item.game)
