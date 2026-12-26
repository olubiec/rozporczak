shader_type canvas_item;

// Niesporczak: recznie rysowana skora (tardigrade_skin.png) polozona na osi ciala i 8 nogach (TardigradeBody.gd).
// Na prostym podlozu to dokladnie te same piksele, co na rysunku. Na zgieciu skora idzie za osia.
// Kontur liczymy z sylwetki na siatce ekranu, wiec zawsze ma 1 px i nigdzie sie nie rwie.

const int N = 13;
const float SIZE = 64.0;
const float LEN = 21.0;        // = TardigradeSprite.LEN
const vec2 AXIS = vec2(15.0, 16.0); // srodek osi ciala na rysunku
const float BELLY = 17.2;      // ponizej tego wiersza noga ma wlasny kontur
const vec3 INK = vec3(0.259, 0.118, 0.071);   // #421E12

uniform sampler2D skin : filter_nearest, repeat_disable;
uniform vec2 spine[13];
uniform vec4 legs[8];          // biodro.xy, stopa.xy; 0-3 dalsze, 4-7 blizsze (tyl -> przod)
uniform vec4 leg_dir[8];       // przod nogi.xy, widocznosc, strona grzbietu (jak side)
uniform vec4 leg_rest[4];      // biodro.xy, stopa.xy na rysunku
uniform vec3 sway = vec3(0.0); // uniesienie zadu, srodka i barkow z glowa w px
uniform vec2 sway_cut = vec2(7.5, 7.5);
uniform float side = 1.0;      // +1: grzbiet po lewej stronie kierunku ogon -> pysk (ekran, y w dol)
// Zwrot: kazdy odcinek osi ma wlasny kat (cos, sin), a tulow jest bryla z przekrojow skory.
uniform bool turning = false;
uniform vec2 yaw[13];          // (1, 0) w prawo wzdluz podloza, (0, 1) pyskiem do widza
uniform vec2 ups[13];          // kierunek grzbietu
uniform float depth[13];       // odleglosc osi w strone widza, px
uniform vec2 leg_depth[8];     // to samo dla nogi; y = 1: noga w cieniu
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

int ink_at(vec2 q, int layer_i) {
	if (q.x < 0.0 || q.y < 0.0 || q.x >= 32.0 || q.y >= 32.0) {
		return 0;
	}
	ivec2 t = ivec2(floor(q * 8.0)) + ivec2(layer_i * 256, 0);
	return int(texelFetch(skin, t, 0).r * 255.0 / 16.0 + 0.5);
}

// Piksel ekranu -> punkt rysunku tulowia. Miedzy wierzcholkami osi u rosnie rowno, za koncami idzie prosto.
vec2 torso_uv(vec2 p) {
	if (tun > 0.5) {
		vec2 f = normalize(spine[N - 1] - spine[0] + vec2(1e-4, 0.0));
		vec2 q = p - spine[6];
		return vec2(15.0 + dot(q, f), 18.5 - dot(q, vec2(f.y, -f.x)) * side);
	}
	vec2 best = vec2(-99.0);
	float bd = 1e6;
	for (int i = 0; i < N - 1; i++) {
		vec2 a = spine[i];
		vec2 c = spine[i + 1];
		vec2 ta = normalize(c - spine[max(i - 1, 0)] + vec2(1e-4, 0.0));
		vec2 tb = normalize(spine[min(i + 2, N - 1)] - a + vec2(1e-4, 0.0));
		float sa = dot(p - a, ta);
		float sb = dot(c - p, tb);
		vec2 m = a;
		float x = 0.0;
		vec2 dir = ta;
		if (i == 0 && sa < 0.0) {
			x = sa;
			m = a + ta * sa;
		} else if (i == N - 2 && sb < 0.0) {
			x = LEN - sb;
			m = c - tb * sb;
			dir = tb;
		} else if (sa >= 0.0 && sb >= 0.0 && sa + sb > 1e-4) {
			float t = sa / (sa + sb);
			m = mix(a, c, t);
			x = (float(i) + t) / float(N - 1) * LEN;
			dir = normalize(mix(ta, tb, t));
		} else {
			continue;
		}
		float d = distance(p, m);
		if (d < bd) {
			bd = d;
			best = vec2(AXIS.x + x - LEN * 0.5, AXIS.y - dot(p - m, vec2(dir.y, -dir.x)) * side / puff);
		}
	}
	float x0 = best.x;
	best.y += (x0 < sway_cut.x ? sway.x : x0 < sway_cut.y ? sway.y : sway.z) / puff;
	return best;
}

const int COLS = 25;           // kolumny skory z tulowiem: od 4 do 28
const float COL0 = 4.0;
const float TOP[25] = { 15.0, 13.0, 12.0, 11.0, 10.0, 10.0, 10.0, 9.0, 9.0, 9.0, 8.0, 8.0, 8.0, 8.0, 8.0, 9.0, 9.0, 9.0, 9.0, 10.0, 10.0, 10.0, 11.0, 12.0, 14.0 };
const float BOT[25] = { 19.0, 19.0, 19.0, 19.0, 19.0, 19.0, 19.0, 19.0, 19.0, 19.0, 19.0, 19.0, 19.0, 19.0, 19.0, 19.0, 19.0, 19.0, 19.0, 19.0, 19.0, 19.0, 19.0, 18.0, 17.0 };
const float SLAB = 0.7;        // pol grubosci przekroju
const float NONE = -1e5;
const vec3 EYE = vec3(25.5, 11.5, 2.6); // oko na skorze i jego odleglosc od osi symetrii

// Piksel -> punkt skory na bryle tulowia i jego glebokosc (NONE = tlo).
float solid(vec2 p, out vec2 q) {
	float best = NONE;
	q = vec2(-99.0);
	for (int i = 0; i < COLS; i++) {
		float x = COL0 + float(i) + 0.5;
		float w = clamp((x - AXIS.x) / LEN + 0.5, 0.0, 1.0) * float(N - 1);
		int j = min(int(w), N - 2);
		float t = w - float(j);
		vec2 cs = normalize(mix(yaw[j], yaw[j + 1], t) + vec2(1e-5, 0.0));
		vec2 up = normalize(mix(ups[j], ups[j + 1], t) + vec2(0.0, -1e-5));
		vec2 tang = vec2(-up.y, up.x);
		float past = x - clamp(x, AXIS.x - LEN * 0.5, AXIS.x + LEN * 0.5);
		vec2 d = p - mix(spine[j], spine[j + 1], t) - tang * past * cs.x;
		float y = AXIS.y - dot(d, up) / puff;
		if (y < TOP[i] || y >= BOT[i]) {
			continue;
		}
		float high = (BOT[i] - TOP[i]) * 0.5;
		float v = (y - TOP[i] - high) / (high + 0.5);
		float wide = high * 1.05 * sqrt(1.0 - v * v);
		// promien przez prostokat |s| < SLAB, |l| < wide obrocony o kat odcinka
		float sx = dot(d, tang);
		float a0 = -1e4;
		float a1 = 1e4;
		if (abs(cs.y) > 1e-3) {
			float m = -sx * cs.x / cs.y;
			float h = SLAB / abs(cs.y);
			a0 = m - h;
			a1 = m + h;
		} else if (abs(sx) > SLAB) {
			continue;
		}
		if (abs(cs.x) > 1e-3) {
			float m = sx * cs.y / cs.x;
			float h = wide / abs(cs.x);
			a0 = max(a0, m - h);
			a1 = min(a1, m + h);
		} else if (abs(sx) > wide) {
			continue;
		}
		float z = mix(depth[j], depth[j + 1], t) + past * cs.y + a1;
		if (a0 <= a1 && z > best) {
			best = z;
			q = vec2(x, y);
		}
	}
	return best;
}

bool eye_at(vec2 p, float z) {
	float w = clamp((EYE.x - AXIS.x) / LEN + 0.5, 0.0, 1.0) * float(N - 1);
	int j = min(int(w), N - 2);
	float t = w - float(j);
	vec2 cs = normalize(mix(yaw[j], yaw[j + 1], t) + vec2(1e-5, 0.0));
	vec2 up = ups[j];
	vec2 tang = vec2(-up.y, up.x);
	vec2 m = mix(spine[j], spine[j + 1], t) + up * (AXIS.y - EYE.y) * puff;
	for (float l = -EYE.z; l <= EYE.z; l += EYE.z * 2.0) {
		vec2 e = m - tang * l * cs.y;
		if (mix(depth[j], depth[j + 1], t) + l * cs.x + 2.5 > z && all(lessThan(abs(p - floor(e) - 0.5), vec2(0.5)))) {
			return true;
		}
	}
	return false;
}

int torso(vec2 p) {
	return ink_at(torso_uv(p), tun > 0.5 ? 5 : 0);
}

// Noga: rysunek pochyla sie za stopa, biodro zostaje na miejscu.
vec2 leg_uv(vec2 p, int i) {
	vec4 rest = leg_rest[i % 4];
	vec2 fw = leg_dir[i].xy;
	vec2 dn = vec2(-fw.y, fw.x) * leg_dir[i].w;
	vec2 q = p - legs[i].xy;
	vec2 d = legs[i].zw - legs[i].xy;
	vec2 rd = rest.zw - rest.xy;
	float a = dot(q, fw);
	float b = dot(q, dn);
	float len = max(dot(d, dn), 1.5);
	float t = clamp(b / max(len - 1.5, 1.0), 0.0, 1.0); // sama stopa sie nie pochyla, pazurki zostaja cale
	float y = b < 0.0 ? b : b < len ? b * rd.y / len : rd.y + b - len;
	return rest.xy + vec2(a - (dot(d, fw) - rd.x) * t, y);
}

int leg(vec2 p, int i, out float y) {
	vec2 q = leg_uv(p, i);
	y = q.y;
	return ink_at(q, 1 + i % 4);
}

vec3 paint(int k) {
	if (dry > 0.75) { // zasuszony: dwa kroki ciemniej
		k = k == 6 ? 3 : k == 5 ? 4 : k == 3 || k == 4 ? 2 : k == 7 ? 5 : k;
	} else if (dry > 0.3) {
		k = k == 6 ? 5 : k == 5 ? 3 : k == 3 ? 2 : k;
	}
	return k == 1 ? INK : k == 2 ? vec3(0.431, 0.200, 0.090) : k == 3 ? vec3(0.651, 0.306, 0.133)
		: k == 4 ? vec3(0.612, 0.329, 0.133) : k == 5 ? vec3(0.871, 0.545, 0.208)
		: k == 6 ? vec3(0.961, 0.745, 0.384) : k == 7 ? vec3(1.0, 0.941, 0.761) : INK;
}

const vec2 E4[4] = { vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0) };

void leg_paint(vec2 p, int i, bool lit, bool on_torso, inout bool far_fill, inout vec4 col) {
	if (leg_dir[i].z < 0.3 || tun > 0.5) {
		return;
	}
	float y;
	int k = leg(p, i, y);
	if (k > 0) {
		if (!lit) { // dalsza strona: w cieniu
			k = k == 7 ? 5 : k == 5 ? 3 : 2;
		}
		col = vec4(paint(k), 1.0);
		far_fill = !lit;
		return;
	}
	bool under = y > BELLY; // na tulowiu tylko boki nogi, bez kreski nad biodrem
	for (int e = 0; e < 4; e++) {
		if (leg(p + E4[e], i, y) > 0 && (under || !on_torso)) {
			col = vec4(INK, 1.0);
			return;
		}
	}
}

// Tulow i nogi w czasie zwrotu.
vec4 paint_turn(vec2 p) {
	vec4 col = vec4(0.0);
	bool far_fill = false;
	for (int i = 0; i < 8; i++) {
		leg_paint(p, i, leg_depth[i].y < 0.5, false, far_fill, col);
	}
	vec2 q;
	float z = solid(p, q);
	bool on = z > NONE;
	bool rim = false;
	bool crease = false; // glowa przed tulowiem ma wlasny brzeg
	for (int e = 0; e < 4; e++) {
		vec2 o;
		float side_z = solid(p + E4[e], o);
		rim = rim || (!on && side_z > NONE);
		crease = crease || (on && side_z > z + 3.0);
	}
	if (on) {
		int k = ink_at(q, 0);
		k = k == 0 ? 2 : k; // zaokraglony brzeg skory
		k = k == 8 ? 6 : k;
		vec3 c = crease ? paint(2) : paint(k);
		if (eye_at(p, z)) {
			c = mix(paint(5), vec3(0.10, 0.027, 0.016), dry > 0.3 ? 0.5 : eye);
		}
		col = vec4(c, 1.0);
	} else if (rim) {
		col = vec4(INK, 1.0);
	}
	for (int i = 0; i < 8; i++) {
		if (leg_depth[i].y < 0.5 && on && leg_depth[i].x > z) {
			leg_paint(p, i, true, true, far_fill, col);
		}
	}
	return col;
}

void fragment() {
	vec2 p = floor(UV * SIZE) - SIZE * 0.5 + 0.5;
	if (turning) {
		vec4 c = paint_turn(p);
		if (c.a < 0.5) {
			discard;
		}
		if (in_water && v_world.y >= water_surface_y) {
			c.rgb = mix(c.rgb, vec3(0.247, 0.592, 0.651), 0.34);
		}
		COLOR = vec4(c.rgb, 1.0) * v_mod;
	} else {
		vec4 col = vec4(0.0);
		bool far_fill = false;
		for (int i = 0; i < 4; i++) {
			leg_paint(p, i, false, false, far_fill, col);
		}
		leg_paint(p, 7, true, false, far_fill, col); // pierwsza para wychodzi spod brody, glowa zostaje osobna
		vec2 q = torso_uv(p);
		int k = ink_at(q, tun > 0.5 ? 5 : 0);
		bool rim = false;
		if (k == 0) {
			for (int e = 0; e < 4; e++) {
				rim = rim || torso(p + E4[e]) > 0;
			}
		}
		// igielki wychodza z otworu gebowego
		if (stylet > 0.0 && tun < 0.5 && abs(q.y - 15.5) < 0.6 && q.x > 28.0 && q.x < 29.0 + stylet) {
			col = vec4(1.0, 0.941, 0.761, 1.0);
		} else if (k > 0) {
			vec3 c = paint(k);
			if (k == 8) {
				c = mix(paint(5), vec3(0.10, 0.027, 0.016), dry > 0.3 ? 0.5 : eye);
			}
			// zawartosc jelita przeswieca przez skore, faldy leza na wierzchu
			vec2 g = (floor(q) + 0.5 - vec2(14.3 + gut_lag, 14.4)) / vec2(6.6, 2.7);
			if (tun < 0.5 && k == 5 && dot(g, g) < 1.0) {
				c = mix(c, gut.rgb, gut.a * (dot(g, g) < 0.6 ? 0.62 : 0.34));
			}
			col = vec4(c, 1.0);
		} else if (rim) {
			col = vec4(INK, 1.0);
		}
		for (int i = 4; i < 7; i++) {
			leg_paint(p, i, true, k > 0, far_fill, col);
		}
		if (col.a < 0.5) {
			discard;
		}
		if (in_water && v_world.y >= water_surface_y) {
			col.rgb = mix(col.rgb, vec3(0.247, 0.592, 0.651), 0.34); // = SurfaceTensionFilm.BODY_TINT
		}
		if (wet_sheen > 0.01 && rim && q.y < AXIS.y) {
			col.rgb = mix(col.rgb, vec3(0.737, 0.933, 0.949), clamp(wet_sheen, 0.0, 1.0) * 0.45);
		}
		COLOR = vec4(col.rgb, 1.0) * v_mod;
	}
}
