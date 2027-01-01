shader_type canvas_item;
// Keeps the pixels of a picture square and sharp at any size. Between two of them there is one soft pixel of the
// screen, so that they don't look uneven when the size isn't a whole number. Needs the linear filter.

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 place = UV / TEXTURE_PIXEL_SIZE;
	vec2 border = floor(place + 0.5);
	vec2 soft = border + clamp((place - border) / max(fwidth(place), vec2(0.0001)), -0.5, 0.5);
	COLOR = texture(TEXTURE, soft * TEXTURE_PIXEL_SIZE) * tint;
}
