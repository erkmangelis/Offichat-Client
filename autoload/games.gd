extends Node
## The game table that we have open. The server holds the rules; here is only what it last told us.

## Another table, or the same one with something new. Look at table and state.
signal changed
## Something that is not in state, like a line in a picture. See GameEvent in the server's ServerMessages.cs.
signal happened(event: Dictionary)

## Runs in the page and not on the server.
const _WEB_GAMES: Dictionary[String, String] = {"web2048": "games/2048/index.html"}

## The index of the table among the objects on the map, or -1 when none is open.
var table := -1
## The "game" of the server's last message, see docs/protocol.md in the server repository.
var state := {}


func _ready() -> void:
	Net.message_received.connect(_on_message)
	# The server has forgotten which table we had open.
	Office.entered.connect(_forget)
	Office.rebuilt.connect(_forget)


func open(id: int) -> void:
	var kind: String = Office.map.items[id].game
	if not _WEB_GAMES.has(kind):
		Net.send("openTable", {"table": id})
	elif OS.has_feature("web"):
		var page := JavaScriptBridge.get_interface("offichatWebGame")
		page.open(_WEB_GAMES[kind], tr(title(kind)), tr("GAME_CLOSE"))
	else:
		OS.shell_open("%s/%s" % [Settings.server_url, _WEB_GAMES[kind]])


func close() -> void:
	Net.send("closeTable")
	_forget()


## See GameAction in the server's Enums.cs.
func play(action: String, fields: Dictionary = {}) -> void:
	fields["action"] = action
	Net.send("play", fields)


func is_playing() -> bool:
	return state.get("phase") == "playing"


## Whether the keys for walking move something in the game now.
func needs_walking_keys() -> bool:
	return state.get("kind") == "pong" and is_playing() and not my_seat().is_empty()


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
		"gameEvent":
			if int(message["table"]) == table:
				happened.emit(message["event"])
		"gameClosed":
			if int(message["table"]) == table:
				_forget()


func _forget() -> void:
	if table < 0:
		return
	table = -1
	state = {}
	changed.emit()
