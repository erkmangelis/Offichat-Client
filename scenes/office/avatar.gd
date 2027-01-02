class_name Avatar
extends Node2D
## A person on the map, with their name, what they just said and how they feel.

const EMOTES: Dictionary[String, Texture2D] = {
	"wave": preload("res://assets/emotes/wave.png"),
	"heart": preload("res://assets/emotes/heart.png"),
	"laugh": preload("res://assets/emotes/laugh.png"),
	"thumbsUp": preload("res://assets/emotes/thumbsUp.png"),
	"question": preload("res://assets/emotes/question.png"),
	"coffee": preload("res://assets/emotes/coffee.png"),
}
const HANDS: Dictionary[String, Texture2D] = {
	"rock": preload("res://assets/hands/rock.png"),
	"paper": preload("res://assets/hands/paper.png"),
	"scissors": preload("res://assets/hands/scissors.png"),
}
## What the body does along with it.
const _ACTS: Dictionary[String, String] = {
	"wave": "wave", "heart": "heart", "laugh": "laugh", "thumbsUp": "thumb", "question": "think", "coffee": "sip",
}
## Whoever sits in front of one of these works on a computer.
const _WORKPLACES: Array[String] = ["desk", "meetingTable"]
const _AHEAD: Dictionary[String, Vector2i] = {
	"up": Vector2i.UP, "down": Vector2i.DOWN, "left": Vector2i.LEFT, "right": Vector2i.RIGHT}
const PRESENCE_COLORS: Dictionary[String, Color] = {
	"available": Color("5fcf80"),
	"busy": Color("f0716b"),
	"away": Color("e8bb54"),
}

const VOICE_ICONS: Dictionary[String, Texture2D] = {
	"muted": preload("res://assets/voice/microphone_off.png"),
	"live": preload("res://assets/voice/microphone.png"),
	"deafened": preload("res://assets/voice/headphones_off.png"),
}
const _CALL := preload("res://assets/voice/call.png")
const _SCREEN := preload("res://assets/voice/screen.png")
const _ANNOUNCE := preload("res://assets/voice/announce.png")
const SPEAKING_COLOR := Color("5fcf80")
const _BUBBLE_COLOR := Color("b58cf2")
const _HAND_COLORS: Dictionary[String, Color] = {
	"win": Color("2f9e57"), "draw": Color("9a7a2c"), "lose": Color("262c3f")}
## Narrow enough to see every hand when the players stand side by side.
const _HAND_MARGIN := 6.0
const _IT_COLOR := Color("f0483e")

## The server sends positions every tenth of a second. Taking slightly longer to get there hides jitter.
const _GLIDE_SECONDS := 0.12
const _BUBBLE_MAX_CHARACTERS := 120
const _BUBBLE_MAX_WIDTH := 240.0
const _EMOTE_SECONDS := 2.2
const _HAND_SECONDS := 5.0

## How long someone who lost the connection stands there before walking out, and how fast people leave.
const _LOST_SECONDS := 4.0
const _LEAVING_SPEED := 1.7
const _FADE_SECONDS := 0.5
const _LOST_COLOR := Color(0.55, 0.58, 0.66, 0.75)

## They went through the door and are gone.
signal went_out

var person: Person
## The windows and the lamps that may shine on them.
var daylight: WindowLight
var lights: Array[IndoorLight] = []

var _glide_from: Vector2
var _glide_time := _GLIDE_SECONDS
var _bubble_left := 0.0
var _emote_tween: Tween
var _is_speaking := false
var _way_out := PackedVector2Array()
var _is_leaving := false
var _leaves_in := 0.0
var _pose := ""
var _tile := Vector2i(-1, -1)

@onready var _sprite: AvatarSprite = %Sprite
@onready var _overhead: Node2D = %Overhead
@onready var _stack: Control = %Stack
@onready var _name: Label = %Name
@onready var _dot: Panel = %Dot
@onready var _voice: TextureRect = %Voice
@onready var _screen: TextureRect = %Screen
@onready var _raised_hand: TextureRect = %RaisedHand
@onready var _bubble: PanelContainer = %Bubble
@onready var _text: Label = %Text
@onready var _hand: TextureRect = %Hand
@onready var _emote: Sprite2D = %Emote


func _ready() -> void:
	position = person.position
	_glide_from = position
	_pose = person.pose
	_sprite.has_shadow = true
	_sprite.lights = lights
	_sprite.daylight = daylight
	_sprite.stepped.connect(func() -> void: Sounds.play_at("step", person.position))
	Voice.speaking_changed.connect(_on_speaking_changed)
	refresh()


func _process(delta: float) -> void:
	if _is_leaving:
		_walk_out(delta)
	_glide_time += delta
	position = _glide_from.lerp(person.position, minf(_glide_time / _GLIDE_SECONDS, 1.0))
	var tile := Office.map.tile_at(position)
	if tile != _tile:
		_tile = tile
		_sprite.room = Office.map.room_around(tile.clamp(Vector2i.ZERO, Office.map.size - Vector2i.ONE))
	_sprite.on_map = position
	_sprite.facing = person.facing
	_sprite.pose = person.pose
	if person.pose != _pose:
		if person.pose == "sit":
			Sounds.play_at("sit", person.position)
		elif _pose == "sit":
			Sounds.play_at("stand", person.position)
		_pose = person.pose
		_sprite.is_typing = _is_at_work()

	if _bubble_left > 0.0:
		_bubble_left -= delta
		_bubble.visible = _bubble_left > 0.0


## Rings on the floor: around someone who is talking, a wide one around people in a talk bubble, and a red one
## around whoever is "it".
func _draw() -> void:
	if person.bubble >= 0:
		draw_set_transform(Vector2(0, -1), 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, 18.0, Color(_BUBBLE_COLOR, 0.25))
		draw_arc(Vector2.ZERO, 18.0, 0.0, TAU, 32, _BUBBLE_COLOR, 1.5)
	if person.is_it:
		draw_set_transform(Vector2(0, -1), 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 32, _IT_COLOR, 3.0)
	if _is_speaking:
		draw_set_transform(Vector2(0, -1), 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, 11.0, 0.0, TAU, 32, SPEAKING_COLOR, 2.0)


func _on_speaking_changed() -> void:
	_is_speaking = Voice.speaking.has(person.id)
	_voice.self_modulate = SPEAKING_COLOR if _is_speaking else Color.WHITE
	_show_voice()
	queue_redraw()


## Call after the profile, presence or voice changed.
func refresh() -> void:
	_sprite.look = person.look
	_sprite.hand_up = person.hand_up
	_sprite.is_sleepy = person.presence == "away"
	_sprite.is_typing = _is_at_work()
	_name.text = person.display_name
	_name.self_modulate = Color("ff9a94") if person.is_it else Color.WHITE
	queue_redraw()
	_dot.add_theme_stylebox_override("panel", presence_dot(person.presence))
	_show_voice()
	_raised_hand.visible = person.hand_up
	_screen.texture = _SCREEN
	_screen.visible = person.sharing


## Right above the name, and above what we are saying.
func top() -> Vector2:
	return _overhead.position - Vector2(0, _stack.get_combined_minimum_size().y) * _overhead.scale


func _show_voice() -> void:
	# With push to talk the server only knows that the microphone is off in between.
	if person.announcing:
		_voice.texture = _ANNOUNCE
	elif person.in_call:
		_voice.texture = _CALL
	else:
		_voice.texture = VOICE_ICONS.get("live" if _is_speaking and not person.muted else person.voice)
	_voice.visible = _voice.texture != null


## Call after person.position changed from afar. For ourselves, use jump().
func glide() -> void:
	_glide_from = position
	_glide_time = 0.0


func jump() -> void:
	_glide_time = _GLIDE_SECONDS


func say(text: String) -> void:
	if text.length() > _BUBBLE_MAX_CHARACTERS:
		text = text.left(_BUBBLE_MAX_CHARACTERS - 1) + "…"
	var font := _text.get_theme_font("font")
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _text.get_theme_font_size("font_size")).x
	_text.autowrap_mode = (
		TextServer.AUTOWRAP_WORD_SMART if width > _BUBBLE_MAX_WIDTH else TextServer.AUTOWRAP_OFF)
	_text.custom_minimum_size.x = minf(width, _BUBBLE_MAX_WIDTH)
	_text.text = text
	_text.show()
	_hand.hide()
	_bubble.remove_theme_stylebox_override("panel")
	_show_bubble(clampf(2.5 + text.length() * 0.05, 3.0, 8.0))


## What we showed in rock paper scissors. The bubble is green for a winner and amber after a draw.
func show_hand(hand: String, outcome: String) -> void:
	if not HANDS.has(hand):
		return
	_text.hide()
	_hand.texture = HANDS[hand]
	_hand.show()
	var style: StyleBoxFlat = _bubble.get_theme_stylebox("panel").duplicate()
	style.bg_color = _HAND_COLORS[outcome]
	style.set_content_margin_all(_HAND_MARGIN)
	_bubble.add_theme_stylebox_override("panel", style)
	_show_bubble(_HAND_SECONDS)


func _show_bubble(seconds: float) -> void:
	_bubble.visible = true
	_bubble_left = seconds


func show_emote(emote: String) -> void:
	if not EMOTES.has(emote):
		return
	if _emote_tween != null:
		_emote_tween.kill()
	Sounds.play_at("emote_" + emote, person.position)
	_sprite.act(_ACTS[emote], _EMOTE_SECONDS)
	_emote.texture = EMOTES[emote]
	_emote.visible = true
	_emote.modulate.a = 1.0
	_emote.scale = Vector2.ZERO
	_emote_tween = create_tween()
	_emote_tween.tween_property(_emote, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_emote_tween.tween_interval(_EMOTE_SECONDS)
	_emote_tween.tween_property(_emote, "modulate:a", 0.0, 0.3)
	_emote_tween.tween_callback(_emote.hide)


## Walks out through the door and disappears. Someone who lost the connection first stands there for a moment.
## The server has forgotten this person, so from here on they are ours to move.
func leave() -> void:
	_is_leaving = true
	_way_out = Office.map.find_way_out(person.position)
	_bubble.hide()
	_raised_hand.hide()
	_screen.hide()
	_voice.hide()
	if person.is_lost:
		_leaves_in = _LOST_SECONDS
		_sprite.modulate = _LOST_COLOR
		_name.text = "%s · %s" % [person.display_name, tr("CONNECTION_LOST")]
		_dot.add_theme_stylebox_override("panel", presence_dot(""))


func _walk_out(delta: float) -> void:
	_leaves_in -= delta
	if _leaves_in > 0.0:
		return
	if _way_out.is_empty():
		person.pose = "idle"
		modulate.a -= delta / _FADE_SECONDS
		if modulate.a <= 0.0:
			_is_leaving = false
			went_out.emit()
		return
	var to_next := _way_out[0] - person.position
	var distance := Office.walk_speed * _LEAVING_SPEED * delta
	person.pose = "walk"
	if to_next != Vector2.ZERO:
		person.facing = Walker.facing_of(to_next)
	if to_next.length() <= distance:
		person.position = _way_out[0]
		_way_out.remove_at(0)
	else:
		person.position += to_next.normalized() * distance


func _is_at_work() -> bool:
	if person.pose != "sit" or Office.map == null:
		return false
	var ahead := Office.map.tile_at(person.position) + _AHEAD[person.facing]
	for item in Office.map.items:
		if item.tiles.has_point(ahead) and item.type in _WORKPLACES:
			return true
	return false


static func presence_dot(presence: String) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PRESENCE_COLORS.get(presence, Color.GRAY)
	style.set_corner_radius_all(5)
	return style
