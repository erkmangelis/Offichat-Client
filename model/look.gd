class_name Look
extends RefCounted
## The choices that an avatar is drawn from. Each number is an index into the lists below. The server
## refuses indexes that are out of range, so change the counts in Appearance.cs along with the lists.

const HAIR_STYLE_COUNT := 4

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

var skin := 0
var hair_style := 0
var hair := 0
var shirt := 0
var pants := 0


static func from_message(data: Dictionary) -> Look:
	var look := Look.new()
	look.skin = int(data["skin"])
	look.hair_style = int(data["hairStyle"])
	look.hair = int(data["hair"])
	look.shirt = int(data["shirt"])
	look.pants = int(data["pants"])
	return look


func to_message() -> Dictionary:
	return {"skin": skin, "hairStyle": hair_style, "hair": hair, "shirt": shirt, "pants": pants}
