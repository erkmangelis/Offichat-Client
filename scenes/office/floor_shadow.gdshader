shader_type canvas_item;
// The shadow of a thing on the floor. "shape" is the thing from above: each bit of a pixel says whether the thing is
// solid in one slice of its height. A place is in the shade if something is in the way between it and the sun, or a lamp.

const vec2 CORNER = vec2(16.0, 72.0);
const float SLICE = 3.0;
const int SLICES = 24;

uniform sampler2D shape : filter_nearest;
// How far the shadow falls for each pixel of height.
uniform vec2 shift;
// Where the lamp is, from the corner of the thing, and its height. Without a height it is the sun.
uniform vec3 lamp = vec3(0.0);

varying vec2 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	ivec2 size = textureSize(shape, 0);
	vec2 start = floor(place) + 0.5 + CORNER;
	vec2 away = lamp.z > 0.0 ? (floor(place) + 0.5 - lamp.xy) / lamp.z : shift;
	float top = float(SLICES) * SLICE;
	if (lamp.z > 0.0) {
		top = min(top, lamp.z);
	}
	// Small enough not to skip a pixel.
	int steps = int(ceil(top * max(max(abs(away.x), abs(away.y)), 0.34)));
	float shade = 0.0;
	for (int i = 0; i < steps; i++) {
		float height = (float(i) + 0.5) / float(steps) * top;
		ivec2 at = ivec2(floor(start - away * height));
		if (at.x < 0 || at.y < 0 || at.x >= size.x || at.y >= size.y) {
			continue;
		}
		int slice = int(height / SLICE);
		int bits = int(texelFetch(shape, at, 0)[slice / 8] * 255.0 + 0.5);
		if (((bits >> (slice % 8)) & 1) == 1) {
			shade = 1.0;
			break;
		}
	}
	COLOR = vec4(COLOR.rgb, shade);
}
