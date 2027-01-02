extends Node
## The offices that we belong to, and everything about them that isn't the life inside: opening one, finding one,
## invitations, and signing in with Google. What happens inside is in Office.

## The street is new: our offices, who is inside, and our requests.
signal street_changed
## We know now whether people can sign in with Google here.
signal services_changed

const CODE_MAX_LENGTH := 12
const _MAP_PATH := "/api/offices/%d/map"

## Somebody's answer to our request to come in.
class Asked:
	extends RefCounted
	var office: int
	var name: String
	var is_declined := false


var street: Array[OfficeInfo] = []
var asked: Array[Asked] = []
## How many more offices we may open.
var may_open := 0
## Ourselves, for whoever isn't in an office. Null until the street has arrived.
var me_name := ""
var me_id := 0
var me_look: Look
## Whether the last look at the street got an answer.
var is_loaded := false
## The code that somebody invited us with, until we used it or said no.
var invitation := ""
## What Google's page brought back: a code, "failed", or "" for nothing.
var google_code := ""
var has_google := false
## Whether whoever just opened an office should invite people as soon as they are inside.
var invites_on_arrival := false

var _maps: Dictionary[String, Dictionary] = {}
var _templates := {}


func _ready() -> void:
	if not OS.has_feature("web"):
		return
	invitation = clean_code(str(JavaScriptBridge.eval(
		"new URLSearchParams(location.search).get('invite') || ''", true)))
	google_code = str(JavaScriptBridge.eval(
		"new URLSearchParams(location.hash.slice(1)).get('google') || ''", true))
	if google_code != "":
		# It works only once, and shouldn't stay in the history of the browser.
		_clean_address(invitation)


## Asks the server what it offers, once. Without an answer it stays as it was.
func look_for_services() -> void:
	var answer := await Session.request(HTTPClient.METHOD_GET, "/api/info")
	if not answer.has("code"):
		has_google = answer.get("google", false)
		services_changed.emit()


## Returns what went wrong, as a translation key, or "".
func refresh() -> String:
	var answer := await Session.request(HTTPClient.METHOD_GET, "/api/offices")
	if answer.has("code"):
		return Session.error_key(answer["code"])
	read_street(answer)
	return ""


func read_street(answer: Dictionary) -> void:
	street.clear()
	for entry: Dictionary in answer["offices"]:
		var info := OfficeInfo.from_message(entry["office"])
		for data: Dictionary in entry["people"]:
			info.people.append(Person.from_message(data))
		info.online = info.people.size()
		street.append(info)
	asked.clear()
	for entry: Dictionary in answer.get("requests", []):
		var request := Asked.new()
		request.office = int(entry["officeId"])
		request.name = entry["name"]
		request.is_declined = entry.get("state", "waiting") == "declined"
		asked.append(request)
	may_open = int(answer.get("mayOpen", 0))
	if answer.get("me") is Dictionary:
		me_id = int(answer["me"]["playerId"])
		me_name = answer["me"]["displayName"]
		me_look = Look.from_message(answer["me"]["appearance"])
	is_loaded = true
	street_changed.emit()


## For when somebody signs out.
func forget() -> void:
	street.clear()
	asked.clear()
	_maps.clear()
	me_look = null
	me_name = ""
	is_loaded = false


func my_id() -> int:
	return Office.me.id if Office.me != null else me_id


func find(id: int) -> OfficeInfo:
	for info in street:
		if info.id == id:
			return info
	return null


## The map of an office as the server sends it, or an empty dictionary. Somebody who is invited shows the code.
func map_of(id: int, version: int, code := "") -> Dictionary:
	var key := "%d/%d" % [id, version]
	if not _maps.has(key):
		var path := _MAP_PATH % id + ("?code=" + code.uri_encode() if code != "" else "")
		var answer := await Session.request(HTTPClient.METHOD_GET, path)
		if answer.has("code"):
			return {}
		# Another version may have been saved since we heard of this one.
		_maps["%d/%d" % [id, int(answer["layoutVersion"])]] = answer["map"]
		_maps[key] = answer["map"]
	return _maps[key]


## The newest map, and its "layoutVersion". For the editor.
func load_layout(id: int) -> Dictionary:
	return await Session.request(HTTPClient.METHOD_GET, _MAP_PATH % id)


func save_layout(id: int, layout: Dictionary) -> Dictionary:
	return await Session.request(HTTPClient.METHOD_PUT, _MAP_PATH % id, layout)


func templates() -> Dictionary:
	if _templates.is_empty():
		var answer := await Session.request(HTTPClient.METHOD_GET, "/api/templates")
		if not answer.has("code"):
			_templates = answer
	return _templates


## Each of these returns the answer of the server, which has a "code" when it says no.
func create(title: String, entry: String, template: String) -> Dictionary:
	return await Session.request(
		HTTPClient.METHOD_POST, "/api/offices", {"name": title, "entry": entry, "template": template})


func search(words: String) -> Array[OfficeInfo]:
	var result: Array[OfficeInfo] = []
	var answer := await Session.request(HTTPClient.METHOD_GET, "/api/offices/search?q=" + words.uri_encode())
	for entry: Dictionary in answer.get("list", []):
		var info := OfficeInfo.from_message(entry["office"])
		info.online = int(entry["online"])
		result.append(info)
	return result


func ask(id: int, note: String) -> Dictionary:
	return await Session.request(HTTPClient.METHOD_POST, "/api/offices/%d/requests" % id, {"note": note})


func stop_asking(id: int) -> Dictionary:
	return await Session.request(HTTPClient.METHOD_DELETE, "/api/offices/%d/requests" % id)


func answer_request(id: int, who: int, accept: bool) -> Dictionary:
	return await Session.request(
		HTTPClient.METHOD_POST, "/api/offices/%d/requests/%d" % [id, who], {"accept": accept})


func manage(id: int) -> Dictionary:
	return await Session.request(HTTPClient.METHOD_GET, "/api/offices/%d/manage" % id)


## Anything else about one office. "path" comes after its address.
func change(id: int, method: HTTPClient.Method, path := "", body: Variant = null) -> Dictionary:
	return await Session.request(method, "/api/offices/%d%s" % [id, path], body)


func look_at_invitation(code: String) -> Dictionary:
	return await Session.request(HTTPClient.METHOD_GET, "/api/invitations/" + code.uri_encode())


func accept_invitation(code: String) -> Dictionary:
	return await Session.request(HTTPClient.METHOD_POST, "/api/invitations/" + code.uri_encode())


func forget_invitation() -> void:
	invitation = ""
	if OS.has_feature("web"):
		_clean_address("")


## People also paste the whole link.
static func clean_code(text: String) -> String:
	var code := text.get_slice("invite=", 1) if text.contains("invite=") else text.strip_edges().trim_suffix("/").get_file()
	return code.get_slice("&", 0).replace(" ", "").to_upper().left(CODE_MAX_LENGTH)


static func link_to(code: String) -> String:
	return "%s/i/%s" % [Settings.server_url, code]


## Google's page opens in this tab. The apps can't do that, so there it opens in the browser, which shows a code
## to type here. Returns whether that is so.
func open_google(to_connect: bool) -> bool:
	var is_page := OS.has_feature("web") and not bool(JavaScriptBridge.eval("Boolean(window.offichatDesktop)", true))
	var address := "%s/api/auth/google/start?invite=%s&app=%s" % [
		Settings.server_url, invitation.uri_encode(), "false" if is_page else "true"]
	Settings.connects_google = to_connect and is_page
	if is_page:
		JavaScriptBridge.eval("location.href = %s" % JSON.stringify(address), true)
	else:
		OS.shell_open(address)
	return not is_page


func connect_google(code: String) -> String:
	var answer := await Session.request(HTTPClient.METHOD_POST, "/api/auth/google/connect", {"code": code})
	return Session.error_key(answer["code"]) if answer.has("code") else ""


func is_google_connected() -> bool:
	return (await Session.request(HTTPClient.METHOD_GET, "/api/auth/google/connected")).get("connected", false)


static func _clean_address(code: String) -> void:
	JavaScriptBridge.eval("history.replaceState(null, '', location.pathname + %s)" % JSON.stringify(
		"?invite=" + code.uri_encode() if code != "" else ""), true)
