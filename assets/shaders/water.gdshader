shader_type canvas_item;

uniform vec4 deep_color : source_color = vec4(0.122, 0.357, 0.420, 0.72);     // #1F5B6B
uniform vec4 shallow_color : source_color = vec4(0.247, 0.592, 0.651, 0.62);  // #3F97A6
uniform vec4 caustic_color : source_color = vec4(0.557, 0.878, 0.910, 0.85);  // #8EE0E8
uniform vec4 meniscus_color : source_color = vec4(0.780, 0.969, 0.980, 0.95); // #C7F7FA
uniform float wave_speed : hint_range(0.1, 6.0) = 1.4;
uniform float wave_amp : hint_range(0.0, 0.08) = 0.022;

varying vec2 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	// Snap world coordinates to pixel grid so curved water polygons stay razor sharp
	vec2 px = floor(v_world_pos) + vec2(0.5);

	// Dual slow wave ripple
	vec2 wuv = px + vec2(
		sin(px.y * 0.19 + TIME * wave_speed) * (1.1 + wave_amp * 26.0),
		cos(px.x * 0.16 - TIME * wave_speed * 0.82) * (0.9 + wave_amp * 22.0)
	);

	// Gentle organic gradient + depth ripples
	float grad_wave = 0.5 + 0.5 * sin(wuv.y * 0.08 + wuv.x * 0.05 + TIME * 0.6);
	vec4 base_col = mix(shallow_color, deep_color, clamp(grad_wave * 0.85, 0.0, 1.0));

	// Drifting bright caustic veins
	float c1 = sin(wuv.x * 0.16 + TIME * wave_speed * 0.72 + sin(wuv.y * 0.13) * 1.9);
	float c2 = cos(wuv.y * 0.20 - TIME * wave_speed * 0.58 + wuv.x * 0.06);
	float caustic = step(0.60, 0.5 + 0.26 * (c1 + c2));
	base_col.rgb = mix(base_col.rgb, caustic_color.rgb, caustic * 0.30);

	// Soft surface shimmer streaks
	float shimmer = step(0.72, 0.5 + 0.5 * sin(px.x * 0.14 - px.y * 0.08 + TIME * wave_speed * 0.9));
	base_col.rgb = mix(base_col.rgb, caustic_color.rgb, shimmer * 0.14);

	// Periodic appearing tiny surface micro-bubbles
	vec2 cell = floor(px / 11.0);
	float cell_rnd = hash21(cell);
	float cell_phase = fract(TIME * 0.26 + cell_rnd * 6.283);
	float bubble_on = step(0.79, cell_rnd) * smoothstep(0.0, 0.18, cell_phase) * (1.0 - smoothstep(0.45, 0.85, cell_phase));
	vec2 local_c = floor(mod(px, 11.0)) - vec2(4.5 + floor(cell_rnd * 2.0));
	float bubble_px = step(length(local_c), 0.95) * bubble_on;

	vec3 col = mix(base_col.rgb, meniscus_color.rgb, bubble_px * 0.85);
	float alpha = max(base_col.a, bubble_px * 0.90);

	COLOR = vec4(col, alpha);
}
