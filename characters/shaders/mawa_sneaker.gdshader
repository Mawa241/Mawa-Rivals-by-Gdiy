shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

global uniform int mawa_shader_tier;

// ==============================================================================
// MAWA RIVALS — AAA MULTI-ZONE HIGH-TOP SNEAKER PBR SHADER (v2 — ZERO PLASTIC!)
// Real Nyquist-safe tactile micro-relief per zone:
//   R > 0.35 -> Pebbled Satin Leather Upper (micro-pebble normal grain)
//   G > 0.35 -> Angular 'V' Side Stripe & Collar (stitched leather OR brushed cast gold)
//   B > 0.35 -> Woven Canvas Tongue, Laces & Matte Rubber Toe Cap
//   RGB == 0 -> Matte Molded Vulcanized Rubber Cupsole + crisp midsole foxing line
// ==============================================================================

uniform vec4 upper_color : source_color = vec4(0.0, 0.482, 1.0, 1.0);
uniform vec4 stripe_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 laces_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 sole_color : source_color = vec4(0.95, 0.95, 0.96, 1.0);
uniform float stripe_metallic : hint_range(0.0, 0.95) = 0.0;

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

void vertex() {
	v_obj_pos = VERTEX;
	v_obj_norm = normalize(NORMAL);
}

void fragment() {
	vec3 p = v_obj_pos;
	float fw = length(fwidth(p));
	float grain = 0.5;
	float broad = 0.5;
	float tier_rough_comp = 0.0;

	if (mawa_shader_tier >= 2) {
		float w_pat = nyquist_fade(fw, 72.0);
		grain = mix(0.5, vnoise3(p * 72.0), w_pat);
		broad = mix(0.5, vnoise3(p * 14.0), nyquist_fade(fw, 14.0));

		if (w_pat > 0.03) {
			float eps = max(0.004, fw * 0.65);
			float hx = vnoise3((p + vec3(eps, 0.0, 0.0)) * 72.0);
			float hy = vnoise3((p + vec3(0.0, eps, 0.0)) * 72.0);
			float hz = vnoise3((p + vec3(0.0, 0.0, eps)) * 72.0);
			vec3 grad_obj = clamp(vec3(hx - grain, hy - grain, hz - grain) / eps, vec3(-22.0), vec3(22.0));
			grad_obj -= v_obj_norm * dot(grad_obj, v_obj_norm);
			vec3 pert_obj = normalize(v_obj_norm - grad_obj * (0.0020 * w_pat));
			vec3 pert_view = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * pert_obj, 0.0)).xyz);
			NORMAL = normalize(mix(NORMAL, pert_view, 0.60 * w_pat));
		}
	} else if (mawa_shader_tier == 1) {
		broad = mix(0.5, vnoise3(p * 14.0), nyquist_fade(fw, 14.0));
		tier_rough_comp = 0.025;
	} else {
		tier_rough_comp = 0.032;
	}

	vec3 z = COLOR.rgb;
	vec3 col = sole_color.rgb;
	float rough = 0.84;
	float metal = 0.0;
	float spec = 0.12;

	if (z.r >= z.g && z.r >= z.b && z.r > 0.35) {
		// Pebbled Satin Leather Sneaker Upper + Razor-Sharp Analytical SDF Angular 'V' Side Stripe (8K crisp!)
		// Note: Godot Y-up maps Blender (x, y, z) -> Godot (x, z, -y); front toe is +Z, heel is -Z!
		float side_mask = smoothstep(0.068, 0.088, abs(p.x)) * smoothstep(-0.105, -0.082, p.z) * (1.0 - smoothstep(0.085, 0.112, p.z)) * smoothstep(0.062, 0.072, p.y) * (1.0 - smoothstep(0.168, 0.182, p.y));
		float y_v = 0.082 + abs(p.z - 0.024) * 0.68;
		float v_dist = abs(p.y - y_v);
		float aa_w = max(0.0025, fw * 1.35);
		float v_mask = side_mask * (1.0 - smoothstep(0.014 - aa_w, 0.014 + aa_w, v_dist));

		vec3 leather_col = upper_color.rgb * (0.94 + grain * 0.08 + (broad - 0.5) * 0.04);
		vec3 stripe_c = stripe_color.rgb * (0.95 + grain * 0.08);
		col = mix(leather_col, stripe_c, v_mask);
		rough = mix(clamp(0.58 + (grain - 0.5) * 0.10, 0.48, 0.72), mix(0.54, 0.26, stripe_metallic), v_mask);
		metal = mix(0.02, stripe_metallic, v_mask);
		spec = mix(0.20, mix(0.20, 0.48, stripe_metallic), v_mask);
	} else if (z.g >= z.r && z.g >= z.b && z.g > 0.35) {
		// Angular V-Stripe & Ankle Collar Trim
		col = stripe_color.rgb * (0.95 + grain * 0.08);
		rough = mix(0.56, 0.28, stripe_metallic);
		metal = stripe_metallic;
		spec = mix(0.20, 0.48, stripe_metallic);
	} else if (z.b >= z.r && z.b >= z.g && z.b > 0.35) {
		// Matte Woven Canvas Laces & Molded Rubber Toe Cap (NO shiny porcelain look!)
		col = laces_color.rgb * (0.93 + grain * 0.06);
		rough = 0.80;
		metal = 0.0;
		spec = 0.12;
	} else {
		// Matte Vulcanized Rubber Cupsole + subtle foxing tread groove!
		float tread = smoothstep(0.012, 0.024, p.y);
		float foxing = 1.0 - 0.12 * exp(-pow((p.y - 0.052) / 0.006, 2.0));
		col = mix(sole_color.rgb * 0.74, sole_color.rgb * 0.94, tread) * foxing * (0.96 + grain * 0.05);
		rough = 0.86;
		metal = 0.0;
		spec = 0.10;
	}

	// Combine TRUE BAKED BVH RAYTRACED SNEAKER AO (COLOR.a — laces, eyelets, sole creases!) with ground contact AO
	float baked_ao = clamp(COLOR.a, 0.32, 1.0);
	float ao = clamp(baked_ao * (0.84 + 0.16 * smoothstep(-0.6, 0.7, v_obj_norm.y)) - (1.0 - smoothstep(0.0, 0.045, p.y)) * 0.16, 0.32, 1.0);
	ALBEDO = clamp(col * (0.46 + 0.54 * baked_ao), vec3(0.0), vec3(1.0));
	ROUGHNESS = clamp(rough + tier_rough_comp + (1.0 - baked_ao) * 0.12, 0.22, 0.94);
	METALLIC = metal;
	SPECULAR = spec;
	AO = ao;
	AO_LIGHT_AFFECT = (mawa_shader_tier >= 2) ? 0.35 : 0.52;
}
