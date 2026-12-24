shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// ==============================================================================
// MAWA RIVALS VFX LAB — EXPANDING ENERGY SHOCKWAVE RING SHADER
// ==============================================================================

uniform vec4 ring_color : source_color = vec4(1.0, 0.62, 0.18, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float hdr_power : hint_range(1.0, 10.0) = 4.2;

void fragment() {
	vec2 d = UV * 2.0 - vec2(1.0);
	float r = length(d);
	float ring_r = mix(0.10, 0.94, progress);
	float thickness = mix(0.16, 0.04, progress);
	float wave = exp(-pow((r - ring_r) / max(thickness, 0.015), 2.0));
	float inner_glow = smoothstep(ring_r, ring_r * 0.55, r) * 0.18 * (1.0 - progress);
	float ang = atan(d.y, d.x);
	float ripple = 0.85 + 0.15 * sin(ang * 12.0 + TIME * 14.0);
	float alpha = (wave * ripple + inner_glow) * (1.0 - smoothstep(0.65, 1.0, progress));

	ALBEDO = ring_color.rgb * hdr_power;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
