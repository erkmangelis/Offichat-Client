class_name ProfileDialog
extends ColorRect
## Changes our name, job title, status message and look.

const _SWATCH_SIZE := Vector2(24, 24)
const _SWATCH_BORDER := 3
## Choices that are shown as a small picture of ourselves with them.
const _PICTURE_SIZE := Vector2(38, 42)
## With and without our picture at the side, which has no room on a phone that is held upright.
const _WIDTH := 690.0
const _NARROW_WIDTH := 380.0

var _look := Look.new()
## Look property name -> the row of buttons that sets it.
var _rows: Dictionary[String, HFlowContainer] = {}
var _pictures: Dictionary[String, Array] = {}
var _portrait := Face.new(128.0)

@onready var _preview: AvatarSprite = %Preview
@onready var _side: VBoxContainer = %Side
@onready var _fields: GridContainer = %Fields
@onready var _display_name: LineEdit = %DisplayName
@onready var _job_title: LineEdit = %Job
@onready var _status: LineEdit = %Status


func _ready() -> void:
	_side.add_child(_portrait)
	_side.move_child(_portrait, 0)
	(%Cancel as Button).pressed.connect(hide)
	(%Save as Button).pressed.connect(_on_save)
	_add_choices("LOOK_SKIN", "skin", Look.SKIN_COLORS)
	_add_pictures("LOOK_HAIR_STYLE", "hair_style", Look.HAIR_STYLES.size(), 1.7, 33.0)
	_add_choices("LOOK_HAIR", "hair", Look.HAIR_COLORS)
	_add_pictures("LOOK_OUTFIT", "outfit", Look.OUTFITS.size(), 1.25, 32.0)
	_add_choices("LOOK_SHIRT", "shirt", Look.SHIRT_COLORS)
	_add_choices("LOOK_PANTS", "pants", Look.PANTS_COLORS)
	_add_pictures("LOOK_ACCESSORY", "accessory", Look.ACCESSORIES.size(), 1.7, 33.0)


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
	var is_narrow := ScreenFit.is_narrow(get_window())
	_side.visible = not is_narrow
	(%Column as Control).custom_minimum_size.x = _NARROW_WIDTH if is_narrow else _WIDTH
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


func _add_choices(title: String, property: String, colors: Array[Color]) -> void:
	var row := _add_row(title, property)
	for i in colors.size():
		var button := Button.new()
		button.custom_minimum_size = _SWATCH_SIZE
		for state: String in ["normal", "hover", "pressed"]:
			var style := StyleBoxFlat.new()
			style.bg_color = colors[i]
			style.border_color = Color.WHITE
			style.set_corner_radius_all(6)
			button.add_theme_stylebox_override(state, style)
		button.pressed.connect(_choose.bind(property, i))
		row.add_child(button)


## Adds a row of pictures of ourselves, each with another choice. "feet" is how far below the top of a picture the
## feet are, which decides what part of us it shows.
func _add_pictures(title: String, property: String, count: int, zoom: float, feet: float) -> void:
	var row := _add_row(title, property)
	_pictures[property] = []
	for i in count:
		var button := Button.new()
		button.custom_minimum_size = _PICTURE_SIZE
		button.toggle_mode = true
		button.clip_contents = true
		var sprite := AvatarSprite.create()
		sprite.scale = Vector2.ONE * zoom
		sprite.position = Vector2(_PICTURE_SIZE.x / 2.0, feet * zoom)
		sprite.process_mode = Node.PROCESS_MODE_DISABLED
		button.add_child(sprite)
		button.pressed.connect(_choose.bind(property, i))
		row.add_child(button)
		_pictures[property].append(sprite)


func _add_row(title: String, property: String) -> HFlowContainer:
	var label := Label.new()
	label.text = title
	_fields.add_child(label)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 4)
	row.add_theme_constant_override("v_separation", 4)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fields.add_child(row)
	_rows[property] = row
	return row


func _choose(property: String, index: int) -> void:
	_look.set(property, index)
	_refresh()


func _refresh() -> void:
	# A new one each time, as a sprite only notices that it gets another look.
	_preview.look = Look.from_message(_look.to_message())
	_portrait.show_look(_look)
	for property in _pictures:
		for i in _pictures[property].size():
			var other := Look.from_message(_look.to_message())
			other.set(property, i)
			(_pictures[property][i] as AvatarSprite).look = other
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
