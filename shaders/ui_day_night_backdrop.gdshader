shader_type canvas_item;

// ==============================================================================
// MAWA RIVALS — ADAPTIVE DAY / GOLDEN SUNSET / FLOODLIT NIGHT STADIUM SHADER
// Transforms MainMenu & VictoryScreen stadium backdrops seamlessly across the
// random Day/Night cycle while keeping spotlights, neon screens & stage bright!
// ==============================================================================

uniform float day_boost : hint_range(0.0, 1.0) = 0.0;
uniform float sunset_amount : hint_range(0.0, 1.0) = 0.0;
uniform float night_amount : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 col = tex.rgb;
	float lum = dot(col, vec3(0.299, 0.587, 0.114));

	// Preserve stadium spotlights, golden stage ring & glowing jumbotrons
	float spotlight = smoothstep(0.64, 0.96, max(col.r, max(col.g, col.b)));
	float sky_top = 1.0 - smoothstep(0.0, 0.48, UV.y);

	// 1. Bright Sunlit Daylight Stadium (open-air sunny sky lift & crisp warm illumination)
	if (day_boost > 0.001) {
		vec3 day_col = col * vec3(1.10, 1.12, 1.04) + vec3(0.11, 0.14, 0.16) * sky_top + vec3(0.05, 0.05, 0.03);
		col = mix(col, day_col, day_boost * 0.72);
	}

	// 2. Golden-Hour Championship Sunset Stadium (amber/magenta twilight glow!)
	if (sunset_amount > 0.001) {
		vec3 dusk_col = col * vec3(1.16, 0.90, 0.74) + vec3(0.18, 0.07, 0.04) * sky_top;
		col = mix(col, dusk_col, sunset_amount * 0.78);
	}

	// 3. Electric Floodlit Night Stadium (deep midnight dome, popping spotlights & stars!)
	if (night_amount > 0.001) {
		vec3 night_base = col * vec3(0.56, 0.62, 0.88);
		night_base *= mix(1.0, 0.68, sky_top);
		vec3 flood_col = col * vec3(1.06, 1.06, 1.12);
		vec3 night_mix = mix(night_base, flood_col, spotlight * 0.78);
		// Subtle twinkling stars in upper stadium open dome
		if (sky_top > 0.15) {
			vec2 sg = UV * vec2(120.0, 68.0);
			vec2 sid = floor(sg);
			float sr = hash21(sid);
			if (sr > 0.974) {
				float sd = length(fract(sg) - vec2(0.5));
				float sp = (1.0 - smoothstep(0.06, 0.24, sd)) * ((sr - 0.974) / 0.026);
				night_mix += vec3(0.88, 0.94, 1.0) * sp * sky_top * 0.65;
			}
		}
		col = mix(col, night_mix, night_amount * 0.88);
	}

	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), tex.a);
}
