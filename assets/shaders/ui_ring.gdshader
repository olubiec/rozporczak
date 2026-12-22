shader_type canvas_item;
// Zewnetrzny sloj plastra jako zegar fazy: swieci tyle, ile zostalo (od gory, zgodnie z ruchem wskazowek).
uniform float left : hint_range(0.0, 1.0) = 1.0;
uniform vec4 tint : source_color = vec4(0.38, 0.82, 0.85, 1.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 d = UV - 0.5;
	float a = fract(atan(d.x, -d.y) / TAU);
	c.rgb = mix(tint.rgb * c.r * 1.55, vec3(1.0), step(0.95, c.r) * 0.45);
	c.a *= step(a, left);
	COLOR = c;
}
