extends TestCase
## The door, the key for everything, and the quick interface. In the fixture we are 1, Ayşe (2) is near and Mehmet
## Ali (3) sits in meeting room A.

const _SCENE := "res://scenes/office/office.tscn"

var _scene: Node


func tear_down() -> void:
	if _scene != null:
		_scene.free()
	Voice.leave()
	Voice.page = null
	Settings.view = "game"
	Office.leave()


func _open(view := "game", changes := {}) -> void:
	var welcome: Dictionary = load_json("res://tests/fixtures/welcome.json")
	welcome["lab"] = Talk.FEATURES
	welcome.merge(changes, true)
	Office.handle_message(welcome)
	Talk.handle_message(welcome)
	Settings.view = view
	_scene = load(_SCENE).instantiate()
	tree.root.add_child(_scene)
	await frames(2)


func _key(keycode: Key, pressed := true) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = keycode
	key.pressed = pressed
	tree.root.push_input(key)


func _log_text() -> String:
	return (_scene.get_node("%Chat").get_node("%Log") as RichTextLabel).get_parsed_text()


func _zone(id: String) -> OfficeMap.Zone:
	return Office.map.zones.filter(func(zone: OfficeMap.Zone) -> bool: return zone.id == id)[0]


## Walks without waiting for real time.
func _walk(seconds: float) -> void:
	for i in int(seconds * 20):
		(_scene.get_node("%Walker") as Walker)._physics_process(0.05)
		(_scene.get_node("%Guide") as Guide)._process(0.05)


func test_we_come_in_through_the_door() -> void:
	var players: Array = load_json("res://tests/fixtures/welcome.json")["players"]
	players[0].merge({"x": 344.0, "y": 504.0}, true)
	await _open("game", {"players": players, "walkTo": {"x": 20.0, "y": 24.0}})
	check((_scene.get_node("%Walker") as Walker).is_walking(), "on the way")
	_walk(4.0)
	check_equal(Office.map.tile_at(Office.me.position), Vector2i(20, 24))


func test_whoever_leaves_walks_out() -> void:
	await _open()
	(_scene.get_node("%Inside") as GameView).corner.show_chat("#")
	var avatar: Avatar = _scene._avatars[2]
	Office.handle_message({"t": "left", "id": 2.0, "lost": false})
	check(_log_text().contains(tr("CHAT_LEFT") % "Ayşe"), "the chat says it")
	avatar._process(0.1)
	check_equal(avatar.person.pose, "walk")
	for i in 400:
		if avatar._way_out.is_empty():
			break
		avatar._process(0.05)
	check_equal(Office.map.zone_at(avatar.person.position).id, "outside")
	avatar._process(1.0)
	await frames(2)
	check(not is_instance_valid(avatar) and _scene._leavers.is_empty(), "gone")


func test_whoever_loses_the_connection_waits_and_may_come_back() -> void:
	await _open()
	(_scene.get_node("%Inside") as GameView).corner.show_chat("#")
	var avatar: Avatar = _scene._avatars[3]
	var pose := avatar.person.pose
	Talk.handle_message({"t": "rooms", "locked": ["meetingA"]})
	Office.handle_message({"t": "left", "id": 3.0, "lost": true})
	check(_log_text().contains(tr("CHAT_LOST") % "Mehmet Ali"), "the chat says it")
	avatar._process(1.0)
	check_equal(avatar.person.pose, pose, "still there")
	check(not avatar._way_out.is_empty(), "a lock keeps nobody in")
	var player: Dictionary = load_json("res://tests/fixtures/welcome.json")["players"][2]
	Office.handle_message({"t": "joined", "player": player, "back": true})
	check(_log_text().contains(tr("CHAT_BACK") % "Mehmet Ali"), "the chat says it")
	check(_scene._leavers.is_empty() and _scene._avatars.has(3), "one of them, not two")


func test_a_tap_sits_down_and_holding_opens_the_wheel() -> void:
	await _open()
	var seat := Office.map.items.filter(func(item: OfficeMap.Item) -> bool: return item.type == "sofa")[0] as OfficeMap.Item
	Office.me.position = Office.map.center_of(seat.tiles.position + Vector2i(0, 1))
	var interaction: Interaction = _scene.get_node("%Interaction")
	check_equal(interaction.best().label, tr("DO_SIT"))
	_key(KEY_E)
	_key(KEY_E, false)
	_walk(1.0)
	check_equal(Office.me.pose, "sit")
	check_equal(interaction.best().label, tr("DO_STAND"))

	_key(KEY_E)
	interaction._process(0.5)
	var wheel: ActionWheel = _scene.get_node("%Wheel")
	check(wheel.visible, "open")
	_key(KEY_E, false)
	check(wheel.visible and Office.me.pose == "sit", "letting go does nothing more")
	_key(KEY_ESCAPE)
	check(not wheel.visible and not interaction.is_wheel_open, "closed")


func test_the_wheel_knows_who_is_near() -> void:
	await _open()
	Office.me.position = Office.people[2].position + Vector2(16, 0)
	var labels: Array = (_scene.get_node("%Interaction") as Interaction).choices().map(
		func(action: Interaction.Action) -> String: return action.label)
	check(labels.has(tr("ROSTER_WHISPER")) and labels.has(tr("DO_HANDS")), "with somebody")
	for emote: String in Avatar.EMOTES:
		check((_scene.get_node("%Interaction") as Interaction).choices().all(
			func(action: Interaction.Action) -> bool: return action.icon != Avatar.EMOTES[emote]), "they have keys")
	Office.me.position = Office.map.center_of(Vector2i(2, 25))
	labels = (_scene.get_node("%Interaction") as Interaction).choices().map(
		func(action: Interaction.Action) -> String: return action.label)
	check(not labels.has(tr("ROSTER_WHISPER")) and labels.size() > 3, "alone")


func test_a_click_on_a_room_walks_there_and_sits_down() -> void:
	await _open("quick")
	var quick: QuickView = _scene.get_node("%Quick")
	check(quick.visible and quick.is_ancestor_of(_scene.get_node("%Chat")), "the panels moved")
	var start := Office.map.tile_at(Office.me.position)
	quick._choose_room(_zone("meetingA"))
	_walk(12.0)
	check_equal(Office.map.zone_at(Office.me.position).id, "meetingA")
	check_equal(Office.me.pose, "sit")
	quick._process(1.0)
	check_equal(quick._tiles_by_id.size(), 2, "Mehmet Ali and we")
	(_scene.get_node("%Guide") as Guide).go_back()
	_walk(12.0)
	check_equal(Office.map.tile_at(Office.me.position), start)


func test_leaving_a_room_that_we_chose_outside_ends_in_the_open_office() -> void:
	await _open("quick")
	var guide: Guide = _scene.get_node("%Guide")
	guide.go_to_zone(_zone("meetingA"))
	_walk(12.0)
	guide._desk = Vector2i(0, 0)
	guide.go_back()
	_walk(12.0)
	check_equal(Office.map.area_at(Office.me.position).id, "openOffice")


func test_a_locked_room_makes_us_knock() -> void:
	await _open("quick", {"lockedRooms": ["meetingA"]})
	var guide: Guide = _scene.get_node("%Guide")
	guide.go_to_zone(_zone("meetingA"))
	_walk(12.0)
	check(Talk.is_waiting and guide.target != null, "knocked")
	Talk.handle_message({"t": "knockEnded", "id": 1.0, "allowed": true, "room": "meetingA"})
	_walk(6.0)
	check_equal(Office.map.zone_at(Office.me.position).id, "meetingA")
	check_equal(Office.me.pose, "sit")


func test_the_way_ends_when_nobody_lets_us_in() -> void:
	await _open("quick", {"lockedRooms": ["meetingA"]})
	var guide: Guide = _scene.get_node("%Guide")
	guide.go_to_zone(_zone("meetingA"))
	_walk(12.0)
	Talk.handle_message({"t": "knockEnded", "id": 1.0, "allowed": false, "room": "meetingA"})
	_walk(1.0)
	check(guide.target == null and not Talk.is_waiting, "gave up")


func test_each_channel_has_its_own_log() -> void:
	await _open("quick")
	var quick: QuickView = _scene.get_node("%Quick")
	check(_log_text().contains("Günaydın"), "old messages are in the first channel")
	Office.handle_message({
		"t": "chat", "from": 2.0, "name": "Ayşe", "scope": "office", "text": "yeni taslak", "channel": "tasarım",
		"at": "2026-12-31T09:41:00Z"})
	Office.handle_message({"t": "chat", "from": 2.0, "name": "Ayşe", "scope": "whisper", "text": "psst", "to": 1.0, "at": ""})
	check(not _log_text().contains("yeni taslak") and not _log_text().contains("psst"), "not here")
	check_equal(quick._unread.get("#tasarım"), 1)
	quick._show_conversation("#tasarım")
	check(_log_text().contains("yeni taslak") and not _log_text().contains("Günaydın"), "here")
	quick.open_whisper(Office.people[2])
	check(_log_text().contains("psst") and quick._unread.is_empty(), "whispers too")
	_scene.show_view("game")
	check(not _log_text().contains("psst"), "the game has its own tabs")
	(_scene.get_node("%Inside") as GameView).corner.show_chat("#tasarım")
	check(_log_text().contains("yeni taslak"), "with the same messages")


func test_the_panels_go_back_to_where_they_were() -> void:
	await _open()
	var chat: Control = _scene.get_node("%Chat")
	var before := chat.get_parent()
	_scene.show_view("quick")
	check(before != chat.get_parent() and (_scene.get_node("%Quick") as Control).is_ancestor_of(chat), "moved")
	check_equal(Settings.view, "quick")
	_scene.show_view("game")
	check_equal(chat.get_parent(), before)


## Someone near us shares their screen, and somebody else watches it.
func _open_with_a_screen(view := "quick", changes := {}) -> Array:
	Voice.page = load("res://tests/test_voice.gd").FakePage.new()
	var players: Array = load_json("res://tests/fixtures/welcome.json")["players"]
	players[1].merge({"voice": "live", "sharing": true, "x": players[0]["x"], "y": players[0]["y"]}, true)
	for player: Dictionary in players.slice(0, 2):
		player.merge(changes, true)
	players[2].merge({"voice": "muted", "watching": 2.0}, true)
	await _open(view, {"players": players, "voice": true})
	Voice.join()
	Voice.handle_report('{"connected":true,"screens":[2]}')
	var quick: QuickView = _scene.get_node("%Quick")
	quick._show_conversation("nearby")
	quick._process(1.0)
	return [quick, quick._stage, Voice.page]


func _texts(root: Node) -> Array:
	return root.find_children("*", "", true, false).filter(
		func(node: Node) -> bool: return (node is Label or node is Button) and (node as Control).is_visible_in_tree()
		).map(func(node: Node) -> String: return node.get("text"))


func test_a_screen_is_offered_and_then_in_the_middle() -> void:
	var opened := await _open_with_a_screen()
	var quick: QuickView = opened[0]
	var stage: ScreenStage = opened[1]
	check(_texts(stage).has("SCREEN_WATCH") and _texts(stage).has(tr("WATCHERS_ONE") % "Mehmet Ali"), "offered")
	check_equal(quick.screen_places()["watched"], null)
	Voice.handle_report('{"watching":2}')
	quick._process(1.0)
	await frames(2)
	check(not _texts(stage).has("SCREEN_WATCH") and _texts(stage).has("1"), "one watches, as far as we know")
	var place: Array = opened[2].screens["watched"]
	check(place[2] > 0.3 and place[3] > 0.2, "in the page")

	stage._open_watchers(stage._strip.get_child(2), Office.people[2])
	check_equal(quick.screen_places()["holes"].size(), 1, "the list can be seen")
	stage._watchers.hide()
	quick._show_conversation("#")
	quick._process(1.0)
	check(quick._docked.visible and not stage.is_visible_in_tree(), "beside the channel")
	quick._show_conversation("nearby")
	stage.size_toggled.emit()
	check(stage.is_big and not quick._right.visible and not quick._tiles.visible, "bigger")
	_scene.show_view("game")
	await frames(2)
	check(opened[2].screens["watched"] != null and opened[2].screens["passive"], "small in the game")


func test_a_screen_out_of_reach_offers_the_way_back() -> void:
	var opened := await _open_with_a_screen()
	Voice.handle_report('{"watching":2}')
	Voice.handle_report('{"screens":[]}')
	(opened[0] as QuickView)._process(1.0)
	check(_texts(opened[1]).has("SCREEN_GO_BACK"), "paused")
	check_equal((opened[0] as QuickView).screen_places()["watched"], null)


func test_our_own_screen_has_a_preview_that_can_be_hidden() -> void:
	var opened := await _open_with_a_screen()
	Voice.handle_report('{"sharing":true,"surface":"window","screenSound":"none"}')
	(opened[0] as QuickView)._process(1.0)
	check(_texts(opened[1]).has(tr("SHARING_WINDOW")) and _texts(opened[1]).has("SCREEN_WATCH"), "both")
	check((opened[0] as QuickView).screen_places()["own"] != null, "in the page")
	opened[1]._hide_preview(true)
	check(_texts(opened[1]).has("SHARE_SHOW"), "hidden")
	check_equal((opened[0] as QuickView).screen_places()["own"], null)


func test_the_quick_view_has_no_game_controls() -> void:
	await _open("quick")
	var inside: GameView = _scene.get_node("%Inside")
	check(not inside.visible and not (_scene.get_node("%Hands") as Control).visible, "none")
	_scene.show_view("game")
	check(inside.visible, "but the game has")


func test_a_screen_hangs_on_the_board_and_opens_large() -> void:
	var opened := await _open_with_a_screen("game", {"x": 88.0, "y": 72.0})
	var inside: GameView = _scene.get_node("%Inside")
	check_equal(Office.map.zone_at(Office.me.position).id, "meetingA")
	check_equal(inside._boards.shown().size(), 1, "on the board of this room")
	var board: ScreenBoards.Board = inside._boards.shown()[0]
	check(board.watch.visible and not board.has_picture(), "offered")
	inside._boards._choose(board)
	check(opened[2].calls.any(func(call: String) -> bool: return call.begins_with("watch 2")), "watches")
	Voice.handle_report('{"watching":2}')
	await frames(2)
	check(inside._stage.visible and not opened[2].screens["passive"], "large at first")
	_key(KEY_ESCAPE)
	await frames(2)
	check(not inside._stage.visible and not inside.menu.visible, "back on the board")
	check(board.has_picture() and not inside._docked.visible, "only there")
	check(opened[2].screens["watched"] != null and opened[2].screens["passive"], "as a thing in the room")
	check(opened[2].screens["holes"].size() >= 2, "with its signs in front")
	inside.menu.open()
	await frames(2)
	check_equal(opened[2].screens["watched"], null, "not over the menu")


func test_a_screen_without_a_board_is_under_the_map() -> void:
	var opened := await _open_with_a_screen("game")
	var inside: GameView = _scene.get_node("%Inside")
	Voice.handle_report('{"watching":2}')
	inside._open_theatre(false)
	await frames(2)
	check(inside._docked.visible and opened[2].screens["watched"] != null, "small")
	Voice.handle_report('{"screens":[]}')
	await frames(2)
	check(_texts(inside._docked).has("SCREEN_GO_BACK"), "paused")


func test_escape_closes_one_thing_after_the_other() -> void:
	await _open()
	var inside: GameView = _scene.get_node("%Inside")
	_key(KEY_ENTER)
	check(inside.corner.is_open(), "the chat")
	await frames(1)
	_key(KEY_ESCAPE)
	check(not inside.corner.is_open() and not inside.menu.visible, "closed")
	_key(KEY_ESCAPE)
	check(inside.menu.visible and inside.is_covered(), "the menu")
	inside.map.open()
	_key(KEY_ESCAPE)
	check(not inside.map.visible and inside.menu.visible, "the map first")
	_key(KEY_ESCAPE)
	check(not inside.menu.visible, "and then the menu")


func test_the_map_walks_us_to_a_room() -> void:
	await _open()
	var inside: GameView = _scene.get_node("%Inside")
	inside.map.open()
	(inside.map._rooms["meetingA"] as Button).pressed.emit()
	check(not inside.map.visible, "closed")
	_walk(12.0)
	check_equal(Office.map.zone_at(Office.me.position).id, "meetingA")


func test_new_messages_are_lines_in_the_corner() -> void:
	await _open()
	var corner := (_scene.get_node("%Inside") as GameView).corner
	check_equal(corner._lines.get_child_count(), 0, "not the old ones")
	for text: String in ["bir", "iki", "üç", "dört"]:
		Office.handle_message({"t": "chat", "from": 2.0, "name": "Ayşe", "scope": "nearby", "text": text, "at": ""})
	check_equal(corner._lines.get_child_count(), 3, "the last ones")


func test_a_click_on_the_wheel_takes_that_choice() -> void:
	await _open()
	var wheel: ActionWheel = _scene.get_node("%Wheel")
	var taken: Array[int] = []
	var actions: Array[Interaction.Action] = []
	for i in 4:
		actions.append(Interaction.Action.new(str(i), Avatar.EMOTES["wave"], func() -> void: taken.append(i)))
	wheel.open(actions, Vector2(400, 300), "Ayşe")
	wheel._middle.scale = Vector2.ONE
	check_equal(wheel._choice_at(Vector2(400, 300)), -1, "nothing in the middle")
	check_equal(wheel._choice_at(Vector2(400, 180)), 0, "above")
	check_equal(wheel._choice_at(Vector2(520, 300)), 1, "right")
	wheel._choose(wheel._choice_at(Vector2(280, 300)))
	check_equal(taken, [3] as Array[int])
	check(not wheel.visible, "closed")
