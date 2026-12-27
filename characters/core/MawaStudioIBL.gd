extends RefCounted
class_name MawaStudioIBL

# ==============================================================================
# MAWA RIVALS — PROCEDURAL HDR STUDIO SOFTBOX IBL PANORAMA GENERATOR
# Builds a genuine float32 HDR equirectangular photography studio sky map with:
# - Overhead studio softbox, Warm Key panel, Cool Fill strip & Crisp Rim strip
# - Seamless dark navy/graphite studio cyclorama walls (no hard horizon cut!)
# Gives 24K gold, brushed steel, Pixar glossy eye corneas, rubies, lenses, and
# Organic Velvet Satin true RenderMan/Cycles-grade studio reflections in Godot 4.5!
# ==============================================================================

static var _cached_sky: Sky = null

static func clear_cache() -> void:
	_cached_sky = null

static func get_studio_hdr_sky() -> Sky:
	if _cached_sky != null:
		return _cached_sky

	var w: int = 256
	var h: int = 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBF)

	# Studio Softbox panels in spherical (azimuth_deg, elevation_deg, half_w_deg, half_h_deg, color, hdr_intensity)
	var softboxes: Array[Dictionary] = [
		# 1. Big Overhead Softbox (gives rich liquid specular bands on crowns, headphones & upper dome)
		{"az":   0.0, "el":  76.0, "hw": 180.0, "hh": 16.0, "col": Color(1.00, 0.98, 0.94), "energy": 3.4},
		# 2. Front-Right Warm Key Softbox (classic 3/4 Pixar portrait studio key!)
		{"az":  36.0, "el":  32.0, "hw":  22.0, "hh": 18.0, "col": Color(1.00, 0.96, 0.90), "energy": 5.2},
		# 3. Front-Left Cool Fill Strip (subtle sapphire/ice bounce on shadows & gold rims)
		{"az": -52.0, "el":  18.0, "hw":  16.0, "hh": 24.0, "col": Color(0.68, 0.84, 1.00), "energy": 2.4},
		# 4. Rear-Right Crisp Rim Strip (separates spiky silhouette, cape & earcups cleanly)
		{"az": 152.0, "el":  26.0, "hw":  28.0, "hh": 12.0, "col": Color(0.94, 0.97, 1.00), "energy": 3.6},
		# 5. Rear-Left Subtle Accent Strip
		{"az":-145.0, "el":  24.0, "hw":  22.0, "hh": 12.0, "col": Color(0.82, 0.90, 1.00), "energy": 2.5},
	]

	for y in range(h):
		# Equirectangular elevation: +90 deg at y=0 (top), -90 deg at y=h-1 (bottom)
		var v: float = (float(y) + 0.5) / float(h)
		var el_deg: float = 90.0 - v * 180.0

		# Smooth seamless dark studio cyclorama gradient (zero ugly grey horizon line!)
		var bg: Color
		if el_deg >= 0.0:
			var t_up: float = pow(clampf(el_deg / 90.0, 0.0, 1.0), 0.72)
			bg = Color(0.10, 0.13, 0.20).lerp(Color(0.04, 0.06, 0.11), t_up)
		else:
			var t_dn: float = pow(clampf(-el_deg / 90.0, 0.0, 1.0), 0.65)
			bg = Color(0.10, 0.13, 0.20).lerp(Color(0.06, 0.07, 0.10), t_dn)

		# Gentle lower floor studio bounce so undersides of gold chains & eyes catch warm light
		var floor_bounce: float = exp(-pow((el_deg + 28.0) / 22.0, 2.0)) * 0.16
		var base_r: float = bg.r + floor_bounce * 0.92
		var base_g: float = bg.g + floor_bounce * 0.95
		var base_b: float = bg.b + floor_bounce * 1.05

		for x in range(w):
			var u: float = (float(x) + 0.5) / float(w)
			var az_deg: float = (u - 0.5) * 360.0
			var r: float = base_r
			var g: float = base_g
			var b: float = base_b

			for sb in softboxes:
				var d_el: float = absf(el_deg - float(sb["el"]))
				var hh: float = float(sb["hh"])
				if d_el > hh * 1.65:
					continue
				var d_az: float = absf(fmod(az_deg - float(sb["az"]) + 540.0, 360.0) - 180.0)
				var hw: float = float(sb["hw"])
				if d_az > hw * 1.65:
					continue
				# Softbox feathered vignette falloff (crisp bright studio core + velvety feathered diffuser border!)
				var fx: float = 1.0 - smoothstep(hw * 0.65, hw * 1.45, d_az)
				var fy: float = 1.0 - smoothstep(hh * 0.65, hh * 1.45, d_el)
				var w_sb: float = fx * fy
				if w_sb > 0.001:
					var c: Color = sb["col"]
					var en: float = float(sb["energy"]) * w_sb
					r += c.r * en
					g += c.g * en
					b += c.b * en

			img.set_pixel(x, y, Color(r, g, b, 1.0))

	var tex := ImageTexture.create_from_image(img)
	var sky_mat := PanoramaSkyMaterial.new()
	sky_mat.panorama = tex
	sky_mat.filter = true

	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	_cached_sky = sky
	return sky
