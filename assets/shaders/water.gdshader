shader_type canvas_item;

uniform vec4 deep_color : source_color = vec4(0.176, 0.431, 0.494, 0.62);
uniform vec4 shallow_color : source_color = vec4(0.353, 0.714, 0.761, 0.55);
uniform vec4 meniscus_color : source_color = vec4(0.780, 0.949, 0.961, 0.92);
uniform float wave_speed : hint_range(0.1, 6.0) = 1.8;
uniform float wave_amp : hint_range(0.0, 0.08) = 0.015;
uniform float meniscus_width : hint_range(0.01, 0.2) = 0.06;
uniform vec2 rect_size = vec2(96.0, 48.0);

void fragment() {
	vec2 px = UV * rect_size;
	float edge_x = min(px.x, rect_size.x - px.x);
	float top_wave = sin(UV.x * 12.566 + TIME * wave_speed) * (wave_amp * rect_size.y);
	float top_dist = px.y - (1.5 + top_wave);
	float bottom_dist = rect_size.y - px.y;
	float min_edge = min(edge_x, min(top_dist, bottom_dist));

	if (top_dist < 0.0) {
		COLOR = vec4(0.0);
	} else {
		float depth_t = clamp(UV.y + sin(UV.x * 8.0 - TIME * wave_speed * 0.6) * 0.05, 0.0, 1.0);
		vec4 base_col = mix(shallow_color, deep_color, depth_t);

		// Subtle internal microscopic caustics
		float caustic_a = sin(px.x * 0.14 + TIME * wave_speed * 0.9 + sin(px.y * 0.12) * 2.0);
		float caustic_b = cos(px.y * 0.18 - TIME * wave_speed * 0.7 + px.x * 0.05);
		float caustic = smoothstep(0.55, 0.98, 0.5 + 0.25 * (caustic_a + caustic_b));
		base_col.rgb = mix(base_col.rgb, meniscus_color.rgb, caustic * 0.18);

		// Crisp surface-tension meniscus rim (~1.5 - 2.5 px scaled gently with meniscus_width)
		float border_px = max(1.5, meniscus_width * min(rect_size.x, rect_size.y) * 0.5);
		float border_mask = 1.0 - smoothstep(border_px * 0.55, border_px * 1.15, min_edge);

		// Soft specular glint band near upper meniscus
		float glint_band = exp(-pow((top_dist - 4.0) * 0.45, 2.0));
		float glint_wave = smoothstep(0.35, 0.9, sin(UV.x * 18.0 + TIME * wave_speed * 0.5));
		float glint = glint_band * glint_wave * 0.35;

		vec4 final_col = mix(base_col, meniscus_color, clamp(border_mask * 0.85 + glint, 0.0, 1.0));
		COLOR = final_col;
	}
}
