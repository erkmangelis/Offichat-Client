extends TestCase
## How the office and its people are drawn: the hour, the windows, looks and movements.


func _map() -> OfficeMap:
	return OfficeMap.from_message(load_json("res://tests/fixtures/welcome.json")["map"])


func test_shadows_turn_from_left_to_right_during_the_day() -> void:
	# It is in the east in the morning, so shadows fall to the left.
	check(Daylight.at(8.0).shift.x < -1.0, "morning")
	check(absf(Daylight.at(13.0).shift.x) < 0.01, "noon")
	check(Daylight.at(18.0).shift.x > 1.0, "evening")
	check(Daylight.at(13.0).strength > 0.9, "shadows are clear at noon")
	check_equal(Daylight.at(13.0).lamps, 0.0)
	check_equal(Daylight.at(1.0).lamps, 1.0)
	check(Daylight.at(1.0).strength < 0.5, "the moon is faint")


func test_days_are_longer_in_summer() -> void:
	var evening := 19.5
	check(Daylight.at(evening, 172.0).height > 0.0, "the sun is up in June")
	check(Daylight.at(evening, 355.0).height < 0.0, "and down in December")


func test_light_changes_without_jumps() -> void:
	var before := Daylight.at(0.0)
	for minute in range(1, 24 * 60):
		var now := Daylight.at(minute / 60.0)
		for color: Array in [[before.inside, now.inside], [before.sky_top, now.sky_top]]:
			check((color[0] as Color).is_equal_approx(color[1]) or _distance(color[0], color[1]) < 0.06, "at minute %d" % minute)
		check(absf(before.strength - now.strength) < 0.05, "strength at minute %d" % minute)
		before = now


func _distance(a: Color, b: Color) -> float:
	return maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), absf(a.b - b.b))


func test_windows_are_in_outer_walls_and_not_behind_tall_things() -> void:
	var map := _map()
	var panes := OfficeWindows.find(map)
	for side: String in ["back", "left", "right"]:
		check(panes.any(func(pane: OfficeWindows.Pane) -> bool: return pane.side == side), "one at the " + side)
	for item in map.items:
		if item.type != "whiteboard":
			continue
		for pane in panes:
			if pane.side == "back":
				var columns := Rect2(item.tiles.position.x * 16.0, -100, item.tiles.size.x * 16.0, 200)
				check(not pane.area.intersects(columns), "no window behind a whiteboard")


func test_daylight_comes_through_the_windows() -> void:
	var map := _map()
	var windows := WindowLight.new(map, OfficeWindows.find(map))
	var morning := Daylight.at(9.0)
	var noon := Daylight.at(13.0)
	# The open office has windows at the left.
	var near := map.center_of(Vector2i(2, 14))
	check(windows.shift_at(near, noon).x > 0.3, "away from the left wall")
	check(windows.shift_at(near, morning).x > 0.0, "and also when the sun is on the other side")
	check(windows.clarity_at(near) > windows.clarity_at(map.center_of(Vector2i(20, 14))), "softer deeper in the room")
	check(windows.shift_at(map.center_of(Vector2i(17, 7)), noon).y > 0.3, "away from the back wall")
	check_equal(windows.shift_at(map.center_of(Vector2i(20, 29)), noon), noon.shift)
	# Walking past windows turns a shadow, but not at once.
	var before := windows.shift_at(map.center_of(Vector2i(1, 7)), noon)
	for x in range(25, 180):
		var now := windows.shift_at(Vector2(x, 120), noon)
		check(x == 25 or before.distance_to(now) < 0.12, "at %d" % x)
		before = now


func test_lamps_cast_shadows_away_from_them() -> void:
	var map := OfficeMap.from_message({
		"tileSize": 16, "rows": ["##########", "#...#....#", "#...#....#", "##########"],
		"zones": [{"id": "a", "name": "A", "x": 5, "y": 1, "width": 4, "height": 2, "private": true}],
		"objectTypes": {"lamp": {"width": 1, "height": 1, "solid": true, "seat": false}},
		"objects": [{"type": "lamp", "x": 1, "y": 1, "facing": "down"}]})
	var lights := IndoorLight.find(map)
	check_equal(lights.size(), 2)
	var lamp := lights[0]
	var beside := map.center_of(Vector2i(3, 1))
	check_equal(lamp.darkness_at(beside), 0.0)
	lamp.brightness = 1.0
	check(lamp.darkness_at(beside) > 0.1, "a shadow when it is on")
	check(lamp.darkness_at(beside) < lamp.darkness_at(map.center_of(Vector2i(2, 1))), "fainter farther away")
	check(lamp.shift_at(beside).x > 0.2, "away from the lamp")
	check_equal(lamp.darkness_at(map.center_of(Vector2i(6, 1))), 0.0)
	var ceiling := lights[1]
	check(ceiling.shift_at(map.center_of(Vector2i(5, 1))).x < 0.0, "left of the middle")
	check(ceiling.shift_at(map.center_of(Vector2i(8, 1))).x > 0.0, "right of the middle")


func test_furniture_has_a_shape_for_its_shadow() -> void:
	for file in DirAccess.get_files_at("res://assets/furniture"):
		var thing := file.get_basename()
		if file.ends_with(".png") and thing not in ["rug", "doormat"]:
			check(ResourceLoader.exists("res://assets/shadows/%s.png" % thing), "no shape for %s" % thing)


func test_every_choice_of_a_look_has_a_sheet_with_every_movement() -> void:
	var look := Look.new()
	var end := AvatarSprite.region("seated_think", 0, 3).end
	for choice: Array in [["outfit", Look.OUTFITS.size()], ["hair_style", Look.HAIR_STYLES.size()], ["accessory", Look.ACCESSORIES.size()]]:
		for i: int in choice[1]:
			look.set(choice[0], i)
			for sheet in look.sheets():
				if sheet != null:
					check(Rect2(Vector2.ZERO, sheet.get_size()).encloses(Rect2(Vector2.ZERO, end)), "%s %d" % [choice[0], i])


func test_every_look_has_a_portrait() -> void:
	for choice: Array in [["outfit", Look.OUTFITS.size()], ["hair_style", Look.HAIR_STYLES.size()], ["accessory", Look.ACCESSORIES.size()]]:
		var seen: Array[PackedByteArray] = []
		for i: int in choice[1]:
			var look := Look.new()
			look.set(choice[0], i)
			var picture := Portrait.of(look)
			check_equal(picture.get_size(), Vector2(Portrait.SIDE, Portrait.SIDE))
			check(picture.get_image().get_data() not in seen, "%s %d looks like another" % [choice[0], i])
			seen.append(picture.get_image().get_data())
	check(Portrait.of(Look.new()) == Portrait.of(Look.new()), "drawn once for each look")
	check(Portrait.of(null) != null and Portrait.rounded(null) != null, "somebody who left")


func test_a_look_from_an_older_server_gets_the_first_clothes() -> void:
	var look := Look.from_message({"skin": 1, "hairStyle": 2, "hair": 3, "shirt": 4, "pants": 5})
	check_equal(look.outfit, 0)
	check_equal(look.accessory, 0)
	check_equal(Look.from_message(look.to_message()).to_message(), look.to_message())


func test_people_type_at_a_desk_and_react_with_their_body() -> void:
	Office.handle_message(load_json("res://tests/fixtures/welcome.json"))
	var scene: Node = load("res://scenes/office/office.tscn").instantiate()
	tree.root.add_child(scene)
	await frames(2)
	var avatar: Avatar = scene._avatars[2]
	var ayse := avatar.person
	var sprite: AvatarSprite = avatar.get_node("%Sprite")
	avatar.show_emote("thumbsUp")
	check_equal(sprite._animation_now(), "thumb")
	ayse.position = Office.map.center_of(Vector2i(3, 14))
	ayse.facing = "up"
	ayse.pose = "sit"
	await frames(2)
	check_equal(sprite._animation_now(), "type")
	ayse.pose = "walk"
	await frames(2)
	check_equal(sprite._animation_now(), "walk")
	scene.free()
	Office.leave()
