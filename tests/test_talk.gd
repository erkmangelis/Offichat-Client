extends TestCase
## The new ways of talking, as the client shows them.


func set_up() -> void:
	var welcome: Dictionary = load_json("res://tests/fixtures/welcome.json")
	welcome["lab"] = Talk.FEATURES
	welcome["lockedRooms"] = []
	Office.handle_message(welcome)
	Talk.handle_message(welcome)


func tear_down() -> void:
	Office.leave()


func _tell(message: Dictionary) -> void:
	Office.handle_message(message)
	Talk.handle_message(message)


func _change(index: int, changes: Dictionary) -> void:
	var player: Dictionary = load_json("res://tests/fixtures/welcome.json")["players"][index]
	player.merge(changes, true)
	_tell({"t": "player", "player": player})


func _room() -> OfficeMap.Zone:
	return Office.map.zones.filter(func(zone: OfficeMap.Zone) -> bool: return zone.is_private)[0]


func test_a_locked_room_is_closed_until_somebody_lets_us_in() -> void:
	var room := _room()
	var inside := Vector2i(-1, -1)
	for x in range(room.tiles.position.x, room.tiles.end.x):
		if not Office.map.is_solid(Vector2i(x, room.tiles.end.y - 1)):
			inside = Vector2i(x, room.tiles.end.y - 1)
	Office.me.position = Office.map.center_of(Vector2i(5, 12))
	check(not Office.map.find_path(Office.me.position, inside).is_empty(), "open at first")
	_tell({"t": "rooms", "locked": [room.id]})
	check(Office.map.find_path(Office.me.position, inside).is_empty(), "locked")

	_tell({"t": "knockEnded", "id": float(Office.me.id), "allowed": true, "room": room.id})
	check(not Office.map.find_path(Office.me.position, inside).is_empty(), "let in")
	Office.me.position = Office.map.center_of(inside)
	Talk.close_doors()
	Office.me.position = Office.map.center_of(Vector2i(5, 12))
	Talk.close_doors()
	check(Office.map.find_path(Office.me.position, inside).is_empty(), "only for one visit")
	_tell({"t": "rooms", "locked": []})
	check(not Office.map.find_path(Office.me.position, inside).is_empty(), "open again")


func test_someone_who_knocks_gets_a_row_with_an_answer() -> void:
	var panel := DoorPanel.new()
	tree.root.add_child(panel)
	_tell({"t": "knock", "id": 2.0, "room": _room().id})
	check(panel.visible, "asks us")
	check_equal(panel.find_children("*", "Button", true, false).size(), 2)
	_tell({"t": "knockEnded", "id": 2.0, "allowed": false})
	check(not panel.visible, "they gave up")
	_tell({"t": "knock", "id": 2.0, "bubble": 3.0})
	_tell({"t": "left", "id": 2.0})
	check(not panel.visible, "they left")
	panel.free()


func test_the_panel_offers_only_what_is_switched_on() -> void:
	var panel: TalkPanel = load("res://scenes/ui/talk_panel.tscn").instantiate()
	tree.root.add_child(panel)
	panel._refresh()
	check_equal(panel.get_node("%Reaches").get_child_count(), 5)
	check(not (panel.get_node("%Lab") as Control).visible, "only for admins")
	_tell({"t": "lab", "on": ["channels"]})
	check_equal(panel.get_node("%Reaches").get_child_count(), 1)
	check(not (panel.get_node("%Bubble") as Control).visible, "switched off")
	_change(0, {"admin": true, "channel": "Team", "reach": "channel"})
	check_equal(panel.get_node("%Reaches").get_child_count(), 2, "the channel is a choice while in one")
	check((panel.get_node("%Lab") as Control).visible, "an admin")
	check((panel.get_node("%Switches/channels") as CheckBox).button_pressed, "on")
	check(not (panel.get_node("%Switches/stage") as CheckBox).button_pressed, "off")
	panel.free()


func test_every_way_of_talking_has_a_text() -> void:
	for reach: String in Talk.REACHES.keys() + ["channel"]:
		for key: String in ["REACH_" + reach.to_upper(), "REACH_%s_HINT" % reach.to_upper()]:
			check(tr(key) != key, "no text for %s" % key)
	for feature in Talk.FEATURES:
		check(tr("LAB_" + feature.to_upper()) != "LAB_" + feature.to_upper(), "no text for %s" % feature)


func test_a_call_can_get_more_people() -> void:
	_tell({"t": "call", "state": "active", "with": 2.0, "people": [2.0]})
	check(Office.can_call(), "one more fits")
	_tell({"t": "call", "state": "active", "with": 2.0, "people": [2.0], "inviting": 3.0})
	check(not Office.can_call(), "one at a time")
	_tell({"t": "call", "state": "active", "with": 2.0, "people": [2.0, 3.0]})
	check_equal(Office.call_people.size(), 2)
	_tell({"t": "lab", "on": []})
	check(not Office.can_call(), "switched off")
	_tell({"t": "call", "state": "ended", "with": 2.0})
	check(Office.can_call(), "a normal call")


func test_the_stage_belongs_to_the_area_around_it() -> void:
	var stage: OfficeMap.Zone = Office.map.zones.filter(
		func(zone: OfficeMap.Zone) -> bool: return zone.stage_of != "")[0]
	var on_it := Office.map.center_of(stage.tiles.position)
	check_equal(Office.map.zone_at(on_it).id, "stage")
	check_equal(Office.map.area_at(on_it).id, stage.stage_of)
