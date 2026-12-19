shader_type canvas_item;

// Woda kapilarna: ciemna, miekko zabarwiona kieszen z 1-px refrakcja tla i dryfujacymi pylkami.
// Linia menisku (#BCEEF2) jest rysowana przez WaterZone.gd tylko na wolnej powierzchni woda-powietrze.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec4 deep_color : source_color = vec4(0.122, 0.357, 0.420, 0.72);     // #1F5B6B
uniform vec4 shallow_color : source_color = vec4(0.247, 0.592, 0.651, 0.62);  // #3F97A6
uniform vec4 caustic_color : source_color = vec4(0.557, 0.878, 0.910, 0.85);  // #8EE0E8
uniform vec4 meniscus_color : source_color = vec4(0.737, 0.933, 0.949, 0.95); // #BCEEF2
uniform float wave_speed : hint_range(0.1, 6.0) = 1.4;
uniform float wave_amp : hint_range(0.0, 0.08) = 0.022;
uniform float water_level_y = -100000.0;
uniform vec2 flow_dir = vec2(0.0, 0.0);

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
	if (v_world_pos.y < water_level_y) {
		discard;
	}
	vec2 px = floor(v_world_pos) + vec2(0.5);
	vec2 flow_off = flow_dir * TIME;
	vec2 fpx = px - flow_off * 0.85;

	vec2 wuv = fpx + vec2(
		sin(fpx.y * 0.19 + TIME * wave_speed) * (1.1 + wave_amp * 26.0),
		cos(fpx.x * 0.16 - TIME * wave_speed * 0.82) * (0.9 + wave_amp * 22.0)
	);

	// Dwie twarde warstwy koloru zamiast gladkiego gradientu
	float band = 0.5 + 0.5 * sin(wuv.y * 0.08 + wuv.x * 0.05 + TIME * 0.6);
	vec4 base_col = band > 0.5 ? deep_color : shallow_color;

	// Rzadkie, cienkie kaustyki
	float c1 = sin(wuv.x * 0.16 + TIME * wave_speed * 0.72 + sin(wuv.y * 0.13) * 1.9);
	float c2 = cos(wuv.y * 0.20 - TIME * wave_speed * 0.58 + wuv.x * 0.06);
	float caustic = step(0.66, 0.5 + 0.26 * (c1 + c2));
	base_col.rgb = mix(base_col.rgb, caustic_color.rgb, caustic * 0.25);

	// Refrakcja: przesuniecie tla o 1 piksel (kolumnami), wnetrze lekko sciemnione
	float shift = floor(sin(fpx.y * 0.35 + TIME * wave_speed) * 1.5 + 0.5);
	vec3 behind = texture(screen_tex, SCREEN_UV + vec2(shift, 0.0) * SCREEN_PIXEL_SIZE).rgb;
	vec3 col = mix(behind * 0.92, base_col.rgb, base_col.a);

	// Dryfujace pylki / ziarenka w kroplach: siatka 9 px, kazde ziarno to 1 piksel, plynace z nurtem flow_dir
	vec2 sp = px - flow_off * 1.15 + vec2(TIME * 1.2, sin(TIME * 0.4 + px.x * 0.05) * 1.5 + TIME * 0.4);
	vec2 cell = floor(sp / 9.0);
	float h = hash21(cell);
	vec2 lpos = floor(mod(sp, 9.0));
	vec2 tpos = floor(vec2(hash21(cell + 3.7), hash21(cell + 8.1)) * 9.0);
	float speck = step(0.80, h) * step(abs(lpos.x - tpos.x) + abs(lpos.y - tpos.y), 0.5);
	col = mix(col, caustic_color.rgb, speck * 0.75);

	COLOR = vec4(col, 1.0);
}
