extends Node
## Talking with the people around us. The page does the work, see web/voice.js, so for now this is only
## in browsers. The server hears from us what we do and tells the page who may hear whom.

signal changed
signal speaking_changed
signal devices_changed
signal screens_changed

## Whether we asked to be in voice, and whether we are connected by now.
var joined := false
var connected := false
var microphone_on := false
var camera_on := false
var deafened := false
## Who is talking right now, by person id. Only people we can hear, and ourselves.
var speaking: Array[int] = []
## Whether our screen is being shared, whose screens we could watch, and whose we do (0 for nobody's).
var sharing := false
var screens: Array[int] = []
var watching := 0
## {kind, id, label} for each microphone ("audioinput"), speaker ("audiooutput") and camera ("videoinput").
var devices: Array[Dictionary] = []
var chosen_devices := {}

## The object that web/voice.js makes. Null where there is no page.
var page: Object

var _callback: JavaScriptObject
var _sent := "off"


func _ready() -> void:
	Office.entered.connect(_on_entered)
	Office.entered.connect(_send_names)
	Office.person_joined.connect(func(_person: Person) -> void: _send_names())
	Office.person_changed.connect(func(_person: Person) -> void: _send_names())
	if OS.has_feature("web"):
		_callback = JavaScriptBridge.create_callback(
			func(arguments: Array) -> void: handle_report(str(arguments[0])))
		page = JavaScriptBridge.get_interface("offichatVoice")
		if page != null:
			page.listen(_callback)


func is_available() -> bool:
	return page != null and Office.has_voice


## Everyone starts with the microphone off.
func join() -> void:
	if not is_available() or joined:
		return
	joined = true
	_update()


func leave() -> void:
	if not joined:
		return
	page.leave()
	joined = false
	connected = false
	microphone_on = false
	camera_on = false
	deafened = false
	sharing = false
	watching = 0
	speaking.clear()
	speaking_changed.emit()
	screens.clear()
	screens_changed.emit()
	_update()


func toggle_microphone() -> void:
	if not connected:
		return
	if deafened:
		_set_deafened(false)
	page.setMicrophone(not microphone_on)


func toggle_camera() -> void:
	if connected:
		page.setCamera(not camera_on)


func toggle_deafened() -> void:
	if not connected:
		return
	if not deafened:
		page.setMicrophone(false)
	_set_deafened(not deafened)


func can_share_screen() -> bool:
	return page != null and page.canShareScreen()


func toggle_sharing() -> void:
	if connected:
		page.shareScreen(not sharing)


## Shows that person's screen in a window over the game, see web/screen_view.js. 0 closes it.
func watch(id: int) -> void:
	var title := ""
	if Office.people.has(id):
		title = tr("SCREEN_OF") % Office.people[id].display_name
	page.watch(id, title, tr("SCREEN_ENLARGE"), tr("SCREEN_CLOSE"))


func ask_for_devices() -> void:
	page.reportDevices()


func use_device(kind: String, id: String) -> void:
	chosen_devices[kind] = id
	page.useDevice(kind, id)


## A change that the page tells us about. It holds only what changed.
func handle_report(json: String) -> void:
	var report: Dictionary = JSON.parse_string(json)
	if report.has("speaking"):
		speaking.assign(report["speaking"])
		speaking_changed.emit()
	if report.has("screens"):
		screens.assign(report["screens"])
	if report.has("watching"):
		watching = report["watching"]
	if report.has("screens") or report.has("watching"):
		screens_changed.emit()
	if report.has("devices"):
		devices.assign(report["devices"])
		chosen_devices = report["chosen"]
		devices_changed.emit()
	if report.has("connected"):
		connected = report["connected"]
	if report.has("microphone"):
		microphone_on = report["microphone"]
	if report.has("camera"):
		camera_on = report["camera"]
	if report.has("sharing"):
		sharing = report["sharing"]
	if report.has("error"):
		Office.error_received.emit("ERROR_" + str(report["error"]).to_upper())
		if report.has("connected") and not connected:
			leave()
			return
	for key: String in ["connected", "microphone", "camera", "sharing"]:
		if report.has(key):
			_update()
			return


func _set_deafened(on: bool) -> void:
	deafened = on
	page.setDeafened(on)
	_update()


## After a reconnect the server has forgotten that we were in voice.
func _on_entered() -> void:
	_sent = "off"
	if joined and not is_available():
		leave()
	_update()


## The page shows them under the cameras.
func _send_names() -> void:
	if page == null:
		return
	var names := {}
	for person: Person in Office.people.values():
		names[str(person.id)] = person.display_name
	page.setNames(JSON.stringify(names))


func _update() -> void:
	var state := _state()
	if state != _sent:
		_sent = state
		Net.send("voice", {"state": state})
	changed.emit()


func _state() -> String:
	if not joined:
		return "off"
	if deafened:
		return "deafened"
	return "live" if microphone_on else "muted"
