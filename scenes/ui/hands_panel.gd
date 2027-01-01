class_name HandsPanel
extends VBoxContainer
## Rock paper scissors: a button while somebody is near, and the three hands once a round is on.

const _HAND_SIZE := Vector2(92, 84)

## Off where the wheel of the E key has it.
var offers_start := true

var _is_open := false
var _shown_by := 0
var _buttons: Dictionary[String, Button] = {}

@onready var _start: Button = %Start
@onready var _panel: Control = %Panel
@onready var _title: Label = %Title
@onready var _choices: Control = %Choices
@onready var _status: Label = %Status


func _ready() -> void:
	for hand in Avatar.HANDS:
		var button := Button.new()
		button.icon = Avatar.HANDS[hand]
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.custom_minimum_size = _HAND_SIZE
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(Hands.choose.bind(hand))
		_choices.add_child(button)
		_buttons[hand] = button
	_start.pressed.connect(toggle)
	(%Close as Button).pressed.connect(toggle)
	Hands.changed.connect(_on_changed)
	_process(0.0)


func _process(_delta: float) -> void:
	if Office.me == null:
		return
	var can_play := Hands.by != 0 or Hands.can_start()
	if not can_play:
		_is_open = false
	_panel.visible = _is_open
	_start.visible = can_play and not _is_open and (offers_start or Hands.by != 0)
	if _is_open:
		_refresh()


func toggle() -> void:
	_is_open = not _is_open
	_process(0.0)


## Whether the key was for us. The numbers choose a hand while the panel waits for one.
func handle_key(event: InputEvent) -> bool:
	if not _is_open or Hands.has_chosen():
		return false
	var hands := Avatar.HANDS.keys()
	for i in hands.size():
		if event.is_action_pressed("emote_%d" % (i + 1)):
			Hands.choose(hands[i])
			return true
	return false


## Opens for a new round and closes after it. In between it stays how the person left it.
func _on_changed() -> void:
	if Hands.by == _shown_by:
		return
	_shown_by = Hands.by
	_is_open = Hands.by != 0
	_process(0.0)


func _refresh() -> void:
	var has_chosen := Hands.has_chosen()
	var starter: Person = Office.people.get(Hands.by)
	if has_chosen:
		_title.text = tr("GAME_WAITING")
	elif starter == null:
		_title.text = tr("HANDS_CHOOSE")
	else:
		_title.text = tr("HANDS_ASKED") % starter.display_name
	var number := 1
	for hand in _buttons:
		_buttons[hand].text = "%d  %s" % [number, tr(Hands.title(hand))]
		_buttons[hand].disabled = has_chosen and hand != Hands.mine
		_buttons[hand].modulate.a = 0.35 if has_chosen and hand != Hands.mine else 1.0
		number += 1
	if Hands.by == 0:
		_status.text = tr("HANDS_HINT")
		return
	var names: PackedStringArray = []
	for id in Hands.chosen:
		if Office.people.has(id):
			names.append(Office.people[id].display_name)
	_status.text = tr("HANDS_CHOSEN") % [", ".join(names), ceili(Hands.seconds_left)]
