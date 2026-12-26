shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// ==============================================================================
// MAWA RIVALS — VINYL TOY AAA PBR SKIN SHADER (mawa_skin.gdshader — Pass 2)
// Deep, warm, richly saturated vinyl toy shading matching the 4 reference sheets:
// - ZERO multi-light blowout or pastel desaturation!
// - Rich volumetric shadow gradient into shadow_tint_color (warm amber for Jaune,
//   deep cobalt for Bleu, deep crimson for Rouge, forest emerald for Vert!)
// - Satin vinyl roughness (0.35) + crisp studio Fresnel rim highlight
// ==============================================================================

uniform vec4 primary_color : source_color = vec4(0.0, 0.482, 1.0, 1.0);
uniform vec4 shadow_tint_color : source_color = vec4(0.0, 0.227, 0.608, 1.0);
uniform float roughness_val : hint_range(0.12, 0.85) = 0.35;
uniform float rim_strength : hint_range(0.0, 0.65) = 0.24;
uniform float rim_power : hint_range(1.8, 6.0) = 3.4;

varying vec3 v_local_pos;

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, rim_power);
	// Smooth subtle vertical tonal richness (slightly deeper saturated lower belly, vibrant upper dome)
	float height_t = smoothstep(0.18, 1.25, v_local_pos.y);
	vec3 base_col = mix(shadow_tint_color.rgb, primary_color.rgb, 0.38 + 0.62 * height_t);

	// Crisp tinted vinyl edge fresnel without washing out to white
	vec3 rim_col = mix(primary_color.rgb * 1.15, vec3(1.0), 0.26);
	base_col = mix(base_col, rim_col, fresnel * rim_strength);

	ALBEDO = clamp(base_col, vec3(0.0), vec3(1.0));
	ROUGHNESS = roughness_val;
	METALLIC = 0.02;
	SPECULAR = 0.48;
}

void light() {
	// Per-light energy-conserving Vinyl Toy shading:
	// Lit side shows true saturated ALBEDO; terminator smoothly enriches into shadow_tint_color!
	float ndl = dot(NORMAL, LIGHT);
	float half_l = clamp(ndl * 0.5 + 0.5, 0.0, 1.0);
	float lit_band = smoothstep(0.24, 0.82, half_l) * ATTENUATION;

	// Never add unconditional floor per light (prevents 3-point studio washout!)
	float shade_mask = clamp(ndl * 0.65 + 0.35, 0.0, 1.0) * ATTENUATION;
	vec3 diff_col = mix(shadow_tint_color.rgb, ALBEDO, lit_band);
	DIFFUSE_LIGHT += diff_col * LIGHT_COLOR * shade_mask * 0.68;

	// Clean vinyl toy satin specular highlight
	vec3 h_vec = normalize(LIGHT + VIEW);
	float ndh = clamp(dot(NORMAL, h_vec), 0.0, 1.0);
	float spec_exp = mix(84.0, 14.0, ROUGHNESS);
	float spec = pow(ndh, spec_exp) * (1.0 - ROUGHNESS * 0.58) * ATTENUATION * smoothstep(0.02, 0.28, ndl);
	SPECULAR_LIGHT += LIGHT_COLOR * spec * 0.36;
}
