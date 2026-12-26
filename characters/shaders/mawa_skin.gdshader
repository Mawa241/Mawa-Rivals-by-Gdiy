shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// ==============================================================================
// MAWA RIVALS — AAA ORGANIC VELVET SATIN SKIN SHADER (mawa_skin.gdshader v2)
// Built on the project's signature Organic Velvet Satin material architecture:
// - ZERO inflated balloon / latex / glossy plastic glare!
// - Real 3-octave Nyquist-filtered 3D velvet micro-grain normal relief (zero shimmer)
// - Rich analytical Contact Ambient Occlusion (under-belly, armpits, hips, eyes, crown, collar)
// - Warm chromatic Subsurface Scattering (SSS) along the shadow terminator
// - Velvety satin softbox roll-off tinted by pigment + crisp subtle silhouette rim
// - Full Planche 06 skin_mode (0..8) support for infinite customization!
// ==============================================================================

uniform vec4 primary_color : source_color = vec4(0.0, 0.482, 1.0, 1.0);
uniform vec4 shadow_tint_color : source_color = vec4(0.0, 0.227, 0.608, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.28, 0.86, 1.0, 1.0);
uniform int skin_mode = 0;
uniform float pattern_scale_skin : hint_range(2.0, 20.0) = 6.5;

uniform float roughness_val : hint_range(0.36, 0.88) = 0.50;
uniform float sheen_strength : hint_range(0.0, 0.55) = 0.28;
uniform float sss_strength : hint_range(0.0, 0.55) = 0.30;
uniform float micro_grain_strength : hint_range(0.0, 0.14) = 0.036;

// Calibrated to canonical 1.60 m MawaBaseBody (Y=0 ground -> center Y=0.865, radius ~0.46)
uniform float body_center_y = 0.865;
uniform float body_radius = 0.460;
uniform float ao_is_limb : hint_range(0.0, 2.0) = 0.0;
uniform float ao_crown_amount : hint_range(0.0, 1.0) = 0.0;
uniform float ao_glasses_amount : hint_range(0.0, 1.0) = 0.0;
uniform float ao_collar_amount : hint_range(0.0, 1.0) = 0.0;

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

vec3 boost_chroma(vec3 c, float amt) {
	float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
	return clamp(mix(vec3(lum), c, amt), vec3(0.0), vec3(1.0));
}

void vertex() {
	v_obj_pos = VERTEX;
	v_obj_norm = normalize(NORMAL);
}

void fragment() {
	vec3 p = v_obj_pos;
	float fw = length(fwidth(p));

	// 3-Octave Organic Velvet Micro-Relief (scaled for 1.60 m character)
	float w_broad = nyquist_fade(fw, 6.0);
	float w_fine  = nyquist_fade(fw, 48.0);
	float w_micro = nyquist_fade(fw, 110.0);

	float subtle_zone = mix(0.5, vnoise3(p * 6.0), w_broad);
	float fine_n      = mix(0.5, vnoise3(p * 48.0), w_fine);
	float micro_n     = mix(0.5, vnoise3(p * 110.0 + vec3(7.1, 13.3, 19.7)), w_micro);
	float micro       = fine_n * 0.62 + micro_n * 0.38;

	// Tactile velvety suede normal perturbation (kills smooth latex balloon feel immediately!)
	if (w_fine > 0.02) {
		float eps = max(0.005, fw * 0.65);
		float h0 = vnoise3(p * 48.0) * 0.65 + vnoise3(p * 110.0) * 0.35;
		float hx = vnoise3((p + vec3(eps, 0.0, 0.0)) * 48.0) * 0.65 + vnoise3((p + vec3(eps, 0.0, 0.0)) * 110.0) * 0.35;
		float hy = vnoise3((p + vec3(0.0, eps, 0.0)) * 48.0) * 0.65 + vnoise3((p + vec3(0.0, eps, 0.0)) * 110.0) * 0.35;
		float hz = vnoise3((p + vec3(0.0, 0.0, eps)) * 48.0) * 0.65 + vnoise3((p + vec3(0.0, 0.0, eps)) * 110.0) * 0.35;
		vec3 grad_obj = clamp(vec3(hx - h0, hy - h0, hz - h0) / eps, vec3(-18.0), vec3(18.0));
		grad_obj -= v_obj_norm * dot(grad_obj, v_obj_norm);
		vec3 pert_obj = normalize(v_obj_norm - grad_obj * (micro_grain_strength * 0.032 * w_fine));
		vec3 pert_view = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * pert_obj, 0.0)).xyz);
		NORMAL = normalize(mix(NORMAL, pert_view, 0.65 * w_fine));
	}

	// Richly pigmented Organic Velvet Satin base + Planche 06 skin modes
	vec3 base_col = boost_chroma(primary_color.rgb, 1.08);
	vec3 sec_col  = boost_chroma(secondary_color.rgb, 1.12);
	float rel_y   = clamp((p.y - body_center_y) / max(body_radius, 0.1), -1.0, 1.0);
	float eff_rough = clamp(roughness_val, 0.42, 0.84);
	float eff_metal = 0.0;
	vec3 emit_col = vec3(0.0);

	if (skin_mode == 1) {
		float g_t = clamp((rel_y * 0.65 + p.x * 0.85) * 0.5 + 0.5, 0.0, 1.0);
		base_col = mix(sec_col, base_col, smoothstep(0.10, 0.90, g_t));
	} else if (skin_mode == 2) {
		float brush = mix(0.5, vnoise3(vec3(p.x * 42.0, p.y * 7.0, p.z * 42.0)), nyquist_fade(fw, 28.0));
		base_col = mix(base_col, sec_col, 0.18 + brush * 0.22);
		eff_metal = 0.78;
		eff_rough = clamp(0.32 + (brush - 0.5) * 0.10, 0.26, 0.46);
	} else if (skin_mode == 3) {
		float c1 = vnoise3(p * pattern_scale_skin + vec3(1.2, 3.4, 5.6));
		float c2 = vnoise3(p * (pattern_scale_skin * 1.65) + vec3(9.1, 2.7, 4.3));
		float m1 = smoothstep(0.46, 0.56, c1);
		float m2 = smoothstep(0.54, 0.64, c2);
		base_col = mix(base_col, sec_col, m1 * 0.84);
		base_col = mix(base_col, base_col * 0.40, m2 * 0.72);
		eff_rough = clamp(eff_rough + 0.10, 0.50, 0.82);
	} else if (skin_mode == 4) {
		float w_chk = nyquist_fade(fw, pattern_scale_skin * 1.4);
		vec3 q = floor(p * pattern_scale_skin);
		float chk = mod(q.x + q.y + q.z, 2.0);
		base_col = mix(base_col, mix(base_col, sec_col, chk), w_chk);
	} else if (skin_mode == 5) {
		float w_str = nyquist_fade(fw, pattern_scale_skin * 2.0);
		float wave_line = abs(sin((p.y * 9.5 + p.x * 5.0 + vnoise3(p * 4.0) * 1.6) * 1.2));
		float circuit = (1.0 - smoothstep(0.03, 0.12, wave_line)) * w_str;
		float pulse = 0.78 + 0.22 * sin(TIME * 3.2 + p.y * 5.0);
		base_col = mix(base_col * 0.82, sec_col, circuit * 0.90);
		emit_col += sec_col * circuit * 0.90 * pulse;
	} else if (skin_mode == 6) {
		float neb1 = vnoise3(p * 3.8 + vec3(TIME * 0.18, -TIME * 0.12, TIME * 0.08));
		float neb2 = vnoise3(p * 7.5 - vec3(TIME * 0.10, TIME * 0.20, 0.0));
		float swirl = smoothstep(0.32, 0.74, neb1 * 0.65 + neb2 * 0.35);
		vec3 deep_space = base_col * 0.22 + vec3(0.02, 0.01, 0.09);
		base_col = mix(deep_space, mix(base_col, sec_col, neb2), swirl);
		float star_n = vnoise3(p * 28.0 + vec3(0.0, TIME * 0.06, 0.0));
		float stars = smoothstep(0.84, 0.94, star_n) * nyquist_fade(fw, 24.0);
		float twinkle = 0.65 + 0.35 * sin(TIME * 5.0 + p.x * 26.0 + p.y * 20.0);
		emit_col += mix(sec_col, vec3(1.0, 0.98, 0.90), 0.75) * stars * 1.35 * twinkle;
		emit_col += sec_col * swirl * 0.32;
	} else if (skin_mode == 7) {
		float n_crk = abs(vnoise3(p * pattern_scale_skin + vec3(0.0, -TIME * 0.24, 0.0)) - 0.5);
		float crack = (1.0 - smoothstep(0.015, 0.085, n_crk)) * nyquist_fade(fw, pattern_scale_skin * 1.4);
		float pulse = 0.76 + 0.24 * sin(TIME * 3.6 + p.y * 4.5);
		base_col = mix(base_col * 0.76, sec_col, crack * 0.92);
		emit_col += sec_col * crack * 1.05 * pulse;
	} else if (skin_mode == 8) {
		float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
		vec3 prism = 0.5 + 0.5 * cos(6.28318 * (ndv * 0.85 + TIME * 0.15 + vec3(0.0, 0.33, 0.67)));
		base_col = mix(base_col, boost_chroma(mix(sec_col, prism, 0.58), 1.22), pow(1.0 - ndv, 1.55) * 0.68);
		emit_col += prism * pow(1.0 - ndv, 2.8) * 0.32;
	}

	// Rich shadow_tint_color crevice depth (deep velvet pigment, ZERO muddy grey!)
	vec3 deep_shade = mix(shadow_tint_color.rgb, boost_chroma(pow(max(base_col, vec3(0.004)), vec3(1.38)) * 0.58, 1.18), 0.35);
	vec3 col = base_col * (0.97 + (subtle_zone - 0.5) * 0.055 + (micro - 0.5) * 0.032);

	// Analytical Contact Ambient Occlusion calibrated to 1.60m MawaBaseBody!
	float contact_ao = 1.0;
	if (ao_is_limb < 0.5) {
		// Soft grounded under-belly roll occlusion
		float under_belly = smoothstep(-0.18, -0.96, rel_y) * smoothstep(0.22, -0.80, v_obj_norm.y);
		contact_ao *= 1.0 - under_belly * 0.42;

		// Arm-shoulder joint sockets
		vec3 arm_l = vec3( 0.40, 0.86, -0.01);
		vec3 arm_r = vec3(-0.40, 0.86, -0.01);
		float d_arm = min(length(p - arm_l), length(p - arm_r));
		contact_ao *= 1.0 - (1.0 - smoothstep(0.06, 0.21, d_arm)) * 0.36;

		// Hip-leg sockets
		vec3 leg_l = vec3( 0.195, 0.44, -0.01);
		vec3 leg_r = vec3(-0.195, 0.44, -0.01);
		float d_leg = min(length(p - leg_l), length(p - leg_r));
		contact_ao *= 1.0 - (1.0 - smoothstep(0.05, 0.19, d_leg)) * 0.38;

		// Subtle eye-socket sculptural indentation shading
		vec3 eye_l = vec3( 0.122, 1.022, 0.41);
		vec3 eye_r = vec3(-0.122, 1.022, 0.41);
		float d_eye = min(length(p - eye_l), length(p - eye_r));
		float eye_ring = exp(-pow((d_eye - 0.115) / 0.052, 2.0)) * smoothstep(0.15, 0.60, v_obj_norm.z);
		contact_ao *= 1.0 - eye_ring * 0.18;

		// Subtle spike-base cavity richness (where spikes emerge from upper skull!)
		float r_ellip = length(vec3(p.x / 0.44, (p.y - body_center_y) / 0.505, p.z / 0.42));
		float spike_root = smoothstep(1.01, 1.12, r_ellip) * (1.0 - smoothstep(1.14, 1.32, r_ellip));
		contact_ao *= 1.0 - spike_root * 0.18;

		if (ao_crown_amount > 0.01) {
			float crown_band = smoothstep(0.68, 0.94, rel_y) * (1.0 - smoothstep(0.98, 1.14, rel_y));
			contact_ao *= 1.0 - crown_band * 0.36 * ao_crown_amount;
		}
		if (ao_glasses_amount > 0.01) {
			float gl_y = exp(-pow((p.y - 1.018) / 0.082, 2.0));
			float gl_x = 1.0 - smoothstep(0.22, 0.34, abs(p.x));
			float gl_front = smoothstep(0.28, 0.72, v_obj_norm.z);
			contact_ao *= 1.0 - gl_y * gl_x * gl_front * 0.28 * ao_glasses_amount;
		}
		if (ao_collar_amount > 0.01) {
			float col_band = exp(-pow((p.y - 0.78) / 0.095, 2.0));
			contact_ao *= 1.0 - col_band * 0.28 * ao_collar_amount;
		}
	} else if (ao_is_limb > 1.5) {
		float top_hip = smoothstep(0.32, 0.46, p.y);
		float bot_ankle = smoothstep(0.24, 0.17, p.y);
		contact_ao *= (1.0 - top_hip * 0.38) * (1.0 - bot_ankle * 0.22);
	} else {
		float under_arm = smoothstep(0.18, -0.82, v_obj_norm.y);
		contact_ao *= 1.0 - under_arm * 0.26;
	}

	col = mix(deep_shade, col, clamp(0.24 + contact_ao * 0.76, 0.0, 1.0));

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	// Velvety matte-satin roughness (0.48..0.72) -> NEVER glossy latex plastic!
	ROUGHNESS = clamp(eff_rough + (subtle_zone - 0.5) * 0.09 + (micro - 0.5) * 0.05, 0.34, 0.84);
	METALLIC = eff_metal;
	SPECULAR = mix(0.20, 0.52, eff_metal);
	AO = clamp(contact_ao, 0.36, 1.0);
	if (length(emit_col) > 0.001) {
		EMISSION = emit_col;
	}
}

void light() {
	vec3 N = normalize(NORMAL);
	vec3 L = normalize(LIGHT);
	vec3 V = normalize(VIEW);
	vec3 H = normalize(L + V);

	float NdotL = dot(N, L);
	float NdotV = max(dot(N, V), 0.001);
	float NdotH = max(dot(N, H), 0.0);

	// 1. Sculpted 3D volume roll-off with lush deep shadow_tint_color core (zero flat chalkiness, zero latex glare!)
	float raw_lambert = max(NdotL, 0.0);
	float half_l = clamp(NdotL * 0.5 + 0.5, 0.0, 1.0);
	float core_shadow = smoothstep(0.18, 0.80, half_l);
	vec3 rich_shade = mix(shadow_tint_color.rgb * 0.85, ALBEDO, core_shadow);
	float sculpted_diff = pow(raw_lambert, 0.92) * 0.96;

	// 2. Warm Chromatic Subsurface Scattering along terminator (lush collectible depth!)
	float terminator = exp(-pow((NdotL - 0.08) / 0.34, 2.0));
	vec3 deep_sat = mix(shadow_tint_color.rgb * 1.25, boost_chroma(pow(max(ALBEDO, vec3(0.005)), vec3(1.22)), 1.26), 0.50);
	vec3 sss_contrib = deep_sat * terminator * sss_strength * 0.46;

	// 3. Broad Silky-Satin Softbox Roll (ZERO circular balloon glare: wide velvety lobe tinted 75% by pigment!)
	float eff_r = clamp(ROUGHNESS, 0.48, 0.84);
	float a = eff_r * eff_r;
	float a2 = a * a;
	float denom = (NdotH * NdotH) * (a2 - 1.0) + 1.0;
	float D = a2 / max(3.14159265 * denom * denom, 0.001);
	float fresnel = 0.03 + 0.97 * pow(1.0 - max(dot(H, V), 0.0), 4.5);
	float satin_spec = min(D * 0.12, 0.14) * (0.45 + 0.55 * fresnel) * smoothstep(0.06, 0.55, NdotL);
	vec3 spec_col = mix(vec3(1.0, 0.98, 0.94), ALBEDO * 1.18, 0.76);

	// 4. Tactile Velvet Peach-Fuzz Rim Lift + Outer Contour Volume Contrast
	float grazing = pow(1.0 - NdotV, 2.85);
	float rim_mask = grazing * (0.18 + 0.82 * half_l);
	vec3 rim_col = mix(ALBEDO * 1.22, vec3(1.0, 0.98, 0.94), 0.20);

	vec3 light_col = LIGHT_COLOR * ATTENUATION;
	// Modulate diffuse cleanly so shadowed hemisphere plunges into lush deep shadow_tint_color!
	DIFFUSE_LIGHT += (rich_shade / max(ALBEDO, vec3(0.04))) * sculpted_diff * light_col / 3.14159265;
	SPECULAR_LIGHT += (deep_sat * (1.0 - core_shadow) * 0.10 + sss_contrib + spec_col * satin_spec * 0.24 + rim_col * rim_mask * (sheen_strength * 0.78)) * light_col / 3.14159265;
}
