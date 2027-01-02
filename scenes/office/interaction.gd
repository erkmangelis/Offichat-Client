class_name Interaction
extends Node2D
## What the one key for everything does. A tap does what is most likely here, and a button above the thing says
## what that is. Holding the key opens a wheel with the other choices.

signal wheel_requested(actions: Array[Action])
signal wheel_closed
signal whisper_requested(person: Person)
signal hands_requested
signal reach_requested
signal share_requested
signal leave_requested

## In tiles. A little less than what the server accepts for games.
const _GAME_REACH := 3.0
const _PERSON_REACH := 2.2
const _COFFEE_REACH := 2.0
const _DOOR_REACH := 2.0
const _HOLD_SECONDS := 0.38
## People stand close to chairs and tables all the time, so things come first.
const _PERSON_HANDICAP := 1.5
## Whoever wants to sit down or talk shouldn't stroke the pet by accident.
const _PET_HANDICAP := 1.5
const _ACTION_COUNT := 6


class Action:
	extends RefCounted
	var label: String
	var icon: Texture2D
	var run: Callable
	## Where on the map it is, for the button above it.
	var place: Vector2
	## With the button below it. Only inside the game, because it would always be there.
	var is_below := false

	func _init(new_label: String, new_icon: Texture2D, new_run: Callable, new_place := Vector2.ZERO) -> void:
		label = new_label
		icon = new_icon
		run = new_run
		place = new_place


var walker: Walker
var desk_card: DeskCard
var pet_card: PetCard
## Off in the quick interface. The button above things still works there, but not the one above people.
var has_key := true
var is_wheel_open := false

var _held := -1.0
var _best: Action
var _button := Button.new()
var _row := UiParts.row()
var _key := ChatCorner.key_label("E")
var _text := UiParts.whole_label("")


func _ready() -> void:
	z_index = 20
	_button.focus_mode = Control.FOCUS_NONE
	_button.theme = GameTheme.get_theme()
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.position = Vector2(12, 7)
	_row.add_child(_key)
	_row.add_child(_text)
	_button.add_child(_row)
	_button.pressed.connect(tap)
	_button.hide()
	add_child(_button)


func _process(delta: float) -> void:
	if Office.me == null:
		return
	if _held >= 0.0:
		_held += delta
		if _held >= _HOLD_SECONDS:
			_held = -1.0
			wheel_requested.emit(choices())
	_best = best() if Games.table < 0 and not is_wheel_open and not _is_on_the_way() else null
	_button.visible = _best != null and (has_key or not _best.is_below)
	if not _button.visible:
		return
	_key.visible = has_key
	_text.text = _best.label
	_row.size = _row.get_combined_minimum_size()
	_button.size = _row.size + _row.position * 2.0
	# The map is drawn larger than the interface.
	scale = Vector2.ONE / get_viewport().get_camera_2d().zoom if get_viewport().get_camera_2d() != null else Vector2.ONE
	position = _best.place - Vector2(_button.size.x / 2.0, 0.0 if _best.is_below else _button.size.y) * scale


## What a tap would do now, for the button on the screen.
func hint() -> String:
	return _best.label if _best != null else ""


func press() -> void:
	if is_wheel_open:
		wheel_closed.emit()
	elif _held < 0.0:
		_held = 0.0


func release() -> void:
	if _held >= 0.0:
		_held = -1.0
		tap()


func tap() -> void:
	if Games.table >= 0:
		# Nobody should fall out of a running game by accident.
		if Games.my_seat().is_empty() or not Games.is_playing():
			Games.close()
		return
	var action := best()
	if action != null:
		action.run.call()


## The most likely thing to do here, or null.
func best() -> Action:
	var me := Office.me
	var tile_size := Office.map.tile_size
	var room := Talk.room_ahead()
	if room != null and not Talk.is_waiting:
		return Action.new(
			tr("ROOM_KNOCK"), preload("res://assets/ui/lock.png"), Talk.knock_on_room.bind(room),
			me.position - Vector2(0, 60))

	var found: Action = null
	var shortest := INF
	for i in Office.map.items.size():
		var item := Office.map.items[i]
		var place := item.center(tile_size)
		var distance := place.distance_to(me.position)
		var reach := _GAME_REACH if item.game != "" else _COFFEE_REACH if item.type == "coffeeMachine" else 0.0
		if distance > reach * tile_size or distance >= shortest:
			continue
		shortest = distance
		if item.game != "":
			found = Action.new(
				tr(Games.title(item.game)), preload("res://assets/ui/game.png"), Games.open.bind(i),
				place - Vector2(0, 24))
		else:
			found = Action.new(
				tr("DO_TAKE_COFFEE"), Avatar.EMOTES["coffee"], _emote.bind("coffee"), place - Vector2(0, 24))
	var pet := _pet_action()
	if me.pose == "sit":
		if pet != null and Office.pet.with == me.id:
			# It came to see us.
			return pet
		# The button would always be there, above somebody who only sits.
		if found == null or found.icon != preload("res://assets/ui/game.png"):
			found = Action.new(tr("DO_STAND"), preload("res://assets/ui/seat.png"), walker.stand_up,
				me.position + Vector2(0, 18))
			found.is_below = true
		return found

	if pet != null and pet_card != null and pet_card.is_wanted():
		return pet
	var seat: Variant = Walker.seat_near()
	if seat != null:
		var place := Office.map.center_of(seat)
		if place.distance_to(me.position) < shortest:
			shortest = place.distance_to(me.position)
			found = Action.new(
				tr("DO_SIT"), preload("res://assets/ui/seat.png"), walker.go_to.bind(seat), place - Vector2(0, 20))
	var at_desk := desk_card.action() if desk_card != null else null
	if at_desk != null and (found == null or found.label == tr("DO_SIT")):
		found = at_desk
	var person := person_near()
	# The quick interface has lists for everything about people.
	if has_key and person != null and person.position.distance_to(me.position) * _PERSON_HANDICAP < shortest:
		if person.sharing and Voice.is_available() and Voice.watching != person.id:
			return _watch(person, person.position - Vector2(0, 42))
		found = Action.new(
			tr("DO_GREET") % person.display_name, Avatar.EMOTES["wave"], _emote.bind("wave"),
			person.position - Vector2(0, 42))
	if pet != null:
		var distance := Office.pet.position.distance_to(me.position) * _PET_HANDICAP
		# While it follows us it is always near, and everything else comes first.
		if found == null or (distance < shortest and not Office.pet.is_following_me()):
			return pet
	if found == null and Office.map.has_door:
		var door := Office.map.door_position()
		if door.distance_to(me.position) <= _DOOR_REACH * tile_size:
			found = Action.new(
				tr("DO_LEAVE"), preload("res://assets/ui/door.png"), leave_requested.emit, door - Vector2(0, 26))
	return found


## For the wheel: what we can do with the person next to us, or by ourselves. Reactions aren't here, because they
## have their own keys and buttons.
func choices() -> Array[Action]:
	var result: Array[Action] = []
	var person := person_near()
	if Voice.is_available() and Voice.watching != 0 and Office.people.has(Voice.watching):
		result.append(_watch(Office.people[Voice.watching]))
	elif person != null and person.sharing and Voice.is_available():
		result.append(_watch(person))
	if person != null:
		result.append(Action.new(
			tr("ROSTER_WHISPER"), preload("res://assets/ui/chat.png"), whisper_requested.emit.bind(person)))
		if Voice.is_available() and Office.can_call() and not person.in_call:
			result.append(Action.new(tr("ROSTER_CALL"), preload("res://assets/voice/call.png"), Office.start_call.bind(person)))
		if Talk.has("bubbles") and Voice.connected:
			var is_in := Office.me.bubble >= 0
			result.append(Action.new(
				tr("DO_BUBBLE_LEAVE" if is_in else "DO_BUBBLE"), preload("res://assets/voice/reach.png"),
				Talk.set_bubble.bind(not is_in)))
	if PetCard.is_near():
		var follows := Office.pet.is_following_me()
		result.append(Action.new(
			tr("PET_STAY" if follows else "PET_COME"), preload("res://assets/ui/paw.png"), Office.call_pet.bind(not follows)))
	if Hands.by != 0 or Hands.can_start():
		result.append(Action.new(tr("DO_HANDS"), Avatar.HANDS["scissors"], hands_requested.emit))
	var others: Array[Action] = []
	if Voice.is_available() and not Voice.joined:
		others.append(Action.new(tr("VOICE_JOIN"), preload("res://assets/voice/microphone.png"), Voice.join))
	if Talk.has("raiseHand"):
		var is_up := Office.me.hand_up
		others.append(Action.new(
			tr("HAND_LOWER" if is_up else "HAND_RAISE"), preload("res://assets/voice/hand.png"), Talk.raise_hand.bind(not is_up)))
	if Voice.connected:
		others.append(Action.new(tr("REACH_TITLE"), preload("res://assets/voice/reach.png"), reach_requested.emit))
		if Voice.can_share_screen():
			others.append(Action.new(
				tr("DO_SHARE_STOP" if Voice.sharing else "DO_SHARE"), preload("res://assets/voice/screen.png"),
				Voice.toggle_sharing if Voice.sharing else share_requested.emit))
	for presence: String in ["busy", "away", "available"]:
		if presence != Office.me.presence:
			others.append(Action.new(
				tr("DO_BE_" + presence.to_upper()), load("res://assets/ui/%s.png" % presence), Net.send.bind("presence", {"presence": presence})))
	others.append(Action.new(tr("DO_LEAVE"), preload("res://assets/ui/door.png"), leave_requested.emit))
	for action in others:
		if result.size() < _ACTION_COUNT:
			result.append(action)
	return result


func _watch(person: Person, place := Vector2.ZERO) -> Action:
	return Action.new(
		tr("SCREEN_LEAVE" if Voice.watching == person.id else "DO_WATCH"), preload("res://assets/voice/screen.png"),
		Voice.toggle_watch.bind(person), place)


func _pet_action() -> Action:
	if not PetCard.is_near():
		return null
	return Action.new(
		tr("PET_STROKE_NAME") % Office.pet.name, preload("res://assets/ui/heart.png"), Office.stroke_pet,
		Office.pet.position + PetView.top(Office.pet.doing == "loved"))


func _is_on_the_way() -> bool:
	return walker != null and walker.is_walking()


func person_near() -> Person:
	var nearest: Person = null
	var shortest := _PERSON_REACH * Office.map.tile_size
	for person in Office.listeners():
		var distance := person.position.distance_to(Office.me.position)
		if distance <= shortest:
			nearest = person
			shortest = distance
	return nearest


func _emote(emote: String) -> void:
	Net.send("emote", {"emote": emote})
