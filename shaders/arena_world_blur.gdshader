shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// ==============================================================================
// MAWA RIVALS — CRISP PAINTERLY WORLD BACKDROP & FILMIC GRADING SHADER (V13)
// Preserves full 4K illustration sharpness (temples, waterfalls, foliage, clouds)
// with balanced filmic highlight rolloff, disciplined saturation, and ZERO mushy blur!
// ==============================================================================

uniform sampler2D backdrop_tex : source_color, filter_linear_mipmap;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float blur_radius : hint_range(0.0, 0.010) = 0.0004;
uniform float vignette_strength : hint_range(0.0, 0.45) = 0.08;
uniform float sat_boost : hint_range(0.65, 1.25) = 0.96;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);

void fragment() {
	vec2 uv = clamp((UV - vec2(0.5)) * uv_scale + vec2(0.5) + uv_offset, vec2(0.002), vec2(0.998));
	vec3 col;
	if (blur_radius <= 0.0006) {
		// Ultra-crisp 5-tap subpixel anti-aliased sampling preserving every architectural detail!
		vec3 c0 = texture(backdrop_tex, uv).rgb * 0.52;
		float r = max(blur_radius, 0.00025);
		c0 += texture(backdrop_tex, clamp(uv + vec2(r, r * 1.77), vec2(0.001), vec2(0.999))).rgb * 0.12;
		c0 += texture(backdrop_tex, clamp(uv + vec2(-r, r * 1.77), vec2(0.001), vec2(0.999))).rgb * 0.12;
		c0 += texture(backdrop_tex, clamp(uv + vec2(r, -r * 1.77), vec2(0.001), vec2(0.999))).rgb * 0.12;
		c0 += texture(backdrop_tex, clamp(uv + vec2(-r, -r * 1.77), vec2(0.001), vec2(0.999))).rgb * 0.12;
		col = c0;
	} else {
		vec3 accum = texture(backdrop_tex, uv).rgb * 0.34;
		float total_w = 0.34;
		for (int i = 0; i < 6; i++) {
			float ang = float(i) * 1.04719755 + 0.25;
			vec2 off = vec2(cos(ang), sin(ang) * 1.7777) * blur_radius;
			accum += texture(backdrop_tex, clamp(uv + off, vec2(0.002), vec2(0.998))).rgb * 0.11;
			total_w += 0.11;
		}
		col = accum / total_w;
	}

	col *= tint_color.rgb;
	// Disciplined saturation & smooth filmic highlight shoulder (zero neon clipping)
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(lum), col, sat_boost);
	col = col / (vec3(1.0) + max(vec3(0.0), col - vec3(0.80)) * 0.26);

	vec2 vc = uv - vec2(0.5);
	float vig = 1.0 - dot(vc, vc) * (vignette_strength * 2.0);
	col *= clamp(vig, 0.78, 1.0);

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
}
