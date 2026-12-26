shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// ==============================================================================
// MAWA RIVALS — OPTICAL DEPTH-OF-FIELD (DoF) WORLD BACKDROP SHADER (V16)
// Subtle, lens-accurate 13-tap 2-ring bokeh with perspective depth gradient:
// - Keeps the 3D arena board, pawns, walls & shadows 100% tack-sharp (zero edge bleed)
// - Softens the background just enough to cleanly detach the 3D arena while
//   preserving every monument, waterfall, and architectural silhouette!
// - 100% deterministic & shimmer-free on all GPU tiers (Low / Medium / High).
// ==============================================================================

uniform sampler2D backdrop_tex : source_color, filter_linear_mipmap;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float blur_radius : hint_range(0.0, 0.012) = 0.0024;
uniform float dof_depth_gradient : hint_range(0.0, 1.0) = 0.55;
uniform float bg_contrast_sep : hint_range(0.0, 0.25) = 0.045;
uniform float vignette_strength : hint_range(0.0, 0.45) = 0.08;
uniform float sat_boost : hint_range(0.65, 1.25) = 0.98;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);

void fragment() {
	vec2 uv = clamp((UV - vec2(0.5)) * uv_scale + vec2(0.5) + uv_offset, vec2(0.003), vec2(0.997));

	// Perspective Circle-of-Confusion: distant upper horizon is softly deeper in bokeh
	// than lower foreground courtyard bridges near the 3D arena focal plane.
	float depth_t = smoothstep(0.06, 0.88, UV.y);
	float depth_mul = mix(1.0 + 0.30 * dof_depth_gradient, 1.0 - 0.28 * dof_depth_gradient, depth_t);
	float r = blur_radius * depth_mul;

	vec3 col;
	if (r <= 0.0005) {
		col = texture(backdrop_tex, uv).rgb;
	} else {
		// Smooth mip-assisted 13-tap 2-ring golden-angle bokeh kernel (zero hexagonal ghosts!)
		float lod = clamp(r * 210.0, 0.0, 1.15);
		vec2 aspect = vec2(1.0, 1.7777778);
		vec3 accum = textureLod(backdrop_tex, uv, lod * 0.7).rgb * 0.20;
		float wsum = 0.20;

		// Inner ring (6 taps at 0.52 * r)
		for (int i = 0; i < 6; i++) {
			float ang = float(i) * 1.04719755 + 0.15;
			vec2 off = vec2(cos(ang), sin(ang)) * aspect * (r * 0.52);
			accum += textureLod(backdrop_tex, clamp(uv + off, vec2(0.003), vec2(0.997)), lod * 0.85).rgb * 0.085;
			wsum += 0.085;
		}
		// Outer ring (6 taps offset by 30 deg at 1.0 * r)
		for (int i = 0; i < 6; i++) {
			float ang = float(i) * 1.04719755 + 0.67359877;
			vec2 off = vec2(cos(ang), sin(ang)) * aspect * r;
			accum += textureLod(backdrop_tex, clamp(uv + off, vec2(0.003), vec2(0.997)), lod).rgb * 0.04833;
			wsum += 0.04833;
		}
		col = accum / wsum;
	}

	col *= tint_color.rgb;

	// Subtle figure-ground separation (very slight atmospheric contrast softening + filmic highlight shoulder)
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(lum), col, sat_boost);
	col = mix(col, vec3(0.50) + (col - vec3(0.50)) * (1.0 - bg_contrast_sep), 1.0);
	col = col / (vec3(1.0) + max(vec3(0.0), col - vec3(0.82)) * 0.24);

	vec2 vc = uv - vec2(0.5);
	float vig = 1.0 - dot(vc, vc) * (vignette_strength * 2.0);
	col *= clamp(vig, 0.80, 1.0);

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
}
