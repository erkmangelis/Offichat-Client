class_name DeskLook
extends RefCounted
## How a desk is decorated. The names are those of the server, see Desks.cs there, and of the pictures in assets/desks.

const TOPS: Array[String] = ["oak", "walnut", "white", "dark"]
const SCREENS: Array[String] = ["one", "two", "laptop"]
const CHAIRS: Array[String] = ["navy", "rust", "teal", "mustard", "pink", "charcoal"]
const THINGS: Array[String] = [
	"plant", "cactus", "flowers", "lamp", "lavaLamp", "mug", "bubbleTea", "books", "photo", "clock", "duck", "cat",
	"robot", "trophy", "headphones", "gamepad", "globe", "snowGlobe"]
## Back left, back right, front left and front right.
const PLACES := 4

var top := "oak"
var screen := "one"
var chair := "navy"
## For each place the thing that stands there, or "".
var things: Array[String] = ["", "", "", ""]


static func from_message(data: Dictionary) -> DeskLook:
	var look := DeskLook.new()
	look.top = _known(str(data.get("top")), TOPS)
	look.screen = _known(str(data.get("screen")), SCREENS)
	look.chair = _known(str(data.get("chair")), CHAIRS)
	var standing: Array = data.get("things", [])
	for i in mini(standing.size(), PLACES):
		look.things[i] = standing[i] if THINGS.has(str(standing[i])) else ""
	return look


static func surprise() -> DeskLook:
	var look := DeskLook.new()
	look.top = TOPS.pick_random()
	look.screen = SCREENS.pick_random()
	look.chair = CHAIRS.pick_random()
	var left := THINGS.duplicate()
	left.shuffle()
	for i in PLACES:
		look.things[i] = left[i]
	return look


func to_message() -> Dictionary:
	return {
		"top": top, "screen": screen, "chair": chair,
		"things": things.map(func(thing: String) -> Variant: return thing if thing != "" else null)}


func copy() -> DeskLook:
	return from_message(to_message())


func equals(other: DeskLook) -> bool:
	return to_message() == other.to_message()


## The server may know more than this version does.
static func _known(value: String, names: Array[String]) -> String:
	return value if names.has(value) else names[0]
