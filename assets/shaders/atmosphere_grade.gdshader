shader_type canvas_item;
render_mode blend_disabled;

// Pelnoekranowy grading "Aura" (ostatnia warstwa przed HUD).
// 1. Split-toning: cienie ciagniete do chlodnego turkusu glebi, swiatla do cieplego zlota.
//    Daje to klimat "zywego mikroswiata pod wilgotnym sloncem" i spina palete wszystkich stref.
// 2. Delikatna krzywa S (kontrast w polcieniach, bez wypalania swiatel).
// 3. Winieta jak w okularze mikroskopu: kwantyzowana i ditherowana (zadnego gladkiego gradientu).
// 4. Susza: odbarwienie i ocieplenie; wilgoc: lekka zielono-turkusowa poswiata.
// W SmoothView liczy sie na malych obrazkach 320x180 (vignette_strength = 0, przezroczystosc zostaje),
// a winiete daje gotowa tekstura: w pelnym oknie ten sam shader kosztowal 1/3 klatki.
// Bez zmian geometrii: tylko kolor, wiec pixel-art zostaje ostry.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec4 shadow_tint : source_color = vec4(0.039, 0.110, 0.122, 1.0);   // #0A1C1F
uniform vec4 highlight_tint : source_color = vec4(1.0, 0.894, 0.659, 1.0);  // #FFE4A8
uniform float split_strength : hint_range(0.0, 1.0) = 0.32;
uniform float contrast : hint_range(0.0, 1.0) = 0.22;
uniform float saturation : hint_range(0.0, 2.0) = 1.12;
uniform float dryness : hint_range(0.0, 1.0) = 0.0;
uniform vec4 vignette_color : source_color = vec4(0.020, 0.043, 0.047, 1.0); // #050B0C
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.55;
uniform float vignette_inner : hint_range(0.0, 1.0) = 0.52;
uniform float pixel_size = 1.0; // px okna na piksel gry (SmoothView)
uniform float vignette_outer : hint_range(0.3, 1.5) = 1.02;

float bayer4(vec2 p) {
	// tablica w shaderze liczy sie od nowa dla kazdego piksela; ten sam wzor 4x4 z dzialan jest duzo tanszy
	vec2 a = mod(floor(p), 2.0);
	vec2 b = mod(floor(p * 0.5), 2.0);
	return (4.0 * (2.0 * abs(a.x - a.y) + a.y) + 2.0 * abs(b.x - b.y) + b.y + 0.5) / 16.0;
}

void fragment() {
	vec4 src = texture(screen_tex, SCREEN_UV);
	// pusty piksel obrazka z postacia zostaje pusty; kolor jest wymnozony przez alfe
	vec3 c = src.a > 0.0 ? src.rgb / src.a : vec3(0.0);
	float luma = dot(c, vec3(0.299, 0.587, 0.114));

	// split-toning
	vec3 shadows = mix(c, c * 0.6 + shadow_tint.rgb * 0.9, (1.0 - smoothstep(0.0, 0.35, luma)) * split_strength);
	c = mix(shadows, shadows * highlight_tint.rgb * 1.08, smoothstep(0.35, 0.9, luma) * split_strength);

	// krzywa S
	vec3 s_curve = c * c * (3.0 - 2.0 * c);
	c = mix(c, s_curve, contrast);

	// nasycenie + susza
	float l2 = dot(c, vec3(0.299, 0.587, 0.114));
	float sat = saturation * (1.0 - dryness * 0.45);
	c = mix(vec3(l2), c, sat);
	c = mix(c, c * vec3(1.08, 0.98, 0.82), dryness * 0.6);

	// winieta okularu, kwantyzowana do 4 stopni z ditherem
	vec2 uv = SCREEN_UV - 0.5;
	uv.x *= 1.25;
	float dist = length(uv) * 1.4;
	float v = smoothstep(vignette_inner, vignette_outer, dist);
	vec2 px = floor(FRAGCOORD.xy / pixel_size);
	float q = floor(v * 4.0 + bayer4(px) * 0.999) / 4.0;
	c = mix(c, vignette_color.rgb, q * vignette_strength);

	COLOR = vec4(c * src.a, src.a);
}
