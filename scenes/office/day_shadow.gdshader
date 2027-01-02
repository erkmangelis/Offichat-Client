shader_type canvas_item;
// The shadows of daylight, which are soft where it is far to the windows, see window_light.gd.

// A pixel for each tile of the map.
uniform sampler2D clarity : filter_linear, repeat_disable;

void fragment() {
	COLOR.a *= texture(clarity, UV).r;
}
