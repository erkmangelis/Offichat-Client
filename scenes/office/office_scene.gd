extends Node2D
## The office: puts people on the map and connects the panels around it.

const _AUTH_SCENE := "res://scenes/auth/auth_screen.tscn"
const _AUTH_SCREEN := preload("res://scenes/auth/auth_screen.gd")
const _AVATAR_SCENE := preload("res://scenes/office/avatar.tscn")

var _avatars: Dictionary[int, Avatar] = {}
var _camera_places := {}

@onready var _map_view: MapView = %MapView
@onready var _walker: Walker = %Walker
@onready var _camera: Camera2D = %Camera
@onready var _chat: ChatPanel = %Chat
@onready var _roster: RosterPanel = %Roster
@onready var _profile: ProfileDialog = %Profile
@onready var _emotes: EmoteBar = %Emotes
@onready var _hands: HandsPanel = %Hands
@onready var _connection: ConnectionPanel = %Connection
@onready var _prompts: TablePrompts = %TablePrompts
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
	_roster.person_chosen.connect(_chat.whisper_to)
	_roster.profile_requested.connect(_profile.open)
	_roster.sign_out_requested.connect(_on_sign_out)
	_emotes.emote_chosen.connect(func(emote: String) -> void: Net.send("emote", {"emote": emote}))
	_on_entered()


func _process(_delta: float) -> void:
	if Office.me != null:
		_camera.position = Office.me.position
		_place_cameras()


## On the open floor the pictures hang above the people we see. In a private room, in a call or during a
## game they are in a row on top.
func _place_cameras() -> void:
	var places := {}
	if (
			Office.map.private_room_at(Office.me.position) == null
			and Office.call_state != "active"
			and Games.table < 0):
		for id in Voice.cameras:
			if _avatars.has(id):
				var place := _avatars[id].get_global_transform_with_canvas() * _avatars[id].top()
				if get_viewport_rect().has_point(place):
					places[str(id)] = (place / get_viewport_rect().size).snappedf(0.001)
	if places == _camera_places:
		return
	_camera_places = places
	var numbers := {}
	for id: String in places:
		numbers[id] = [places[id].x, places[id].y]
	Voice.place_cameras(numbers)


## Not in _unhandled_input(), because the key may be let go over a panel.
func _input(event: InputEvent) -> void:
	if event.is_action_released("toggle_microphone"):
		Voice.release_microphone()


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
		_walker.go_to(Office.map.tile_at(get_canvas_transform().affine_inverse() * click.position))
	elif event.is_action_pressed("open_chat"):
		_chat.focus_input()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("sit"):
		_walker.toggle_sit()
	elif event.is_action_pressed("connection_stats"):
		_connection.toggle()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("open_game"):
		if Games.table < 0:
			_prompts.open_nearest()
		else:
			Games.close()
	elif event.is_action_pressed("toggle_microphone"):
		Voice.press_microphone()
	elif not _hands.handle_key(event):
		_emotes.handle_key(event)


## Runs on arrival and again after every reconnect, when everything may have changed.
func _on_entered() -> void:
	_banner.hide()
	_avatars.clear()
	_map_view.show_map(Office.map)
	for person: Person in Office.people.values():
		_add_avatar(person)
	_camera.limit_left = -_camera_margin()
	_camera.limit_top = -_camera_margin()
	_camera.limit_right = Office.map.size.x * Office.map.tile_size + _camera_margin()
	_camera.limit_bottom = Office.map.size.y * Office.map.tile_size + _camera_margin()
	_walker.stop()
	_walker.resend()


func _camera_margin() -> int:
	return Office.map.tile_size * 4


func _add_avatar(person: Person) -> void:
	var avatar: Avatar = _AVATAR_SCENE.instantiate()
	avatar.person = person
	_avatars[person.id] = avatar
	_map_view.things.add_child(avatar)


func _on_person_left(person: Person) -> void:
	_avatars[person.id].queue_free()
	_avatars.erase(person.id)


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
	Session.sign_out()
	_leave("")


func _leave(reason: String) -> void:
	if reason == "ENDED_SIGNED_OUT":
		Settings.token = ""
	_AUTH_SCREEN.farewell = reason
	Voice.leave()
	Office.leave()
	get_tree().change_scene_to_file(_AUTH_SCENE)
