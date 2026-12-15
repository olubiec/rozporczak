shader_type canvas_item;

uniform float blur_radius : hint_range(0.0, 8.0) = 2.5;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	vec2 step_uv = TEXTURE_PIXEL_SIZE * blur_radius;

	vec4 sum = texture(TEXTURE, UV) * 0.25;
	sum += texture(TEXTURE, UV + vec2(step_uv.x, 0.0)) * 0.125;
	sum += texture(TEXTURE, UV + vec2(-step_uv.x, 0.0)) * 0.125;
	sum += texture(TEXTURE, UV + vec2(0.0, step_uv.y)) * 0.125;
	sum += texture(TEXTURE, UV + vec2(0.0, -step_uv.y)) * 0.125;
	sum += texture(TEXTURE, UV + vec2(step_uv.x, step_uv.y)) * 0.0625;
	sum += texture(TEXTURE, UV + vec2(-step_uv.x, step_uv.y)) * 0.0625;
	sum += texture(TEXTURE, UV + vec2(step_uv.x, -step_uv.y)) * 0.0625;
	sum += texture(TEXTURE, UV + vec2(-step_uv.x, -step_uv.y)) * 0.0625;

	COLOR = sum * tint_color * COLOR;
}
