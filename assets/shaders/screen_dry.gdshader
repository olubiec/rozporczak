shader_type canvas_item;

uniform float dryness : hint_range(0.0, 1.0) = 0.0;
uniform vec4 dry_tint : source_color = vec4(0.85, 0.52, 0.22, 1.0);

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv * vec2(1.15, 1.0));
	float edge = smoothstep(0.28, 0.72, dist);
	float pulse = 0.85 + 0.15 * sin(TIME * 4.5);
	float alpha = edge * dryness * 0.58 * pulse;
	COLOR = vec4(dry_tint.rgb, alpha);
}
