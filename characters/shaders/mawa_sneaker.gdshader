shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// ==============================================================================
// MAWA RIVALS — MULTI-ZONE HIGH-TOP SNEAKER SHADER (mawa_sneaker.gdshader)
// Decodes Blender COLOR_0 zone tags so every sneaker can be freely recolored:
//   R > 0.5  -> upper_color  (main leather body)
//   G > 0.5  -> stripe_color (angular 'V' side stripe & ankle collar trim)
//   B > 0.5  -> laces_color  (sculpted laces, tongue & toe cap)
//   RGB == 0 -> sole_color   (flat vulcanized rubber sole)
// ==============================================================================

uniform vec4 upper_color : source_color = vec4(0.0, 0.482, 1.0, 1.0);
uniform vec4 stripe_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 laces_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 sole_color : source_color = vec4(0.96, 0.96, 0.97, 1.0);
uniform float stripe_metallic : hint_range(0.0, 0.95) = 0.0;

varying vec3 v_obj_pos;

void vertex() {
	v_obj_pos = VERTEX;
}

void fragment() {
	vec3 z = COLOR.rgb;
	vec3 col = sole_color.rgb;
	float rough = 0.72;
	float metal = 0.0;

	if (z.r >= z.g && z.r >= z.b && z.r > 0.35) {
		col = upper_color.rgb;
		rough = 0.40;
		metal = 0.04;
	} else if (z.g >= z.r && z.g >= z.b && z.g > 0.35) {
		col = stripe_color.rgb;
		rough = mix(0.38, 0.22, stripe_metallic);
		metal = stripe_metallic;
	} else if (z.b >= z.r && z.b >= z.g && z.b > 0.35) {
		col = laces_color.rgb;
		rough = 0.62;
		metal = 0.0;
	} else {
		// Vulcanized rubber sole with subtle clean bottom tread line
		float tread = smoothstep(0.014, 0.026, v_obj_pos.y);
		col = mix(sole_color.rgb * 0.78, sole_color.rgb, tread);
		rough = 0.76;
		metal = 0.0;
	}

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.42;
}
