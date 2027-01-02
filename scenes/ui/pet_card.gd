class_name PetCard
extends PanelContainer
## About the pet that we stand next to: stroke it, take it along or leave it here. Both interfaces show the same one.
## It doesn't open when the pet comes to us, because we may be working.

signal settings_requested

## In tiles. A little less than what the server accepts.
const _REACH := 2.2
## The card stays a bit longer than that.
const _LEAVE := 3.2
const _CHECK_SECONDS := 0.15
const _WIDTH := 310.0
const _TEXT_WIDTH := 140.0
## How often we go after it when it walked on in the meantime.
const _TRIES := 4
## Narrower than this there is no room for two cards.
const _NARROW := 700.0

var walker: Walker
var guide: Guide
var desk_card: DeskCard

var _is_open := false
var _came_for_it := false
var _was_walking := false
var _was_following := false
## We are on the way to it, to this tile.
var _tries := 0
var _goal := Vector2i.ZERO
var _wait := 0.0
var _rows := UiParts.column(10)
var _picture: PetPicture
var _name := UiParts.paragraph("", "BrandLabel")
var _doing := UiParts.paragraph("", "MutedLabel")
var _stroke := UiParts.button("PET_STROKE", preload("res://assets/ui/heart.png"), Office.stroke_pet, "AccentButton")
var _call := UiParts.button("PET_COME", preload("res://assets/ui/paw.png"), _toggle_call)
var _settings := UiParts.button("PET_SETTINGS", null, func() -> void: settings_requested.emit(), "PlainButton")


func _ready() -> void:
	theme = GameTheme.get_theme()
	custom_minimum_size.x = _WIDTH
	add_child(_rows)
	var head := UiParts.row(12)
	_picture = PetPicture.new("cat", 0)
	_picture.custom_minimum_size = Vector2(76, 84)
	_picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.add_child(_picture)
	var texts := UiParts.column(0)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for label: Label in [_name, _doing]:
		# Without a width yet, they would ask for a line for each letter.
		label.custom_minimum_size.x = _TEXT_WIDTH
		texts.add_child(label)
	head.add_child(texts)
	var away := UiParts.button("", preload("res://assets/ui/close.png"), close, "PlainButton")
	away.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	away.tooltip_text = "DESK_CLOSE"
	head.add_child(away)
	_rows.add_child(head)
	var buttons := UiParts.row(8)
	for button: Button in [_stroke, _call]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(button)
	_rows.add_child(buttons)
	_rows.add_child(_settings)
	hide()
	Office.entered.connect(close)
	Office.pet_changed.connect(_refresh)
	Office.changed.connect(_refresh)


## Whether we can touch it.
static func is_near(reach := _REACH) -> bool:
	return (
		Office.pet != null and Office.me != null
		and Office.pet.position.distance_to(Office.me.position) <= reach * Office.map.tile_size)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or Office.me == null or walker == null:
		return
	_wait = _CHECK_SECONDS
	if Office.pet == null:
		_tries = 0
		_is_open = false
		_refresh()
		return
	var follows := Office.pet.is_following_me()
	if follows and not _was_following:
		_is_open = true
	_was_following = follows
	if walker.is_walking() or Office.me.pose == "walk":
		_was_walking = true
	elif _was_walking:
		_was_walking = false
		_arrive()
	if _is_open and not follows and not is_near(_LEAVE):
		_is_open = false
		_came_for_it = false
	_refresh()


## A click on the pet itself.
func tap() -> void:
	if is_near():
		_is_open = true
		_came_for_it = true
		_wait = 0.0
		Office.stroke_pet()
	else:
		visit()


## Whether we went to it on purpose, so that E is for the pet and not for the chair next to it.
func is_wanted() -> bool:
	return visible and _came_for_it and not Office.pet.is_following_me()


## Goes to it, wherever it is.
func visit() -> void:
	if Office.pet == null:
		return
	_came_for_it = true
	_tries = _TRIES
	_go()


func close() -> void:
	_is_open = false
	_came_for_it = false
	_refresh()


func _go() -> void:
	_tries -= 1
	if is_near():
		_tries = 0
		_is_open = true
		_wait = 0.0
		return
	guide.go_next_to(Office.pet.position, true)
	_goal = walker.goal
	_was_walking = true


func _arrive() -> void:
	if is_near():
		_tries = 0
		_is_open = true
	elif _tries > 0 and walker.goal == _goal:
		_go()


func _toggle_call() -> void:
	Office.call_pet(not Office.pet.is_following_me())


func _refresh() -> void:
	visible = _is_open and Office.pet != null and Office.me != null
	if visible and desk_card != null and desk_card.visible and not is_wanted():
		visible = get_viewport_rect().size.x >= _NARROW
	if not visible:
		return
	var pet := Office.pet
	_picture.show_pet(pet.kind, pet.coat, pet.pose if pet.pose in ["happy", "sleep"] else "sit")
	_name.text = pet.name
	_doing.text = pet.describe()
	_call.text = "PET_STAY" if pet.is_following_me() else "PET_COME"
	# While it follows us it may be a few steps behind.
	_stroke.disabled = not is_near(_LEAVE)
	_settings.visible = Office.may("editOffice")
