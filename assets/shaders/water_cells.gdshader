shader_type canvas_item;
// Woda komorkowa: `cells` to objetosci z WaterSim (R32F), `ground` to teren (G = skala, B = gestosc w rogu).
// Jeden piksel tekstury = komorka 8 px. Rysowane pod terenem.
// Trzy tryby:
//  - kaluza: woda na wodzie albo gleboka (>= pool_min): prostokat z gladkim lustrem,
//  - film: plytka woda lezaca na terenie: warstwa o grubosci objetosci, przylega do zbocza
//    (odleglosc od powierzchni terenu z gestosci), wiec splyw po skosie nie robi schodkow,
//  - spadanie: ciagla struga (bez osobnych kropel po bokach).
// cells_prev + blend: przejscie miedzy krokami symulacji (20 Hz), zeby woda plynela, a nie skakala.

uniform vec4 shallow_color : source_color = vec4(0.247, 0.592, 0.651, 0.62);
uniform vec4 deep_color : source_color = vec4(0.122, 0.357, 0.420, 0.80);
uniform vec4 meniscus_color : source_color = vec4(0.737, 0.933, 0.949, 0.95);
uniform vec4 drop_color : source_color = vec4(0.62, 0.86, 0.90, 0.85);
uniform float cell_px = 8.0;
uniform float film_min = 0.06;
uniform float pool_min = 0.75;
// slabsze strugi (resztki rozbryzgow) nie sa rysowane
uniform float stream_min = 0.09;
uniform sampler2D cells : filter_nearest, repeat_disable;
uniform sampler2D ground : filter_nearest, repeat_disable;
uniform sampler2D cells_prev : filter_nearest, repeat_disable;
uniform float blend = 1.0;
uniform float time_scale = 1.0;

bool outside(vec2 ps, vec2 c) {
	return c.x < 0.0 || c.y < 0.0 || c.x >= 1.0 / ps.x || c.y >= 1.0 / ps.y;
}
float vol(vec2 ps, vec2 c) {
	if (outside(ps, c)) return 0.0;
	vec2 uv = (c + 0.5) * ps;
	return min(mix(texture(cells_prev, uv).r, texture(cells, uv).r, blend), 1.0);
}
float sol(vec2 ps, vec2 c) {
	if (outside(ps, c)) return 1.0;
	return texture(ground, (c + 0.5) * ps).g;
}
float cden(vec2 ps, vec2 c) {
	if (outside(ps, c)) return 4.0;
	return (texture(ground, (c + 0.5) * ps).b * 255.0 - 128.0) / 8.0;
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

// czy woda w komorce ma na czym lezec: teren albo pelna komorka pod spodem
bool rests(vec2 ps, vec2 c) {
	vec2 d = c + vec2(0.0, 1.0);
	return sol(ps, d) > 0.5 || vol(ps, d) >= 0.9;
}

// sila strugi w kolumnie: najwieksza objetosc w oknie pionowym. Symulacja spuszcza wode paczkami,
// wiec pojedyncza komorka raz jest pelna, raz pusta; okno sklada paczki w ciagly strumien.
float strand(vec2 ps, vec2 c) {
	if (sol(ps, c) > 0.5) return 0.0;
	float m = vol(ps, c);
	vec2 u = c;
	float k = 1.0;
	for (int i = 0; i < 3; i++) {
		u.y -= 1.0;
		k -= 0.2;
		if (sol(ps, u) > 0.5) break;
		m = max(m, vol(ps, u) * k);
	}
	vec2 d = c + vec2(0.0, 1.0);
	if (sol(ps, d) < 0.5 && !rests(ps, d)) m = max(m, vol(ps, d) * 0.8);
	return m;
}

// kolumna obok mocniejszej strugi oddaje jej wode (bez luznych kropel po bokach);
// szeroka masa wody (>= wide) spada jako calosc
const float WIDE = 0.45;
float stream(vec2 ps, vec2 c, float s, float l, float r) {
	if (s < stream_min) return 0.0;
	if (s < WIDE && (l > s * 1.02 || r >= s * 0.98)) return 0.0;
	return min(s + (min(l, WIDE) + min(r, WIDE)) * 0.4, 1.6);
}
float stream_at(vec2 ps, vec2 c) {
	return stream(ps, c, strand(ps, c), strand(ps, c - vec2(1.0, 0.0)), strand(ps, c + vec2(1.0, 0.0)));
}

float half_width(float s) {
	return s <= 0.0 ? 0.0 : clamp(sqrt(s) * 0.36, 0.10, 0.46);
}

// woda spadajaca: jedna gladka struga na kolumne, szerokosc plynnie zmienia sie miedzy wierszami
vec4 falling(vec2 ps, vec2 c, vec2 f, float t) {
	float s = strand(ps, c);
	float l = strand(ps, c - vec2(1.0, 0.0));
	float r = strand(ps, c + vec2(1.0, 0.0));
	float w0 = half_width(stream(ps, c, s, l, r));
	if (w0 <= 0.0) return vec4(0.0);
	vec2 n = c + vec2(0.0, f.y < 0.5 ? -1.0 : 1.0);
	float wn = sol(ps, n) > 0.5 || (f.y > 0.5 && rests(ps, n)) ? w0 : half_width(stream_at(ps, n));
	float k = abs(f.y - 0.5) * 2.0;
	// koniec strugi w powietrzu zweza sie, zamiast urywac sie prosto
	float w = wn > 0.0 ? mix(w0, (w0 + wn) * 0.5, k) : w0 * sqrt(max(0.0, 1.0 - k));
	float wy = c.y + f.y;
	float sx = f.x - 0.5 - sin(t * 3.0 + wy * 0.5 + c.x * 3.1) * 0.05;
	bool open_l = !(s >= WIDE && l >= WIDE);
	bool open_r = !(s >= WIDE && r >= WIDE);
	if (sx < 0.0 ? (open_l && -sx > w) : (open_r && sx > w)) return vec4(0.0);
	vec4 col = mix(shallow_color, drop_color, 0.35);
	if (w > 0.2) {
		if (open_l && sx < 0.0 && -sx > w - 1.0 / cell_px) return mix(col, meniscus_color, 0.75);
		// plynace pasma swiatla wewnatrz strugi
		float band = sin(wy * 1.3 - t * 9.0 + sx * 6.0 + c.x);
		if (band > 0.55 && abs(sx) < w * 0.6) col = mix(col, meniscus_color, 0.28);
	}
	return col;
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
	float thick = 0.22 + hv * 0.85;
	if (dist < -0.35 || dist > thick) return vec4(0.0);
	vec4 col = shallow_color;
	float under = (thick - dist) * cell_px;
	if (under < 1.0) col = mix(meniscus_color, shallow_color, 0.22 + 0.22 * sin(t * 1.3 + gp.x * 0.9));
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
		if (vol(ps, up) < 0.004 && vol(ps, dn) < 0.004 && vol(ps, lf) < 0.004 && vol(ps, rt) < 0.004
			&& strand(ps, c) < stream_min) {
			return vec4(0.0);
		}
	}
	float va = vol(ps, up);
	bool deep_interior = (s < 0.5 && v >= pool_min && sol(ps, dn) < 0.5 && va >= 0.85);
	vec4 fl = deep_interior ? vec4(0.0) : film(ps, gp, t);
	bool covered = false;
	if (s > 0.5) {
		// komorka skaly: dociagnij wode kaluz sasiadow pod teren (zakrywa szczeliny przy brzegu)
		float vl = pool_cell(ps, lf) ? vol(ps, lf) : 0.0;
		float vr = pool_cell(ps, rt) ? vol(ps, rt) : 0.0;
		v = max(vl, vr);
		if (va > 0.9 && sol(ps, up) < 0.5) v = 1.0;
		// nad sasiadem stoi woda: to srodek kaluzy, nie lustro (inaczej kreska przy scianie w kazdym wierszu)
		vec2 src = vl >= vr ? lf : rt;
		vec2 su = src - vec2(0.0, 1.0);
		covered = v >= 0.9 && sol(ps, su) < 0.5 && vol(ps, su) >= film_min;
		va = 0.0;
		if (v < film_min) return fl;
	} else {
		// nic pod spodem: to spada, nigdy nie jest lustrem (inaczej w powietrzu wisialy kreski)
		if (!rests(ps, c)) {
			vec4 fc = falling(ps, c, f, t);
			return fc.a > 0.0 ? fc : fl;
		}
		// struga dochodzi do lustra albo do podloza
		if (v < 0.9 && va > 0.004 && sol(ps, up) < 0.5) {
			vec4 fc = falling(ps, c, f, t);
			if (fc.a > 0.0 && f.y < 1.0 - v) return fc;
		}
		if (film_vol(ps, c) > 0.0) return fl;
	}
	// kazda woda stojaca na pelnej komorce ja przykrywa: jedno lustro na kolumne, bez kresek w srodku
	bool water_above = covered || sol(ps, up) < 0.5 && va >= film_min && v >= 0.9;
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
		fill = min(h, 1.0);
		// cienka woda na pelnej komorce: co najmniej jeden rzad pikseli. Komorka pod spodem nie rysuje
		// wtedy lustra, wiec bez tego falowanie robilo z niego przerywana, migajaca kreske.
		if (s < 0.5 && v >= film_min && sol(ps, dn) < 0.5 && vol(ps, dn) >= 0.9) fill = max(fill, 1.0 / cell_px);
		if (fill <= 0.0) return fl;
	}
	float top = 1.0 - fill;
	if (f.y < top) return fl;
	float d = 0.0;
	for (int k = 1; k <= 4; k++) d += step(0.5, vol(ps, c - vec2(0.0, float(k))));
	float depth = clamp((d + f.y) / 5.0, 0.0, 1.0);
	vec4 col = mix(shallow_color, deep_color, depth);
	// zycie tafli to wedrujacy blask, nie wysokosc: ulamek piksela falowania migal na lustrze stojacej wody
	if (!water_above && (f.y - top) * cell_px < 1.0) col = mix(meniscus_color, shallow_color, 0.22 + 0.22 * sin(t * 1.3 + (c.x + f.x) * 0.9));
	return col;
}

void fragment() {
	COLOR = shade(UV, TEXTURE_PIXEL_SIZE, TIME * time_scale);
}
