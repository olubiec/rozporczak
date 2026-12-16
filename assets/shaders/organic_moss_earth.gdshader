shader_type canvas_item;

uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float noise_scale : hint_range(0.02, 0.5) = 0.14;
uniform float depth_shade : hint_range(0.0, 0.5) = 0.12;

varying vec2 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.57);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	// World-space quantization keeps every pixel crisp on 480x270 regardless of polygon transforms
	vec2 wp = floor(v_world_pos);

	// Broad organic peat strata & clumping
	float n_broad = vnoise(wp * (noise_scale * 0.35));
	float n_mid = vnoise(wp * noise_scale + vec2(17.3, -9.1));
	float n_fine = hash21(wp);

	// Tangled root fibers running through soil
	float warp = (n_broad - 0.5) * 14.0;
	float vein_a = sin(wp.y * 0.14 + wp.x * 0.05 + warp * 0.45);
	float vein_b = cos(wp.x * 0.11 - wp.y * 0.06 + n_mid * 5.2);
	float root_fiber = smoothstep(0.74, 0.94, abs(vein_a) * 0.6 + abs(vein_b) * 0.45);
	float micro_vein = step(0.86, 0.5 + 0.5 * sin(wp.x * 0.27 + wp.y * 0.19 + n_broad * 6.0));

	// Core palette: #131A14, #1F241B, #2E241C, #3F3024
	vec3 col_deep = vec3(0.075, 0.102, 0.078);   // #131A14
	vec3 col_peat = vec3(0.122, 0.141, 0.106);   // #1F241B
	vec3 col_soil = vec3(0.180, 0.141, 0.110);   // #2E241C
	vec3 col_root = vec3(0.247, 0.188, 0.141);   // #3F3024
	vec3 col_pebble = vec3(0.285, 0.255, 0.210); // subtle warm mineral fleck

	vec3 col = mix(col_deep, col_peat, smoothstep(0.28, 0.68, n_broad));
	col = mix(col, col_soil, smoothstep(0.45, 0.82, n_mid) * 0.78);
	col = mix(col, col_root, root_fiber * 0.82);
	col = mix(col, col_soil * 1.15, micro_vein * 0.28);

	// Subtle porous dark earth specks and occasional tiny pebble (no pure black)
	if (n_fine > 0.968 && n_mid > 0.42) {
		col = col_pebble;
	} else if (n_fine < 0.085) {
		col *= 0.84;
	}

	// Gentle vertical stratification darkening deeper into the cushion
	float y_depth = clamp((wp.y - 140.0) / 620.0, 0.0, 1.0);
	col *= 1.0 - y_depth * depth_shade;

	COLOR = vec4(col * tint_color.rgb, tint_color.a);
}
