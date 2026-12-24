shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded;

// ==============================================================================
// MAWA RIVALS VFX LAB — CINEMATIC TURBULENT FIREBALL & ENERGY EXPLOSION SHADER
// Multi-zone blackbody temperature ramp: white-yellow HDR core -> orange flame ->
// crimson outer tongues -> dark smoky dissolution over lifetime (progress 0..1)!
// ==============================================================================

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 core_color : source_color = vec4(1.0, 0.96, 0.72, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.44, 0.04, 1.0);
uniform vec4 edge_color : source_color = vec4(0.72, 0.08, 0.02, 1.0);
uniform vec4 smoke_color : source_color = vec4(0.10, 0.08, 0.09, 1.0);
uniform float hdr_strength : hint_range(1.0, 12.0) = 5.2;
uniform float displace_amp : hint_range(0.0, 0.5) = 0.24;

varying vec3 v_obj_pos;
varying float v_noise;

float hash31(vec3 p) {
	p = fract(p * vec3(443.8975, 397.2973, 491.1871));
	p += dot(p.zxy, p.yxz + 19.19);
	return fract(p.x * p.y * p.z);
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i);
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	return mix(
		mix(mix(n000, n100, u.x), mix(n010, n110, u.x), u.y),
		mix(mix(n001, n101, u.x), mix(n011, n111, u.x), u.y),
		u.z
	);
}

float fbm(vec3 p) {
	return vnoise3(p) * 0.62 + vnoise3(p * 2.15 + vec3(5.2, 9.4, 3.1)) * 0.38;
}

void vertex() {
	vec3 dir = normalize(VERTEX);
	float n = fbm(dir * 2.8 + vec3(0.0, -TIME * 2.4, progress * 3.0));
	v_noise = n;
	// Boiling irregular billowing flame lobes expanding outward
	VERTEX += NORMAL * (n - 0.35) * displace_amp * (0.4 + progress * 1.1);
	v_obj_pos = VERTEX;
}

void fragment() {
	float n = fbm(normalize(v_obj_pos) * 3.6 + vec3(0.0, -TIME * 3.2, progress * 4.5));
	float view_fresnel = pow(1.0 - max(dot(normalize(NORMAL), normalize(VIEW)), 0.0), 1.6);

	// Heat cools from blazing white-yellow -> fiery orange -> crimson -> smoky dark edge
	float heat = clamp((1.0 - progress * 1.08) * 1.15 + (n - 0.48) * 0.72 - view_fresnel * 0.38, 0.0, 1.0);
	vec3 col = mix(smoke_color.rgb, edge_color.rgb, smoothstep(0.08, 0.32, heat));
	col = mix(col, mid_color.rgb, smoothstep(0.30, 0.62, heat));
	col = mix(col, core_color.rgb, smoothstep(0.62, 0.92, heat));

	// Dissolve irregularly into billowing smoke fragments at end of lifetime
	float cut = smoothstep(progress * 0.95 - 0.12, progress * 0.95 + 0.18, n * 0.85 + 0.15);
	float alpha = clamp(cut * (1.0 - smoothstep(0.76, 1.0, progress)), 0.0, 1.0);
	if (alpha < 0.04) {
		discard;
	}
	float glow_boost = 1.0 + pow(heat, 1.8) * hdr_strength * (1.0 - progress * 0.75);
	ALBEDO = col * glow_boost;
	ALPHA = alpha;
}
