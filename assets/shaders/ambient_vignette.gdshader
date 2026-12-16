shader_type canvas_item;

uniform vec4 vignette_color : source_color = vec4(0.03, 0.06, 0.05, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.38;
uniform float inner_radius : hint_range(0.1, 0.9) = 0.44;
uniform float outer_radius : hint_range(0.4, 1.2) = 0.92;

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv * vec2(1.05, 1.0));
	float mask = smoothstep(inner_radius, outer_radius, dist);
	COLOR = vec4(vignette_color.rgb, mask * intensity);
}
