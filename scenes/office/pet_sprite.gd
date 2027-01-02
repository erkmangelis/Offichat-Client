class_name PetSprite
extends Node2D
## Draws a pet and moves it. Its origin is between the feet.

## The pictures in a sheet, as tools/world_art/pets.py writes them: how many there are, how many are shown in a second,
## and whether they come from three sides (front, right, back) or only from the front.
const _POSES: Dictionary[String, Array] = {
	"idle": [4, 3.0, true], "walk": [6, 9.0, true], "sit": [4, 3.0, false], "happy": [4, 7.0, false],
	"sleep": [4, 1.6, false],
}
const _SIDES: Dictionary[String, int] = {"down": 0, "right": 1, "left": 1, "up": 2}
const _COLUMNS := 14
const FRAME := Vector2(56, 52)
const ORIGIN := Vector2(28, 42)
const _PATH := "res://assets/pets/%s_%d.png"
## The last picture of these has the eyes shut, which would be too much blinking every time.
const _BLINKING: Array[String] = ["idle", "sit"]
const _BLINKS_EVERY := 4
## Of the pictures, when it runs.
const _HURRY := 1.8

var pose := "sit"
var facing := "down"
var is_running := false

var _sheet: Texture2D
var _time := 0.0
var _index := -1
var _mirrored := false

static var _starts: Dictionary[String, int] = {}


func _init() -> void:
	# The shader mixes the pixels itself.
	material = MapView.PIXELS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func dress(kind: String, coat: int) -> void:
	_sheet = load(_PATH % [kind, coat])
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta * (_HURRY if is_running and pose == "walk" else 1.0)
	var index := frame_at(pose, facing, _time)
	var mirrored: bool = facing == "left" and _POSES[pose][2]
	if index != _index or mirrored != _mirrored:
		_index = index
		_mirrored = mirrored
		queue_redraw()


## Which picture of the sheet is shown.
static func frame_at(of: String, side: String, time: float) -> int:
	if _starts.is_empty():
		var next := 0
		for each in _POSES:
			_starts[each] = next
			next += int(_POSES[each][0]) * (3 if _POSES[each][2] else 1)
	var how := _POSES[of]
	var count := int(how[0])
	var step := int(time * float(how[1]))
	var frame := step % count
	if frame == count - 1 and _BLINKING.has(of) and step / count % _BLINKS_EVERY != 0:
		frame = 1
	return _starts[of] + (int(_SIDES.get(side, 0)) * count if how[2] else 0) + frame


func _draw() -> void:
	if _sheet == null:
		return
	var index := maxi(_index, 0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0 if _mirrored else 1.0, 1.0) / MapView.DETAIL)
	draw_texture_rect_region(
		_sheet, Rect2(-ORIGIN, FRAME), Rect2(Vector2(index % _COLUMNS, index / _COLUMNS) * FRAME, FRAME))
