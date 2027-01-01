shader_type canvas_item;
// Draws a person from three sheets: the body in its clothes, the hair, and an extra such as glasses. A pixel in them
// is a place in the palette, 0 for nothing. Mixes neighbours like pixels.gdshader does.

uniform sampler2D hair : filter_nearest, hint_default_black;
uniform sampler2D extra : filter_nearest, hint_default_black;
uniform sampler2D palette : filter_nearest;

// Where it may be drawn on the map: the top left and the bottom right. For shadows, which end at the walls.
uniform vec4 area = vec4(-100000.0, -100000.0, 100000.0, 100000.0);

varying vec4 tint;
varying vec2 place_on_map;

void vertex() {
	tint = COLOR;
	place_on_map = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

vec4 color_at(ivec2 place, float body) {
	int code = int(texelFetch(extra, place, 0).r * 255.0 + 0.5);
	if (code == 0) {
		code = int(texelFetch(hair, place, 0).r * 255.0 + 0.5);
	}
	if (code == 0) {
		code = int(body * 255.0 + 0.5);
	}
	return code == 0 ? vec4(0.0) : vec4(texelFetch(palette, ivec2(code % 8, code / 8), 0).rgb, 1.0);
}

void fragment() {
	vec2 place = UV / TEXTURE_PIXEL_SIZE;
	vec2 width = max(fwidth(place), vec2(0.0001));
	place -= 0.5;
	ivec2 first = ivec2(floor(place));
	vec2 part = clamp((fract(place) - 0.5) / width + 0.5, 0.0, 1.0);
	ivec2 last = first + ivec2(1);
	ivec2 above = ivec2(last.x, first.y);
	ivec2 below = ivec2(first.x, last.y);
	vec4 mixed = mix(
		mix(color_at(first, texelFetch(TEXTURE, first, 0).r), color_at(above, texelFetch(TEXTURE, above, 0).r), part.x),
		mix(color_at(below, texelFetch(TEXTURE, below, 0).r), color_at(last, texelFetch(TEXTURE, last, 0).r), part.x),
		part.y);
	COLOR = vec4(mixed.rgb / max(mixed.a, 0.0001), mixed.a) * tint;
	if (any(lessThan(place_on_map, area.xy)) || any(greaterThan(place_on_map, area.zw))) {
		COLOR.a = 0.0;
	}
}
