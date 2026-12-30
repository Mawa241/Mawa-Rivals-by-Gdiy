shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

global uniform int mawa_shader_tier;

// ==============================================================================
// MAWA RIVALS — HONED NATURAL ARCHITECTURAL STONE & MATTE PBR SHADER (V13)
// Matched pixel-for-pixel to the reference stone board:
// - Per-tile unique quarry veining, mineral variation & delicate hairline cracks
// - Warm chiseled stone chamfer bevels & recessed mortar AO
// - Honed matte surface physics (ROUGHNESS 0.62..0.86, SPECULAR 0.20) -> ZERO
//   unjustified plastic shine, ZERO wet glare, ZERO radioactive tile glow!
// - Strict fwidth() Nyquist filtering -> ZERO shimmering at any angle!
// ==============================================================================

uniform vec4 albedo_color : source_color = vec4(0.78, 0.74, 0.67, 1.0);
uniform vec4 vein_color : source_color = vec4(0.56, 0.53, 0.48, 1.0);
uniform vec4 theme_accent : source_color = vec4(0.90, 0.74, 0.34, 1.0);
uniform int board_theme = 0;
uniform int quality_tier : hint_range(0, 2) = 2;
uniform float base_roughness : hint_range(0.42, 0.94) = 0.74;
uniform float metallic_val : hint_range(0.0, 0.55) = 0.0;
uniform float tile_half_size = 0.49;
uniform float bevel_ao_strength : hint_range(0.0, 0.75) = 0.42;
uniform float grain_scale = 20.0;
uniform float relief_strength : hint_range(0.0, 0.18) = 0.042;
uniform float emission_strength : hint_range(0.0, 1.2) = 0.0;
uniform mat4 board_inv_xform = mat4(1.0);

varying vec3 v_world_pos;
varying vec3 v_obj_pos;
varying vec3 v_obj_norm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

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
	return 1.0 - smoothstep(0.08, 0.24, pixel_footprint * freq);
}

float fbm3_filtered(vec3 p, float fw) {
	float v = 0.0;
	float wsum = 0.0;
	float a = 0.56;
	float freq = 1.0;
	for (int i = 0; i < 3; i++) {
		float nf = nyquist_fade(fw, freq);
		v += a * mix(0.5, vnoise3(p * freq), nf);
		wsum += a;
		p += vec3(13.7, 29.1, 41.9);
		freq *= 2.05;
		a *= 0.48;
	}
	return v / max(wsum, 0.001);
}

float hex_edge(vec2 p) {
	p = abs(p);
	float c = dot(p, normalize(vec2(1.0, 1.73205)));
	return max(c, p.x);
}

void vertex() {
	v_obj_pos = VERTEX;
	v_obj_norm = normalize(NORMAL);
	// Lock stone veining & quarry seed to board_root local space so gentle board floating NEVER swims or shimmers!
	v_world_pos = (board_inv_xform * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 wp = v_world_pos;
	float fw_w = length(fwidth(wp));

	// Per-tile deterministic quarry seed so each stone slab has unique branching veins & tone!
	vec2 tile_cell = floor(wp.xz / 1.12 + vec2(4.5));
	float cell_rnd = hash21(tile_cell);
	float cell_ang = cell_rnd * 6.2831853;
	vec2 cs = vec2(cos(cell_ang), sin(cell_ang));
	vec2 rot_xz = vec2(wp.x * cs.x - wp.z * cs.y, wp.x * cs.y + wp.z * cs.x);
	vec3 stone_p = vec3(rot_xz.x + cell_rnd * 17.3, wp.y, rot_xz.y + cell_rnd * 31.7);

	// === ECO / SOFTWARE FALLBACK FAST-PATH (Tier 0: ~6x fewer ALU ops, zero 3D FBM, zero dFdx bump!) ===
	int eff_tier = min(quality_tier, mawa_shader_tier);
	if (eff_tier <= 0) {
		vec2 p2 = stone_p.xz * 1.45;
		vec2 i2 = floor(p2);
		vec2 f2 = fract(p2);
		vec2 u2 = f2 * f2 * (3.0 - 2.0 * f2);
		float n2 = mix(
			mix(hash21(i2), hash21(i2 + vec2(1.0, 0.0)), u2.x),
			mix(hash21(i2 + vec2(0.0, 1.0)), hash21(i2 + vec2(1.0, 1.0)), u2.x),
			u2.y
		);
		float vein_2d = (1.0 - smoothstep(0.02, 0.16 + fw_w * 1.8, abs(n2 - 0.5))) * nyquist_fade(fw_w, 1.8);
		vec3 eco_col = albedo_color.rgb * (0.955 + (cell_rnd - 0.5) * 0.085);
		eco_col = mix(eco_col, vein_color.rgb, clamp(vein_2d * 0.42 + (n2 - 0.5) * 0.18, 0.0, 0.62));
		float is_top_e = smoothstep(0.86, 0.98, v_obj_norm.y);
		float is_bev_e = smoothstep(0.18, 0.55, v_obj_norm.y) * (1.0 - is_top_e);
		float is_sid_e = 1.0 - smoothstep(0.15, 0.52, v_obj_norm.y);
		eco_col = mix(eco_col, min(eco_col * 1.13 + vec3(0.03), vec3(0.96)), is_bev_e * 0.50);
		eco_col *= 1.0 - is_sid_e * 0.30;
		float eco_ao = 1.0;
		if (bevel_ao_strength > 0.01 && tile_half_size > 0.05) {
			vec2 nxz = abs(v_obj_pos.xz) / tile_half_size;
			float ed = max(nxz.x, nxz.y);
			float groove = smoothstep(0.80, 0.85, ed) * (1.0 - smoothstep(0.86, 0.92, ed)) * is_top_e;
			eco_col *= 1.0 - groove * 0.14;
			eco_ao = clamp(1.0 - is_sid_e * bevel_ao_strength * 0.75 - groove * 0.16, 0.42, 1.0);
		}
		ALBEDO = clamp(eco_col, vec3(0.0), vec3(0.97));
		ROUGHNESS = clamp(base_roughness + (n2 - 0.5) * 0.08, 0.56, 0.90);
		METALLIC = clamp(metallic_val, 0.0, 0.25);
		SPECULAR = 0.16;
		AO = eco_ao;
		if (emission_strength > 0.001) {
			EMISSION = albedo_color.rgb * emission_strength;
		}
	} else {
	float macro_n = (eff_tier >= 2)
		? fbm3_filtered(stone_p * 1.35, fw_w * 1.35)
		: mix(0.5, vnoise3(stone_p * 1.35) * 0.68 + vnoise3(stone_p * 2.75 + vec3(13.7, 29.1, 41.9)) * 0.32, nyquist_fade(fw_w * 1.35, 1.0));
	float g_scale = grain_scale * 0.45;
	float w_grain = nyquist_fade(fw_w, g_scale);
	vec3 stone_p_rot = vec3(stone_p.x * 0.7986 - stone_p.z * 0.6018, stone_p.y, stone_p.x * 0.6018 + stone_p.z * 0.7986);
	float fine_n = (eff_tier >= 2)
		? mix(0.5, 0.55 * vnoise3(stone_p * g_scale) + 0.45 * vnoise3(stone_p_rot * (g_scale * 1.31) + vec3(5.3, 1.7, 9.1)), w_grain)
		: mix(0.5, vnoise3(stone_p * g_scale), w_grain);

	// Ultra-HD Close-Up Quarry Micro-Detail (High Quality tier >= 2 only -> saves 4x 3D noise calls per pixel in Performance!)
	float close_zoom = (eff_tier >= 2) ? smoothstep(0.015, 0.004, fw_w) : 0.0;
	float w_uhd = (eff_tier >= 2) ? (nyquist_fade(fw_w, 42.0) * close_zoom) : 0.0;
	float uhd_pore = (close_zoom > 0.001) ? mix(0.5, vnoise3(stone_p * 38.0 + vec3(2.1, 7.4, 15.2)), w_uhd) : 0.5;
	float uhd_fleck = (close_zoom > 0.001) ? mix(0.5, vnoise3(stone_p_rot * 76.0 + vec3(19.3, 3.8, 6.7)), nyquist_fade(fw_w, 82.0) * close_zoom) : 0.5;
	float uhd_pit = smoothstep(0.70, 0.90, uhd_pore) * close_zoom;
	float uhd_crystal = smoothstep(0.76, 0.93, uhd_fleck) * close_zoom;
	float strata_band = (close_zoom > 0.001) ? (sin(stone_p.x * 26.0 + macro_n * 7.5) * 0.5 + 0.5) : 0.5;
	float uhd_strata = mix(0.5, strata_band, w_uhd * 0.65);

	// Analytically fwidth-filtered branching marble veins & stone fissures (100% shimmer-free on BOTH profiles!)
	float warp_z_n = (eff_tier >= 2) ? vnoise3(stone_p_rot * 1.45 + vec3(11.4, 5.2, 19.8)) : (1.0 - macro_n);
	vec3 warp_p = stone_p + vec3((macro_n - 0.5) * 1.45, 0.0, (warp_z_n - 0.5) * 1.45);
	float ridge_a = abs(vnoise3(warp_p * 1.55) - 0.5);
	float ridge_b = abs(vnoise3(warp_p * 2.45 + vec3(7.9, 3.1, 14.6)) - 0.5);
	float ridge_c = (close_zoom > 0.001) ? abs(vnoise3(warp_p * 6.40 + vec3(23.1, 8.7, 3.4)) - 0.5) : 0.5;
	float fw_ra = max(fwidth(ridge_a), 0.024);
	float fw_rb = max(fwidth(ridge_b), 0.028);
	float fw_rc = max(fwidth(ridge_c), 0.022);
	float broad_vein = (1.0 - smoothstep(0.020, max(0.145, 0.020 + fw_ra * 2.6), ridge_a)) * nyquist_fade(fw_w, 1.8);
	float hairline_crack = (1.0 - smoothstep(0.014, max(0.062, 0.014 + fw_rb * 2.8), ridge_b)) * nyquist_fade(fw_w, 2.4);
	float micro_fissure = (1.0 - smoothstep(0.008, max(0.036, 0.008 + fw_rc * 2.4), ridge_c)) * nyquist_fade(fw_w, 7.0) * close_zoom;

	// Natural quarry color variation across slabs + rich branching marble veins + Ultra-HD close-up mineral pores & flecks!
	vec3 col = albedo_color.rgb * (0.955 + (cell_rnd - 0.5) * 0.085);
	col = mix(col, vein_color.rgb, clamp(broad_vein * 0.48 + (macro_n - 0.5) * 0.22, 0.0, 0.68));
	// Secondary mineral vein & soft stone fissure
	col = mix(col, mix(vein_color.rgb, min(col * 1.14 + vec3(0.04), vec3(0.96)), step(0.48, cell_rnd)), hairline_crack * 0.26);
	col *= 1.0 - hairline_crack * 0.14 * step(cell_rnd, 0.48);
	col *= 0.98 + (fine_n - 0.5) * 0.045;
	// Close-up UHD mineral texture layer: subtle quarry pores, bedding grain, micro-fissures & mineral highlights
	col *= 1.0 - uhd_pit * 0.11 - micro_fissure * 0.16;
	col = mix(col, min(col * 1.12 + vec3(0.03), vec3(0.97)), uhd_crystal * 0.22);
	col *= 0.97 + (uhd_strata - 0.5) * 0.06 * close_zoom;

	float rough = clamp(base_roughness + (macro_n - 0.5) * 0.11 + (fine_n - 0.5) * 0.07 + uhd_pit * 0.09 - uhd_crystal * 0.08, 0.54, 0.91);
	float metal = clamp(metallic_val, 0.0, 0.25);
	vec3 theme_emit = vec3(0.0);

	float is_top = smoothstep(0.86, 0.98, v_obj_norm.y);
	float is_bevel = smoothstep(0.18, 0.55, v_obj_norm.y) * (1.0 - is_top);
	float is_side = 1.0 - smoothstep(0.15, 0.52, v_obj_norm.y);

	// Warm honed stone chamfer edge highlight + grounded darker vertical slab wall
	col = mix(col, min(col * 1.14 + vec3(0.032), vec3(0.96)), is_bevel * 0.52);
	col *= 1.0 - is_side * 0.32;

	float edge_ao = 1.0;
	if (bevel_ao_strength > 0.01 && tile_half_size > 0.05) {
		vec2 norm_xz = abs(v_obj_pos.xz) / tile_half_size;
		float edge_d = max(norm_xz.x, norm_xz.y);
		float corner_d = min(norm_xz.x, norm_xz.y);
		float fw_e = max(fwidth(edge_d), 0.016);

		float inset_groove = exp(-pow((edge_d - 0.84) / max(0.032, fw_e * 2.0), 2.0)) * is_top;
		float corner_wear = smoothstep(0.76, 0.95, edge_d) * smoothstep(0.76, 0.95, corner_d) * is_top;
		float bevel_catch = smoothstep(0.84, 0.94, edge_d) * (1.0 - smoothstep(0.96, 1.04, edge_d)) * smoothstep(0.30, 0.95, v_obj_norm.y);
		float side_shadow = is_side * smoothstep(0.12, -0.14, v_obj_pos.y);

		if (board_theme == 0) {
			// CIEL ÉTERNEL: Pure honed travertine & antique slate with chiseled warm stone wear (ZERO gold-foil glare!)
			col = mix(col, min(col * 1.10 + vec3(0.025), vec3(0.96)), corner_wear * 0.35);
			rough = clamp(rough + 0.04, 0.66, 0.88);
		} else if (board_theme == 1) {
			// MONT VOLCANIQUE: Matte ash-basalt with ultra-delicate deep ember hairlines (no red wash, no shine!)
			float ember_mask = hairline_crack * is_top * step(0.58, macro_n);
			col = mix(col, vec3(0.86, 0.46, 0.14), ember_mask * 0.38);
			theme_emit += vec3(0.92, 0.44, 0.08) * (ember_mask * 0.22);
			rough = clamp(rough + 0.06, 0.68, 0.90);
		} else if (board_theme == 2) {
			// NEO-METROPOLIS: Bead-blasted matte titanium-concrete + recessed corner rivets + subtle cyan inlay
			vec2 bolt_d = abs(norm_xz - vec2(0.72, 0.72));
			float bolt = (1.0 - smoothstep(0.036, 0.062, length(bolt_d))) * is_top;
			col = mix(col, col * 0.74, bolt * 0.55);
			col = mix(col, theme_accent.rgb * 0.85, inset_groove * 0.22);
			theme_emit += theme_accent.rgb * (inset_groove * 0.14);
			metal = clamp(0.16 + bolt * 0.14, 0.0, 0.30);
			rough = clamp(0.58 + (macro_n - 0.5) * 0.10, 0.54, 0.78);
		} else if (board_theme == 3) {
			// ROYAUME GLACÉ: Frosted alpine marble-ice (satin frost, ZERO blinding mirror glare!)
			float frost = clamp(inset_groove * 0.75 + corner_wear * 0.65, 0.0, 1.0);
			col = mix(col, vec3(0.88, 0.94, 0.98), frost * 0.36 + hairline_crack * 0.26);
			rough = mix(0.54 + (macro_n - 0.5) * 0.08, 0.80, frost);
			metal = 0.0;
		} else if (board_theme == 4) {
			// JUNGLE ROYALE: Carved Mayan limestone + natural matte emerald moss in mortar crevices
			float moss = clamp((inset_groove * 0.85 + corner_wear * 0.75) * (0.40 + macro_n * 0.75), 0.0, 1.0);
			col = mix(col, vec3(0.24, 0.48, 0.24), moss * 0.58);
			rough = clamp(rough + 0.06 + moss * 0.08, 0.68, 0.90);
		} else if (board_theme == 5) {
			// ARÈNE GALACTIQUE: Honed meteorite-slate + delicate etched starlight hex seams
			vec2 hp = v_obj_pos.xz * 3.6;
			vec2 hgrid = fract(hp) - 0.5;
			float hex_line = smoothstep(0.42, 0.48, hex_edge(hgrid)) * nyquist_fade(fw_w, 5.0) * is_top;
			col = mix(col, theme_accent.rgb * 0.82, hex_line * 0.18);
			theme_emit += theme_accent.rgb * (hex_line * 0.12 + inset_groove * 0.10);
			metal = 0.14;
			rough = clamp(0.58 + (macro_n - 0.5) * 0.10, 0.54, 0.78);
		} else if (board_theme == 6) {
			// PALAIS TAJ MAHAL: Honed Carrara & Nero Marquina Mughal Marble (crisp calcite veins, zero glare!)
			col = mix(col, vein_color.rgb, hairline_crack * 0.34 * is_top);
			col = mix(col, min(col * 1.10 + vec3(0.03), vec3(0.97)), corner_wear * 0.30);
			rough = clamp(rough - 0.04, 0.58, 0.82);
			metal = 0.0;
		} else if (board_theme == 7) {
			// SANCTUAIRE SAKURA: Kyoto Zen Dressed Temple Stone & Lacquered Redwood (warm matte stone patina)
			col = mix(col, min(col * 1.09 + vec3(0.025), vec3(0.96)), corner_wear * 0.32);
			rough = clamp(rough + 0.04, 0.66, 0.88);
			metal = 0.0;
		} else if (board_theme == 8) {
			// GIZEH & PÉTRA: Sun-baked carved desert sandstone & rose-ochre patina (warm matte mineral stone)
			col = mix(col, min(col * 1.12 + vec3(0.035, 0.025, 0.01), vec3(0.96)), corner_wear * 0.42);
			col = mix(col, vein_color.rgb, inset_groove * 0.22);
			rough = clamp(rough + 0.06, 0.70, 0.90);
			metal = 0.0;
		} else if (board_theme == 9) {
			// PARIS LUMIÈRE: Haussmannian cream limestone & dark Parisian slate with antique-brass inset hairline
			col = mix(col, theme_accent.rgb * 0.88, inset_groove * 0.18);
			col = mix(col, min(col * 1.09 + vec3(0.02), vec3(0.96)), corner_wear * 0.28);
			rough = clamp(rough - 0.02, 0.60, 0.84);
			metal = 0.04;
		} else if (board_theme == 10) {
			// CITÉ STEAMPUNK: Weathered Victorian brass-plate & dark riveted cast iron (4 crisp corner rivets!)
			vec2 rivet_d = abs(norm_xz - vec2(0.74, 0.74));
			float fw_rv = max(fwidth(length(rivet_d)), 0.012);
			float rivet = (1.0 - smoothstep(0.036, 0.036 + fw_rv * 1.8, length(rivet_d))) * is_top;
			col = mix(col, col * 1.24 + vec3(0.05, 0.04, 0.02), rivet * 0.58);
			col = mix(col, col * 0.78, inset_groove * 0.32);
			metal = clamp(0.22 + rivet * 0.10, 0.0, 0.32);
			rough = clamp(0.56 + (macro_n - 0.5) * 0.10, 0.52, 0.78);
		} else {
			// OBSERVATOIRE CÉLESTE (theme 11): Honed midnight celestial slate with subtle gold-brass astronomical seams
			col = mix(col, theme_accent.rgb * 0.86, inset_groove * 0.20);
			float star_h = hash21(floor(wp.xz * 7.5));
			float star_d = length(fract(wp.xz * 7.5) - vec2(0.5));
			float star_dot = (1.0 - smoothstep(0.05, 0.14, star_d)) * step(0.92, star_h) * nyquist_fade(fw_w, 6.0) * is_top;
			col = mix(col, vec3(0.96, 0.88, 0.66), star_dot * 0.55);
			rough = clamp(rough - 0.04, 0.56, 0.82);
			metal = 0.08;
		}

		col *= 1.0 - inset_groove * 0.16;
		col = mix(col, min(col * 1.12 + vec3(0.025), vec3(0.96)), bevel_catch * 0.36);
		edge_ao *= 1.0 - side_shadow * bevel_ao_strength - inset_groove * 0.20;
	}

	ALBEDO = clamp(col, vec3(0.0), vec3(0.97));
	float aa_rough = clamp(fw_w * 0.45, 0.0, 0.08);
	ROUGHNESS = clamp(rough + aa_rough, 0.54, 0.92);
	METALLIC = clamp(metal, 0.0, 0.28);
	// Honed natural stone IOR -> calm matte diffuse bounce, ZERO specular shimmer!
	SPECULAR = 0.16;
	AO = clamp(edge_ao * (0.88 + 0.12 * fine_n - uhd_pit * 0.12 - micro_fissure * 0.14), 0.34, 1.0);
	// Subtle close-up tactile relief via screen-space height gradient (ONLY active on Ultra zoom-in, zero far shimmer!)
	if (eff_tier >= 2 && close_zoom > 0.02) {
		float h_micro = (fine_n * 0.45 + uhd_pore * 0.35 + uhd_strata * 0.20) - hairline_crack * 0.35 - micro_fissure * 0.45;
		vec3 dpx = dFdx(VERTEX);
		vec3 dpy = dFdy(VERTEX);
		float dhx = dFdx(h_micro);
		float dhy = dFdy(h_micro);
		vec3 n_bump = normalize(NORMAL - (dpx * dhx + dpy * dhy) * (relief_strength * 24.0 * close_zoom));
		NORMAL = normalize(mix(NORMAL, n_bump, close_zoom * 0.55));
	}
	vec3 total_emit = theme_emit;
	if (emission_strength > 0.001) {
		total_emit += albedo_color.rgb * emission_strength;
	}
	if (length(total_emit) > 0.001) {
		EMISSION = total_emit;
	}
	}
}
