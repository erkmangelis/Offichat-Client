class_name PickCard
extends PanelContainer
## Something to choose, which may hold more than a button can: a picture, or a name with a line about it.

signal picked

const _EDGE_WIDTH := 3

var is_on := false:
	set(value):
		is_on = value
		_refresh()

var _color := GameTheme.BUTTON
var _margin := Vector2(12, 8)
var _is_hovered := false
var _pressed_at := Vector2.INF


func _init(content: Control, color := GameTheme.BUTTON, margin := Vector2(12, 8)) -> void:
	_color = color
	_margin = margin
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_ignore_mouse(content)
	add_child(content)
	mouse_entered.connect(_hover.bind(true))
	mouse_exited.connect(_hover.bind(false))
	_refresh()


## A name and a line about it.
static func with_texts(title: String, about: String) -> PickCard:
	var column := UiParts.column(0)
	column.add_child(UiParts.label(title))
	column.add_child(UiParts.paragraph(about, "MutedLabel"))
	var card := PickCard.new(column)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return card


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if click.pressed:
		_pressed_at = click.global_position
	elif _pressed_at.distance_to(click.global_position) < 12.0:
		# Otherwise a finger scrolled.
		picked.emit.call_deferred()


func _hover(on: bool) -> void:
	_is_hovered = on
	_refresh()


func _refresh() -> void:
	var box := GameTheme.frame(_color.lightened(0.1) if _is_hovered else _color, _EDGE_WIDTH, _margin)
	if is_on:
		box.border_color = GameTheme.ACCENT
	add_theme_stylebox_override("panel", box)


static func _ignore_mouse(control: Control) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in control.get_children():
		if child is Control:
			_ignore_mouse(child)
