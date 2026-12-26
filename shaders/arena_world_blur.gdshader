shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// ==============================================================================
// MAWA RIVALS — SELECTIVE DISTANT-WORLD BOKEH BLUR SHADER
// Applies silky optical depth-of-field blur ONLY to the distant background world
// backdrop so the playable 9x9 3D arena, pawns & walls detach cleanly at 4K sharpness
// with ZERO halo bleeding around foreground silhouettes!
// ==============================================================================

uniform sampler2D backdrop_tex : source_color, filter_linear_mipmap;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float blur_radius : hint_range(0.0, 0.014) = 0.0046;
uniform float vignette_strength : hint_range(0.0, 0.45) = 0.12;
uniform float sat_boost : hint_range(0.7, 1.3) = 0.96;

void fragment() {
	vec2 uv = UV;
	// 17-tap disc bokeh (center + 2 golden-angle rings) for silky cinematic lens blur
	vec3 accum = texture(backdrop_tex, uv).rgb * 0.14;
	float total_w = 0.14;

	// Inner ring (6 taps)
	for (int i = 0; i < 6; i++) {
		float ang = float(i) * 1.04719755 + 0.25;
		vec2 off = vec2(cos(ang), sin(ang) * 1.7777) * (blur_radius * 0.52);
		accum += texture(backdrop_tex, clamp(uv + off, vec2(0.002), vec2(0.998))).rgb * 0.075;
		total_w += 0.075;
	}
	// Outer ring (10 taps)
	for (int j = 0; j < 10; j++) {
		float ang = float(j) * 0.62831853 + 0.12;
		vec2 off = vec2(cos(ang), sin(ang) * 1.7777) * blur_radius;
		accum += texture(backdrop_tex, clamp(uv + off, vec2(0.002), vec2(0.998))).rgb * 0.041;
		total_w += 0.041;
	}

	vec3 col = (accum / total_w) * tint_color.rgb;
	// Gentle desaturation + soft depth vignette so foreground board pops effortlessly
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(lum), col, sat_boost);
	vec2 vc = uv - vec2(0.5);
	float vig = 1.0 - dot(vc, vc) * (vignette_strength * 2.2);
	col *= clamp(vig, 0.72, 1.02);

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
}
