class_name PetView
extends Node2D
## The pet on the map, with its name and the hearts when somebody strokes it.

const _GLIDE_SECONDS := 0.12
const _PLATE_SCALE := 1.0 / 3.0
const _RUNS_FROM := 60.0
## From between its feet, for clicks.
const _AREA := Rect2(-11, -20, 22, 30)
const _HEARTS := 3
const _HEART_SECONDS := 1.3
const _HEART_RISE := 16.0
const _HEART := preload("res://assets/emotes/heart.png")
## The pictures of its things start this far from the bottom left corner of their tile, see pets.draw_thing().
const _THING_ORIGIN := Vector2(4, 34)

var pet: Pet

var _sprite := PetSprite.new()
var _plate := UiParts.whole_label("")
var _from := Vector2.ZERO
var _glide := _GLIDE_SECONDS
var _was := ""
var _hearts := Node2D.new()
var _heart_time := -1.0


func _init(new_pet: Pet) -> void:
	pet = new_pet


func _ready() -> void:
	position = pet.position
	_from = position
	add_child(_sprite)
	_plate.add_theme_font_size_override("font_size", 15)
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.scale = Vector2.ONE * _PLATE_SCALE
	_plate.add_theme_stylebox_override("normal", GameTheme.frame(GameTheme.BUTTON, 2, Vector2(8, 1)))
	_plate.add_theme_color_override("font_color", Color.WHITE)
	_plate.resized.connect(_place_plate)
	add_child(_plate)
	_hearts.draw.connect(_draw_hearts)
	# In front of whoever strokes it.
	_hearts.z_index = 1
	add_child(_hearts)
	refresh()


## Call after it got another coat or name.
func refresh() -> void:
	_sprite.dress(pet.kind, pet.coat)
	_plate.text = pet.name
	_place_plate()


## Call after the server moved it.
func glide() -> void:
	_from = position
	_glide = 0.0


func has_point(point: Vector2) -> bool:
	return Rect2(position + _AREA.position, _AREA.size).has_point(point)


## Right above its head, or above the hearts, for the button.
static func top(with_hearts := false) -> Vector2:
	return Vector2(0, -21 - (_HEART_RISE if with_hearts else 0.0))


func _place_plate() -> void:
	_plate.position = Vector2(-_plate.size.x * _PLATE_SCALE / 2.0, 4).round()


func _process(delta: float) -> void:
	_glide += delta
	_sprite.is_running = _from.distance_to(pet.position) / _GLIDE_SECONDS > _RUNS_FROM
	position = _from.lerp(pet.position, minf(_glide / _GLIDE_SECONDS, 1.0))
	_sprite.pose = pet.pose
	_sprite.facing = pet.facing
	if pet.doing != _was:
		if pet.doing == "loved":
			_heart_time = 0.0
			Sounds.play_at("emote_heart", pet.position)
		_was = pet.doing
	if _heart_time >= 0.0:
		_heart_time += delta
		if _heart_time > _HEART_SECONDS * 2.0:
			_heart_time = -1.0
		_hearts.queue_redraw()


func _draw_hearts() -> void:
	if _heart_time < 0.0:
		return
	for i in _HEARTS:
		var part := _heart_time / _HEART_SECONDS - i * 0.25
		if part <= 0.0 or part >= 1.0:
			continue
		var side := Vector2(6, 6)
		var at := Vector2((i - 1) * 6.0 + sin(part * 5.0 + i) * 1.5, -18.0 - part * _HEART_RISE)
		_hearts.draw_texture_rect(_HEART, Rect2(at - side / 2.0, side), false, Color(1, 1, 1, minf(1.0, (1.0 - part) * 2.5)))


## Its basket and its bowl lie on the floor.
static func draw_things(canvas: CanvasItem, of: Pet, tile_size: int) -> void:
	_lay(canvas, preload("res://assets/pets/basket.png"), of.basket, tile_size)
	if of.bowl != null:
		_lay(canvas, preload("res://assets/pets/bowl.png"), of.bowl, tile_size)


static func _lay(canvas: CanvasItem, picture: Texture2D, tile: Vector2i, tile_size: int) -> void:
	var corner := Vector2(tile.x, tile.y + 1) * tile_size
	canvas.draw_texture_rect(
		picture, Rect2(corner - _THING_ORIGIN / MapView.DETAIL, picture.get_size() / MapView.DETAIL), false)
