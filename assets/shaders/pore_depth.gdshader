shader_type canvas_item;

// Glebia za siecia: trzy dalsze warstwy tego samego splotu z paralaksa, w mgle barwionej wysokoscia.
// Im dalej, tym jasniejsza mgla i cienszy splot. Tlo zawsze jest ciemniejsze od blon pasm gry.

uniform vec2 cam = vec2(0.0);
uniform float seed_offset = 0.0;

varying vec2 v_wp;

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.x, p.y, p.x) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash22(i).x, hash22(i + vec2(1.0, 0.0)).x, f.x),
		mix(hash22(i + vec2(0.0, 1.0)).x, hash22(i + vec2(1.0, 1.0)).x, f.x), f.y);
}

float bayer4(vec2 p) {
	// tablica w shaderze liczy sie od nowa dla kazdego piksela; ten sam wzor 4x4 z dzialan jest duzo tanszy
	vec2 a = mod(floor(p), 2.0);
	vec2 b = mod(floor(p * 0.5), 2.0);
	return (4.0 * (2.0 * abs(a.x - a.y) + a.y) + 2.0 * abs(b.x - b.y) + b.y + 0.5) / 16.0;
}

// beleczki splotu: < 0 w beleczce; zwraca odleglosc do jej krawedzi (px)
float net(vec2 p, vec2 size, float thick, float s) {
	p += (vec2(vnoise(p * 0.014 + s), vnoise(p * 0.014 + s + 9.0)) - 0.5) * 46.0;
	vec2 g = p / size;
	vec2 ip = floor(g);
	float f1 = 1e9;
	float f2 = 1e9;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = ip + vec2(float(i), float(j));
			float d = length((g - c - 0.12 - 0.76 * hash22(c + s)) * size);
			if (d < f1) { f2 = f1; f1 = d; } else if (d < f2) { f2 = d; }
		}
	}
	return (f2 - f1) * 0.5 - thick * (0.55 + 0.9 * vnoise(p * 0.02 + s + 3.0));
}

vec3 fog(float y, float n) {
	y += (n - 0.5) * 90.0;
	vec3 top = vec3(0.33, 0.60, 0.50);
	vec3 crown = vec3(0.16, 0.38, 0.36);
	vec3 thick = vec3(0.30, 0.17, 0.34);
	vec3 deep = vec3(0.15, 0.17, 0.34);
	vec3 c = mix(top, crown, smoothstep(40.0, 230.0, y));
	c = mix(c, thick, smoothstep(230.0, 360.0, y));
	return mix(c, deep, smoothstep(440.0, 620.0, y));
}

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 wp = floor(v_wp);
	float s = mod(seed_offset, 97.0);
	float n = vnoise(wp * 0.011 + s);
	vec3 f = fog(wp.y, n);
	vec3 col;
	// od przodu do tylu: najblizsza warstwa zaslania dalsze i pozwala pominac reszte Voronoi 3x3
	vec2 p1 = floor(wp - cam * 0.24);
	float d1 = net(p1, vec2(118.0, 92.0), 9.5, s + 13.0);
	if (d1 < 0.0) {
		col = f * (d1 > -1.1 ? 0.36 : 0.17);
		// slad komorek w najblizszej warstwie
		if (d1 < -3.0 && net(p1, vec2(12.0, 9.0), 0.5, s + 5.0) < 0.0) col = f * 0.24;
	} else {
		vec2 p2 = floor(wp - cam * 0.5);
		float d2 = net(p2, vec2(70.0, 58.0), 6.0, s + 37.0);
		if (d2 < 0.0) {
			col = f * (d2 > -1.1 ? 0.52 : 0.34);
		} else {
			vec2 p3 = floor(wp - cam * 0.72);
			float d3 = net(p3, vec2(44.0, 36.0), 3.4, s + 71.0);
			if (d3 < 0.0) {
				col = f * (d3 > -1.0 ? 0.60 : 0.50);
			} else {
				float b = bayer4(wp) - 0.5;
				// najdalej: rozmyte swiatlo w 4 stopniach
				float glow = vnoise((wp - cam * 0.85) * 0.013 + s + 2.0);
				col = f * (0.62 + 0.38 * floor(glow * 4.0 + b * 0.5 + 0.5) / 4.0);
			}
		}
	}
	COLOR = vec4(col, 1.0);
}
