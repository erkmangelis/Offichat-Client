class_name ProfileDialog
extends ColorRect
## Changes our name, job title, status message and look.

const _SWATCH_SIZE := Vector2(24, 24)
const _SWATCH_BORDER := 3

var _look := Look.new()
## Look property name -> the row of buttons that sets it.
var _rows: Dictionary[String, HBoxContainer] = {}

@onready var _preview: AvatarSprite = %Preview
@onready var _fields: GridContainer = %Fields
@onready var _display_name: LineEdit = %DisplayName
@onready var _job_title: LineEdit = %Job
@onready var _status: LineEdit = %Status


func _ready() -> void:
	(%Cancel as Button).pressed.connect(hide)
	(%Save as Button).pressed.connect(_on_save)
	_add_choices("LOOK_SKIN", "skin", Look.SKIN_COLORS)
	_add_choices("LOOK_HAIR_STYLE", "hair_style", [])
	_add_choices("LOOK_HAIR", "hair", Look.HAIR_COLORS)
	_add_choices("LOOK_SHIRT", "shirt", Look.SHIRT_COLORS)
	_add_choices("LOOK_PANTS", "pants", Look.PANTS_COLORS)


func _shortcut_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("leave_chat"):
		hide()
		get_viewport().set_input_as_handled()


func open() -> void:
	_display_name.text = Office.me.display_name
	_job_title.text = Office.me.job_title
	_status.text = Office.me.status_message
	_look = Look.from_message(Office.me.look.to_message())
	_refresh()
	show()
	_status.grab_focus()


func _on_save() -> void:
	Net.send("profile", {
		"displayName": _display_name.text,
		"jobTitle": _job_title.text,
		"statusMessage": _status.text,
		"appearance": _look.to_message(),
	})
	hide()


## Adds a row of colours, or of numbers when there are none.
func _add_choices(title: String, property: String, colors: Array[Color]) -> void:
	var label := Label.new()
	label.text = title
	_fields.add_child(label)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	for i in (colors.size() if not colors.is_empty() else Look.HAIR_STYLE_COUNT):
		var button := Button.new()
		button.custom_minimum_size = _SWATCH_SIZE
		if colors.is_empty():
			button.text = str(i + 1)
			button.toggle_mode = true
		else:
			for state: String in ["normal", "hover", "pressed"]:
				var style := StyleBoxFlat.new()
				style.bg_color = colors[i]
				style.border_color = Color.WHITE
				style.set_corner_radius_all(6)
				button.add_theme_stylebox_override(state, style)
		button.pressed.connect(_choose.bind(property, i))
		row.add_child(button)
	_fields.add_child(row)
	_rows[property] = row


func _choose(property: String, index: int) -> void:
	_look.set(property, index)
	_refresh()


func _refresh() -> void:
	_preview.look = _look
	for property in _rows:
		var buttons := _rows[property].get_children()
		for i in buttons.size():
			var button: Button = buttons[i]
			var is_chosen: bool = _look.get(property) == i
			if button.toggle_mode:
				button.set_pressed_no_signal(is_chosen)
			else:
				for state: String in ["normal", "hover", "pressed"]:
					var style: StyleBoxFlat = button.get_theme_stylebox(state)
					style.set_border_width_all(_SWATCH_BORDER if is_chosen else 0)
