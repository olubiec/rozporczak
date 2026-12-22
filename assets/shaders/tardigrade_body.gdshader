shader_type canvas_item;

// Niesporczak 2.0: cialo rysowane co klatke w pelnych pikselach z osi ciala i 8 nog (TardigradeBody.gd).
// Kazdy piksel liczy, gdzie lezy na ciele: u = 0 ogon .. 1 pysk, v = -1 brzuch .. 1 grzbiet.
// Kolory tylko z palety bursztynowej, wiec nic nie jest obracane ani rozmywane przez karte graficzna.

const int N = 13;
const float SIZE = 64.0;
const vec3 INK = vec3(0.259, 0.118, 0.071);   // #421E12 kontur
const vec3 T1 = vec3(0.431, 0.200, 0.090);    // #6E3317
const vec3 T2 = vec3(0.651, 0.306, 0.133);    // #A64E22
const vec3 T3 = vec3(0.769, 0.427, 0.161);    // #C46D29
const vec3 T4 = vec3(0.871, 0.545, 0.208);    // #DE8B35
const vec3 T5 = vec3(0.961, 0.745, 0.384);    // #F5BE62
const vec3 T6 = vec3(1.000, 0.941, 0.761);    // #FFF0C2

uniform vec2 spine[13];
uniform vec4 legs[8];          // biodro.xy, stopa.xy; 0-3 dalsze, 4-7 blizsze (tyl -> przod)
uniform vec4 leg_dir[8];       // kierunek pazurow.xy, grubosc, 0
uniform float side = 1.0;      // +1: grzbiet po lewej stronie kierunku ogon -> pysk (ekran, y w dol)
uniform float puff = 1.0;      // grubosc ciala
uniform float tun = 0.0;       // 0 cialo, 1 beczulka
uniform float dry = 0.0;       // 0 zdrowy, 1 odwodniony
uniform float stylet = 0.0;    // wysuniecie igielek w px
uniform float eye = 0.8;
uniform vec4 gut : source_color = vec4(0.49, 0.66, 0.31, 0.65);
uniform float gut_lag = 0.0;
uniform float water_surface_y = 100000.0;
uniform bool in_water = false;
uniform float wet_sheen = 0.0;

varying vec4 v_mod;
varying vec2 v_world;

void vertex() {
	v_mod = COLOR;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float tab(float u, float a, float b, float c, float d, float e, float f) {
	float x = clamp(u, 0.0, 1.0) * 5.0;
	float w = x < 1.0 ? mix(a, b, smoothstep(0.0, 1.0, x)) : x < 2.0 ? mix(b, c, x - 1.0) : x < 3.0 ? mix(c, d, x - 2.0) : x < 4.0 ? mix(d, e, x - 3.0) : mix(e, f, x - 4.0);
	return w;
}

// faldy miedzy waleczkami: 0 w faldzie, 1 na szczycie waleczka; y = polozenie w waleczku -1..1
vec2 roll_at(float u) {
	float c0 = 0.0; float c1 = 0.0;
	if (u < 0.17) { c0 = -0.10; c1 = 0.17; }
	else if (u < 0.37) { c0 = 0.17; c1 = 0.37; }
	else if (u < 0.58) { c0 = 0.37; c1 = 0.58; }
	else if (u < 0.77) { c0 = 0.58; c1 = 0.77; }
	else { c0 = 0.77; c1 = 1.18; }
	float x = (u - c0) / (c1 - c0) * 2.0 - 1.0;
	return vec2(1.0 - x * x * x * x, x);
}

float radius(float u, bool back) {
	float r = back ? tab(u, 4.3, 6.9, 8.0, 7.7, 6.5, 4.3) : tab(u, 3.1, 3.7, 3.8, 3.7, 3.6, 3.3);
	r -= (1.0 - roll_at(u).x) * (back ? 1.0 : 0.3);
	float b = tab(u, 4.6, 5.9, 6.4, 6.4, 5.9, 4.6);
	return mix(r * puff * (1.0 - 0.16 * dry), b, tun);
}

// x: odleglosc od obrysu (ujemna w srodku), y: u, z: v, w: przesuniecie za koncem osi (px)
vec4 body(vec2 p) {
	vec4 best = vec4(99.0, 0.0, 0.0, 0.0);
	for (int i = 0; i < N - 1; i++) {
		vec2 a = spine[i];
		vec2 d = spine[i + 1] - a;
		float l2 = max(dot(d, d), 1e-4);
		float t = clamp(dot(p - a, d) / l2, 0.0, 1.0);
		vec2 q = p - a - d * t;
		vec2 dir = d / sqrt(l2);
		float h = dot(q, vec2(dir.y, -dir.x)) * side;
		float u = (float(i) + t) / float(N - 1);
		float r = radius(u, h > 0.0);
		float f = length(q) - r;
		if (f < best.x) {
			best = vec4(f, u, h / max(r, 0.5), dot(q, dir));
		}
	}
	// u ciagle takze po wypuklej stronie zgiecia (najblizszy punkt lamanej skacze tam miedzy wierzcholkami)
	float bd = 1e6;
	for (int i = 0; i < N - 1; i++) {
		vec2 a = spine[i];
		vec2 c = spine[i + 1];
		vec2 ta = normalize(c - spine[max(i - 1, 0)] + vec2(1e-4));
		vec2 tb = normalize(spine[min(i + 2, N - 1)] - a + vec2(1e-4));
		float sa = dot(p - a, ta);
		float sb = dot(c - p, tb);
		if (sa >= 0.0 && sb >= 0.0 && sa + sb > 1e-4) {
			float t = sa / (sa + sb);
			float dd = distance(p, mix(a, c, t));
			if (dd < bd) {
				bd = dd;
				best.y = (float(i) + t) / float(N - 1);
			}
		}
	}
	return best;
}

vec2 leg_field(vec2 p, int i) {
	vec2 a = legs[i].xy;
	vec2 d = legs[i].zw - a;
	float t = clamp(dot(p - a, d) / max(dot(d, d), 1e-4), 0.0, 1.0);
	float r = mix(2.35, 1.35, min(t * 1.6, 1.0)) * leg_dir[i].z;
	return vec2(length(p - a - d * t) - r, t);
}

bool claw(vec2 p, int i, bool near) {
	vec2 k = leg_dir[i].xy;
	vec2 dn = normalize(legs[i].zw - legs[i].xy + vec2(0.0, 1e-3));
	vec2 o = floor(legs[i].zw + dn * 1.1 + k * 0.9);
	vec2 o2 = floor(legs[i].zw + dn * 1.1 - k * 0.9);
	vec2 c = floor(p);
	return all(equal(c, o)) || (near && all(equal(c, o2)));
}

vec3 tone(float l) {
	return l > 0.98 ? T6 : l > 0.66 ? T5 : l > 0.12 ? T4 : l > -0.12 ? T3 : l > -0.56 ? T2 : T1;
}

void leg_paint(vec2 p, int i, bool near, inout vec4 col) {
	if (leg_dir[i].z < 0.05) {
		return;
	}
	vec2 f = leg_field(p, i);
	vec2 d = legs[i].zw - legs[i].xy;
	float s = dot(p - legs[i].xy, normalize(vec2(-d.y, d.x) + vec2(1e-4))) * -side; // + = przednia strona nogi
	if (claw(p, i, near)) {
		col = vec4(near ? T6 : T4, 1.0);
	} else if (f.x < 0.0) {
		if (near) {
			vec3 c = s > 0.55 ? T5 : s > -0.75 ? T4 : T2;
			if (f.y < 0.40) c = s > -1.0 ? T4 : T3; // udo zlewa sie z bokiem ciala
			if (f.y < 0.02) return;
			col = vec4(c, 1.0);
		} else {
			col = vec4(s > -0.3 ? T2 : T1, 1.0);
		}
	} else if (f.x < 0.92 && (!near || f.y > 0.34)) {
		col = vec4(INK, 1.0);
	}
}

void fragment() {
	vec2 p = floor(UV * SIZE) - SIZE * 0.5 + 0.5;
	vec4 col = vec4(0.0);
	for (int i = 0; i < 4; i++) {
		leg_paint(p, i, false, col);
	}
	vec4 b = body(p);
	// pysk: krotki tepy stozek z okraglym otworem
	vec2 hd = spine[N - 1];
	vec2 hdir = normalize(hd - spine[N - 3] + vec2(1e-4));
	vec2 hn = vec2(hdir.y, -hdir.x) * side;
	vec2 hp = vec2(dot(p - hd, hdir), dot(p - hd, hn));
	float open = 1.0 - max(tun, 0.0);
	float snout = (length((hp - vec2(2.9, -0.4)) / vec2(3.0, 2.4)) - 1.0) * 2.2 + 9.0 * (1.0 - open);
	float f = tun > 0.5 ? b.x : min(b.x, snout);
	if (stylet > 0.0 && abs(hp.y + 0.5) < 0.6 && hp.x > 4.0 && hp.x < 4.6 + stylet) {
		col = vec4(T6, 1.0);
	}
	if (f < 0.0) {
		float u = b.y;
		float v = clamp(b.z, -1.0, 1.0);
		// linie waleczkow rozchodza sie ku brzuchowi, jak obrecze na beczce widzianej z boku
		float uc = 0.45 + (u - 0.45) * (1.0 - 0.13 * (1.0 - v)) - 0.030 * (1.0 - v * v);
		vec2 r = roll_at(uc);
		float nz = sqrt(max(0.0, 1.0 - v * v));
		// swiatlo z gory i lekko z przodu; kazdy waleczek ma wlasny blask i cien przy faldzie
		float hill = 1.0 - (r.y - 0.12) * (r.y - 0.12) * 1.5;
		float l = 0.62 * v + 0.26 * nz + 0.20 * hill - 0.10 + 0.06 * r.y;
		vec3 c = tone(l);
		// brzuch widoczny przez skore: zawartosc jelita
		float gx = (uc - 0.46 - gut_lag * 0.02) / 0.27;
		float gy = (v + 0.10) / 0.44;
		float g = pow(abs(gx), 2.6) + pow(abs(gy), 2.6);
		if (g < 1.0 && tun < 0.3) {
			vec3 gc = gut.rgb * (gy > 0.35 ? 1.18 : gy < -0.45 ? 0.72 : 0.96);
			c = mix(c, gc, gut.a * (g < 0.62 ? 0.95 : 0.6) * (1.0 - tun * 3.3));
		}
		// tygrysie plamy: rzad ciemniejszych cetek na boku kazdego waleczka
		if (tun < 0.5 && abs(r.y + 0.05) < 0.24 && v > 0.36 && v < 0.60 && u > 0.05 && u < 0.80) {
			c = mix(c, T3, 0.85);
		}
		// falda
		float fold = (abs(uc - 0.17) < 0.0225 || abs(uc - 0.37) < 0.0225 || abs(uc - 0.58) < 0.0225 || abs(uc - 0.77) < 0.0225) ? 1.0 : 0.0;
		if (tun > 0.5) {
			float k = abs(fract(uc * 5.0) - 0.5);
			fold = k < 0.12 ? 1.0 : 0.0;
		}
		if (fold > 0.5 && v > -0.78) {
			c = v > 0.62 ? T3 : v > -0.15 ? T2 : T1; // na grzbiecie, w swietle, falda jest plytsza
		}
		if (b.x >= 0.0) {
			c = hp.y > 0.2 ? T5 : hp.y > -1.2 ? T4 : T3; // ryjek
		}
		if (tun > 0.0) {
			vec3 tc = fold > 0.5 ? T1 : l > 0.62 ? T4 : l > 0.0 ? vec3(0.612, 0.329, 0.133) : T1;
			c = mix(c, tc, step(0.5, tun));
		}
		col = vec4(c, 1.0);
		if (tun < 0.5) {
			vec2 e = floor(hd + hdir * 0.4 + hn * 1.5);
			if (all(equal(floor(p), e))) {
				col.rgb = mix(col.rgb, vec3(0.10, 0.027, 0.016), eye);
			}
			vec2 m = floor(hd + hdir * 5.0 - hn * 0.5);
			if (all(equal(floor(p), m))) {
				col.rgb = INK;
			}
		}
	} else if (f < 0.92) {
		col = vec4(INK, 1.0);
	}
	for (int i = 4; i < 8; i++) {
		leg_paint(p, i, true, col);
	}
	if (col.a < 0.5) {
		discard;
	}
	if (dry > 0.0) {
		float gray = dot(col.rgb, vec3(0.3, 0.55, 0.15));
		col.rgb = mix(col.rgb, vec3(gray) * vec3(1.05, 0.92, 0.80), dry * 0.55);
	}
	if (in_water && v_world.y >= water_surface_y) {
		col.rgb = mix(col.rgb, vec3(0.247, 0.592, 0.651), 0.34); // = SurfaceTensionFilm.BODY_TINT
	}
	if (wet_sheen > 0.01 && f >= 0.0 && f < 0.92 && b.z > 0.0) {
		col.rgb = mix(col.rgb, vec3(0.737, 0.933, 0.949), clamp(wet_sheen, 0.0, 1.0) * 0.45);
	}
	COLOR = vec4(col.rgb, 1.0) * v_mod;
}
