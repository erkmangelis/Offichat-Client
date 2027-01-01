class_name Look
extends RefCounted
## The choices that an avatar is drawn from. Each number is an index into the lists below. The server
## refuses indexes that are out of range, so change the counts in Appearance.cs along with the lists.

## These name the sheets in assets/people. New ones go at the end, as people have saved the numbers.
const HAIR_STYLES: Array[String] = ["short", "long", "quiff", "bun", "bob", "curly", "pony", "beard", "scarf"]
const OUTFITS: Array[String] = ["tee", "hoodie", "sweater", "blazer", "dress"]
const ACCESSORIES: Array[String] = ["", "glasses", "headphones", "beanie", "cap"]

const SKIN_COLORS: Array[Color] = [
	Color("ffdfc4"), Color("f0c8a0"), Color("d9a577"), Color("b57d50"), Color("8a5a3a"), Color("5f3d2a"),
]
const HAIR_COLORS: Array[Color] = [
	Color("3a2f35"), Color("6b4430"), Color("a06a3c"), Color("e2b866"),
	Color("c2553b"), Color("9aa0ac"), Color("5b7fd6"), Color("c86fa8"),
]
const SHIRT_COLORS: Array[Color] = [
	Color("e0655c"), Color("e8954f"), Color("e6c04f"), Color("6fb36b"), Color("4fa7a3"),
	Color("5b8def"), Color("8b74d9"), Color("d678a8"), Color("f0f2f5"), Color("545c70"),
]
const PANTS_COLORS: Array[Color] = [
	Color("4a5a85"), Color("3b3f4f"), Color("7a6a58"), Color("a39a86"), Color("5d7a5a"), Color("7d4a55"),
]

const _SHEET := "res://assets/people/%s.png"
const _HEADSCARF := "scarf"
## What the numbers in the sheets mean, from 1: skin, hair, top, bottoms, shoes, eyes, white, cheeks, mouth, trim,
## extra, its details, mug, heart, coffee.
const _MATERIALS: Array[Color] = [
	Color("f0c8a0"), Color("6b4430"), Color("5b8def"), Color("4a5a85"), Color("5a4a4a"), Color("2a2233"),
	Color("ffffff"), Color("f09a8a"), Color("a8443f"), Color("f0f2f5"), Color("e0655c"), Color("3a3f52"),
	Color("f4efe6"), Color("ef4a62"), Color("5a3520"),
]
const _SHADES := 8
const _OUTLINE := 7
## Brightness, then the colour that is mixed in and how much of it: shade leans to violet, light to yellow.
const _SHADING: Array[Array] = [
	[0.52, Color8(58, 38, 96), 0.24], [0.72, Color8(70, 50, 110), 0.13], [0.88, Color8(90, 70, 120), 0.05],
	[1.0, Color.BLACK, 0.0], [1.07, Color8(255, 240, 200), 0.16],
]

static var _palettes: Dictionary[String, ImageTexture] = {}

var skin := 0
var hair_style := 0
var hair := 0
var shirt := 0
var pants := 0
var outfit := 0
var accessory := 0


static func from_message(data: Dictionary) -> Look:
	var look := Look.new()
	look.skin = int(data["skin"])
	look.hair_style = int(data["hairStyle"])
	look.hair = int(data["hair"])
	look.shirt = int(data["shirt"])
	look.pants = int(data["pants"])
	look.outfit = int(data.get("outfit", 0))
	look.accessory = int(data.get("accessory", 0))
	return look


func to_message() -> Dictionary:
	return {
		"skin": skin, "hairStyle": hair_style, "hair": hair, "shirt": shirt, "pants": pants,
		"outfit": outfit, "accessory": accessory,
	}


## The sheets to draw over each other: the body, the hair, and an extra or null.
func sheets() -> Array[Texture2D]:
	return [
		load(_SHEET % ("body_" + OUTFITS[outfit])), load(_SHEET % ("hair_" + HAIR_STYLES[hair_style])),
		load(_SHEET % ("acc_" + ACCESSORIES[accessory])) if accessory > 0 else null,
	]


## The colours of this person, with a row for each material.
func palette() -> ImageTexture:
	var key := str(to_message())
	if not _palettes.has(key):
		_palettes[key] = ImageTexture.create_from_image(palette_image())
	return _palettes[key]


func has_headscarf() -> bool:
	return HAIR_STYLES[hair_style] == _HEADSCARF


## The colour of each material.
func materials() -> Array[Color]:
	var colors: Array[Color] = []
	colors.assign(_MATERIALS)
	colors[0] = SKIN_COLORS[skin]
	colors[1] = HAIR_COLORS[hair]
	colors[2] = SHIRT_COLORS[shirt]
	colors[3] = PANTS_COLORS[pants]
	# A headscarf has the colour that was chosen for the hair, and other extras one that goes with the top.
	colors[10] = (
		HAIR_COLORS[hair] if has_headscarf()
		else SHIRT_COLORS[(shirt + 3) % SHIRT_COLORS.size()])
	return colors


func palette_image() -> Image:
	var colors := materials()
	var image := Image.create_empty(_SHADES, colors.size() + 1, false, Image.FORMAT_RGBA8)
	for i in colors.size():
		for shade in _SHADES:
			image.set_pixel(shade, i + 1, _shaded(colors[i], shade))
	return image


static func outline_of(color: Color) -> Color:
	return Color(color * 0.24 + Color8(40, 26, 62) * 0.45, 1.0)


## A colour from the darkest shade at 0 to the lightest at 1.
static func lit(color: Color, light: float) -> Color:
	var place := light * (_SHADING.size() - 1)
	return _shaded(color, int(place)).lerp(_shaded(color, mini(int(place) + 1, _SHADING.size() - 1)), fmod(place, 1.0))


static func _shaded(color: Color, shade: int) -> Color:
	if shade >= _OUTLINE:
		return outline_of(color)
	var how := _SHADING[mini(shade, _SHADING.size() - 1)]
	var bright := Color(color * float(how[0]), 1.0).clamp()
	return bright.lerp(how[1], how[2])
