shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// ==============================================================================
// MAWA RIVALS — ANIMATED WIND-SWAYING FOLIAGE SHADER (ZERO SHIMMER!)
// Gives sculpted 3D tree canopies & jungle palms natural breeze sway,
// subtle leaf rustle turbulence & warm sunlit canopy translucency.
// ==============================================================================

uniform vec4 leaf_color : source_color = vec4(0.18, 0.66, 0.22, 1.0);
uniform vec4 sunlit_color : source_color = vec4(0.46, 0.86, 0.26, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.07, 0.34, 0.14, 1.0);
uniform float wind_strength : hint_range(0.0, 0.35) = 0.11;
uniform float wind_speed : hint_range(0.2, 4.0) = 1.65;

varying vec3 v_world_pos;
varying vec3 v_obj_norm;

void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = wpos.x * 0.45 + wpos.z * 0.38;
	float t = TIME * wind_speed;
	// Smooth primary wind gust + finer outer leaf flutter (stronger toward top/edges of canopy!)
	float flex = clamp((VERTEX.y + 0.55) * 0.85, 0.0, 1.4);
	float sway_x = sin(t + phase) * wind_strength * flex + sin(t * 2.7 + VERTEX.x * 5.0 + phase) * (wind_strength * 0.24 * flex);
	float sway_z = cos(t * 0.82 + phase * 1.3) * (wind_strength * 0.72 * flex);
	float rustle_y = sin(t * 3.1 + VERTEX.z * 6.0 + phase) * (wind_strength * 0.14 * flex);
	VERTEX += vec3(sway_x, rustle_y, sway_z);
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_obj_norm = normalize(NORMAL);
}

void fragment() {
	// Smooth warm-top sunlit canopy gradient -> lush deep shaded underside (zero noisy aliasing!)
	float sun_lift = smoothstep(-0.35, 0.85, v_obj_norm.y);
	float dappled = sin(v_world_pos.x * 2.4 + v_world_pos.z * 1.9 + TIME * 0.35) * 0.5 + 0.5;
	vec3 base = mix(shadow_color.rgb, leaf_color.rgb, smoothstep(-0.65, 0.35, v_obj_norm.y));
	vec3 col = mix(base, sunlit_color.rgb, sun_lift * (0.38 + dappled * 0.24));

	ALBEDO = col;
	ROUGHNESS = 0.68;
	METALLIC = 0.0;
	SPECULAR = 0.16;
	AO = clamp(0.66 + 0.34 * smoothstep(-0.75, 0.65, v_obj_norm.y), 0.52, 1.0);
}
