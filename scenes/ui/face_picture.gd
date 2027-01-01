class_name FacePicture
extends RefCounted
## The head of a person as a picture, for the chat, where no nodes can be. Face is for everywhere else.

const _SIDE := 32
## Where the head is in a picture of a person.
const _HEAD := Vector2i(16, 9)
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
	var palette := look.palette_image()
	var place := Vector2i(AvatarSprite.region("idle", 0, 0).position) + _HEAD
	for sheet in look.sheets():
		if sheet == null:
			continue
		var part := sheet.get_image().get_region(Rect2i(place, Vector2i(_SIDE, _SIDE)))
		for y in _SIDE:
			for x in _SIDE:
				var code := part.get_pixel(x, y).r8
				if code > 0:
					head.set_pixel(x, y, palette.get_pixel(code % 8, code / 8) if real_look != null else _SHADOW)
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
