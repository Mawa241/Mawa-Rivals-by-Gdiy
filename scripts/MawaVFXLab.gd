extends RefCounted
class_name MawaVFXLab

# ==============================================================================
# MAWA RIVALS — CINEMATIC VFX LAB (REUSABLE PRODUCTION LIBRARY)
# Multi-layer HDR VFX built for Vulkan Forward+ (and gracefully optimized for Mobile):
#   1. spawn_explosion_fire     : 10-layer cinematic fire explosion (Flash, Fireball,
#                                 GPUParticles3D Flame/Smoke/Dust/Sparks/Embers,
#                                 3D tumbling Debris, Shockwave, OmniLight3D, Burn Decal!)
#   2. spawn_explosion_energy   : Signature hero/power HDR energy burst + shockwave + decal
#   3. spawn_lightning_strike   : 3-layer jagged forked electric bolt + sparks + OmniLight3D
#   4. spawn_electric_trail     : Persistent crackling energy bridge between two points
#   5. spawn_plasma_projectile  : Travelling glowing plasma bolt with live OmniLight3D
#   6. spawn_magic_shield       : Translucent glowing energy dome pulse around a hero
#   7. spawn_shockwave          : Ground expanding energy shockwave ring
#   8. spawn_smoke_and_dust     : Dual-layer dark smoke + light ground dust expansion
#   9. spawn_impact_decal       : Dynamic ground scorch/crater Decal fading over time
#  10. spawn_volumetric_beam    : Atmospheric ceiling light shaft (Forward+ SpotLight3D + cone)
# ==============================================================================

const FIREBALL_SHADER: Shader = preload("res://shaders/vfx_explosion_fire.gdshader")
const LIGHTNING_SHADER: Shader = preload("res://shaders/vfx_lightning_bolt.gdshader")
const SHOCKWAVE_SHADER: Shader = preload("res://shaders/vfx_shockwave.gdshader")

static var _scorch_tex_cache: ImageTexture = null
static var _spark_mesh_cache: Mesh = null
static var _smoke_mesh_cache: Mesh = null
static var _debris_mesh_cache: Mesh = null

static func _get_scorch_texture() -> ImageTexture:
	if _scorch_tex_cache != null:
		return _scorch_tex_cache
	var sz := 96
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx := (float(x) - half) / half
			var dy := (float(y) - half) / half
			var r := sqrt(dx * dx + dy * dy)
			var ang := atan2(dy, dx)
			var rays := 0.85 + 0.15 * sin(ang * 9.0) * cos(ang * 5.0 + 1.1)
			var d := r / rays
			var alpha := clampf((1.0 - smoothstep(0.18, 0.92, d)) * 0.82, 0.0, 1.0)
			# Dark charred soot crater center with tiny subtle ember ring
			var ember := exp(-pow((d - 0.34) / 0.11, 2.0)) * 0.25
			img.set_pixel(x, y, Color(0.07 + ember * 0.9, 0.05 + ember * 0.35, 0.06, alpha))
	_scorch_tex_cache = ImageTexture.create_from_image(img)
	return _scorch_tex_cache

static func _get_spark_mesh() -> Mesh:
	if _spark_mesh_cache == null:
		var cm := CapsuleMesh.new()
		cm.radius = 0.022
		cm.height = 0.18
		cm.radial_segments = 6
		_spark_mesh_cache = cm
	return _spark_mesh_cache

static func _get_smoke_mesh() -> Mesh:
	if _smoke_mesh_cache == null:
		var sm := SphereMesh.new()
		sm.radius = 0.22
		sm.height = 0.42
		sm.radial_segments = 10
		sm.rings = 6
		_smoke_mesh_cache = sm
	return _smoke_mesh_cache

static func _get_debris_mesh() -> Mesh:
	if _debris_mesh_cache == null:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.14, 0.10, 0.12)
		_debris_mesh_cache = bm
	return _debris_mesh_cache

static func _make_gpu_burst(
	parent: Node3D,
	amount: int,
	lifetime: float,
	explosiveness: float,
	vel_min: float,
	vel_max: float,
	spread: float,
	dir: Vector3,
	grav: Vector3,
	scale_min: float,
	scale_max: float,
	col_start: Color,
	col_mid: Color,
	col_end: Color,
	draw_mesh: Mesh,
	hdr_mult: float,
	additive: bool = false
) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = amount
	p.lifetime = lifetime
	p.explosiveness = explosiveness
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pm := ParticleProcessMaterial.new()
	pm.direction = dir
	pm.spread = spread
	pm.initial_velocity_min = vel_min
	pm.initial_velocity_max = vel_max
	pm.gravity = grav
	pm.damping_min = 0.85
	pm.damping_max = 2.8
	pm.scale_min = scale_min
	pm.scale_max = scale_max
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -220.0
	pm.angular_velocity_max = 220.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.6
	pm.turbulence_noise_scale = 3.2
	pm.turbulence_noise_speed_random = 0.65
	p.randomness = 0.42

	# Smooth organic scale curve: rapid pop-in -> airy peak -> crisp taper out!
	var sc_curve := Curve.new()
	sc_curve.add_point(Vector2(0.0, 0.25))
	sc_curve.add_point(Vector2(0.18, 1.05))
	sc_curve.add_point(Vector2(0.68, 0.82))
	sc_curve.add_point(Vector2(1.0, 0.02))
	var sc_tex := CurveTexture.new()
	sc_tex.curve = sc_curve
	pm.scale_curve = sc_tex

	# Multi-tone randomized initial spark/puff tint so particles never look identical!
	var init_grad := Gradient.new()
	init_grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	init_grad.colors = PackedColorArray([col_start.lightened(0.14), col_start, col_mid.lightened(0.10)])
	var init_tex := GradientTexture1D.new()
	init_tex.gradient = init_grad
	pm.color_initial_ramp = init_tex

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	grad.colors = PackedColorArray([col_start, col_mid, col_end])
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	pm.color_ramp = gtex
	p.process_material = pm

	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if hdr_mult > 1.2 else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.albedo_color = Color(hdr_mult, hdr_mult, hdr_mult, 1.0)
	mat.roughness = 0.85
	var m_dup: Mesh = draw_mesh.duplicate()
	m_dup.surface_set_material(0, mat)
	p.draw_pass_1 = m_dup
	parent.add_child(p)
	return p

# ==============================================================================
# 1. EXPLOSION_PREMIUM (FIRE — 10 INDEPENDENT LAYERS!)
# ==============================================================================
static func spawn_explosion_fire(parent: Node3D, world_pos: Vector3, scale_mult: float = 1.0) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var root := Node3D.new()
	root.position = world_pos + Vector3(0, 0.24, 0)
	parent.add_child(root)

	# Layer 1 — Flash_Core (ultra-brief blazing white-yellow HDR flash)
	var flash := MeshInstance3D.new()
	var fsp := SphereMesh.new()
	fsp.radius = 0.36 * scale_mult
	fsp.height = 0.72 * scale_mult
	flash.mesh = fsp
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fmat.albedo_color = Color(6.0, 5.4, 3.2, 1.0)
	flash.material_override = fmat
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(flash)
	var ftw := root.create_tween()
	ftw.set_parallel(true)
	ftw.tween_property(flash, "scale", Vector3.ONE * 2.4, 0.12).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	ftw.tween_property(fmat, "albedo_color:a", 0.0, 0.14)
	ftw.chain().tween_callback(flash.queue_free)

	# Layer 2 — Fireball (turbulent animated multi-temperature shader core!)
	var fb := MeshInstance3D.new()
	var fb_sp := SphereMesh.new()
	fb_sp.radius = 0.52 * scale_mult
	fb_sp.height = 1.04 * scale_mult
	fb_sp.radial_segments = 24
	fb_sp.rings = 16
	fb.mesh = fb_sp
	var fb_mat := ShaderMaterial.new()
	fb_mat.shader = FIREBALL_SHADER
	fb_mat.set_shader_parameter("progress", 0.0)
	fb_mat.set_shader_parameter("hdr_strength", 4.8)
	fb.material_override = fb_mat
	fb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fb)
	var btw := root.create_tween()
	btw.set_parallel(true)
	btw.tween_property(fb, "scale", Vector3.ONE * (1.85 * scale_mult), 0.56).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	btw.tween_method(func(v: float) -> void: fb_mat.set_shader_parameter("progress", v), 0.0, 1.0, 0.62)
	btw.chain().tween_callback(fb.queue_free)

	# Layer 3 — Flame_Particles (GPUParticles3D irregular projecting fire tongues!)
	_make_gpu_burst(
		root, 26, 0.52, 0.88,
		2.2 * scale_mult, 5.4 * scale_mult, 120.0, Vector3.UP, Vector3(0, 1.8, 0),
		0.45 * scale_mult, 1.05 * scale_mult,
		Color(1.0, 0.94, 0.58, 1.0), Color(1.0, 0.36, 0.04, 0.90), Color(0.55, 0.04, 0.02, 0.0),
		_get_smoke_mesh(), 3.6, true
	)

	# Layer 4 — Smoke_Heavy (voluminous dark billowing smoke rising behind fire)
	_make_gpu_burst(
		root, 20, 1.25, 0.72,
		1.0 * scale_mult, 2.8 * scale_mult, 85.0, Vector3.UP, Vector3(0, 1.4, 0),
		0.80 * scale_mult, 1.85 * scale_mult,
		Color(0.24, 0.16, 0.14, 0.72), Color(0.14, 0.13, 0.16, 0.55), Color(0.10, 0.10, 0.12, 0.0),
		_get_smoke_mesh(), 1.0, false
	)

	# Layer 5 — Smoke_Dust (lighter peripheral ground-hugging dust ring)
	_make_gpu_burst(
		root, 18, 0.85, 0.95,
		2.8 * scale_mult, 4.8 * scale_mult, 180.0, Vector3(1, 0.12, 0), Vector3(0, 0.35, 0),
		0.55 * scale_mult, 1.25 * scale_mult,
		Color(0.76, 0.70, 0.64, 0.52), Color(0.62, 0.58, 0.56, 0.32), Color(0.55, 0.52, 0.50, 0.0),
		_get_smoke_mesh(), 1.0, false
	)

	# Layer 6 — Sparks (ultra-fast luminous hot needles)
	_make_gpu_burst(
		root, 34, 0.48, 0.96,
		4.8 * scale_mult, 9.6 * scale_mult, 145.0, Vector3.UP, Vector3(0, -11.0, 0),
		0.65, 1.25,
		Color(1.0, 0.96, 0.75, 1.0), Color(1.0, 0.58, 0.12, 0.95), Color(1.0, 0.24, 0.04, 0.0),
		_get_spark_mesh(), 5.5, true
	)

	# Layer 7 — Embers (slow glowing incandescent embers drifting upward!)
	_make_gpu_burst(
		root, 24, 1.45, 0.65,
		0.9 * scale_mult, 2.4 * scale_mult, 110.0, Vector3.UP, Vector3(0, 1.25, 0),
		0.35, 0.72,
		Color(1.0, 0.84, 0.30, 1.0), Color(1.0, 0.38, 0.04, 0.95), Color(0.70, 0.10, 0.02, 0.0),
		_get_spark_mesh(), 4.2, true
	)

	# Layer 8 — Solid 3D Tumbling Debris chunks with real lighting & shadows!
	var deb_mat := StandardMaterial3D.new()
	deb_mat.albedo_color = Color(0.28, 0.24, 0.28)
	deb_mat.roughness = 0.78
	for i in range(10):
		var d := MeshInstance3D.new()
		d.mesh = _get_debris_mesh()
		d.material_override = deb_mat
		d.scale = Vector3.ONE * randf_range(0.65, 1.35) * scale_mult
		d.position = Vector3(randf_range(-0.2, 0.2), 0.15, randf_range(-0.2, 0.2))
		root.add_child(d)
		var ang := float(i) * TAU / 10.0 + randf_range(-0.25, 0.25)
		var dist := randf_range(1.2, 2.6) * scale_mult
		var h := randf_range(1.1, 2.2) * scale_mult
		var dst := Vector3(cos(ang) * dist, -0.10, sin(ang) * dist)
		var dtw := root.create_tween()
		dtw.tween_method(func(u: float) -> void:
			d.position = Vector3(dst.x * u, 0.15 + h * (4.0 * u * (1.0 - u)) - 0.25 * u, dst.z * u)
			d.rotation_degrees = Vector3(u * 540.0, u * 420.0, u * 310.0)
			if u > 0.75:
				d.scale = Vector3.ONE * lerpf(1.0, 0.02, (u - 0.75) / 0.25) * scale_mult
		, 0.0, 1.0, randf_range(0.52, 0.78))
		dtw.tween_callback(d.queue_free)

	# Layer 9 — Shockwave ring expanding across the stone tiles!
	spawn_shockwave(parent, world_pos, Color(1.0, 0.56, 0.14), 2.8 * scale_mult, 0.42)

	# Layer 10 — Real HDR OmniLight3D illuminating nearby heroes, walls & floor in fiery orange!
	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.48, 0.12)
	lt.light_energy = 11.5 * scale_mult
	lt.omni_range = 8.5 * scale_mult
	lt.omni_attenuation = 1.4
	lt.position = Vector3(0, 0.55, 0)
	root.add_child(lt)
	var ltw := root.create_tween()
	ltw.tween_property(lt, "light_energy", 0.0, 0.52).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	ltw.tween_callback(lt.queue_free)

	# Layer 11 — Dynamic Ground Scorch Burn Decal projected onto the carved stone tiles!
	spawn_impact_decal(parent, world_pos, Color(0.14, 0.08, 0.06), 1.55 * scale_mult, 12.0)

	# Auto-cleanup container after all particles finish
	var ctw := root.create_tween()
	ctw.tween_interval(1.85)
	ctw.tween_callback(root.queue_free)

# ==============================================================================
# 2. EXPLOSION_ENERGY (HERO / MAGIC / BLACK HOLE / VICTORY SIGNATURE BURST)
# ==============================================================================
static func spawn_explosion_energy(parent: Node3D, world_pos: Vector3, primary_col: Color, secondary_col: Color, scale_mult: float = 1.0) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var root := Node3D.new()
	root.position = world_pos + Vector3(0, 0.28, 0)
	parent.add_child(root)

	# Turbulent HDR energy shell using FIREBALL_SHADER tinted with hero/magic palette!
	var eb := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.44 * scale_mult
	sp.height = 0.88 * scale_mult
	sp.radial_segments = 22
	sp.rings = 14
	eb.mesh = sp
	var emat := ShaderMaterial.new()
	emat.shader = FIREBALL_SHADER
	emat.set_shader_parameter("core_color", Color(1.0, 0.98, 1.0, 1.0))
	emat.set_shader_parameter("mid_color", primary_col)
	emat.set_shader_parameter("edge_color", secondary_col)
	emat.set_shader_parameter("smoke_color", secondary_col.darkened(0.65))
	emat.set_shader_parameter("hdr_strength", 5.4)
	eb.material_override = emat
	eb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(eb)
	var tw := root.create_tween()
	tw.set_parallel(true)
	tw.tween_property(eb, "scale", Vector3.ONE * (1.9 * scale_mult), 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void: emat.set_shader_parameter("progress", v), 0.0, 1.0, 0.52)
	tw.chain().tween_callback(eb.queue_free)

	_make_gpu_burst(
		root, 28, 0.62, 0.92,
		2.8 * scale_mult, 7.2 * scale_mult, 160.0, Vector3.UP, Vector3(0, -3.5, 0),
		0.55, 1.15,
		Color(1.0, 1.0, 1.0, 1.0), primary_col, Color(secondary_col.r, secondary_col.g, secondary_col.b, 0.0),
		_get_spark_mesh(), 5.0, true
	)

	spawn_shockwave(parent, world_pos, primary_col, 2.5 * scale_mult, 0.38)

	var lt := OmniLight3D.new()
	lt.light_color = primary_col
	lt.light_energy = 9.0 * scale_mult
	lt.omni_range = 7.5 * scale_mult
	lt.position = Vector3(0, 0.55, 0)
	root.add_child(lt)
	var ltw := root.create_tween()
	ltw.tween_property(lt, "light_energy", 0.0, 0.44).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	ltw.tween_callback(lt.queue_free)

	var ctw := root.create_tween()
	ctw.tween_interval(1.1)
	ctw.tween_callback(root.queue_free)

# ==============================================================================
# 3. LIGHTNING_STRIKE & ELECTRIC_TRAIL (3-LAYER FORKED ENERGY BOLTS!)
# ==============================================================================
static func _build_jagged_ribbon_mesh(pts: PackedVector3Array, half_w: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := pts.size()
	if n < 2:
		return st.commit()
	# Crossed dual-plane X-ribbon so bolt stays full-width from ANY camera angle!
	for plane_i in range(2):
		var side_ref := Vector3(1, 0, 0) if plane_i == 0 else Vector3(0, 0, 1)
		for i in range(n - 1):
			var p0 := pts[i]
			var p1 := pts[i + 1]
			var seg := (p1 - p0).normalized()
			var perp := seg.cross(side_ref)
			if perp.length_squared() < 0.01:
				perp = seg.cross(Vector3.UP)
			perp = perp.normalized() * half_w
			var v0 := float(i) / float(n - 1)
			var v1 := float(i + 1) / float(n - 1)
			st.set_uv(Vector2(0.0, v0)); st.add_vertex(p0 - perp)
			st.set_uv(Vector2(1.0, v0)); st.add_vertex(p0 + perp)
			st.set_uv(Vector2(1.0, v1)); st.add_vertex(p1 + perp)
			st.set_uv(Vector2(0.0, v0)); st.add_vertex(p0 - perp)
			st.set_uv(Vector2(1.0, v1)); st.add_vertex(p1 + perp)
			st.set_uv(Vector2(0.0, v1)); st.add_vertex(p1 - perp)
	return st.commit()

static func _make_jagged_points(a: Vector3, b: Vector3, segs: int, jitter: float) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var p := a.lerp(b, t)
		if i > 0 and i < segs:
			var env := sin(t * PI)
			p += Vector3(randf_range(-jitter, jitter), randf_range(-jitter * 0.6, jitter * 0.6), randf_range(-jitter, jitter)) * env
		pts.append(p)
	return pts

static func spawn_lightning_strike(parent: Node3D, from_pos: Vector3, to_pos: Vector3, core_col: Color = Color(0.95, 0.98, 1.0), aura_col: Color = Color(0.68, 0.20, 1.0)) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var root := Node3D.new()
	parent.add_child(root)

	var main_pts := _make_jagged_points(from_pos, to_pos, 11, 0.34)
	# Layer 1 — Razor-bright thin electric core + Layer 2 — Thick glowing violet/cyan outer halo
	var core_mat := ShaderMaterial.new()
	core_mat.shader = LIGHTNING_SHADER
	core_mat.set_shader_parameter("core_color", core_col)
	core_mat.set_shader_parameter("aura_color", aura_col)
	core_mat.set_shader_parameter("hdr_power", 7.8)
	core_mat.set_shader_parameter("fade_alpha", 1.0)

	var halo_mat := ShaderMaterial.new()
	halo_mat.shader = LIGHTNING_SHADER
	halo_mat.set_shader_parameter("core_color", aura_col.lightened(0.35))
	halo_mat.set_shader_parameter("aura_color", aura_col)
	halo_mat.set_shader_parameter("hdr_power", 3.6)
	halo_mat.set_shader_parameter("fade_alpha", 0.78)

	var core_mi := MeshInstance3D.new()
	core_mi.mesh = _build_jagged_ribbon_mesh(main_pts, 0.055)
	core_mi.material_override = core_mat
	core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(core_mi)

	var halo_mi := MeshInstance3D.new()
	halo_mi.mesh = _build_jagged_ribbon_mesh(main_pts, 0.165)
	halo_mi.material_override = halo_mat
	halo_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(halo_mi)

	# Layer 3 — 3 secondary forked lightning branches + flying energy sparks!
	for bi in range(3):
		var idx := clampi(2 + bi * 3, 1, main_pts.size() - 2)
		var b_start := main_pts[idx]
		var b_end := b_start + Vector3(randf_range(-0.95, 0.95), randf_range(-0.85, 0.35), randf_range(-0.95, 0.95))
		var b_pts := _make_jagged_points(b_start, b_end, 5, 0.18)
		var bmi := MeshInstance3D.new()
		bmi.mesh = _build_jagged_ribbon_mesh(b_pts, 0.036)
		bmi.material_override = core_mat
		bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bmi)

	var sp_root := Node3D.new()
	sp_root.position = to_pos + Vector3(0, 0.25, 0)
	root.add_child(sp_root)
	_make_gpu_burst(
		sp_root, 22, 0.42, 0.95,
		3.2, 7.5, 160.0, Vector3.UP, Vector3(0, -6.0, 0),
		0.55, 1.05,
		Color.WHITE, aura_col.lightened(0.25), Color(aura_col.r, aura_col.g, aura_col.b, 0.0),
		_get_spark_mesh(), 5.8, true
	)

	var lt := OmniLight3D.new()
	lt.light_color = aura_col.lerp(Color(0.75, 0.92, 1.0), 0.45)
	lt.light_energy = 10.0
	lt.omni_range = 7.5
	lt.position = to_pos + Vector3(0, 0.75, 0)
	root.add_child(lt)

	spawn_shockwave(parent, to_pos, aura_col, 1.9, 0.34)
	spawn_impact_decal(parent, to_pos, aura_col.darkened(0.65), 1.15, 9.0)

	var tw := root.create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(a: float) -> void:
		core_mat.set_shader_parameter("fade_alpha", a)
		halo_mat.set_shader_parameter("fade_alpha", a * 0.78)
	, 1.0, 0.0, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(lt, "light_energy", 0.0, 0.32)
	tw.chain().tween_interval(0.32)
	tw.tween_callback(root.queue_free)

static func spawn_electric_trail(parent: Node3D, from_pos: Vector3, to_pos: Vector3, col: Color = Color(0.22, 0.88, 1.0)) -> void:
	spawn_lightning_strike(parent, from_pos + Vector3(0, 0.45, 0), to_pos + Vector3(0, 0.45, 0), Color(0.96, 1.0, 1.0), col)

# ==============================================================================
# 4. PLASMA_PROJECTILE, MAGIC_SHIELD, SHOCKWAVE, SMOKE_DUST, IMPACT_DECAL
# ==============================================================================
static func spawn_plasma_projectile(parent: Node3D, from_pos: Vector3, to_pos: Vector3, col: Color, travel_time: float = 0.22) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var proj := Node3D.new()
	proj.position = from_pos
	parent.add_child(proj)

	var core := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.14
	sp.height = 0.28
	core.mesh = sp
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col * 4.5
	core.material_override = mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	proj.add_child(core)

	var lt := OmniLight3D.new()
	lt.light_color = col
	lt.light_energy = 5.5
	lt.omni_range = 4.8
	proj.add_child(lt)

	spawn_electric_trail(parent, from_pos - Vector3(0, 0.35, 0), to_pos - Vector3(0, 0.35, 0), col)

	var tw := proj.create_tween()
	tw.tween_property(proj, "position", to_pos, travel_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if is_instance_valid(parent):
			spawn_explosion_energy(parent, to_pos - Vector3(0, 0.35, 0), col, col.lerp(Color(1.0, 0.3, 0.8), 0.45), 0.78)
		proj.queue_free()
	)

static func spawn_magic_shield(parent: Node3D, world_pos: Vector3, col: Color) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var dome := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.62
	sp.height = 1.24
	sp.radial_segments = 24
	sp.rings = 14
	dome.mesh = sp
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(col.r * 2.2, col.g * 2.2, col.b * 2.2, 0.48)
	dome.material_override = mat
	dome.position = world_pos + Vector3(0, 0.56, 0)
	dome.scale = Vector3(0.25, 0.25, 0.25)
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(dome)

	var tw := dome.create_tween()
	tw.set_parallel(true)
	tw.tween_property(dome, "scale", Vector3.ONE * 1.15, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(mat, "albedo_color:a", 0.0, 0.38)
	tw.parallel().tween_property(dome, "scale", Vector3.ONE * 1.45, 0.38)
	tw.chain().tween_callback(dome.queue_free)

static func spawn_shockwave(parent: Node3D, world_pos: Vector3, col: Color, max_radius: float = 2.2, duration: float = 0.38) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var sw := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(max_radius * 2.0, max_radius * 2.0)
	sw.mesh = q
	var sm := ShaderMaterial.new()
	sm.shader = SHOCKWAVE_SHADER
	sm.set_shader_parameter("ring_color", col)
	sm.set_shader_parameter("progress", 0.0)
	sm.set_shader_parameter("hdr_power", 4.0)
	sw.material_override = sm
	sw.position = Vector3(world_pos.x, 0.138, world_pos.z)
	sw.rotation_degrees = Vector3(-90, 0, 0)
	sw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sw)

	var tw := sw.create_tween()
	tw.tween_method(func(v: float) -> void: sm.set_shader_parameter("progress", v), 0.0, 1.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(sw.queue_free)

static func spawn_smoke_and_dust(parent: Node3D, world_pos: Vector3, tint: Color, scale_mult: float = 1.0) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var root := Node3D.new()
	root.position = world_pos + Vector3(0, 0.18, 0)
	parent.add_child(root)
	_make_gpu_burst(
		root, 16, 0.72, 0.85,
		1.4 * scale_mult, 3.2 * scale_mult, 140.0, Vector3.UP, Vector3(0, 0.85, 0),
		0.55 * scale_mult, 1.25 * scale_mult,
		Color(tint.r, tint.g, tint.b, 0.62), Color(tint.r * 0.75, tint.g * 0.75, tint.b * 0.75, 0.36), Color(0.2, 0.2, 0.2, 0.0),
		_get_smoke_mesh(), 1.0, false
	)
	var tw := root.create_tween()
	tw.tween_interval(1.0)
	tw.tween_callback(root.queue_free)

static func spawn_impact_decal(parent: Node3D, world_pos: Vector3, tint: Color, radius: float = 1.25, hold_sec: float = 10.0) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var dec := Decal.new()
	dec.texture_albedo = _get_scorch_texture()
	dec.modulate = Color(tint.r, tint.g, tint.b, 0.88)
	dec.size = Vector3(radius * 2.0, 0.65, radius * 2.0)
	dec.position = Vector3(world_pos.x, 0.12, world_pos.z)
	parent.add_child(dec)

	var tw := dec.create_tween()
	tw.tween_interval(hold_sec)
	tw.tween_property(dec, "modulate:a", 0.0, 2.2)
	tw.tween_callback(dec.queue_free)

# ==============================================================================
# 5. QUALITY BUDGET HELPER (MOBILE / MEDIUM / HIGH OPTIMIZATION)
# ==============================================================================
static func get_fx_budget_scale() -> float:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		var gs := tree.root.get_node_or_null("GameState")
		if gs != null and gs.app_settings is Dictionary:
			var q: String = GraphicsQualityManager.normalize_quality(str(gs.app_settings.get("fx_quality", GraphicsQualityManager.PROFILE_HIGH_QUALITY)))
			return GraphicsQualityManager.get_particle_scale(q)
	return 1.0

# ==============================================================================
# 6. NINJA SMOKE BOMB VANISH & REVEAL (EXPLOSIVE VOLUMETRIC SMOKE CLOUD!)
# ==============================================================================
static func spawn_ninja_smoke_vanish(parent: Node3D, world_pos: Vector3, accent_col: Color = Color(0.68, 0.34, 1.0)) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var q := get_fx_budget_scale()
	var root := Node3D.new()
	root.position = world_pos + Vector3(0, 0.32, 0)
	parent.add_child(root)

	# Expanding volumetric multi-puff ninja smoke bomb cloud!
	var puff_cnt := maxi(6, int(roundf(14.0 * q)))
	var puff_m := _get_smoke_mesh()
	for i in range(puff_cnt):
		var pm := StandardMaterial3D.new()
		var is_core := (i < 4)
		var col := Color(0.92, 0.88, 1.0, 0.96) if is_core else Color(0.28, 0.16, 0.48, 0.92).lerp(accent_col, 0.25)
		pm.albedo_color = col
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.roughness = 0.88
		pm.emission_enabled = true
		pm.emission = accent_col if not is_core else Color(0.85, 0.72, 1.0)
		pm.emission_energy_multiplier = 0.55 if is_core else 0.28
		var mi := MeshInstance3D.new()
		mi.mesh = puff_m
		mi.material_override = pm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ang := float(i) * TAU / float(puff_cnt) + randf_range(-0.2, 0.2)
		var r := randf_range(0.10, 0.34) if is_core else randf_range(0.28, 0.58)
		mi.position = Vector3(cos(ang) * r, randf_range(-0.08, 0.55), sin(ang) * r)
		mi.scale = Vector3.ONE * 0.25
		root.add_child(mi)
		var target_p := mi.position + Vector3(cos(ang) * randf_range(0.42, 0.92), randf_range(0.35, 1.05), sin(ang) * randf_range(0.42, 0.92))
		var target_s := Vector3.ONE * randf_range(1.25, 2.05)
		var dur := randf_range(0.68, 1.12)
		var tw := root.create_tween()
		tw.set_parallel(true)
		tw.tween_property(mi, "position", target_p, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(mi, "scale", target_s, dur * 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(pm, "albedo_color:a", 0.0, dur).set_delay(dur * 0.22)
		tw.chain().tween_callback(mi.queue_free)

	_make_gpu_burst(
		root, maxi(10, int(roundf(28.0 * q))), 0.82, 0.92,
		2.0, 5.2, 165.0, Vector3.UP, Vector3(0, 0.6, 0),
		0.55, 1.35,
		Color(0.95, 0.85, 1.0, 0.95), accent_col, Color(0.16, 0.08, 0.32, 0.0),
		_get_spark_mesh(), 4.4, true
	)

	spawn_shockwave(parent, world_pos, accent_col, 2.35, 0.42)
	var lt := OmniLight3D.new()
	lt.light_color = accent_col
	lt.light_energy = 8.5
	lt.omni_range = 6.5
	lt.position = Vector3(0, 0.55, 0)
	root.add_child(lt)
	var ltw := root.create_tween()
	ltw.tween_property(lt, "light_energy", 0.0, 0.42)
	ltw.tween_callback(lt.queue_free)

	var ctw := root.create_tween()
	ctw.tween_interval(1.35)
	ctw.tween_callback(root.queue_free)

static func spawn_ninja_smoke_reveal(parent: Node3D, world_pos: Vector3, hero_col: Color) -> void:
	spawn_ninja_smoke_vanish(parent, world_pos, hero_col.lightened(0.18))
	spawn_magic_shield(parent, world_pos, hero_col)

# ==============================================================================
# 7. PLANCHE 07 CUSTOMIZABLE VFX: TRAILS, SPAWN, IMPACT & VICTORY SIGNATURES!
# ==============================================================================
static func spawn_movement_trail(parent: Node3D, from_pos: Vector3, to_pos: Vector3, trail_style: String, primary_col: Color, secondary_col: Color) -> void:
	if parent == null or not is_instance_valid(parent) or trail_style == "none" or trail_style.is_empty():
		return
	var q := get_fx_budget_scale()
	var segs := maxi(5, int(roundf(10.0 * q)))
	var root := Node3D.new()
	parent.add_child(root)

	if trail_style == "trail_lightning":
		spawn_lightning_strike(parent, from_pos + Vector3(0, 0.38, 0), to_pos + Vector3(0, 0.38, 0), Color(0.96, 1.0, 1.0), primary_col)
		root.queue_free()
		return

	var orb_m := SphereMesh.new()
	orb_m.radius = 0.14
	orb_m.height = 0.28
	orb_m.radial_segments = 10
	orb_m.rings = 6
	var ring_m := TorusMesh.new()
	ring_m.inner_radius = 0.18
	ring_m.outer_radius = 0.25
	ring_m.rings = 16

	for i in range(segs):
		var u := float(i) / float(maxi(1, segs - 1))
		var p := from_pos.lerp(to_pos, u)
		p.y += 0.22 + 0.36 * (4.0 * u * (1.0 - u))
		var mat := StandardMaterial3D.new()
		var col := primary_col.lerp(secondary_col, u)
		mat.albedo_color = Color(col.r * 2.8, col.g * 2.8, col.b * 2.8, 0.90)
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var mi := MeshInstance3D.new()
		mi.mesh = ring_m if trail_style == "trail_rings" else orb_m
		mi.material_override = mat
		mi.position = p
		if trail_style == "trail_rings":
			mi.rotation_degrees = Vector3(90, rad_to_deg(atan2(to_pos.x - from_pos.x, to_pos.z - from_pos.z)), 0)
		var base_s := lerpf(0.45, 1.15, sin(u * PI))
		mi.scale = Vector3.ONE * base_s
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		var tw := root.create_tween()
		tw.tween_interval(u * 0.12)
		tw.set_parallel(true)
		tw.tween_property(mi, "scale", Vector3.ONE * 0.04, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(mi, "position:y", p.y + (0.28 if trail_style == "trail_flame" else 0.06), 0.42)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.42)
		tw.chain().tween_callback(mi.queue_free)

	var ctw := root.create_tween()
	ctw.tween_interval(0.75)
	ctw.tween_callback(root.queue_free)

static func spawn_custom_spawn_fx(parent: Node3D, world_pos: Vector3, spawn_style: String, primary_col: Color, secondary_col: Color) -> void:
	if parent == null or not is_instance_valid(parent) or spawn_style == "none" or spawn_style.is_empty():
		return
	var root := Node3D.new()
	root.position = world_pos
	parent.add_child(root)

	# Restrained entrance aura + ground rings (rich color, ZERO blinding white HDR bloom!)
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.26
	cyl.bottom_radius = 0.38
	cyl.height = 1.65
	cyl.radial_segments = 18
	beam.mesh = cyl
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_color = Color(primary_col.r * 1.05, primary_col.g * 1.05, primary_col.b * 1.05, 0.30)
	beam.material_override = bmat
	beam.position = Vector3(0, 0.82, 0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beam)

	var btw := root.create_tween()
	btw.set_parallel(true)
	btw.tween_property(beam, "scale", Vector3(0.10, 1.10, 0.10), 0.48).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	btw.tween_property(bmat, "albedo_color:a", 0.0, 0.48)
	btw.chain().tween_callback(beam.queue_free)

	for ri in range(2):
		var rm := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.38
		tm.outer_radius = 0.46
		rm.mesh = tm
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var rc := primary_col if ri % 2 == 0 else secondary_col
		rmat.albedo_color = Color(rc.r * 1.10, rc.g * 1.10, rc.b * 1.10, 0.58)
		rm.material_override = rmat
		rm.position = Vector3(0, 0.08 + float(ri) * 0.16, 0)
		rm.scale = Vector3(1.0, 0.30, 1.0)
		rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(rm)
		var rtw := root.create_tween()
		rtw.tween_interval(float(ri) * 0.08)
		rtw.set_parallel(true)
		rtw.tween_property(rm, "position:y", 0.95 + float(ri) * 0.22, 0.46).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		rtw.tween_property(rm, "scale", Vector3(1.38, 0.30, 1.38), 0.46)
		rtw.tween_property(rmat, "albedo_color:a", 0.0, 0.46)
		rtw.chain().tween_callback(rm.queue_free)

	spawn_shockwave(parent, world_pos, primary_col, 1.65, 0.36)
	var ctw := root.create_tween()
	ctw.tween_interval(0.75)
	ctw.tween_callback(root.queue_free)

static func spawn_custom_impact_fx(parent: Node3D, world_pos: Vector3, impact_style: String, primary_col: Color, secondary_col: Color) -> void:
	if parent == null or not is_instance_valid(parent) or impact_style == "none" or impact_style.is_empty():
		return
	match impact_style:
		"impact_fire":
			spawn_explosion_energy(parent, world_pos, Color(1.0, 0.42, 0.08), Color(1.0, 0.86, 0.16), 0.72)
		"impact_ice":
			spawn_shockwave(parent, world_pos, Color(0.24, 0.94, 1.0), 1.85, 0.36)
			spawn_explosion_energy(parent, world_pos, Color(0.32, 0.95, 1.0), Color(0.86, 0.98, 1.0), 0.62)
		"impact_lightning":
			spawn_lightning_strike(parent, world_pos + Vector3(0, 2.6, 0), world_pos, Color.WHITE, primary_col)
		_:
			spawn_shockwave(parent, world_pos, primary_col, 1.75, 0.34)
			spawn_explosion_energy(parent, world_pos, primary_col, secondary_col, 0.58)

static func spawn_custom_victory_fx(parent: Node3D, world_pos: Vector3, victory_style: String, primary_col: Color, secondary_col: Color) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	spawn_custom_spawn_fx(parent, world_pos, victory_style, primary_col, secondary_col)
	spawn_explosion_energy(parent, world_pos + Vector3(0, 0.5, 0), primary_col, secondary_col, 1.25)
	if victory_style == "victory_lightning":
		spawn_lightning_strike(parent, world_pos + Vector3(0, 5.5, 0), world_pos, Color.WHITE, primary_col)
