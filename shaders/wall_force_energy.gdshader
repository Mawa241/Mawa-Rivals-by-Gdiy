shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

// ==============================================================================
// MAWA RIVALS — TRANSLUCENT HEXAGONAL FORCEFIELD WALL SHADER (MUR FORCE / ÉNERGIE)
// Analytical fwidth() honeycomb shield with bright glowing perimeter frame and
// zero temporal shimmering!
// ==============================================================================

uniform vec4 energy_color : source_color = vec4(0.16, 0.78, 1.0, 1.0);
uniform vec4 core_tint : source_color = vec4(0.68, 0.94, 1.0, 1.0);
uniform vec2 panel_half_size = vec2(0.94, 0.28);

varying vec3 v_obj_pos;

float hex_dist(vec2 p) {
	p = abs(p);
	float c = dot(p, normalize(vec2(1.0, 1.7320508)));
	return max(c, p.x);
}

float hex_grid_edge(vec2 uv) {
	vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
	vec2 a = mod(uv, r) - h;
	vec2 b = mod(uv - h, r) - h;
	vec2 gv = (dot(a, a) < dot(b, b)) ? a : b;
	return 0.5 - hex_dist(gv);
}

void vertex() {
	v_obj_pos = VERTEX;
}

void fragment() {
	vec2 uv = v_obj_pos.xy;
	vec2 h_uv = uv * 4.2;
	float d_hex = hex_grid_edge(h_uv);
	float fw_h = clamp(fwidth(d_hex), 0.018, 0.045);
	float hex_line = 1.0 - smoothstep(0.042, 0.042 + fw_h * 1.65, d_hex);

	vec2 norm_p = abs(uv) / max(panel_half_size, vec2(0.1));
	float edge_d = max(norm_p.x, norm_p.y);
	float rim = smoothstep(0.82, 0.98, edge_d);

	vec3 col = mix(energy_color.rgb * 0.85, core_tint.rgb, clamp(hex_line * 0.72 + rim * 0.82, 0.0, 1.0));
	float alpha = clamp(0.38 + hex_line * 0.42 + rim * 0.48, 0.32, 0.92);

	ALBEDO = col;
	ALPHA = alpha;
	ROUGHNESS = 0.30;
	METALLIC = 0.04;
	SPECULAR = 0.18;
	EMISSION = energy_color.rgb * (0.42 + hex_line * 0.62 + rim * 0.60);
}
