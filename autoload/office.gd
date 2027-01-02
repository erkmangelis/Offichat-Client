extends Node
## What this client knows about the office: the map, the people and the chat. Scenes read it and
## listen to its signals; only messages from the server change it, except for our own position.

signal entered
## Somebody saved another layout while we are inside. "map" is new, and people may stand elsewhere.
signal rebuilt
## The name of the office, or what we may do in it.
signal changed
## Who waits at the door.
signal requests_changed
## Whose desk is whose, or what lies on them.
signal desks_changed
## Another pet, another look or name, or none.
signal pet_changed
signal pet_moved
signal person_joined(person: Person)
signal person_left(person: Person)
signal person_changed(person: Person)
signal person_moved(person: Person)
signal position_corrected(position: Vector2)
signal emote_shown(person: Person, emote: String)
signal chat_received(message: ChatMessage)
signal error_received(key: String)
signal call_changed
signal call_missed(person: Person)

## Null on servers that only have one office.
var info: OfficeInfo
## Who asks to come in. Only those who may answer get to know.
var requests: Array[JoinRequest] = []
var map: OfficeMap
## All desks on the map, in its order.
var desks: Array[Desk] = []
## Whether this server knows of desks that belong to somebody.
var has_desks := false
## The animal that lives here, or null.
var pet: Pet
var walk_speed := 90.0
var nearby_radius := 96.0
## Whether this server offers voice.
var has_voice := false
var people: Dictionary[int, Person] = {}
var history: Array[ChatMessage] = []
## The channels for messages to the whole office.
var text_channels: Array[String] = []
## Where we go after coming in through the door, or null.
var walk_to: Variant = null
var me: Person
## "" when there is no call, or "calling", "ringing" (they call us) or "active", and with whom.
var call_state := ""
var call_with: Person
## Everyone else in our call, and whom we are calling into it.
var call_people: Array[Person] = []
var call_inviting: Person

var _declined := false
var _desk_data := []


func _ready() -> void:
	Net.message_received.connect(handle_message)


func leave() -> void:
	Net.close()
	_set_call("", null)
	people.clear()
	history.clear()
	me = null
	map = null
	info = null
	requests.clear()
	desks.clear()
	has_desks = false
	pet = null


## Whether our role has a right, see OfficeInfo.RIGHTS.
func may(right: String) -> bool:
	return info != null and info.role.may(right)


## What is written at the door.
func title() -> String:
	return info.name if info != null else "Offichat"


## Our own desk here, or null.
func my_desk() -> Desk:
	for desk in desks:
		if me != null and desk.owner == me.id:
			return desk
	return null


## Whether we may take a free desk.
func may_claim_desk() -> bool:
	return has_desks and (may("editOffice") or (may("claimDesk") and not info.hands_out_desks))


## The desk that somebody on this tile sits at, or null.
func desk_of_seat(tile: Vector2i) -> Desk:
	var seat := map.seat_at(tile)
	var item := map.desk_at(seat) if seat != null else null
	for desk in desks:
		if desk.item == item:
			return desk
	return null


## Whether this seat is at the desk of somebody else, who wants to find it as they left it.
func is_kept_seat(tile: Vector2i) -> bool:
	var desk := desk_of_seat(tile)
	return desk != null and desk.owner != 0 and desk.owner != me.id


## Talking with others, wherever they are. They hear only each other, and nobody else hears them. During a
## call this brings one more person into it.
func start_call(person: Person) -> void:
	Net.send("call", {"to": person.id})


func stroke_pet() -> void:
	Net.send("strokePet")


## Asks the pet to come along, or to stay where it is.
func call_pet(on: bool) -> void:
	Net.send("callPet", {"on": on})


func can_call() -> bool:
	return call_state == "" or (call_state == "active" and call_inviting == null and Talk.has("groupCalls"))


func answer_call(accept: bool) -> void:
	_declined = not accept
	Net.send("answer", {"accept": accept})


func hang_up() -> void:
	Net.send("hangUp")


func handle_message(message: Dictionary) -> void:
	match message.get("t"):
		"welcome":
			_handle_welcome(message)
		"joined":
			var person := Person.from_message(message["player"])
			person.is_back = message.get("back", false)
			people[person.id] = person
			person_joined.emit(person)
		"left":
			var person: Person = people.get(int(message["id"]))
			if person != null:
				people.erase(person.id)
				person.is_lost = message.get("lost", false)
				person_left.emit(person)
		"moves":
			for move: Dictionary in message["moves"]:
				var person: Person = people.get(int(move["id"]))
				# We already are where we said we would be.
				if person != null and person != me:
					person.apply_move(move)
					person_moved.emit(person)
		"correct":
			me.position = Vector2(message["x"], message["y"])
			position_corrected.emit(me.position)
		"player":
			_handle_player(message["player"])
		"emote":
			var person: Person = people.get(int(message["id"]))
			if person != null:
				emote_shown.emit(person, message["emote"])
		"chat":
			chat_received.emit(ChatMessage.from_message(message))
		"call":
			_handle_call(message)
		"office":
			info = OfficeInfo.from_message(message["office"])
			changed.emit()
		"desks":
			_read_desks(message["desks"])
		"pet":
			pet = Pet.from_message(message["pet"]) if message.get("pet") is Dictionary else null
			pet_changed.emit()
		"petMoved":
			if pet != null:
				pet.move(message["place"])
				pet_moved.emit()
		"layout":
			_handle_layout(message)
		"requests":
			requests = JoinRequest.list_from(message["waiting"])
			requests_changed.emit()
		"error":
			error_received.emit(Session.error_key(message["code"]))


## Who would get a nearby message from me right now. The server decides; this only predicts it, so
## that people can see who is listening before they speak.
func listeners() -> Array[Person]:
	var result: Array[Person] = []
	var my_room := map.private_room_at(me.position)
	for person: Person in people.values():
		if person == me:
			continue
		var room := map.private_room_at(person.position)
		if my_room != null or room != null:
			if my_room == room:
				result.append(person)
		elif me.position.distance_to(person.position) <= nearby_radius:
			result.append(person)
	return result


## Finds someone by name for a whisper. Ignores case, and prefers an exact match.
func find_person(display_name: String) -> Person:
	var found: Person = null
	for person: Person in people.values():
		if person == me:
			continue
		if person.display_name == display_name:
			return person
		if person.display_name.to_lower() == display_name.to_lower():
			found = person
	return found


func _handle_welcome(message: Dictionary) -> void:
	map = OfficeMap.from_message(message["map"])
	info = OfficeInfo.from_message(message["office"]) if message.get("office") is Dictionary else null
	requests = JoinRequest.list_from(message.get("requests", []))
	has_desks = message.get("desks") is Array
	_read_desks(message["desks"] if has_desks else [])
	pet = Pet.from_message(message["pet"]) if message.get("pet") is Dictionary else null
	walk_speed = message["walkSpeed"]
	nearby_radius = message["nearbyRadius"]
	has_voice = message.get("voice", false)
	text_channels.assign(message.get("textChannels", []))
	var goal: Variant = message.get("walkTo")
	walk_to = Vector2i(int(goal["x"]), int(goal["y"])) if goal is Dictionary else null
	people.clear()
	for data: Dictionary in message["players"]:
		var person := Person.from_message(data)
		people[person.id] = person
	me = people[int(message["selfId"])]
	# The server ends calls when the connection is lost.
	_set_call("", null)
	history.clear()
	for data: Dictionary in message["history"]:
		history.append(ChatMessage.from_message(data))
	entered.emit()


func _handle_layout(message: Dictionary) -> void:
	map = OfficeMap.from_message(message["map"])
	if info != null:
		info.layout_version = int(message["layoutVersion"])
	# Who has which comes right after this.
	_read_desks(_desk_data)
	for place: Dictionary in message["places"]:
		var person: Person = people.get(int(place["id"]))
		if person != null:
			person.apply_move(place)
	rebuilt.emit()


func _read_desks(data: Array) -> void:
	_desk_data = data
	desks = Desk.list_for(map, data)
	desks_changed.emit()


func _handle_call(message: Dictionary) -> void:
	var was_ringing := call_state == "ringing" and not _declined
	_declined = false
	var person: Person = people.get(int(message["with"]))
	if message["state"] == "ended":
		_set_call("", null)
		if was_ringing and person != null:
			call_missed.emit(person)
	else:
		var others: Array[Person] = []
		for id: float in message.get("people", [message["with"]]):
			if people.has(int(id)):
				others.append(people[int(id)])
		_set_call(message["state"], person, others, people.get(int(message.get("inviting", -1))))


func _set_call(state: String, person: Person, others: Array[Person] = [], inviting: Person = null) -> void:
	if state == call_state and others == call_people and inviting == call_inviting:
		return
	call_state = state
	call_with = person
	call_people = others
	call_inviting = inviting
	call_changed.emit()


func _handle_player(data: Dictionary) -> void:
	var person: Person = people.get(int(data["id"]))
	if person == null:
		return
	# Keep the position we have: for ourselves it is newer than the server's.
	person.apply_profile(data)
	person_changed.emit(person)
