extends TestCase
## Desks that belong to somebody. In the fixture we are 1, and Ayşe (2) and Mehmet Ali (3) are in the office.

const _SCENE := "res://scenes/office/office.tscn"
const _MINE := Vector2i(3, 13)
const _THEIRS := Vector2i(7, 13)
const _SHARED := Vector2i(11, 13)
const _FREE := Vector2i(17, 13)

var _node: Node


func tear_down() -> void:
	if _node != null:
		_node.free()
	Voice.leave()
	Voice.page = null
	Settings.view = "game"
	Office.leave()


func _look() -> Dictionary:
	return {"top": "walnut", "screen": "two", "chair": "teal", "things": ["plant", null, "duck", "snowGlobe"]}


func _owner(id: int, name: String) -> Dictionary:
	return {
		"id": id, "displayName": name, "statusMessage": "Tatilde", "lastSeen": "2027-01-01T10:00:00.123Z",
		"appearance": load_json("res://tests/fixtures/welcome.json")["players"][0]["appearance"]}


func _desks(has_mine := true) -> Array:
	var result := [
		{"x": 7.0, "y": 13.0, "owner": _owner(9, "Deniz"), "look": _look(), "notes": [1.0]}, {"x": 11.0, "y": 13.0}]
	if has_mine:
		result.append({"x": 3.0, "y": 13.0, "owner": _owner(1, "Erkman"), "look": _look(), "notes": [0.0, 2.0]})
	return result


func _welcome(has_mine := true, rights := ["claimDesk"], hands_out := false) -> void:
	var welcome: Dictionary = load_json("res://tests/fixtures/welcome.json")
	welcome["office"] = {
		"id": 7, "name": "Kuzey", "layoutVersion": 1, "handsOutDesks": hands_out,
		"role": {"id": 3, "kind": "member", "name": "", "rights": rights}}
	welcome["desks"] = _desks(has_mine)
	Office.handle_message(welcome)


func _open(has_mine := true, view := "game") -> void:
	_welcome(has_mine)
	Settings.view = view
	_node = load(_SCENE).instantiate()
	tree.root.add_child(_node)
	await frames(2)


func _desk(tile: Vector2i) -> Desk:
	return Office.desks.filter(func(desk: Desk) -> bool: return desk.tile() == tile)[0]


func _stand_at(tile: Vector2i) -> void:
	(_node.get_node("%Walker") as Walker).stop()
	Office.me.pose = "idle"
	Office.me.position = Office.map.center_of(tile + Vector2i(1, 1))
	_card()._process(1.0)


func _card() -> DeskCard:
	return _node._desk_card


func _texts(node: Node) -> String:
	var result := ""
	for child in node.find_children("*", "", true, false):
		if child is Label or child is Button:
			result += child.text + "|"
	return result


func test_desks_come_from_the_map_and_the_server() -> void:
	_welcome()
	check_equal(Office.desks.size(), Office.map.items.filter(
		func(item: OfficeMap.Item) -> bool: return item.type == "desk").size())
	check_equal(Office.my_desk().tile(), _MINE)
	check_equal(Office.my_desk().notes, [0, 2] as Array[int])
	check_equal(_desk(_THEIRS).owner_name, "Deniz")
	check(_desk(_SHARED).is_shared and not _desk(_SHARED).is_free(), "for everyone")
	check(_desk(_FREE).is_free(), "free")
	check_equal(Office.desk_of_seat(Vector2i(7, 14)).tile(), _THEIRS)
	check_equal(Office.desk_of_seat(Vector2i(8, 4)), null)
	Office.handle_message({"t": "desks", "desks": []})
	check_equal(Office.my_desk(), null)


func test_an_old_server_has_no_desks_to_take() -> void:
	Office.handle_message(load_json("res://tests/fixtures/welcome.json"))
	check(not Office.has_desks and not Office.may_claim_desk(), "nothing to take")


func test_who_may_take_a_desk() -> void:
	_welcome(false, [])
	check(not Office.may_claim_desk(), "a guest")
	_welcome(false)
	check(Office.may_claim_desk(), "a member")
	_welcome(false, ["claimDesk"], true)
	check(not Office.may_claim_desk(), "where others hand them out")
	_welcome(false, ["editOffice"], true)
	check(Office.may_claim_desk(), "whoever hands them out")


func test_a_look_goes_there_and_back() -> void:
	var look := DeskLook.from_message(_look())
	check_equal(look.to_message(), _look())
	check(look.equals(look.copy()), "a copy is the same")
	check_equal(DeskLook.from_message({"top": "gold", "things": ["unicorn"]}).to_message(), DeskLook.new().to_message())
	for i in 10:
		var surprise := DeskLook.surprise()
		check(surprise.equals(DeskLook.from_message(surprise.to_message())), "a surprise is a look")


func test_there_is_a_picture_and_a_name_for_everything() -> void:
	for top in DeskLook.TOPS:
		check(tr("DESK_TOP_" + top.to_upper()) != "DESK_TOP_" + top.to_upper(), top)
		for screen in DeskLook.SCREENS:
			check(ResourceLoader.exists("res://assets/desks/top_%s_%s.png" % [top, screen]), top + screen)
	for chair in DeskLook.CHAIRS:
		for facing: String in ["up", "down", "left", "right"]:
			check(ResourceLoader.exists("res://assets/desks/chair_%s_%s.png" % [chair, facing]), chair + facing)
	for thing in DeskLook.THINGS:
		var key := "THING_" + thing.to_snake_case().to_upper()
		check(tr(key) != key and DeskArt.icon(thing).get_width() > 4, thing)


func test_nobody_sits_at_somebody_elses_desk() -> void:
	await _open()
	check(Walker.is_taken(Vector2i(7, 14)), "theirs")
	check(not Walker.is_taken(Vector2i(3, 14)), "ours")
	check(not Walker.is_taken(Vector2i(11, 14)), "everyone's")
	_stand_at(_THEIRS)
	check(Walker.seat_near() != Vector2i(7, 14), "the key doesn't offer it")


func test_the_card_says_whose_desk_it_is() -> void:
	await _open()
	_stand_at(_THEIRS)
	check(_card().visible and _texts(_card()).contains("Deniz"), "their name")
	check_equal(_card().action().label, tr("DESK_WRITE"))
	_stand_at(_SHARED)
	check(_texts(_card()).contains(tr("DESK_SHARED")), "for everyone")
	_stand_at(_FREE)
	check(_texts(_card()).contains("DESK_MOVE"), "we can move")
	check_equal(_card().action(), null)
	_stand_at(_MINE)
	check(_texts(_card()).contains(DeskCard.describe_notes("DESK_READ", 2)), "our notes")
	_card().close()
	check(not _card().visible, "closed")
	_card()._process(1.0)
	check(not _card().visible, "and stays so")
	_card().open()
	check(_card().visible, "open again")


func test_the_key_takes_a_free_desk() -> void:
	await _open(false)
	_stand_at(_FREE)
	check_equal((_node.get_node("%Interaction") as Interaction).best().label, tr("DESK_CLAIM"))
	_card()._shows = DeskCard._CLAIMED
	var data := _desks(false)
	data.append({"x": 17.0, "y": 13.0, "owner": _owner(1, "Erkman"), "look": _look(), "notes": []})
	Office.handle_message({"t": "desks", "desks": data})
	check_equal(Office.my_desk().tile(), _FREE)
	check((_node.get_node("%MapView") as MapView)._plates.get_children().any(
		func(plate: Label) -> bool: return plate.text == "Erkman"), "a name on the floor")


func test_notes_are_written_and_read() -> void:
	await _open()
	_stand_at(_THEIRS)
	_card().write()
	_card()._field.text = "Selam"
	_card()._field.text_changed.emit("Selam")
	Office.handle_message({"t": "desks", "desks": _desks()})
	check_equal(_card()._draft, "Selam", "what we write survives")
	_stand_at(_MINE)
	_card().show_notes([{
		"id": 4.0, "text": "Kaktüsü sula", "color": 2.0, "at": "2027-01-01T10:00:00Z", "from": _owner(9, "Deniz")}])
	check(_texts(_card()).contains("Kaktüsü sula"), "the note")


func test_the_way_to_our_desk() -> void:
	await _open()
	var button: DeskButton = (_node.get_node("%Inside") as GameView).desk_button
	check_equal(button.text, DeskCard.describe_notes("DESK_MINE", 2))
	button._choose()
	check((_node.get_node("%Walker") as Walker).is_walking(), "on the way")
	Office.handle_message({"t": "desks", "desks": _desks(false)})
	check_equal(button.text, tr("DESK_FIND"))
	_node._is_quick = false
	_node.show_view("quick")
	check_equal(_card().get_parent().get_parent(), (_node.get_node("%Quick") as QuickView).desk_slot)


func test_decorating_with_presets() -> void:
	_welcome()
	var editor := DeskEditor.new()
	editor.office = 7
	editor.start = Office.my_desk().look
	_node = editor
	tree.root.add_child(editor)
	check_equal(editor._place, 1, "the first empty place")
	editor.draft.things[1] = "cat"
	check_equal(Office.my_desk().look.things[1], "", "nobody sees it yet")
	editor.read_presets([{"slot": 1.0, "name": "Oyun", "look": DeskLook.new().to_message()}])
	check_equal(editor._slots.get_child_count(), 3)
	var card: PickCard = editor._slots.get_child(1).get_child(0)
	check(not card.is_on, "another look")
	card.picked.emit()
	check(editor.draft.equals(DeskLook.new()), "on the desk at once")
	check((editor._slots.get_child(1).get_child(0) as PickCard).is_on, "it shows which one")
	editor.draft.top = "dark"
	check((editor.presets[1]["look"] as DeskLook).top == "oak", "the preset stays as it was")


func test_days_have_names() -> void:
	var now := 1798900000
	check_equal(Moment.describe_day(now, now), tr("DAY_TODAY"))
	check_equal(Moment.describe_day(now - 86400, now), tr("DAY_YESTERDAY"))
	check_equal(Moment.describe_day(now - 3 * 86400, now), tr("DAY_3"))
	check(Moment.describe_day(now - 20 * 86400, now).ends_with(".2026"), "a date")


func test_the_desks_page_lists_every_desk() -> void:
	_welcome()
	var members := [{"person": _owner(1, "Erkman")}, {"person": _owner(9, "Deniz")}, {"person": _owner(5, "Can")}]
	var page := DesksTab.new(members)
	_node = page
	tree.root.add_child(page)
	page.show_desks(load_json("res://tests/fixtures/welcome.json")["map"], _desks(), false)
	check_equal(page._list.get_child_count(), Office.desks.size() + 3)
	var choices := page.find_children("*", "OptionButton", true, false)
	check_equal((choices[0] as OptionButton).item_count, 3, "free, for everyone, and who has none")
	var asked := []
	page.change_requested.connect(func(_method: int, path: String, body: Variant) -> void: asked.append([path, body]))
	(choices[-1] as OptionButton).item_selected.emit(2)
	check_equal(asked[0][1], {"owner": 5, "shared": false})
