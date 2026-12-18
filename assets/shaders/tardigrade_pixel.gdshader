shader_type canvas_item;
// Displays the TardigradeRig SubViewport.
// - one crisp 1 px outline around the union of all solid pixels (body + legs),
//   never inside the silhouette;
// - "soft" pixels (alpha ~0.6, used for claws) are shown opaque but generate no outline;
// - wet dorsal rim light / ventral rim shade, matte tun palette, dehydration tint;
// - unshaded: the scene CanvasModulate is applied only partially (ambient_influence)
//   so the hero stays readable, and brightness is capped so Glow never blows it out.
render_mode unshaded;

uniform vec4 outline_color : source_color = vec4(0.243, 0.114, 0.055, 1.0);
uniform vec4 rim_light_color : source_color = vec4(1.0, 0.941, 0.761, 1.0);
uniform vec4 rim_shade_color : source_color = vec4(0.561, 0.290, 0.118, 1.0);
uniform float rim_light_strength : hint_range(0.0, 1.0) = 0.25;
uniform float rim_shade_strength : hint_range(0.0, 1.0) = 0.3;
uniform vec4 tun_base_color : source_color = vec4(0.659, 0.384, 0.165, 1.0);
uniform vec4 tun_shadow_color : source_color = vec4(0.431, 0.220, 0.086, 1.0);
uniform vec4 tun_light_color : source_color = vec4(0.788, 0.541, 0.271, 1.0);
uniform float tun_dryness : hint_range(0.0, 1.0) = 0.0;
uniform float dehydrated_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 ambient_tint : source_color = vec4(1.0);
uniform float ambient_influence : hint_range(0.0, 1.0) = 0.4;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform float max_brightness : hint_range(0.5, 1.0) = 0.94;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE;
	float a_u = texture(TEXTURE, UV + vec2(0.0, -px.y)).a;
	float a_d = texture(TEXTURE, UV + vec2(0.0, px.y)).a;
	float a_l = texture(TEXTURE, UV + vec2(-px.x, 0.0)).a;
	float a_r = texture(TEXTURE, UV + vec2(px.x, 0.0)).a;

	vec3 rgb;
	if (c.a < 0.3) {
		// Empty pixel: outline only if a SOLID pixel touches it (4-neighbourhood).
		float solid_n = step(0.85, max(max(a_u, a_d), max(a_l, a_r)));
		if (solid_n < 0.5) {
			discard;
		}
		rgb = outline_color.rgb;
	} else {
		bool is_solid = c.a > 0.85;
		// Viewport stores premultiplied-looking colour for partially transparent pixels.
		rgb = is_solid ? c.rgb : clamp(c.rgb / max(c.a, 0.001), 0.0, 1.0);
		if (is_solid) {
			float wet = (1.0 - tun_dryness) * (1.0 - dehydrated_amount * 0.7);
			float empty_up = 1.0 - step(0.3, a_u);
			float empty_down = 1.0 - step(0.3, a_d);
			rgb = mix(rgb, rim_light_color.rgb, empty_up * rim_light_strength * wet);
			rgb = mix(rgb, rim_shade_color.rgb, empty_down * rim_shade_strength);
		}
		float lum = dot(rgb, vec3(0.299, 0.587, 0.114));
		if (tun_dryness > 0.001) {
			// Matte, slightly darker amber barrel: 3-tone ramp keeps the folds readable.
			vec3 tun_col = mix(tun_shadow_color.rgb, tun_base_color.rgb, smoothstep(0.30, 0.55, lum));
			tun_col = mix(tun_col, tun_light_color.rgb, smoothstep(0.62, 0.80, lum));
			rgb = mix(rgb, tun_col, tun_dryness * 0.85);
		}
		if (dehydrated_amount > 0.001) {
			vec3 dry_col = mix(vec3(lum * 0.9), vec3(0.62, 0.45, 0.27), 0.5);
			rgb = mix(rgb, dry_col, dehydrated_amount * 0.55);
		}
	}
	rgb *= mix(vec3(1.0), ambient_tint.rgb, ambient_influence);
	rgb = min(rgb, vec3(max_brightness));
	COLOR = vec4(rgb, opacity);
}
