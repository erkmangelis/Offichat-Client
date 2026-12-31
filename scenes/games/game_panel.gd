class_name GamePanel
extends PanelContainer
## The window of the table that is open: who plays, whose turn it is, and the board of that game.

## Each has refresh(), which runs after every message.
const _BOARDS: Dictionary[String, String] = {
	"ticTacToe": "res://scenes/games/line_board.gd",
	"connectFour": "res://scenes/games/line_board.gd",
	"drawing": "res://scenes/games/drawing_board.gd",
	"tag": "res://scenes/games/tag_board.gd",
	"pong": "res://scenes/games/pong_board.gd",
}
const _WITH_SCORES: Array[String] = ["drawing", "pong"]
## Below the connection and the room, while a game goes through the whole office.
const _ASIDE := Vector2(16, 72)
## Left of the middle of the window and above it, clear of the buttons at the bottom.
const _RAISED := 60.0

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
	Games.happened.connect(_on_happened)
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
	_players.visible = state["kind"] != "tag" or players.is_empty()
	_status.text = _describe(state)
	_sit.visible = not is_seated and phase != "playing" and players.size() < int(state["maxPlayers"])
	_start.visible = is_seated and phase != "playing" and players.size() >= int(state["minPlayers"])
	_start.text = "GAME_AGAIN" if phase == "over" else "GAME_START"
	_stand_up.visible = is_seated
	_set_aside(state["kind"] == "tag" and phase == "playing")


func _set_aside(aside: bool) -> void:
	var anchor := 0.0 if aside else 0.5
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		set_anchor(side, anchor, true)
	grow_horizontal = Control.GROW_DIRECTION_END if aside else Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_END if aside else Control.GROW_DIRECTION_BOTH
	offset_left = _ASIDE.x if aside else 0.0
	offset_right = offset_left
	offset_top = _ASIDE.y if aside else -_RAISED
	offset_bottom = offset_top


func _on_happened(event: Dictionary) -> void:
	if _board != null and _board.has_method("handle"):
		_board.call("handle", event)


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
		names.append(
			"%s %d" % [player["name"], int(player["score"])] if _WITH_SCORES.has(Games.state["kind"])
			else player["name"])
	return " – ".join(names)


func _describe(state: Dictionary) -> String:
	match state["phase"]:
		"waiting":
			var hint := Games.title(state["kind"]) + "_HINT"
			return tr(hint) if tr(hint) != hint else tr("GAME_WAITING")
		"over":
			if state.has("winner"):
				return _name_or_us(int(state["winner"]), "GAME_WE_WON", "GAME_WON")
			return tr("GAME_DRAW")
	if state["kind"] == "drawing":
		return _name_or_us(int(state["turn"]), "GAME_WE_DRAW", "GAME_DRAWS")
	if state["kind"] == "tag":
		return _name_or_us(int(state["turn"]), "GAME_WE_ARE_IT", "GAME_IS_IT")
	if state.has("turn"):
		return _name_or_us(int(state["turn"]), "GAME_OUR_TURN", "GAME_TURN")
	return ""


static func _name_or_us(id: int, ours: String, theirs: String) -> String:
	var translated := TranslationServer.translate(ours if id == Office.me.id else theirs)
	return translated if id == Office.me.id else translated % Games.player(id).get("name", "?")
