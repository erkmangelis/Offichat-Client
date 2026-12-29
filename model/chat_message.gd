class_name ChatMessage
extends RefCounted

const NEARBY := "nearby"
const OFFICE := "office"
const WHISPER := "whisper"

var from: int
var sender_name: String
var scope: String
var text: String
## Who a whisper is for, or 0.
var to: int


static func from_message(data: Dictionary) -> ChatMessage:
	var message := ChatMessage.new()
	message.from = int(data["from"])
	message.sender_name = data["name"]
	message.scope = data["scope"]
	message.text = data["text"]
	message.to = int(data.get("to", 0))
	return message
