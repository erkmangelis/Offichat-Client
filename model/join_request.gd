class_name JoinRequest
extends RefCounted
## Somebody who stands at the door and asks to come in.

var id: int
var name: String
var note: String
var look: Look


static func list_from(data: Array) -> Array[JoinRequest]:
	var result: Array[JoinRequest] = []
	for entry: Dictionary in data:
		var request := JoinRequest.new()
		request.id = int(entry["id"])
		request.name = entry["name"]
		request.note = entry.get("note", "")
		request.look = Look.from_message(entry["appearance"])
		result.append(request)
	return result
