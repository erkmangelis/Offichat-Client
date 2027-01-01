shader_type canvas_item;
// The shadows that one lamp casts. They fade with the distance from it, as in indoor_light.gd.

// On the picture, in pixels. A reach of 0 doesn't fade.
uniform vec2 lamp;
uniform float reach;

void fragment() {
	float fade = 1.0;
	if (reach > 0.0) {
		vec2 away = UV / TEXTURE_PIXEL_SIZE - lamp;
		fade = max(1.0 - dot(away, away) / (reach * reach), 0.0);
	}
	COLOR.a *= fade * fade;
}
