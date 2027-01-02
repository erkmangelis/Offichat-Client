extends Node2D
## The office: puts people on the map and connects the panels around it. There are two interfaces. In the game's own
## one we walk around ourselves, see GameView. In the quick one the game is in a corner of QuickView. The chat and the
## panels around voice move from one to the other.

const _AUTH_SCENE := "res://scenes/auth/auth_screen.tscn"
## Above the field that we type in, in the quick interface.
const _VOICE_BOTTOM := -72.0
const _AUTH_SCREEN := preload("res://scenes/auth/auth_screen.gd")
const _AVATAR_SCENE := preload("res://scenes/office/avatar.tscn")

const _GAME_ZOOM := 3.0
const _QUICK_ZOOM := 2.0
const _MAP_MARGIN := 4.0
const _CONNECTION_PLACE := Vector2(16, 16)
const _HANDS_BOTTOM := -16.0
## Above the button for touchscreens.
const _HANDS_BOTTOM_GAP := 90.0

var _avatars: Dictionary[int, Avatar] = {}
## People who left and are still walking to the door.
var _leavers: Dictionary[int, Avatar] = {}
var _is_quick := false
var _camera_places := {}
var _screen_places: Variant = null

@onready var _map_view: MapView = %MapView
@onready var _light: RoomLight = %Light
@onready var _walker: Walker = %Walker
@onready var _camera: Camera2D = %Camera
@onready var _chat: ChatPanel = %Chat
@onready var _roster: RosterPanel = %Roster
@onready var _profile: ProfileDialog = %Profile
@onready var _hands: HandsPanel = %Hands
@onready var _connection: ConnectionPanel = %Connection
@onready var _interaction: Interaction = %Interaction
@onready var _guide: Guide = %Guide
@onready var _sounds: OfficeSounds = %OfficeSounds
@onready var _quick: QuickView = %Quick
@onready var _inside: GameView = %Inside
@onready var _wheel: ActionWheel = %Wheel
@onready var _voice_bar: VoiceBar = %VoiceBar
@onready var _interact: Button = %Interact
@onready var _banner: Control = %Banner


func _ready() -> void:
	Office.entered.connect(_on_entered)
	Office.person_joined.connect(_add_avatar)
	Office.person_left.connect(_on_person_left)
	Office.person_changed.connect(func(person: Person) -> void: _avatars[person.id].refresh())
	Office.person_moved.connect(func(person: Person) -> void: _avatars[person.id].glide())
	Office.position_corrected.connect(_on_position_corrected)
	Office.emote_shown.connect(
		func(person: Person, emote: String) -> void: _avatars[person.id].show_emote(emote))
	Hands.shown.connect(_on_hands_shown)
	Office.chat_received.connect(_on_chat_received)
	Net.connection_lost.connect(_banner.show)
	Net.ended.connect(_leave)
	_roster.person_chosen.connect(_whisper_to)
	_roster.visit_requested.connect(_guide.go_to_person)
	_hands.offers_start = false
	_guide.walker = _walker
	Voice.approach_requested.connect(_guide.go_to_person)
	_interaction.walker = _walker
	_walker.steered.connect(_guide.cancel)
	_interaction.wheel_requested.connect(_open_wheel)
	_interaction.wheel_closed.connect(_wheel.close)
	_interaction.whisper_requested.connect(_whisper_to)
	_interaction.hands_requested.connect(_hands.toggle)
	_interaction.reach_requested.connect(_voice_bar.toggle_talk)
	_interaction.share_requested.connect(_inside.share)
	_interaction.leave_requested.connect(_on_sign_out)
	_wheel.closed.connect(func() -> void: _interaction.is_wheel_open = false)
	_interact.button_down.connect(_interaction.press)
	_interact.button_up.connect(_interaction.release)
	_quick.chat = _chat
	_quick.guide = _guide
	_quick.game_requested.connect(show_view.bind("game"))
	_quick.in_front.assign(_voice_bar.get_children())
	_quick.in_front.append_array([_profile, _banner, %Game] as Array[Control])
	for dock: VoiceDock in [_quick.dock, _quick.phone_dock]:
		dock.reach_requested.connect(_voice_bar.toggle_talk)
		dock.settings_requested.connect(_voice_bar.toggle_settings)
		dock.profile_requested.connect(_profile.open)
		dock.sign_out_requested.connect(_on_sign_out)
	_inside.guide = _guide
	_inside.corner.chat = _chat
	_inside.quick_requested.connect(show_view.bind("quick"))
	_inside.profile_requested.connect(_profile.open)
	_inside.settings_requested.connect(_voice_bar.toggle_settings)
	_inside.reach_requested.connect(_voice_bar.toggle_talk)
	_inside.sign_out_requested.connect(_on_sign_out)
	_inside.emote_chosen.connect(_send_emote)
	_inside.map.more_requested.connect(_roster.open_menu)
	_inside.in_front = [_banner, %Game, _hands, _connection, _interact] as Array[Control]
	_inside.covers.append_array([_profile, _wheel] as Array[Control])
	var hud := _wheel.get_parent()
	hud.add_child(_inside.dialogs)
	hud.move_child(_inside.dialogs, _wheel.get_index())
	_move_to(_roster, _quick.people_slot)
	_hands.theme = GameTheme.get_theme()
	get_window().size_changed.connect(_fit_window)
	_on_entered()
	show_view(Settings.view)


func _exit_tree() -> void:
	ScreenFit.apply(get_window())


func _process(_delta: float) -> void:
	if Office.me != null:
		_place_camera()
		_place_cameras()
		_place_screens()
		_interact.text = "E" if _interaction.hint() == "" else "E\n" + _interaction.hint()


## Both interfaces say where the pictures of shared screens go.
func _place_screens() -> void:
	var places := _quick.screen_places() if _is_quick else _inside.screen_places()
	if places != _screen_places:
		_screen_places = places
		Voice.place_screens(places)


## "quick" or "game". People can go from one to the other at any time.
func show_view(view: String) -> void:
	Settings.view = view
	_is_quick = view == "quick"
	_wheel.close()
	_inside.close_all()
	_voice_bar.close()
	_interaction.has_key = not _is_quick
	_walker.keys_on = not _is_quick
	_quick.visible = _is_quick
	_inside.visible = not _is_quick
	_hands.visible = not _is_quick
	_interact.visible = not _is_quick and DisplayServer.is_touchscreen_available()
	_hands.offset_bottom = _HANDS_BOTTOM - (_interact.size.y + _HANDS_BOTTOM_GAP if _interact.visible else 0.0)
	_move_to(_chat, _quick.chat_slot if _is_quick else _inside.corner.slot)
	_move_to(_voice_bar, _quick.voice_slot if _is_quick else _inside.voice_slot)
	_voice_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_voice_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_voice_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	if _is_quick:
		_voice_bar.offset_bottom = _VOICE_BOTTOM
		_voice_bar.offset_top = _VOICE_BOTTOM
		_move_to(_connection, _quick.connection_slot)
		_connection.position = Vector2.ZERO
		_quick.show_again()
	else:
		_move_to(_connection, _inside)
		# Behind a large screen.
		_inside.move_child(_connection, 1)
		_connection.position = _CONNECTION_PLACE
		_inside.corner.show_again()
	_fit_window()


func _move_to(panel: Control, slot: Control) -> void:
	if panel.get_parent() != slot:
		panel.reparent(slot, false)


func _fit_window() -> void:
	ScreenFit.apply(get_window())


## Keeps us in the middle of the part of the window where the game is seen, without going far past the map.
func _place_camera() -> void:
	var whole := get_viewport_rect().size
	var seen := _quick.hole() if _is_quick else Rect2(Vector2.ZERO, whole)
	var zoom := _QUICK_ZOOM if _is_quick or ScreenFit.is_narrow(get_window()) else _GAME_ZOOM
	var half := seen.size / 2.0 / zoom
	var margin := Vector2.ONE * (1.0 if _is_quick else _MAP_MARGIN) * Office.map.tile_size
	var least := half - margin
	var most := Vector2(Office.map.size * Office.map.tile_size) + margin - half
	var middle := Office.me.position
	for axis in 2:
		middle[axis] = (
			clampf(middle[axis], least[axis], most[axis]) if least[axis] < most[axis]
			else (least[axis] + most[axis]) / 2.0)
	_camera.zoom = Vector2.ONE * zoom
	_camera.position = middle + (whole / 2.0 - seen.get_center()) / zoom


func _open_wheel(actions: Array[Interaction.Action]) -> void:
	_interaction.is_wheel_open = true
	Sounds.play("wheel")
	var person := _interaction.person_near()
	_wheel.open(
		actions, get_viewport().get_canvas_transform() * (Office.me.position - Vector2(0, 10)),
		person.display_name if person != null else "")


func _send_emote(emote: String) -> void:
	Net.send("emote", {"emote": emote})


## On the open floor the pictures hang above the people we see. In a private room, in a call or during a
## game they are in a row on top.
func _place_cameras() -> void:
	if _is_quick:
		_send_camera_places(_quick.camera_places())
		return
	var places := {}
	if (
			Office.map.private_room_at(Office.me.position) == null
			and Office.call_state != "active"
			and Games.table < 0):
		for id in Voice.cameras:
			if _avatars.has(id):
				var place := _avatars[id].get_global_transform_with_canvas() * _avatars[id].top()
				if get_viewport_rect().has_point(place):
					var part := (place / get_viewport_rect().size).snappedf(0.001)
					places[str(id)] = [part.x, part.y]
	_send_camera_places(places)


func _send_camera_places(places: Dictionary) -> void:
	if places != _camera_places:
		_camera_places = places
		Voice.place_cameras(places)


## Not in _unhandled_input(), because the key may be let go over a panel.
func _input(event: InputEvent) -> void:
	if event.is_action_released("toggle_microphone"):
		Voice.release_microphone()
	elif event.is_action_released("interact"):
		_interaction.release()


func _unhandled_input(event: InputEvent) -> void:
	if Office.me == null or _profile.visible:
		return
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		# Opening a phone's keyboard makes the canvas lose the focus, and then Godot passes the tap on
		# to us as well. It was meant for the text field.
		if PhoneKeyboard.is_in_focused_field(get_viewport(), click.position):
			return
		get_viewport().gui_release_focus()
		_guide.cancel()
		_walker.go_to(Office.map.tile_at(get_canvas_transform().affine_inverse() * click.position))
	elif _wheel.handle_key(event):
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("open_chat"):
		if _is_quick:
			_chat.focus_input()
		else:
			_inside.corner.open()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("leave_chat"):
		if not _is_quick and not _voice_bar.close():
			_inside.handle_escape()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		if not _is_quick and not _inside.is_covered():
			_interaction.press()
	elif event.is_action_pressed("connection_stats"):
		_connection.toggle()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_microphone"):
		Voice.press_microphone()
	elif not _is_quick and not _hands.handle_key(event):
		for i in Avatar.EMOTES.size():
			if event.is_action_pressed("emote_%d" % (i + 1)):
				_send_emote(Avatar.EMOTES.keys()[i])


## Runs on arrival and again after every reconnect, when everything may have changed.
func _on_entered() -> void:
	_banner.hide()
	_avatars.clear()
	_leavers.clear()
	_map_view.show_map(Office.map)
	_light.show_map(Office.map)
	_map_view.show_lights(_light.lights)
	for person: Person in Office.people.values():
		_add_avatar(person)
	_walker.stop()
	_walker.resend()
	_come_in()


## We start outside, in front of the door, and walk to where we were before or to the entrance.
func _come_in() -> void:
	if Office.walk_to == null:
		return
	var tile: Vector2i = Office.walk_to
	Office.walk_to = null
	_sounds.play_door("door_open")
	var zone := Office.map.zone_at(Office.map.center_of(tile))
	if Walker.is_taken(tile) and zone != null:
		_guide.go_to_zone(zone)
	else:
		_walker.go_to(tile)


func _add_avatar(person: Person) -> void:
	# They were on their way out and turned around.
	_forget_leaver(person.id)
	var avatar: Avatar = _AVATAR_SCENE.instantiate()
	avatar.person = person
	avatar.lights = _light.lights
	avatar.daylight = _map_view.daylight
	_avatars[person.id] = avatar
	_map_view.things.add_child(avatar)


func _on_person_left(person: Person) -> void:
	var avatar := _avatars[person.id]
	_avatars.erase(person.id)
	_forget_leaver(person.id)
	_leavers[person.id] = avatar
	avatar.went_out.connect(_on_went_out.bind(avatar))
	avatar.leave()


func _on_went_out(avatar: Avatar) -> void:
	_sounds.play_door("door_close")
	# Whoever left by themselves already has this line.
	if avatar.person.is_lost:
		_chat.add_note(tr("CHAT_LEFT") % avatar.person.display_name)
	_forget_leaver(avatar.person.id)


func _forget_leaver(id: int) -> void:
	if _leavers.has(id):
		_leavers[id].queue_free()
		_leavers.erase(id)


func _whisper_to(person: Person) -> void:
	if _is_quick:
		_quick.open_whisper(person)
	else:
		_inside.corner.whisper_to(person)


func _on_position_corrected(_position: Vector2) -> void:
	_walker.stop()
	_walker.resend()


func _on_chat_received(message: ChatMessage) -> void:
	# Office-wide messages are for the panel; bubbles show who is talking around us.
	if message.scope == ChatMessage.NEARBY and _avatars.has(message.from):
		_avatars[message.from].say(message.text)


func _on_hands_shown(hands: Array) -> void:
	for hand: Dictionary in hands:
		var id := int(hand["id"])
		if _avatars.has(id):
			_avatars[id].show_hand(hand["hand"], hand["outcome"])


func _on_sign_out() -> void:
	_sounds.play_door("door_close")
	Session.sign_out()
	_leave("")


func _leave(reason: String) -> void:
	if reason == "ENDED_SIGNED_OUT":
		Settings.token = ""
	_AUTH_SCREEN.farewell = reason
	Voice.leave()
	Office.leave()
	get_tree().change_scene_to_file(_AUTH_SCENE)
