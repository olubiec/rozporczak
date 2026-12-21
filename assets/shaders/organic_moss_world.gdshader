shader_type canvas_item;

// Teren kepki mchu w skali niesporczaka (docs/HABITAT_RESEARCH.md §2, §3, §7).
// Kotwica: cialo bohatera 28 px ~ 0,4 mm  ->  1 px ~ 14 um.
//   0 FreshMoss      - Korona: zachodzace na siebie, jednowarstwowe listki (35-215 px) z siatka komorek i zeberkiem
//   1 TangledThicket - Gestwina: lodyzki 9-18 px, zolknace listki odchodzace pod katem, w katach lisci woda kapilarna
//   2 RhizoidMat     - filc rudych ryzoidow (linie 1-2 px) wokol starych, brazowych lodyzek
//   3 WetPeat        - Podloze: martwe liscie, torf i ziarna kwarcu jako glazy (7-70 px) + biale strzepki grzybni
// Zasada: duze, plaskie bryly z kontrolowanym ditheringiem Bayera. Zadnego 1-pikselowego szumu ("kaszy").
// Glebokosc od krawedzi pochodzi z COLOR.r (0 = krawedz, 1 = gleboko we wnetrzu masy).

uniform float seed_offset = 0.0;
uniform int biome_mode = 1; // 0 FreshMoss, 1 TangledThicket, 2 RhizoidMat, 3 WetPeat
uniform bool by_depth = false; // swiat nieskonczony: material z wysokosci (y) i szumu, nie z uniformu
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// 1.0 = pelny wzor (masy grywalne), mniej = splaszczona sylwetka (masy w tle)
uniform float detail_strength : hint_range(0.0, 1.0) = 1.0;

varying vec2 v_world_pos;
varying float v_edge_depth;
varying float v_felt;      // COLOR.g: filc ryzoidow
varying float v_quartz;    // COLOR.b: kwarc
varying float v_soft_kind; // COLOR.a: 1.0 mech, 0.5 gestwina, 0.0 torf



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
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[x + y * 4] + 0.5) / 16.0;
}

// true w waskiej, ditherowanej strefie przejscia (tylko przy granicy tonow, nigdy w srodku plamy)
bool dither_up(float v, float threshold, float band, vec2 wp) {
	if (v >= threshold) return true;
	if (v < threshold - band) return false;
	return bayer4(wp) < (v - (threshold - band)) / band;
}

vec3 hx(float r, float g, float b) {
	return vec3(r, g, b) / 255.0;
}

// --------------------------------------------------------------------------------------
// 0 FreshMoss: zachodzace listki (dachowki), siatka komorek, zeberko
// --------------------------------------------------------------------------------------
vec3 mat_fresh_moss(vec2 wp, float seed, float k) {
	vec3 c_gap = hx(27.0, 61.0, 40.0);    // #1B3D28
	vec3 c_shade = hx(30.0, 74.0, 46.0);  // #1E4A2E
	vec3 c_mid = hx(47.0, 107.0, 58.0);   // #2F6B3A
	vec3 c_lit = hx(79.0, 154.0, 69.0);   // #4F9A45
	vec3 c_rim = hx(140.0, 203.0, 82.0);  // #8CCB52
	vec3 c_refl = hx(200.0, 236.0, 122.0);// #C8EC7A

	// kierunek lisci zmienia sie plynnie: liscie celuja w gore (y w dol na ekranie)
	float ang = -0.85 + (vnoise(wp * 0.004 + seed * 0.13) - 0.5) * 1.3;
	vec2 dir = vec2(cos(ang), sin(ang));
	vec2 nrm = vec2(-dir.y, dir.x);
	vec2 q = vec2(dot(wp, dir), dot(wp, nrm));
	vec2 cs = vec2(66.0, 23.0);
	vec2 base_cell = floor(q / cs);

	float best_row = -1e9;
	vec2 best = vec2(0.0);
	float best_h = 0.0;
	float best_len = 1.0;
	bool hit = false;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = base_cell + vec2(float(x), float(y));
			float h = hash21(c + seed);
			float stagger = mod(c.y, 2.0) * 0.5;
			vec2 center = (c + vec2(0.5 + (h - 0.5) * 0.45 + stagger, 0.5)) * cs;
			float len_scale = 0.68 + h * 0.34; // listki ~65-100 px dlugosci, zawsze w obrebie sasiednich komorek
			vec2 rel = (q - center) / (cs * vec2(len_scale, 1.25));
			// lancetowaty ksztalt: szeroki u nasady, ostry czubek (rel.x > 0 to czubek)
			float half_w = 0.5 * (1.0 - rel.x * rel.x * 1.6) * (1.0 - rel.x * 0.35);
			if (abs(rel.x) < 0.78 && abs(rel.y) < half_w && c.y > best_row) {
				best_row = c.y;
				best = vec2(rel.x, rel.y / max(half_w, 0.001));
				best_h = h;
				best_len = len_scale;
				hit = true;
			}
		}
	}
	if (!hit) return c_gap;

	// best.y: -1 gorny brzeg ... +1 dolny brzeg (gora = strona swiatla)
	vec3 col;
	if (best.y < -0.72) {
		col = c_rim;
	} else if (best.y < 0.05) {
		col = c_lit;
	} else if (best.y < 0.62) {
		col = c_mid;
	} else {
		col = c_shade; // cien rzucany przez nastepny listek
	}
	// zeberko (costa): 2 px wzdluz srodka, do 80% dlugosci
	if (abs(best.y + 0.05) < 0.16 && best.x < 0.55) {
		col = mix(col, c_rim, 0.35 * k);
	}
	// siatka komorek (stylizacja 4x9 px), widoczna tylko na oswietlonej polowie
	if (best.y < 0.05 && best.y > -0.72 && k > 0.5) {
		float fl = vnoise(vec2(q.x * 0.32, q.y * 0.55) + seed * 3.1);
		if (fl > 0.7) col = mix(col, c_mid, 0.5);
	}
	// refleks na samym czubku
	if (best.x > 0.55 && best.y < -0.4 && best_h > 0.6) col = c_refl;
	return col;
}

// --------------------------------------------------------------------------------------
// 1 TangledThicket: lodyzki + liscie odchodzace pod katem, woda w katach lisci
// --------------------------------------------------------------------------------------
vec3 mat_tangled_thicket(vec2 wp, float seed, float k) {
	vec3 c_void = hx(38.0, 50.0, 26.0);     // #26321A
	vec3 c_void_l = hx(52.0, 66.0, 32.0);   // #344220
	vec3 c_stem_d = hx(52.0, 52.0, 26.0);   // #34341A
	vec3 c_stem = hx(74.0, 74.0, 34.0);     // #4A4A22
	vec3 c_stem_l = hx(97.0, 96.0, 40.0);   // #616028
	vec3 c_leaf_d = hx(62.0, 74.0, 34.0);   // #3E4A22
	vec3 c_leaf = hx(107.0, 106.0, 42.0);   // #6B6A2A
	vec3 c_leaf_l = hx(168.0, 134.0, 46.0); // #A8862E
	vec3 c_leaf_h = hx(224.0, 184.0, 90.0); // #E0B85A
	vec3 c_water = hx(43.0, 140.0, 160.0);  // #2B8CA0
	vec3 c_water_d = hx(18.0, 62.0, 76.0);  // #123E4C

	float period = 46.0;
	float slant = 0.22 + (vnoise(vec2(wp.y * 0.004, seed)) - 0.5) * 0.3;
	float warp = (vnoise(vec2(wp.y * 0.018, seed * 0.7 + 3.0)) - 0.5) * 18.0;
	float u = wp.x + wp.y * slant + warp;
	float sid = floor(u / period);

	// lodyga: pozioma odleglosc od osi
	{
		float hs = hash21(vec2(sid, seed + 7.0));
		float c_u = (sid + 0.5 + (hs - 0.5) * 0.35) * period;
		float half_w = mix(4.5, 9.0, hash21(vec2(sid, seed + 13.0)));
		float du = u - c_u;
		if (abs(du) < half_w) {
			float t = (du + half_w) / (2.0 * half_w);
			vec3 col = t < 0.25 ? c_stem_l : (t < 0.72 ? c_stem : c_stem_d);
			// wezly lodygi co ~22 px
			if (mod(wp.y + hs * 50.0, 22.0) < 1.0 && k > 0.5) col = c_stem_d;
			return col;
		}
	}

	// liscie z lodyg sid-1, sid, sid+1
	for (int s = -1; s <= 1; s++) {
		float id = sid + float(s);
		float hs = hash21(vec2(id, seed + 7.0));
		float c_u = (id + 0.5 + (hs - 0.5) * 0.35) * period;
		float half_w = mix(4.5, 9.0, hash21(vec2(id, seed + 13.0)));
		float spacing = mix(26.0, 38.0, hash21(vec2(id, seed + 19.0)));
		float base_k = floor((wp.y + hs * 97.0) / spacing);
		for (int j = 0; j <= 3; j++) {
			float kk = base_k + float(j);
			float hl = hash21(vec2(id * 3.1 + kk, seed + 23.0));
			if (hl < 0.22) continue; // nie kazdy wezel ma widoczny lisc
			float side = mod(kk, 2.0) < 1.0 ? -1.0 : 1.0; // spiralnie: na przemian lewo/prawo
			float ay = kk * spacing - hs * 97.0;
			vec2 attach = vec2(c_u + side * half_w * 0.8, ay);
			float a = mix(0.62, 1.0, hl); // kat od pionu
			vec2 ldir = vec2(side * sin(a), -cos(a));
			vec2 lperp = vec2(-ldir.y, ldir.x) * side;
			vec2 rel = vec2(u, wp.y) - attach;
			float along = dot(rel, ldir);
			float across = dot(rel, lperp);
			float L = mix(34.0, 62.0, hash21(vec2(kk, id + seed)));
			float W = mix(4.0, 7.0, hl);
			if (along > 0.0 && along < L) {
				float t = along / L;
				// lekko wygiety (wklesly) lisc: czubek odgina sie od lodygi
				float bend = t * t * 5.0;
				float ac = across - bend;
				float w = W * sin(PI * pow(t, 0.75)) * (1.0 - t * 0.25);
				if (abs(ac) < w) {
					// kat lisciowy: woda kapilarna u nasady
					if (hl > 0.72 && along < 5.0 && ac > -w * 0.2) return along < 2.0 ? c_water : c_water_d;
					float f = ac / max(w, 0.001); // -1..1, -1 = strona gorna
					vec3 col = f < -0.55 ? c_leaf_l : (f < 0.35 ? c_leaf : c_leaf_d);
					if (abs(f + 0.05) < 0.22 && t < 0.8) col = mix(col, c_leaf_d, 0.6 * k); // zeberko
					if (f < -0.7 && t > 0.65 && hl > 0.75) col = c_leaf_h;
					return col;
				}
			}
		}
	}
	// gleboka szczelina miedzy pedami: gesta masa listkow oliwkowych, dwa tony + c_leaf_d
	float v = vnoise(wp * 0.035 + seed) * 0.65 + vnoise(wp * 0.09 + seed * 1.7) * 0.35;
	if (dither_up(v, 0.66, 0.08, wp)) return c_leaf_d;
	return dither_up(v, 0.42, 0.08, wp) ? c_void_l : c_void;
}

// --------------------------------------------------------------------------------------
// 2 RhizoidMat: filc rudych ryzoidow wokol starych lodyzek
// --------------------------------------------------------------------------------------
vec3 mat_rhizoid_mat(vec2 wp, float seed, float k) {
	vec3 c_bg = hx(28.0, 19.0, 13.0);     // #1C130D
	vec3 c_bg2 = hx(42.0, 29.0, 20.0);    // #2A1D14
	vec3 c_stem = hx(58.0, 42.0, 28.0);   // #3A2A1C
	vec3 c_stem_l = hx(74.0, 52.0, 36.0); // #4A3424
	vec3 c_rh_d = hx(138.0, 63.0, 26.0);  // #8A3F1A
	vec3 c_rh_l = hx(194.0, 106.0, 46.0); // #C26A2E
	vec3 c_hypha = hx(232.0, 240.0, 216.0); // #E8F0D8

	vec3 col = dither_up(vnoise(wp * 0.025 + seed), 0.55, 0.1, wp) ? c_bg2 : c_bg;

	// stare, brazowe lodyzki (pionowo-ukosne, 10-16 px)
	float u = wp.x + wp.y * 0.18 + (vnoise(vec2(wp.y * 0.02, seed)) - 0.5) * 14.0;
	float sid = floor(u / 70.0);
	float c_u = (sid + 0.5) * 70.0;
	float hw = mix(5.0, 8.0, hash21(vec2(sid, seed)));
	if (abs(u - c_u) < hw && hash21(vec2(sid, seed + 5.0)) > 0.3) {
		col = (u - c_u) < -hw * 0.4 ? c_stem_l : c_stem;
	}

	// ryzoidy: kilka rodzin falujacych linii 1-2 px, splatanych w filc
	for (int i = 0; i < 4; i++) {
		float fi = float(i);
		float freq = 0.035 + fi * 0.013;
		float y_line = sin(wp.x * freq + fi * 1.7 + vnoise(wp * 0.02 + fi + seed) * 5.0) * (5.0 + fi * 2.0);
		float spacing = 13.0 + fi * 5.0;
		float d = abs(mod(wp.y + y_line + fi * 5.0 + wp.x * (0.25 - fi * 0.15), spacing) - spacing * 0.5);
		float width = (i == 0) ? 1.0 : 0.55;
		if (d < width) {
			float gate = vnoise(wp * 0.04 + fi * 9.0 + seed);
			if (gate > 0.35) {
				col = (gate > 0.7 && k > 0.5) ? c_rh_l : c_rh_d;
			}
		}
	}

	// rzadkie biale strzepki grzybni: dlugie, proste nitki 1 px
	float hy = abs(mod(wp.x * 0.62 + wp.y + vnoise(wp * 0.008 + seed) * 50.0, 83.0) - 41.5);
	if (hy < 0.5 && vnoise(wp * 0.02 + seed + 40.0) > 0.62) {
		col = mix(col, c_hypha, 0.55 * k);
	}
	return col;
}

// --------------------------------------------------------------------------------------
// 3 WetPeat: torf, martwe liscie, ziarna kwarcu jako glazy
// --------------------------------------------------------------------------------------
// zwraca: x = 1 jesli piksel nalezy do ziarna, y = numer fasety (0..1), z = odleglosc wzgledna od srodka
vec3 quartz_grain(vec2 wp, float cell, float seed, float prob, float rmin, float rmax) {
	vec2 g = wp / cell;
	vec2 ip = floor(g);
	vec3 res = vec3(0.0);
	float best = 1e9;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = ip + vec2(float(i), float(j));
			float h = hash21(c + seed);
			if (h > prob) continue;
			vec2 o = hash22(c + seed * 1.3) * 0.5 + 0.25;
			vec2 center = (c + o) * cell;
			float R = mix(rmin, rmax, hash21(c + seed + 3.0)) * cell;
			float rot = hash21(c + seed + 7.0) * 6.2831;
			float h1 = hash21(c + seed + 5.0) * 6.2831;
			float h2 = hash21(c + seed + 8.0) * 6.2831;
			vec2 r = wp - center;
			float a = atan(r.y, r.x);
			// nieregularna, obla bryla: promien falowany kilkoma harmonicznymi
			float rr = 1.0 + 0.2 * sin(a * 2.0 + h1) + 0.14 * sin(a * 3.0 + h2) + 0.07 * sin(a * 5.0 + rot);
			float dist = length(r) / (R * rr);
			if (dist < 1.0 && dist < best) {
				best = dist;
				float lit = dot(vec2(cos(a), sin(a)), normalize(vec2(-0.6, -0.8)));
				res = vec3(1.0, lit * 0.5 + 0.5, dist);
			}
		}
	}
	return res;
}

vec3 mat_wet_peat(vec2 wp, float seed, float k) {
	vec3 c_p0 = hx(24.0, 18.0, 14.0);     // #18120E
	vec3 c_p1 = hx(46.0, 36.0, 28.0);     // #2E241C
	vec3 c_p2 = hx(74.0, 52.0, 36.0);     // #4A3424
	vec3 c_p3 = hx(107.0, 74.0, 46.0);    // #6B4A2E
	vec3 c_q_d = hx(78.0, 90.0, 85.0);    // #4E5A55
	vec3 c_q = hx(126.0, 140.0, 134.0);   // #7E8C86
	vec3 c_q_l = hx(185.0, 196.0, 180.0); // #B9C4B4
	vec3 c_q_e = hx(234.0, 242.0, 222.0); // #EAF2DE
	vec3 c_hypha = hx(232.0, 240.0, 216.0);

	// torf: duze, plaskie plamy
	float v = vnoise(wp * 0.022 + seed) * 0.7 + vnoise(wp * 0.008 - seed) * 0.3;
	vec3 col = dither_up(v, 0.56, 0.06, wp) ? c_p1 : c_p0;

	// martwe liscie lezace plasko (soczewki ~40-90 x 8-14 px), pomarszczone
	vec2 lq = vec2(wp.x + wp.y * 0.12, wp.y);
	vec2 lc = vec2(84.0, 22.0);
	vec2 li = floor(lq / lc);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = li + vec2(float(i), float(j));
			float h = hash21(c + seed + 11.0);
			if (h > 0.55) continue;
			vec2 center = (c + vec2(0.5 + mod(c.y, 2.0) * 0.3, 0.5)) * lc;
			vec2 rel = (lq - center) / vec2(lc.x * mix(0.45, 0.6, h), lc.y * 0.42);
			float hw = 1.0 - rel.x * rel.x;
			if (hw > 0.0 && abs(rel.y) < hw) {
				float f = rel.y / hw;
				col = f < -0.5 ? c_p3 : c_p2;
				// zmarszczki: ukosne bruzdy co 7 px
				if (vnoise(vec2(lq.x * 0.3 - rel.y * 3.0, lq.y * 0.8) + seed) > 0.72 && k > 0.5) col = c_p1;
			}
		}
	}

	// tylko drobne ziarenka (6-12 px) jako faktura. Duze ziarna to prawdziwy kwarc (material, v_quartz),
	// wiec w miekkim torfie nie rysujemy niczego, co udaje niezniszczalny kamien.
	vec3 g = quartz_grain(wp + 17.0, 15.0, seed + 31.0, 0.07, 0.15, 0.3);
	if (g.x > 0.5) {
		float lit = g.y;
		vec3 qc = lit > 0.78 ? c_q_l : (lit > 0.4 ? c_q : c_q_d);
		// czesc ziaren to cieplejszy skaleń zamiast chlodnego kwarcu
		float kind = hash21(floor(wp / 48.0) + seed + 9.0);
		if (kind > 0.66) qc *= vec3(1.12, 1.0, 0.86);
		// polprzezroczysty srodek: widac przez niego torf
		if (g.z < 0.42) qc = mix(qc, col, 0.35);
		// krawedz: jasna tylko po stronie swiatla, ciemna po stronie cienia
		if (g.z > 0.86) qc = lit > 0.6 ? c_q_e : c_p0;
		col = qc;
	}

	// strzepki grzybni: rzadkie, jasne nitki
	float hy = abs(mod(wp.x + wp.y * 0.45 + vnoise(wp * 0.01 + seed) * 60.0, 97.0) - 48.5);
	if (hy < 0.5 && vnoise(wp * 0.015 + seed + 70.0) > 0.66) {
		col = mix(col, c_hypha, 0.5 * k);
	}
	return col;
}

// Strefy swiata (swiatlo/klimat): Korona <235, Gestwina do ~485, Podloze nizej. Granice poszarpane.
// Ten sam wzor jest w WorldGen.biome_at (GDScript). Filc ryzoidow i kwarc to materialy (v_felt/v_quartz), nie strefy.
int world_biome(vec2 wp, float seed) {
	float w = wp.y + 30.0 * sin(wp.x * 0.0113 + 1.7) + 16.0 * sin(wp.x * 0.0371 + 0.4) + 12.0 * sin(wp.x * 0.0097 + wp.y * 0.021);
	if (w < 235.0) return 0;
	if (w < 485.0) return 1;
	return 3;
}

// Kwarc: niezniszczalne ziarna. Jasne, szkliste fasety z ciemnymi szczelinami — od razu widac "tego nie skopiesz".
vec3 mat_quartz_rock(vec2 wp, float seed, float k) {
	vec3 g = quartz_grain(wp, 15.0, seed + 19.0, 1.0, 0.5, 0.72);
	vec3 crack = hx(58.0, 50.0, 40.0);
	vec3 dark = hx(122.0, 110.0, 88.0);
	vec3 mid = hx(176.0, 164.0, 130.0);
	vec3 lit = hx(220.0, 212.0, 180.0);
	if (g.x < 0.5) return crack;
	vec3 col = g.y > 0.62 ? lit : (g.y > 0.36 ? mid : dark);
	if (g.z > 0.86) col = mix(col, crack, 0.5);
	if (hash21(floor(wp * 0.5) + seed) > 0.985 * (2.0 - k)) col = hx(236.0, 240.0, 232.0);
	return col;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	v_edge_depth = COLOR.r;
	v_felt = COLOR.g;
	v_quartz = COLOR.b;
	v_soft_kind = COLOR.a;
}

void fragment() {
	vec2 wp = floor(v_world_pos); // kwantyzacja 1 px w przestrzeni swiata
	float seed = mod(seed_offset, 97.0);
	float k = detail_strength;

	vec3 col;
	vec3 deep;
	// organiczna deformacja przestrzeni: zadna siatka ani linia nie zostaje prosta
	vec2 ww = wp + vec2(vnoise(wp * 0.011 + seed) - 0.5, vnoise(wp * 0.011 + seed + 31.0) - 0.5) * 46.0
		+ vec2(vnoise(wp * 0.043 + seed + 5.0) - 0.5, vnoise(wp * 0.043 + seed + 61.0) - 0.5) * 9.0;
	int bm = by_depth ? world_biome(wp, seed) : biome_mode;
	// granica materialu poszarpana szumem, zeby nie szla po trojkatach siatki
	float mj = (vnoise(wp * 0.21 + seed + 13.0) - 0.5) * 0.5;
	if (by_depth && v_quartz + mj > 0.5) {
		bm = 4;
	} else if (by_depth && v_felt + mj > 0.5) {
		bm = 2;
	} else if (by_depth) {
		float sk = v_soft_kind + mj * 0.6;
		if (sk > 0.75) {
			bm = 0;
		} else if (sk > 0.25) {
			bm = 1;
		} else {
			bm = 3;
		}
	}
	if (bm == 4) {
		col = mat_quartz_rock(ww * 0.6 + wp * 0.4, seed, k);
		deep = hx(96.0, 86.0, 68.0);
	} else if (bm == 0) {
		col = mat_fresh_moss(ww, seed, k);
		deep = hx(24.0, 52.0, 32.0);
	} else if (bm == 1) {
		col = mat_tangled_thicket(ww, seed, k);
		deep = hx(34.0, 44.0, 24.0);
	} else if (bm == 2) {
		col = mat_rhizoid_mat(ww, seed, k);
		deep = hx(36.0, 24.0, 17.0);
	} else {
		col = mat_wet_peat(ww, seed, k);
		deep = hx(30.0, 23.0, 18.0);
	}

	// glebokosc: 3 stopnie zgaszenia kontrastu, przejscia ditherowane (nie szum)
	float d = clamp(v_edge_depth + (vnoise(wp * 0.07 + seed) - 0.5) * 0.18, 0.0, 1.0);
	float keep = 1.0;
	if (dither_up(d, 0.86, 0.1, wp)) {
		keep = 0.56;
	} else if (dither_up(d, 0.5, 0.1, wp)) {
		keep = 0.74;
	} else if (dither_up(d, 0.24, 0.08, wp)) {
		keep = 0.88;
	}
	col = mix(deep, col, keep);

	COLOR = vec4(col * tint_color.rgb, tint_color.a);
}
