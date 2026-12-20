shader_type canvas_item;
// Woda komorkowa: TEXTURE to siatka WaterSim (R = objetosc, G = skala). Jeden piksel tekstury = komorka 8 px.

uniform vec4 shallow_color : source_color = vec4(0.247, 0.592, 0.651, 0.62);
uniform vec4 deep_color : source_color = vec4(0.122, 0.357, 0.420, 0.80);
uniform vec4 meniscus_color : source_color = vec4(0.737, 0.933, 0.949, 0.95);
uniform float cell_px = 8.0;
uniform sampler2D cells : filter_nearest, repeat_disable;
uniform float time_scale = 1.0;

float vol(vec2 ps, vec2 c) {
	if (c.x < 0.0 || c.y < 0.0 || c.x >= 1.0 / ps.x || c.y >= 1.0 / ps.y) return 0.0;
	return texture(cells, (c + 0.5) * ps).r;
}
float sol(vec2 ps, vec2 c) {
	if (c.x < 0.0 || c.y < 0.0 || c.x >= 1.0 / ps.x || c.y >= 1.0 / ps.y) return 1.0;
	return texture(cells, (c + 0.5) * ps).g;
}

vec4 shade(vec2 uv, vec2 ps, float t) {
	vec2 gp = uv / ps;
	vec2 c = floor(gp);
	vec2 f = fract(gp);
	float v = vol(ps, c);
	float s = sol(ps, c);
	vec2 up = c - vec2(0.0, 1.0);
	vec2 dn = c + vec2(0.0, 1.0);
	vec2 lf = c - vec2(1.0, 0.0);
	vec2 rt = c + vec2(1.0, 0.0);
	float va = vol(ps, up);
	if (s > 0.5) {
		// komorka skaly: dociagnij wode sasiadow pod teren (zakrywa szczeliny miedzy siatka a krzywa terenu)
		float vl = vol(ps, lf) * (1.0 - sol(ps, lf));
		float vr = vol(ps, rt) * (1.0 - sol(ps, rt));
		v = max(vl, vr);
		if (va > 0.9 && sol(ps, up) < 0.5) v = 1.0;
		va = 0.0;
	}
	if (v < 0.01) return vec4(0.0);
	bool water_above = va > 0.05;
	bool falling = s < 0.5 && !water_above && sol(ps, dn) < 0.5 && vol(ps, dn) < 0.95 && v < 0.95;
	if (falling) {
		// strumien: pionowa struzka, szerokosc ~ objetosc
		float w = max(v, 1.5 / cell_px) * 0.5;
		float wob = sin(t * 9.0 + c.y * 1.7) * 0.06;
		if (abs(f.x - 0.5 - wob) > w) return vec4(0.0);
		return mix(shallow_color, meniscus_color, 0.35);
	}
	float fill = 1.0;
	if (!water_above) {
		// gladkie lustro: interpolacja wysokosci z sasiadami (sciana = wlasny poziom)
		float vl = sol(ps, lf) > 0.5 ? v : vol(ps, lf);
		float vr = sol(ps, rt) > 0.5 ? v : vol(ps, rt);
		if (vol(ps, lf - vec2(0.0, 1.0)) > 0.05) vl = 1.0;
		if (vol(ps, rt - vec2(0.0, 1.0)) > 0.05) vr = 1.0;
		float h = f.x < 0.5 ? mix((vl + v) * 0.5, v, f.x * 2.0) : mix(v, (v + vr) * 0.5, (f.x - 0.5) * 2.0);
		fill = clamp(h, 0.0, 1.0) + sin(t * 2.3 + (c.x + f.x) * 2.1) * 0.025;
	}
	float top = 1.0 - fill;
	if (f.y < top) return vec4(0.0);
	float d = 0.0;
	for (int k = 1; k <= 4; k++) d += step(0.5, vol(ps, c - vec2(0.0, float(k))));
	float depth = clamp((d + f.y) / 5.0, 0.0, 1.0);
	vec4 col = mix(shallow_color, deep_color, depth);
	if (!water_above && (f.y - top) * cell_px < 1.0) col = meniscus_color;
	return col;
}

void fragment() {
	COLOR = shade(UV, TEXTURE_PIXEL_SIZE, TIME * time_scale);
}
