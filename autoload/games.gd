extends Node
## The game table that we have open. The server holds the rules; here is only what it last told us.

## Another table, or the same one with something new. Look at table and state.
signal changed

## The index of the table among the objects on the map, or -1 when none is open.
var table := -1
## The "game" of the server's last message, see docs/protocol.md in the server repository.
var state := {}


func _ready() -> void:
	Net.message_received.connect(_on_message)
	# The server has forgotten which table we had open.
	Office.entered.connect(_forget)


func open(id: int) -> void:
	Net.send("openTable", {"table": id})


func close() -> void:
	Net.send("closeTable")
	_forget()


## See GameAction in the server's Enums.cs.
func play(action: String, fields: Dictionary = {}) -> void:
	fields["action"] = action
	Net.send("play", fields)


func is_playing() -> bool:
	return state.get("phase") == "playing"


## Our own player, or an empty dictionary while we only watch.
func my_seat() -> Dictionary:
	return player(Office.me.id) if Office.me != null else {}


func player(id: int) -> Dictionary:
	for candidate: Dictionary in state.get("players", []):
		if int(candidate["id"]) == id:
			return candidate
	return {}


static func title(kind: String) -> String:
	return "GAME_" + kind.to_snake_case().to_upper()


func _on_message(message: Dictionary) -> void:
	match message.get("t"):
		"game":
			table = int(message["table"])
			state = message["game"]
			changed.emit()
		"gameClosed":
			if int(message["table"]) == table:
				_forget()


func _forget() -> void:
	if table < 0:
		return
	table = -1
	state = {}
	changed.emit()
