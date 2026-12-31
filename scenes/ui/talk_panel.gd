class_name TalkPanel
extends PanelContainer
## Who hears us: how far our voice goes, our channel, a talk bubble, a raised hand and the lock of our room.
## Admins also switch each of these on and off for everyone here.

var _room: OfficeMap.Zone

@onready var _reaches: Control = %Reaches
@onready var _hint: Label = %Hint
@onready var _channels: Control = %Channels
@onready var _known: Control = %Known
@onready var _new: Control = %New
@onready var _channel_name: LineEdit = %ChannelName
@onready var _bubble: Button = %Bubble
@onready var _hand: Button = %Hand
@onready var _lock: Button = %Lock
@onready var _lab: Control = %Lab
@onready var _switches: Control = %Switches


func _ready() -> void:
	_channel_name.max_length = Talk.CHANNEL_MAX_LENGTH
	_channel_name.text_submitted.connect(_join_new_channel.unbind(1))
	(%JoinChannel as Button).pressed.connect(_join_new_channel)
	_bubble.pressed.connect(func() -> void: Talk.set_bubble(Office.me.bubble < 0))
	_hand.pressed.connect(func() -> void: Talk.raise_hand(not Office.me.hand_up))
	_lock.pressed.connect(func() -> void: Talk.lock_room(not Talk.locked.has(_room.id)))
	for feature in Talk.FEATURES:
		var switch := CheckBox.new()
		switch.name = feature
		switch.text = "LAB_" + feature.to_upper()
		switch.focus_mode = Control.FOCUS_NONE
		switch.toggled.connect(func(on: bool) -> void: Talk.set_feature(feature, on))
		_switches.add_child(switch)
	visibility_changed.connect(_refresh)
	Talk.changed.connect(_refresh)
	Office.person_changed.connect(_refresh.unbind(1))
	Office.person_left.connect(_refresh.unbind(1))


func _process(_delta: float) -> void:
	if visible and Office.me != null and Office.map.private_room_at(Office.me.position) != _room:
		_refresh()


## Whether people hear us as if none of this existed.
static func is_usual() -> bool:
	return Office.me.reach == "nearby" and Office.me.channel == "" and Office.me.bubble < 0


static func describe_reach() -> String:
	return TranslationServer.translate("REACH_" + Office.me.reach.to_upper())


func _refresh() -> void:
	if Office.me == null or not is_visible_in_tree():
		return
	var me := Office.me
	_room = Office.map.private_room_at(me.position)

	_clear(_reaches)
	for reach: String in Talk.REACHES:
		if Talk.REACHES[reach] == "" or Talk.has(Talk.REACHES[reach]):
			_add_choice(_reaches, "REACH_" + reach.to_upper(), me.reach == reach, Talk.set_reach.bind(reach))
	if me.channel != "":
		_add_choice(_reaches, "REACH_CHANNEL", me.reach == "channel", Talk.set_reach.bind("channel"))
	_hint.text = _describe(me)

	_channels.visible = Talk.has("channels")
	_new.visible = me.channel == ""
	_clear(_known)
	if me.channel != "":
		_add_choice(_known, tr("CHANNEL_LEAVE") % me.channel, false, Talk.join_channel.bind(""))
	for channel in Talk.channels():
		if channel != me.channel:
			_add_choice(_known, "#" + channel, false, Talk.join_channel.bind(channel))
	_known.visible = _known.get_child_count() > 0

	_bubble.visible = Talk.has("bubbles") and not me.in_call
	_bubble.text = "BUBBLE_START" if me.bubble < 0 else "BUBBLE_LEAVE"
	_hand.visible = Talk.has("raiseHand")
	_hand.text = "HAND_LOWER" if me.hand_up else "HAND_RAISE"
	_lock.visible = Talk.has("knocking") and _room != null
	_lock.text = "ROOM_UNLOCK" if _room != null and Talk.locked.has(_room.id) else "ROOM_LOCK"

	_lab.visible = me.admin
	for switch: CheckBox in _switches.get_children():
		switch.set_pressed_no_signal(Talk.has(switch.name))


func _describe(me: Person) -> String:
	if me.in_call:
		return "REACH_CALL_HINT"
	if me.bubble >= 0:
		return "REACH_BUBBLE_HINT"
	if _room != null and me.reach not in ["whisper", "channel"]:
		return "REACH_PRIVATE_HINT"
	return "REACH_%s_HINT" % me.reach.to_upper()


func _join_new_channel() -> void:
	if _channel_name.text.strip_edges() != "":
		Talk.join_channel(_channel_name.text)
	_channel_name.clear()
	_channel_name.release_focus()


func _add_choice(to: Control, text: String, is_chosen: bool, on_pressed: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.auto_translate_mode = (
		Node.AUTO_TRANSLATE_MODE_INHERIT if to == _reaches else Node.AUTO_TRANSLATE_MODE_DISABLED)
	button.focus_mode = Control.FOCUS_NONE
	button.toggle_mode = is_chosen
	button.set_pressed_no_signal(is_chosen)
	# Later, because this button is replaced by what it does.
	button.pressed.connect(on_pressed, CONNECT_DEFERRED)
	to.add_child(button)


func _clear(rows: Control) -> void:
	for row in rows.get_children():
		rows.remove_child(row)
		row.queue_free()
