extends TestCase
## The pet of the office. In the fixture we are 1, and Ayşe (2) and Mehmet Ali (3) are in the office.

const _SCENE := "res://scenes/office/office.tscn"

var _node: Node


func tear_down() -> void:
	if _node != null:
		_node.free()
	Voice.leave()
	Voice.page = null
	Settings.view = "game"
	Office.leave()


func _place(at: Vector2, doing := "resting", with := 0) -> Dictionary:
	var result := {"x": at.x, "y": at.y, "facing": "down", "pose": "sit", "doing": doing}
	if with != 0:
		result["with"] = float(with)
	return result


func _mochi(at := Vector2(40, 40)) -> Dictionary:
	return {
		"kind": "fox", "coat": 1.0, "name": "Mochi", "basket": {"x": 3.0, "y": 4.0}, "bowl": {"x": 5.0, "y": 4.0},
		"place": _place(at)}


func _open(may_edit := false) -> void:
	var welcome: Dictionary = load_json("res://tests/fixtures/welcome.json")
	welcome["pet"] = _mochi()
	welcome["office"] = {
		"id": 7, "name": "Kuzey", "layoutVersion": 1, "handsOutDesks": false,
		"role": {"id": 3, "kind": "member", "name": "", "rights": ["editOffice"] if may_edit else []}}
	Office.handle_message(welcome)
	_node = load(_SCENE).instantiate()
	tree.root.add_child(_node)
	await frames(2)
	(_node.get_node("%Walker") as Walker).stop()
	Office.me.pose = "idle"


func _card() -> PetCard:
	return _node._pet_card


func _move(at: Vector2, doing := "resting", with := 0) -> void:
	Office.handle_message({"t": "petMoved", "place": _place(at, doing, with)})
	_card()._process(1.0)


func test_it_comes_with_the_office() -> void:
	await _open()
	check_equal([Office.pet.kind, Office.pet.coat, Office.pet.name], ["fox", 1, "Mochi"])
	check_equal(Office.pet.bowl, Vector2i(5, 4))
	check(_node._pet_view != null, "on the map")
	var button: PetButton = (_node.get_node("%Inside") as GameView).pet_button
	check(button.visible, "the button")
	check_equal(button.text, "Mochi · " + tr("PET_IS_RESTING"))
	Office.handle_message({"t": "pet"})
	check(Office.pet == null and _node._pet_view == null and not button.visible, "gone")


func test_an_office_without_a_pet() -> void:
	Office.handle_message(load_json("res://tests/fixtures/welcome.json"))
	check(Office.pet == null and not PetCard.is_near(), "no pet")


func test_what_it_is_up_to() -> void:
	await _open()
	_move(Vector2(40, 40), "visiting", 2)
	check_equal(Office.pet.describe(), tr("PET_IS_VISITING") % Office.people[2].display_name)
	_move(Vector2(40, 40), "visiting", 1)
	check_equal(Office.pet.describe(), tr("PET_IS_VISITING_YOU"))
	_move(Vector2(40, 40), "dancing")
	check_equal(Office.pet.describe(), "", "a newer server")


func test_every_word_is_there() -> void:
	for kind in Pet.COATS:
		for coat in Pet.COATS[kind].size():
			check(not Pet.coat_title(kind, coat).begins_with("PET_"), "%s %d" % [kind, coat])
			check(ResourceLoader.exists("res://assets/pets/%s_%d.png" % [kind, coat]), "its picture")
		check(not Pet.kind_title(kind).begins_with("PET_"), kind)
	for doing in ["SLEEPING", "WANDERING", "RESTING", "EATING", "PLAYING", "STAYING", "VISITING", "GREETING",
			"FOLLOWING", "LOVED", "VISITING_YOU", "GREETING_YOU", "FOLLOWING_YOU", "LOVED_YOU"]:
		check(tr("PET_IS_" + doing) != "PET_IS_" + doing, doing)


func test_the_card_opens_when_we_come_to_it() -> void:
	await _open()
	_move(Office.me.position + Vector2(20, 0))
	check(not _card().visible, "not when it comes to us")
	_card().visit()
	_card()._process(1.0)
	check(_card().visible, "when we want to see it")
	check(_card().is_wanted(), "E is for the pet")
	check(not _card()._settings.visible, "not ours to change")
	_move(Office.me.position + Vector2(20, 0), "following", 1)
	check_equal(_card()._call.text, "PET_STAY")
	_move(Office.me.position + Vector2(300, 0))
	check(not _card().visible and not _card().is_wanted(), "it went away")


func test_going_to_it() -> void:
	await _open()
	_move(Office.map.center_of(Vector2i(8, 9)))
	Office.me.position = Office.map.center_of(Vector2i(3, 14))
	_card().visit()
	check((_node.get_node("%Walker") as Walker).is_walking(), "on the way")


func test_e_strokes_it() -> void:
	await _open()
	var interaction: Interaction = _node.find_children("*", "Interaction", true, false)[0]
	_move(Office.me.position + Vector2(300, 0))
	check_equal(interaction._pet_action(), null, "too far")
	_move(Office.me.position + Vector2(16, 0))
	check(interaction._pet_action() != null, "near")


func test_choosing_one() -> void:
	var tab := PetTab.new(null)
	_node = tab
	tree.root.add_child(tab)
	check(tab._save.disabled, "without a name")
	tab._wanted.name = "Pati"
	tab._refresh_save()
	check(not tab._save.disabled, "ready")
	check_equal(tab._save.text, "PET_BRING_HOME")
	(tab._kinds.get_child(2) as PickCard).picked.emit()
	check_equal(tab._wanted.kind, "fox")
	check_equal(tab._coats.get_child_count(), 3)
