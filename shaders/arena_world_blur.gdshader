shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// ==============================================================================
// MAWA RIVALS — CROSS-DEVICE 16:9 LOCKED OPTICAL DoF + DAY/SUNSET/NIGHT SHADER
// - Hardware-adaptive quality_tier:
//     * 0 (Eco / Low-End Mobile / GL3): 1-tap hardware mipmap DoF (13x faster!)
//     * 1 (Balanced): 5-tap cross perspective bokeh
//     * 2 (Ultra): 13-tap 2-ring perspective bokeh
// - Exact 16:9 reference registration (aspect_uv_scale): keeps the central 16:9
//   painted pedestal 100% locked 1-to-1 with the 3D 9x9 board across 20:9 phones,
//   16:9 monitors, and 4:3 tablets, filling outer ultrawide wings seamlessly!
// ==============================================================================

uniform sampler2D backdrop_tex : source_color, filter_linear_mipmap;
uniform sampler2D night_backdrop_tex : source_color, filter_linear_mipmap;
uniform float has_night_tex : hint_range(0.0, 1.0) = 0.0;
uniform int quality_tier : hint_range(0, 2) = 2;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float blur_radius : hint_range(0.0, 0.012) = 0.0024;
uniform float dof_depth_gradient : hint_range(0.0, 1.0) = 0.55;
uniform float bg_contrast_sep : hint_range(0.0, 0.25) = 0.045;
uniform float vignette_strength : hint_range(0.0, 0.45) = 0.08;
uniform float sat_boost : hint_range(0.65, 1.25) = 0.98;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);
uniform vec2 aspect_uv_scale = vec2(1.0, 1.0);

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

vec2 remap_16_9_wing_uv(vec2 a_uv) {
	// Strictly 1:1 identity across the entire central 16:9 arena & pedestal ([0.18..0.82] x [0.18..0.85]),
	// with C1-continuous (slope = 1.0) asymptotic peripheral margin stretch for 20:9 phones & 4:3 tablets
	// -> ZERO Rorschach mirror reflection, ZERO upside-down towers, ZERO black bars!
	vec2 res = a_uv;
	const float mx_lo = 0.18;
	const float mx_hi = 0.82;
	if (a_uv.x < mx_lo) {
		float span = mx_lo - 0.004;
		res.x = mx_lo - span * (1.0 - exp(-(mx_lo - a_uv.x) / span));
	} else if (a_uv.x > mx_hi) {
		float span = 0.996 - mx_hi;
		res.x = mx_hi + span * (1.0 - exp(-(a_uv.x - mx_hi) / span));
	}
	const float my_lo = 0.18;
	const float my_hi = 0.85;
	if (a_uv.y < my_lo) {
		float span = my_lo - 0.004;
		res.y = my_lo - span * (1.0 - exp(-(my_lo - a_uv.y) / span));
	} else if (a_uv.y > my_hi) {
		float span = 0.996 - my_hi;
		res.y = my_hi + span * (1.0 - exp(-(a_uv.y - my_hi) / span));
	}
	return clamp(res, vec2(0.003), vec2(0.997));
}

vec3 sample_bokeh(sampler2D tex, vec2 uv, float r, int tier) {
	if (r <= 0.0005) {
		return texture(tex, uv).rgb;
	}
	float lod = clamp(r * 240.0, 0.0, 2.25);
	if (tier <= 0) {
		// Eco / Mobile Fast-Path: single hardware trilinear mipmap sample!
		return textureLod(tex, uv, clamp(r * 360.0, 0.45, 2.6)).rgb;
	}
	vec2 aspect = vec2(1.0, 1.7777778);
	if (tier == 1) {
		// Balanced 5-tap rotated cross bokeh
		vec3 c = textureLod(tex, uv, lod * 0.75).rgb * 0.32;
		c += textureLod(tex, clamp(uv + vec2(0.707, 0.707) * aspect * (r * 0.78), vec2(0.003), vec2(0.997)), lod).rgb * 0.17;
		c += textureLod(tex, clamp(uv + vec2(-0.707, 0.707) * aspect * (r * 0.78), vec2(0.003), vec2(0.997)), lod).rgb * 0.17;
		c += textureLod(tex, clamp(uv + vec2(0.707, -0.707) * aspect * (r * 0.78), vec2(0.003), vec2(0.997)), lod).rgb * 0.17;
		c += textureLod(tex, clamp(uv + vec2(-0.707, -0.707) * aspect * (r * 0.78), vec2(0.003), vec2(0.997)), lod).rgb * 0.17;
		return c;
	}

	// Ultra 13-tap 2-ring optical bokeh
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
	// Map central 16:9 frustum 1:1 regardless of 20:9 phone or 4:3 tablet aspect!
	vec2 aspect_uv = (UV - vec2(0.5)) * aspect_uv_scale + vec2(0.5);
	vec2 raw_uv = (aspect_uv - vec2(0.5)) * uv_scale + vec2(0.5) + uv_offset;
	float wing_over_x = max(0.0, abs(aspect_uv.x - 0.5) - 0.42) * 2.0;
	float wing_over_y = max(0.0, abs(aspect_uv.y - 0.5) - 0.42) * 2.0;
	float wing_amt = clamp(max(wing_over_x, wing_over_y) * 2.2, 0.0, 1.0);
	vec2 uv = remap_16_9_wing_uv(raw_uv);

	// Perspective Circle-of-Confusion + extra peripheral bokeh in ultrawide wings
	float depth_t = smoothstep(0.06, 0.88, clamp(aspect_uv.y, 0.0, 1.0));
	float depth_mul = mix(1.0 + 0.30 * dof_depth_gradient, 1.0 - 0.28 * dof_depth_gradient, depth_t);
	float r = blur_radius * depth_mul + wing_amt * 0.0042;

	vec3 day_col = sample_bokeh(backdrop_tex, uv, r, quality_tier) * tint_color.rgb;
	float day_lum = dot(day_col, vec3(0.299, 0.587, 0.114));
	day_col = mix(vec3(day_lum), day_col, sat_boost);

	vec3 col = day_col;

	// 1. Golden-Hour Sunset / Dawn atmospheric grading on Day vista
	if (sunset_amount > 0.001) {
		float sky_band = 1.0 - smoothstep(0.04, 0.62, clamp(aspect_uv.y, 0.0, 1.0));
		vec3 sunset_grade = day_col * vec3(1.10, 0.84, 0.64) + vec3(0.18, 0.06, 0.02) * sky_band;
		vec3 dusk_shadow = mix(sunset_grade, sunset_grade * vec3(0.86, 0.78, 1.04), (1.0 - smoothstep(0.10, 0.55, day_lum)) * 0.45);
		col = mix(col, dusk_shadow, sunset_amount * 0.82);
	}

	// 2. TRUE NIGHT VISTA CROSS-FADE
	if (night_amount > 0.001) {
		if (has_night_tex > 0.5) {
			vec3 night_col = sample_bokeh(night_backdrop_tex, uv, r, quality_tier);
			float n_lum = dot(night_col, vec3(0.299, 0.587, 0.114));
			night_col = mix(vec3(n_lum), night_col, 1.06);
			float n_blend = smoothstep(0.0, 1.0, night_amount);
			col = mix(col, night_col, n_blend);
			if (quality_tier >= 1 && star_strength > 0.15) {
				float upper_sky = (1.0 - smoothstep(0.02, 0.30, clamp(aspect_uv.y, 0.0, 1.0)));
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
			float warmth = clamp((day_col.r - day_col.b) * 1.6 + max(0.0, day_col.g - day_col.b) * 0.7, 0.0, 1.0);
			float bright_light = smoothstep(0.56, 0.92, day_lum) * smoothstep(0.20, 0.62, warmth);
			float sky_mask = 1.0 - smoothstep(0.05, 0.46, clamp(aspect_uv.y, 0.0, 1.0));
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

	vec2 vc = UV - vec2(0.5);
	float vig = 1.0 - dot(vc, vc) * (vignette_strength * (1.8 + night_amount * 0.55)) - wing_amt * 0.14;
	col *= clamp(vig, 0.68, 1.0);

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
}
