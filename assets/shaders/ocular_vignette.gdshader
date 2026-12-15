shader_type canvas_item;

uniform vec4 vignette_color : source_color = vec4(0.035, 0.055, 0.043, 0.42);
uniform float inner_radius : hint_range(0.1, 0.9) = 0.52;
uniform float outer_radius : hint_range(0.3, 1.4) = 0.95;

void fragment() {
	vec2 centered = UV * 2.0 - 1.0;
	centered.x *= 1.15;
	float dist = length(centered);
	float alpha = smoothstep(inner_radius, outer_radius, dist) * vignette_color.a;
	COLOR = vec4(vignette_color.rgb, alpha);
}
