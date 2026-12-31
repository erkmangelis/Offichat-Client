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
var look: Look
var position: Vector2
var facing := "down"
var pose := "idle"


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
	look = Look.from_message(data["appearance"])


func apply_move(data: Dictionary) -> void:
	position = Vector2(data["x"], data["y"])
	facing = data["facing"]
	pose = data["pose"]
