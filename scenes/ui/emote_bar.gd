class_name EmoteBar
extends HBoxContainer
## A button for every emote. The number keys do the same.

signal emote_chosen(emote: String)


func _ready() -> void:
	for emote in Avatar.EMOTES:
		var button := Button.new()
		button.icon = Avatar.EMOTES[emote]
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.custom_minimum_size = Vector2(46, 46)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(emote_chosen.emit.bind(emote))
		add_child(button)


func handle_key(event: InputEvent) -> void:
	var names := Avatar.EMOTES.keys()
	for i in names.size():
		if event.is_action_pressed("emote_%d" % (i + 1)):
			emote_chosen.emit(names[i])
