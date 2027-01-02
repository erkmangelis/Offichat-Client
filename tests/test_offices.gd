extends TestCase
## The street, roles, invitations, and the rules of the office editor.

const _FIXTURE := "res://tests/fixtures/welcome.json"

var _node: Node


func tear_down() -> void:
	if _node != null:
		_node.free()
	Offices.forget()
	Office.leave()


func _role(kind: String, rights: Array = [], name := "") -> Dictionary:
	return {"id": 3, "kind": kind, "name": name, "rights": rights}


func _office(id: int, role: Variant) -> Dictionary:
	return {
		"id": id, "name": "Kuzey", "topic": "", "entry": "ask", "members": 2, "layoutVersion": 4, "role": role,
		"waiting": 1}


func _street() -> Dictionary:
	return {
		"offices": [{"office": _office(7, _role("owner")), "people": []}],
		"requests": [
			{"officeId": 8, "name": "Güney", "state": "waiting"}, {"officeId": 9, "name": "Batı", "state": "declined"}],
		"mayOpen": 2,
		"me": {"playerId": 1, "displayName": "Erkman", "appearance": _look()}}


func _look() -> Dictionary:
	return load_json(_FIXTURE)["players"][0]["appearance"]


func _draft() -> LayoutDraft:
	return LayoutDraft.new(load_json(_FIXTURE)["map"])


func _add(node: Node) -> void:
	_node = node
	tree.root.add_child(node)


func test_an_owner_may_do_everything_and_others_what_their_role_says() -> void:
	var owner := OfficeInfo.Role.from_message(_role("owner"))
	var member := OfficeInfo.Role.from_message(_role("member", ["invite"]))
	check(owner.may("editOffice"), "the owner edits")
	check(member.may("invite"), "the member invites")
	check(not member.may("editOffice"), "the member doesn't edit")
	check(owner.is_above(member), "the owner hands out the member's role")
	check(not member.is_above(owner), "nobody hands out the owner's role")
	check(not member.is_above(OfficeInfo.Role.from_message(_role("custom", ["moderate"]))), "nobody gives what they lack")
	check_equal(OfficeInfo.Role.from_message(_role("custom", [], "Takım lideri")).title(), "Takım lideri")


func test_the_street_lists_offices_and_requests() -> void:
	Offices.read_street(_street())
	check_equal(Offices.street.size(), 1)
	check_equal(Offices.find(7).layout_version, 4)
	check(Offices.find(7).is_owner(), "we own it")
	check(Offices.find(99) == null, "an unknown office")
	check_equal(Offices.asked.map(func(asked: Offices.Asked) -> bool: return asked.is_declined), [false, true])
	check_equal(Offices.may_open, 2)
	check_equal(Offices.me_name, "Erkman")


func test_codes_are_read_from_whatever_people_paste() -> void:
	for text: String in [
		" kuz-yh4ec9 ", "https://offichat.example/i/KUZ-YH4EC9", "https://offichat.example/i/kuz-yh4ec9/",
		"https://offichat.example/?invite=KUZ-YH4EC9&x=1"]:
		check_equal(Offices.clean_code(text), "KUZ-YH4EC9", text)


func test_every_text_has_both_languages() -> void:
	var file := FileAccess.open("res://locale/strings.csv", FileAccess.READ)
	if file == null:
		return
	var seen := {}
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() < 2:
			continue
		check(line.size() == 3 and line[1] != "" and line[2] != "", "%s lacks a language" % line[0])
		check(not seen.has(line[0]), "%s is there twice" % line[0])
		seen[line[0]] = true


func test_the_office_hears_about_itself() -> void:
	var welcome: Dictionary = load_json(_FIXTURE)
	welcome["office"] = _office(7, _role("member"))
	Office.handle_message(welcome)
	check_equal(Office.title(), "Kuzey")
	check(not Office.may("answerRequests"), "a member doesn't answer")
	Office.handle_message({"t": "office", "office": _office(7, _role("custom", ["answerRequests"]))})
	check(Office.may("answerRequests"), "the new role counts at once")
	Office.handle_message({"t": "requests", "waiting": [{"id": 5, "name": "Can", "note": "", "appearance": _look()}]})
	check_equal(Office.requests[0].name, "Can")


func test_a_new_layout_moves_people_where_the_server_says() -> void:
	var welcome: Dictionary = load_json(_FIXTURE)
	welcome["office"] = _office(7, _role("owner"))
	Office.handle_message(welcome)
	var scene: Node = load("res://scenes/office/office.tscn").instantiate()
	_add(scene)
	await frames(2)
	var draft := _draft()
	var place := Vector2i(3, 14)
	for item in draft.items.duplicate():
		if draft.rect_of_item(item).has_point(place) and not LayoutDraft.FLAT.has(item["type"]):
			draft.remove(item)
	Office.handle_message({
		"t": "layout", "layoutVersion": 5, "map": draft.to_map(),
		"places": [{"id": 1, "x": 56.0, "y": 232.0, "facing": "down", "pose": "idle"}]})
	await frames(2)
	check_equal(Office.info.layout_version, 5)
	check_equal(Office.me.position, Vector2(56, 232))


func test_an_unchanged_layout_stays_the_same() -> void:
	var map: Dictionary = load_json(_FIXTURE)["map"]
	var layout := LayoutDraft.new(map).to_layout()
	check_equal(layout["rows"].size(), map["rows"].size())
	check_equal(layout["objects"].size(), map["objects"].size())
	check_equal(layout["zones"].size(), map["zones"].size(), "zones with the stage")


func test_things_need_free_floor() -> void:
	var draft := _draft()
	var count := draft.items.size()
	check(draft.place("desk", Vector2i(0, 12), "down").is_empty(), "not on the outer wall")
	check(draft.place("desk", Vector2i(10, 30), "down").is_empty(), "not on the street")
	var spot := _free(draft, "desk")
	var desk := draft.place("desk", spot, "down")
	check(not desk.is_empty(), "on the floor")
	check(draft.place("desk", spot, "down").is_empty(), "not on another desk")
	check(is_same(draft.item_at(spot), desk), "it is found there")
	check(not draft.paint(spot, LayoutDraft.WALL), "no wall through a desk")
	draft.undo()
	check_equal(draft.items.size(), count, "things after undo")
	check(not draft.can_undo(), "nothing else to undo")


func test_walls_are_built_inside_only() -> void:
	var draft := _draft()
	var spot := _free(draft, "desk")
	check(draft.paint(spot, LayoutDraft.WALL), "inside")
	check_equal(draft.tile_at(spot), LayoutDraft.WALL)
	check(not draft.fits("desk", spot), "nothing stands in a wall")
	check(not draft.paint(Vector2i(0, 5), "."), "the outer wall stays")
	check(not draft.paint(Vector2i(5, 30), "."), "the street stays")


func test_the_door_stays() -> void:
	var draft := _draft()
	for item in draft.items:
		if item["type"] == "door":
			check(draft.item_at(Vector2i(item["x"], item["y"])).is_empty(), "the door can't be picked up")


func test_private_rooms_keep_apart() -> void:
	var draft := _draft()
	var room := draft.add_room(Rect2i(2, 2, 4, 3), "Köşe")
	check(not room.is_empty(), "a room in a room")
	check(not draft.set_private(room, true), "not private within a private one")
	draft.resize_room(room, Rect2i(2, 11, 4, 3))
	check(draft.set_private(room, true), "private on its own")
	check(not draft.resize_room(room, Rect2i(2, 2, 4, 3)), "and it can't grow into another")
	check(not draft.room_fits(Rect2i(2, 11, 1, 3), false), "a room has a size")
	draft.rename_room(room, "  Tasarım  ")
	check_equal(LayoutDraft.title_of(room), "Tasarım")


func test_a_closed_door_is_noticed() -> void:
	var draft := _draft()
	check(LayoutDraft.can_be_entered(OfficeMap.from_message(draft.to_map()), draft.arrivals()), "open at first")
	for x in range(1, 30):
		while not draft.item_at(Vector2i(x, 25)).is_empty():
			draft.remove(draft.item_at(Vector2i(x, 25)))
		draft.paint(Vector2i(x, 25), LayoutDraft.WALL)
	check(not LayoutDraft.can_be_entered(OfficeMap.from_message(draft.to_map()), draft.arrivals()), "a wall across")


func test_the_street_has_a_door_for_our_office() -> void:
	Offices.read_street(_street())
	Offices._maps["7/4"] = load_json(_FIXTURE)["map"]
	var page := StreetPage.new()
	_add(page)
	await frames(3)
	check(page.front_of(7) != null, "our office has a door")


func test_the_editor_opens() -> void:
	var draft := _draft()
	var canvas := EditorCanvas.new()
	canvas.draft = draft
	_add(canvas)
	await frames(2)
	draft.place("desk", _free(draft, "desk"), "down")
	await frames(1)


func _free(draft: LayoutDraft, type: String) -> Vector2i:
	for y in draft.size.y:
		for x in draft.size.x:
			if draft.fits(type, Vector2i(x, y)):
				return Vector2i(x, y)
	return Vector2i.ZERO
