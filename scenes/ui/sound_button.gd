class_name SoundButton
extends Button
## Opens how loud the sound effects are, and which kinds we want to hear.

const _ON := preload("res://assets/ui/sound.png")
const _OFF := preload("res://assets/ui/sound_off.png")
const _WIDTH := 250.0
const _GAP := 6.0

var _popup := PopupPanel.new()
var _volume := HSlider.new()
var _kinds: Dictionary[String, CheckBox] = {
	"sound_steps": CheckBox.new(),
	"sound_notices": CheckBox.new(),
	"sound_buttons": CheckBox.new(),
}


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	tooltip_text = "SOUND_TITLE"
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pressed.connect(_open)
	_build()
	_refresh()
	# The other interface has a button of its own.
	visibility_changed.connect(_refresh)


func _open() -> void:
	_refresh()
	var extent := _popup.get_contents_minimum_size()
	var whole := get_viewport_rect().size
	var place := get_global_rect().end + Vector2(-extent.x, _GAP)
	place = place.clamp(Vector2.ONE * _GAP, (whole - extent - Vector2.ONE * _GAP).max(Vector2.ONE * _GAP))
	_popup.popup(Rect2i(place, extent))


func _refresh() -> void:
	icon = _ON if Settings.sound_volume > 0.0 else _OFF
	_volume.set_value_no_signal(Settings.sound_volume)
	for kind in _kinds:
		_kinds[kind].set_pressed_no_signal(Settings.get(kind))


func _build() -> void:
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = _WIDTH
	rows.add_theme_constant_override("separation", 8)
	_popup.add_child(rows)
	rows.add_child(_create_label("SOUND_TITLE", ""))
	rows.add_child(_create_label("SOUND_VOLUME", "MutedLabel"))
	_volume.max_value = 1.0
	_volume.step = 0.05
	_volume.focus_mode = Control.FOCUS_NONE
	_volume.scrollable = false
	_volume.custom_minimum_size.y = 24.0
	_volume.drag_ended.connect(_on_volume_chosen)
	rows.add_child(_volume)
	for kind in _kinds:
		_kinds[kind].text = kind.to_upper()
		_kinds[kind].focus_mode = Control.FOCUS_NONE
		_kinds[kind].toggled.connect(func(on: bool) -> void: Settings.set(kind, on))
		rows.add_child(_kinds[kind])
	rows.add_child(_create_label("SOUND_BUSY_HINT", "MutedLabel"))
	add_child(_popup)


func _create_label(text: String, variation: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	return label


## Plays something, so that people hear how loud it is now.
func _on_volume_chosen(_changed: bool) -> void:
	Settings.sound_volume = _volume.value
	_refresh()
	Sounds.play("success")
