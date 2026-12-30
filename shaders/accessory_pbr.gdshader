shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

global uniform int mawa_shader_tier;

// ==============================================================================
// MAWA RIVALS — VULKAN FORWARD+ ACCESSORY PBR SHADER (NYQUIST ZERO-SHIMMER!)
// material_class:
//   0 = Velvet / Woven Twill Textile (Royal Cape, Sneaker Uppers, Bandana, Laces)
//   1 = Matte Molded Rubber (Sneaker Soles, Midsoles, Toe Bumper)
//   2 = Satin Leather / Technical Matte Polymer (Headphones, Frames, Brows)
//   3 = Plush Soft Ermine Fur (Royal Cape White Collar)
//   4 = Brushed Satin Cast Metal (Royal Crown Gold, 360 Chain, Bracelets, Trim)
// ==============================================================================

uniform vec4 albedo_color : source_color = vec4(0.95, 0.95, 0.98, 1.0);
uniform int material_class = 0;
uniform float pattern_scale = 95.0;
uniform float relief_strength : hint_range(0.0, 0.25) = 0.052;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;
uniform float roughness_val : hint_range(0.10, 0.98) = 0.72;
uniform float emission_strength : hint_range(0.0, 2.0) = 0.0;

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
	return 1.0 - smoothstep(0.12, 0.36, pixel_footprint * freq);
}

float sample_pattern(vec3 p, float fw) {
	float eff_scale = pattern_scale * 0.68;
	float w_pat = nyquist_fade(fw, eff_scale);
	if (w_pat <= 0.005) {
		return 0.5;
	}
	float val = 0.5;
	if (material_class == 0) {
		vec3 q = p * eff_scale;
		float diag1 = sin((q.x + q.y) * 3.14159) * 0.5 + 0.5;
		float diag2 = sin((q.y - q.z) * 3.14159) * 0.5 + 0.5;
		val = mix(diag1, diag2, 0.5) * 0.55 + vnoise3(q * 0.55) * 0.45;
	} else if (material_class == 1) {
		val = vnoise3(p * eff_scale) * 0.65 + vnoise3(p * eff_scale * 1.6) * 0.35;
	} else if (material_class == 2) {
		val = vnoise3(p * eff_scale * 0.85) * 0.70 + vnoise3(p * eff_scale * 1.5) * 0.30;
	} else if (material_class == 3) {
		val = vnoise3(p * vec3(eff_scale * 0.75, eff_scale * 1.3, eff_scale * 0.75));
	} else {
		float brush = vnoise3(vec3(p.x * eff_scale * 0.18, p.y * eff_scale * 1.5, p.z * eff_scale * 0.18));
		float micro = vnoise3(p * eff_scale * 0.85);
		val = brush * 0.74 + micro * 0.26;
	}
	return mix(0.5, val, w_pat);
}

void vertex() {
	v_obj_pos = VERTEX;
	v_obj_norm = normalize(NORMAL);
}

void fragment() {
	vec3 p = v_obj_pos;
	float fw = length(fwidth(p));
	float eff_scale = pattern_scale * 0.68;
	float w_pat = nyquist_fade(fw, eff_scale);
	float w_broad = nyquist_fade(fw, 8.5);

	float pat = 0.5;
	float broad = 0.5;
	if (mawa_shader_tier >= 1) {
		pat = sample_pattern(p, fw);
		broad = mix(0.5, vnoise3(p * 8.5), w_broad);
	}

	// Nyquist-filtered normal micro-relief on High Quality tier -> skips 3 extra 3D pattern samples in Performance!
	if (mawa_shader_tier >= 2 && w_pat > 0.03) {
		float eps = max(0.0042, fw * 0.65);
		float hx = sample_pattern(p + vec3(eps, 0.0, 0.0), fw);
		float hy = sample_pattern(p + vec3(0.0, eps, 0.0), fw);
		float hz = sample_pattern(p + vec3(0.0, 0.0, eps), fw);
		vec3 grad_obj = clamp(vec3(hx - pat, hy - pat, hz - pat) / eps, vec3(-24.0), vec3(24.0));
		grad_obj -= v_obj_norm * dot(grad_obj, v_obj_norm);
		vec3 pert_obj = normalize(v_obj_norm - grad_obj * (relief_strength * 0.022 * w_pat));
		vec3 pert_view = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * pert_obj, 0.0)).xyz);
		NORMAL = normalize(mix(NORMAL, pert_view, 0.62 * w_pat));
	}

	vec3 col = albedo_color.rgb;
	if (material_class == 0) {
		col *= 0.95 + pat * 0.08 + (broad - 0.5) * 0.035;
		ROUGHNESS = clamp(roughness_val + (pat - 0.5) * 0.08, 0.68, 0.94);
		METALLIC = 0.0;
		SPECULAR = 0.14;
	} else if (material_class == 1) {
		col *= 0.96 + pat * 0.055;
		ROUGHNESS = clamp(roughness_val + (pat - 0.5) * 0.07, 0.68, 0.92);
		METALLIC = 0.0;
		SPECULAR = 0.14;
	} else if (material_class == 2) {
		col *= 0.95 + pat * 0.075;
		ROUGHNESS = clamp(roughness_val + (broad - 0.5) * 0.09 + (pat - 0.5) * 0.05, 0.38, 0.74);
		METALLIC = metallic_val;
		SPECULAR = 0.24;
	} else if (material_class == 3) {
		col *= 0.95 + pat * 0.075;
		ROUGHNESS = 0.92;
		METALLIC = 0.0;
		SPECULAR = 0.06;
	} else {
		// Brushed cast satin metal (smooth sheen, anti-aliased roughness!)
		col *= 0.96 + pat * 0.08;
		float aa_rough_floor = clamp(fw * 14.0, 0.0, 0.14);
		ROUGHNESS = clamp(roughness_val + aa_rough_floor + (pat - 0.5) * 0.08 + (broad - 0.5) * 0.04, 0.24, 0.48);
		METALLIC = clamp(metallic_val, 0.80, 0.95);
		SPECULAR = 0.52;
	}

	// Integrate baked BVH raytraced AO (COLOR.r = 1.0 on meshes without COLOR_0 -> 100% backwards-compatible with Pawn3D!)
	float baked_ao = clamp(COLOR.r, 0.30, 1.0);
	ALBEDO = clamp(col * (0.54 + 0.46 * baked_ao), vec3(0.0), vec3(1.0));
	AO = clamp(baked_ao * (0.82 + 0.18 * smoothstep(-0.80, 0.58, v_obj_norm.y)) - (1.0 - pat) * 0.06, 0.30, 1.0);
	if (emission_strength > 0.001) {
		EMISSION = albedo_color.rgb * emission_strength;
	}
}
