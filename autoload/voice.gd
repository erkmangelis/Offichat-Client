extends Node
## Talking with the people around us. The page does the work, see web/voice.js, so for now this is only
## in browsers. The server hears from us what we do and tells the page who may hear whom.

signal changed
signal speaking_changed
signal devices_changed
signal screens_changed
## We want to see something of theirs, but are too far away.
signal approach_requested(person: Person)
signal test_changed
signal recording_changed
## Someone we hear, or we ourselves, said this. Until it is final, the next one replaces it.
signal captioned(person: Person, text: String, final: bool)

## Idle people are marked as away after some minutes.
const _TALKING_EVERY_MSEC := 60_000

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
## Whether that screen is in a small window above all others.
var popped := false
## What we share: "monitor", "window", "browser" or "" when that is not known.
var surface := ""
## Whether its sound goes along: "on", "off", or "none" when there is none to send.
var screen_sound := "none"
## Whose screen we watch as soon as we are in voice. 0 for nobody's.
var _to_watch := 0
## Whose cameras the page shows, ours included.
var cameras: Array[int] = []
## Who may hear us right now, as the server said.
var heard_by: Array[int] = []
## Whether we record, and who allowed it so far.
var recording := false
var recorded: Array[int] = []
## The recorders that we allowed to keep our voice.
var allowed_recorders: Array[int] = []
## {kind, id, label} for each microphone ("audioinput"), speaker ("audiooutput") and camera ("videoinput").
var devices: Array[Dictionary] = []
var chosen_devices := {}

## How we want to talk and hear. The page remembers these.
var push_to_talk := false
var stereo := false
var blur := false
var captions := false
var volumes := {}
## How loud the screen is that we watch, from 0 to 1, and whether it is muted for now.
var screen_volume := 0.7
var screen_muted := false
## How we share: "text", "balanced" or "smooth", and whether with the sound.
var screen_quality := "text"
var wants_screen_sound := true
## While we try the microphone: how loud it is, from 0 to 1.
var testing := false
var level := 0.0
## How much sound gets lost, in percent, and how long it takes to the media server, in milliseconds. -1 when
## not known.
var loss := -1.0
var delay := -1

## The object that web/voice.js makes. Null where there is no page.
var page: Object

var _callback: JavaScriptObject
var _sent := "off"
var _talked_at := 0
## How it was before a call or an announcement, which turn the microphone on. Null in between.
var _before: Variant = null
var _was_in_call := false


func _ready() -> void:
	Office.entered.connect(_on_entered)
	Office.entered.connect(_send_names)
	Office.call_changed.connect(_on_call_changed)
	Office.person_joined.connect(func(_person: Person) -> void: _send_names())
	Office.person_changed.connect(_on_person_changed)
	Net.message_received.connect(_on_message)
	if OS.has_feature("web"):
		_callback = JavaScriptBridge.create_callback(
			func(arguments: Array) -> void: handle_report(str(arguments[0])))
		page = JavaScriptBridge.get_interface("offichatVoice")
		if page != null:
			page.listen(_callback)
			load_preferences()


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
	popped = false
	surface = ""
	screen_sound = "none"
	_to_watch = 0
	loss = -1.0
	delay = -1
	speaking.clear()
	speaking_changed.emit()
	screens.clear()
	cameras.clear()
	heard_by.clear()
	recording = false
	recorded.clear()
	allowed_recorders.clear()
	recording_changed.emit()
	screens_changed.emit()
	_update()


## Only for admins: everyone in voice hears us, until this is turned off.
func toggle_announcing() -> void:
	var on := not Office.me.announcing
	if not connected:
		return
	Net.send("announce", {"on": on})
	if on:
		_open_for_talking()
	else:
		_go_back()


func load_preferences() -> void:
	var saved: Dictionary = JSON.parse_string(page.getPreferences())
	page.setLanguage(_language())
	push_to_talk = saved["pushToTalk"]
	stereo = saved["stereo"]
	blur = saved["blur"]
	captions = saved["captions"] and page.canCaption()
	volumes = saved["volumes"]
	screen_volume = saved.get("screenVolume", screen_volume)
	screen_quality = saved.get("screenQuality", screen_quality)
	wants_screen_sound = saved.get("screenSound", wants_screen_sound)


## The microphone key or button went down.
func press_microphone() -> void:
	if not push_to_talk:
		toggle_microphone()
	elif connected and not deafened:
		page.setMicrophone(true)
		# Others don't get to know each press, but we are not idle.
		if Time.get_ticks_msec() - _talked_at > _TALKING_EVERY_MSEC:
			_talked_at = Time.get_ticks_msec()
			Net.send("voice", {"state": _sent})


func release_microphone() -> void:
	if push_to_talk and connected:
		page.setMicrophone(false)


func set_push_to_talk(on: bool) -> void:
	push_to_talk = on
	page.setPreference("pushToTalk", on)
	if connected:
		page.setMicrophone(false)
	_update()


## Left and right need another way to play the sound, so this joins again.
func set_stereo(on: bool) -> void:
	stereo = on
	page.setPreference("stereo", on)
	if joined:
		leave()
		join()


## Blurs what is behind us in our camera's picture.
func set_blur(on: bool) -> void:
	blur = on
	page.setPreference("blur", on)


## Others can then read what we say while our microphone is on.
func set_captions(on: bool) -> void:
	captions = on
	page.setLanguage(_language())
	page.setPreference("captions", on)


func set_recording(on: bool) -> void:
	page.setRecording(on)


## Those who record and hear us.
func recorders() -> Array[Person]:
	var result: Array[Person] = []
	for id in heard_by:
		var person: Person = Office.people.get(id)
		if person != null and person.recording:
			result.append(person)
	return result


## Until we allow it, our voice is not in their recording.
func allow_recording(recorder: Person, allow: bool) -> void:
	Net.send("allowRecording", {"id": recorder.id, "allow": allow})
	if allow:
		allowed_recorders.append(recorder.id)
	else:
		allowed_recorders.erase(recorder.id)
	recording_changed.emit()


## Hangs the pictures of these people above their heads: person id to a place in parts of the window. The
## others are in a row on top.
func place_cameras(places: Dictionary) -> void:
	page.placeCameras(JSON.stringify(places))


## From 0 to 1, on top of what the distance does.
func volume_of(id: int) -> float:
	return volumes.get(str(id), 1.0)


func set_volume(id: int, volume: float) -> void:
	volumes[str(id)] = volume
	page.setPersonVolume(id, volume)


func test_microphone(on: bool) -> void:
	page.testMicrophone(on)


## Answers with a new loss and delay.
func measure() -> void:
	if connected:
		page.measure()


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


## Shares something else, and whoever watches keeps watching.
func change_screen() -> void:
	page.changeScreen()


## Works before sharing and during it.
func set_screen_quality(quality: String) -> void:
	screen_quality = quality
	page.setPreference("screenQuality", quality)
	screens_changed.emit()


## For the next time we choose what to share.
func set_wants_screen_sound(on: bool) -> void:
	wants_screen_sound = on
	page.setPreference("screenSound", on)


## While we share. A screen that was shared without its sound has to be chosen again for it.
func toggle_screen_sound() -> void:
	if screen_sound == "none":
		set_wants_screen_sound(true)
		change_screen()
	else:
		page.setScreenSound(screen_sound == "off")


func set_screen_volume(volume: float) -> void:
	screen_muted = false
	screen_volume = volume
	page.setScreenVolume(volume)


func toggle_screen_muted() -> void:
	screen_muted = not screen_muted
	page.setScreenVolume(0.0 if screen_muted else screen_volume)


func can_pop_out() -> bool:
	return page != null and page.canPopOut()


## Moves the screen that we watch to a small window above all others, or back.
func pop_out() -> void:
	page.popOut()


func enlarge_screen() -> void:
	page.enlargeScreen()


## Where the pictures go: "watched" and "own" to a place, and "holes" for what is in front of them. Without
## any, the screen that we watch is in a window over the game.
func place_screens(places: Variant) -> void:
	if page != null:
		page.placeScreens(JSON.stringify(places))


## Those who watch this person's screen.
func watchers_of(person: Person) -> Array[Person]:
	var result: Array[Person] = []
	if person.sharing:
		for other: Person in Office.people.values():
			if other.watching == person.id:
				result.append(other)
	return result


## Shows that person's screen, see web/screen_view.js. 0 closes it.
func watch(id: int) -> void:
	var title := ""
	if Office.people.has(id):
		title = tr("SCREEN_OF") % Office.people[id].display_name
	page.watch(id, title, tr("SCREEN_ENLARGE"), tr("SCREEN_CLOSE"), tr("SCREEN_AWAY"))


## The window with the screen is always above the game. This hides it while something else needs the place.
func cover_screen(on: bool) -> void:
	if page != null:
		page.coverScreen(on)


## Starts or stops watching that person's screen. Joins voice and walks there when that is needed.
func toggle_watch(person: Person) -> void:
	if watching == person.id:
		watch(0)
		return
	if connected:
		watch(person.id)
	else:
		_to_watch = person.id
		join()
	if not screens.has(person.id) and not Office.listeners().has(person):
		approach_requested.emit(person)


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
	if report.has("talkKey") and connected:
		if report["talkKey"]:
			press_microphone()
		else:
			release_microphone()
	if report.has("caption"):
		captioned.emit(Office.me, report["caption"]["text"], report["caption"]["final"])
	if report.has("captions"):
		captions = report["captions"]
	if report.has("heardBy"):
		heard_by.assign(report["heardBy"])
	if report.has("recording"):
		recording = report["recording"]
	if report.has("recorded"):
		recorded.assign(report["recorded"])
	if report.has("heardBy") or report.has("recording") or report.has("recorded"):
		recording_changed.emit()
	if report.has("screens"):
		screens.assign(report["screens"])
	if report.has("watching"):
		watching = report["watching"]
	if report.has("popped"):
		popped = report["popped"]
	if report.has("surface"):
		surface = report["surface"]
	if report.has("screenSound"):
		screen_sound = report["screenSound"]
	if report.has("cameras"):
		cameras.assign(report["cameras"])
	if report.has("screens") or report.has("watching") or report.has("popped") or report.has("surface"):
		screens_changed.emit()
	if report.has("devices"):
		devices.assign(report["devices"])
		chosen_devices = report["chosen"]
		devices_changed.emit()
	if report.has("testing"):
		testing = report["testing"]
	if report.has("level"):
		level = report["level"]
		test_changed.emit()
	if report.has("quality"):
		var quality: Dictionary = report["quality"]
		loss = -1.0 if quality["loss"] == null else float(quality["loss"])
		delay = -1 if quality["delay"] == null else int(quality["delay"])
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
			break
	if connected and _to_watch != 0:
		var id := _to_watch
		_to_watch = 0
		watch(id)


func _on_call_changed() -> void:
	if page == null:
		return
	# More people may come into the call, which must not open a closed microphone.
	var is_in_call := Office.call_state == "active"
	if is_in_call and not _was_in_call:
		_open_for_talking()
	elif Office.call_state == "":
		_go_back()
	_was_in_call = is_in_call


func _open_for_talking() -> void:
	if _before == null:
		_before = {"joined": joined, "microphone": microphone_on}
	join()
	if deafened:
		_set_deafened(false)
	if not push_to_talk:
		page.setMicrophone(true)


## Nobody should hear us by accident after a call.
func _go_back() -> void:
	if _before == null:
		return
	var before: Dictionary = _before
	_before = null
	if not before["joined"]:
		leave()
	elif not before["microphone"] and joined:
		page.setMicrophone(false)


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


func _on_message(message: Dictionary) -> void:
	if message.get("t") == "caption" and Office.people.has(int(message["id"])):
		captioned.emit(Office.people[int(message["id"])], message["text"], message["final"])


func _on_person_changed(person: Person) -> void:
	_send_names()
	# The next recording needs a new yes.
	if not person.recording:
		allowed_recorders.erase(person.id)
	recording_changed.emit()


## The page shows them under the cameras.
func _send_names() -> void:
	if page == null:
		return
	var names := {}
	for person: Person in Office.people.values():
		names[str(person.id)] = person.display_name
	page.setNames(JSON.stringify(names))


func _language() -> String:
	return "tr-TR" if TranslationServer.get_locale().begins_with("tr") else "en-US"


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
	# Holding a key would change this all the time. The ring shows who talks.
	return "live" if microphone_on and not push_to_talk else "muted"
