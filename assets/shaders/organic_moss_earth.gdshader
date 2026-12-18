shader_type canvas_item;

// Organiczna masa mchu w skali 0.5 mm: komorki (Voronoi) + wlokna (domain warp) + ziarno z ditheringiem Bayer 4x4.
// Wyjscie to zawsze twarda paleta 6 kolorow (zadnych gradientow). Glebokosc od krawedzi tunelu pochodzi z COLOR.r
// (0 = krawedz tunelu, 1 = gleboko we wnetrzu poduszki).

uniform float seed_offset = 0.0;
uniform int biome_mode = 1; // 0 FreshMoss, 1 TangledThicket, 2 RhizoidMat, 3 WetPeat
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

varying vec2 v_world_pos;
varying float v_edge_depth;

float hash12(vec2 p) {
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
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// x = dystans do najblizszego punktu, y = do drugiego, z = losowe id komorki
vec3 voronoi(vec2 p, float seed) {
	vec2 ip = floor(p);
	vec2 fp = fract(p);
	float f1 = 8.0;
	float f2 = 8.0;
	float cid = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(ip + g + vec2(seed, seed * 1.7));
			vec2 d = g + o - fp;
			float dist = dot(d, d);
			if (dist < f1) {
				f2 = f1;
				f1 = dist;
				cid = hash12(ip + g + vec2(seed * 0.37, 11.0));
			} else if (dist < f2) {
				f2 = dist;
			}
		}
	}
	return vec3(sqrt(f1), sqrt(f2), cid);
}

float bayer4(vec2 p) {
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	return (m[x + y * 4] + 0.5) / 16.0;
}

vec3 hx(float r, float g, float b) {
	return vec3(r, g, b) / 255.0;
}

vec3 palette(int biome, int idx) {
	vec3 c[6];
	if (biome == 0) {
		// FreshMoss: jasne, mokre poduszki
		c[0] = hx(14.0, 26.0, 18.0);
		c[1] = hx(30.0, 48.0, 28.0);
		c[2] = hx(46.0, 71.0, 40.0);
		c[3] = hx(74.0, 107.0, 52.0);
		c[4] = hx(109.0, 145.0, 66.0);
		c[5] = hx(140.0, 172.0, 86.0);
	} else if (biome == 1) {
		// TangledThicket: gesta plątanina lodyg
		c[0] = hx(14.0, 26.0, 18.0);
		c[1] = hx(28.0, 24.0, 18.0);
		c[2] = hx(36.0, 58.0, 32.0);
		c[3] = hx(46.0, 71.0, 40.0);
		c[4] = hx(74.0, 107.0, 52.0);
		c[5] = hx(109.0, 145.0, 66.0);
	} else if (biome == 2) {
		// RhizoidMat: ryzoidy, gnijace wlokna, mineral
		c[0] = hx(14.0, 26.0, 18.0);
		c[1] = hx(28.0, 24.0, 18.0);
		c[2] = hx(46.0, 36.0, 24.0);
		c[3] = hx(46.0, 71.0, 40.0);
		c[4] = hx(74.0, 58.0, 40.0);
		c[5] = hx(82.0, 75.0, 62.0);
	} else {
		// WetPeat: mokry torf, ciemny i chlodny
		c[0] = hx(9.0, 18.0, 14.0);
		c[1] = hx(14.0, 26.0, 18.0);
		c[2] = hx(28.0, 24.0, 18.0);
		c[3] = hx(35.0, 44.0, 36.0);
		c[4] = hx(46.0, 71.0, 40.0);
		c[5] = hx(58.0, 80.0, 70.0);
	}
	return c[clamp(idx, 0, 5)];
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	v_edge_depth = COLOR.r;
}

void fragment() {
	vec2 wp = floor(v_world_pos); // kwantyzacja 1 px w przestrzeni swiata
	float seed = seed_offset;

	// --- Warstwa 3: ziarno ---
	float grain = hash12(wp + vec2(seed * 3.1, seed * 1.3));

	// --- Warstwa 2: wlokna rozciagniete wzdluz kierunku z ziarna ---
	float ang = hash12(vec2(seed, 5.0)) * 3.14159;
	if (biome_mode == 0) {
		ang = 1.45 + (hash12(vec2(seed, 9.0)) - 0.5) * 0.9; // niemal pionowe lodygi
	}
	vec2 dir = vec2(cos(ang), sin(ang));
	vec2 q = vec2(dot(wp, dir), dot(wp, vec2(-dir.y, dir.x)));
	vec2 warp = vec2(vnoise(wp * 0.045 + seed), vnoise(wp * 0.045 - seed + 31.7)) - 0.5;
	vec2 qw = q + warp * 26.0;
	float stretch_f = (biome_mode == 2) ? 0.035 : ((biome_mode == 1) ? 0.06 : 0.08);
	float across_f = (biome_mode == 2) ? 0.55 : 0.42;
	float fib_a = vnoise(vec2(qw.x * stretch_f, qw.y * across_f) + seed * 0.7);
	float fib_b = vnoise(vec2(qw.x * stretch_f * 2.3, qw.y * across_f * 2.1) + 19.0);
	float fib = fib_a * 0.62 + fib_b * 0.38;

	// --- Warstwa 1: komorki Voronoi ---
	float cell_px = (biome_mode == 0) ? 5.5 : ((biome_mode == 1) ? 7.0 : ((biome_mode == 2) ? 8.5 : 7.5));
	vec2 vp = wp / cell_px;
	if (biome_mode == 2) {
		vp = vec2(q.x / 15.0, q.y / 5.0); // wydluzone komorki ryzoidow
	}
	vec3 vor = voronoi(vp, seed);
	float membrane = vor.y - vor.x;

	// Bazowa jasnosc
	float s = vor.z * 0.46 + fib * 0.54;
	s += (grain - 0.5) * 0.14;
	if (membrane < 0.11) {
		s -= 0.30; // twarde scianki komorek
	} else if (vor.x < 0.16) {
		s += 0.10; // jadro komorki
	}
	if (fib > 0.64) {
		s += 0.24; // jasne lodygi
	} else if (fib > 0.57) {
		s -= 0.18; // cien przy lodydze
	}
	if (biome_mode == 0) {
		s += 0.10;
	} else if (biome_mode == 2) {
		s -= 0.04;
	} else if (biome_mode == 3) {
		s -= 0.16;
	}

	// Glebokosc krawedzi (poszarpane granice pasm)
	float jitter = (vnoise(wp * 0.35 + seed) - 0.5) * 0.30;
	float d = clamp(v_edge_depth + jitter, 0.0, 1.0);
	float lift;
	if (d < 0.2) {
		lift = 0.16;
	} else if (d < 0.45) {
		lift = 0.05;
	} else if (d < 0.65) {
		lift = -0.09;
	} else {
		lift = -0.45; // gleboko: bardzo ciemno, ale nadal z szumem
	}
	s += lift;

	// Dithering Bayer 4x4 -> twarde schodki palety
	float sd = s + (bayer4(wp) - 0.5) * 0.24;
	int idx = int(clamp(floor(sd * 6.0), 0.0, 5.0));
	vec3 col = palette(biome_mode, idx);

	// Rzadkie ziarna mineralu / detrytusu
	float speck = hash12(wp * 1.13 + vec2(seed, 2.0));
	if (speck > 0.985 && d < 0.8) {
		col = hx(82.0, 75.0, 62.0);
	} else if (speck < 0.012) {
		col = hx(14.0, 26.0, 18.0);
	}

	// Chlodne, 1-px blyski wody przy krawedziach
	if (d < 0.3 && hash12(wp * 1.37 + vec2(seed * 2.0, 7.0)) > 0.992) {
		col = hx(159.0, 216.0, 220.0);
	}

	COLOR = vec4(col * tint_color.rgb, tint_color.a);
}
