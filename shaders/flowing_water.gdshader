shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

global uniform int mawa_shader_tier;

// ==============================================================================
// MAWA RIVALS — ANIMATED 3D WATERFALL / MOLTEN LAVA / AURORA FLOW SHADER
// Produces silky continuous flowing water cascades with bubbly white foam,
// glowing molten magma rivers, or waving shimmering northern lights!
// ==============================================================================

uniform vec4 deep_color : source_color = vec4(0.06, 0.56, 0.88, 0.94);
uniform vec4 foam_color : source_color = vec4(0.88, 0.98, 1.0, 1.0);
uniform float flow_speed : hint_range(0.1, 4.0) = 1.45;
uniform float wave_amp : hint_range(0.0, 0.25) = 0.055;
uniform float foam_amount : hint_range(0.0, 1.0) = 0.42;
uniform float emission_boost : hint_range(0.0, 2.5) = 0.28;
uniform float side_fade : hint_range(0.0, 0.45) = 0.16;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	float t = TIME * flow_speed;
	float ripple = sin(UV.y * 10.0 - t * 4.5 + UV.x * 5.0) * wave_amp;
	VERTEX.z += ripple;
	if (mawa_shader_tier >= 2) {
		float sway = sin(UV.y * 4.0 - t * 2.2) * (wave_amp * 0.65);
		VERTEX.x += sway * (0.25 + 0.75 * UV.y);
	}
}

void fragment() {
	float t = TIME * flow_speed;
	vec2 uv1 = vec2(UV.x * 4.2, UV.y * 5.5 - t * 1.85);
	float n1 = vnoise2(uv1);
	float streak = 0.0;
	float fresnel_glint = 0.0;

	if (mawa_shader_tier >= 2) {
		vec2 uv2 = vec2(UV.x * 7.5 + 1.3, UV.y * 8.5 - t * 2.65);
		float n2 = vnoise2(uv2);
		streak = smoothstep(0.46, 0.84, n1 * 0.62 + n2 * 0.38);
		float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
		fresnel_glint = pow(1.0 - ndv, 3.2) * 0.14;
	} else {
		streak = smoothstep(0.48, 0.82, n1);
	}

	// Extra frothy white foam at crest lip (top) and splash mist (bottom)
	float crest_foam = smoothstep(0.16, 0.0, UV.y) * 0.85;
	float base_foam = smoothstep(0.80, 1.0, UV.y) * 0.90;
	float foam_mask = clamp(streak * foam_amount + crest_foam + base_foam, 0.0, 1.0);

	vec3 col = clamp(mix(deep_color.rgb, foam_color.rgb, foam_mask) + foam_color.rgb * fresnel_glint, vec3(0.0), vec3(1.0));
	float edge_alpha = smoothstep(0.0, side_fade, UV.x) * smoothstep(1.0, 1.0 - side_fade, UV.x);
	float vert_alpha = smoothstep(0.0, 0.06, UV.y) * smoothstep(1.0, 0.88, UV.y);

	ALBEDO = col;
	ROUGHNESS = mix(0.14, 0.55, foam_mask);
	METALLIC = 0.04;
	SPECULAR = 0.58;
	EMISSION = mix(deep_color.rgb * (emission_boost * 0.55), foam_color.rgb * emission_boost, foam_mask);
	ALPHA = clamp(deep_color.a * edge_alpha * vert_alpha, 0.0, 1.0);
}
