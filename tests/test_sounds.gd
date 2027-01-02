extends TestCase
## Which sounds play when. In the fixture we are 1, Ayşe (2) is near and Mehmet Ali (3) sits in meeting room A.

var _scene: Node
var _heard: Array[String] = []
## Whoever runs the tests keeps their own settings.
var _settings := {}


func set_up() -> void:
	Settings.view = "game"
	for setting: String in ["sound_steps", "sound_notices", "sound_buttons", "sound_volume"]:
		_settings[setting] = Settings.get(setting)
		Settings.set(setting, 1.0 if setting == "sound_volume" else true)
	Office.handle_message(load_json("res://tests/fixtures/welcome.json"))
	_scene = load("res://scenes/office/office.tscn").instantiate()
	tree.root.add_child(_scene)
	_forget_the_wait()
	Sounds._played_at.clear()
	Sounds.played.connect(_on_played)


func tear_down() -> void:
	Sounds.played.disconnect(_on_played)
	for setting: String in _settings:
		Settings.set(setting, _settings[setting])
	_scene.free()
	Hands._forget()
	Games._forget()
	Office.leave()


func _on_played(sound: String, _loudness: float) -> void:
	_heard.append(sound)


## Opening the office can take longer than a second on a slow computer, and sounds are skipped after such a long frame.
func _forget_the_wait() -> void:
	Sounds._frame_at = Time.get_ticks_msec()


func _take() -> Array[String]:
	var result := _heard.duplicate()
	_heard.clear()
	Sounds._played_at.clear()
	_forget_the_wait()
	return result


func _sounds(names: Array[String]) -> Array[String]:
	return names


func _chat(from: int, scope: String) -> void:
	Office.handle_message({"t": "chat", "from": float(from), "name": "x", "scope": scope, "text": "selam", "at": ""})


func _profile(id: int, changes: Dictionary) -> void:
	for data: Dictionary in load_json("res://tests/fixtures/welcome.json")["players"]:
		if int(data["id"]) == id:
			data.merge(changes, true)
			Office.handle_message({"t": "player", "player": data})


func _game(fields: Dictionary) -> void:
	var game := {"kind": "ticTacToe", "phase": "playing", "players": [
		{"id": 1.0, "name": "Ben", "score": 0.0}, {"id": 2.0, "name": "Ayşe", "score": 0.0}],
		"minPlayers": 2.0, "maxPlayers": 2.0, "board": ".........", "columns": 3.0}
	game.merge(fields, true)
	Games._on_message({"t": "game", "table": 5.0, "game": game})


func test_every_sound_that_the_code_names_is_there() -> void:
	var names := RegEx.create_from_string("Sounds\\.play(?:_at)?\\(\"(\\w+)\"(?! \\+)|play_door\\(\"(\\w+)\"")
	var found := 0
	for folder: String in ["res://autoload", "res://scenes/office", "res://scenes/ui"]:
		for file in DirAccess.get_files_at(folder):
			if not file.ends_with(".gd"):
				continue
			for hit in names.search_all(FileAccess.get_file_as_string(folder.path_join(file))):
				var sound := hit.get_string(1) + hit.get_string(2)
				found += 1
				if sound != "step":
					check(ResourceLoader.exists(Sounds._FOLDER % sound), "no sound " + sound)
	check(found > 10, "found the sounds in the code")
	for emote in Avatar.EMOTES:
		check(ResourceLoader.exists(Sounds._FOLDER % ("emote_" + emote)), "no sound for " + emote)


func test_messages_sound_by_kind_and_stay_silent_while_busy() -> void:
	_chat(2, "nearby")
	_chat(2, "office")
	_chat(2, "whisper")
	_chat(1, "nearby")
	check_equal(_take(), _sounds(["chat_in", "chat_office", "whisper", "chat_out"]))
	Office.me.presence = "busy"
	_chat(2, "office")
	check_equal(_take(), _sounds([]), "busy")
	Office.me.presence = "available"
	Settings.sound_notices = false
	_chat(2, "office")
	check_equal(_take(), _sounds([]), "switched off")
	Settings.sound_notices = true
	Settings.sound_volume = 0.0
	_chat(2, "office")
	check_equal(_take(), _sounds([]), "no volume")


func test_the_quick_interface_has_no_sounds_of_the_game() -> void:
	_scene.show_view("quick")
	_take()
	Office.handle_message({"t": "emote", "id": 1.0, "emote": "coffee"})
	Sounds.play_at("step", Office.me.position)
	_scene.get_node("%OfficeSounds").play_door("door_open")
	check_equal(_take(), _sounds([]), "the game is silent")
	_chat(2, "nearby")
	Sounds.play("ring")
	Sounds.play("click")
	check_equal(_take(), _sounds(["chat_in", "ring", "click"]), "the interface is not")
	_scene.show_view("game")
	Office.handle_message({"t": "emote", "id": 1.0, "emote": "coffee"})
	check(_take().has("emote_coffee"), "back in the game")
	for sound in Sounds.IN_GAME:
		check(sound == "step" or ResourceLoader.exists(Sounds._FOLDER % sound), "no sound " + sound)


func test_sounds_stay_in_their_room_and_fade_with_distance() -> void:
	check_equal(Sounds.loudness_at(Office.me.position), 1.0)
	var near := Sounds.loudness_at(Office.people[2].position)
	check(near > 0.0 and near < 1.0, "Ayşe is near")
	check_equal(Sounds.loudness_at(Office.people[3].position), 0.0, "in a private room")
	check_equal(Sounds.loudness_at(Office.me.position + Vector2(10000, 0)), 0.0, "far away")


func test_what_came_while_the_page_slept_is_silent() -> void:
	Sounds._frame_at = Time.get_ticks_msec() - 5000
	_chat(2, "office")
	check_equal(_take(), _sounds([]))


func test_people_walk_sit_and_come_through_the_door() -> void:
	Office.people[2].pose = "walk"
	await tree.create_timer(0.4).timeout
	Office.people[2].pose = "idle"
	check(_take().has("step"), "steps")
	Office.me.pose = "sit"
	_scene._avatars[1]._process(0.0)
	check_equal(_take(), _sounds(["sit"]))
	Office.handle_message({"t": "emote", "id": 1.0, "emote": "coffee"})
	check_equal(_take(), _sounds(["emote_coffee"]))

	var ayse: Dictionary = load_json("res://tests/fixtures/welcome.json")["players"][1].duplicate()
	ayse["id"] = 9.0
	Office.handle_message({"t": "joined", "player": ayse})
	check_equal(_take(), _sounds(["door_open"]))


func test_a_call_rings_until_it_is_answered() -> void:
	Office.handle_message({"t": "call", "state": "ringing", "with": 2.0})
	var sounds: Node = _scene.get_node("%OfficeSounds")
	sounds._process(0.0)
	sounds._process(1.0)
	check_equal(_take(), _sounds(["ring"]), "once in a while")
	sounds._process(3.0)
	check_equal(_take(), _sounds(["ring"]), "again")
	Office.handle_message({"t": "call", "state": "active", "with": 2.0})
	sounds._process(5.0)
	check_equal(_take(), _sounds(["call_start"]))
	check(not Sounds._players.any(func(player: AudioStreamPlayer) -> bool:
		return player.playing and player.stream.resource_path.ends_with("/ring.wav")), "the ringing stopped")
	Office.handle_message({"t": "call", "state": "ended", "with": 2.0})
	sounds._process(0.0)
	check_equal(_take(), _sounds(["call_end"]))


func test_a_raised_hand_sounds_once() -> void:
	_profile(2, {"hand": true})
	_profile(2, {"hand": true})
	check_equal(_take(), _sounds(["hand_up"]))


func test_games() -> void:
	_game({"phase": "waiting"})
	check_equal(_take(), _sounds([]), "only opened")
	_game({})
	check_equal(_take(), _sounds(["game_start"]))
	_game({"board": "X........"})
	check_equal(_take(), _sounds(["place"]))
	_game({"board": "XXX......", "phase": "over", "winner": 2.0})
	check_equal(_take(), _sounds(["place", "game_lose"]))


func test_the_ball_sounds_when_it_turns_around() -> void:
	_game({"kind": "pong"})
	_take()
	for speed: Vector2 in [Vector2(75, 20), Vector2(75, -20), Vector2(-80, 10), Vector2.ZERO, Vector2(75, 10)]:
		Sounds._played_at.clear()
		Games._on_message({"t": "gameEvent", "table": 5.0, "event": {
			"kind": "frame", "values": [80.0, 50.0, speed.x, speed.y, 50.0, 50.0]}})
	check_equal(_take(), _sounds(["pong_wall", "pong_bat"]))


func test_buttons_click_unless_they_have_their_own_sound() -> void:
	var button: SoundButton = _scene.get_node("%Inside").menu.find_children("*", "SoundButton", true, false)[0]
	button.pressed.emit()
	check_equal(_take(), _sounds(["click"]))
	_scene.get_node("%Inside")._hotbar._microphone.pressed.emit()
	check_equal(_take(), _sounds([]))


func test_the_sound_settings_are_remembered() -> void:
	Settings.sound_volume = 0.4
	Settings.sound_steps = false
	var file := ConfigFile.new()
	file.load(Settings._PATH)
	check_equal(file.get_value("sound", "volume"), 0.4)
	check_equal(file.get_value("sound", "footsteps"), false)
