shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// ==============================================================================
// MAWA RIVALS — PIXAR COLLECTOR PROP PBR SHADER (Mystery Gift Box & Auto-Sentry)
// Reads Blender 5.2 baked BVH Ambient Occlusion from vertex COLOR.r and drives
// dynamic per-arena color schemes (Body, Metallic Trim, Gunmetal, Glowing LEDs)
// with zero harsh plastic blowout and crisp shadow-rich depth.
// ==============================================================================

uniform vec4 albedo_color : source_color = vec4(0.36, 0.12, 0.84, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.14, 0.04, 0.36, 1.0);
uniform float roughness_val : hint_range(0.08, 0.95) = 0.42;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.04;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.68;
uniform float fresnel_strength : hint_range(0.0, 0.45) = 0.10;
uniform vec4 emission_color : source_color = vec4(0.0, 0.90, 1.0, 1.0);
uniform float emission_strength : hint_range(0.0, 6.0) = 0.0;

varying float v_ao;

void vertex() {
	v_ao = clamp(COLOR.r, 0.15, 1.0);
}

void fragment() {
	float ao = mix(1.0, v_ao, ao_strength);
	// Warm stylized Pixar AO tinting: crevices lean toward rich shadow_tint instead of gray mud
	vec3 base_col = mix(shadow_tint.rgb, albedo_color.rgb, smoothstep(0.18, 0.96, ao));

	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - ndotv, 3.2) * fresnel_strength * (0.45 + 0.55 * ao);
	vec3 rim_col = mix(albedo_color.rgb * 1.25 + vec3(0.12), vec3(1.0, 0.96, 0.88), metallic_val * 0.65);

	ALBEDO = clamp(base_col + rim_col * rim, vec3(0.0), vec3(1.0));
	METALLIC = metallic_val;
	ROUGHNESS = clamp(roughness_val + (1.0 - ao) * 0.12, 0.08, 0.96);
	SPECULAR = mix(0.36, 0.58, metallic_val);
	AO = mix(0.45, 1.0, ao);
	AO_LIGHT_AFFECT = 0.65;

	if (emission_strength > 0.001) {
		float core_boost = mix(1.22, 0.88, pow(1.0 - ndotv, 1.8));
		EMISSION = emission_color.rgb * emission_strength * core_boost;
	}
}
