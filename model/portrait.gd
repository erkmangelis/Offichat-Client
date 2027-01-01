class_name Portrait
extends RefCounted
## The portrait of a person: their look from close by. tools/world_art/portraits.py draws the parts, where a pixel is a
## material times 16 plus its shade. We put them together and colour them, once for each look.

const SIDE := 96
## The head, for small pictures. Large ones show the shoulders too.
const HEAD := Rect2(9, 8, 76, 76)
const _PARTS := "res://assets/portraits/%s.png"
const _SHADES := 16
const _OUTLINE := 15
const _LIGHTEST := 8
## Places in Look.palette_image(), from 1, that have other colours here.
const _SKIN := 1
const _HAIR := 2
const _CHEEKS := 8
const _MOUTH := 9
const _IRIS := 13
const _IRIS_COLOR := Color("7a5236")
const _BLUSH := Color("e8605a")
const _LIPS := Color("7a2c30")
const _WARM_SHADE := Color(0.66, 0.5, 0.5)
const _BROWS_UNDER_SCARF := Color("3a2f35")
const _BACKGROUND := Color("39425a")
const _SHADOW := Color("2b3247")
## For the chat, where a picture can't be cut by a node.
const _ROUNDED_SIDE := 64
const _CORNER := 12.0

static var _made: Dictionary[String, Texture2D] = {}
static var _rounded: Dictionary[String, Texture2D] = {}
static var _parts: Dictionary[String, PackedByteArray] = {}


## Null is for somebody who is not here, and becomes a shadow.
static func of(look: Look) -> Texture2D:
	var key := _key_of(look)
	if not _made.has(key):
		var image := _draw(look)
		# They are often shown much smaller.
		image.generate_mipmaps()
		_made[key] = ImageTexture.create_from_image(image)
	return _made[key]


## Only the head, with round corners.
static func rounded(look: Look) -> Texture2D:
	var key := _key_of(look)
	if not _rounded.has(key):
		var image := _draw(look).get_region(Rect2i(HEAD))
		image.resize(_ROUNDED_SIDE, _ROUNDED_SIDE, Image.INTERPOLATE_LANCZOS)
		_cut_corners(image)
		_rounded[key] = ImageTexture.create_from_image(image)
	return _rounded[key]


static func _key_of(look: Look) -> String:
	return str(look.to_message()) if look != null else ""


static func _draw(look: Look) -> Image:
	var shown := look if look != null else Look.new()
	var names: Array[String] = ["body_" + Look.OUTFITS[shown.outfit], "hair_" + Look.HAIR_STYLES[shown.hair_style]]
	if shown.accessory > 0:
		names.append("acc_" + Look.ACCESSORIES[shown.accessory])
	var codes := _part(names[0]).duplicate()
	for i in range(1, names.size()):
		var part := _part(names[i])
		for at in codes.size():
			if part[at] > 0:
				codes[at] = part[at]
	# Each colour as the four bytes of a pixel.
	var colors := PackedInt32Array()
	colors.resize(256)
	var materials := _colors_of(shown)
	for code in range(_SHADES, 256):
		var color := _SHADOW if look == null else _shaded(materials, code / _SHADES, code % _SHADES)
		colors[code] = color.to_abgr32()
	var behind := _BACKGROUND if look == null else _BACKGROUND.lerp(
		Look.SHIRT_COLORS[(look.shirt + 5) % Look.SHIRT_COLORS.size()], 0.45)
	var pixels := PackedInt32Array()
	pixels.resize(SIDE * SIDE)
	for y in SIDE:
		var row := Color(behind * lerpf(1.18, 0.8, y / float(SIDE)), 1.0).clamp().to_abgr32()
		for at in range(y * SIDE, (y + 1) * SIDE):
			pixels[at] = colors[codes[at]] if codes[at] > 0 else row
	return Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGBA8, pixels.to_byte_array())


static func _part(name: String) -> PackedByteArray:
	if not _parts.has(name):
		var image := (load(_PARTS % name) as Texture2D).get_image()
		image.convert(Image.FORMAT_L8)
		_parts[name] = image.get_data()
	return _parts[name]


## From 1, as in the pictures.
static func _colors_of(look: Look) -> Array[Color]:
	var colors: Array[Color] = [Color.BLACK]
	colors.append_array(look.materials())
	var skin := colors[_SKIN]
	colors[_CHEEKS] = skin.lerp(_BLUSH, 0.32)
	colors[_MOUTH] = skin.lerp(_LIPS, 0.7)
	colors[_IRIS] = _IRIS_COLOR
	if look.has_headscarf():
		colors[_HAIR] = _BROWS_UNDER_SCARF
	return colors


static func _shaded(materials: Array[Color], material: int, shade: int) -> Color:
	var color := materials[mini(material, materials.size() - 1)]
	if shade == _OUTLINE:
		return Look.outline_of(color)
	var light := minf(shade / float(_LIGHTEST), 1.0)
	if material == _SKIN:
		# Shade on skin is warm.
		return Color((color * _WARM_SHADE).lerp(color, 1.0 - pow(1.0 - light, 1.3)), 1.0)
	return Look.lit(color, light)


static func _cut_corners(picture: Image) -> void:
	var side := picture.get_width()
	for y in side:
		for x in side:
			var at := Vector2(x, y) + Vector2.ONE * 0.5
			var inside := at.clamp(Vector2.ONE * _CORNER, Vector2.ONE * (side - _CORNER))
			var over := inside.distance_to(at) - _CORNER
			if over > -0.5:
				var color := picture.get_pixel(x, y)
				color.a = clampf(0.5 - over, 0.0, 1.0)
				picture.set_pixel(x, y, color)
