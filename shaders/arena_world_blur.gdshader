shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// ==============================================================================
// MAWA RIVALS — OPTICAL DoF + TRUE DUAL-VISTA DAY / SUNSET / NIGHT SHADER (V26)
// - Silky 13-tap 2-ring perspective bokeh separating backdrop from 3D arena
// - True Day-to-Night crossfade between dedicated Day (backdrop_tex) and
//   luminous Night (night_backdrop_tex) world paintings with 1-to-1 pixel alignment!
// - Golden-Hour sunset bridge between Day & Night for an exhilarating transition!
// ==============================================================================

uniform sampler2D backdrop_tex : source_color, filter_linear_mipmap;
uniform sampler2D night_backdrop_tex : source_color, filter_linear_mipmap;
uniform float has_night_tex : hint_range(0.0, 1.0) = 0.0;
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

vec3 sample_bokeh(sampler2D tex, vec2 uv, float r) {
	if (r <= 0.0005) {
		return texture(tex, uv).rgb;
	}
	float lod = clamp(r * 210.0, 0.0, 1.15);
	vec2 aspect = vec2(1.0, 1.7777778);
	vec3 accum = textureLod(tex, uv, lod * 0.7).rgb * 0.20;
	float wsum = 0.20;

	for (int i = 0; i < 6; i++) {
		float ang = float(i) * 1.04719755 + 0.15;
		vec2 off = vec2(cos(ang), sin(ang)) * aspect * (r * 0.52);
		accum += textureLod(tex, clamp(uv + off, vec2(0.003), vec2(0.997)), lod * 0.85).rgb * 0.085;
		wsum += 0.085;
	}
	for (int i = 0; i < 6; i++) {
		float ang = float(i) * 1.04719755 + 0.67359877;
		vec2 off = vec2(cos(ang), sin(ang)) * aspect * r;
		accum += textureLod(tex, clamp(uv + off, vec2(0.003), vec2(0.997)), lod).rgb * 0.04833;
		wsum += 0.04833;
	}
	return accum / wsum;
}

void fragment() {
	vec2 uv = clamp((UV - vec2(0.5)) * uv_scale + vec2(0.5) + uv_offset, vec2(0.003), vec2(0.997));

	// Perspective Circle-of-Confusion: upper distant horizon softer than lower courtyard
	float depth_t = smoothstep(0.06, 0.88, UV.y);
	float depth_mul = mix(1.0 + 0.30 * dof_depth_gradient, 1.0 - 0.28 * dof_depth_gradient, depth_t);
	float r = blur_radius * depth_mul;

	vec3 day_col = sample_bokeh(backdrop_tex, uv, r) * tint_color.rgb;
	float day_lum = dot(day_col, vec3(0.299, 0.587, 0.114));
	day_col = mix(vec3(day_lum), day_col, sat_boost);

	vec3 col = day_col;

	// 1. Golden-Hour Sunset / Dawn atmospheric grading on Day vista
	if (sunset_amount > 0.001) {
		float sky_band = 1.0 - smoothstep(0.04, 0.62, UV.y);
		vec3 sunset_grade = day_col * vec3(1.10, 0.84, 0.64) + vec3(0.18, 0.06, 0.02) * sky_band;
		vec3 dusk_shadow = mix(sunset_grade, sunset_grade * vec3(0.86, 0.78, 1.04), (1.0 - smoothstep(0.10, 0.55, day_lum)) * 0.45);
		col = mix(col, dusk_shadow, sunset_amount * 0.82);
	}

	// 2. TRUE NIGHT VISTA CROSS-FADE (luminous painted starry skies, moons, lanterns & lit windows!)
	if (night_amount > 0.001) {
		if (has_night_tex > 0.5) {
			vec3 night_col = sample_bokeh(night_backdrop_tex, uv, r);
			float n_lum = dot(night_col, vec3(0.299, 0.587, 0.114));
			night_col = mix(vec3(n_lum), night_col, 1.06);
			// Smooth S-curve crossfade so transition from sunset into full luminous night feels magical!
			float n_blend = smoothstep(0.0, 1.0, night_amount);
			col = mix(col, night_col, n_blend);
			// Gentle subtle twilight star twinkle accent on top sky band only
			if (star_strength > 0.15) {
				float upper_sky = (1.0 - smoothstep(0.02, 0.30, UV.y));
				vec2 sgrid = uv * vec2(170.0, 96.0);
				vec2 sid = floor(sgrid);
				vec2 sf = fract(sgrid) - vec2(0.5);
				float srnd = hash21(sid);
				if (srnd > 0.986 && upper_sky > 0.05) {
					float sd = length(sf);
					float tw = 0.65 + 0.35 * sin(TIME * (1.8 + srnd * 3.0) + srnd * 40.0);
					float star_pt = (1.0 - smoothstep(0.05, 0.22, sd)) * tw;
					col += vec3(0.92, 0.96, 1.0) * star_pt * upper_sky * star_strength * 0.42;
				}
			}
		} else {
			// Fallback Day-for-Night only if a custom arena lacks a _night.jpg texture
			float warmth = clamp((day_col.r - day_col.b) * 1.6 + max(0.0, day_col.g - day_col.b) * 0.7, 0.0, 1.0);
			float bright_light = smoothstep(0.56, 0.92, day_lum) * smoothstep(0.20, 0.62, warmth);
			float sky_mask = 1.0 - smoothstep(0.05, 0.46, UV.y);
			vec3 night_base = mix(vec3(day_lum), day_col, 0.62) * vec3(0.32, 0.44, 0.72);
			night_base *= mix(1.0, 0.62, sky_mask * 0.85);
			vec3 warm_glow = day_col * (1.0 + warm_light_boost * 0.55) * vec3(1.14, 0.96, 0.74);
			vec3 fallback_night = mix(night_base, warm_glow, bright_light * 0.82);
			col = mix(col, fallback_night, night_amount);
		}
	}

	// Subtle figure-ground separation + filmic highlight shoulder
	col = mix(col, vec3(0.50) + (col - vec3(0.50)) * (1.0 - bg_contrast_sep), 1.0);
	col = col / (vec3(1.0) + max(vec3(0.0), col - vec3(0.86)) * 0.20);

	vec2 vc = uv - vec2(0.5);
	float vig = 1.0 - dot(vc, vc) * (vignette_strength * (1.8 + night_amount * 0.55));
	col *= clamp(vig, 0.74, 1.0);

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
}
