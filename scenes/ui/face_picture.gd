class_name FacePicture
extends RefCounted
## The head of a person as a picture, for the chat, where no nodes can be. Face is for everywhere else.

const _SIDE := 16
const _SCALE := 2
const _COLUMNS := 4
const _ROWS := 3
const _CORNER := 6
const _BACKGROUND := Color("46506c")
const _SHADOW := Color("2b3247")

static var _made: Dictionary[String, Texture2D] = {}


## Null is for somebody who is not here, and becomes a shadow.
static func of(look: Look) -> Texture2D:
	var key := str(look.to_message()) if look != null else ""
	if not _made.has(key):
		_made[key] = _make(look)
	return _made[key]


static func _make(real_look: Look) -> Texture2D:
	var look := real_look if real_look != null else Look.new()
	var head := Image.create_empty(_SIDE, _SIDE, false, Image.FORMAT_RGBA8)
	head.fill(_BACKGROUND)
	var layers: Array[Array] = [
		["pants", Look.PANTS_COLORS[look.pants], 0], ["body", Look.SKIN_COLORS[look.skin], 0],
		["shirt", Look.SHIRT_COLORS[look.shirt], 0], ["hair", Look.HAIR_COLORS[look.hair], look.hair_style],
	]
	for layer in layers:
		var whole := (load("res://assets/avatar/%s.png" % layer[0]) as Texture2D).get_image()
		whole.convert(Image.FORMAT_RGBA8)
		var styles := Look.HAIR_STYLE_COUNT if layer[0] == "hair" else 1
		var frame := Vector2i(whole.get_width() / _COLUMNS, whole.get_height() / (_ROWS * styles))
		var top := Vector2i(frame.x / 2 - _SIDE / 2, maxi(frame.y / 2 - 10, 0) + frame.y * _ROWS * int(layer[2]))
		var part := whole.get_region(Rect2i(top, Vector2i(_SIDE, _SIDE)))
		for y in _SIDE:
			for x in _SIDE:
				var pixel := part.get_pixel(x, y)
				part.set_pixel(
					x, y, pixel * (layer[1] as Color) if real_look != null else Color(_SHADOW, pixel.a))
		head.blend_rect(part, Rect2i(0, 0, _SIDE, _SIDE), Vector2i.ZERO)
	head.resize(_SIDE * _SCALE, _SIDE * _SCALE, Image.INTERPOLATE_NEAREST)
	_round(head)
	return ImageTexture.create_from_image(head)


static func _round(picture: Image) -> void:
	var side := picture.get_width()
	for y in side:
		for x in side:
			var inside := Vector2(
				clampf(x, _CORNER, side - 1 - _CORNER), clampf(y, _CORNER, side - 1 - _CORNER))
			if inside.distance_to(Vector2(x, y)) > _CORNER:
				picture.set_pixel(x, y, Color.TRANSPARENT)
