extends Node2D
## The office: puts people on the map and connects the panels around it. There are two interfaces. In the game's own
## one we walk around ourselves, see GameView. In the quick one the game is in a corner of QuickView. The chat and the
## panels around voice move from one to the other.

const _AUTH_SCENE := "res://scenes/auth/auth_screen.tscn"
const _STREET_SCENE := "res://scenes/street/street.tscn"
## Above the field that we type in, in the quick interface.
const _VOICE_BOTTOM := -72.0
const _AUTH_SCREEN := preload("res://scenes/auth/auth_screen.gd")
const _STREET := preload("res://scenes/street/street.gd")
const _AVATAR_SCENE := preload("res://scenes/office/avatar.tscn")

const _GAME_ZOOM := 3.0
const _QUICK_ZOOM := 2.0
const _MAP_MARGIN := 4.0
## Below the name of the office and the way to our desk.
const _CONNECTION_PLACE := Vector2(16, 132)
const _PET_BUTTON_HEIGHT := 46.0
const _HANDS_BOTTOM := -16.0
## Above the button for touchscreens.
const _HANDS_BOTTOM_GAP := 90.0

var _avatars: Dictionary[int, Avatar] = {}
## People who left and are still walking to the door.
var _leavers: Dictionary[int, Avatar] = {}
var _dialogs := OfficeDialogs.new()
var _desk_card := DeskCard.new()
var _pet_card := PetCard.new()
## Both of them, for the place that each interface has for them.
var _cards := UiParts.column(10)
var _pet_view: PetView
var _visitors := DoorVisitors.new()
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
	Office.rebuilt.connect(_on_rebuilt)
	Office.changed.connect(_show_sign)
	Office.desks_changed.connect(_show_desks)
	Office.pet_changed.connect(_show_pet)
	Office.pet_moved.connect(func() -> void:
		if _pet_view != null:
			_pet_view.glide())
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
	_interaction.pet_card = _pet_card
	_walker.steered.connect(_guide.cancel)
	_interaction.wheel_requested.connect(_open_wheel)
	_interaction.wheel_closed.connect(_wheel.close)
	_interaction.whisper_requested.connect(_whisper_to)
	_interaction.hands_requested.connect(_hands.toggle)
	_interaction.reach_requested.connect(_voice_bar.toggle_talk)
	_interaction.share_requested.connect(_inside.share)
	_interaction.leave_requested.connect(_to_street)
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
	_inside.menu.leave_requested.connect(_to_street)
	_inside.menu.invite_requested.connect(_dialogs.invite)
	_inside.menu.manage_requested.connect(_dialogs.manage)
	_inside.menu.edit_requested.connect(_dialogs.edit)
	for button: OfficeButton in [_inside.office, _quick.office]:
		button.leave_requested.connect(_to_street)
		button.invite_requested.connect(_dialogs.invite)
		button.manage_requested.connect(_dialogs.manage)
		button.edit_requested.connect(_dialogs.edit)
	_inside.emote_chosen.connect(_send_emote)
	_inside.map.more_requested.connect(_roster.open_menu)
	_inside.in_front = [_banner, %Game, _hands, _connection, _interact] as Array[Control]
	_inside.covers.append_array([_profile, _wheel] as Array[Control])
	var hud := _wheel.get_parent()
	hud.add_child(_inside.dialogs)
	hud.move_child(_inside.dialogs, _wheel.get_index())
	hud.add_child(_dialogs)
	_inside.in_front.append_array(_dialogs.panels())
	_quick.in_front.append_array(_dialogs.panels())
	_desk_card.walker = _walker
	_desk_card.seat_chosen.connect(_guide.go_to_desk)
	_desk_card.decorate_requested.connect(_dialogs.decorate)
	_interaction.desk_card = _desk_card
	_pet_card.walker = _walker
	_pet_card.guide = _guide
	_pet_card.desk_card = _desk_card
	_pet_card.settings_requested.connect(_dialogs.manage.bind("pet"))
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cards.add_child(_desk_card)
	_cards.add_child(_pet_card)
	_inside.desk_slot.add_child(_cards)
	for button: DeskButton in [_inside.desk_button, _quick.desk_button]:
		button.desk_chosen.connect(_visit_desk)
	for button: PetButton in [_inside.pet_button, _quick.pet_button]:
		button.pressed.connect(_pet_card.visit, CONNECT_DEFERRED)
	_quick.in_front.append_array([_desk_card, _pet_card] as Array[Control])
	_visitors.map_view = _map_view
	_visitors.light = _light
	add_child(_visitors)
	_move_to(_roster, _quick.people_slot)
	_hands.theme = GameTheme.get_theme()
	get_window().size_changed.connect(_fit_window)
	_on_entered()
	show_view(Settings.view)
	if Offices.invites_on_arrival:
		Offices.invites_on_arrival = false
		_dialogs.invite()


func _exit_tree() -> void:
	ScreenFit.apply(get_window())


func _process(_delta: float) -> void:
	if Office.me != null:
		_walker.keys_on = not _is_quick and not _dialogs.is_open()
		_interaction.visible = not _dialogs.is_open()
		var at := _desk_card.shown_desk()
		_map_view.mark(at.item if at != null else null)
		_place_camera()
		_place_cameras()
		_place_screens()
		_interact.text = "E" if _interaction.hint() == "" else "E\n" + _interaction.hint()


## Both interfaces say where the pictures of shared screens go.
func _place_screens() -> void:
	var places := _quick.screen_places() if _is_quick else _inside.screen_places()
	if _dialogs.is_open():
		places.merge({"watched": null, "own": null}, true)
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
	_move_to(_cards, _quick.desk_slot if _is_quick else _inside.desk_slot)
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
		_place_connection()
		_inside.corner.show_again()
	_fit_window()


func _place_connection() -> void:
	_connection.position = _CONNECTION_PLACE + Vector2(0, _PET_BUTTON_HEIGHT if Office.pet != null else 0.0)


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
	if _dialogs.is_open():
		_send_camera_places({})
		return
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
		var place := get_canvas_transform().affine_inverse() * click.position
		if _pet_view != null and _pet_view.has_point(place):
			_pet_card.tap()
		else:
			_walker.go_to(Office.map.tile_at(place))
	elif _dialogs.is_open():
		# Its own keys are for the dialog alone.
		if event.is_action_pressed("leave_chat"):
			_dialogs.close()
			get_viewport().set_input_as_handled()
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
	_show_map()
	_walker.stop()
	_walker.resend()
	_come_in()


## Everybody stays, and may stand elsewhere.
func _on_rebuilt() -> void:
	_show_map()
	_walker.stop()
	_sounds.play_door("door_open")


func _show_map() -> void:
	_avatars.clear()
	_leavers.clear()
	_map_view.has_street_around = true
	_map_view.door_sign = Office.title()
	_light.door_sign = Office.title()
	_map_view.show_map(Office.map)
	_light.show_map(Office.map)
	_map_view.show_lights(_light.lights)
	_show_desks()
	_pet_view = null
	_show_pet()
	for person: Person in Office.people.values():
		_add_avatar(person)
	_visitors.refresh()


func _show_desks() -> void:
	if Office.me != null:
		_map_view.show_desks(Office.desks, Office.me.id)


func _show_pet() -> void:
	if Office.map == null:
		return
	_map_view.show_pet_things(Office.pet)
	if not _is_quick:
		_place_connection()
	if _pet_view != null:
		_pet_view.queue_free()
		_pet_view = null
	if Office.pet != null:
		_pet_view = PetView.new(Office.pet)
		_map_view.things.add_child(_pet_view)


func _visit_desk(desk: Desk) -> void:
	_guide.go_to_desk(desk)
	_desk_card.open()


func _show_sign() -> void:
	_map_view.door_sign = Office.title()
	_light.door_sign = Office.title()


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


## Out through the door. We stay signed in.
func _to_street() -> void:
	_sounds.play_door("door_close")
	_leave("")


func _on_sign_out() -> void:
	_sounds.play_door("door_close")
	Session.sign_out()
	_leave("ENDED_SIGNED_OUT_BY_US")


func _leave(reason: String) -> void:
	var is_out := reason in ["ENDED_SIGNED_OUT", "ENDED_SIGNED_OUT_BY_US", "ENDED_VERSION"]
	if reason == "ENDED_SIGNED_OUT":
		Settings.token = ""
	if reason == "ENDED_SIGNED_OUT_BY_US":
		reason = ""
	Settings.office = 0
	if is_out:
		_AUTH_SCREEN.farewell = reason
		Offices.forget()
	else:
		_STREET.farewell = reason
	Voice.leave()
	Office.leave()
	get_tree().change_scene_to_file(_AUTH_SCENE if is_out else _STREET_SCENE)
