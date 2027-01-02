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
const _LAMP_SHADOWS := 3
## How fast our shadow turns when another window is nearer.
const _TURNING_SPEED := 9.0
const _FAINTEST := 0.01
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
## Where our feet are on the map, if our parent isn't the map.
var on_map := Vector2.INF
## The windows that light us by day, or null for the sun itself.
var daylight: WindowLight
## The lamps that may shine on us.
var lights: Array[IndoorLight] = []
## The room that we are in, where our shadows end.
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

## From the sun first, and then from the strongest lamps.
var _shadows: Array[Node2D] = []
var _shadow_wait := 0.0
var _sun: Daylight
var _shift := Vector2.INF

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
		for shadow in _shadows:
			shadow.queue_redraw()


func _draw() -> void:
	_draw_on(self)


func _draw_on(canvas: Node2D) -> void:
	if _sheet == null:
		return
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0 if _mirrored else 1.0, 1.0) / DETAIL)
	canvas.draw_texture_rect_region(
		_sheet, Rect2(-ORIGIN, FRAME), region(_shown if _shown != "" else "idle", 0, _frame))


## Our own picture, laid on the floor away from windows and lamps.
func _cast_shadow(delta: float) -> void:
	if not has_shadow:
		return
	if _shadows.is_empty():
		for i in 1 + _LAMP_SHADOWS:
			_shadows.append(_create_shadow())
		_dress()
		_keep_shadow_inside()
	_shadow_wait -= delta
	if _shadow_wait <= 0.0:
		_shadow_wait = _SHADOW_REFRESH_SECONDS
		_sun = Daylight.now()
	_cast_day_shadow(delta)
	_cast_lamp_shadows()


func _cast_day_shadow(delta: float) -> void:
	var place := _place()
	var shift := daylight.shift_at(place, _sun) if daylight != null else _sun.shift
	_shift = shift if _shift == Vector2.INF else _shift.lerp(shift, 1.0 - exp(-delta * _TURNING_SPEED))
	_lay(_shadows[0], _shift)
	var clarity := daylight.clarity_at(place) if daylight != null else 1.0
	_shadows[0].modulate = Color(Color.WHITE, FloorShadows.DARKNESS * _sun.strength * clarity)


func _place() -> Vector2:
	return on_map if on_map != Vector2.INF else position


## Lays a shadow on the floor, turned to the light, so that it is never a thin line.
func _lay(shadow: Node2D, shift: Vector2) -> void:
	var away := shift.normalized() if not shift.is_zero_approx() else Vector2.UP
	shadow.transform = Transform2D(-away.orthogonal(), -shift / _HEIGHT, Vector2.ZERO)


func _cast_lamp_shadows() -> void:
	var place := _place()
	var near: Array[IndoorLight] = []
	for light in lights:
		if light.darkness_at(place) > _FAINTEST:
			near.append(light)
	if near.size() > 1:
		near.sort_custom(func(a: IndoorLight, b: IndoorLight) -> bool: return a.darkness_at(place) > b.darkness_at(place))
	for i in _LAMP_SHADOWS:
		var shadow := _shadows[i + 1]
		shadow.visible = i < near.size()
		if shadow.visible:
			_lay(shadow, near[i].shift_at(place))
			shadow.modulate = Color(Color.WHITE, near[i].darkness_at(place))


func _create_shadow() -> Node2D:
	var shadow := Node2D.new()
	# On the floor, under everybody.
	shadow.z_as_relative = false
	shadow.z_index = -1
	shadow.material = ShaderMaterial.new()
	(shadow.material as ShaderMaterial).shader = _MATERIAL
	shadow.draw.connect(func() -> void: _draw_on(shadow))
	add_child(shadow)
	return shadow


func _keep_shadow_inside() -> void:
	if room.has_area():
		for shadow in _shadows:
			(shadow.material as ShaderMaterial).set_shader_parameter(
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
	for canvas: Node2D in [self] + _shadows:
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
