class_name TablePrompts
extends Node2D
## A button above the nearest game table, while we are close enough to play.

## In tiles, a little less than what the server accepts.
const _REACH := 3.0
## The map is drawn three times as large as the interface.
const _SCALE := Vector2.ONE / 3.0

var _nearest: OfficeMap.Item
var _button := Button.new()


func _ready() -> void:
	z_index = 20
	scale = _SCALE
	_button.focus_mode = Control.FOCUS_NONE
	_button.pressed.connect(open_nearest)
	_button.hide()
	add_child(_button)


func _process(_delta: float) -> void:
	if Office.me == null:
		return
	_nearest = _find_nearest() if Games.table < 0 else null
	_button.visible = _nearest != null
	if _nearest == null:
		return
	_button.text = tr("GAME_OPEN") % tr(Games.title(_nearest.game))
	_button.reset_size()
	var middle := _nearest.center(Office.map.tile_size)
	position = middle - Vector2(_button.size.x / 2.0, _button.size.y + 60.0) * _SCALE


func open_nearest() -> void:
	if _nearest != null:
		Games.open(Office.map.items.find(_nearest))


func _find_nearest() -> OfficeMap.Item:
	var nearest: OfficeMap.Item = null
	var shortest := _REACH * Office.map.tile_size
	for item in Office.map.items:
		if item.game == "":
			continue
		var distance := item.center(Office.map.tile_size).distance_to(Office.me.position)
		if distance <= shortest:
			nearest = item
			shortest = distance
	return nearest
