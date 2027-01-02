class_name DeskButton
extends Button
## The way to our own desk, or to a free one while we have none.

signal desk_chosen(desk: Desk)


func _ready() -> void:
	theme = GameTheme.get_theme()
	icon = preload("res://assets/ui/desk.png")
	focus_mode = Control.FOCUS_NONE
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	custom_minimum_size.y = 40.0
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	clip_text = true
	pressed.connect(_choose, CONNECT_DEFERRED)
	for changed: Signal in [Office.entered, Office.desks_changed, Office.changed]:
		changed.connect(refresh)
	refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		refresh()


func refresh() -> void:
	if Office.me == null:
		return
	var mine := Office.my_desk()
	visible = mine != null or (Office.may_claim_desk() and closest_free() != null)
	if mine == null:
		text = tr("DESK_FIND")
	else:
		text = tr("DESK_MINE") if mine.notes.is_empty() else DeskCard.describe_notes("DESK_MINE", mine.notes.size())
	tooltip_text = text


func _choose() -> void:
	var desk := Office.my_desk()
	if desk == null:
		desk = closest_free()
	if desk != null:
		desk_chosen.emit(desk)


static func closest_free() -> Desk:
	var closest: Desk = null
	var shortest := INF
	for desk in Office.desks:
		if not desk.is_free():
			continue
		var middle := desk.item.center(Office.map.tile_size)
		var distance := middle.distance_to(Office.me.position)
		# A private room is a place to work for some, but not the first one to offer.
		if Office.map.private_room_at(middle) != null:
			distance += 10000.0
		if distance < shortest:
			closest = desk
			shortest = distance
	return closest
