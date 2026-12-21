shader_type canvas_item;
// Woda komorkowa: `cells` to siatka WaterSim (R = objetosc, G = skala, B = gestosc terenu w rogu).
// Jeden piksel tekstury = komorka 8 px. Rysowane pod terenem.
// Trzy tryby:
//  - kaluza: woda na wodzie albo gleboka (>= pool_min): prostokat z gladkim lustrem,
//  - film: plytka woda lezaca na terenie: warstwa o grubosci objetosci, przylega do zbocza
//    (odleglosc od powierzchni terenu z gestosci), wiec splyw po skosie nie robi schodkow,
//  - spadanie: krople albo gladka struzka.
// cells_prev + blend: przejscie miedzy krokami symulacji (20 Hz), zeby woda plynela, a nie skakala.

uniform vec4 shallow_color : source_color = vec4(0.247, 0.592, 0.651, 0.62);
uniform vec4 deep_color : source_color = vec4(0.122, 0.357, 0.420, 0.80);
uniform vec4 meniscus_color : source_color = vec4(0.737, 0.933, 0.949, 0.95);
uniform vec4 drop_color : source_color = vec4(0.62, 0.86, 0.90, 0.85);
uniform float cell_px = 8.0;
uniform float film_min = 0.06;
uniform float pool_min = 0.75;
uniform sampler2D cells : filter_nearest, repeat_disable;
uniform sampler2D cells_prev : filter_nearest, repeat_disable;
uniform float blend = 1.0;
uniform float time_scale = 1.0;

bool outside(vec2 ps, vec2 c) {
	return c.x < 0.0 || c.y < 0.0 || c.x >= 1.0 / ps.x || c.y >= 1.0 / ps.y;
}
float vol(vec2 ps, vec2 c) {
	if (outside(ps, c)) return 0.0;
	vec2 uv = (c + 0.5) * ps;
	return mix(texture(cells_prev, uv).r, texture(cells, uv).r, blend);
}
float sol(vec2 ps, vec2 c) {
	if (outside(ps, c)) return 1.0;
	return texture(cells, (c + 0.5) * ps).g;
}
float cden(vec2 ps, vec2 c) {
	if (outside(ps, c)) return 4.0;
	return (texture(cells, (c + 0.5) * ps).b * 255.0 - 128.0) / 8.0;
}
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// odleglosc od powierzchni terenu w komorkach (dodatnia w powietrzu), z gestosci w rogach
float terrain_dist(vec2 ps, vec2 gp) {
	vec2 c = floor(gp);
	vec2 f = gp - c;
	float a = cden(ps, c);
	float b = cden(ps, c + vec2(1.0, 0.0));
	float d = cden(ps, c + vec2(0.0, 1.0));
	float e = cden(ps, c + vec2(1.0, 1.0));
	float top = mix(a, b, f.x);
	float bot = mix(d, e, f.x);
	vec2 grad = vec2(mix(b - a, e - d, f.y), bot - top);
	return -mix(top, bot, f.y) / max(length(grad), 0.75);
}

// komorka filmu: powietrze na terenie, bez wody nad soba, plytka
float film_vol(vec2 ps, vec2 c) {
	if (sol(ps, c) > 0.5) return 0.0;
	if (sol(ps, c + vec2(0.0, 1.0)) < 0.5) return 0.0;
	if (vol(ps, c - vec2(0.0, 1.0)) > 0.5) return 0.0;
	float v = vol(ps, c);
	if (v < pool_min) return v;
	// gleboka, ale z boku woda ma gdzie zejsc (zbocze): nadal warstwa przy terenie, nie prostokat
	vec2 l = c - vec2(1.0, 0.0);
	vec2 r = c + vec2(1.0, 0.0);
	if ((sol(ps, l) < 0.5 && vol(ps, l) < 0.3) || (sol(ps, r) < 0.5 && vol(ps, r) < 0.3)) return min(v, 1.0);
	return 0.0;
}

// komorka kaluzy: powietrze z woda, ktora nie jest filmem
bool pool_cell(vec2 ps, vec2 c) {
	if (sol(ps, c) > 0.5) return false;
	float v = vol(ps, c);
	if (v < film_min) return false;
	return film_vol(ps, c) <= 0.0;
}

// poziom wody kolumny wzgledem dolu wiersza c (w wierszach): 0..1 w tej komorce, ujemny = nizej
// (woda w komorce pod spodem), > 1 = wyzej (woda nad). -9 = brak wody / sciana (nie ciagnie lustra).
float level(vec2 ps, vec2 c) {
	if (sol(ps, c) > 0.5) return -9.0;
	vec2 u = c - vec2(0.0, 1.0);
	float vu = vol(ps, u);
	float v = vol(ps, c);
	// woda nad komorka lezy na niej tylko wtedy, gdy komorka jest pelna (inaczej to spadajace krople)
	if (vu > 0.05 && v >= 0.95 && sol(ps, u) < 0.5) return 1.0 + min(vu, 1.0);
	if (v >= film_min) return v;
	vec2 d = c + vec2(0.0, 1.0);
	if (sol(ps, d) < 0.5 && vol(ps, d) >= film_min) return vol(ps, d) - 1.0;
	return -9.0;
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
		// lustro strugi: jasna krawedz od strony swiatla i przesuwajace sie odblaski w dol
		float sx = f.x - 0.5 - wob;
		if (sx < 0.0 && dx > w - 1.0 / cell_px) col = meniscus_color;
		else if (fract(wy * 0.35 - t * 2.2 + c.x * 0.13) < 0.12 && dx < w * 0.5) col = mix(col, meniscus_color, 0.7);
		else col.a *= 1.0 - smoothstep(w - 1.0 / cell_px, w, dx) * 0.5;
		return col;
	}
	if (v >= 0.06) {
		float dx = abs(f.x - 0.5 - wob);
		if (dx < 0.75 / cell_px) {
			vec4 col = drop_color;
			if (fract(wy * 0.35 - t * 2.2 + c.x * 0.13) < 0.16) col = mix(col, meniscus_color, 0.7);
			return col;
		}
		return vec4(0.0);
	}
	float lx = 0.5;
	float speed = 2.6 + hash(vec2(c.x, 7.0));
	float ph = fract(hash(vec2(c.x * 1.7, 3.0)) - (t * speed - wy) * 0.5);
	if (ph < 0.25 && abs(f.x - lx) < 0.75 / cell_px) return drop_color;
	return vec4(0.0);
}

// film: warstwa przy terenie, grubosc z objetosci komorek filmu w sasiedztwie 3x3
vec4 film(vec2 ps, vec2 gp, float t) {
	vec2 c = floor(gp);
	float hv = 0.0;
	for (float dy = -1.0; dy <= 1.0; dy += 1.0) {
		for (float dx = -1.0; dx <= 1.0; dx += 1.0) {
			vec2 n = c + vec2(dx, dy);
			float fv = film_vol(ps, n);
			if (fv < film_min) continue;
			// wplyw maleje z odlegloscia od srodka komorki filmu (gladkie przejscia miedzy komorkami)
			float w = clamp(1.6 - length(gp - (n + vec2(0.5, 0.7))), 0.0, 1.0);
			hv = max(hv, fv * w);
		}
	}
	if (hv < film_min * 0.5) return vec4(0.0);
	float dist = terrain_dist(ps, gp);
	// rant terenu zaslania ok. 2 px: warstwa zaczyna sie wyzej, zeby lustro bylo widac
	float thick = 0.22 + hv * 0.85 + sin(t * 2.7 + gp.x * 2.3) * 0.02;
	if (dist < -0.35 || dist > thick) return vec4(0.0);
	vec4 col = shallow_color;
	float under = (thick - dist) * cell_px;
	if (under < 1.0) col = meniscus_color;
	else if (under < 2.0) col = mix(shallow_color, meniscus_color, 0.45);
	// odblaski plynacej wody: przesuwaja sie wzdluz warstwy
	else if (fract(gp.x * 0.5 + gp.y * 0.5 - t * 0.9) < 0.08) col = mix(shallow_color, meniscus_color, 0.35);
	return col;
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
	// Szybkie wyjscie dla pustych pikseli (pomija petle 3x3 film() dla wiekszosci ekranu)
	if (s < 0.5 && v < 0.004) {
		if (vol(ps, up) < 0.004 && vol(ps, dn) < 0.004 && vol(ps, lf) < 0.004 && vol(ps, rt) < 0.004) {
			return vec4(0.0);
		}
	}
	float va = vol(ps, up);
	bool deep_interior = (s < 0.5 && v >= pool_min && sol(ps, dn) < 0.5 && va >= 0.85);
	vec4 fl = deep_interior ? vec4(0.0) : film(ps, gp, t);
	if (s > 0.5) {
		// komorka skaly: dociagnij wode kaluz sasiadow pod teren (zakrywa szczeliny przy brzegu)
		float vl = pool_cell(ps, lf) ? vol(ps, lf) : 0.0;
		float vr = pool_cell(ps, rt) ? vol(ps, rt) : 0.0;
		v = max(vl, vr);
		if (va > 0.9 && sol(ps, up) < 0.5) v = 1.0;
		va = 0.0;
		if (v < film_min) return fl;
	} else {
		bool fall = va < 0.05 && sol(ps, dn) < 0.5 && vol(ps, dn) < 0.95 && v < 0.95;
		if (fall) {
			if (v < 0.004) return fl;
			vec4 fc = falling(c, f, v, t);
			return fc.a > 0.0 ? fc : fl;
		}
		if (va > 0.004 && va < 0.95 && v < film_min && sol(ps, up) < 0.5) {
			vec4 fc = falling(c, f, va, t);
			return fc.a > 0.0 ? fc : fl;
		}
		if (film_vol(ps, c) > 0.0) return fl;
	}
	bool water_above = sol(ps, up) < 0.5 && va >= 0.85 && v >= 0.92;
	float fill = 1.0;
	if (!water_above) {
		// lustro z poziomow kolumn: miedzy kolumnami interpolacja (takze o wiersz w dol),
		// wiec splyw po zboczu jest skosem, a nie schodkami; przy otwartym powietrzu z boku opada do 0
		float lc = s > 0.5 ? v : level(ps, c);
		if (lc < -8.0) return fl;
		float ll = level(ps, lf);
		float lr = level(ps, rt);
		if (ll < -8.0) ll = (sol(ps, lf) < 0.5) ? 0.0 : max(lc, 0.0);
		if (lr < -8.0) lr = (sol(ps, rt) < 0.5) ? 0.0 : max(lc, 0.0);
		float h = f.x < 0.5 ? mix((ll + lc) * 0.5, lc, f.x * 2.0) : mix(lc, (lc + lr) * 0.5, (f.x - 0.5) * 2.0);
		fill = min(h, 1.0) + sin(t * 2.3 + (c.x + f.x) * 2.1) * 0.025;
		if (fill <= 0.0) return fl;
	}
	float top = 1.0 - fill;
	if (f.y < top) return fl;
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
