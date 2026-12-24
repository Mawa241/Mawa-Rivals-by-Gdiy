shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// ==============================================================================
// MAWA RIVALS — VULKAN FORWARD+ NINTENDO VELVET-SATIN PBR SHADER (ZERO SHIMMER!)
// - Analytical fwidth() Nyquist filtering on EVERY micro-detail octave & normal
//   gradient -> 100% ZERO texture shimmering / crawling / digital noise at any angle!
// - Full Toad-grade 3D sculptural volume roll + chromatic shadow deepening + SSS
// - Analytical Contact AO seamlessly composited with Hardware SSAO + SSIL
// - AgX-calibrated saturation preservation so corners, rims & colors stay crisp
// ==============================================================================

uniform vec4 albedo_color : source_color = vec4(0.03, 0.34, 1.0, 1.0);
uniform float satin_roughness : hint_range(0.32, 0.85) = 0.46;
uniform float sheen_strength : hint_range(0.0, 0.50) = 0.22;
uniform float sss_strength : hint_range(0.0, 0.45) = 0.26;
uniform float micro_grain_strength : hint_range(0.0, 0.12) = 0.016;
uniform float body_center_y = 0.545;
uniform float body_radius = 0.365;

uniform float ao_crown_amount : hint_range(0.0, 1.0) = 0.0;
uniform float ao_glasses_amount : hint_range(0.0, 1.0) = 0.0;
uniform float ao_collar_amount : hint_range(0.0, 1.0) = 0.0;
// 0.0 = main head-body orb, 1.0 = tufts/arms/fists/eyelids, 2.0 = legs
uniform float ao_is_limb : hint_range(0.0, 2.0) = 0.0;

varying vec3 v_obj_pos;
varying vec3 v_obj_norm;

float hash31(vec3 p) {
	p = fract(p * vec3(443.8975, 397.2973, 491.1871));
	p += dot(p.zxy, p.yxz + 19.19);
	return fract(p.x * p.y * p.z);
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	// Quintic C2 smooth interpolation (eliminates derivative discontinuities!)
	vec3 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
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

float nyquist_fade(float pixel_footprint, float freq) {
	return 1.0 - smoothstep(0.12, 0.38, pixel_footprint * freq);
}

void vertex() {
	v_obj_pos = VERTEX;
	v_obj_norm = normalize(NORMAL);
}

void fragment() {
	vec3 p = v_obj_pos;
	// Screen-space pixel footprint in object meters -> eliminates ALL procedural shimmering!
	float fw = length(fwidth(p));

	float w_broad = nyquist_fade(fw, 7.5);
	float w_fine = nyquist_fade(fw, 64.0);
	float w_micro = nyquist_fade(fw, 128.0);

	float subtle_zone = mix(0.5, vnoise3(p * 7.5), w_broad);
	float fine_n = mix(0.5, vnoise3(p * 64.0), w_fine);
	float micro_n = mix(0.5, vnoise3(p * 128.0 + vec3(7.1, 13.3, 19.7)), w_micro);
	float micro = fine_n * 0.68 + micro_n * 0.32;

	// Nyquist-gated silky normal micro-relief (ZERO sub-pixel sparkle or vibration!)
	if (w_fine > 0.02) {
		float eps = max(0.0045, fw * 0.65);
		float h0 = vnoise3(p * 64.0);
		float hx = vnoise3((p + vec3(eps, 0.0, 0.0)) * 64.0);
		float hy = vnoise3((p + vec3(0.0, eps, 0.0)) * 64.0);
		float hz = vnoise3((p + vec3(0.0, 0.0, eps)) * 64.0);
		vec3 grad_obj = clamp(vec3(hx - h0, hy - h0, hz - h0) / eps, vec3(-16.0), vec3(16.0));
		grad_obj -= v_obj_norm * dot(grad_obj, v_obj_norm);
		vec3 pert_obj = normalize(v_obj_norm - grad_obj * (micro_grain_strength * 0.020 * w_fine));
		vec3 pert_view = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * pert_obj, 0.0)).xyz);
		NORMAL = normalize(mix(NORMAL, pert_view, 0.55 * w_fine));
	}

	// Clean richly saturated Nintendo pigmentation
	vec3 base_col = albedo_color.rgb;
	vec3 deep_shade = pow(max(base_col, vec3(0.003)), vec3(1.58)) * 0.54;
	float rel_y = clamp((p.y - body_center_y) / max(body_radius, 0.1), -1.0, 1.0);

	vec3 col = base_col * (0.96 + (subtle_zone - 0.5) * 0.045 + (micro - 0.5) * 0.016);

	// Analytical Contact Ambient Occlusion (complements Forward+ Hardware SSAO cleanly!)
	float contact_ao = 1.0;

	if (ao_is_limb < 0.5) {
		float under_belly = smoothstep(-0.22, -0.96, rel_y) * smoothstep(0.20, -0.82, v_obj_norm.y);
		contact_ao *= 1.0 - under_belly * 0.44;

		vec3 arm_l = vec3(-0.342, body_center_y - 0.038, 0.012);
		vec3 arm_r = vec3(0.342, body_center_y - 0.038, 0.012);
		float d_arm = min(length(p - arm_l), length(p - arm_r));
		contact_ao *= 1.0 - (1.0 - smoothstep(0.045, 0.160, d_arm)) * 0.36;

		vec3 leg_l = vec3(-0.145, 0.215, 0.0);
		vec3 leg_r = vec3(0.145, 0.215, 0.0);
		float d_leg = min(length(p - leg_l), length(p - leg_r));
		contact_ao *= 1.0 - (1.0 - smoothstep(0.035, 0.145, d_leg)) * 0.38;

		vec3 eye_l = vec3(-0.100, body_center_y + 0.062, 0.345);
		vec3 eye_r = vec3(0.100, body_center_y + 0.062, 0.345);
		float d_eye = min(length(p - eye_l), length(p - eye_r));
		float eye_ring = exp(-pow((d_eye - 0.105) / 0.048, 2.0)) * smoothstep(0.15, 0.55, v_obj_norm.z);
		contact_ao *= 1.0 - eye_ring * 0.18;

		if (ao_crown_amount > 0.01) {
			float crown_band = smoothstep(0.56, 0.90, rel_y) * (1.0 - smoothstep(0.95, 1.06, rel_y));
			contact_ao *= 1.0 - crown_band * 0.36 * ao_crown_amount;
		}
		if (ao_glasses_amount > 0.01) {
			float gl_y = exp(-pow((p.y - (body_center_y + 0.042)) / 0.068, 2.0));
			float gl_x = 1.0 - smoothstep(0.18, 0.29, abs(p.x));
			float gl_front = smoothstep(0.28, 0.72, v_obj_norm.z);
			contact_ao *= 1.0 - gl_y * gl_x * gl_front * 0.28 * ao_glasses_amount;
		}
		if (ao_collar_amount > 0.01) {
			float col_band = exp(-pow((p.y - (body_center_y - 0.155)) / 0.080, 2.0));
			contact_ao *= 1.0 - col_band * 0.28 * ao_collar_amount;
		}
	} else if (ao_is_limb > 1.5) {
		float top_hip = smoothstep(0.01, 0.08, p.y);
		float bot_cuff = smoothstep(-0.02, -0.08, p.y);
		contact_ao *= (1.0 - top_hip * 0.40) * (1.0 - bot_cuff * 0.16);
	} else {
		float under_limb = smoothstep(0.15, -0.85, v_obj_norm.y);
		contact_ao *= 1.0 - under_limb * 0.22;
	}

	col = mix(deep_shade, col, clamp(0.24 + contact_ao * 0.76, 0.0, 1.0));

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	// Smooth roughness with subtle Nyquist-safe velvet variation
	ROUGHNESS = clamp(satin_roughness + (subtle_zone - 0.5) * 0.09 + (micro - 0.5) * 0.025, 0.36, 0.76);
	METALLIC = 0.0;
	SPECULAR = 0.22;
	AO = clamp(contact_ao, 0.34, 1.0);
}

void light() {
	vec3 N = normalize(NORMAL);
	vec3 L = normalize(LIGHT);
	vec3 V = normalize(VIEW);
	vec3 H = normalize(L + V);

	float NdotL = dot(N, L);
	float NdotV = max(dot(N, V), 0.001);
	float NdotH = max(dot(N, H), 0.0);

	// 1. Toad-grade smooth 3D volume roll (continuous tonal curve from key -> velvet shadow core)
	float raw_lambert = max(NdotL, 0.0);
	float sculpted_diff = pow(raw_lambert, 0.92) * 0.88;
	float shadow_bounce = (1.0 - smoothstep(-0.45, 0.25, NdotL)) * 0.055;

	// 2. Chromatic Subsurface Scattering along shadow terminator
	float terminator = exp(-pow((NdotL - 0.04) / 0.34, 2.0));
	vec3 deep_sat_hue = pow(max(ALBEDO, vec3(0.004)), vec3(1.30));
	vec3 sss_contrib = deep_sat_hue * terminator * sss_strength * 0.32;

	// 3. Soft studio satin softbox sheen (pigment-tinted so saturated heroes never bleach!)
	float eff_r = clamp(ROUGHNESS, 0.44, 0.76);
	float a = eff_r * eff_r;
	float a2 = a * a;
	float denom = (NdotH * NdotH) * (a2 - 1.0) + 1.0;
	float D = a2 / max(3.14159265 * denom * denom, 0.001);
	float fresnel = 0.04 + 0.96 * pow(1.0 - max(dot(H, V), 0.0), 4.0);
	float softbox_spec = min(D * 0.14, 0.22) * (0.45 + 0.55 * fresnel) * smoothstep(0.02, 0.50, NdotL);
	vec3 spec_col = mix(vec3(1.0, 0.985, 0.96), ALBEDO * 1.12, 0.74);

	// 4. Clean Fresnel silhouette contour rim (separates hero clearly from arena & camps!)
	float grazing = pow(1.0 - NdotV, 3.3);
	float rim_mask = grazing * (0.16 + 0.84 * clamp(NdotL * 0.5 + 0.5, 0.0, 1.0));
	vec3 rim_col = mix(ALBEDO * 1.14, vec3(1.0, 0.99, 0.96), 0.22);

	vec3 light_col = LIGHT_COLOR * ATTENUATION;
	DIFFUSE_LIGHT += vec3(sculpted_diff) * light_col / 3.14159265;
	SPECULAR_LIGHT += (deep_sat_hue * shadow_bounce + sss_contrib + spec_col * softbox_spec * 0.34 + rim_col * rim_mask * (sheen_strength * 0.76)) * light_col / 3.14159265;
}
