shader_type canvas_item;

uniform vec4 deep_color : source_color = vec4(0.122, 0.357, 0.420, 0.78);     // #1F5B6B
uniform vec4 shallow_color : source_color = vec4(0.247, 0.592, 0.651, 0.68);  // #3F97A6
uniform vec4 caustic_color : source_color = vec4(0.557, 0.878, 0.910, 0.85);  // #8EE0E8
uniform vec4 meniscus_color : source_color = vec4(0.780, 0.969, 0.980, 0.95); // #C7F7FA
uniform float wave_speed : hint_range(0.1, 6.0) = 1.4;
uniform float wave_amp : hint_range(0.0, 0.08) = 0.02;
uniform float meniscus_width : hint_range(0.01, 0.25) = 0.065;
uniform vec2 rect_size = vec2(96.0, 48.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	// Snap coordinates to viewport pixel grid for crisp pixel-art water ripples
	vec2 px = floor(UV * rect_size) + vec2(0.5);
	vec2 half_size = rect_size * 0.5;
	vec2 npos = (px - half_size) / max(vec2(1.0), half_size - vec2(4.0));

	// Organic irregular puddle shape (asymmetric multi-harmonic contour)
	float ang = atan(npos.y, npos.x);
	float shape_mod = 1.0
		+ 0.11 * sin(ang * 2.0 + 0.7)
		+ 0.08 * cos(ang * 3.0 - 1.1)
		+ 0.05 * sin(ang * 5.0 + 0.4);
	float edge_wobble = 0.022 * sin(ang * 4.0 + TIME * wave_speed)
		+ 0.016 * cos(ang * 3.0 - TIME * wave_speed * 0.85);
	float r = length(npos) / (shape_mod + edge_wobble);

	if (r > 1.06) {
		COLOR = vec4(0.0);
	} else if (r > 0.98) {
		// Subtle damp dark peat rim fading into earth outside puddle edge
		float rim_t = 1.0 - smoothstep(0.98, 1.06, r);
		COLOR = vec4(0.055, 0.095, 0.090, 0.34 * rim_t);
	} else {
		float inward_px = (1.0 - r) * min(half_size.x, half_size.y);

		// Dual slow UV wave ripple + depth gradient (shallow edge -> deep translucent center)
		vec2 wuv = px + vec2(
			sin(px.y * 0.22 + TIME * wave_speed) * (1.2 + wave_amp * 28.0),
			cos(px.x * 0.19 - TIME * wave_speed * 0.8) * (1.0 + wave_amp * 24.0)
		);
		float depth_t = smoothstep(0.05, 0.88, 1.0 - r);
		vec4 base_col = mix(shallow_color, deep_color, depth_t * 0.82);

		// Drifting bright caustic veins
		float c1 = sin(wuv.x * 0.17 + TIME * wave_speed * 0.75 + sin(wuv.y * 0.14) * 1.8);
		float c2 = cos(wuv.y * 0.21 - TIME * wave_speed * 0.62 + wuv.x * 0.06);
		float caustic = step(0.62, 0.5 + 0.25 * (c1 + c2));
		base_col.rgb = mix(base_col.rgb, caustic_color.rgb, caustic * 0.28);

		// Crisp pixel meniscus rim along upper & lateral surface tension edge
		float rim_px = max(1.4, meniscus_width * min(rect_size.x, rect_size.y) * 0.35);
		float upper_bias = clamp(0.65 - npos.y * 0.55, 0.22, 1.0);
		float meniscus_mask = (1.0 - step(rim_px, inward_px)) * upper_bias;

		// Soft specular arc on upper-left pocket
		float spec_arc = step(inward_px, rim_px * 2.8) * step(1.2, inward_px)
			* smoothstep(0.15, 0.65, -npos.y * 0.7 - npos.x * 0.35);
		float shimmer = step(0.25, sin(px.x * 0.25 + TIME * wave_speed * 0.7));

		// Periodic appearing tiny surface micro-bubbles / sparkles
		vec2 cell = floor(px / 10.0);
		float cell_rnd = hash21(cell);
		float cell_phase = fract(TIME * 0.28 + cell_rnd * 6.283);
		float bubble_on = step(0.76, cell_rnd) * smoothstep(0.0, 0.18, cell_phase) * (1.0 - smoothstep(0.45, 0.85, cell_phase));
		vec2 local_c = floor(mod(px, 10.0)) - vec2(4.0 + floor(cell_rnd * 2.0));
		float bubble_px = step(length(local_c), 0.9) * step(0.25, 1.0 - r) * bubble_on;

		vec3 col = base_col.rgb;
		float alpha = base_col.a;
		col = mix(col, caustic_color.rgb, spec_arc * shimmer * 0.55);
		col = mix(col, meniscus_color.rgb, clamp(meniscus_mask + bubble_px * 0.9, 0.0, 1.0));
		alpha = max(alpha, max(meniscus_mask * meniscus_color.a, bubble_px * 0.9));

		COLOR = vec4(col, alpha);
	}
}
