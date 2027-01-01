class_name EmoteBar
extends HBoxContainer
## A button for every emote, with the number key that does the same.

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
		button.add_child(Hotbar.key_sign(str(get_child_count() + 1)))
		add_child(button)
