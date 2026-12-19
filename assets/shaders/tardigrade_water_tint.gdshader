shader_type canvas_item;

// Pure color-only per-pixel water submersion tint + wet dorsal sheen.
// ZERO UV deformation or scaling — 100% crisp pixel-art stability.

uniform float water_surface_y = 100000.0;
uniform bool in_water = false;
uniform float wet_sheen = 0.0;

varying vec2 v_world_pos;
varying vec4 v_modulate;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	v_modulate = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * v_modulate;
	if (tex.a < 0.01) {
		discard;
	}
	vec3 rgb = tex.rgb;
	if (in_water && v_world_pos.y >= water_surface_y) {
		rgb = mix(rgb, rgb * vec3(0.68, 0.92, 1.02) + vec3(0.03, 0.09, 0.12), 0.55);
	}
	if (wet_sheen > 0.01) {
		float above_a = texture(TEXTURE, UV + vec2(0.0, -TEXTURE_PIXEL_SIZE.y)).a;
		if (above_a < 0.1) {
			rgb = mix(rgb, vec3(0.737, 0.933, 0.949), clamp(wet_sheen, 0.0, 1.0) * 0.65);
		}
	}
	COLOR = vec4(rgb, tex.a);
}

