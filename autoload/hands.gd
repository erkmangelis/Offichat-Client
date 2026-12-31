extends Node
## Rock paper scissors with the people around us. The server matches the players and decides who wins.

## A round began, went on or ended.
signal changed
## A round nearby ended. Each entry has an "id", a "hand" and an "outcome" ("win", "lose" or "draw").
signal shown(hands: Array)

## Who started the round that we can join or are in, or 0 when there is none.
var by := 0
## The ids of those who have chosen.
var chosen: Array[int] = []
## What we chose last. It only counts when has_chosen().
var mine := ""
var seconds_left := 0.0


func _ready() -> void:
	Net.message_received.connect(handle_message)
	# The server takes us out of the round when the connection is lost.
	Office.entered.connect(_forget)


func _process(delta: float) -> void:
	seconds_left = maxf(seconds_left - delta, 0.0)


## Joins the round nearby, or starts one.
func choose(hand: String) -> void:
	if has_chosen():
		return
	mine = hand
	Net.send("hand", {"hand": hand})


func has_chosen() -> bool:
	return Office.me != null and chosen.has(Office.me.id)


## Whether there is anybody around to ask. Busy people are left alone.
func can_start() -> bool:
	return Office.listeners().any(func(person: Person) -> bool: return person.presence != "busy")


static func title(hand: String) -> String:
	return "HAND_" + hand.to_upper()


func handle_message(message: Dictionary) -> void:
	match message.get("t"):
		"handRound":
			by = int(message["by"])
			chosen.assign((message["chosen"] as Array).map(func(id: float) -> int: return int(id)))
			seconds_left = message["secondsLeft"]
			changed.emit()
		"handRoundClosed":
			_forget()
		"handResult":
			if int(message["by"]) == by:
				_forget()
			shown.emit(message["hands"])


func _forget() -> void:
	by = 0
	chosen.clear()
	changed.emit()
