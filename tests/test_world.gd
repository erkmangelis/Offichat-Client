extends TestCase
## How the office and its people are drawn: the hour, the windows, looks and movements.


func _map() -> OfficeMap:
	return OfficeMap.from_message(load_json("res://tests/fixtures/welcome.json")["map"])


func test_the_sun_moves_from_right_to_left_during_the_day() -> void:
	# It is in the east in the morning, so its light falls to the left.
	check(Daylight.at(8.0).shift.x < -1.0, "morning")
	check(absf(Daylight.at(13.0).shift.x) < 0.01, "noon")
	check(Daylight.at(18.0).shift.x > 1.0, "evening")
	check(Daylight.at(13.0).strength > 0.9, "the sun is strong at noon")
	check_equal(Daylight.at(13.0).lamps, 0.0)
	check_equal(Daylight.at(1.0).lamps, 1.0)
	check(Daylight.at(1.0).is_moon, "the moon shines at night")


func test_days_are_longer_in_summer() -> void:
	var evening := 19.5
	check(Daylight.at(evening, 172.0).height > 0.0, "the sun is up in June")
	check(Daylight.at(evening, 355.0).height < 0.0, "and down in December")


func test_light_changes_without_jumps() -> void:
	var before := Daylight.at(0.0)
	for minute in range(1, 24 * 60):
		var now := Daylight.at(minute / 60.0)
		for color: Array in [[before.inside, now.inside], [before.beam, now.beam], [before.sky_top, now.sky_top]]:
			check((color[0] as Color).is_equal_approx(color[1]) or _distance(color[0], color[1]) < 0.06, "at minute %d" % minute)
		check(absf(before.strength - now.strength) < 0.05, "strength at minute %d" % minute)
		before = now


func _distance(a: Color, b: Color) -> float:
	return maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), absf(a.b - b.b))


func test_windows_are_in_outer_walls_and_not_behind_tall_things() -> void:
	var map := _map()
	var panes := OfficeWindows.find(map)
	for side: String in ["back", "left", "right", "roof"]:
		check(panes.any(func(pane: OfficeWindows.Pane) -> bool: return pane.side == side), "one at the " + side)
	for item in map.items:
		if item.type != "whiteboard":
			continue
		for pane in panes:
			if pane.side == "back":
				var columns := Rect2(item.tiles.position.x * 16.0, -100, item.tiles.size.x * 16.0, 200)
				check(not pane.area.intersects(columns), "no window behind a whiteboard")


func test_light_stays_in_its_room() -> void:
	var panes := OfficeWindows.find(_map())
	for hour: float in [7.5, 10.0, 13.0, 16.0, 18.5]:
		for pane in panes:
			for patch in RoomLight.patches(pane, Daylight.at(hour)):
				for corner in patch:
					check(pane.room.grow_side(SIDE_TOP, 41.0).grow(0.1).has_point(corner), "%s at %s" % [pane.side, hour])


func test_side_windows_only_let_the_sun_in_when_it_is_there() -> void:
	for pane in OfficeWindows.find(_map()):
		if pane.side == "left":
			check(RoomLight.patches(pane, Daylight.at(8.5)).is_empty(), "no morning sun from the west")
			check(not RoomLight.patches(pane, Daylight.at(17.5)).is_empty(), "evening sun from the west")


func test_every_choice_of_a_look_has_a_sheet_with_every_movement() -> void:
	var look := Look.new()
	var end := AvatarSprite.region("seated_think", 0, 3).end
	for choice: Array in [["outfit", Look.OUTFITS.size()], ["hair_style", Look.HAIR_STYLES.size()], ["accessory", Look.ACCESSORIES.size()]]:
		for i: int in choice[1]:
			look.set(choice[0], i)
			for sheet in look.sheets():
				if sheet != null:
					check(Rect2(Vector2.ZERO, sheet.get_size()).encloses(Rect2(Vector2.ZERO, end)), "%s %d" % [choice[0], i])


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
