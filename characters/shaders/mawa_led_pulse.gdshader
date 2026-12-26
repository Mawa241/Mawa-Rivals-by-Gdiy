shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// ==============================================================================
// MAWA RIVALS — PULSING ELECTRIC CYAN LED RING SHADER (mawa_led_pulse.gdshader)
// Smooth luminous breathing glow for Jaune (The Beatmaster) DJ Headphones!
// ==============================================================================

uniform vec4 led_color : source_color = vec4(0.0, 0.898, 1.0, 1.0);
uniform float base_emission : hint_range(0.5, 4.0) = 1.85;
uniform float pulse_amp : hint_range(0.0, 1.5) = 0.55;
uniform float pulse_speed : hint_range(0.5, 8.0) = 3.2;

void fragment() {
	float beat = 0.5 + 0.5 * sin(TIME * pulse_speed);
	float energy = base_emission + pulse_amp * (beat * beat);
	vec3 core = mix(led_color.rgb, vec3(0.85, 0.98, 1.0), 0.25 * beat);
	ALBEDO = core;
	ROUGHNESS = 0.18;
	METALLIC = 0.0;
	EMISSION = led_color.rgb * energy;
}
