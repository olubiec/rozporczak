shader_type canvas_item;

uniform vec4 outline_color : source_color = vec4(0.231, 0.106, 0.051, 1.0);
uniform vec4 edge_shade_color : source_color = vec4(0.490, 0.247, 0.094, 1.0);
uniform vec4 rim_refraction_color : source_color = vec4(0.96, 0.87, 0.66, 1.0);
uniform vec4 tun_base_color : source_color = vec4(0.561, 0.302, 0.118, 1.0);
uniform vec4 tun_shadow_color : source_color = vec4(0.361, 0.180, 0.071, 1.0);
uniform float tun_dryness : hint_range(0.0, 1.0) = 0.0;
uniform float dehydrated_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE;

	float a_u = texture(TEXTURE, UV + vec2(0.0, -px.y)).a;
	float a_d = texture(TEXTURE, UV + vec2(0.0, px.y)).a;
	float a_l = texture(TEXTURE, UV + vec2(-px.x, 0.0)).a;
	float a_r = texture(TEXTURE, UV + vec2(px.x, 0.0)).a;

	float max_n = max(max(a_u, a_d), max(a_l, a_r));
	float min_n = min(min(a_u, a_d), min(a_l, a_r));

	if (c.a < 0.20) {
		if (max_n >= 0.34) {
			float rim_alpha = smoothstep(0.34, 0.66, max_n) * outline_color.a;
			COLOR = vec4(outline_color.rgb, rim_alpha);
		} else {
			discard;
		}
	} else {
		vec3 rgb = c.rgb;
		float alpha = c.a;

		// Darkfield glass-refraction rim highlight on upper/outer edges, subtle shadow on ventral rim
		if (min_n < 0.20) {
			float wet_rim = (1.0 - tun_dryness) * (1.0 - dehydrated_amount * 0.6);
			if (a_u < 0.20 || a_l < 0.20 || a_r < 0.20) {
				float top_weight = (a_u < 0.20) ? 0.26 : 0.16;
				rgb = mix(rgb, rim_refraction_color.rgb, top_weight * wet_rim);
			}
			if (a_d < 0.20) {
				rgb = mix(rgb, edge_shade_color.rgb, 0.18);
			}
		}

		float lum = dot(rgb, vec3(0.299, 0.587, 0.114));

		if (tun_dryness > 0.001) {
			vec3 tun_col = mix(tun_shadow_color.rgb, tun_base_color.rgb, smoothstep(0.18, 0.82, lum));
			rgb = mix(rgb, tun_col, tun_dryness * 0.85);
			alpha = mix(alpha, max(alpha, 0.98), tun_dryness);
		}

		if (dehydrated_amount > 0.001) {
			vec3 dry_col = mix(vec3(lum * 0.85), vec3(0.62, 0.45, 0.26), 0.45);
			rgb = mix(rgb, dry_col, dehydrated_amount * 0.65);
		}

		rgb = min(rgb, vec3(0.96));
		COLOR = vec4(rgb, alpha);
	}
}
