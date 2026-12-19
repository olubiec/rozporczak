shader_type canvas_item;
// Shared pixel-quantized softbody deformation shader for tardigrade body, gut, and ocellus sprites.
// Isolates sampling to the active atlas cell so deformations never bleed across adjacent frames.

uniform vec2 cell_size_px = vec2(32.0, 32.0);
// Head/tail direction sign used to compute t in [-1 (tail), +1 (head)].
// Note: In Godot 4, AnimatedSprite2D.flip_h flips vertex UVs before fragment(), so local_uv.x
// already runs 0 (tail) -> 1 (head) in texture space even when flipped. Pass 1.0 when using
// AnimatedSprite2D.flip_h; pass -1.0 only if mirroring via vertex scale (scale.x = -1.0)
// or if a spritesheet frame itself faces left.
uniform float facing_sign : hint_range(-1.0, 1.0) = 1.0;

uniform float spine_bend : hint_range(-1.8, 1.8) = 0.0;
uniform float front_droop : hint_range(0.0, 2.2) = 0.0;
uniform float rear_droop : hint_range(0.0, 2.2) = 0.0;
uniform float wave_phase = 0.0;
uniform float wave_amp : hint_range(0.0, 2.0) = 0.0;
uniform float fluid_wave : hint_range(0.0, 0.7) = 0.0;
uniform float belly_settle : hint_range(0.0, 1.0) = 0.0;
uniform float breath_px : hint_range(0.0, 1.0) = 0.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	// Atlas cell isolation in UV space using TEXTURE_PIXEL_SIZE.
	vec2 cell_uv_size = cell_size_px * TEXTURE_PIXEL_SIZE;
	vec2 cell_origin = floor(UV / cell_uv_size) * cell_uv_size;
	vec2 local_uv = (UV - cell_origin) / cell_uv_size;

	// Normalized body axis: -1 at tail, +1 at head.
	float t = ((local_uv.x - 0.5) * 2.0) * facing_sign;

	// Desired visual displacement in sprite pixels (+x right, +y down).
	vec2 offset_px = vec2(0.0);

	// 1. Spine bend: parabolic vertical arch.
	// spine_bend > 0 (convex bump): ends drop down (+y), belly lifts slightly.
	// spine_bend < 0 (concave dip): belly drops down (+y), ends lift up (-y).
	offset_px.y += spine_bend * (t * t - 0.35);

	// 2. Front / rear edge droop (~35% outer body segments).
	float front_mask = smoothstep(0.25, 1.0, t);
	float rear_mask = smoothstep(0.25, 1.0, -t);
	offset_px.y += front_droop * front_mask + rear_droop * rear_mask;

	// 3. Peristaltic crawl wave traveling back-to-front across 4 segments.
	if (wave_amp > 0.0001) {
		float wave_arg = t * 6.2831853 - wave_phase;
		float v_mid = clamp((local_uv.y - 0.5) * 2.5, -1.0, 1.0);
		offset_px.y += sin(wave_arg) * 0.8 * wave_amp * v_mid;
		offset_px.x += cos(wave_arg) * 0.6 * wave_amp * facing_sign;
	}

	// 4. Slow fluid S-wave for swim / fall.
	offset_px.y += sin(t * 3.2 - TIME * 2.2) * fluid_wave;

	// 5. Belly settle on rest / landing (widens and drops lower half).
	if (belly_settle > 0.0001) {
		float belly_mask = smoothstep(0.55, 0.90, local_uv.y);
		float side_sign = (local_uv.x - 0.5) * 2.0;
		offset_px.x += side_sign * 0.85 * belly_settle * belly_mask;
		offset_px.y += 1.0 * belly_settle * belly_mask;
	}

	// 6. Subtle idle breathing pulse (~1 px on dorsal side, feet stay planted).
	if (breath_px > 0.0001) {
		float breath = sin(TIME * 2.4) * breath_px;
		float dorsal_mask = 1.0 - smoothstep(0.15, 0.72, local_uv.y);
		offset_px.y -= breath * dorsal_mask * 0.75;
	}

	// Quantize offsets to whole sprite pixels for crisp 320x180 pixel art.
	vec2 offset_q = floor(offset_px + vec2(0.5));

	// Inverse-map sample UV so visible pixels shift by +offset_q.
	vec2 sample_local = local_uv - (offset_q / cell_size_px);

	if (sample_local.x < 0.0 || sample_local.x >= 1.0 || sample_local.y < 0.0 || sample_local.y >= 1.0) {
		COLOR = vec4(0.0);
	} else {
		vec2 sample_uv = cell_origin + sample_local * cell_uv_size;
		vec4 sampled_tex = texture(TEXTURE, sample_uv);
		COLOR = sampled_tex * v_modulate;
	}
}
