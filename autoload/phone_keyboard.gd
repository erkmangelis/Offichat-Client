extends Node
## Opens a phone's on-screen keyboard in the browser, and tells the page where the field being typed
## in is, so that the keyboard doesn't cover it. The page does the rest; see web/shell.html.

var _page: JavaScriptObject
var _field_bottom := 0.0


func _ready() -> void:
	if OS.has_feature("web"):
		_page = JavaScriptBridge.get_interface("offichatKeyboard")
	set_process(_page != null)
	set_process_input(_page != null)


func _process(_delta: float) -> void:
	var bottom := field_bottom(get_viewport())
	if not is_equal_approx(bottom, _field_bottom):
		_field_bottom = bottom
		_page.setFieldBottom(bottom)


## Godot opens the keyboard when the finger goes down, but iPhones only allow it when the finger is
## lifted. So ask once more then.
func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch == null or touch.pressed or not is_in_focused_field(get_viewport(), touch.position):
		return
	if not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return
	var field := get_viewport().gui_get_focus_owner() as LineEdit
	DisplayServer.virtual_keyboard_show(
		field.text, field.get_global_rect(),
		field.virtual_keyboard_type as DisplayServer.VirtualKeyboardType,
		field.max_length, field.caret_column)


static func is_in_focused_field(viewport: Viewport, point: Vector2) -> bool:
	var field := viewport.gui_get_focus_owner() as LineEdit
	return field != null and field.get_global_rect().has_point(point)


## Where the focused text field ends, from 0 (top of the screen) to 1 (bottom). 0 without a field.
static func field_bottom(viewport: Viewport) -> float:
	var field := viewport.gui_get_focus_owner() as LineEdit
	if field == null:
		return 0.0
	var end := field.get_global_transform_with_canvas() * field.size
	return clampf(end.y / viewport.get_visible_rect().size.y, 0.0, 1.0)
