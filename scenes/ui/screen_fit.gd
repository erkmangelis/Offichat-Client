class_name ScreenFit
extends RefCounted
## Makes everything larger on phones that are held upright, where the usual size can't be read.

const _NARROW := 0.9
const _ENLARGE := 2.9


static func is_narrow(window: Window) -> bool:
	return window.size.x < window.size.y * _NARROW


static var _factor := 1.0


## Call again when the window changes its size. It counts a moment later, because a window that is still changing
## its size would go on with letters that were drawn for the old one.
static func apply(window: Window, enlarge := true) -> void:
	_factor = _ENLARGE if enlarge and is_narrow(window) else 1.0
	_set_factor.call_deferred(window)


static func _set_factor(window: Window) -> void:
	if window.content_scale_factor != _factor:
		window.content_scale_factor = _factor
