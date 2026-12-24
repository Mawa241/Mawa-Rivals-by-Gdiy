shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// ==============================================================================
// MAWA RIVALS VFX LAB — 3-LAYER ELECTRIC LIGHTNING & ENERGY RIBBON SHADER
// High-energy HDR white core + vibrant magenta/cyan plasma aura with electric flicker!
// ==============================================================================

uniform vec4 core_color : source_color = vec4(0.95, 0.98, 1.0, 1.0);
uniform vec4 aura_color : source_color = vec4(0.62, 0.18, 1.0, 1.0);
uniform float hdr_power : hint_range(1.0, 14.0) = 6.5;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float pulse = 0.78 + 0.22 * sin(TIME * 48.0 + UV.y * 18.0);
	float center = 1.0 - abs(UV.x * 2.0 - 1.0);
	float core_mask = smoothstep(0.55, 0.95, center);
	float aura_mask = smoothstep(0.0, 0.72, center);
	float end_fade = smoothstep(0.0, 0.06, UV.y) * smoothstep(1.0, 0.92, UV.y);

	vec3 col = mix(aura_color.rgb, core_color.rgb, core_mask) * hdr_power * pulse;
	ALBEDO = col;
	ALPHA = clamp(aura_mask * end_fade * fade_alpha, 0.0, 1.0);
}
