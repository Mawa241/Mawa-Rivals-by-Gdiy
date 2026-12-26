shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// ==============================================================================
// MAWA RIVALS — MODULAR THEMED 3D WALL PBR SHADER (ZERO-SHIMMER ANALYTICAL AA)
// wall_style:
//   0 = Royal / Classic Ashlar Masonry (Ciel Éternel — Mur Royal)
//   1 = Cracked Volcanic Basalt & Molten Magma (Mont Volcanique — Mur Magma)
//   2 = Cyber / Futuriste Armored Panel & Neon Circuits (Neo-Metropolis — Mur Cyber)
//   3 = Faceted Glacial Sapphire Ice (Royaume Glacé — Mur Glace)
//   4 = Weathered Vertical Timber Planks (Jungle Royale — Mur Jungle)
//   5 = Translucent Hexagonal Forcefield (Arène Galactique — Mur Force)
//   6 = Honed Carrara Veined Marble (La Concorde — Mur Marbre)
//   7 = Natural Segmented Bamboo Grain (Sanctuaire Sakura — Mur Bambou)
// ==============================================================================

uniform int wall_style = 0;
uniform vec4 primary_color : source_color = vec4(0.76, 0.74, 0.70, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.46, 0.45, 0.44, 1.0);
uniform vec4 accent_color : source_color = vec4(0.24, 0.84, 1.0, 1.0);
uniform float base_roughness : hint_range(0.20, 0.95) = 0.76;
uniform float metallic_val : hint_range(0.0, 0.85) = 0.0;
uniform float emit_power : hint_range(0.0, 1.6) = 0.0;
uniform float seed_offset = 0.0;

varying vec3 v_obj_pos;
varying vec3 v_obj_norm;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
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

// Analytical Voronoi returning (dist_to_edge, cell_id_hash) for magma cracks & glacial ice facets
vec2 voronoi_edge(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	vec2 mg = vec2(0.0);
	vec2 mr = vec2(0.0);
	float md = 8.0;
	float cid = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g) * 0.78 + 0.11;
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < md) {
				md = d;
				mr = r;
				mg = g;
				cid = hash21(n + g);
			}
		}
	}
	float edge_d = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = mg + vec2(float(i), float(j));
			vec2 o = hash22(n + g) * 0.78 + 0.11;
			vec2 r = g + o - f;
			if (dot(mr - r, mr - r) > 0.0001) {
				edge_d = min(edge_d, dot(0.5 * (mr + r), normalize(r - mr)));
			}
		}
	}
	return vec2(edge_d, cid);
}

void vertex() {
	v_obj_pos = VERTEX;
	v_obj_norm = normalize(NORMAL);
}

void fragment() {
	// Triplanar wall coordinates: horizontal u along wall face, vertical v up wall height
	vec2 face_uv = (abs(v_obj_norm.x) > 0.72) ? vec2(v_obj_pos.z, v_obj_pos.y) : vec2(v_obj_pos.x, v_obj_pos.y);
	if (abs(v_obj_norm.y) > 0.75) {
		face_uv = vec2(v_obj_pos.x, v_obj_pos.z);
	}
	vec2 p = face_uv + vec2(seed_offset * 3.17, seed_offset * 1.43);
	float fw = max(length(fwidth(face_uv)), 0.006);

	vec3 col = primary_color.rgb;
	float rough = base_roughness;
	float metal = metallic_val;
	float spec = 0.18;
	vec3 emit = vec3(0.0);
	float ao = 1.0;

	if (wall_style == 0) {
		// MUR ROYAL — Ashlar Dressed Castle Stone Masonry (Sheet 2)
		vec2 grid = vec2(face_uv.x * 2.55, (face_uv.y + 0.30) * 5.2);
		float row = floor(grid.y);
		grid.x += mod(row, 2.0) * 0.5;
		vec2 cell = floor(grid);
		vec2 fl = fract(grid);
		float block_rnd = hash21(cell + vec2(seed_offset * 7.0));
		float n_stone = vnoise2(p * 6.5) * 0.65 + vnoise2(p * 13.0) * 0.35;

		vec2 edge_dist = min(fl, 1.0 - fl);
		float fw_gx = max(fwidth(grid.x), 0.018);
		float fw_gy = max(fwidth(grid.y), 0.018);
		float mx = 1.0 - smoothstep(0.032, 0.032 + fw_gx * 1.6, edge_dist.x);
		float my = 1.0 - smoothstep(0.055, 0.055 + fw_gy * 1.6, edge_dist.y);
		float mortar = clamp(max(mx, my), 0.0, 1.0);

		col = mix(primary_color.rgb * (0.91 + block_rnd * 0.16), secondary_color.rgb, mortar * 0.85);
		col *= 0.94 + (n_stone - 0.5) * 0.12;
		ao = 1.0 - mortar * 0.32;
		rough = clamp(0.76 + mortar * 0.12 + (n_stone - 0.5) * 0.08, 0.66, 0.92);
	} else if (wall_style == 1) {
		// MUR MAGMA / LAVE — Deep Charred Basalt Rock Plates split by Crisp Fiery Lava Fissures (Sheets 1 & 2)
		vec2 vp = p * 2.10;
		vec2 vor = voronoi_edge(vp + vec2(vnoise2(p * 3.0) * 0.26));
		float fw_v = clamp(fwidth(vor.x), 0.010, 0.032);
		float crack_core = 1.0 - smoothstep(0.016, 0.016 + fw_v * 1.4, vor.x);
		float crack_rim = 1.0 - smoothstep(0.044, 0.044 + fw_v * 1.8, vor.x);
		float rock_n = vnoise2(p * 7.5);

		vec3 basalt = mix(primary_color.rgb, secondary_color.rgb, vor.y * 0.50 + (rock_n - 0.5) * 0.26);
		vec3 molten_hot = vec3(1.0, 0.78, 0.14);
		vec3 molten_orange = vec3(1.0, 0.26, 0.02);
		col = mix(basalt, molten_orange, crack_rim * 0.88);
		col = mix(col, molten_hot, crack_core * 0.90);
		emit = (molten_orange * crack_rim * 0.65 + molten_hot * crack_core * 0.72) * max(emit_power, 0.85);
		rough = mix(0.86, 0.48, crack_core);
		ao = mix(0.80 + vor.y * 0.20, 1.0, crack_rim);
	} else if (wall_style == 2) {
		// MUR CYBER / FUTURISTE — Dark Brushed Titanium Panel + Crisp Thin Geometric Neon Circuits (Sheet 1)
		vec2 cp = vec2(abs(face_uv.x), face_uv.y);
		float n_met = vnoise2(vec2(p.x * 16.0, p.y * 4.0));
		float fw_c = clamp(fw * 1.25, 0.008, 0.018);

		// Crisp orthogonal + 45-deg geometric circuit channels on front/back faces + glowing top spine
		float glow_mask = 0.0;
		if (abs(v_obj_norm.y) < 0.70) {
			float d_h1 = abs(cp.y - 0.09);
			float seg_h1 = step(0.14, cp.x) * step(cp.x, 0.62);
			float d_h2 = abs(cp.y + 0.10);
			float seg_h2 = step(0.30, cp.x) * step(cp.x, 0.84);
			float d_diag = abs((cp.x - 0.28) - (cp.y + 0.10)) * 0.7071;
			float seg_diag = step(-0.10, cp.y) * step(cp.y, 0.09);
			float d_v = abs(cp.x - 0.62);
			float seg_v = step(-0.22, cp.y) * step(cp.y, 0.09);
			float d_v2 = abs(cp.x - 0.84);
			float seg_v2 = step(-0.10, cp.y) * step(cp.y, 0.20);

			float trace_d = min(
				min(mix(1.0, d_h1, seg_h1), mix(1.0, d_h2, seg_h2)),
				min(mix(1.0, d_diag, seg_diag), min(mix(1.0, d_v, seg_v), mix(1.0, d_v2, seg_v2)))
			);
			glow_mask = 1.0 - smoothstep(0.012, 0.012 + fw_c * 1.4, trace_d);
		} else {
			// Crisp glowing cyber conduit spine visible from top-down camera on both H & V walls!
			float top_line = 1.0 - smoothstep(0.016, 0.016 + fw_c * 1.4, abs(face_uv.y));
			glow_mask = top_line * step(abs(face_uv.x), 0.86) * 0.85;
		}

		vec3 armor = mix(primary_color.rgb, secondary_color.rgb, (n_met - 0.5) * 0.26 + smoothstep(0.20, -0.24, face_uv.y) * 0.22);
		col = mix(armor, accent_color.rgb, glow_mask * 0.94);
		emit = accent_color.rgb * (glow_mask * max(emit_power, 0.92));
		metal = mix(0.42, 0.08, glow_mask);
		rough = mix(0.50, 0.30, glow_mask);
		spec = 0.26;
	} else if (wall_style == 3) {
		// MUR GLACE — Faceted Glacial Sapphire Ice Crystal Block (Sheet 1)
		vec2 vp = p * 3.4;
		vec2 vor = voronoi_edge(vp);
		float fw_v = max(fwidth(vor.x), 0.016);
		float ridge = 1.0 - smoothstep(0.024, 0.024 + fw_v * 1.8, vor.x);
		float grad_v = smoothstep(-0.28, 0.26, face_uv.y);

		vec3 deep_ice = primary_color.rgb * (0.82 + vor.y * 0.30);
		vec3 frost_ice = secondary_color.rgb;
		col = mix(deep_ice, frost_ice, grad_v * 0.42 + ridge * 0.58);
		emit = frost_ice * (ridge * 0.10);
		rough = clamp(0.36 + ridge * 0.16, 0.32, 0.62);
		metal = 0.04;
		spec = 0.28;
		ao = 0.86 + 0.14 * grad_v;
	} else if (wall_style == 4) {
		// MUR JUNGLE — Vertical Weathered Warm Timber Planks (Sheet 1)
		float px = face_uv.x * 4.8;
		float plank_id = hash21(vec2(floor(px), seed_offset * 5.0));
		float fl_x = fract(px);
		float edge_x = min(fl_x, 1.0 - fl_x);
		float fw_px = max(fwidth(px), 0.018);
		float seam = 1.0 - smoothstep(0.036, 0.036 + fw_px * 1.6, edge_x);

		float grain = vnoise2(vec2(face_uv.x * 24.0 + plank_id * 7.0, face_uv.y * 4.5));
		vec3 wood = mix(primary_color.rgb, secondary_color.rgb, plank_id * 0.48 + (grain - 0.5) * 0.32);
		col = mix(wood, secondary_color.rgb * 0.48, seam * 0.88);
		ao = 1.0 - seam * 0.35;
		rough = clamp(0.78 + seam * 0.10 + (grain - 0.5) * 0.08, 0.68, 0.92);
	} else if (wall_style == 6) {
		// MUR MARBRE — Honed Carrara Presidential Marble with Organic Veining (Sheet 1 — La Concorde)
		float macro_n = vnoise2(p * 2.2) * 0.65 + vnoise2(p * 4.4 + vec2(3.7, 9.1)) * 0.35;
		vec2 wp = p * 2.4 + vec2(macro_n * 1.45, -macro_n * 1.10);
		float ridge_a = abs(vnoise2(wp) - 0.5);
		float ridge_b = abs(vnoise2(wp * 1.9 + vec2(8.3, 4.1)) - 0.5);
		float fw_a = max(fwidth(ridge_a), 0.016);
		float fw_b = max(fwidth(ridge_b), 0.018);
		float vein_main = 1.0 - smoothstep(0.014, 0.014 + fw_a * 2.2, ridge_a);
		float vein_fine = 1.0 - smoothstep(0.010, 0.010 + fw_b * 2.2, ridge_b);

		col = mix(primary_color.rgb, secondary_color.rgb, clamp(vein_main * 0.55 + vein_fine * 0.28 + (macro_n - 0.5) * 0.10, 0.0, 0.72));
		// Subtle warm gold calcite whisper inside finest veins
		col = mix(col, accent_color.rgb, vein_fine * 0.16);
		rough = clamp(0.60 + (macro_n - 0.5) * 0.08, 0.54, 0.78);
		spec = 0.20;
	} else {
		// MUR BAMBOU (style 7) — Natural Vertical Bamboo Culms with Organic Fiber & Node Shading (Sheet 2 — Sanctuaire Sakura)
		float n_fib = vnoise2(vec2(p.x * 28.0, p.y * 3.5));
		float node_y = abs(fract((face_uv.y + 0.32) * 4.2) - 0.5);
		float fw_n = max(fwidth(node_y), 0.018);
		float node_band = 1.0 - smoothstep(0.032, 0.032 + fw_n * 1.7, node_y);
		col = mix(primary_color.rgb, secondary_color.rgb, (n_fib - 0.5) * 0.24 + node_band * 0.62);
		ao = 1.0 - node_band * 0.22;
		rough = clamp(0.64 + node_band * 0.14, 0.56, 0.84);
	}

	// Grounded vertical contact darkening near base plinth + gentle top-edge highlight
	float base_ao = smoothstep(-0.32, -0.14, v_obj_pos.y);
	float top_lift = smoothstep(0.18, 0.30, v_obj_pos.y) * smoothstep(0.45, 0.95, v_obj_norm.y);
	col = mix(col, min(col * 1.10 + vec3(0.02), vec3(0.97)), top_lift * 0.32);

	ALBEDO = clamp(col, vec3(0.0), vec3(0.97));
	ROUGHNESS = clamp(rough, 0.26, 0.94);
	METALLIC = clamp(metal, 0.0, 0.75);
	SPECULAR = spec;
	AO = clamp(ao * (0.76 + 0.24 * base_ao), 0.42, 1.0);
	if (length(emit) > 0.001) {
		EMISSION = emit;
	}
}
