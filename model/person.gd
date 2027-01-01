class_name Person
extends RefCounted
## Someone in the office.

var id: int
var display_name: String
var job_title: String
var status_message: String
var presence: String
## "off", "muted", "live" or "deafened".
var voice := "off"
var in_call := false
## Whether everyone in voice hears this person.
var announcing := false
var recording := false
## Their screen.
var sharing := false
## The id of the person whose screen they watch. 0 for nobody's.
var watching := 0
## By an admin.
var muted := false
var admin := false
## How far their voice goes, see talk.gd.
var reach := "nearby"
## "" for none.
var channel := ""
## -1 for none.
var bubble := -1
var hand_up := false
## In a game of tag.
var is_it := false
var look: Look
var position: Vector2
var facing := "down"
var pose := "idle"
## Set on leaving: whether the connection broke, instead of the person going.
var is_lost := false
## Set on joining: whether they go on in place after losing the connection.
var is_back := false


static func from_message(data: Dictionary) -> Person:
	var person := Person.new()
	person.id = int(data["id"])
	person.apply_profile(data)
	person.apply_move(data)
	return person


func apply_profile(data: Dictionary) -> void:
	display_name = data["displayName"]
	job_title = data["jobTitle"]
	status_message = data["statusMessage"]
	presence = data["presence"]
	voice = data.get("voice", "off")
	in_call = data.get("inCall", false)
	announcing = data.get("announcing", false)
	recording = data.get("recording", false)
	sharing = data.get("sharing", false)
	var watched: Variant = data.get("watching")
	watching = int(watched) if watched != null else 0
	muted = data.get("muted", false)
	admin = data.get("admin", false)
	is_it = data.get("it", false)
	reach = data.get("reach", "nearby")
	channel = data.get("channel", "")
	bubble = int(data.get("bubble", -1))
	hand_up = data.get("hand", false)
	look = Look.from_message(data["appearance"])


func apply_move(data: Dictionary) -> void:
	position = Vector2(data["x"], data["y"])
	facing = data["facing"]
	pose = data["pose"]
