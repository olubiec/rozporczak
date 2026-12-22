shader_type canvas_item;
// Woda w dziupli: tekstura to pelna dziupla, level = wysokosc lustra (UV y).
uniform float level = 0.0;

void fragment() {
	float px = TEXTURE_PIXEL_SIZE.y;
	float x = floor(UV.x / TEXTURE_PIXEL_SIZE.x);
	float top = floor(level / px + 0.6 * sin(x * 0.7 + TIME * 2.4) + 0.5) * px;
	vec4 c = texture(TEXTURE, UV);
	if (UV.y < top) {
		c.a = 0.0;
	} else if (UV.y < top + px) {
		c.rgb = vec3(0.85, 1.0, 1.0);
	}
	COLOR = c;
}
