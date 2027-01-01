class_name ScreenFit
extends RefCounted
## Makes everything larger on phones that are held upright, where the usual size can't be read.

const _NARROW := 0.9
const _ENLARGE := 2.9


static func is_narrow(window: Window) -> bool:
	return window.size.x < window.size.y * _NARROW


## Call again when the window changes its size.
static func apply(window: Window, enlarge := true) -> void:
	var factor := _ENLARGE if enlarge and is_narrow(window) else 1.0
	if window.content_scale_factor != factor:
		window.content_scale_factor = factor
