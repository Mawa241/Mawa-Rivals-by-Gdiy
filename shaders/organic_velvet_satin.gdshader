shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

global uniform int mawa_shader_tier;

// ==============================================================================
// MAWA RIVALS — VIBRANT ORGANIC VELVET SATIN + MODULAR BODY SKIN PBR SHADER
// - Analytical fwidth() Nyquist filtering -> ZERO texture shimmering!
// - Deep jewel-toned chromatic shadows + vivid SSS + clean silhouette rim
// - Zero plastic balloon / latex look: velvety satin micro-relief always intact
// - Supports Planche 06 Skins & Materials (skin_mode 0..8):
//     0 = Classic Organic Velvet Satin
//     1 = Two-Tone Velvet Gradient
//     2 = Satin Cast Metallic (Or, Argent, Chrome Sombre, Platine)
//     3 = Tactical Camouflage Velvet
//     4 = Racing Checker Velvet
//     5 = Neon Cyber Circuit Stripes
//     6 = Cosmic Nebula Starlight (Animated!)
//     7 = Elemental Veins (Magma / Cryo / Volt / Bio)
//     8 = Prism Holographic Satin
// ==============================================================================

uniform vec4 albedo_color : source_color = vec4(0.03, 0.34, 1.0, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.28, 0.86, 1.0, 1.0);
uniform int skin_mode = 0;
uniform float skin_metallic : hint_range(0.0, 0.88) = 0.0;
uniform float skin_emission : hint_range(0.0, 2.2) = 0.0;
uniform float pattern_scale_skin : hint_range(2.0, 20.0) = 6.5;

uniform float satin_roughness : hint_range(0.32, 0.85) = 0.44;
uniform float sheen_strength : hint_range(0.0, 0.65) = 0.30;
uniform float sss_strength : hint_range(0.0, 0.60) = 0.34;
uniform float micro_grain_strength : hint_range(0.0, 0.12) = 0.018;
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

	float w_broad = nyquist_fade(fw, 7.5);
	float subtle_zone = 0.5;
	float micro = 0.5;
	float tier_rough_comp = 0.0;

	if (mawa_shader_tier >= 2) {
		float w_fine = nyquist_fade(fw, 64.0);
		float w_micro = nyquist_fade(fw, 128.0);
		subtle_zone = mix(0.5, vnoise3(p * 7.5), w_broad);
		float fine_n = mix(0.5, vnoise3(p * 64.0), w_fine);
		float micro_n = mix(0.5, vnoise3(p * 128.0 + vec3(7.1, 13.3, 19.7)), w_micro);
		micro = fine_n * 0.68 + micro_n * 0.32;

		// Nyquist-gated silky velvet normal micro-relief (High Quality tier)
		if (w_fine > 0.02) {
			float eps = max(0.0045, fw * 0.65);
			float h0 = vnoise3(p * 64.0);
			float hx = vnoise3((p + vec3(eps, 0.0, 0.0)) * 64.0);
			float hy = vnoise3((p + vec3(0.0, eps, 0.0)) * 64.0);
			float hz = vnoise3((p + vec3(0.0, 0.0, eps)) * 64.0);
			vec3 grad_obj = clamp(vec3(hx - h0, hy - h0, hz - h0) / eps, vec3(-16.0), vec3(16.0));
			grad_obj -= v_obj_norm * dot(grad_obj, v_obj_norm);
			vec3 pert_obj = normalize(v_obj_norm - grad_obj * (micro_grain_strength * 0.022 * w_fine));
			vec3 pert_view = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * pert_obj, 0.0)).xyz);
			NORMAL = normalize(mix(NORMAL, pert_view, 0.56 * w_fine));
		}
	} else if (mawa_shader_tier == 1) {
		subtle_zone = mix(0.5, vnoise3(p * 7.5), w_broad);
		tier_rough_comp = 0.030;
	} else {
		tier_rough_comp = 0.036;
	}

	// Vibrant, richly pigmented mascot surface + Planche 06 modular skin modes!
	vec3 base_col = boost_chroma(albedo_color.rgb, 1.12);
	vec3 sec_col = boost_chroma(secondary_color.rgb, 1.14);
	float rel_y = clamp((p.y - body_center_y) / max(body_radius, 0.1), -1.0, 1.0);
	float eff_rough = satin_roughness;
	float eff_metal = skin_metallic;
	vec3 emit_col = vec3(0.0);

	if (skin_mode == 1) {
		// Two-Tone Velvet Gradient (diagonal satin blend)
		float g_t = clamp((rel_y * 0.65 + p.x * 0.85) * 0.5 + 0.5, 0.0, 1.0);
		base_col = mix(sec_col, base_col, smoothstep(0.10, 0.90, g_t));
	} else if (skin_mode == 2) {
		// Brushed Satin Cast Metal (Gold, Silver, Titanium, Obsidian Satin)
		float brush = mix(0.5, vnoise3(vec3(p.x * 48.0, p.y * 8.0, p.z * 48.0)), nyquist_fade(fw, 32.0));
		base_col = mix(base_col, sec_col, 0.18 + brush * 0.22);
		eff_metal = max(skin_metallic, 0.76);
		eff_rough = clamp(satin_roughness * 0.68 + (brush - 0.5) * 0.10, 0.26, 0.46);
	} else if (skin_mode == 3) {
		// Tactical Camouflage Velvet
		float c1 = vnoise3(p * pattern_scale_skin + vec3(1.2, 3.4, 5.6));
		float c2 = vnoise3(p * (pattern_scale_skin * 1.65) + vec3(9.1, 2.7, 4.3));
		float m1 = smoothstep(0.46, 0.56, c1);
		float m2 = smoothstep(0.54, 0.64, c2);
		vec3 dark_camo = base_col * 0.42;
		base_col = mix(base_col, sec_col, m1 * 0.85);
		base_col = mix(base_col, dark_camo, m2 * 0.72);
		eff_rough = clamp(satin_roughness + 0.08, 0.42, 0.76);
	} else if (skin_mode == 4) {
		// Racing Checker Pattern (Nyquist-safe)
		float w_chk = nyquist_fade(fw, pattern_scale_skin * 1.4);
		vec3 q = floor(p * pattern_scale_skin);
		float chk = mod(q.x + q.y + q.z, 2.0);
		base_col = mix(base_col, mix(base_col, sec_col, chk), w_chk);
	} else if (skin_mode == 5) {
		// Neon Cyber Circuit / Energy Stripes
		float w_str = nyquist_fade(fw, pattern_scale_skin * 2.2);
		float wave_line = abs(sin((p.y * 12.0 + p.x * 6.0 + vnoise3(p * 5.0) * 1.6) * 1.2));
		float circuit = (1.0 - smoothstep(0.03, 0.12, wave_line)) * w_str;
		float pulse = 0.78 + 0.22 * sin(TIME * 3.4 + p.y * 6.0);
		base_col = mix(base_col * 0.84, sec_col, circuit * 0.90);
		emit_col += sec_col * circuit * max(skin_emission, 0.85) * pulse;
	} else if (skin_mode == 6) {
		// Cosmic Starlight Nebula (Animated deep space swirls + twinkling stars!)
		float neb1 = vnoise3(p * 4.8 + vec3(TIME * 0.18, -TIME * 0.12, TIME * 0.08));
		float neb2 = vnoise3(p * 9.2 - vec3(TIME * 0.10, TIME * 0.20, 0.0));
		float swirl = smoothstep(0.32, 0.74, neb1 * 0.65 + neb2 * 0.35);
		vec3 deep_space = base_col * 0.24 + vec3(0.03, 0.01, 0.10);
		base_col = mix(deep_space, mix(base_col, sec_col, neb2), swirl);
		float star_n = vnoise3(p * 34.0 + vec3(0.0, TIME * 0.06, 0.0));
		float stars = smoothstep(0.84, 0.94, star_n) * nyquist_fade(fw, 28.0);
		float twinkle = 0.65 + 0.35 * sin(TIME * 5.0 + p.x * 30.0 + p.y * 23.0);
		emit_col += mix(sec_col, vec3(1.0, 0.98, 0.90), 0.75) * stars * 1.45 * twinkle;
		emit_col += sec_col * swirl * max(skin_emission, 0.34);
	} else if (skin_mode == 7) {
		// Elemental Core (Glowing animated Magma / Ice / Volt / Bio fissures!)
		float n_crk = abs(vnoise3(p * pattern_scale_skin + vec3(0.0, -TIME * 0.28, 0.0)) - 0.5);
		float crack = (1.0 - smoothstep(0.015, 0.085, n_crk)) * nyquist_fade(fw, pattern_scale_skin * 1.5);
		float pulse = 0.76 + 0.24 * sin(TIME * 3.8 + p.y * 5.0);
		base_col = mix(base_col * 0.78, sec_col, crack * 0.92);
		emit_col += sec_col * crack * max(skin_emission, 1.15) * pulse;
	} else if (skin_mode == 8) {
		// Prism Holographic Satin (Iridescent Fresnel velvet shift!)
		float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
		vec3 prism = 0.5 + 0.5 * cos(6.28318 * (ndv * 0.85 + TIME * 0.15 + vec3(0.0, 0.33, 0.67)));
		base_col = mix(base_col, boost_chroma(mix(sec_col, prism, 0.58), 1.25), pow(1.0 - ndv, 1.45) * 0.72);
		emit_col += prism * pow(1.0 - ndv, 2.6) * max(skin_emission, 0.38);
	}

	// Rich jewel-toned shadow depth (vivid hue shift, NEVER muddy grey!)
	vec3 deep_shade = boost_chroma(pow(max(base_col, vec3(0.004)), vec3(1.42)) * 0.60, 1.22);
	vec3 col = base_col * (0.98 + (subtle_zone - 0.5) * 0.045 + (micro - 0.5) * 0.016);

	// Analytical Contact Ambient Occlusion
	float contact_ao = 1.0;
	if (ao_is_limb < 0.5) {
		float under_belly = smoothstep(-0.22, -0.96, rel_y) * smoothstep(0.20, -0.82, v_obj_norm.y);
		contact_ao *= 1.0 - under_belly * 0.38;

		vec3 arm_l = vec3(-0.342, body_center_y - 0.038, 0.012);
		vec3 arm_r = vec3(0.342, body_center_y - 0.038, 0.012);
		float d_arm = min(length(p - arm_l), length(p - arm_r));
		contact_ao *= 1.0 - (1.0 - smoothstep(0.045, 0.160, d_arm)) * 0.32;

		vec3 leg_l = vec3(-0.145, 0.215, 0.0);
		vec3 leg_r = vec3(0.145, 0.215, 0.0);
		float d_leg = min(length(p - leg_l), length(p - leg_r));
		contact_ao *= 1.0 - (1.0 - smoothstep(0.035, 0.145, d_leg)) * 0.34;

		vec3 eye_l = vec3(-0.100, body_center_y + 0.062, 0.345);
		vec3 eye_r = vec3(0.100, body_center_y + 0.062, 0.345);
		float d_eye = min(length(p - eye_l), length(p - eye_r));
		float eye_ring = exp(-pow((d_eye - 0.105) / 0.048, 2.0)) * smoothstep(0.15, 0.55, v_obj_norm.z);
		contact_ao *= 1.0 - eye_ring * 0.16;

		if (ao_crown_amount > 0.01) {
			float crown_band = smoothstep(0.56, 0.90, rel_y) * (1.0 - smoothstep(0.95, 1.06, rel_y));
			contact_ao *= 1.0 - crown_band * 0.34 * ao_crown_amount;
		}
		if (ao_glasses_amount > 0.01) {
			float gl_y = exp(-pow((p.y - (body_center_y + 0.042)) / 0.068, 2.0));
			float gl_x = 1.0 - smoothstep(0.18, 0.29, abs(p.x));
			float gl_front = smoothstep(0.28, 0.72, v_obj_norm.z);
			contact_ao *= 1.0 - gl_y * gl_x * gl_front * 0.26 * ao_glasses_amount;
		}
		if (ao_collar_amount > 0.01) {
			float col_band = exp(-pow((p.y - (body_center_y - 0.155)) / 0.080, 2.0));
			contact_ao *= 1.0 - col_band * 0.26 * ao_collar_amount;
		}
	} else if (ao_is_limb > 1.5) {
		float top_hip = smoothstep(0.01, 0.08, p.y);
		float bot_cuff = smoothstep(-0.02, -0.08, p.y);
		contact_ao *= (1.0 - top_hip * 0.36) * (1.0 - bot_cuff * 0.14);
	} else {
		float under_limb = smoothstep(0.15, -0.85, v_obj_norm.y);
		contact_ao *= 1.0 - under_limb * 0.20;
	}

	col = mix(deep_shade, col, clamp(0.28 + contact_ao * 0.72, 0.0, 1.0));

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	ROUGHNESS = clamp(eff_rough + tier_rough_comp + (subtle_zone - 0.5) * 0.08 + (micro - 0.5) * 0.024, 0.26, 0.78);
	METALLIC = clamp(eff_metal, 0.0, 0.88);
	SPECULAR = mix(0.24, 0.54, eff_metal);
	AO = clamp(contact_ao, 0.38, 1.0);
	AO_LIGHT_AFFECT = (mawa_shader_tier >= 2) ? 0.35 : 0.52;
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

	// 1. Vibrant sculpted 3D volume roll
	float raw_lambert = max(NdotL, 0.0);
	float sculpted_diff = pow(raw_lambert, 0.88) * 0.94;
	float shadow_bounce = (1.0 - smoothstep(-0.45, 0.25, NdotL)) * 0.085;

	// 2. Saturated Chromatic Subsurface Scattering along terminator (electric mascot glow!)
	float terminator = exp(-pow((NdotL - 0.05) / 0.36, 2.0));
	vec3 deep_sat_hue = boost_chroma(pow(max(ALBEDO, vec3(0.005)), vec3(1.22)), 1.28);
	vec3 sss_contrib = deep_sat_hue * terminator * sss_strength * 0.42;

	// 3. Soft studio satin softbox sheen (zero plastic glare, preserves rich pigment!)
	float eff_r = clamp(ROUGHNESS, 0.36, 0.76);
	float a = eff_r * eff_r;
	float a2 = a * a;
	float denom = (NdotH * NdotH) * (a2 - 1.0) + 1.0;
	float D = a2 / max(3.14159265 * denom * denom, 0.001);
	float fresnel = 0.04 + 0.96 * pow(1.0 - max(dot(H, V), 0.0), 4.0);
	float softbox_spec = min(D * 0.16, 0.26) * (0.48 + 0.52 * fresnel) * smoothstep(0.02, 0.50, NdotL);
	vec3 spec_col = mix(vec3(1.0, 0.99, 0.96), ALBEDO * 1.18, 0.68);

	// 4. Electric Fresnel silhouette contour rim (pops explosively on every arena!)
	float grazing = pow(1.0 - NdotV, 3.0);
	float rim_mask = grazing * (0.24 + 0.76 * clamp(NdotL * 0.5 + 0.5, 0.0, 1.0));
	vec3 rim_col = mix(ALBEDO * 1.28, vec3(1.0, 0.99, 0.96), 0.28);

	vec3 light_col = LIGHT_COLOR * ATTENUATION;
	DIFFUSE_LIGHT += vec3(sculpted_diff) * light_col / 3.14159265;
	SPECULAR_LIGHT += (deep_sat_hue * shadow_bounce + sss_contrib + spec_col * softbox_spec * 0.38 + rim_col * rim_mask * (sheen_strength * 0.92)) * light_col / 3.14159265;
}
