shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// ==============================================================================
// MAWA RIVALS — OPTICAL DoF + ADAPTIVE DAY / SUNSET / NIGHT WORLD SHADER (V17)
// - Silky 13-tap 2-ring perspective bokeh separating backdrop from 3D arena
// - Cinema Day-for-Night & Golden-Hour filmic grading preserving warm lamps,
//   torches, windows, lava & aurora while bathing shadows in luminous moonlight
// - Subtle high-sky starlight at night — 100% deterministic & zero shimmer!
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

// Adaptive Day / Golden Sunset / Moonlit Night controls
uniform float night_amount : hint_range(0.0, 1.0) = 0.0;
uniform float sunset_amount : hint_range(0.0, 1.0) = 0.0;
uniform float star_strength : hint_range(0.0, 1.0) = 0.0;
uniform float warm_light_boost : hint_range(0.0, 1.2) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = clamp((UV - vec2(0.5)) * uv_scale + vec2(0.5) + uv_offset, vec2(0.003), vec2(0.997));

	// Perspective Circle-of-Confusion: upper distant horizon softer than lower courtyard
	float depth_t = smoothstep(0.06, 0.88, UV.y);
	float depth_mul = mix(1.0 + 0.30 * dof_depth_gradient, 1.0 - 0.28 * dof_depth_gradient, depth_t);
	float r = blur_radius * depth_mul;

	vec3 col;
	if (r <= 0.0005) {
		col = texture(backdrop_tex, uv).rgb;
	} else {
		float lod = clamp(r * 210.0, 0.0, 1.15);
		vec2 aspect = vec2(1.0, 1.7777778);
		vec3 accum = textureLod(backdrop_tex, uv, lod * 0.7).rgb * 0.20;
		float wsum = 0.20;

		for (int i = 0; i < 6; i++) {
			float ang = float(i) * 1.04719755 + 0.15;
			vec2 off = vec2(cos(ang), sin(ang)) * aspect * (r * 0.52);
			accum += textureLod(backdrop_tex, clamp(uv + off, vec2(0.003), vec2(0.997)), lod * 0.85).rgb * 0.085;
			wsum += 0.085;
		}
		for (int i = 0; i < 6; i++) {
			float ang = float(i) * 1.04719755 + 0.67359877;
			vec2 off = vec2(cos(ang), sin(ang)) * aspect * r;
			accum += textureLod(backdrop_tex, clamp(uv + off, vec2(0.003), vec2(0.997)), lod).rgb * 0.04833;
			wsum += 0.04833;
		}
		col = accum / wsum;
	}

	col *= tint_color.rgb;
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(lum), col, sat_boost);

	// Detect existing warm architectural lights (lamps, torches, lava, warm windows) so they GLOW at dusk/night!
	float warmth = clamp((col.r - col.b) * 1.6 + max(0.0, col.g - col.b) * 0.7, 0.0, 1.0);
	float bright_light = smoothstep(0.56, 0.92, lum) * smoothstep(0.20, 0.62, warmth);
	// Also preserve cool luminous glows (aurora borealis, icy braziers, neon cyan)
	float cyan_glow = smoothstep(0.54, 0.90, max(col.g, col.b)) * smoothstep(0.18, 0.52, col.b - col.r * 0.55) * (1.0 - smoothstep(0.0, 0.28, UV.y));
	float self_lit = clamp(max(bright_light, cyan_glow * 0.75), 0.0, 1.0);

	// 1. Golden-Hour Sunset / Dawn atmospheric grading
	if (sunset_amount > 0.001) {
		float sky_band = 1.0 - smoothstep(0.04, 0.62, UV.y);
		vec3 sunset_grade = col * vec3(1.10, 0.85, 0.66) + vec3(0.16, 0.06, 0.02) * sky_band;
		vec3 dusk_shadow = mix(sunset_grade, sunset_grade * vec3(0.88, 0.80, 1.02), (1.0 - smoothstep(0.10, 0.55, lum)) * 0.45);
		col = mix(col, dusk_shadow, sunset_amount * 0.82);
	}

	// 2. Cinema Day-for-Night luminous moonlight grading (deep sapphire sky + preserved warm lights!)
	if (night_amount > 0.001) {
		float sky_mask = 1.0 - smoothstep(0.05, 0.46, UV.y);
		// Desaturate daytime colors subtly & tint with silver-sapphire moonlight
		vec3 night_base = mix(vec3(lum), col, 0.62) * vec3(0.32, 0.44, 0.72);
		// Deeper indigo zenith at top of frame, soft moonlit mist near horizon
		night_base *= mix(1.0, 0.62, sky_mask * 0.85);
		night_base += vec3(0.02, 0.04, 0.11) * (1.0 - sky_mask * 0.4);
		// Warm architectural lights, torches, windows & lava resist darkening and bloom warmly!
		vec3 warm_glow = col * (1.0 + warm_light_boost * 0.55) * vec3(1.14, 0.96, 0.74);
		vec3 night_col = mix(night_base, warm_glow, self_lit * 0.82);
		col = mix(col, night_col, night_amount);
	}

	// 3. Delicate static night stars in upper sky band (only where sky is smooth & high -> zero clutter!)
	if (star_strength > 0.01) {
		float upper_sky = (1.0 - smoothstep(0.02, 0.34, UV.y)) * smoothstep(0.28, 0.78, lum + 0.22);
		if (upper_sky > 0.01) {
			vec2 sgrid = uv * vec2(150.0, 84.0);
			vec2 sid = floor(sgrid);
			vec2 sf = fract(sgrid) - vec2(0.5);
			float srnd = hash21(sid);
			if (srnd > 0.968) {
				float sd = length(sf);
				float star_pt = (1.0 - smoothstep(0.06, 0.24, sd)) * ((srnd - 0.968) / 0.032);
				vec3 star_tint = mix(vec3(0.84, 0.92, 1.0), vec3(1.0, 0.94, 0.78), hash21(sid + vec2(17.3)));
				col += star_tint * star_pt * upper_sky * star_strength * 0.75;
			}
		}
	}

	// Subtle figure-ground separation + filmic highlight shoulder
	col = mix(col, vec3(0.50) + (col - vec3(0.50)) * (1.0 - bg_contrast_sep), 1.0);
	col = col / (vec3(1.0) + max(vec3(0.0), col - vec3(0.82)) * 0.24);

	vec2 vc = uv - vec2(0.5);
	float vig = 1.0 - dot(vc, vc) * (vignette_strength * (2.0 + night_amount * 0.85));
	col *= clamp(vig, 0.70, 1.0);

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
}
