class_name AvatarSprite
extends Node2D
## Draws a Look: four tinted layers that share a frame. Also used for the preview in the profile dialog.

## A foot touched the floor.
signal stepped

const _FACING_ROWS := 3
const _WALK_FRAMES: Array[int] = [1, 0, 2, 0]
const _WALK_FRAMES_PER_SECOND := 8.0
const _SIT_FRAME := 3

var facing := "down"
var pose := "idle"
var look: Look:
	set(value):
		look = value
		_tint()

var _time := 0.0
var _frame := 0

@onready var _pants: Sprite2D = $Pants
@onready var _body: Sprite2D = $Body
@onready var _shirt: Sprite2D = $Shirt
@onready var _hair: Sprite2D = $Hair


## The same layers as in the scenes, for places that make one by code.
static func create() -> AvatarSprite:
	var sprite := AvatarSprite.new()
	for layer: String in ["pants", "body", "shirt", "hair"]:
		var picture := Sprite2D.new()
		picture.name = layer.capitalize()
		picture.texture = load("res://assets/avatar/%s.png" % layer)
		picture.offset = Vector2(0, -10)
		picture.hframes = 4
		picture.vframes = 12 if layer == "hair" else 3
		sprite.add_child(picture)
	return sprite


func _ready() -> void:
	_tint()


func _process(delta: float) -> void:
	_time = _time + delta if pose == "walk" else 0.0
	var column := 0
	match pose:
		"walk":
			var frame := int(_time * _WALK_FRAMES_PER_SECOND) % _WALK_FRAMES.size()
			column = _WALK_FRAMES[frame]
			# The legs are together again after every step.
			if frame != _frame and column == 0:
				stepped.emit()
			_frame = frame
		"sit":
			column = _SIT_FRAME
	var row := 0
	match facing:
		"up":
			row = 1
		"left", "right":
			row = 2

	for layer: Sprite2D in [_pants, _body, _shirt]:
		layer.frame_coords = Vector2i(column, row)
	_hair.frame_coords = Vector2i(column, row + (look.hair_style if look != null else 0) * _FACING_ROWS)
	scale.x = absf(scale.x) * (-1.0 if facing == "left" else 1.0)


func _tint() -> void:
	if look == null or not is_node_ready():
		return
	_pants.modulate = Look.PANTS_COLORS[look.pants]
	_body.modulate = Look.SKIN_COLORS[look.skin]
	_shirt.modulate = Look.SHIRT_COLORS[look.shirt]
	_hair.modulate = Look.HAIR_COLORS[look.hair]
