class_name GameTheme
extends RefCounted
## The look of the interface inside the game: dark frames with cut corners, like the pixels around them. What it
## doesn't name stays as in theme.tres.

const EDGE := Color("10131c")
const PANEL := Color("1e2434")
const BUTTON := Color("39425a")
const SLOT := Color("2d3549")
const ACCENT := Color("f2c063")
const BLUE := Color("446ec8")
const RED := Color("6e3038")
const GREEN := Color("2f6b4b")
const _LIGHTER := 0.12

static var _theme: Theme


static func get_theme() -> Theme:
	if _theme == null:
		_theme = _make()
	return _theme


static func frame(color: Color, width := 3, margin := Vector2(12, 8)) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = EDGE
	box.set_border_width_all(width)
	box.set_corner_radius_all(width)
	box.corner_detail = 1
	box.anti_aliasing = false
	box.content_margin_left = margin.x
	box.content_margin_right = margin.x
	box.content_margin_top = margin.y
	box.content_margin_bottom = margin.y
	return box


static func _make() -> Theme:
	var theme := Theme.new()
	theme.set_stylebox("panel", "PanelContainer", frame(PANEL, 3, Vector2(14, 12)))
	theme.set_stylebox("panel", "PopupMenu", frame(PANEL))
	theme.set_stylebox("panel", "PopupPanel", frame(PANEL, 3, Vector2(12, 12)))
	for variation: Array in [
			["StagePanel", "PanelContainer", Color("171b27"), Vector2(3, 3)],
			["InsetPanel", "PanelContainer", SLOT, Vector2(12, 8)],
			["DarkPanel", "PanelContainer", Color(EDGE, 0.8), Vector2(10, 4)]]:
		theme.set_type_variation(variation[0], variation[1])
		theme.set_stylebox("panel", variation[0], frame(variation[2], 0 if variation[0] == "DarkPanel" else 3, variation[3]))
	_add_button(theme, "Button", BUTTON, Vector2(12, 7))
	_add_button(theme, "OptionButton", BUTTON, Vector2(12, 7))
	for variation: Array in [
			["PrimaryButton", BLUE, Vector2(12, 7)], ["DangerButton", Color("8f3b42"), Vector2(12, 7)],
			["JoinButton", Color("3b8a58"), Vector2(16, 9)], ["SlotButton", SLOT, Vector2(8, 8)],
			["SlotOnButton", GREEN, Vector2(8, 8)], ["SlotOffButton", RED, Vector2(8, 8)],
			["MenuButton2", SLOT, Vector2(16, 8)], ["PlainButton", Color.TRANSPARENT, Vector2(10, 6)]]:
		theme.set_type_variation(variation[0], "Button")
		_add_button(theme, variation[0], variation[1], variation[2])
	theme.set_type_variation("AccentButton", "Button")
	_add_button(theme, "AccentButton", ACCENT, Vector2(14, 7))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		theme.set_color("icon_%s_color" % state, "AccentButton", EDGE)
	theme.set_font("font", "MenuButton2", preload("res://assets/fonts/jersey15.ttf"))
	theme.set_font_size("font_size", "MenuButton2", 24)
	var field := frame(EDGE, 2, Vector2(12, 8))
	field.border_color = Color("46506c")
	theme.set_stylebox("normal", "LineEdit", field)
	return theme


static func _add_button(theme: Theme, type: String, color: Color, margin: Vector2) -> void:
	var width := 0 if color == Color.TRANSPARENT else 2
	var lighter := color.lightened(_LIGHTER) if width > 0 else Color(1, 1, 1, 0.1)
	theme.set_stylebox("normal", type, frame(color, width, margin))
	theme.set_stylebox("hover", type, frame(lighter, width, margin))
	theme.set_stylebox("pressed", type, frame(BLUE, width, margin))
	theme.set_stylebox("hover_pressed", type, frame(BLUE, width, margin))
	theme.set_stylebox("disabled", type, frame(color.darkened(0.3), width, margin))
