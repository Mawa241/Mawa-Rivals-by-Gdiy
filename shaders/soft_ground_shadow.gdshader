shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

// ==============================================================================
// MAWA RIVALS — SOFT GAUSSIAN STUDIO CONTACT SHADOW SHADER
// Eliminates hard-edged 2D grey sticker discs under character sneakers!
// Produces a buttery-smooth radial feathered contact shadow like official Mario renders.
// ==============================================================================

uniform vec4 shadow_color : source_color = vec4(0.02, 0.01, 0.06, 0.68);
uniform float softness : hint_range(2.0, 8.0) = 4.2;

void fragment() {
	vec2 d = UV * 2.0 - vec2(1.0);
	float r2 = dot(d, d);
	// Soft inner core + ultra-smooth outer falloff hitting exact 0.0 before quad edge
	float gauss = exp(-r2 * softness) * smoothstep(1.0, 0.42, r2);
	ALBEDO = shadow_color.rgb;
	ALPHA = clamp(gauss * shadow_color.a, 0.0, 1.0);
}
