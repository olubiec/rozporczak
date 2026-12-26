shader_type canvas_item;

// Sylwetki pedow mchu w tle (MossBackdropGenerator).
// - Kolysanie: pedy sa zakorzenione na dole, wiec im wyzej, tym mocniej sie bujaja.
//   Przesuniecie zaokraglane do pelnych pikseli, zeby nie rozmywac pixel-artu.
// - Mgla glebi: kolor plynie od chlodnej zieleni Korony przez oliwkowy polmrok Gestwiny
//   do brazowego mroku Podloza. Przejscia ditherowane Bayerem 4x4 (bez gladkich gradientow).
// - Prześwit: w Koronie cienkie listki przepuszczaja swiatlo (jednowarstwowe, HABITAT_RESEARCH §3.1).

uniform float sway_amp = 1.5;
uniform float sway_speed = 0.55;
uniform float root_y = 760.0;
uniform float sway_height = 600.0;
uniform float fog_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 fog_canopy : source_color = vec4(0.114, 0.188, 0.169, 1.0);   // #1D302B
uniform vec4 fog_thicket : source_color = vec4(0.078, 0.110, 0.090, 1.0);  // #141C17
uniform vec4 fog_substrate : source_color = vec4(0.071, 0.055, 0.043, 1.0); // #120E0B
uniform float canopy_y = 235.0;
uniform float substrate_y = 515.0;
uniform float translucency : hint_range(0.0, 1.0) = 0.0;
uniform vec4 backlight : source_color = vec4(0.204, 0.290, 0.180, 1.0);   // #344A2E

varying vec2 v_world;

float bayer4(vec2 p) {
	// tablica w shaderze liczy sie od nowa dla kazdego piksela; ten sam wzor 4x4 z dzialan jest duzo tanszy
	vec2 a = mod(floor(p), 2.0);
	vec2 b = mod(floor(p * 0.5), 2.0);
	return (4.0 * (2.0 * abs(a.x - a.y) + a.y) + 2.0 * abs(b.x - b.y) + b.y + 0.5) / 16.0;
}

void vertex() {
	vec2 w = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	float lift = clamp((root_y - w.y) / sway_height, 0.0, 1.0);
	float s = sin(TIME * sway_speed + w.x * 0.011 + w.y * 0.004)
		+ 0.45 * sin(TIME * sway_speed * 2.3 + w.x * 0.03);
	VERTEX.x += floor(s * sway_amp * lift * lift + 0.5);
	v_world = w;
}

void fragment() {
	vec2 wp = floor(v_world);
	vec4 base = COLOR;

	// strefa: 0 Korona, 1 Gestwina, 2 Podloze (z ditherowanym przejsciem 24 px)
	float d = bayer4(wp);
	float tc = clamp((v_world.y - canopy_y + 12.0) / 24.0, 0.0, 1.0);
	float ts = clamp((v_world.y - substrate_y + 12.0) / 24.0, 0.0, 1.0);
	vec3 fog = fog_canopy.rgb;
	if (tc > d) fog = fog_thicket.rgb;
	if (ts > d) fog = fog_substrate.rgb;

	// mgla w 3 stopniach
	float f = fog_amount;
	float fq = floor(f * 3.0 + d) / 3.0;
	vec3 col = mix(base.rgb, fog, clamp(fq, 0.0, 1.0));

	// prześwit lisci w Koronie: drobne rozjasnienie tylko powyzej granicy Korony
	if (translucency > 0.0 && tc < d) {
		float stripe = step(0.5, fract((wp.x + wp.y * 0.5) / 4.0)) * step(0.5, fract(wp.y / 3.0));
		col = mix(col, backlight.rgb, translucency * (0.55 + 0.45 * stripe));
	}
	COLOR = vec4(col, base.a);
}
