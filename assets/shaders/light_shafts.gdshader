shader_type canvas_item;
render_mode blend_add;

// Promienie slonca przesiane przez listki Korony (world-space, nakladane addytywnie).
// - Ukosne smugi o roznej szerokosci, powoli dryfujace i "oddychajace" (liscie nad nami sie bujaja).
// - Natezenie spada w glab kepki: Korona jasna, Gestwina ledwie, Podloze nic.
// - Pixel-art: jasnosc kwantyzowana do 3 progow, przejscia ditherowane Bayerem 4x4.
// - W smugach unosza sie pojedyncze, 1-pikselowe drobiny (pylek, zarodniki), widoczne tylko w swietle.
// Kolor i sile steruje MossCrossSection wg pogody (wilgotno: zlotawo-zielone, susza: ostre, bursztynowe).

uniform vec4 ray_color : source_color = vec4(1.0, 0.902, 0.627, 1.0); // #FFE6A0
uniform float strength : hint_range(0.0, 1.0) = 0.16;
uniform float angle = 0.38;          // pochylenie smug (rad od pionu)
uniform float top_y = 60.0;          // gdzie smugi zaczynaja byc pelne
uniform float fade_y = 470.0;        // gdzie gasna calkiem
uniform float drift_speed = 0.035;
uniform float mote_density : hint_range(0.0, 1.0) = 0.5;

varying vec2 v_world;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.x, p.y, p.x) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash11(i), hash11(i + 1.0), f);
}

float bayer4(vec2 p) {
	// tablica w shaderze liczy sie od nowa dla kazdego piksela; ten sam wzor 4x4 z dzialan jest duzo tanszy
	vec2 a = mod(floor(p), 2.0);
	vec2 b = mod(floor(p * 0.5), 2.0);
	return (4.0 * (2.0 * abs(a.x - a.y) + a.y) + 2.0 * abs(b.x - b.y) + b.y + 0.5) / 16.0;
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 wp = floor(v_world);
	// wspolrzedna w poprzek smug
	float s = wp.x - wp.y * tan(angle);
	float t = TIME * drift_speed;

	// trzy oktawy smug: szerokie, srednie i waskie "szpilki" swiatla
	float r1 = noise1(s * 0.010 + t * 3.0);
	float r2 = noise1(s * 0.031 - t * 5.0 + 17.0);
	float r3 = noise1(s * 0.083 + t * 9.0 + 41.0);
	float rays = r1 * 0.55 + r2 * 0.30 + r3 * 0.15;
	rays = smoothstep(0.42, 0.86, rays);

	// oddech: listki nad nami raz po raz zaslaniaja slonce
	float breath = 0.75 + 0.25 * sin(TIME * 0.4 + s * 0.004);

	// zanik w glab kepki
	float depth = 1.0 - smoothstep(top_y, fade_y, v_world.y);
	float v = rays * breath * depth;

	// kwantyzacja do 3 progow + dither tylko w strefach przejsc
	// dither tylko w waskim pasie (25%) pod kazdym progiem: plaskie plamy swiatla, bez "siatki kropek"
	float v3 = v * 3.0;
	float lvl = floor(v3);
	float fr = v3 - lvl;
	if (fr > 0.75 && bayer4(wp) < (fr - 0.75) / 0.25) lvl += 1.0;
	float q = lvl / 3.0;

	vec3 col = ray_color.rgb * q * strength;

	// drobiny w swietle: siatka 11 px, kazda opada i dryfuje w bok
	vec2 mp = wp + vec2(TIME * 3.0, -TIME * 1.6);
	vec2 cell = floor(mp / 11.0);
	float h = hash21(cell);
	vec2 local = floor(mod(mp, 11.0));
	vec2 target = floor(vec2(hash21(cell + 1.7), hash21(cell + 5.3)) * 11.0);
	float twinkle = 0.5 + 0.5 * sin(TIME * 2.0 + h * 40.0);
	if (h > 1.0 - mote_density * 0.25 && local == target && v > 0.25) {
		col += ray_color.rgb * 0.55 * twinkle;
	}

	COLOR = vec4(col, 1.0);
}
