class_name PetButton
extends Button
## The pet and what it is up to. Goes to it.

var _shown := ""


func _ready() -> void:
	theme = GameTheme.get_theme()
	icon = preload("res://assets/ui/paw.png")
	focus_mode = Control.FOCUS_NONE
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	custom_minimum_size.y = 40.0
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	clip_text = true
	text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for changed: Signal in [Office.entered, Office.pet_changed, Office.pet_moved]:
		changed.connect(refresh)
	Office.person_left.connect(refresh.unbind(1))
	refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		refresh()


func refresh() -> void:
	visible = Office.pet != null
	if not visible:
		return
	# It moves ten times a second, and mostly goes on with the same thing.
	var line := "%s · %s" % [Office.pet.name, Office.pet.describe()]
	if line != _shown:
		_shown = line
		text = line
		tooltip_text = tr("PET_GO_TO") % Office.pet.name + "\n" + Office.pet.describe()
