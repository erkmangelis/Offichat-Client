class_name CenterDialog
extends ColorRect
## A panel in the middle that darkens what is behind it. Put what it shows into "body".

signal closed

const _MARGIN := 24.0

var body := UiParts.column(12)
## The widest that it gets.
var width := 460.0

var _title := UiParts.paragraph("", "BrandLabel")
var _panel := PanelContainer.new()
var _scroll := ScrollContainer.new()


func _init(title := "", new_width := 460.0) -> void:
	width = new_width
	color = Color(0.05, 0.055, 0.08, 0.66)
	theme = GameTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(middle)
	middle.add_child(_panel)
	var column := UiParts.column(12)
	_panel.add_child(column)
	var head := UiParts.row(10)
	_title.text = title
	_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_title)
	var close_button := UiParts.button("", preload("res://assets/ui/close.png"), close)
	close_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.add_child(close_button)
	column.add_child(head)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(body)
	column.add_child(_scroll)
	body.minimum_size_changed.connect(_arrange)
	resized.connect(_arrange)


func _ready() -> void:
	_arrange()


func set_title(text: String) -> void:
	_title.text = text


func close() -> void:
	hide()
	closed.emit()
	queue_free()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		close()


func _shortcut_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("leave_chat"):
		close()
		get_viewport().set_input_as_handled()


## As high as what is in it, and no higher than the window.
func _arrange() -> void:
	_panel.custom_minimum_size.x = minf(width, size.x - _MARGIN)
	_scroll.custom_minimum_size.y = minf(body.get_combined_minimum_size().y, maxf(size.y - 130.0, 80.0))


## Asks before something that can't be taken back.
static func confirm(text: String, about: String, action: String, on_yes: Callable) -> CenterDialog:
	var dialog := CenterDialog.new(text)
	dialog.body.add_child(UiParts.paragraph(about))
	var row := UiParts.row(10)
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(UiParts.button("CANCEL", null, dialog.close))
	row.add_child(UiParts.button(action, null, func() -> void:
		dialog.close()
		on_yes.call(), "DangerButton"))
	dialog.body.add_child(row)
	return dialog
