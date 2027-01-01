extends Node
## Plays the sound effects in assets/sounds, which tools/make_sounds.py makes. What happens around us gets quieter
## with the distance, and stays inside private rooms like voices do. When what is played is up to OfficeSounds.

## For tests: what was played, and how loud, from 0 to 1.
signal played(sound: String, loudness: float)

## Sounds that only tell us about others. People can switch them off, and don't hear them while they are busy.
const NOTICES: Array[String] = ["chat_in", "chat_office", "whisper", "door_open", "door_close", "hand_up"]
## Sounds of the game itself. The quick interface is for working beside it, so there they are silent.
const IN_GAME: Array[String] = [
	"step", "sit", "stand", "door_open", "door_close", "hand_up", "emote_wave", "emote_heart", "emote_laugh",
	"emote_thumbsUp", "emote_question", "emote_coffee", "place", "drop", "pong_bat", "pong_wall", "pong_point",
	"game_start", "game_turn", "game_win", "game_lose", "game_draw", "game_right", "tagged", "tick", "hands_reveal",
]
## Put a button into this group when it has a sound of its own.
const OWN_SOUND := "own_sound"

const _FOLDER := "res://assets/sounds/%s.wav"
const _STEPS := 3
## For sounds that come again and again, so that they don't sound like a machine.
const _VARIED: Array[String] = ["step", "sit", "stand", "place", "drop", "pong_bat", "pong_wall"]
const _VARIATION := 0.07
## With the volume all the way up. People talk and work while these play.
const _LOUDEST := 0.5
## At most this many at once. Then the oldest one makes room.
const _PLAYERS := 12
## The same sound again so soon would only be louder.
const _AGAIN_MSEC := 40
## We hear this share of what others do right next to us.
const _OTHERS := 0.75
## After such a long frame the page was in the background. What happened meanwhile comes all at once.
const _ASLEEP_MSEC := 1000

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _played_at: Dictionary[String, int] = {}
var _frame_at := 0
## Browsers hold sounds back until the first click or key, and would then play all of them together.
var _is_allowed := not OS.has_feature("web")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in _PLAYERS:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	get_tree().node_added.connect(_on_node_added)


func _process(_delta: float) -> void:
	_frame_at = Time.get_ticks_msec()


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch:
		_is_allowed = true
		set_process_input(false)


## For us alone, like messages and buttons.
func play(sound: String, loudness := 1.0) -> void:
	loudness *= Settings.sound_volume
	if loudness <= 0.0 or not _is_wanted(sound):
		return
	var now := Time.get_ticks_msec()
	if not _is_allowed or now - _frame_at > _ASLEEP_MSEC or now - _played_at.get(sound, -_AGAIN_MSEC) < _AGAIN_MSEC:
		return
	_played_at[sound] = now
	played.emit(sound, loudness)

	var file := sound if sound != "step" else "step_%d" % randi_range(1, _STEPS)
	var player := _players[_next]
	_next = (_next + 1) % _PLAYERS
	player.stream = load(_FOLDER % file)
	player.pitch_scale = randf_range(1.0 - _VARIATION, 1.0 + _VARIATION) if _VARIED.has(sound) else 1.0
	# Ears hear half the volume as much more than half as loud.
	player.volume_db = linear_to_db(loudness * loudness * _LOUDEST)
	player.play()


## Something that happens at this place in the office.
func play_at(sound: String, place: Vector2) -> void:
	play(sound, loudness_at(place))


func stop(sound: String) -> void:
	for player in _players:
		if player.playing and player.stream.resource_path == _FOLDER % sound:
			player.stop()


## How well we hear what happens there, from 0 to 1.
func loudness_at(place: Vector2) -> float:
	if Office.me == null:
		return 0.0
	if place == Office.me.position:
		return 1.0
	if Office.map.private_room_at(place) != Office.map.private_room_at(Office.me.position):
		return 0.0
	var distance := place.distance_to(Office.me.position)
	return _OTHERS * clampf(1.0 - distance / (Office.nearby_radius * 1.5), 0.0, 1.0)


func _is_wanted(sound: String) -> bool:
	if Settings.view == "quick" and IN_GAME.has(sound):
		return false
	if sound == "step":
		return Settings.sound_steps
	if sound == "click":
		return Settings.sound_buttons
	if NOTICES.has(sound):
		return Settings.sound_notices and (Office.me == null or Office.me.presence != "busy")
	return true


func _on_node_added(node: Node) -> void:
	var button := node as BaseButton
	# Moving to another parent adds it again.
	if button != null and not button.pressed.is_connected(_on_button_pressed):
		button.pressed.connect(_on_button_pressed.bind(button))


func _on_button_pressed(button: BaseButton) -> void:
	if not button.is_in_group(OWN_SOUND):
		play("click")
