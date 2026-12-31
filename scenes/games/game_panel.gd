class_name GamePanel
extends PanelContainer
## The window of the table that is open: who plays, whose turn it is, and the board of that game.

## Each has refresh(), which runs after every message.
const _BOARDS: Dictionary[String, String] = {
	"ticTacToe": "res://scenes/games/line_board.gd",
	"connectFour": "res://scenes/games/line_board.gd",
}

var _kind := ""
var _board: Control

@onready var _title: Label = %Title
@onready var _players: Label = %Players
@onready var _status: Label = %Status
@onready var _place: Control = %Place
@onready var _sit: Button = %Sit
@onready var _start: Button = %Start
@onready var _stand_up: Button = %StandUp


func _ready() -> void:
	_sit.pressed.connect(Games.play.bind("sit"))
	_start.pressed.connect(Games.play.bind("start"))
	_stand_up.pressed.connect(Games.play.bind("standUp"))
	(%Close as Button).pressed.connect(Games.close)
	Games.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	visible = Games.table >= 0
	if not visible:
		_show_board("")
		return
	var state := Games.state
	var phase: String = state["phase"]
	var players: Array = state["players"]
	var is_seated := not Games.my_seat().is_empty()
	_title.text = Games.title(state["kind"])
	_show_board(state["kind"])
	_players.text = _describe_players(players)
	_status.text = _describe(state)
	_sit.visible = not is_seated and phase != "playing" and players.size() < int(state["maxPlayers"])
	_start.visible = is_seated and phase != "playing" and players.size() >= int(state["minPlayers"])
	_start.text = "GAME_AGAIN" if phase == "over" else "GAME_START"
	_stand_up.visible = is_seated


func _show_board(kind: String) -> void:
	if kind == _kind:
		if _board != null:
			_board.call("refresh")
		return
	_kind = kind
	if _board != null:
		_board.queue_free()
		_board = null
	if kind != "":
		_board = (load(_BOARDS[kind]) as GDScript).new()
		_board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_place.add_child(_board)


func _describe_players(players: Array) -> String:
	if players.is_empty():
		return tr("GAME_NOBODY")
	var names := PackedStringArray()
	for player: Dictionary in players:
		names.append(player["name"])
	return " – ".join(names)


func _describe(state: Dictionary) -> String:
	match state["phase"]:
		"waiting":
			return tr("GAME_WAITING")
		"over":
			if state.has("winner"):
				return _name_or_us(int(state["winner"]), "GAME_WE_WON", "GAME_WON")
			return tr("GAME_DRAW")
	if state.has("turn"):
		return _name_or_us(int(state["turn"]), "GAME_OUR_TURN", "GAME_TURN")
	return ""


static func _name_or_us(id: int, ours: String, theirs: String) -> String:
	var translated := TranslationServer.translate(ours if id == Office.me.id else theirs)
	return translated if id == Office.me.id else translated % Games.player(id).get("name", "?")
