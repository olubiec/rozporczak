shader_type canvas_item;

// Teren kepki: splot zywych pasm widzianych pod mikroskopem (docs/ART_BIBLE.md §6).
// Zadnych listkow, trawy ani kamieni w ludzkiej skali: kazde pasmo to przekroj tkanki.
//   obrys -> blona (swieci od gory, gasnie od spodu) -> kora -> komorki -> ciemny rdzen
// Tkanki: 0 chloroplasty, 1 spirale z porami, 2 pecherzyki, 3 wlokna, 4 siateczka, 5 grudki humusu.
// COLOR.r = odleglosc od krawedzi / DEPTH_PX (TerrainChunk), g = filc, b = kwarc, a = rodzaj miekkiego.

uniform float seed_offset = 0.0;
// 1 = teren gry, 0 = nitki w tle (przygaszone, bez blony)
// 0 = mokro, 1 = susza; mech schnie platami, od gory i od krawedzi
uniform float dryness : hint_range(0.0, 1.0) = 0.0;
// Wielka Susza: pekniecia w gornej warstwie; bloom = zielenienie po ulewie
uniform float crack : hint_range(0.0, 1.0) = 0.0;
uniform float bloom : hint_range(0.0, 1.0) = 0.0;
uniform float detail_strength : hint_range(0.0, 1.0) = 1.0;

const float DEPTH_PX = 17.0;

varying vec2 v_world_pos;
varying vec4 v_data;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.x, p.y, p.x) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.x, p.y, p.x) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float bayer4(vec2 p) {
	// tablica w shaderze liczy sie od nowa dla kazdego piksela; ten sam wzor 4x4 z dzialan jest duzo tanszy
	vec2 a = mod(floor(p), 2.0);
	vec2 b = mod(floor(p * 0.5), 2.0);
	return (4.0 * (2.0 * abs(a.x - a.y) + a.y) + 2.0 * abs(b.x - b.y) + b.y + 0.5) / 16.0;
}

// komorki: x = odleglosc do srodka, y = odleglosc do sciany, z = los komorki; rel = wektor od srodka (px)
vec3 cells(vec2 p, vec2 size, float seed, out vec2 rel) {
	vec2 g = p / size;
	vec2 ip = floor(g);
	float f1 = 1e9;
	float f2 = 1e9;
	float id = 0.0;
	rel = vec2(0.0);
	float m = min(size.x, size.y);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = ip + vec2(float(i), float(j));
			vec2 o = 0.15 + 0.7 * hash22(c + seed);
			vec2 r = (g - c - o) * size;
			float d = length(r * vec2(m) / size);
			if (d < f1) {
				f2 = f1;
				f1 = d;
				id = hash21(c + seed * 1.7 + 3.0);
				rel = r;
			} else if (d < f2) {
				f2 = d;
			}
		}
	}
	return vec3(f1, (f2 - f1) * 0.5, id);
}

// --- tkanki: zwracaja ton 0..1 ---------------------------------------------------------

// zywe komorki: jasne sciany, a przy nich koraliki chloroplastow
float tissue_chloro(vec2 p, float s) {
	vec2 r;
	vec3 c = cells(p, vec2(15.0, 10.0), s, r);
	if (c.y < 0.75) return 0.62;
	vec2 r2;
	vec3 b = cells(p, vec2(3.6), s + 9.0, r2);
	if (c.y < 3.4 && b.x < 1.35 && b.z > 0.3) return b.z > 0.72 ? 0.97 : 0.8;
	return c.z > 0.5 ? 0.3 : 0.18;
}

// puste komorki wodne: dlugie rurki ze spiralnym wzmocnieniem i okraglymi porami
float tissue_spiral(vec2 p, float s) {
	float a = 0.5 + (vnoise(p * 0.006 + s) - 0.5) * 0.6;
	vec2 q = vec2(p.x + p.y * a, p.y - p.x * 0.35);
	q.y += sin(q.x * 0.045 + s) * 6.0;
	float row = floor(q.y / 11.0);
	float fy = fract(q.y / 11.0);
	float h = hash21(vec2(row, s));
	float len = mix(34.0, 58.0, h);
	float fx = fract(q.x / len + h * 7.0) * len;
	float bulge = 0.12 + 0.13 * abs(fx / len - 0.5) * 2.0;
	if (fy < bulge || fy > 1.0 - bulge * 0.5) return fy < bulge * 0.6 ? 0.2 : 0.42;
	vec2 pc = vec2(mod(fx, 17.0) - 8.5, (fy - 0.55) * 11.0);
	float pd = length(pc);
	if (pd < 1.7) return 0.04;
	if (pd < 2.8) return 0.95;
	float bar = mod(fx + sin(fy * 3.14) * 3.0, 5.6);
	if (bar < 1.1) return 0.78;
	return 0.5 + (fy < 0.4 ? 0.1 : 0.0);
}

// pecherzyki roznej wielkosci, kazdy z sierpem swiatla
float tissue_vesicle(vec2 p, float s) {
	vec2 r;
	vec3 c = cells(p, vec2(13.0, 12.0), s, r);
	float rad = mix(3.6, 6.4, c.z);
	float d = length(r);
	if (d > rad || c.y < 0.6) {
		vec2 r2;
		vec3 b = cells(p, vec2(5.0), s + 4.0, r2);
		return b.x < 1.5 ? 0.4 : 0.1;
	}
	if (d > rad - 1.1) return dot(r, vec2(-0.5, -0.85)) > 0.0 ? 0.88 : 0.45;
	if (length(r - vec2(-rad * 0.35, -rad * 0.4)) < 1.2) return 1.0;
	return length(r + vec2(0.0, 1.2)) < rad * 0.45 ? 0.36 : 0.56;
}

// skrecone wlokna (bez poprzecznych przegrod: wygladaly jak cegly)
float tissue_fiber(vec2 p, float s) {
	float w = (vnoise(p * 0.018 + s) - 0.5) * 34.0 + (vnoise(p * 0.05 + s + 7.0) - 0.5) * 9.0;
	float u = p.y * 0.8 + p.x * 0.42 + w;
	float strand = floor(u / 5.0);
	float f = fract(u / 5.0);
	float h = hash21(vec2(strand, s));
	// druga rodzina przeplata sie z pierwsza
	float u2 = p.y * 0.7 - p.x * 0.6 - w * 0.7;
	float f2 = fract(u2 / 9.0);
	float h2 = hash21(vec2(floor(u2 / 9.0), s + 5.0));
	if (h2 > 0.55 && f2 < 0.34 && vnoise(p * 0.03 + s + 20.0) > 0.42) return f2 < 0.12 ? 0.92 : (f2 < 0.23 ? 0.66 : 0.12);
	if (f < 0.2) return 0.06;
	return f < 0.45 ? 0.45 + 0.35 * h : 0.22 + 0.2 * h;
}

// siateczka: cienkie jasne beleczki, ciemne okienka
float tissue_reticulum(vec2 p, float s) {
	vec2 r;
	vec3 c = cells(p, vec2(11.0, 9.0), s, r);
	if (c.y < 0.7) return 0.8;
	if (c.y < 1.5) return 0.48;
	if (c.z > 0.78 && c.x < 1.7) return 0.98;
	return c.z > 0.4 ? 0.2 : 0.1;
}

// humus: zlepione grudki roznej wielkosci, w szparach blade strzepki
float tissue_humus(vec2 p, float s) {
	vec2 r;
	vec3 c = cells(p, vec2(17.0, 11.0), s, r);
	if (c.y < 0.9) {
		return vnoise(p * 0.05 + s + 3.0) > 0.62 ? 0.95 : 0.05;
	}
	vec2 r2;
	vec3 b = cells(p, vec2(6.0, 5.0), s + 11.0, r2);
	float t = c.z * 0.25 + (r.y < -1.0 ? 0.36 : 0.2);
	if (b.y < 0.55) t -= 0.12;
	if (b.z > 0.9) t += 0.28;
	return t;
}

float tissue(int kind, vec2 p, float s) {
	if (kind == 0) return tissue_chloro(p, s);
	if (kind == 1) return tissue_spiral(p, s);
	if (kind == 2) return tissue_vesicle(p, s);
	if (kind == 3) return tissue_fiber(p, s);
	if (kind == 4) return tissue_reticulum(p, s);
	return tissue_humus(p, s);
}

vec3 hx(int c) {
	return vec3(float((c >> 16) & 255), float((c >> 8) & 255), float(c & 255)) / 255.0;
}

// 5 tonow na rodzaj tkanki; dither tylko na granicy tonow
vec3 ramp(int pal, float t, vec2 wp) {
	int c[45] = int[45](
		0x0b2622, 0x17503f, 0x2b8a55, 0x6cc455, 0xd2f07a,  // 0 Korona: chlorofil
		0x0d2a30, 0x1b5458, 0x3a8d84, 0x86cfa6, 0xe0fdd0,  // 1 Korona: szklista mieta
		0x1a1028, 0x42204f, 0x7a3a72, 0xb8688f, 0xf2c0c8,  // 2 Gestwina: sliwka
		0x171c1a, 0x35442c, 0x657a3c, 0xa3b45c, 0xe4ecaa,  // 3 Gestwina: oliwka
		0x0f1122, 0x252848, 0x474a74, 0x7e7dab, 0xcac8ea,  // 4 Podloze: indygo
		0x140e16, 0x35242f, 0x614349, 0x966f68, 0xdcb9a4,  // 5 Podloze: humus
		0x1a0b08, 0x45190f, 0x82351a, 0xc0582a, 0xeb9a58,  // 6 filc ryzoidow: rdza = twarde
		0x1c2c40, 0x40607c, 0x6f96ac, 0xb4d3de, 0xf2fbff,  // 7 kwarc
		0x231a1a, 0x54422f, 0x8f744a, 0xc6a96c, 0xf0dfa8); // 8 wyschniety mech: sloma
	float x = clamp(t, 0.0, 1.0) * 4.0;
	float f = fract(x);
	int i = int(floor(x)) + ((f > 0.5 + (bayer4(wp) - 0.5) * 0.22) ? 1 : 0);
	return hx(c[pal * 5 + min(i, 4)]);
}

// kwarc: ostre, przejrzyste fasety z rownoleglymi muszlowymi peknieciami
float mineral(vec2 p, float s) {
	vec2 r;
	vec3 c = cells(p, vec2(30.0, 25.0), s, r);
	if (c.y < 0.7) return 0.98;
	float a = c.z * 6.28;
	float plane = dot(r, vec2(cos(a), sin(a)));
	float t = plane > 0.0 ? 0.62 : 0.4;
	t += (hash21(vec2(c.z, 2.0)) - 0.5) * 0.24;
	if (mod(length(r - vec2(9.0, 7.0)), 7.0) < 0.9 && plane > 1.0) t -= 0.18;
	if (abs(plane) < 0.6) t = 0.9;
	return t;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	v_data = COLOR;
}

void fragment() {
	vec2 wp = floor(v_world_pos);
	float seed = mod(seed_offset, 97.0);
	float d = v_data.r * DEPTH_PX;
	// kierunek na zewnatrz pasma (do swiatla blony), z gestosci; +y = w dol ekranu
	vec2 wx = dFdx(v_world_pos);
	vec2 wy = dFdy(v_world_pos);
	vec2 g = vec2(dFdx(v_data.r) * sign(wx.x), dFdy(v_data.r) * sign(wy.y));
	float up = length(g) > 0.0001 ? g.y / length(g) : 0.0; // 1 = brzeg gorny, -1 = spod

	// granice tkanek i materialow falują, nie ida po trojkatach siatki
	vec2 ww = wp + (vec2(vnoise(wp * 0.03 + seed), vnoise(wp * 0.03 + seed + 31.0)) - 0.5) * 16.0;
	float mj = (vnoise(wp * 0.17 + seed + 13.0) - 0.5) * 0.5;
	vec2 rr;
	vec3 reg = cells(ww + (vec2(vnoise(wp * 0.012 + seed + 5.0), vnoise(wp * 0.012 + seed + 9.0)) - 0.5) * 70.0, vec2(92.0, 70.0), seed + 51.0, rr);
	float pick = reg.z;

	bool quartz = v_data.b + mj > 0.5;
	bool felt = !quartz && v_data.g + mj > 0.5;
	// strefa 1 = Korona, 0.5 = Gestwina, 0 = Podloze; plynnie, na szerokim pasie (WorldGen.biome_at)
	float zy = wp.y + 30.0 * sin(wp.x * 0.0113 + 1.7) + 16.0 * sin(wp.x * 0.0371 + 0.4) + 12.0 * sin(wp.x * 0.0097 + wp.y * 0.021);
	zy += (vnoise(wp * 0.021 + seed + 3.0) - 0.5) * 70.0;
	float zone = 1.0 - 0.5 * smoothstep(175.0, 295.0, zy) - 0.5 * smoothstep(425.0, 545.0, zy);
	// material przyniesiony z innej strefy zachowuje swoj kolor
	if (abs(v_data.a - zone) > 0.55) zone = v_data.a;
	int kind = -1;
	float cut = 1.0; // odleglosc od progu strefy: tkanki wygasaja zamiast urywac sie linia
	if (felt) {
		kind = 3;
	} else if (!quartz) {
		float zk = zone + (pick - 0.5) * 0.3;
		cut = min(abs(zk - 0.75), abs(zk - 0.25));
		if (zk > 0.75) kind = pick < 0.42 ? 0 : (pick < 0.72 ? 1 : 2);
		else if (zk > 0.25) kind = pick < 0.34 ? 1 : (pick < 0.6 ? 4 : (pick < 0.82 ? 2 : 3));
		else kind = pick < 0.45 ? 5 : (pick < 0.75 ? 4 : 2);
	}

	float t;
	if (kind < 0) {
		t = mineral(wp, seed);
	} else {
		t = tissue(kind, ww, seed + floor(pick * 50.0));
		// tkanki przechodza jedna w druga przez przygaszony pas, bez czarnej linii
		if (!felt) t = mix(0.3, t, smoothstep(0.0, 5.0, reg.y) * smoothstep(0.0, 0.05, cut));
	}

	// bryla: od gory swiatlo wchodzi w tkanke, od spodu cien; rdzen gasnie
	float body = 1.0 - smoothstep(4.0, 16.0, d) * 0.42;
	float side = up * (1.0 - smoothstep(2.0, 9.0, d));
	t = t * body * 0.86 + side * 0.17;

	// blona: jasna na wierzchu (tedy sie chodzi), przygaszona po bokach, ciemna od spodu
	float e = d + (hash21(floor(wp * 0.34) + seed) - 0.5) * 0.7;
	if (e < 1.0) {
		t = up > 0.35 ? 1.0 : (up > -0.3 ? 0.55 : 0.3);
	} else if (e < 2.3) {
		t = up > 0.35 ? 0.8 : (up > -0.3 ? 0.4 : 0.16);
	} else if (e < 3.4) {
		t = up > 0.35 ? 0.3 : 0.1; // ciemna linia pod blona odcina ja od komorek
	}

	vec3 col;
	if (quartz) {
		col = ramp(7, t, wp);
	} else if (felt) {
		col = ramp(6, t, wp);
	} else {
		// barwa: platy obu odmian strefy i sasiednie strefy mieszaja sie plynnie w kilku stopniach
		float dth = (bayer4(wp) - 0.5) * 0.12;
		float hue = vnoise(wp * 0.011 + seed) * 0.7 + vnoise(wp * 0.043 + seed + 17.0) * 0.3;
		hue = floor(smoothstep(0.38, 0.66, hue) * 6.0 + 0.5 + dth * 3.0) / 6.0;
		float pn = vnoise(wp * 0.055 + seed + 23.0);
		bool upper = zone > 0.5;
		float f = upper ? (zone - 0.5) * 2.0 : zone * 2.0;
		f = floor(smoothstep(pn * 0.6, pn * 0.6 + 0.4, f) * 6.0 + 0.5 + dth * 3.0) / 6.0;
		vec3 mid = mix(ramp(2, t, wp), ramp(3, t, wp), hue);
		vec3 other = upper ? mix(ramp(0, t, wp), ramp(1, t, wp), hue) : mix(ramp(4, t, wp), ramp(5, t, wp), hue);
		col = upper ? mix(mid, other, f) : mix(other, mid, f);
		// wysychanie: platami, najpierw gora kepki i brzegi pasm; glebia zostaje wilgotna
		if (dryness > 0.001) {
			float hold = wp.y / 760.0 * 0.75 + vnoise(wp * 0.018 + seed + 41.0) * 0.4 + min(d, 12.0) * 0.015;
			float dry = smoothstep(0.0, 0.7, dryness * 1.35 - hold);
			dry = floor(dry * 6.0 + 0.5 + dth * 3.0) / 6.0;
			col = mix(col, ramp(8, t, wp), dry * 0.7);
		}
	}
	if (crack > 0.001 && !quartz && !felt && d < 11.0) {
		// siatka pekniec: granica dwoch najblizszych punktow komorek 9 px
		vec2 cp = wp / 9.0;
		vec2 ci = floor(cp);
		float d1 = 9.0;
		float d2 = 9.0;
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec2 g = ci + vec2(float(x), float(y));
				float dd = distance(cp, g + hash22(g));
				if (dd < d1) { d2 = d1; d1 = dd; } else if (dd < d2) { d2 = dd; }
			}
		}
		col = mix(col, vec3(0.62, 0.45, 0.24), crack * 0.25);
		if (d2 - d1 < 0.22 && hash21(ci + seed) < crack) col *= 0.25;
	}
	if (bloom > 0.001 && !quartz) col = mix(col, col * vec3(0.8, 1.35, 0.85) + vec3(0.0, 0.05, 0.02), bloom);
	if (detail_strength < 0.5) col = mix(col * 0.55, vec3(0.09, 0.2, 0.2), 0.62);
	COLOR = vec4(col, 1.0);
}
