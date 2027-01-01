class_name AvatarSprite
extends Node2D
## Draws a Look and moves it: walking, sitting, and what people do with their whole body when they react. Its
## origin is between the feet. Also used for the preview in the profile dialog and for faces.

## A foot touched the floor.
signal stepped

## The pictures in a sheet, as tools/world_art/people.py writes them: how many there are, how many are shown in a
## second, and whether they come from three sides (front, right, back) or only from the front.
const _ANIMATIONS: Dictionary[String, Array] = {
	"idle": [6, 3.4, true], "blink": [1, 1.0, true], "walk": [8, 16.0, true], "sit": [4, 1.6, true],
	"type": [4, 9.0, true], "wave": [6, 9.0, false], "laugh": [6, 11.0, false], "sip": [10, 5.0, false],
	"thumb": [4, 6.0, false], "hand": [2, 3.0, false], "heart": [6, 7.0, false], "think": [4, 2.0, false],
	"sleep": [6, 2.2, false], "seated_wave": [6, 9.0, false], "seated_laugh": [6, 11.0, false],
	"seated_sip": [10, 5.0, false], "seated_thumb": [4, 6.0, false], "seated_hand": [2, 3.0, false],
	"seated_heart": [6, 7.0, false], "seated_think": [4, 2.0, false],
}
const _SEATED := "seated_"
const _SIDES: Dictionary[String, int] = {"down": 0, "right": 1, "left": 1, "up": 2}
const _COLUMNS := 12
## The size of a picture, and the point between the feet in it.
const FRAME := Vector2(64, 76)
const ORIGIN := Vector2(32, 66)
## The pictures have twice the detail of the map.
const DETAIL := 2.0
const _STEPS_IN_A_WALK := 2
const _BLINK_SECONDS := 0.13
const _SHADOW_COLOR := Color(0.1, 0.06, 0.16)
const _SHADOW_REFRESH_SECONDS := 10.0
## The pictures show heights a little shorter than they are.
const _HEIGHT := 0.85
const _MATERIAL := preload("res://scenes/office/person.gdshader")

var facing := "down"
var pose := "idle"
## Sitting at a desk, with something to type.
var is_typing := false
## Away from the keyboard, and asleep when seated.
var is_sleepy := false
var hand_up := false
## Set it for people who stand on the floor of the office.
var has_shadow := false
## The room that we are in, where our shadow ends.
var room := Rect2():
	set(value):
		if value != room:
			room = value
			_keep_shadow_inside()
var look: Look:
	set(value):
		look = value
		_dress()

var _time := 0.0
var _shown := ""
var _frame := 0
var _mirrored := false
var _step := 0
var _act := ""
var _act_left := 0.0
var _blink_in := 2.0
var _sheet: Texture2D

var _shadow: Node2D
var _shadow_wait := 0.0

static var _dark: ImageTexture
static var _starts: Dictionary[String, int] = {}


static func create() -> AvatarSprite:
	return AvatarSprite.new()


## Where a picture is in a sheet.
static func region(animation: String, side: int, frame: int) -> Rect2:
	if _starts.is_empty():
		var next := 0
		for each in _ANIMATIONS:
			_starts[each] = next
			next += int(_ANIMATIONS[each][0]) * (3 if _ANIMATIONS[each][2] else 1)
	var index := _starts[animation] + side * int(_ANIMATIONS[animation][0]) + frame
	return Rect2(Vector2(index % _COLUMNS, index / _COLUMNS) * FRAME, FRAME)


func _init() -> void:
	# The shader mixes the pixels itself.
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	material = ShaderMaterial.new()
	(material as ShaderMaterial).shader = _MATERIAL


## Does something for a while, such as waving. Walking away ends it.
func act(animation: String, seconds: float) -> void:
	_act = animation
	_act_left = seconds
	_time = 0.0


func _process(delta: float) -> void:
	_cast_shadow(delta)
	_act_left -= delta
	_blink_in -= delta
	if _blink_in < -_BLINK_SECONDS:
		_blink_in = randf_range(2.0, 5.5)
	var animation := _animation_now()
	if animation != _shown:
		# Blinking is short, and the breathing goes on behind it.
		if "blink" not in [animation, _shown]:
			_time = 0.0
			_step = 0
		_shown = animation
	_time += delta
	var how := _ANIMATIONS[animation]
	var frame := int(_time * float(how[1])) % int(how[0])
	if animation == "walk":
		var step := int(_time * float(how[1]) / int(how[0]) * _STEPS_IN_A_WALK)
		if step != _step:
			_step = step
			stepped.emit()
	var side: int = _SIDES.get(facing, 0) if how[2] else 0
	var mirrored: bool = how[2] and facing == "left"
	frame += side * int(how[0])
	if frame != _frame or mirrored != _mirrored:
		_frame = frame
		_mirrored = mirrored
		queue_redraw()
		if _shadow != null:
			_shadow.queue_redraw()


func _draw() -> void:
	_draw_on(self)


func _draw_on(canvas: Node2D) -> void:
	if _sheet == null:
		return
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0 if _mirrored else 1.0, 1.0) / DETAIL)
	canvas.draw_texture_rect_region(
		_sheet, Rect2(-ORIGIN, FRAME), region(_shown if _shown != "" else "idle", 0, _frame))


## Our own picture, laid on the floor away from the sun.
func _cast_shadow(delta: float) -> void:
	if not has_shadow:
		return
	if _shadow == null:
		_shadow = Node2D.new()
		# On the floor, under everybody.
		_shadow.z_as_relative = false
		_shadow.z_index = -1
		_shadow.material = ShaderMaterial.new()
		(_shadow.material as ShaderMaterial).shader = _MATERIAL
		_shadow.draw.connect(func() -> void: _draw_on(_shadow))
		add_child(_shadow)
		_dress()
		_keep_shadow_inside()
	_shadow_wait -= delta
	if _shadow_wait <= 0.0:
		_shadow_wait = _SHADOW_REFRESH_SECONDS
		var light := Daylight.now()
		_shadow.transform = Transform2D(Vector2.RIGHT, -light.shift / _HEIGHT, Vector2.ZERO)
		_shadow.modulate = Color(Color.WHITE, FloorShadows.DARKNESS * light.strength)


func _keep_shadow_inside() -> void:
	if _shadow != null and room.has_area():
		(_shadow.material as ShaderMaterial).set_shader_parameter(
			"area", Vector4(room.position.x, room.position.y, room.end.x, room.end.y))


func _animation_now() -> String:
	if pose == "walk":
		_act_left = 0.0
		return "walk"
	# We only see these from the front, so whoever stands turns to us for a moment. A chair doesn't turn.
	var seated := _SEATED if pose == "sit" else ""
	if pose != "sit" or facing == "down":
		if _act_left > 0.0:
			return seated + _act
		if hand_up:
			return seated + "hand"
	if pose == "sit":
		if is_sleepy and facing == "down":
			return "sleep"
		return "type" if is_typing and not is_sleepy else "sit"
	return "blink" if _blink_in < 0.0 else "idle"


func _dress() -> void:
	if look == null:
		return
	var sheets := look.sheets()
	_sheet = sheets[0]
	for canvas: Node2D in [self, _shadow]:
		if canvas == null:
			continue
		var shader: ShaderMaterial = canvas.material
		shader.set_shader_parameter("hair", sheets[1])
		shader.set_shader_parameter("extra", sheets[2])
		shader.set_shader_parameter("palette", look.palette() if canvas == self else _shadow_palette())
		canvas.queue_redraw()


static func _shadow_palette() -> ImageTexture:
	if _dark == null:
		var image := Image.create_empty(8, 16, false, Image.FORMAT_RGBA8)
		image.fill(_SHADOW_COLOR)
		_dark = ImageTexture.create_from_image(image)
	return _dark
