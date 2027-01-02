class_name OfficeInfo
extends RefCounted
## An office as a whole: its name, who may come in, and what we may do there.

## Who may come in, in the order in which people choose from them.
const ENTRIES: Array[String] = ["invited", "ask", "open"]
const TEMPLATES: Array[String] = ["studio", "startup", "lounge", "hq", "empty"]
const NAME_MAX_LENGTH := 24
const TOPIC_MAX_LENGTH := 80


class Role:
	extends RefCounted
	## What the server knows, in its order.
	const RIGHTS: Array[String] = [
		"invite", "answerRequests", "editOffice", "announce", "moderate", "changeRoles", "claimDesk"]
	const NAME_MAX_LENGTH := 24

	var id: int
	## "owner", "admin", "member", "guest" or "custom".
	var kind: String
	var name: String
	var rights: Array[String] = []

	static func from_message(data: Dictionary) -> Role:
		var role := Role.new()
		role.id = int(data.get("id", 0))
		role.kind = str(data.get("kind", "guest"))
		role.name = str(data.get("name", ""))
		role.rights.assign(data.get("rights", []))
		return role

	func may(right: String) -> bool:
		return kind == "owner" or rights.has(right)

	## Whether the other role has nothing that this one lacks, so that we may hand it out.
	func is_above(other: Role) -> bool:
		return other.kind != "owner" and other.rights.all(may)

	## Roles that every office has are translated, until somebody gives them a name.
	func title() -> String:
		return name if name != "" else String(TranslationServer.translate("ROLE_" + kind.to_upper()))


var id: int
var name: String
var topic := ""
var entry := "invited"
var members := 0
var layout_version := 1
## Our own. In the search it is null.
var role: Role
## How many people ask to come in, if that is for us to know.
var waiting := 0
## Who is inside, if that is for us to know, and how many.
var people: Array[Person] = []
var online := 0
## Whether people can't take a free desk themselves.
var hands_out_desks := false
## From the search: whether we belong to it, or asked to.
var is_member := false
var is_waiting := false


static func from_message(data: Dictionary) -> OfficeInfo:
	var info := OfficeInfo.new()
	info.id = int(data["id"])
	info.name = data["name"]
	info.topic = data.get("topic", "")
	info.entry = data.get("entry", "invited")
	info.members = int(data.get("members", 0))
	info.layout_version = int(data.get("layoutVersion", 1))
	info.role = Role.from_message(data["role"]) if data.get("role") is Dictionary else null
	info.hands_out_desks = data.get("handsOutDesks", false)
	info.waiting = int(data.get("waiting", 0))
	info.is_member = data.get("isMember", false)
	info.is_waiting = data.get("isWaiting", false)
	return info


## Whether there is anything in the office's settings for us.
func may_manage() -> bool:
	return role != null and (
		role.may("invite") or role.may("answerRequests") or role.may("moderate") or role.may("changeRoles")
		or role.may("editOffice"))


func is_owner() -> bool:
	return role != null and role.kind == "owner"
