shader_type canvas_item;
// Mapa: zdjecie swiata pomniejszone do pikseli kartki, odsloniete tylko tam, gdzie gracz byl.
// TEXTURE i maska obejmuja caly swiat, wiec maja wspolne UV.

uniform sampler2D fog : filter_linear, repeat_disable;    // R: odsloniete
uniform sampler2D trail : filter_nearest, repeat_disable; // R: tedy szedl
uniform sampler2D water : filter_linear, repeat_disable; // R: stoi woda
uniform vec2 sheet = vec2(1536.0, 380.0);  // caly swiat w pikselach kartki
uniform vec2 cells = vec2(384.0, 95.0);
uniform vec3 air_col : source_color = vec3(0.055, 0.125, 0.122);
uniform vec3 rim_col : source_color = vec3(0.494, 0.322, 0.224);
uniform vec3 water_col : source_color = vec3(0.247, 0.624, 0.722);
uniform vec4 trail_col : source_color = vec4(1.0, 0.784, 0.376, 0.85);
uniform float gain = 1.35;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 px = floor(UV * sheet);
	vec2 uv = (px + 0.5) / sheet;
	// brzeg odkrytego miejsca jest poszarpany jak kora
	float f = texture(fog, uv).r + (hash(floor(px * 0.5)) - 0.5) * 0.22;
	if (f < 0.45) {
		discard;
	}
	vec4 sum = vec4(0.0);
	for (int y = 0; y < 4; y++) {
		for (int x = 0; x < 4; x++) {
			sum += texture(TEXTURE, uv + (vec2(float(x), float(y)) - 1.5) * 0.25 / sheet);
		}
	}
	sum /= 16.0;
	vec3 lit = sum.rgb * gain;
	// puste powietrze jest na zdjeciu czarne albo przezroczyste
	float solid = smoothstep(0.03, 0.12, max(lit.r, max(lit.g, lit.b)));
	vec3 col = mix(air_col, lit, solid);
	if (texture(water, uv).r > 0.5) {
		col = mix(col, water_col, mix(0.75, 0.35, solid));
	}
	if (f < 0.56) {
		col = mix(col, rim_col, 0.7);
	}
	// slad: jeden odcisk na komorke
	vec2 c = floor(uv * cells);
	float z = sheet.x / cells.x;
	if (texture(trail, uv).r > 0.5 && (z > 3.0 || mod(c.x, 2.0) + mod(c.y, 2.0) < 1.5)) {
		vec2 at = px - floor((c + 0.5) / cells * sheet);
		if (z < 1.0 || (at.x >= 0.0 && at.y >= 0.0 && at.x < (z > 3.0 ? 2.0 : 1.0) && at.y < 1.0)) {
			col = mix(col, trail_col.rgb, trail_col.a);
		}
	}
	COLOR = vec4(col, 1.0);
}
