class_name OfficeSounds
extends Node
## Listens to what happens in the office and plays the sound for it. Avatars make the sounds of their own bodies.

const _RING_SECONDS := 3.0
## The door is quiet from far away, but everybody hears that somebody came or went.
const _DOOR_AT_LEAST := 0.35
## First the hands, and then whether we won.
const _OUTCOME_SECONDS := 0.45
const _LAST_SECONDS := 10


## What was last known about somebody, because a changed person is the same object.
class Known:
	extends RefCounted
	var voice: String
	var hand_up: bool
	var announcing: bool

	func _init(person: Person) -> void:
		voice = person.voice
		hand_up = person.hand_up
		announcing = person.announcing


var _known: Dictionary[int, Known] = {}
var _is_lost := false
var _call := ""
var _ring_in := 0.0
var _was_connected := false
var _was_microphone_on := false
var _was_deafened := false
var _knocks := 0
var _was_waiting := false
var _was_refused := false
var _round := 0
var _table := -1
var _game := {}
## The ball's speed in the last frame of pong.
var _ball := Vector2.ZERO


func _ready() -> void:
	Office.entered.connect(_on_entered)
	Office.person_joined.connect(_on_person_joined)
	Office.person_left.connect(func(person: Person) -> void: _known.erase(person.id))
	Office.person_changed.connect(_on_person_changed)
	Office.chat_received.connect(_on_chat_received)
	Office.error_received.connect(_on_error)
	Net.connection_lost.connect(_on_connection_lost)
	Voice.changed.connect(_on_voice_changed)
	Talk.changed.connect(_on_talk_changed)
	Hands.changed.connect(_on_round_changed)
	Hands.shown.connect(_on_hands_shown)
	Games.changed.connect(_on_game_changed)
	Games.happened.connect(_on_game_event)
	_on_entered()


func _exit_tree() -> void:
	_stop_ringing()


func _process(delta: float) -> void:
	if Office.call_state != _call:
		_change_call(Office.call_state)
	if _call not in ["ringing", "calling"]:
		return
	_ring_in -= delta
	if _ring_in <= 0.0:
		_ring_in = _RING_SECONDS
		Sounds.play("ring" if _call == "ringing" else "calling")


func play_door(sound: String) -> void:
	Sounds.play(sound, maxf(Sounds.loudness_at(Office.map.door_position()), _DOOR_AT_LEAST))


func _on_entered() -> void:
	_is_lost = false
	_was_waiting = false
	_knocks = 0
	_known.clear()
	for person: Person in Office.people.values():
		_known[person.id] = Known.new(person)


func _on_person_joined(person: Person) -> void:
	_known[person.id] = Known.new(person)
	if not person.is_back:
		play_door("door_open")


func _on_person_changed(person: Person) -> void:
	var before: Known = _known.get(person.id)
	_known[person.id] = Known.new(person)
	if before == null:
		return
	if person.hand_up and not before.hand_up:
		Sounds.play_at("hand_up", person.position)
	if person.announcing and not before.announcing:
		Sounds.play("announce")
	# Only those who talk with us. Our own voice has more to it, see _on_voice_changed().
	if person != Office.me and Voice.connected and (person.voice == "off") != (before.voice == "off"):
		Sounds.play_at("voice_leave" if person.voice == "off" else "voice_join", person.position)


func _on_chat_received(message: ChatMessage) -> void:
	if message.from == Office.me.id:
		Sounds.play("chat_out")
	elif message.scope == ChatMessage.WHISPER:
		Sounds.play("whisper")
	else:
		Sounds.play("chat_office" if message.scope == ChatMessage.OFFICE else "chat_in")


func _on_error(key: String) -> void:
	_was_refused = key == "KNOCK_REFUSED"
	Sounds.play("error")


func _on_connection_lost() -> void:
	# This comes again with every new try.
	if not _is_lost:
		_is_lost = true
		Sounds.play("error")


func _change_call(state: String) -> void:
	_stop_ringing()
	_ring_in = 0.0
	_call = state
	if state == "active":
		Sounds.play("call_start")
	elif state == "":
		Sounds.play("call_end")


func _stop_ringing() -> void:
	Sounds.stop("ring")
	Sounds.stop("calling")


func _on_voice_changed() -> void:
	if Voice.connected != _was_connected:
		Sounds.play("voice_join" if Voice.connected else "voice_leave")
	elif Voice.deafened != _was_deafened:
		Sounds.play("microphone_off" if Voice.deafened else "microphone_on")
	elif Voice.microphone_on != _was_microphone_on and not Voice.push_to_talk and not Voice.deafened:
		Sounds.play("microphone_on" if Voice.microphone_on else "microphone_off")
	_was_connected = Voice.connected
	_was_deafened = Voice.deafened
	_was_microphone_on = Voice.microphone_on


func _on_talk_changed() -> void:
	if Talk.knocks.size() > _knocks or (Talk.is_waiting and not _was_waiting):
		Sounds.play("knock")
	elif _was_waiting and not Talk.is_waiting and not _was_refused:
		Sounds.play("success")
	_knocks = Talk.knocks.size()
	_was_waiting = Talk.is_waiting
	_was_refused = false


func _on_round_changed() -> void:
	# Somebody asks us to play.
	if Hands.by != _round and Hands.by != 0 and Hands.by != Office.me.id:
		Sounds.play("game_turn")
	_round = Hands.by


func _on_hands_shown(hands: Array) -> void:
	Sounds.play("hands_reveal")
	for hand: Dictionary in hands:
		if int(hand["id"]) == Office.me.id:
			get_tree().create_timer(_OUTCOME_SECONDS).timeout.connect(
				Sounds.play.bind("game_" + str(hand["outcome"])))


func _on_game_changed() -> void:
	var before := _game if Games.table == _table else {}
	_table = Games.table
	_game = Games.state
	if before.is_empty() or _game.is_empty():
		return
	if _game["phase"] != before["phase"]:
		if Games.is_playing():
			Sounds.play("game_start")
		elif _game["phase"] == "over":
			_play_outcome()
		return
	if _game.get("board", "") != before.get("board", ""):
		_play_piece()
	match _game["kind"]:
		"pong":
			if _points(_game) > _points(before):
				Sounds.play("pong_point")
		"drawing":
			if _is_our_turn(_game) and not _is_our_turn(before):
				Sounds.play("game_turn")
		"tag":
			if Games.is_playing() and _game.get("turn") != before.get("turn"):
				Sounds.play("tagged")
			elif int(_game.get("secondsLeft", 0)) <= _LAST_SECONDS and _game.get("secondsLeft") != before.get("secondsLeft"):
				Sounds.play("tick")


func _play_piece() -> void:
	Sounds.play("drop" if _game["kind"] == "connectFour" else "place")


func _play_outcome() -> void:
	if _game.has("board"):
		_play_piece()
	if not _game.has("winner") or Games.my_seat().is_empty():
		Sounds.play("game_draw")
	else:
		Sounds.play("game_win" if int(_game["winner"]) == Office.me.id else "game_lose")


func _on_game_event(event: Dictionary) -> void:
	match event["kind"]:
		"guess":
			Sounds.play("chat_in" if event.has("text") else "game_right")
		"frame":
			_follow_ball(event["values"])


## The server only says where the ball is, so a hit is when it turns around. Before a serve it stands still.
func _follow_ball(values: Array) -> void:
	var speed := Vector2(values[2], values[3])
	if speed.x * _ball.x < 0.0:
		Sounds.play("pong_bat")
	elif speed.y * _ball.y < 0.0 and speed.x != 0.0:
		Sounds.play("pong_wall")
	_ball = speed


static func _points(game: Dictionary) -> int:
	return game["players"].reduce(func(sum: int, player: Dictionary) -> int: return sum + int(player["score"]), 0)


static func _is_our_turn(game: Dictionary) -> bool:
	return Office.me != null and int(game.get("turn", 0)) == Office.me.id
