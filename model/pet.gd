class_name Pet
extends RefCounted
## The animal that lives in the office. The server decides where it goes and what it does, see Pet.cs there.

## The coats are numbers on the server. Here they have names, for strings.csv.
const COATS: Dictionary[String, Array] = {
	"cat": ["orange", "grey", "black"],
	"dog": ["brown", "white", "black"],
	"fox": ["red", "snow", "grey"],
}
const NAME_MAX_LENGTH := 16

var kind := "cat"
var coat := 0
var name := ""
## The tiles of its things. Without room for a bowl there is none.
var basket := Vector2i.ZERO
var bowl: Variant = null
var position := Vector2.ZERO
var facing := "down"
## "idle", "walk", "sit", "happy" or "sleep".
var pose := "sit"
## "sleeping", "wandering", "resting", "eating", "playing", "visiting", "greeting", "following", "staying" or "loved".
var doing := "resting"
## The person whom it visits, greets or follows, or who strokes it. 0 for nobody.
var with := 0


static func from_message(data: Dictionary) -> Pet:
	var pet := Pet.new()
	pet.kind = data["kind"] if COATS.has(str(data.get("kind"))) else "cat"
	pet.coat = clampi(int(data.get("coat", 0)), 0, COATS[pet.kind].size() - 1)
	pet.name = data.get("name", "")
	if data.get("basket") is Dictionary:
		pet.basket = Vector2i(int(data["basket"]["x"]), int(data["basket"]["y"]))
	if data.get("bowl") is Dictionary:
		pet.bowl = Vector2i(int(data["bowl"]["x"]), int(data["bowl"]["y"]))
	if data.get("place") is Dictionary:
		pet.move(data["place"])
	return pet


func move(place: Dictionary) -> void:
	position = Vector2(place["x"], place["y"])
	facing = place["facing"]
	pose = place["pose"]
	doing = place["doing"]
	with = int(place.get("with", 0))


func is_following_me() -> bool:
	return Office.me != null and with == Office.me.id and doing == "following"


## What it is up to, in a few words.
func describe() -> String:
	var key := "PET_IS_" + doing.to_upper()
	if Office.me != null and with == Office.me.id and doing in ["visiting", "greeting", "following", "loved"]:
		return _tr(key + "_YOU")
	var person: Person = Office.people.get(with)
	if person != null and doing in ["visiting", "greeting", "following", "loved"]:
		return _tr(key) % person.display_name
	# Newer servers may know of more.
	return _tr(key) if doing in ["sleeping", "wandering", "resting", "eating", "playing", "staying"] else ""


static func kind_title(of: String) -> String:
	return _tr("PET_KIND_" + of.to_upper())


static func coat_title(of: String, number: int) -> String:
	return _tr("PET_COAT_" + str(COATS[of][number]).to_upper())


static func _tr(key: String) -> String:
	return TranslationServer.translate(key)
