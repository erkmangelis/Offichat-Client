extends VBoxContainer
## Tag: the time left, and who was "it" for how long.

var _list := Label.new()


func _ready() -> void:
	_list.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(_list)
	refresh()


func refresh() -> void:
	var rows := PackedStringArray()
	if Games.is_playing():
		rows.append(tr("GAME_TIME_LEFT") % int(Games.state["secondsLeft"]))
	var players: Array = (Games.state["players"] as Array).duplicate()
	players.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] < b["score"])
	for player: Dictionary in players:
		rows.append(tr("GAME_TAG_ROW") % [player["name"], int(player["score"])])
	_list.text = "\n".join(rows)
