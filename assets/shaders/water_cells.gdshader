shader_type canvas_item;
// Woda komorkowa: `cells` to siatka WaterSim (R = objetosc, G = skala). Jeden piksel tekstury = komorka 8 px.
// Rysowane pod terenem, wiec woda dociagnieta pod skale chowa schodki siatki za krzywa terenu.
// Cienkie warstwy (< film_min) nie sa rysowane, spadajaca woda to krople albo gladka struzka.

uniform vec4 shallow_color : source_color = vec4(0.247, 0.592, 0.651, 0.62);
uniform vec4 deep_color : source_color = vec4(0.122, 0.357, 0.420, 0.80);
uniform vec4 meniscus_color : source_color = vec4(0.737, 0.933, 0.949, 0.95);
uniform vec4 drop_color : source_color = vec4(0.62, 0.86, 0.90, 0.85);
uniform float cell_px = 8.0;
uniform float film_min = 0.10;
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
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// woda spadajaca: krople (malo wody) albo struzka (duzo), ciagla miedzy komorkami
vec4 falling(vec2 c, vec2 f, float v, float t) {
	float wy = c.y + f.y;
	float wob = sin(t * 5.0 + wy * 0.9 + c.x * 3.1) * 0.08;
	if (v > 0.35) {
		float w = clamp(sqrt(v) * 0.32, 0.12, 0.42);
		float dx = abs(f.x - 0.5 - wob);
		if (dx > w) return vec4(0.0);
		vec4 col = mix(shallow_color, drop_color, 0.45);
		col.a *= 1.0 - smoothstep(w - 1.0 / cell_px, w, dx) * 0.5;
		return col;
	}
	// 1-2 tory kropel na kolumne, pozycja przesuwa sie w dol w czasie
	float lanes = v > 0.15 ? 2.0 : 1.0;
	for (float k = 0.0; k < 2.0; k += 1.0) {
		if (k >= lanes) break;
		float lx = 0.3 + 0.4 * hash(vec2(c.x, k));
		float speed = 2.6 + hash(vec2(c.x, k + 7.0));
		float ph = fract(hash(vec2(c.x * 1.7, k + 3.0)) - (t * speed - wy) * 0.5);
		// kropla: ~2 px dlugosci, 1 px szerokosci
		if (ph < 0.25 && abs(f.x - lx) < 0.75 / cell_px) return drop_color;
	}
	return vec4(0.0);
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
		if (v < film_min) return vec4(0.0);
	} else {
		bool fall = va < 0.05 && sol(ps, dn) < 0.5 && vol(ps, dn) < 0.95 && v < 0.95;
		if (fall) {
			if (v < 0.004) return vec4(0.0);
			return falling(c, f, v, t);
		}
		// pod spadajaca woda tez: struzka konczy sie w kaluzy, a nie urywa
		if (va > 0.004 && va < 0.95 && v < film_min && sol(ps, up) < 0.5) return falling(c, f, va, t);
	}
	bool water_above = va > 0.05;
	if (v < film_min && !water_above) return vec4(0.0);
	float fill = 1.0;
	if (!water_above) {
		// gladkie lustro: interpolacja wysokosci z sasiadami (sciana = wlasny poziom)
		float vl = sol(ps, lf) > 0.5 ? v : vol(ps, lf);
		float vr = sol(ps, rt) > 0.5 ? v : vol(ps, rt);
		if (vol(ps, lf - vec2(0.0, 1.0)) > 0.05) vl = 1.0;
		if (vol(ps, rt - vec2(0.0, 1.0)) > 0.05) vr = 1.0;
		// sasiad bez wody nie sciaga lustra w dol schodkiem: brzeg jest za terenem albo zwisa w kropli
		if (vl < film_min) vl = v;
		if (vr < film_min) vr = v;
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
