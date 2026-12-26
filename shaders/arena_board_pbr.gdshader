shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// ==============================================================================
// MAWA RIVALS — 6-THEME ADVANCED PBR ARENA BOARD SHADER (VULKAN FORWARD+ / SSR)
// board_theme:
//   0 = Ciel Éternel      : Polished Veined Marble + Carved Gilded Temple Corners
//   1 = Mont Volcanique   : Charred Fractured Basalt + Glowing Magma Micro-Cracks
//   2 = Neo-Metropolis    : Segmented Brushed Cyber-Metal Plates + Corner Bolts + Neon Traces
//   3 = Royaume Glacé     : Mirror-Slick Crystalline Glacier Ice + Frosted Snow Grooves
//   4 = Jungle Royale     : Ancient Mayan Carved Sandstone + Creeping Emerald Moss Seams
//   5 = Arène Galactique  : Obsidian-Titanium Alloy + Etched Hexagonal Starlight Grid
// Strict fwidth() Nyquist filtering -> ZERO shimmering / crawling at every angle!
// ==============================================================================

uniform vec4 albedo_color : source_color = vec4(0.32, 0.28, 0.46, 1.0);
uniform vec4 vein_color : source_color = vec4(0.22, 0.18, 0.34, 1.0);
uniform vec4 theme_accent : source_color = vec4(0.96, 0.78, 0.24, 1.0);
uniform int board_theme = 0;
uniform float base_roughness : hint_range(0.12, 0.92) = 0.46;
uniform float metallic_val : hint_range(0.0, 0.9) = 0.04;
uniform float tile_half_size = 0.49;
uniform float bevel_ao_strength : hint_range(0.0, 0.70) = 0.40;
uniform float grain_scale = 18.0;
uniform float relief_strength : hint_range(0.0, 0.18) = 0.036;
uniform float emission_strength : hint_range(0.0, 1.5) = 0.0;

varying vec3 v_world_pos;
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

float fbm3_filtered(vec3 p, float fw) {
	float v = 0.0;
	float wsum = 0.0;
	float a = 0.58;
	float freq = 1.0;
	for (int i = 0; i < 3; i++) {
		float nf = nyquist_fade(fw, freq);
		v += a * mix(0.5, vnoise3(p * freq), nf);
		wsum += a;
		p += vec3(11.3, 23.7, 37.1);
		freq *= 2.02;
		a *= 0.48;
	}
	return v / max(wsum, 0.001);
}

// Crisp hexagonal distance for Galactic Starship Deck (board_theme == 5)
float hex_edge(vec2 p) {
	p = abs(p);
	float c = dot(p, normalize(vec2(1.0, 1.73205)));
	return max(c, p.x);
}

void vertex() {
	v_obj_pos = VERTEX;
	v_obj_norm = normalize(NORMAL);
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 wp = v_world_pos;
	float fw_w = length(fwidth(wp));

	float macro_n = fbm3_filtered(wp * 1.35, fw_w * 1.35);
	float w_grain = nyquist_fade(fw_w, grain_scale);
	float fine_n = mix(0.5, vnoise3(wp * grain_scale), w_grain);
	float vein_w = nyquist_fade(fw_w, 3.2);
	float vein = mix(0.5, smoothstep(0.42, 0.58, sin(wp.x * 2.1 + wp.z * 1.6 + macro_n * 4.8) * 0.5 + 0.5), vein_w);

	if (w_grain > 0.03) {
		float eps = max(0.012, fw_w * 0.70);
		float h0 = vnoise3(wp * grain_scale);
		float hx = vnoise3((wp + vec3(eps, 0.0, 0.0)) * grain_scale);
		float hz = vnoise3((wp + vec3(0.0, 0.0, eps)) * grain_scale);
		vec3 grad_w = clamp(vec3(hx - h0, 0.0, hz - h0) / eps, vec3(-12.0), vec3(12.0));
		vec3 world_n = normalize(mat3(MODEL_MATRIX) * v_obj_norm);
		grad_w -= world_n * dot(grad_w, world_n);
		vec3 pert_view = normalize((VIEW_MATRIX * vec4(normalize(world_n - grad_w * (relief_strength * 0.032 * w_grain)), 0.0)).xyz);
		NORMAL = normalize(mix(NORMAL, pert_view, 0.52 * w_grain));
	}

	vec3 col = mix(albedo_color.rgb, vein_color.rgb, (1.0 - vein) * 0.32 + (macro_n - 0.5) * 0.22);
	col *= 0.94 + (fine_n - 0.5) * 0.10;

	float rough = base_roughness + (macro_n - 0.5) * 0.18 + (fine_n - 0.5) * 0.08;
	float metal = metallic_val;
	vec3 theme_emit = vec3(0.0);

	float is_top = smoothstep(0.86, 0.98, v_obj_norm.y);
	float is_bevel = smoothstep(0.18, 0.55, v_obj_norm.y) * (1.0 - is_top);
	float is_side = 1.0 - smoothstep(0.15, 0.52, v_obj_norm.y);

	col = mix(col, min(col * 1.28 + vec3(0.065), vec3(1.0)), is_bevel * 0.58);
	col *= 1.0 - is_side * 0.34;

	float edge_ao = 1.0;
	if (bevel_ao_strength > 0.01 && tile_half_size > 0.05) {
		vec2 norm_xz = abs(v_obj_pos.xz) / tile_half_size;
		float edge_d = max(norm_xz.x, norm_xz.y);
		float corner_d = min(norm_xz.x, norm_xz.y);
		float fw_e = max(fwidth(edge_d), 0.012);

		float inset_groove = exp(-pow((edge_d - 0.80) / max(0.026, fw_e * 1.40), 2.0)) * is_top;
		float corner_notch = smoothstep(0.75, 0.92, edge_d) * smoothstep(0.75, 0.92, corner_d) * is_top;
		float bevel_catch = smoothstep(0.84, 0.94, edge_d) * (1.0 - smoothstep(0.95, 1.02, edge_d)) * smoothstep(0.28, 0.95, v_obj_norm.y);
		float side_shadow = is_side * smoothstep(0.12, -0.14, v_obj_pos.y);

		// --- THEME-SPECIFIC ADVANCED SURFACE ARCHITECTURE ---
		if (board_theme == 0) {
			// CIEL ÉTERNEL: Sculpted pearl-ivory & royal-indigo marble + gleaming gold inlays!
			col = mix(col, min(col * 1.12 + vec3(0.05), vec3(1.0)), vein * 0.24);
			col = mix(col, theme_accent.rgb * 1.08, corner_notch * 0.78);
			theme_emit += theme_accent.rgb * (corner_notch * 0.28 + inset_groove * 0.08);
			metal = mix(metal, 0.82, corner_notch * 0.72);
			rough = mix(rough, 0.22, corner_notch * 0.72);
		} else if (board_theme == 1) {
			// MONT VOLCANIQUE: Sculpted Ash-Slate Basalt with crisp micro-stone chisel grain & delicate molten-amber hairlines (ZERO red wash!)
			float crack_n = abs(vnoise3(wp * 4.6 + vec3(macro_n * 1.8)) - 0.5);
			float crack_mask = (1.0 - smoothstep(0.006, 0.028, crack_n)) * nyquist_fade(fw_w, 5.0) * is_top;
			float magma_pulse = 0.82 + 0.18 * sin(TIME * 2.2 + wp.x * 0.9 + wp.z * 0.7);
			// Crisp carved stone groove with ONLY subtle molten-gold accent in deep hairlines!
			col *= 0.94 + (macro_n - 0.5) * 0.22;
			col = mix(col, vec3(0.95, 0.58, 0.14), crack_mask * 0.52);
			col = mix(col, vec3(0.88, 0.62, 0.22), corner_notch * 0.45);
			theme_emit += vec3(1.0, 0.56, 0.10) * (crack_mask * 0.55 + inset_groove * 0.14) * magma_pulse;
			metal = mix(metal, 0.42, corner_notch * 0.55);
			rough = clamp(rough + 0.14 - crack_mask * 0.25, 0.28, 0.88);
		} else if (board_theme == 2) {
			// NEO-METROPOLIS: Brushed Titanium-Graphite plates + metallic bolts + crisp cyan circuit traces!
			float brush = mix(0.5, vnoise3(vec3(wp.x * 30.0, wp.y * 4.0, wp.z * 4.5)), nyquist_fade(fw_w, 24.0));
			col *= 0.92 + brush * 0.18;
			vec2 bolt_d = abs(norm_xz - vec2(0.68, 0.68));
			float bolt = (1.0 - smoothstep(0.042, 0.070, length(bolt_d))) * is_top;
			float diag_seam = exp(-pow(abs(v_obj_pos.x - v_obj_pos.z) / max(0.015, fw_w * 1.5), 2.0)) * step(edge_d, 0.78) * is_top;
			col = mix(col, vec3(0.88, 0.94, 1.0), bolt * 0.62);
			col *= 1.0 - diag_seam * 0.24;
			theme_emit += theme_accent.rgb * (inset_groove * 0.72 + corner_notch * 0.40);
			metal = clamp(0.52 + bolt * 0.34 - inset_groove * 0.30, 0.14, 0.88);
			rough = clamp(0.24 + (macro_n - 0.5) * 0.16 + diag_seam * 0.22, 0.16, 0.54);
		} else if (board_theme == 3) {
			// ROYAUME GLACÉ: Alabaster frosted ice + sapphire crystal facets & clean delicate frost grooves!
			float ice_crack = (1.0 - smoothstep(0.008, 0.040, abs(vnoise3(wp * 5.4) - 0.5))) * nyquist_fade(fw_w, 5.4) * is_top;
			float frost = clamp(inset_groove * 0.85 + corner_notch * 0.70, 0.0, 1.0);
			col = mix(col, vec3(0.88, 0.98, 1.0), frost * 0.56 + ice_crack * 0.42);
			theme_emit += vec3(0.28, 0.92, 1.0) * (ice_crack * 0.34 + inset_groove * 0.18);
			rough = mix(0.16 + (macro_n - 0.5) * 0.12, 0.72, frost);
			metal = 0.08 * (1.0 - frost);
		} else if (board_theme == 4) {
			// JUNGLE ROYALE: Sun-kissed Mayan sandstone + rich emerald moss crevices & gilded temple corners!
			float moss_patch = smoothstep(0.46, 0.76, macro_n + inset_groove * 0.50 + corner_notch * 0.60) * is_top;
			float moss_ring = clamp((inset_groove * 0.90 + corner_notch * 0.80) * (0.45 + macro_n * 0.75), 0.0, 1.0);
			col = mix(col, vec3(0.14, 0.58, 0.22), moss_ring * 0.68 + moss_patch * 0.14);
			col = mix(col, theme_accent.rgb, corner_notch * 0.38);
			theme_emit += theme_accent.rgb * corner_notch * 0.22;
			rough = clamp(rough + 0.14 + moss_ring * 0.10, 0.46, 0.88);
		} else {
			// ARÈNE GALACTIQUE: Sleek titanium-indigo alloy + crisp etched cyan hexagonal starlight deck!
			vec2 hp = v_obj_pos.xz * 4.2;
			vec2 hgrid = fract(hp) - 0.5;
			float hex_line = smoothstep(0.40, 0.48, hex_edge(hgrid)) * nyquist_fade(fw_w, 5.5) * is_top;
			col = mix(col, theme_accent.rgb, hex_line * 0.30);
			theme_emit += theme_accent.rgb * (inset_groove * 0.58 + hex_line * 0.44);
			metal = clamp(0.48 - inset_groove * 0.18, 0.18, 0.78);
			rough = clamp(0.22 + (macro_n - 0.5) * 0.14, 0.15, 0.48);
		}

		col *= 1.0 - inset_groove * 0.22 - corner_notch * 0.08;
		col = mix(col, min(col * 1.24 + vec3(0.05), vec3(1.0)), bevel_catch * 0.44);
		edge_ao *= 1.0 - side_shadow * bevel_ao_strength - inset_groove * 0.24;
	}

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	float aa_rough = clamp(fw_w * 0.38, 0.0, 0.08);
	ROUGHNESS = clamp(rough + aa_rough, 0.14, 0.90);
	METALLIC = clamp(metal, 0.0, 0.92);
	SPECULAR = 0.50;
	AO = clamp(edge_ao * (0.90 + 0.10 * fine_n), 0.32, 1.0);
	vec3 total_emit = theme_emit;
	if (emission_strength > 0.001) {
		total_emit += albedo_color.rgb * emission_strength;
	}
	if (length(total_emit) > 0.001) {
		EMISSION = total_emit;
	}
}
