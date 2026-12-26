extends Node3D
class_name Pawn3D

signal expression_changed(player_id: int, expr: String)

const BODY_CENTER_Y: float = 0.545
const BODY_RADIUS: float = 0.365
const BODY_SCALE := Vector3(1.045, 0.99, 1.02)

const VELVET_SATIN_SHADER: Shader = preload("res://shaders/organic_velvet_satin.gdshader")
const ACCESSORY_PBR_SHADER: Shader = preload("res://shaders/accessory_pbr.gdshader")
const SOFT_SHADOW_SHADER: Shader = preload("res://shaders/soft_ground_shadow.gdshader")

static var _mesh_cache: Dictionary = {}

var player_id: int = 0
var char_id: String = "bleu"
var base_color: Color = Color(0.04, 0.44, 1.0)
var accent_color: Color = Color(0.28, 0.86, 1.0)
var is_active_turn: bool = false
var is_stealth: bool = false
var is_hidden_from_viewer: bool = false
var current_expression: String = "idle"
var anim_tempo: float = 1.0
var equipped_cosmetics: Dictionary = {}

var _visual_root: Node3D
var _body_pivot: Node3D
var _face_root: Node3D
var _accessory_root: Node3D
var _cosmetic_root: Node3D
var _ring_mesh: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _ring_allowed: bool = true
var _shadow_disc: MeshInstance3D
var _shadow_mat: ShaderMaterial
var _body_mat: Material
var _limb_mat: Material
var _leg_mat: Material
var _stealth_mat: StandardMaterial3D
var _stealth_entries: Array[Dictionary] = []
var _all_mats: Array[StandardMaterial3D] = []
var _active_tween: Tween = null
var _turn_tween: Tween = null

# Articulated limbs & accessories
var _left_arm: Node3D
var _right_arm: Node3D
var _left_foot: Node3D
var _right_foot: Node3D
var _left_hand_root: Node3D
var _right_hand_root: Node3D
var _left_wrist_root: Node3D
var _right_wrist_root: Node3D
var _left_leg_root: Node3D
var _right_leg_root: Node3D
var _left_shoe_root: Node3D
var _right_shoe_root: Node3D
var _feet_fx_root: Node3D
var _glasses_root: Node3D
var _crown_root: Node3D
var _spring_root: Node3D
var _tuft_root: Node3D
var _cape_root: Node3D
var _bandana_tails_root: Node3D
var _wings_left_root: Node3D
var _wings_right_root: Node3D
var _jetpack_flames_root: Node3D
var _back_banner_root: Node3D
var _halo_root: Node3D
var _flame_aura_root: Node3D

# Articulated face parts
var _left_eye: Node3D
var _right_eye: Node3D
var _left_pupil: Node3D
var _right_pupil: Node3D
var _left_squint: Node3D
var _right_squint: Node3D
var _left_spiral: Node3D
var _right_spiral: Node3D
var _left_brow: Node3D
var _right_brow: Node3D
var _left_lid: MeshInstance3D
var _right_lid: MeshInstance3D
var _cheek_left: MeshInstance3D
var _cheek_right: MeshInstance3D
var _joy_tear_left: MeshInstance3D
var _joy_tear_right: MeshInstance3D

# Sculpted 3D curved mouths
var _mouth_smile: Node3D
var _mouth_smirk: Node3D
var _mouth_grin: Node3D
var _mouth_open: Node3D
var _mouth_angry: Node3D
var _mouth_shock: Node3D
var _mouth_cry: Node3D
var _mouth_dizzy: Node3D
var _mouth_frown: Node3D

# 3D Emotion VFX & Props
var _dizzy_stars: Node3D
var _steam_left: Node3D
var _steam_right: Node3D
var _sweat_drop: MeshInstance3D
var _sweat_drop_2: MeshInstance3D
var _tear_left: Node3D
var _tear_right: Node3D
var _rage_aura: MeshInstance3D
var _hammer_prop: Node3D

var _bob_time: float = 0.0
var _expr_timer: float = 0.0
var _talk_timer: float = 0.0
var _talk_phase: float = 0.0
var _blink_timer: float = 2.6
var _blink_elapsed: float = -1.0
var _is_animating: bool = false
var _is_victory_dancing: bool = false
var is_spectating_arena: bool = false
var _spectate_arena_center: Vector3 = Vector3(0.0, 0.11, 0.0)
var is_panicking: bool = false
var _panic_time: float = 0.0
var _facing_yaw: float = 0.0
var _saved_yaw_before_talk: float = 0.0
var _has_saved_talk_yaw: bool = false

func setup(p_id: int, p_char_id: String, p_color: Color, p_accent: Color, p_anim_tempo: float = 1.0, p_cosmetics: Dictionary = {}) -> void:
	player_id = p_id
	char_id = p_char_id
	base_color = p_color
	accent_color = p_accent
	anim_tempo = clampf(p_anim_tempo, 0.75, 1.45)
	_bob_time = float(p_id) * 1.4
	if p_cosmetics.is_empty():
		equipped_cosmetics = GameState.get_default_outfit_for_char(p_char_id)
	else:
		equipped_cosmetics = p_cosmetics.duplicate(true)
	_build_character()
	set_expression("idle", 0.0)

func _exit_tree() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null
	if _turn_tween != null and _turn_tween.is_valid():
		_turn_tween.kill()
	_turn_tween = null

func set_ring_visible(vis: bool) -> void:
	_ring_allowed = vis
	if _ring_mesh != null:
		_ring_mesh.visible = (_ring_allowed and is_active_turn)

func is_busy_animating() -> bool:
	return _is_animating

func apply_cosmetics(p_cosmetics: Dictionary) -> void:
	equipped_cosmetics = p_cosmetics.duplicate(true)
	if _body_pivot == null:
		return
	_rebuild_cosmetics()
	_apply_expression_pose()

func _make_mat(col: Color, roughness: float = 0.34, metallic: float = 0.02, emission_energy: float = 0.0, emission_col: Color = Color.BLACK, track_stealth: bool = true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = roughness
	m.metallic = metallic
	m.metallic_specular = 0.28
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission_col if emission_col != Color.BLACK else col
		m.emission_energy_multiplier = emission_energy
	if track_stealth:
		_all_mats.append(m)
	return m

func _make_velvet_mat(col: Color, rough: float = 0.48, sheen: float = 0.20, sss: float = 0.24, grain: float = 0.018, limb_mode: int = 0) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = VELVET_SATIN_SHADER
	sm.set_shader_parameter("albedo_color", col)
	sm.set_shader_parameter("satin_roughness", rough)
	sm.set_shader_parameter("sheen_strength", sheen)
	sm.set_shader_parameter("sss_strength", sss)
	sm.set_shader_parameter("micro_grain_strength", grain)
	sm.set_shader_parameter("body_center_y", BODY_CENTER_Y)
	sm.set_shader_parameter("body_radius", BODY_RADIUS)
	sm.set_shader_parameter("ao_is_limb", float(limb_mode))
	return sm

func _make_accessory_mat(col: Color, mat_class: int, pat_scale: float = 85.0, relief: float = 0.08, rough: float = 0.78, metal: float = 0.0, emit: float = 0.0) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = ACCESSORY_PBR_SHADER
	sm.set_shader_parameter("albedo_color", col)
	sm.set_shader_parameter("material_class", mat_class)
	sm.set_shader_parameter("pattern_scale", pat_scale)
	sm.set_shader_parameter("relief_strength", relief)
	sm.set_shader_parameter("roughness_val", rough)
	sm.set_shader_parameter("metallic_val", metal)
	sm.set_shader_parameter("emission_strength", emit)
	return sm

func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, cast_sh: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if mat is ShaderMaterial:
		_stealth_entries.append({"mesh": mi, "mat": mat})
	return mi

# ==============================================================================
# PROCEDURAL 3D SCULPTURE PRIMITIVES (SMOOTH LOFTED TUBES, CURVED FACIAL MESHES)
# ==============================================================================

func _ellipsoid_point(nx: float, ny: float, nz: float, margin: float = 0.0) -> Vector3:
	var dir := Vector3(nx, ny, nz).normalized()
	return Vector3(
		dir.x * (BODY_RADIUS * BODY_SCALE.x + margin),
		dir.y * (BODY_RADIUS * BODY_SCALE.y + margin),
		dir.z * (BODY_RADIUS * BODY_SCALE.z + margin)
	)

func _build_tube_mesh(points: PackedVector3Array, radii: PackedFloat32Array, radial_segs: int = 12, cap_ends: bool = true) -> ArrayMesh:
	var n := points.size()
	if n >= 2:
		var mid_i := n / 2
		var ckey := "tube_%d_%d_%s_%s_%s_%s_%.4f_%.4f" % [
			n, radial_segs, str(cap_ends),
			str(points[0]), str(points[mid_i]), str(points[n - 1]),
			radii[0], radii[radii.size() - 1],
		]
		if _mesh_cache.has(ckey):
			return _mesh_cache[ckey]
		var built := _build_tube_mesh_uncached(points, radii, radial_segs, cap_ends)
		_mesh_cache[ckey] = built
		return built
	var empty_st := SurfaceTool.new()
	empty_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return empty_st.commit()

func _build_tube_mesh_uncached(points: PackedVector3Array, radii: PackedFloat32Array, radial_segs: int = 12, cap_ends: bool = true) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := points.size()
	if n < 2:
		return st.commit()

	var tangents: Array[Vector3] = []
	for i in range(n):
		var t: Vector3
		if i == 0:
			t = (points[1] - points[0]).normalized()
		elif i == n - 1:
			t = (points[n - 1] - points[n - 2]).normalized()
		else:
			t = (points[i + 1] - points[i - 1]).normalized()
		if t.length_squared() < 1e-6:
			t = Vector3.UP
		tangents.append(t)

	# Parallel-transport (Bishop) frame to avoid twisting
	var up_ref := Vector3.UP if absf(tangents[0].dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
	var norm_v := tangents[0].cross(up_ref).normalized()
	var binorm_v := tangents[0].cross(norm_v).normalized()

	var rings: Array[PackedVector3Array] = []
	for i in range(n):
		if i > 0:
			var rot_axis := tangents[i - 1].cross(tangents[i])
			var sin_a := rot_axis.length()
			if sin_a > 1e-5:
				var cos_a := clampf(tangents[i - 1].dot(tangents[i]), -1.0, 1.0)
				var q := Quaternion(rot_axis / sin_a, atan2(sin_a, cos_a))
				norm_v = (q * norm_v).normalized()
				binorm_v = tangents[i].cross(norm_v).normalized()
		var r := radii[mini(i, radii.size() - 1)]
		var ring := PackedVector3Array()
		for j in range(radial_segs):
			var ang := float(j) * TAU / float(radial_segs)
			ring.append(points[i] + (norm_v * cos(ang) + binorm_v * sin(ang)) * r)
		rings.append(ring)

	for i in range(n - 1):
		var r0 := rings[i]
		var r1 := rings[i + 1]
		for j in range(radial_segs):
			var jn := (j + 1) % radial_segs
			st.add_vertex(r0[j])
			st.add_vertex(r1[j])
			st.add_vertex(r1[jn])
			st.add_vertex(r0[j])
			st.add_vertex(r1[jn])
			st.add_vertex(r0[jn])

	if cap_ends:
		# Smooth multi-ring hemispherical dome caps (ZERO sharp faceted cones or inverted tip normals!)
		var start_t := tangents[0]
		var start_r := radii[0]
		var s_rings: Array[PackedVector3Array] = [rings[0]]
		for k in range(1, 3):
			var phi := float(k) * (PI * 0.5) / 3.0
			var c_scale := cos(phi)
			var d_ext := sin(phi) * start_r * 0.92
			var sr := PackedVector3Array()
			for j in range(radial_segs):
				var off := rings[0][j] - points[0]
				sr.append(points[0] - start_t * d_ext + off * c_scale)
			s_rings.append(sr)
		for k in range(s_rings.size() - 1):
			for j in range(radial_segs):
				var jn := (j + 1) % radial_segs
				st.add_vertex(s_rings[k][j]); st.add_vertex(s_rings[k][jn]); st.add_vertex(s_rings[k + 1][jn])
				st.add_vertex(s_rings[k][j]); st.add_vertex(s_rings[k + 1][jn]); st.add_vertex(s_rings[k + 1][j])
		var start_tip := points[0] - start_t * (start_r * 0.94)
		var s_last := s_rings[s_rings.size() - 1]
		for j in range(radial_segs):
			var jn := (j + 1) % radial_segs
			st.add_vertex(start_tip); st.add_vertex(s_last[j]); st.add_vertex(s_last[jn])

		var end_t := tangents[n - 1]
		var end_r := radii[radii.size() - 1]
		var e_rings: Array[PackedVector3Array] = [rings[n - 1]]
		for k in range(1, 3):
			var phi := float(k) * (PI * 0.5) / 3.0
			var c_scale := cos(phi)
			var d_ext := sin(phi) * end_r * 0.92
			var er := PackedVector3Array()
			for j in range(radial_segs):
				var off := rings[n - 1][j] - points[n - 1]
				er.append(points[n - 1] + end_t * d_ext + off * c_scale)
			e_rings.append(er)
		for k in range(e_rings.size() - 1):
			for j in range(radial_segs):
				var jn := (j + 1) % radial_segs
				st.add_vertex(e_rings[k][j]); st.add_vertex(e_rings[k + 1][j]); st.add_vertex(e_rings[k + 1][jn])
				st.add_vertex(e_rings[k][j]); st.add_vertex(e_rings[k + 1][jn]); st.add_vertex(e_rings[k][jn])
		var end_tip := points[n - 1] + end_t * (end_r * 0.94)
		var e_last := e_rings[e_rings.size() - 1]
		for j in range(radial_segs):
			var jn := (j + 1) % radial_segs
			st.add_vertex(end_tip); st.add_vertex(e_last[jn]); st.add_vertex(e_last[j])

	st.generate_normals()
	return st.commit()

func _orb_rx() -> float:
	return BODY_RADIUS * BODY_SCALE.x

func _orb_ry() -> float:
	return BODY_RADIUS * BODY_SCALE.y

func _orb_rz() -> float:
	return BODY_RADIUS * BODY_SCALE.z

func _orb_z_at(x: float, y: float) -> float:
	var rx := _orb_rx()
	var ry := _orb_ry()
	return sqrt(maxf(0.02, 1.0 - (x * x) / (rx * rx) - (y * y) / (ry * ry))) * _orb_rz()

func _build_curved_arc_tube(x_span: float, y_center: float, y_curve: float, radius: float, segs: int = 16, surface_offset: float = 0.008, asym_tilt: float = 0.0) -> ArrayMesh:
	var pts := PackedVector3Array()
	var rads := PackedFloat32Array()
	for i in range(segs + 1):
		var t := lerpf(-1.0, 1.0, float(i) / float(segs))
		var x := t * x_span
		var y := y_center + y_curve * (t * t) + asym_tilt * t
		var z := _orb_z_at(x, y)
		pts.append(Vector3(x, y, z + surface_offset))
		var taper := 0.72 + 0.28 * (1.0 - t * t)
		rads.append(radius * taper)
	return _build_tube_mesh(pts, rads, 10, true)

func _build_organic_body_mesh() -> ArrayMesh:
	var ckey := "organic_body_%.3f_%.3f" % [BODY_RADIUS, BODY_CENTER_Y]
	if _mesh_cache.has(ckey):
		return _mesh_cache[ckey]
	# Sculpted continuous organic head-body mass (NOT a rigid mathematical sphere!):
	# - Generous soft cheeks around mid-lower front flanks
	# - Softly tapered compact lower hip base meeting the sturdy legs
	# - Gentle ovoid upper skull crown
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lat_segs := 32
	var lon_segs := 48
	var rx := _orb_rx()
	var ry := _orb_ry()
	var rz := _orb_rz()
	var grid: Array[PackedVector3Array] = []
	for i in range(lat_segs + 1):
		var v := float(i) / float(lat_segs)
		var phi := lerpf(-PI * 0.5, PI * 0.5, v)
		var ny := sin(phi)
		var ring_r := cos(phi)
		# Subtle sculpted organic profile variations:
		var base_taper := 1.0 - 0.048 * smoothstep(-0.32, -1.0, ny)
		var crown_taper := 1.0 - 0.026 * smoothstep(0.42, 1.0, ny)
		var belly_warmth := 1.0 + 0.018 * exp(-pow((ny + 0.14) / 0.36, 2.0))
		var row := PackedVector3Array()
		for j in range(lon_segs + 1):
			var u := float(j) / float(lon_segs)
			var theta := u * TAU
			var nx := cos(theta) * ring_r
			var nz := sin(theta) * ring_r
			# Soft generous lower cheeks on front-lateral flanks (nz > 0, |nx| ~ 0.6)
			var cheek_band := exp(-pow((ny + 0.16) / 0.30, 2.0)) * maxf(0.0, nz) * pow(absf(nx), 0.65)
			var radial_mod := base_taper * crown_taper * belly_warmth + cheek_band * 0.026
			var px := nx * rx * radial_mod
			var py := BODY_CENTER_Y + ny * ry
			var pz := nz * rz * radial_mod
			row.append(Vector3(px, py, pz))
		grid.append(row)

	for i in range(lat_segs):
		for j in range(lon_segs):
			# CW winding viewed from outside -> outward-facing normals (100% solid front shell!)
			st.add_vertex(grid[i][j])
			st.add_vertex(grid[i + 1][j + 1])
			st.add_vertex(grid[i + 1][j])
			st.add_vertex(grid[i][j])
			st.add_vertex(grid[i][j + 1])
			st.add_vertex(grid[i + 1][j + 1])
	st.generate_normals()
	var res := st.commit()
	_mesh_cache[ckey] = res
	return res

func _build_flat_bottom_foot(rx: float, ry: float, rz: float) -> ArrayMesh:
	var ckey := "foot_%.3f_%.3f_%.3f" % [rx, ry, rz]
	if _mesh_cache.has(ckey):
		return _mesh_cache[ckey]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lat_segs := 10
	var lon_segs := 20
	var grid: Array[PackedVector3Array] = []
	for i in range(lat_segs + 1):
		var v := float(i) / float(lat_segs)
		var phi := v * (PI * 0.5)
		var y := sin(phi) * ry
		var ring_r := cos(phi)
		var ring := PackedVector3Array()
		for j in range(lon_segs):
			var theta := float(j) * TAU / float(lon_segs)
			var cx := cos(theta) * rx * ring_r
			var cz := sin(theta) * rz * ring_r
			# Slightly wider toe in +Z, rounded heel in -Z
			if cz > 0.0:
				cx *= 1.06
			ring.append(Vector3(cx, y, cz))
		grid.append(ring)
	for i in range(lat_segs):
		for j in range(lon_segs):
			var jn := (j + 1) % lon_segs
			st.add_vertex(grid[i][j])
			st.add_vertex(grid[i][jn])
			st.add_vertex(grid[i + 1][jn])
			st.add_vertex(grid[i][j])
			st.add_vertex(grid[i + 1][jn])
			st.add_vertex(grid[i + 1][j])
	# Flat bottom sole
	var center_bot := Vector3(0.0, 0.0, 0.0)
	for j in range(lon_segs):
		var jn := (j + 1) % lon_segs
		st.add_vertex(center_bot)
		st.add_vertex(grid[0][jn])
		st.add_vertex(grid[0][j])
	st.generate_normals()
	var res := st.commit()
	_mesh_cache[ckey] = res
	return res

func _build_curved_wedge_brow(width: float, h_inner: float, h_outer: float, depth: float, curve_r: float = 0.402) -> ArrayMesh:
	var ckey := "brow_%.3f_%.3f_%.3f_%.3f_%.3f" % [width, h_inner, h_outer, depth, curve_r]
	if _mesh_cache.has(ckey):
		return _mesh_cache[ckey]
	# Builds a thick, slightly tapered 3D eyebrow slab that hugs a sphere of radius curve_r
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 10
	var front_top: Array[Vector3] = []
	var front_bot: Array[Vector3] = []
	var back_top: Array[Vector3] = []
	var back_bot: Array[Vector3] = []
	for i in range(segs + 1):
		var u := float(i) / float(segs)
		var x := lerpf(-width * 0.5, width * 0.5, u)
		var half_h := lerpf(h_outer, h_inner, u) * 0.5
		var z_arc := sqrt(maxf(0.02, curve_r * curve_r - x * x)) - curve_r
		# Subtle arch lift in the middle
		var arch := sin(u * PI) * 0.008
		front_top.append(Vector3(x, half_h + arch, z_arc + depth))
		front_bot.append(Vector3(x, -half_h + arch, z_arc + depth))
		back_top.append(Vector3(x, half_h + arch, z_arc - depth * 0.4))
		back_bot.append(Vector3(x, -half_h + arch, z_arc - depth * 0.4))

	for i in range(segs):
		# Front face (CW from +Z = outward normal in Godot!)
		st.add_vertex(front_bot[i]); st.add_vertex(front_top[i + 1]); st.add_vertex(front_bot[i + 1])
		st.add_vertex(front_bot[i]); st.add_vertex(front_top[i]); st.add_vertex(front_top[i + 1])
		# Top bevel
		st.add_vertex(front_top[i]); st.add_vertex(back_top[i + 1]); st.add_vertex(front_top[i + 1])
		st.add_vertex(front_top[i]); st.add_vertex(back_top[i]); st.add_vertex(back_top[i + 1])
		# Bottom bevel
		st.add_vertex(back_bot[i]); st.add_vertex(front_bot[i + 1]); st.add_vertex(back_bot[i + 1])
		st.add_vertex(back_bot[i]); st.add_vertex(front_bot[i]); st.add_vertex(front_bot[i + 1])
		# Back face
		st.add_vertex(back_top[i]); st.add_vertex(back_bot[i + 1]); st.add_vertex(back_top[i + 1])
		st.add_vertex(back_top[i]); st.add_vertex(back_bot[i]); st.add_vertex(back_bot[i + 1])

	# End caps
	st.add_vertex(back_bot[0]); st.add_vertex(front_top[0]); st.add_vertex(front_bot[0])
	st.add_vertex(back_bot[0]); st.add_vertex(back_top[0]); st.add_vertex(front_top[0])
	st.add_vertex(front_bot[segs]); st.add_vertex(back_top[segs]); st.add_vertex(back_bot[segs])
	st.add_vertex(front_bot[segs]); st.add_vertex(front_top[segs]); st.add_vertex(back_top[segs])

	st.generate_normals()
	var brow_res := st.commit()
	_mesh_cache[ckey] = brow_res
	return brow_res

func _build_curved_mouth_patch(
	half_w: float,
	y_top: float,
	y_bot: float,
	top_arch: float,
	bot_arch: float,
	z_offset: float,
	thickness: float = 0.014,
	u_segs: int = 16,
	v_segs: int = 8
) -> ArrayMesh:
	var ckey := "mouth_%.3f_%.3f_%.3f_%.3f_%.3f_%.3f_%.3f_%d_%d" % [
		half_w, y_top, y_bot, top_arch, bot_arch, z_offset, thickness, u_segs, v_segs
	]
	if _mesh_cache.has(ckey):
		return _mesh_cache[ckey]
	# Smooth curved rounded-D / bean mouth patch conforming tightly to the front orb
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var front_grid: Array[PackedVector3Array] = []
	var back_grid: Array[PackedVector3Array] = []
	for iv in range(v_segs + 1):
		var v := float(iv) / float(v_segs)
		var frow := PackedVector3Array()
		var brow := PackedVector3Array()
		for iu in range(u_segs + 1):
			var u := lerpf(-1.0, 1.0, float(iu) / float(u_segs))
			var pinch := sqrt(maxf(0.0, 1.0 - u * u))
			var yt := y_top + top_arch * (1.0 - u * u)
			var yb := y_bot + bot_arch * (1.0 - u * u)
			var ym := (yt + yb) * 0.5
			var half_h := (yt - yb) * 0.5 * pow(pinch, 0.52)
			var x := u * half_w
			var y := lerpf(ym - half_h, ym + half_h, v)
			var z_surf := _orb_z_at(x, y)
			var dome_bulge := sin(v * PI) * pinch * thickness
			frow.append(Vector3(x, y, z_surf + z_offset + dome_bulge))
			brow.append(Vector3(x, y, z_surf + z_offset - 0.018))
		front_grid.append(frow)
		back_grid.append(brow)

	for iv in range(v_segs):
		for iu in range(u_segs):
			# CW winding from +Z so outward normals face forward!
			st.add_vertex(front_grid[iv][iu])
			st.add_vertex(front_grid[iv + 1][iu + 1])
			st.add_vertex(front_grid[iv][iu + 1])
			st.add_vertex(front_grid[iv][iu])
			st.add_vertex(front_grid[iv + 1][iu])
			st.add_vertex(front_grid[iv + 1][iu + 1])
	# Rim walls around top & bottom lip
	for iu in range(u_segs):
		# Top edge
		st.add_vertex(front_grid[v_segs][iu]); st.add_vertex(back_grid[v_segs][iu + 1]); st.add_vertex(front_grid[v_segs][iu + 1])
		st.add_vertex(front_grid[v_segs][iu]); st.add_vertex(back_grid[v_segs][iu]); st.add_vertex(back_grid[v_segs][iu + 1])
		# Bottom edge
		st.add_vertex(back_grid[0][iu]); st.add_vertex(front_grid[0][iu + 1]); st.add_vertex(back_grid[0][iu + 1])
		st.add_vertex(back_grid[0][iu]); st.add_vertex(front_grid[0][iu]); st.add_vertex(front_grid[0][iu + 1])

	st.generate_normals()
	var m_res := st.commit()
	_mesh_cache[ckey] = m_res
	return m_res

func _build_royal_crown_band(r_bot: float, r_top: float, base_h: float, peaks: int, peak_h: float, front_peak_boost: float = 0.032) -> ArrayMesh:
	var ckey := "crown_%.3f_%.3f_%.3f_%d_%.3f_%.3f" % [r_bot, r_top, base_h, peaks, peak_h, front_peak_boost]
	if _mesh_cache.has(ckey):
		return _mesh_cache[ckey]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := peaks * 12
	var thick := 0.022
	var out_bot: Array[Vector3] = []
	var out_top: Array[Vector3] = []
	var in_bot: Array[Vector3] = []
	var in_top: Array[Vector3] = []

	for i in range(segs):
		# Shift +0.5 so peak 0 is directly at +Z (ang = 0) and every idx * TAU / peaks is an exact peak!
		var ang := float(i) * TAU / float(segs)
		var peak_phase := fmod(float(i) / float(segs) * float(peaks) + 0.5, 1.0)
		var tri := 1.0 - absf(peak_phase * 2.0 - 1.0) # 1 at integer peak, 0 at valley
		var shaped := pow(tri, 1.35)
		var front_factor := maxf(0.0, cos(ang))
		var h := base_h + (peak_h + front_peak_boost * pow(front_factor, 3.0)) * shaped
		var s := sin(ang)
		var c := cos(ang)
		var rt := lerpf(r_bot, r_top, clampf(h / (base_h + peak_h), 0.0, 1.35))
		out_bot.append(Vector3(s * r_bot, 0.0, c * r_bot))
		out_top.append(Vector3(s * rt, h, c * rt))
		in_bot.append(Vector3(s * (r_bot - thick), 0.0, c * (r_bot - thick)))
		in_top.append(Vector3(s * (rt - thick), h, c * (rt - thick)))

	for i in range(segs):
		var n := (i + 1) % segs
		# Outer wall
		st.add_vertex(out_bot[i]); st.add_vertex(out_bot[n]); st.add_vertex(out_top[n])
		st.add_vertex(out_bot[i]); st.add_vertex(out_top[n]); st.add_vertex(out_top[i])
		# Inner wall
		st.add_vertex(in_bot[n]); st.add_vertex(in_bot[i]); st.add_vertex(in_top[i])
		st.add_vertex(in_bot[n]); st.add_vertex(in_top[i]); st.add_vertex(in_top[n])
		# Top bevel
		st.add_vertex(out_top[i]); st.add_vertex(out_top[n]); st.add_vertex(in_top[n])
		st.add_vertex(out_top[i]); st.add_vertex(in_top[n]); st.add_vertex(in_top[i])
		# Bottom cap
		st.add_vertex(in_bot[i]); st.add_vertex(in_bot[n]); st.add_vertex(out_bot[n])
		st.add_vertex(in_bot[i]); st.add_vertex(out_bot[n]); st.add_vertex(out_bot[i])

	st.generate_normals()
	var cr_res := st.commit()
	_mesh_cache[ckey] = cr_res
	return cr_res

func _build_diamond_gem(rx: float, ry: float, rz: float) -> ArrayMesh:
	var ckey := "gem_%.3f_%.3f_%.3f" % [rx, ry, rz]
	if _mesh_cache.has(ckey):
		return _mesh_cache[ckey]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0, ry, 0)
	var bot := Vector3(0, -ry, 0)
	var left := Vector3(-rx, 0, 0)
	var right := Vector3(rx, 0, 0)
	var front := Vector3(0, 0, rz)
	var back := Vector3(0, 0, -rz * 0.5)
	var tris := [
		[top, left, front], [top, front, right], [top, right, back], [top, back, left],
		[bot, front, left], [bot, right, front], [bot, back, right], [bot, left, back],
	]
	for t in tris:
		st.add_vertex(t[0]); st.add_vertex(t[1]); st.add_vertex(t[2])
	st.generate_normals()
	var g_res := st.commit()
	_mesh_cache[ckey] = g_res
	return g_res

func _build_star_mesh(outer_r: float, inner_r: float, depth: float) -> ArrayMesh:
	var ckey := "star_%.3f_%.3f_%.3f" % [outer_r, inner_r, depth]
	if _mesh_cache.has(ckey):
		return _mesh_cache[ckey]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = []
	for i in range(10):
		var a := float(i) * PI / 5.0 + PI * 0.5
		var r := outer_r if i % 2 == 0 else inner_r
		pts.append(Vector3(cos(a) * r, sin(a) * r, 0.0))
	var f_center := Vector3(0, 0, depth)
	var b_center := Vector3(0, 0, -depth)
	for i in range(10):
		var n := (i + 1) % 10
		st.add_vertex(f_center); st.add_vertex(pts[n]); st.add_vertex(pts[i])
		st.add_vertex(b_center); st.add_vertex(pts[i]); st.add_vertex(pts[n])
	st.generate_normals()
	var st_res := st.commit()
	_mesh_cache[ckey] = st_res
	return st_res

func _build_spiral_mesh(turns: float, max_r: float, tube_r: float) -> ArrayMesh:
	var pts := PackedVector3Array()
	var rads := PackedFloat32Array()
	var steps := 36
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var ang := t * turns * TAU
		var r := lerpf(0.008, max_r, t)
		pts.append(Vector3(cos(ang) * r, sin(ang) * r, 0.0))
		rads.append(tube_r)
	return _build_tube_mesh(pts, rads, 6, true)

func _build_draped_cape_mesh() -> ArrayMesh:
	if _mesh_cache.has("draped_cape"):
		return _mesh_cache["draped_cape"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u_segs := 18
	var v_segs := 10
	var thick := 0.022
	var out_grid: Array[PackedVector3Array] = []
	var in_grid: Array[PackedVector3Array] = []
	for iv in range(v_segs + 1):
		var v := float(iv) / float(v_segs) # 0 = shoulders, 1 = bottom hem
		var orow := PackedVector3Array()
		var irow := PackedVector3Array()
		var arc_half := lerpf(1.22, 1.48, v)
		var rad := lerpf(0.375, 0.485, v)
		var y := lerpf(BODY_CENTER_Y + 0.08, 0.14, v)
		for iu in range(u_segs + 1):
			var u := lerpf(-1.0, 1.0, float(iu) / float(u_segs))
			var ang := PI + u * arc_half # centered at -Z (back)
			var ripple := sin(u * PI * 3.0) * 0.024 * v
			var rr := rad + ripple
			var ox := sin(ang) * rr
			var oz := cos(ang) * rr - 0.04 * v
			var ix := sin(ang) * (rr - thick)
			var iz := cos(ang) * (rr - thick) - 0.04 * v
			orow.append(Vector3(ox, y, oz))
			irow.append(Vector3(ix, y, iz))
		out_grid.append(orow)
		in_grid.append(irow)

	for iv in range(v_segs):
		for iu in range(u_segs):
			# Outer surface
			st.add_vertex(out_grid[iv][iu]); st.add_vertex(out_grid[iv][iu + 1]); st.add_vertex(out_grid[iv + 1][iu + 1])
			st.add_vertex(out_grid[iv][iu]); st.add_vertex(out_grid[iv + 1][iu + 1]); st.add_vertex(out_grid[iv + 1][iu])
			# Inner surface
			st.add_vertex(in_grid[iv][iu + 1]); st.add_vertex(in_grid[iv][iu]); st.add_vertex(in_grid[iv + 1][iu])
			st.add_vertex(in_grid[iv][iu + 1]); st.add_vertex(in_grid[iv + 1][iu]); st.add_vertex(in_grid[iv + 1][iu + 1])
	# Bottom hem edge
	for iu in range(u_segs):
		st.add_vertex(out_grid[v_segs][iu]); st.add_vertex(out_grid[v_segs][iu + 1]); st.add_vertex(in_grid[v_segs][iu + 1])
		st.add_vertex(out_grid[v_segs][iu]); st.add_vertex(in_grid[v_segs][iu + 1]); st.add_vertex(in_grid[v_segs][iu])
	st.generate_normals()
	var cape_res := st.commit()
	_mesh_cache["draped_cape"] = cape_res
	return cape_res

func _get_iris_color() -> Color:
	match char_id:
		"rouge":
			return Color(0.28, 0.09, 0.03)
		"vert", "vert_lime":
			return Color(0.08, 0.62, 0.12)
		"bleu", "cyan", "turquoise":
			return Color(0.06, 0.48, 0.98)
		"jaune", "orange":
			return Color(0.24, 0.11, 0.02)
		"violet", "magenta":
			return Color(0.42, 0.12, 0.72)
		_:
			return Color(0.14, 0.22, 0.36)

func _get_brow_color() -> Color:
	match char_id:
		"rouge":
			return Color(0.18, 0.04, 0.02)
		"vert":
			return Color(0.03, 0.26, 0.03)
		"bleu":
			return Color(0.01, 0.10, 0.36)
		"jaune":
			return Color(0.28, 0.12, 0.02)
		"noir":
			return Color(0.04, 0.04, 0.06)
		_:
			return Color(0.08, 0.07, 0.10)

func _get_cheek_color() -> Color:
	match char_id:
		"bleu":
			return Color(0.84, 0.44, 0.94)
		"rouge":
			return Color(1.0, 0.36, 0.34)
		"jaune":
			return Color(1.0, 0.58, 0.24)
		_:
			return Color(1.0, 0.48, 0.66)

func _build_character() -> void:
	for c in get_children():
		c.queue_free()
	_all_mats.clear()
	_stealth_entries.clear()
	_glasses_root = null
	_crown_root = null
	_spring_root = null
	_tuft_root = null
	_cape_root = null
	_bandana_tails_root = null
	_wings_left_root = null
	_wings_right_root = null
	_halo_root = null
	_flame_aura_root = null

	# Grounded soft contact shadow under planted feet (works seamlessly with 4K directional cast shadows AND on low-end GPUs!)
	var sh_quad := QuadMesh.new()
	sh_quad.size = Vector2(0.84, 0.76)
	_shadow_mat = ShaderMaterial.new()
	_shadow_mat.shader = SOFT_SHADOW_SHADER
	_shadow_mat.set_shader_parameter("shadow_color", Color(0.03, 0.02, 0.09, 0.38))
	_shadow_mat.set_shader_parameter("softness", 3.6)
	_shadow_disc = _add_mesh(self, sh_quad, _shadow_mat, Vector3(0, 0.004, 0.02), Vector3(-90, 0, 0), Vector3.ONE, false)
	if _stealth_entries.size() > 0 and _stealth_entries[_stealth_entries.size() - 1]["mesh"] == _shadow_disc:
		_stealth_entries.pop_back()

	# Base neon turn ring (flush on the ground around planted feet)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.39
	ring.outer_radius = 0.50
	ring.rings = 32
	ring.ring_segments = 12
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = accent_color
	_ring_mat.emission_enabled = true
	_ring_mat.emission = accent_color
	_ring_mat.emission_energy_multiplier = 0.65
	_ring_mat.roughness = 0.2
	_ring_mesh = _add_mesh(self, ring, _ring_mat, Vector3(0, 0.014, 0), Vector3.ZERO, Vector3(1.0, 0.28, 1.0), false)
	_ring_mesh.visible = (_ring_allowed and is_active_turn)

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	_body_pivot = Node3D.new()
	_body_pivot.name = "BodyPivot"
	_visual_root.add_child(_body_pivot)

	# Nintendo Studio Velvet-Satin PBR creature skin (clean, richly shaded 3D volume, analytical Contact AO, silky softbox satin!)
	_body_mat = _make_velvet_mat(base_color, 0.48, 0.20, 0.24, 0.018, 0)
	_limb_mat = _make_velvet_mat(base_color.darkened(0.02), 0.50, 0.18, 0.20, 0.016, 1)
	_leg_mat = _make_velvet_mat(base_color.darkened(0.03), 0.50, 0.18, 0.20, 0.016, 2)
	var limb_mat: Material = _limb_mat

	_stealth_mat = StandardMaterial3D.new()
	_stealth_mat.albedo_color = Color(base_color.r, base_color.g, base_color.b, 0.34)
	_stealth_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_stealth_mat.roughness = 0.68
	_stealth_mat.metallic_specular = 0.10

	var white_mat := _make_mat(Color(0.99, 0.99, 1.0), 0.24, 0.0, 0.03, Color(1, 1, 1))
	white_mat.metallic_specular = 0.24
	var black_mat := _make_mat(Color(0.03, 0.03, 0.05), 0.24, 0.04)
	black_mat.metallic_specular = 0.20
	var iris_mat := _make_mat(_get_iris_color(), 0.18, 0.04, 0.05, _get_iris_color())
	iris_mat.metallic_specular = 0.24
	# Sculpted matte velvety eyebrows (ZERO shiny plastic reflections!)
	var brow_mat := _make_accessory_mat(_get_brow_color(), 2, 110.0, 0.05, 0.74, 0.0)
	# Deep matte velvety mouth cavity for authentic 3D depth!
	var mouth_dark_mat := _make_mat(Color(0.16, 0.015, 0.03), 0.94, 0.0)
	mouth_dark_mat.metallic_specular = 0.02
	var tongue_mat := _make_velvet_mat(Color(0.96, 0.20, 0.32), 0.58, 0.18, 0.22, 0.035)
	var cheek_mat := _make_velvet_mat(_get_cheek_color(), 0.78, 0.18, 0.16, 0.040)
	# Brushed cast royal gold with micro-scratches (Section D!)
	var gold_mat := _make_accessory_mat(Color(1.0, 0.78, 0.12), 4, 140.0, 0.075, 0.26, 0.88, 0.06)
	var joy_tear_mat := _make_mat(Color(0.24, 0.76, 1.0), 0.14, 0.06, 0.20, Color(0.32, 0.84, 1.0))

	# 1. Sculpted continuous organic ovoid head-body mass (zero neck, zero ears, subtle sculpted cheeks & tapered base!)
	_add_mesh(_body_pivot, _build_organic_body_mesh(), _body_mat, Vector3.ZERO)

	# 2. Short sturdy organically tapered legs + Sculpted 3D High-Top Hero Sneakers PLANTED on _visual_root (y = 0.000)!
	# Proportions: High-top sneakers ~14.5%, short legs ~12%, central head-body mass ~68%!
	var leg_cyl := CylinderMesh.new()
	leg_cyl.top_radius = 0.068
	leg_cyl.bottom_radius = 0.052
	leg_cyl.height = 0.160
	leg_cyl.radial_segments = 20

	_left_foot = Node3D.new()
	_left_foot.position = Vector3(-0.145, 0.0, 0.0)
	_visual_root.add_child(_left_foot)
	_add_mesh(_left_foot, leg_cyl, _leg_mat, Vector3(0.0, 0.180, 0.0), Vector3(0, 0, -5))
	_left_leg_root = Node3D.new()
	_left_leg_root.name = "LeftLegSocket"
	_left_foot.add_child(_left_leg_root)
	_left_shoe_root = Node3D.new()
	_left_shoe_root.name = "LeftShoeSocket"
	_left_foot.add_child(_left_shoe_root)

	_right_foot = Node3D.new()
	_right_foot.position = Vector3(0.145, 0.0, 0.0)
	_visual_root.add_child(_right_foot)
	_add_mesh(_right_foot, leg_cyl, _leg_mat, Vector3(0.0, 0.180, 0.0), Vector3(0, 0, 5))
	_right_leg_root = Node3D.new()
	_right_leg_root.name = "RightLegSocket"
	_right_foot.add_child(_right_leg_root)
	_right_shoe_root = Node3D.new()
	_right_shoe_root.name = "RightShoeSocket"
	_right_foot.add_child(_right_shoe_root)

	_feet_fx_root = Node3D.new()
	_feet_fx_root.name = "FeetFXRoot"
	_visual_root.add_child(_feet_fx_root)

	# 3. Short thick curved cartoon arms + VOLUNTARILY OVERSIZED sculpted cartoon fists!
	var palm_sp := SphereMesh.new()
	palm_sp.radius = 0.078
	palm_sp.height = 0.156
	palm_sp.radial_segments = 18
	palm_sp.rings = 12
	var thumb_cap := CapsuleMesh.new()
	thumb_cap.radius = 0.029
	thumb_cap.height = 0.082
	thumb_cap.radial_segments = 10
	var knuckle_sp := SphereMesh.new()
	knuckle_sp.radius = 0.032
	knuckle_sp.height = 0.064
	knuckle_sp.radial_segments = 10

	for side_idx in range(2):
		var s: float = -1.0 if side_idx == 0 else 1.0
		var arm_node := Node3D.new()
		arm_node.position = Vector3(s * 0.342, BODY_CENTER_Y - 0.038, 0.012)
		_body_pivot.add_child(arm_node)

		# Continuous short thick curved arm tube from side of orb -> elbow -> wrist
		var arm_pts := PackedVector3Array([
			Vector3(-s * 0.032, 0.015, 0.0),
			Vector3(s * 0.052, -0.012, 0.006),
			Vector3(s * 0.125, -0.068, 0.018),
			Vector3(s * 0.120, -0.136, 0.044),
			Vector3(s * 0.076, -0.172, 0.070),
		])
		var arm_rads := PackedFloat32Array([0.070, 0.069, 0.066, 0.063, 0.058])
		var arm_mesh := _build_tube_mesh(arm_pts, arm_rads, 14, true)
		_add_mesh(arm_node, arm_mesh, limb_mat, Vector3.ZERO)

		# Oversized chunky cartoon fist at wrist (using _limb_mat so ZERO false belly AO!)
		var fist := Node3D.new()
		fist.position = Vector3(s * 0.072, -0.184, 0.078)
		arm_node.add_child(fist)
		_add_mesh(fist, palm_sp, _limb_mat, Vector3.ZERO, Vector3.ZERO, Vector3(1.10, 1.04, 1.04))
		_add_mesh(fist, thumb_cap, _limb_mat, Vector3(-s * 0.048, 0.036, 0.040), Vector3(30, 0, s * 36), Vector3.ONE, false)
		_add_mesh(fist, knuckle_sp, _limb_mat, Vector3(-s * 0.036, -0.020, 0.056), Vector3.ZERO, Vector3(1.16, 0.96, 0.94), false)
		_add_mesh(fist, knuckle_sp, _limb_mat, Vector3(0.0, -0.032, 0.054), Vector3.ZERO, Vector3(1.10, 0.96, 0.94), false)
		_add_mesh(fist, knuckle_sp, _limb_mat, Vector3(s * 0.034, -0.022, 0.048), Vector3.ZERO, Vector3(1.02, 0.94, 0.92), false)

		var wrist := Node3D.new()
		wrist.position = Vector3(s * 0.105, -0.146, 0.048)
		wrist.rotation_degrees = Vector3(24, 0, -s * 34)
		arm_node.add_child(wrist)

		var hand_sock := Node3D.new()
		hand_sock.name = "LeftHandSocket" if side_idx == 0 else "RightHandSocket"
		fist.add_child(hand_sock)

		if side_idx == 0:
			_left_arm = arm_node
			_left_wrist_root = wrist
			_left_hand_root = hand_sock
		else:
			_right_arm = arm_node
			_right_wrist_root = wrist
			_right_hand_root = hand_sock

	# 4. 3D Hammer Prop attached to right hand (hidden until Marteau smash!)
	_hammer_prop = Node3D.new()
	_hammer_prop.position = Vector3(0.09, -0.19, 0.09)
	_hammer_prop.visible = false
	_right_arm.add_child(_hammer_prop)
	var wood_mat := _make_mat(Color(0.66, 0.38, 0.16), 0.50, 0.0, 0.0, Color.BLACK, false)
	var steel_mat := _make_mat(Color(0.76, 0.80, 0.88), 0.22, 0.75, 0.10, Color(0.8, 0.88, 1.0), false)
	var handle := CylinderMesh.new()
	handle.top_radius = 0.045
	handle.bottom_radius = 0.055
	handle.height = 0.62
	_add_mesh(_hammer_prop, handle, wood_mat, Vector3(0, 0.24, 0))
	var hhead := CylinderMesh.new()
	hhead.top_radius = 0.17
	hhead.bottom_radius = 0.17
	hhead.height = 0.44
	_add_mesh(_hammer_prop, hhead, steel_mat, Vector3(0, 0.52, 0), Vector3(0, 0, 90))
	var hband := CylinderMesh.new()
	hband.top_radius = 0.185
	hband.bottom_radius = 0.185
	hband.height = 0.07
	_add_mesh(_hammer_prop, hband, gold_mat, Vector3(-0.16, 0.52, 0), Vector3(0, 0, 90))
	_add_mesh(_hammer_prop, hband, gold_mat, Vector3(0.16, 0.52, 0), Vector3(0, 0, 90))

	# ==========================================================================
	# 5. FACE ROOT — CENTERED AT ORB CENTER (0, BODY_CENTER_Y, 0)
	# Every eye, brow, cheek, and curved mouth conforms to the orb surface!
	# ==========================================================================
	_face_root = Node3D.new()
	_face_root.position = Vector3(0, BODY_CENTER_Y, 0)
	_body_pivot.add_child(_face_root)

	# Subtle cheeks hidden in clean heroic poses (ZERO floating bright pink pill stickers on cheeks!)
	var cheek_sp := SphereMesh.new()
	cheek_sp.radius = 0.046
	cheek_sp.height = 0.054
	_cheek_left = _add_mesh(_face_root, cheek_sp, cheek_mat, Vector3(-0.195, -0.024, _orb_z_at(-0.195, -0.024) - 0.002), Vector3(0, -28, 8), Vector3(1.10, 0.56, 0.16), false)
	_cheek_right = _add_mesh(_face_root, cheek_sp, cheek_mat, Vector3(0.195, -0.024, _orb_z_at(0.195, -0.024) - 0.002), Vector3(0, 28, -8), Vector3(1.10, 0.56, 0.16), false)
	_cheek_left.visible = false
	_cheek_right.visible = false

	# Signature glossy tears of joy (for Jaune's iconic laughing-tears face!)
	var jtear_mesh := SphereMesh.new()
	jtear_mesh.radius = 0.036
	jtear_mesh.height = 0.090
	_joy_tear_left = _add_mesh(_face_root, jtear_mesh, joy_tear_mat, Vector3(-0.205, 0.024, _orb_z_at(-0.205, 0.024) + 0.006), Vector3(8, -28, -42), Vector3(0.88, 1.15, 0.62), false)
	_joy_tear_right = _add_mesh(_face_root, jtear_mesh, joy_tear_mat, Vector3(0.205, 0.024, _orb_z_at(0.205, 0.024) + 0.006), Vector3(8, 28, 42), Vector3(0.88, 1.15, 0.62), false)
	_joy_tear_left.visible = false
	_joy_tear_right.visible = false

	# Expressive Pixar-style Eyes: plump white sclera + colored iris + pupil + dual catchlights + optional scheming eyelids!
	var eye_sp := SphereMesh.new()
	eye_sp.radius = 0.100
	eye_sp.height = 0.200
	eye_sp.radial_segments = 24
	eye_sp.rings = 14
	var iris_sp := SphereMesh.new()
	iris_sp.radius = 0.054
	iris_sp.height = 0.108
	iris_sp.radial_segments = 18
	var pupil_sp := SphereMesh.new()
	pupil_sp.radius = 0.036
	pupil_sp.height = 0.072
	pupil_sp.radial_segments = 16
	var glint_big := SphereMesh.new()
	glint_big.radius = 0.015
	glint_big.height = 0.030
	var glint_sm := SphereMesh.new()
	glint_sm.radius = 0.0085
	glint_sm.height = 0.017
	var lid_box := BoxMesh.new()
	lid_box.size = Vector3(0.195, 0.064, 0.052)

	for side_idx in range(2):
		var s: float = -1.0 if side_idx == 0 else 1.0
		var eye_node := Node3D.new()
		var ez := _orb_z_at(s * 0.100, 0.062) - 0.014
		eye_node.position = Vector3(s * 0.100, 0.062, ez)
		eye_node.rotation_degrees = Vector3(-8, s * 14, 0)
		_face_root.add_child(eye_node)
		_add_mesh(eye_node, eye_sp, white_mat, Vector3.ZERO, Vector3.ZERO, Vector3(1.02, 1.12, 0.45), false)

		var pup_node := Node3D.new()
		pup_node.position = Vector3(-s * 0.014, -0.004, 0.036)
		eye_node.add_child(pup_node)
		_add_mesh(pup_node, iris_sp, iris_mat, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.06, 0.42), false)
		_add_mesh(pup_node, pupil_sp, black_mat, Vector3(0.0, 0.0, 0.014), Vector3.ZERO, Vector3(1.0, 1.04, 0.40), false)
		_add_mesh(pup_node, glint_big, white_mat, Vector3(-0.018, 0.020, 0.026), Vector3.ZERO, Vector3.ONE, false)
		_add_mesh(pup_node, glint_sm, white_mat, Vector3(0.014, -0.015, 0.024), Vector3.ZERO, Vector3.ONE, false)

		# Smooth curved upper eyelid shell hugging the eye sclera (zero protruding flat box!)
		var lid_sp := SphereMesh.new()
		lid_sp.radius = 0.103
		lid_sp.height = 0.104
		lid_sp.radial_segments = 18
		lid_sp.rings = 8
		var lid_mi := _add_mesh(eye_node, lid_sp, _limb_mat, Vector3(0.0, 0.064, 0.004), Vector3(0, 0, -s * 14.0), Vector3(1.04, 0.72, 0.48), false)
		lid_mi.visible = false

		if side_idx == 0:
			_left_eye = eye_node
			_left_pupil = pup_node
			_left_lid = lid_mi
		else:
			_right_eye = eye_node
			_right_pupil = pup_node
			_right_lid = lid_mi

	# Joyful squinting '^ ^' eyelids (used in happy & Jaune's signature laughing idle!)
	var squint_pts := PackedVector3Array([
		Vector3(-0.078, -0.024, -0.008),
		Vector3(-0.044, 0.024, 0.008),
		Vector3(0.0, 0.044, 0.014),
		Vector3(0.044, 0.024, 0.008),
		Vector3(0.078, -0.024, -0.008),
	])
	var squint_rads := PackedFloat32Array([0.015, 0.022, 0.025, 0.022, 0.015])
	var squint_mesh := _build_tube_mesh(squint_pts, squint_rads, 10, true)

	_left_squint = Node3D.new()
	_left_squint.position = Vector3(-0.102, 0.076, _orb_z_at(-0.102, 0.076) + 0.012)
	_left_squint.rotation_degrees = Vector3(-8, -16, 6)
	_left_squint.visible = false
	_face_root.add_child(_left_squint)
	_add_mesh(_left_squint, squint_mesh, brow_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)

	_right_squint = Node3D.new()
	_right_squint.position = Vector3(0.102, 0.076, _orb_z_at(0.102, 0.076) + 0.012)
	_right_squint.rotation_degrees = Vector3(-8, 16, -6)
	_right_squint.visible = false
	_face_root.add_child(_right_squint)
	_add_mesh(_right_squint, squint_mesh, brow_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)

	# Spiral dizzy eyes ('@ @')
	var spiral_disc := SphereMesh.new()
	spiral_disc.radius = 0.084
	spiral_disc.height = 0.168
	var spiral_mesh := _build_spiral_mesh(2.6, 0.068, 0.0085)
	for side_idx in range(2):
		var s: float = -1.0 if side_idx == 0 else 1.0
		var sp_node := Node3D.new()
		sp_node.position = Vector3(s * 0.102, 0.064, _orb_z_at(s * 0.102, 0.064) + 0.002)
		sp_node.rotation_degrees = Vector3(-8, s * 15, 0)
		sp_node.visible = false
		_face_root.add_child(sp_node)
		_add_mesh(sp_node, spiral_disc, white_mat, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.0, 0.34), false)
		_add_mesh(sp_node, spiral_mesh, black_mat, Vector3(0, 0, 0.030), Vector3.ZERO, Vector3.ONE, false)
		if side_idx == 0:
			_left_spiral = sp_node
		else:
			_right_spiral = sp_node

	# Bold Sculpted 3D Wedge Eyebrows hugging the exact orb surface!
	var brow_mesh_l := _build_curved_wedge_brow(0.195, 0.048, 0.066, 0.022, _orb_rz() + 0.012)
	var brow_mesh_r := _build_curved_wedge_brow(0.195, 0.066, 0.048, 0.022, _orb_rz() + 0.012)

	_left_brow = Node3D.new()
	_left_brow.position = Vector3(-0.108, 0.158, _orb_z_at(-0.108, 0.158) + 0.022)
	_face_root.add_child(_left_brow)
	_add_mesh(_left_brow, brow_mesh_l, brow_mat, Vector3.ZERO, Vector3(-14, -14, 0), Vector3.ONE, false)

	_right_brow = Node3D.new()
	_right_brow.position = Vector3(0.108, 0.158, _orb_z_at(0.108, 0.158) + 0.022)
	_face_root.add_child(_right_brow)
	_add_mesh(_right_brow, brow_mesh_r, brow_mat, Vector3.ZERO, Vector3(-14, 14, 0), Vector3.ONE, false)

	# ==========================================================================
	# SCULPTED 3D CURVED MOUTHS (HUGGING THE ORB — ZERO FLAT STICKS!)
	# ==========================================================================

	# A. Symmetric curved smile arc (flush inset — never floating off the face!)
	_mouth_smile = Node3D.new()
	_face_root.add_child(_mouth_smile)
	var smile_arc := _build_curved_arc_tube(0.118, -0.088, 0.034, 0.0095, 18, 0.002, 0.0)
	_add_mesh(_mouth_smile, smile_arc, black_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)

	# A2. Asymmetric cocky smirk (Bleu & Vert signature sly smile!)
	_mouth_smirk = Node3D.new()
	_mouth_smirk.visible = false
	_face_root.add_child(_mouth_smirk)
	var smirk_arc := _build_curved_arc_tube(0.122, -0.086, 0.036, 0.0098, 18, 0.002, 0.024)
	_add_mesh(_mouth_smirk, smirk_arc, black_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)

	# B. Confident curved white-teeth grin with crisp dark sculpted lip contour (Bleu & Vert sly grin!)
	_mouth_grin = Node3D.new()
	_mouth_grin.visible = false
	_face_root.add_child(_mouth_grin)
	var grin_border := _build_curved_mouth_patch(0.138, -0.034, -0.134, -0.018, -0.012, 0.009, 0.012)
	var grin_teeth := _build_curved_mouth_patch(0.114, -0.052, -0.114, -0.016, -0.010, 0.016, 0.012)
	_add_mesh(_mouth_grin, grin_border, black_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	_add_mesh(_mouth_grin, grin_teeth, white_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)

	# C. Curved downward frown arc (Rouge idle & pout!)
	_mouth_frown = Node3D.new()
	_mouth_frown.visible = false
	_face_root.add_child(_mouth_frown)
	var frown_arc := _build_curved_arc_tube(0.122, -0.066, -0.040, 0.013, 16, 0.008)
	_add_mesh(_mouth_frown, frown_arc, black_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)

	# D. Wide joyful D-shaped laughing open mouth with curved white upper teeth & bilobed heart tongue!
	_mouth_open = Node3D.new()
	_mouth_open.visible = false
	_face_root.add_child(_mouth_open)
	var open_rim := _build_curved_mouth_patch(0.154, -0.012, -0.194, -0.018, -0.015, 0.002, 0.008)
	var open_cav := _build_curved_mouth_patch(0.142, -0.018, -0.184, -0.016, -0.014, 0.008, 0.008)
	var open_teeth := _build_curved_mouth_patch(0.128, -0.020, -0.064, -0.014, -0.012, 0.016, 0.010)
	_add_mesh(_mouth_open, open_rim, black_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	_add_mesh(_mouth_open, open_cav, mouth_dark_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	_add_mesh(_mouth_open, open_teeth, white_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	var t_lobe := SphereMesh.new()
	t_lobe.radius = 0.053
	t_lobe.height = 0.090
	var open_tz := _orb_z_at(0.030, -0.140) + 0.006
	_add_mesh(_mouth_open, t_lobe, tongue_mat, Vector3(-0.030, -0.140, open_tz), Vector3(14, -10, 12), Vector3(1.05, 0.82, 0.42), false)
	_add_mesh(_mouth_open, t_lobe, tongue_mat, Vector3(0.030, -0.140, open_tz), Vector3(14, 10, -12), Vector3(1.05, 0.82, 0.42), false)

	# E. Angry curved gritted-teeth scowl with crisp interior tooth divider grooves (cleanly contained inside lip border!)
	_mouth_angry = Node3D.new()
	_mouth_angry.visible = false
	_face_root.add_child(_mouth_angry)
	var gr_border := _build_curved_mouth_patch(0.146, -0.034, -0.148, 0.026, 0.020, 0.003, 0.010)
	var gr_teeth := _build_curved_mouth_patch(0.128, -0.044, -0.132, 0.024, 0.018, 0.012, 0.013)
	_add_mesh(_mouth_angry, gr_border, black_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	_add_mesh(_mouth_angry, gr_teeth, white_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	var bite_line := _build_curved_arc_tube(0.106, -0.068, -0.020, 0.0044, 12, 0.023)
	_add_mesh(_mouth_angry, bite_line, black_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	var sep_cap := CapsuleMesh.new()
	sep_cap.radius = 0.0036
	sep_cap.height = 0.052
	for sx in [-0.062, -0.021, 0.021, 0.062]:
		var sxf: float = float(sx)
		var syf: float = -0.072 - absf(sxf) * 0.16
		var sz: float = _orb_z_at(sxf, syf) + 0.023
		_add_mesh(_mouth_angry, sep_cap, black_mat, Vector3(sxf, syf, sz), Vector3(8, 0, 0), Vector3.ONE, false)

	# F. Shock / Surprised inverted-U open mouth with tiny tongue
	_mouth_shock = Node3D.new()
	_mouth_shock.visible = false
	_face_root.add_child(_mouth_shock)
	var sh_rim := _build_curved_mouth_patch(0.084, -0.028, -0.174, 0.022, -0.012, 0.003, 0.008)
	var sh_cav := _build_curved_mouth_patch(0.072, -0.036, -0.164, 0.020, -0.010, 0.010, 0.008)
	_add_mesh(_mouth_shock, sh_rim, black_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	_add_mesh(_mouth_shock, sh_cav, mouth_dark_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	_add_mesh(_mouth_shock, t_lobe, tongue_mat, Vector3(0.0, -0.138, _orb_z_at(0.0, -0.138) + 0.008), Vector3(14, 0, 0), Vector3(0.86, 0.62, 0.38), false)

	# G. Crying wailing downward-arched open mouth
	_mouth_cry = Node3D.new()
	_mouth_cry.visible = false
	_face_root.add_child(_mouth_cry)
	var cr_rim := _build_curved_mouth_patch(0.138, -0.028, -0.178, 0.032, 0.020, 0.003, 0.008)
	var cr_cav := _build_curved_mouth_patch(0.126, -0.036, -0.168, 0.030, 0.018, 0.010, 0.008)
	_add_mesh(_mouth_cry, cr_rim, black_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	_add_mesh(_mouth_cry, cr_cav, mouth_dark_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	_add_mesh(_mouth_cry, t_lobe, tongue_mat, Vector3(0.0, -0.132, _orb_z_at(0.0, -0.132) + 0.008), Vector3(14, 0, 0), Vector3(1.15, 0.65, 0.40), false)

	# H. Dizzy / KO open mouth with big drooping pink tongue sticking out!
	_mouth_dizzy = Node3D.new()
	_mouth_dizzy.visible = false
	_face_root.add_child(_mouth_dizzy)
	var dz_rim := _build_curved_mouth_patch(0.116, -0.050, -0.148, 0.010, -0.010, 0.004, 0.008)
	var dz_cav := _build_curved_mouth_patch(0.104, -0.058, -0.138, 0.008, -0.008, 0.012, 0.008)
	_add_mesh(_mouth_dizzy, dz_rim, black_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	_add_mesh(_mouth_dizzy, dz_cav, mouth_dark_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	var droop_pts := PackedVector3Array([
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.020, -0.054, 0.026),
		Vector3(0.040, -0.104, 0.018),
	])
	var droop_rads := PackedFloat32Array([0.042, 0.045, 0.036])
	var droop_mesh := _build_tube_mesh(droop_pts, droop_rads, 12, true)
	_add_mesh(_mouth_dizzy, droop_mesh, tongue_mat, Vector3(0.008, -0.104, _orb_z_at(0.008, -0.104) + 0.016), Vector3.ZERO, Vector3(1.0, 1.0, 0.62), false)

	# --- COSMETICS ROOTS ---
	_accessory_root = Node3D.new()
	_body_pivot.add_child(_accessory_root)

	_cosmetic_root = Node3D.new()
	_cosmetic_root.name = "CosmeticRoot"
	_body_pivot.add_child(_cosmetic_root)
	_rebuild_cosmetics()

	# ==========================================================================
	# 6. 3D EMOTION VFX RIG (TRUE 5-POINT STARS, CARTOON STEAM CLOUDS, TEARS!)
	# ==========================================================================
	_dizzy_stars = Node3D.new()
	_dizzy_stars.position = Vector3(0, BODY_CENTER_Y + _orb_ry() + 0.19, 0)
	_dizzy_stars.visible = false
	_visual_root.add_child(_dizzy_stars)
	var star_mat := _make_mat(Color(1.0, 0.88, 0.10), 0.14, 0.25, 1.1, Color(1.0, 0.84, 0.08), false)
	var star_mesh := _build_star_mesh(0.082, 0.036, 0.020)
	for i in range(3):
		var ang := float(i) * TAU / 3.0
		_add_mesh(_dizzy_stars, star_mesh, star_mat, Vector3(cos(ang) * 0.36, 0, sin(ang) * 0.36), Vector3(14, -rad_to_deg(ang), 0), Vector3.ONE, false)

	# Fluffy cartoon white steam puffs (matching Rouge & Vert Bible Visuelle rage!)
	var steam_mat := _make_mat(Color(0.98, 0.99, 1.0, 0.94), 0.45, 0.0, 0.35, Color(1.0, 1.0, 1.0), false)
	steam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var puff_sp := SphereMesh.new()
	puff_sp.radius = 0.085
	puff_sp.height = 0.170
	_steam_left = Node3D.new()
	_steam_left.position = Vector3(-0.50, 0.66, 0.0)
	_steam_left.visible = false
	_body_pivot.add_child(_steam_left)
	_add_mesh(_steam_left, puff_sp, steam_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	_add_mesh(_steam_left, puff_sp, steam_mat, Vector3(-0.075, 0.045, 0.0), Vector3.ZERO, Vector3(0.75, 0.75, 0.75), false)
	_add_mesh(_steam_left, puff_sp, steam_mat, Vector3(-0.065, -0.045, 0.02), Vector3.ZERO, Vector3(0.68, 0.68, 0.68), false)

	_steam_right = Node3D.new()
	_steam_right.position = Vector3(0.50, 0.66, 0.0)
	_steam_right.visible = false
	_body_pivot.add_child(_steam_right)
	_add_mesh(_steam_right, puff_sp, steam_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	_add_mesh(_steam_right, puff_sp, steam_mat, Vector3(0.075, 0.045, 0.0), Vector3.ZERO, Vector3(0.75, 0.75, 0.75), false)
	_add_mesh(_steam_right, puff_sp, steam_mat, Vector3(0.065, -0.045, 0.02), Vector3.ZERO, Vector3(0.68, 0.68, 0.68), false)

	var sweat_mat := _make_mat(Color(0.24, 0.80, 1.0), 0.12, 0.08, 0.65, Color(0.24, 0.80, 1.0), false)
	var sweat_mesh := SphereMesh.new()
	sweat_mesh.radius = 0.048
	sweat_mesh.height = 0.128
	_sweat_drop = _add_mesh(_body_pivot, sweat_mesh, sweat_mat, Vector3(0.37, 0.72, 0.22), Vector3(0, 0, -18), Vector3(0.82, 1.25, 0.82), false)
	_sweat_drop.visible = false
	_sweat_drop_2 = _add_mesh(_body_pivot, sweat_mesh, sweat_mat, Vector3(-0.37, 0.68, 0.20), Vector3(0, 0, 18), Vector3(0.74, 1.12, 0.74), false)
	_sweat_drop_2.visible = false

	# Streaming glossy cartoon crying waterfall tears!
	var tear_mat := _make_mat(Color(0.20, 0.76, 1.0, 0.92), 0.10, 0.08, 0.55, Color(0.24, 0.82, 1.0), false)
	tear_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for side_idx in range(2):
		var s: float = -1.0 if side_idx == 0 else 1.0
		var t_node := Node3D.new()
		t_node.visible = false
		_face_root.add_child(t_node)
		var t_pts := PackedVector3Array([
			Vector3(s * 0.145, 0.042, 0.372),
			Vector3(s * 0.235, 0.005, 0.345),
			Vector3(s * 0.305, -0.105, 0.285),
			Vector3(s * 0.340, -0.235, 0.225),
		])
		var t_rads := PackedFloat32Array([0.022, 0.032, 0.036, 0.026])
		_add_mesh(t_node, _build_tube_mesh(t_pts, t_rads, 10, true), tear_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
		if side_idx == 0:
			_tear_left = t_node
		else:
			_tear_right = t_node

	var aura_mat := _make_mat(Color(1.0, 0.38, 0.08, 0.68), 0.2, 0.0, 1.8, Color(1.0, 0.35, 0.06), false)
	aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var aura_mesh := TorusMesh.new()
	aura_mesh.inner_radius = 0.44
	aura_mesh.outer_radius = 0.58
	_rage_aura = _add_mesh(_visual_root, aura_mesh, aura_mat, Vector3(0, 0.14, 0), Vector3.ZERO, Vector3(1.0, 0.4, 1.0), false)
	_rage_aura.visible = false

# ==============================================================================
# UNIVERSAL MODULAR 3D CUSTOMIZATION — MATCHING BIBLE VISUELLE PIXEL-FOR-PIXEL!
# ==============================================================================

func _rebuild_cosmetics() -> void:
	if _cosmetic_root == null:
		return
	for root_n in [_cosmetic_root, _accessory_root, _left_hand_root, _right_hand_root, _left_wrist_root, _right_wrist_root, _left_leg_root, _right_leg_root, _left_shoe_root, _right_shoe_root, _feet_fx_root]:
		if root_n != null:
			for c in root_n.get_children():
				c.queue_free()

	_glasses_root = null
	_crown_root = null
	_spring_root = null
	_tuft_root = null
	_cape_root = null
	_bandana_tails_root = null
	_wings_left_root = null
	_wings_right_root = null
	_jetpack_flames_root = null
	_back_banner_root = null
	_halo_root = null
	_flame_aura_root = null

	var eq: Dictionary = CustomizationCatalog.normalize_loadout(equipped_cosmetics)
	var vars: Dictionary = eq.get("variants", {}) if eq.get("variants") is Dictionary else {}

	# PLANCHE 06: Drive Organic Velvet Satin PBR Body Skin & Custom Colors immediately!
	PawnCosmeticBuilder.apply_body_skin(self, eq)

	# Helper closure to fetch item + resolved variant primary/secondary colors
	var _slot_data := func(sk: String) -> Dictionary:
		var cid: String = str(eq.get(sk, "none"))
		if cid == "none" or cid.is_empty():
			return {"id": "none", "mesh_key": "none", "item": {}, "c1": Color.WHITE, "c2": Color.WHITE, "var_id": ""}
		var it := CustomizationCatalog.get_item(cid)
		if it.is_empty():
			return {"id": "none", "mesh_key": "none", "item": {}, "c1": Color.WHITE, "c2": Color.WHITE, "var_id": ""}
		var vid: String = str(vars.get(sk, ""))
		var v := CustomizationCatalog.get_variant(it, vid)
		return {
			"id": str(it["id"]),
			"mesh_key": str(it.get("mesh_key", "none")),
			"item": it,
			"c1": v.get("color", it.get("color", Color.WHITE)),
			"c2": v.get("color2", it.get("color2", Color.WHITE)),
			"var_id": str(v.get("id", "default")),
		}

	var d_hair: Dictionary = _slot_data.call("hair")
	var d_head: Dictionary = _slot_data.call("head")
	var d_eyes: Dictionary = _slot_data.call("eyes")
	var d_face: Dictionary = _slot_data.call("face")
	var d_audio: Dictionary = _slot_data.call("audio")
	var d_neck: Dictionary = _slot_data.call("neck")
	var d_chest: Dictionary = _slot_data.call("chest")
	var d_lhand: Dictionary = _slot_data.call("left_hand")
	var d_rhand: Dictionary = _slot_data.call("right_hand")
	var d_lwrist: Dictionary = _slot_data.call("left_wrist")
	var d_rwrist: Dictionary = _slot_data.call("right_wrist")
	var d_cape: Dictionary = _slot_data.call("cape")
	var d_back: Dictionary = _slot_data.call("back_gear")
	var d_legs: Dictionary = _slot_data.call("legs")
	var d_feet: Dictionary = _slot_data.call("feet")
	var d_feet_fx: Dictionary = _slot_data.call("feet_fx")
	var d_aura: Dictionary = _slot_data.call("aura")

	# Base PBR material palette (also tinted dynamically per slot variant!)
	var black_mat := _make_accessory_mat(Color(0.06, 0.06, 0.09), 2, 120.0, 0.065, 0.54, 0.08)
	var lens_dark_mat := _make_mat(Color(0.03, 0.04, 0.08), 0.10, 0.26)
	lens_dark_mat.metallic_specular = 0.48
	var white_mat := _make_accessory_mat(Color(0.96, 0.96, 0.98), 0, 125.0, 0.07, 0.84, 0.0)
	var orange_mat := _make_accessory_mat(Color(1.0, 0.48, 0.06), 0, 115.0, 0.075, 0.80, 0.0)
	var orange_glow_mat := _make_mat(Color(1.0, 0.52, 0.08), 0.14, 0.18, 0.75, Color(1.0, 0.48, 0.06))
	var gold_mat := _make_accessory_mat(Color(1.0, 0.78, 0.12), 4, 145.0, 0.08, 0.26, 0.88, 0.06)
	var silver_mat := _make_accessory_mat(Color(0.86, 0.90, 0.96), 4, 150.0, 0.08, 0.28, 0.86, 0.03)
	var steel_dark_mat := _make_accessory_mat(Color(0.22, 0.25, 0.32), 4, 130.0, 0.075, 0.38, 0.74, 0.0)
	var ivory_mat := _make_accessory_mat(Color(0.95, 0.91, 0.80), 2, 95.0, 0.07, 0.58, 0.02)
	var ruby_mat := _make_mat(Color(0.92, 0.05, 0.14), 0.08, 0.18, 0.34, Color(0.98, 0.10, 0.18))
	ruby_mat.metallic_specular = 0.55
	var sapphire_mat := _make_mat(Color(0.08, 0.50, 0.96), 0.08, 0.18, 0.34, Color(0.14, 0.62, 1.0))
	sapphire_mat.metallic_specular = 0.55
	var emerald_mat := _make_mat(Color(0.08, 0.82, 0.28), 0.08, 0.18, 0.34, Color(0.14, 0.88, 0.34))
	emerald_mat.metallic_specular = 0.55
	var led_cyan_mat := _make_mat(Color(0.10, 0.90, 1.0), 0.14, 0.10, 1.45, Color(0.10, 0.90, 1.0))

	var head_mk: String = str(d_head["mesh_key"])
	var face_mk: String = str(d_face["mesh_key"])
	var has_full_hat := (head_mk != "none" and head_mk not in ["couronne_royale", "couronne_imperiale", "couronne_glace"])
	var has_ninja_band := (face_mk == "bandeau_ninja")

	# --- PLANCHE 01: HAIR, HEAD, EYES, FACE, AUDIO ---
	if str(d_hair["mesh_key"]) != "none":
		if not PawnCosmeticBuilder.build_extended_hair(self, d_hair["item"], d_hair["c1"], d_hair["c2"], has_full_hat):
			var h_c1 := _make_accessory_mat(d_hair["c1"], 0, 120.0, 0.08, 0.78, 0.0)
			_build_hair_slot(str(d_hair["mesh_key"]), has_full_hat, has_ninja_band, black_mat, h_c1, gold_mat, silver_mat)

	if head_mk != "none":
		if not PawnCosmeticBuilder.build_extended_head(self, d_head["item"], d_head["c1"], d_head["c2"]):
			var hc1 := _make_accessory_mat(d_head["c1"], 4 if head_mk in ["couronne_royale", "casque_viking", "casque_chevalier"] else 0, 135.0, 0.08, 0.28 if head_mk in ["couronne_royale", "casque_viking", "casque_chevalier"] else 0.82, 0.86 if head_mk in ["couronne_royale", "casque_viking", "casque_chevalier"] else 0.0)
			var hc2 := _make_accessory_mat(d_head["c2"], 4 if head_mk == "casquette_couronne_noire" else 0, 130.0, 0.08, 0.28 if head_mk == "casquette_couronne_noire" else 0.82, 0.86 if head_mk == "casquette_couronne_noire" else 0.0)
			var gem_v := _make_mat(d_head["c2"], 0.08, 0.18, 0.45, d_head["c2"])
			if head_mk == "couronne_royale":
				_build_head_slot(head_mk, black_mat, white_mat, orange_mat, hc1, silver_mat, steel_dark_mat, ivory_mat, gem_v, sapphire_mat, emerald_mat)
			elif head_mk == "casquette_couronne_noire":
				_build_head_slot(head_mk, hc1, white_mat, orange_mat, hc2, silver_mat, steel_dark_mat, ivory_mat, ruby_mat, sapphire_mat, emerald_mat)
			else:
				_build_head_slot(head_mk, hc1, hc1 if head_mk in ["bob_blanc", "casquette_envers_blanche"] else white_mat, hc2, gold_mat, hc1 if head_mk in ["casque_viking", "casque_chevalier"] else silver_mat, steel_dark_mat, ivory_mat, ruby_mat, sapphire_mat, emerald_mat)

	if str(d_eyes["mesh_key"]) != "none":
		if not PawnCosmeticBuilder.build_extended_eyes(self, d_eyes["item"], d_eyes["c1"], d_eyes["c2"]):
			var ec1 := _make_accessory_mat(d_eyes["c1"], 2, 120.0, 0.06, 0.48, 0.14)
			var ec2 := _make_mat(d_eyes["c2"], 0.12, 0.16, 0.95, d_eyes["c2"])
			_build_eyes_slot(str(d_eyes["mesh_key"]), ec1, lens_dark_mat, white_mat, ec1, ec2, silver_mat, ec2)

	if face_mk != "none":
		if face_mk in ["bandeau_ninja", "bandeau_tete_orange"]:
			var fc1 := _make_accessory_mat(d_face["c1"], 0, 135.0, 0.09, 0.84, 0.0)
			var fc2 := _make_accessory_mat(d_face["c2"], 4, 140.0, 0.06, 0.28, 0.85)
			_build_bandana_slot(face_mk, black_mat, fc2, fc1, gold_mat, fc2)
		else:
			PawnCosmeticBuilder.build_face_slot(self, d_face["item"], d_face["c1"], d_face["c2"])

	if str(d_audio["mesh_key"]) != "none":
		if not PawnCosmeticBuilder.build_extended_audio(self, d_audio["item"], d_audio["c1"], d_audio["c2"], has_full_hat):
			var ac1 := _make_accessory_mat(d_audio["c1"], 2, 120.0, 0.06, 0.46, 0.14)
			var ac2 := _make_mat(d_audio["c2"], 0.14, 0.18, 1.35, d_audio["c2"])
			_build_audio_slot(str(d_audio["mesh_key"]), has_full_hat, ac1, ac1 if str(d_audio["mesh_key"]) == "casque_blanc_or" else white_mat, ac1, ac2, ac2, ac1, ac2)

	# --- PLANCHE 02: NECK & CHEST ---
	var neck_mk: String = str(d_neck["mesh_key"])
	if neck_mk != "none":
		if neck_mk in ["bandana_orange", "bandana_noir_couronne", "bandana_blanc_motif", "bandana_damier"]:
			var nc1 := _make_accessory_mat(d_neck["c1"], 0, 130.0, 0.09, 0.84, 0.0)
			var nc2 := _make_accessory_mat(d_neck["c2"], 4 if d_neck["c2"].r > 0.8 and d_neck["c2"].g > 0.6 else 0, 135.0, 0.07, 0.28, 0.82 if d_neck["c2"].b < 0.35 else 0.0)
			_build_bandana_slot(neck_mk, nc1 if neck_mk == "bandana_noir_couronne" else nc2, nc1 if neck_mk == "bandana_blanc_motif" else white_mat, nc1, nc2, silver_mat)
		elif not PawnCosmeticBuilder.build_extended_neck(self, d_neck["item"], d_neck["c1"], d_neck["c2"]):
			var n_met := _make_accessory_mat(d_neck["c1"], 4, 145.0, 0.07, 0.25, 0.90, 0.08)
			_build_neck_slot(neck_mk, n_met, ruby_mat, sapphire_mat)

	if str(d_chest["mesh_key"]) != "none":
		PawnCosmeticBuilder.build_chest_slot(self, d_chest["item"], d_chest["c1"], d_chest["c2"])

	# --- PLANCHE 03: INDEPENDENT LEFT/RIGHT HANDS & WRISTS ---
	if str(d_lhand["mesh_key"]) != "none":
		PawnCosmeticBuilder.build_hand_slot(self, _left_hand_root, -1.0, d_lhand["item"], d_lhand["c1"], d_lhand["c2"])
	if str(d_rhand["mesh_key"]) != "none":
		PawnCosmeticBuilder.build_hand_slot(self, _right_hand_root, 1.0, d_rhand["item"], d_rhand["c1"], d_rhand["c2"])
	if str(d_lwrist["mesh_key"]) != "none":
		PawnCosmeticBuilder.build_wrist_slot_single(self, _left_wrist_root, d_lwrist["item"], d_lwrist["c1"], d_lwrist["c2"])
	if str(d_rwrist["mesh_key"]) != "none":
		PawnCosmeticBuilder.build_wrist_slot_single(self, _right_wrist_root, d_rwrist["item"], d_rwrist["c1"], d_rwrist["c2"])

	# --- PLANCHE 04: CAPE & BACK GEAR (WINGS, JETPACK, BACKPACK, SHURIKEN, BANNER) ---
	var cape_mk: String = str(d_cape["mesh_key"])
	if cape_mk != "none":
		var cp_c1 := _make_accessory_mat(d_cape["c1"], 0, 125.0, 0.095, 0.86, 0.0)
		var cp_c2 := _make_accessory_mat(d_cape["c2"], 3 if cape_mk == "cape_royale" else 4, 140.0, 0.10, 0.92 if cape_mk == "cape_royale" else 0.28, 0.0 if cape_mk == "cape_royale" else 0.86)
		if cape_mk == "cape_royale":
			_build_back_slot_custom(cp_c1, cp_c2, gold_mat, black_mat, true, false)
		elif cape_mk in ["cape_noir_couronne", "cape_blanc_couronne"]:
			_build_back_slot_custom(cp_c1, cp_c2, cp_c2, black_mat, false, true)
		else:
			_build_back_slot_custom(cp_c1, cp_c2, gold_mat, black_mat, false, false)

	if str(d_back["mesh_key"]) != "none":
		PawnCosmeticBuilder.build_back_gear_slot(self, d_back["item"], d_back["c1"], d_back["c2"])

	# --- PLANCHE 05: INDEPENDENT MODULAR FOOTWEAR, LEGS & FEET FX ---
	var use_default_shoes := (str(d_feet["mesh_key"]) == "none" or (str(d_feet["mesh_key"]) == "sneaker_street" and str(d_feet["var_id"]) == "match"))
	PawnCosmeticBuilder.build_feet_slot(self, _left_shoe_root, -1.0, d_feet["item"], d_feet["c1"], d_feet["c2"], use_default_shoes)
	PawnCosmeticBuilder.build_feet_slot(self, _right_shoe_root, 1.0, d_feet["item"], d_feet["c1"], d_feet["c2"], use_default_shoes)
	if str(d_legs["mesh_key"]) != "none":
		PawnCosmeticBuilder.build_legs_slot(self, _left_leg_root, -1.0, d_legs["item"], d_legs["c1"], d_legs["c2"])
		PawnCosmeticBuilder.build_legs_slot(self, _right_leg_root, 1.0, d_legs["item"], d_legs["c1"], d_legs["c2"])
	if str(d_feet_fx["mesh_key"]) != "none":
		PawnCosmeticBuilder.build_feet_fx_slot(self, _feet_fx_root, d_feet_fx["item"], d_feet_fx["c1"], d_feet_fx["c2"])

	# --- PLANCHE 07: ANIMATED AURA ---
	if str(d_aura["mesh_key"]) != "none":
		PawnCosmeticBuilder.build_aura_slot_v2(self, d_aura["item"], d_aura["c1"], d_aura["c2"])

	# Drive analytical Contact AO uniforms cleanly!
	if _body_mat is ShaderMaterial:
		var bsm := _body_mat as ShaderMaterial
		bsm.set_shader_parameter("ao_crown_amount", 1.0 if head_mk != "none" else 0.0)
		bsm.set_shader_parameter("ao_glasses_amount", 1.0 if _glasses_root != null else 0.0)
		bsm.set_shader_parameter("ao_collar_amount", 1.0 if (neck_mk != "none" or cape_mk != "none" or str(d_chest["mesh_key"]) != "none") else 0.0)

func _build_back_slot_custom(cape_mat: Material, trim_mat: Material, gold_mat: Material, black_mat: Material, is_ermine: bool, has_crown_emblem: bool) -> void:
	var collar_ring := TorusMesh.new()
	collar_ring.inner_radius = 0.332
	collar_ring.outer_radius = 0.404
	collar_ring.rings = 32
	_add_mesh(_cosmetic_root, collar_ring, trim_mat, Vector3(0, BODY_CENTER_Y - 0.048, -0.02), Vector3(18, 0, 0), Vector3(1.03, 1.04, 1.03))
	if is_ermine:
		var puff_sp := SphereMesh.new()
		puff_sp.radius = 0.044
		puff_sp.height = 0.072
		puff_sp.radial_segments = 14
		for pi in range(18):
			var pa := float(pi) * TAU / 18.0
			var py := BODY_CENTER_Y - 0.048 - cos(pa) * 0.118
			var pz := cos(pa) * 0.376 - 0.02
			var px := sin(pa) * 0.380
			_add_mesh(_cosmetic_root, puff_sp, trim_mat, Vector3(px, py, pz), Vector3.ZERO, Vector3(1.15, 0.85, 0.90), false)
		var spot := SphereMesh.new()
		spot.radius = 0.012
		spot.height = 0.024
		for si in range(9):
			var sa := lerpf(-1.45, 1.45, float(si) / 8.0)
			_add_mesh(_cosmetic_root, spot, black_mat, Vector3(sin(sa) * 0.394, BODY_CENTER_Y - 0.056 - cos(sa) * 0.114, cos(sa) * 0.390 - 0.015), Vector3.ZERO, Vector3(0.75, 1.15, 0.45), false)
	var clasp := SphereMesh.new()
	clasp.radius = 0.036
	clasp.height = 0.072
	var clasp_y := BODY_CENTER_Y - 0.170
	var clasp_z := _orb_z_at(0.048, -0.170) + 0.022
	_add_mesh(_cosmetic_root, clasp, gold_mat, Vector3(-0.048, clasp_y, clasp_z), Vector3.ZERO, Vector3(1.0, 1.0, 0.55))
	_add_mesh(_cosmetic_root, clasp, gold_mat, Vector3(0.048, clasp_y, clasp_z), Vector3.ZERO, Vector3(1.0, 1.0, 0.55))
	var cord := CapsuleMesh.new()
	cord.radius = 0.014
	cord.height = 0.10
	_add_mesh(_cosmetic_root, cord, gold_mat, Vector3(0, clasp_y, clasp_z + 0.008), Vector3(0, 0, 90))
	_cape_root = Node3D.new()
	_cape_root.position = Vector3(0, 0.0, 0.0)
	_cosmetic_root.add_child(_cape_root)
	_add_mesh(_cape_root, _build_draped_cape_mesh(), cape_mat, Vector3.ZERO)
	if has_crown_emblem:
		_add_mini_crown(_cape_root, gold_mat, Vector3(0, 0.30, -0.49), Vector3(14, 180, 0), 1.45)

func _add_mini_crown(parent: Node3D, gold_mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: float = 1.0) -> void:
	# Sculpted rounded cast-gold medallion crown pendant (ZERO crude flat blocks/cones!)
	var cr := Node3D.new()
	cr.position = pos
	cr.rotation_degrees = rot_deg
	cr.scale = Vector3.ONE * scl
	parent.add_child(cr)
	var base_cap := CapsuleMesh.new()
	base_cap.radius = 0.022
	base_cap.height = 0.112
	_add_mesh(cr, base_cap, gold_mat, Vector3(0, -0.016, 0), Vector3(0, 0, 90), Vector3(1.0, 1.0, 0.65), false)
	var tip_cap := CapsuleMesh.new()
	tip_cap.radius = 0.014
	tip_cap.height = 0.058
	var pearl := SphereMesh.new()
	pearl.radius = 0.013
	pearl.height = 0.026
	for px in [-0.038, 0.0, 0.038]:
		var pxf: float = float(px)
		var py: float = 0.020 if pxf == 0.0 else 0.014
		var tilt: float = -pxf * 360.0
		_add_mesh(cr, tip_cap, gold_mat, Vector3(pxf, py, 0.0), Vector3(0, 0, tilt), Vector3(1.0, 1.0, 0.62), false)
		_add_mesh(cr, pearl, gold_mat, Vector3(pxf * 1.18, py + 0.030, 0.0), Vector3.ZERO, Vector3.ONE, false)

func _add_eyelashes(black_mat: Material) -> void:
	var lash := CapsuleMesh.new()
	lash.radius = 0.012
	lash.height = 0.072
	for side in [-1.0, 1.0]:
		var ex: float = side * 0.115
		_add_mesh(_cosmetic_root, lash, black_mat, Vector3(ex + side * 0.068, BODY_CENTER_Y + 0.115, 0.365), Vector3(0, 0, -side * 38), Vector3(1.0, 1.0, 0.55), false)
		_add_mesh(_cosmetic_root, lash, black_mat, Vector3(ex + side * 0.082, BODY_CENTER_Y + 0.092, 0.358), Vector3(0, 0, -side * 58), Vector3(0.9, 0.9, 0.55), false)

func _add_baseball_cap(parent: Node3D, cap_mat: Material, brim_mat: Material, backwards: bool = false, add_emblem_mat: Material = null, crown_emblem: bool = false) -> void:
	var cap_root := Node3D.new()
	cap_root.position = Vector3(0, BODY_CENTER_Y + 0.195, 0.0)
	cap_root.rotation_degrees = Vector3(-8 if not backwards else 8, 180 if backwards else 0, 0)
	parent.add_child(cap_root)
	var dome := SphereMesh.new()
	dome.radius = 0.368
	dome.height = 0.40
	_add_mesh(cap_root, dome, cap_mat, Vector3(0, 0.055, 0))
	var btn := SphereMesh.new()
	btn.radius = 0.035
	btn.height = 0.04
	_add_mesh(cap_root, btn, add_emblem_mat if add_emblem_mat != null else brim_mat, Vector3(0, 0.252, 0))
	var brim := CylinderMesh.new()
	brim.top_radius = 0.28
	brim.bottom_radius = 0.305
	brim.height = 0.038
	brim.radial_segments = 24
	_add_mesh(cap_root, brim, brim_mat, Vector3(0, -0.015, 0.24), Vector3(8, 0, 0), Vector3(1.05, 1.0, 0.78))
	var strap := CapsuleMesh.new()
	strap.radius = 0.018
	strap.height = 0.14
	_add_mesh(cap_root, strap, brim_mat, Vector3(0, 0.025, -0.355), Vector3(0, 0, 90), Vector3(1.0, 1.0, 0.55), false)
	if add_emblem_mat != null:
		if crown_emblem:
			_add_mini_crown(cap_root, add_emblem_mat, Vector3(0, 0.10, 0.350), Vector3(-16, 0, 0), 1.08)
		else:
			var badge := SphereMesh.new()
			badge.radius = 0.052
			badge.height = 0.105
			_add_mesh(cap_root, badge, add_emblem_mat, Vector3(0, 0.105, 0.352), Vector3(-14, 0, 0), Vector3(0.85, 1.05, 0.40), false)

func _build_hero_sneaker(parent: Node3D, side_sign: float, gold_mat: Material) -> void:
	# Section 07 — Stylized Cartoon High-Top Sneakers (~14% of anatomical height, flat rubber sole glued at y = 0.000!)
	var sn := Node3D.new()
	sn.position = Vector3(side_sign * 0.010, 0.0, 0.034)
	sn.rotation_degrees = Vector3(0.0, side_sign * 13.0, 0.0)
	parent.add_child(sn)

	var is_rouge := (char_id == "rouge")
	# Section D: Woven textile sneaker upper + calibrated warm-ivory rubber/laces (ZERO flat white blowout!)
	var upper_mat := _make_accessory_mat(base_color.darkened(0.05), 0, 145.0, 0.095, 0.84, 0.0)
	var rubber_white := _make_accessory_mat(Color(0.89, 0.89, 0.92), 1, 160.0, 0.075, 0.84, 0.0)
	var outsole_col := Color(0.74, 0.06, 0.08) if is_rouge else base_color.darkened(0.28)
	var outsole_mat := _make_accessory_mat(outsole_col, 1, 155.0, 0.085, 0.86, 0.0)
	var accent_mat: Material = gold_mat if is_rouge else _make_accessory_mat(Color(0.91, 0.91, 0.94), 0, 155.0, 0.08, 0.86, 0.0)
	var collar_mat: Material = _make_accessory_mat(Color(0.80, 0.06, 0.09), 0, 130.0, 0.09, 0.88, 0.0) if is_rouge else _make_accessory_mat(Color(0.88, 0.89, 0.92), 0, 135.0, 0.085, 0.88, 0.0)

	# 1. Thick flat-bottom rubber outsole (y = 0.000..0.016) + white rubber midsole (y = 0.010..0.042)
	var outsole_m := _build_flat_bottom_foot(0.088, 0.018, 0.136)
	var midsole_m := _build_flat_bottom_foot(0.085, 0.034, 0.132)
	_add_mesh(sn, outsole_m, outsole_mat, Vector3(0, 0.0, 0))
	_add_mesh(sn, midsole_m, gold_mat if is_rouge else rubber_white, Vector3(0, 0.010, 0))

	# 2. Rounded sneaker upper / toe-box vamp (y = 0.034..0.102) + white toe bumper
	var upper_m := _build_flat_bottom_foot(0.077, 0.072, 0.118)
	_add_mesh(sn, upper_m, upper_mat, Vector3(0, 0.032, -0.004))
	var toe_bumper := SphereMesh.new()
	toe_bumper.radius = 0.056
	toe_bumper.height = 0.054
	_add_mesh(sn, toe_bumper, rubber_white, Vector3(0, 0.036, 0.086), Vector3.ZERO, Vector3(1.16, 0.72, 0.74), false)

	# 3. High-top ankle cuff shaft + padded ankle collar ring (y = 0.072..0.134)
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.064
	shaft.bottom_radius = 0.070
	shaft.height = 0.068
	shaft.radial_segments = 16
	_add_mesh(sn, shaft, upper_mat, Vector3(0, 0.092, -0.026))

	var cuff_ring := TorusMesh.new()
	cuff_ring.inner_radius = 0.050
	cuff_ring.outer_radius = 0.072
	cuff_ring.rings = 20
	_add_mesh(sn, cuff_ring, collar_mat, Vector3(0, 0.124, -0.026), Vector3.ZERO, Vector3(1.04, 0.85, 1.08), false)

	# 4. Raised front sneaker tongue + 3 crisscross 3D laces
	var tongue := CapsuleMesh.new()
	tongue.radius = 0.028
	tongue.height = 0.065
	_add_mesh(sn, tongue, accent_mat, Vector3(0, 0.118, 0.034), Vector3(24, 0, 0), Vector3(1.45, 1.0, 0.55), false)

	var lace := CapsuleMesh.new()
	lace.radius = 0.0085
	lace.height = 0.076
	for ly_i in range(3):
		var ly := 0.068 + float(ly_i) * 0.017
		var lz := 0.072 - float(ly_i) * 0.016
		_add_mesh(sn, lace, accent_mat, Vector3(0, ly, lz), Vector3(18, 0, 78), Vector3.ONE, false)
		_add_mesh(sn, lace, accent_mat, Vector3(0, ly, lz), Vector3(18, 0, -78), Vector3.ONE, false)

	# 5. Sporty contrasting side stripes on sneaker flanks
	var stripe := BoxMesh.new()
	stripe.size = Vector3(0.012, 0.024, 0.092)
	for fl_s in [-1.0, 1.0]:
		var flf: float = float(fl_s)
		_add_mesh(sn, stripe, accent_mat, Vector3(flf * 0.072, 0.056, -0.008), Vector3(-14, 0, 0), Vector3.ONE, false)

func _build_hair_slot(hair_id: String, has_full_hat: bool, has_ninja_band: bool, black_mat: Material, orange_mat: Material, gold_mat: Material, silver_mat: Material) -> void:
	var skull_top := BODY_CENTER_Y + _orb_ry()
	match hair_id:
		"pics_classique":
			# BLEU'S ICONIC 3 PLUMP SMOOTH ORGANIC TOP GROWTHS seamlessly emerging from skull (using _limb_mat — ZERO dark tips!)
			_tuft_root = Node3D.new()
			_tuft_root.position = Vector3(0, skull_top - 0.068 if has_full_hat else skull_top - 0.052, 0.09 if has_full_hat else 0.0)
			if has_full_hat:
				_tuft_root.scale = Vector3(0.72, 0.58, 0.72)
			_cosmetic_root.add_child(_tuft_root)
			var c_pts := PackedVector3Array([Vector3(0, -0.040, 0), Vector3(0, 0.052, -0.002), Vector3(0, 0.125, -0.006), Vector3(0, 0.162, -0.008)])
			var c_rads := PackedFloat32Array([0.082, 0.064, 0.042, 0.028])
			_add_mesh(_tuft_root, _build_tube_mesh(c_pts, c_rads, 18, true), _limb_mat, Vector3.ZERO)
			for side in [-1.0, 1.0]:
				var sf: float = float(side)
				var s_pts := PackedVector3Array([
					Vector3(sf * 0.048, -0.046, 0.0),
					Vector3(sf * 0.092, 0.026, 0.002),
					Vector3(sf * 0.124, 0.090, 0.004),
					Vector3(sf * 0.140, 0.118, 0.004),
				])
				var s_rads := PackedFloat32Array([0.068, 0.054, 0.036, 0.024])
				_add_mesh(_tuft_root, _build_tube_mesh(s_pts, s_rads, 16, true), _limb_mat, Vector3.ZERO)

		"ressort_malice":
			# VERT'S ICONIC TOP APPENDAGE + THIN GLOWING SPIRAL HALO (Profile 03 — hidden when Ninja headband is worn!)
			if has_ninja_band:
				return
			_spring_root = Node3D.new()
			_spring_root.position = Vector3(0, skull_top - 0.018, 0.0)
			_cosmetic_root.add_child(_spring_root)
			# Small green organic top appendage (using _limb_mat — clean seamless merge!)
			var nub_pts := PackedVector3Array([Vector3(0, -0.018, 0), Vector3(0, 0.034, 0), Vector3(0, 0.072, 0)])
			var nub_rads := PackedFloat32Array([0.052, 0.038, 0.022])
			_add_mesh(_spring_root, _build_tube_mesh(nub_pts, nub_rads, 14, true), _limb_mat, Vector3.ZERO)
			# Fine softly glowing spiral halo floating right above appendage
			var halo_mat := _make_mat(Color(0.88, 1.0, 0.90), 0.14, 0.45, 0.50, Color(0.56, 1.0, 0.62))
			var turns := 3.2
			var segs := 68
			var sp_pts := PackedVector3Array()
			var sp_rads := PackedFloat32Array()
			for i in range(segs + 1):
				var t := float(i) / float(segs)
				var ang := t * turns * TAU
				var coil_r := lerpf(0.052, 0.088, sin(t * PI) * 0.45 + t * 0.55)
				if i < 5:
					coil_r = lerpf(0.010, 0.052, float(i) / 5.0)
				var y := 0.032 + t * 0.185
				sp_pts.append(Vector3(cos(ang) * coil_r, y, sin(ang) * coil_r))
				sp_rads.append(0.0115)
			var spring_mesh := _build_tube_mesh(sp_pts, sp_rads, 10, true)
			_add_mesh(_spring_root, spring_mesh, halo_mat, Vector3.ZERO)

		"boucle_rigolo":
			# JAUNE'S ICONIC 3 SOFT ROUNDED ORGANIC TOP GROWTHS (using _limb_mat — ZERO brown/dark tips!)
			_tuft_root = Node3D.new()
			_tuft_root.position = Vector3(0, skull_top - 0.065 if has_full_hat else skull_top - 0.050, 0.09 if has_full_hat else 0.062)
			if has_full_hat:
				_tuft_root.scale = Vector3(0.75, 0.65, 0.75)
			_cosmetic_root.add_child(_tuft_root)
			var c_pts := PackedVector3Array([Vector3(0, -0.040, 0), Vector3(0, 0.044, 0.0), Vector3(0, 0.105, 0.003), Vector3(0, 0.132, 0.004)])
			var c_rads := PackedFloat32Array([0.076, 0.064, 0.046, 0.032])
			_add_mesh(_tuft_root, _build_tube_mesh(c_pts, c_rads, 18, true), _limb_mat, Vector3.ZERO)
			for side in [-1.0, 1.0]:
				var sf: float = float(side)
				var s_pts := PackedVector3Array([
					Vector3(sf * 0.052, -0.042, 0.0),
					Vector3(sf * 0.094, 0.022, 0.002),
					Vector3(sf * 0.124, 0.076, 0.004),
					Vector3(sf * 0.136, 0.098, 0.004),
				])
				var s_rads := PackedFloat32Array([0.062, 0.050, 0.036, 0.026])
				_add_mesh(_tuft_root, _build_tube_mesh(s_pts, s_rads, 16, true), _limb_mat, Vector3.ZERO)

		"pics_flamme":
			_tuft_root = Node3D.new()
			_tuft_root.position = Vector3(0, 0.76 if has_full_hat else 0.82, 0.08 if has_full_hat else 0.01)
			if has_full_hat:
				_tuft_root.scale = Vector3(0.75, 0.62, 0.75)
			_cosmetic_root.add_child(_tuft_root)
			var flame_mat := orange_mat
			var tip_mat := _make_mat(Color(1.0, 0.78, 0.12), 0.18, 0.05, 0.28, Color(1.0, 0.72, 0.10))
			var sp_pts := PackedVector3Array([Vector3(0, -0.02, 0), Vector3(-0.01, 0.08, -0.01), Vector3(-0.02, 0.19, -0.03)])
			var sp_rads := PackedFloat32Array([0.068, 0.048, 0.014])
			var flame_spike := _build_tube_mesh(sp_pts, sp_rads, 12, true)
			_add_mesh(_tuft_root, flame_spike, flame_mat, Vector3(0, 0.0, 0.0), Vector3(-8, 0, -6))
			_add_mesh(_tuft_root, flame_spike, flame_mat, Vector3(-0.10, -0.02, 0.02), Vector3(-6, 0, 26), Vector3(0.86, 0.86, 0.86))
			_add_mesh(_tuft_root, flame_spike, flame_mat, Vector3(0.10, -0.02, 0.02), Vector3(-6, 0, -28), Vector3(0.86, 0.86, 0.86))
			_add_mesh(_tuft_root, flame_spike, tip_mat, Vector3(0.03, 0.03, 0.03), Vector3(-10, 0, -14), Vector3(0.74, 0.84, 0.74))

		"meches_vagues":
			_add_eyelashes(black_mat)
			var hair_col := base_color.lightened(0.14) if base_color.get_luminance() < 0.75 else Color(1.0, 0.52, 0.68)
			var hair_mat := _make_mat(hair_col, 0.22, 0.06, 0.10, hair_col)
			var wave := SphereMesh.new()
			wave.radius = 0.145
			wave.height = 0.27
			if not has_full_hat:
				_add_mesh(_cosmetic_root, wave, hair_mat, Vector3(0.0, 0.82, 0.02), Vector3(0, 0, -10), Vector3(1.42, 0.82, 1.12))
			_add_mesh(_cosmetic_root, wave, hair_mat, Vector3(-0.30, 0.64, -0.02), Vector3(0, 0, 24), Vector3(0.88, 1.08, 0.90))
			_add_mesh(_cosmetic_root, wave, hair_mat, Vector3(0.30, 0.64, -0.02), Vector3(0, 0, -24), Vector3(0.88, 1.08, 0.90))
			_add_mesh(_cosmetic_root, wave, hair_mat, Vector3(-0.35, 0.47, -0.06), Vector3(0, 0, 14), Vector3(0.78, 1.00, 0.82))
			_add_mesh(_cosmetic_root, wave, hair_mat, Vector3(0.35, 0.47, -0.06), Vector3(0, 0, -14), Vector3(0.78, 1.00, 0.82))

		"crete_volt":
			_tuft_root = Node3D.new()
			_tuft_root.position = Vector3(0, 0.76 if has_full_hat else 0.81, 0.08 if has_full_hat else 0.0)
			if has_full_hat:
				_tuft_root.scale = Vector3(0.74, 0.60, 0.74)
			_cosmetic_root.add_child(_tuft_root)
			var lime_mat := _make_mat(accent_color, 0.20, 0.05, 0.20, accent_color)
			var sp_pts := PackedVector3Array([Vector3(0, -0.02, 0), Vector3(0, 0.08, 0), Vector3(0, 0.16, 0)])
			var sp_rads := PackedFloat32Array([0.048, 0.036, 0.012])
			var sp_m := _build_tube_mesh(sp_pts, sp_rads, 10, true)
			for idx in range(5):
				var ang := lerpf(-42.0, 42.0, float(idx) / 4.0)
				var xoff := sin(deg_to_rad(ang)) * 0.19
				_add_mesh(_tuft_root, sp_m, lime_mat, Vector3(xoff, -0.01 + (1.0 - absf(xoff)) * 0.03, 0.02), Vector3(-6, 0, -ang))

		"noeud_star":
			_add_eyelashes(black_mat)
			var bow_root := Node3D.new()
			bow_root.position = Vector3(-0.18, 0.80, 0.12) if has_full_hat else Vector3(0, 0.85, 0.04)
			bow_root.rotation_degrees = Vector3(12, 18, 22) if has_full_hat else Vector3(10, 0, -6)
			bow_root.scale = Vector3.ONE * (0.72 if has_full_hat else 1.0)
			_cosmetic_root.add_child(bow_root)
			var bow_mat := _make_mat(Color(1.0, 0.20, 0.72), 0.20, 0.05, 0.22, Color(1.0, 0.26, 0.78))
			var knot := SphereMesh.new()
			knot.radius = 0.068
			knot.height = 0.136
			_add_mesh(bow_root, knot, gold_mat, Vector3.ZERO)
			var loop := SphereMesh.new()
			loop.radius = 0.125
			loop.height = 0.21
			_add_mesh(bow_root, loop, bow_mat, Vector3(-0.145, 0.03, 0), Vector3(0, 0, 24), Vector3(1.15, 0.85, 0.52))
			_add_mesh(bow_root, loop, bow_mat, Vector3(0.145, 0.03, 0), Vector3(0, 0, -24), Vector3(1.15, 0.85, 0.52))

		"moustache_baron":
			var stache_mat := _make_mat(Color(0.14, 0.07, 0.04), 0.28, 0.02)
			for side in [-1.0, 1.0]:
				var st_pts := PackedVector3Array([
					Vector3(0.0, 0.425, 0.400),
					Vector3(side * 0.075, 0.415, 0.392),
					Vector3(side * 0.155, 0.435, 0.365),
				])
				var st_rads := PackedFloat32Array([0.034, 0.036, 0.016])
				_add_mesh(_cosmetic_root, _build_tube_mesh(st_pts, st_rads, 10, true), stache_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)

func _build_head_slot(
	head_id: String,
	black_mat: Material,
	white_mat: Material,
	orange_mat: Material,
	gold_mat: Material,
	silver_mat: Material,
	steel_dark_mat: Material,
	ivory_mat: Material,
	ruby_mat: Material,
	sapphire_mat: Material,
	emerald_mat: Material
) -> void:
	match head_id:
		"couronne_royale":
			# ROUGE'S ICONIC ROYAL GOLDEN CROWN (Profile 02: thick golden metallic band, 5 rounded peaks, pearls & crimson ruby gems!)
			_crown_root = Node3D.new()
			_crown_root.position = Vector3(0, BODY_CENTER_Y + _orb_ry() - 0.060, 0.0)
			_cosmetic_root.add_child(_crown_root)

			var crown_band := _build_royal_crown_band(0.200, 0.252, 0.092, 5, 0.128, 0.034)
			_add_mesh(_crown_root, crown_band, gold_mat, Vector3.ZERO)

			# Thick sculpted golden metallic bottom rim
			var rim_ring := TorusMesh.new()
			rim_ring.inner_radius = 0.180
			rim_ring.outer_radius = 0.218
			rim_ring.rings = 32
			_add_mesh(_crown_root, rim_ring, gold_mat, Vector3(0, 0.008, 0), Vector3.ZERO, Vector3(1.0, 0.84, 1.0))

			# Golden pearls seated directly ON all 5 peaks
			var pearl := SphereMesh.new()
			pearl.radius = 0.028
			pearl.height = 0.056
			for idx in range(5):
				var ang := float(idx) * TAU / 5.0
				var boost := 0.034 if idx == 0 else 0.0
				var h := 0.092 + 0.128 + boost
				var rt := lerpf(0.200, 0.252, clampf(h / 0.220, 0.0, 1.35)) - 0.011
				_add_mesh(_crown_root, pearl, gold_mat, Vector3(sin(ang) * rt, h + 0.004, cos(ang) * rt))

			# 5 faceted 3D crimson ruby jewels set in the golden base band (Profile 02!)
			var gem_mesh := _build_diamond_gem(0.030, 0.048, 0.024)
			for idx in range(5):
				var ang := float(idx) * TAU / 5.0
				var gr := 0.224
				var gp := Vector3(sin(ang) * gr, 0.072, cos(ang) * gr)
				_add_mesh(_crown_root, gem_mesh, ruby_mat, gp, Vector3(0, rad_to_deg(ang), 0), Vector3.ONE, false)

		"casquette_couronne_noire":
			_add_baseball_cap(_cosmetic_root, black_mat, black_mat, false, gold_mat, true)

		"casquette_envers_blanche":
			_add_baseball_cap(_cosmetic_root, white_mat, silver_mat, true, orange_mat, false)

		"casquette_orange":
			_add_baseball_cap(_cosmetic_root, white_mat, orange_mat, false, orange_mat, true)

		"bonnet_orange":
			var beanie_root := Node3D.new()
			beanie_root.position = Vector3(0, BODY_CENTER_Y + 0.225, -0.01)
			beanie_root.rotation_degrees = Vector3(-8, 0, 0)
			_cosmetic_root.add_child(beanie_root)
			var knit_mat := _make_mat(Color(1.0, 0.46, 0.06), 0.56, 0.02)
			var knit_dark := _make_mat(Color(0.86, 0.32, 0.04), 0.58, 0.02)
			var dome := SphereMesh.new()
			dome.radius = 0.365
			dome.height = 0.43
			_add_mesh(beanie_root, dome, knit_mat, Vector3(0, 0.04, 0))
			var cuff := TorusMesh.new()
			cuff.inner_radius = 0.305
			cuff.outer_radius = 0.386
			_add_mesh(beanie_root, cuff, knit_dark, Vector3(0, -0.045, 0.0), Vector3.ZERO, Vector3(1.0, 1.55, 1.0))
			var pom := SphereMesh.new()
			pom.radius = 0.074
			pom.height = 0.148
			_add_mesh(beanie_root, pom, knit_mat, Vector3(0, 0.265, 0))

		"bob_noir", "bob_blanc":
			var is_dark := (head_id == "bob_noir")
			var bob_mat := black_mat if is_dark else white_mat
			var band_mat := steel_dark_mat if is_dark else silver_mat
			var bob_root := Node3D.new()
			bob_root.position = Vector3(0, BODY_CENTER_Y + 0.265, 0.0)
			bob_root.rotation_degrees = Vector3(-6, 0, 0)
			_cosmetic_root.add_child(bob_root)
			var crown := CylinderMesh.new()
			crown.top_radius = 0.275
			crown.bottom_radius = 0.342
			crown.height = 0.195
			crown.radial_segments = 28
			_add_mesh(bob_root, crown, bob_mat, Vector3(0, 0.08, 0))
			var brim := CylinderMesh.new()
			brim.top_radius = 0.348
			brim.bottom_radius = 0.452
			brim.height = 0.085
			brim.radial_segments = 28
			_add_mesh(bob_root, brim, bob_mat, Vector3(0, -0.025, 0))
			var band := TorusMesh.new()
			band.inner_radius = 0.295
			band.outer_radius = 0.352
			_add_mesh(bob_root, band, band_mat, Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(1.0, 0.75, 1.0))

		"chapeau_fleuri":
			var hat_root := Node3D.new()
			hat_root.position = Vector3(0, BODY_CENTER_Y + 0.285, -0.01)
			hat_root.rotation_degrees = Vector3(-10, 0, -8)
			_cosmetic_root.add_child(hat_root)
			var hat_mat := _make_mat(Color(1.0, 0.34, 0.54), 0.32, 0.04)
			var rib_mat := _make_mat(Color(1.0, 0.68, 0.78), 0.24, 0.05)
			var brim := CylinderMesh.new()
			brim.top_radius = 0.455
			brim.bottom_radius = 0.475
			brim.height = 0.04
			brim.radial_segments = 28
			_add_mesh(hat_root, brim, hat_mat, Vector3(0, 0.0, 0))
			var crown := SphereMesh.new()
			crown.radius = 0.28
			crown.height = 0.31
			_add_mesh(hat_root, crown, hat_mat, Vector3(0, 0.09, 0))
			var ribbon := TorusMesh.new()
			ribbon.inner_radius = 0.24
			ribbon.outer_radius = 0.29
			_add_mesh(hat_root, ribbon, rib_mat, Vector3(0, 0.03, 0), Vector3.ZERO, Vector3(1.0, 0.7, 1.0))
			var fl_root := Node3D.new()
			fl_root.position = Vector3(-0.25, 0.075, 0.16)
			fl_root.rotation_degrees = Vector3(20, -35, 18)
			hat_root.add_child(fl_root)
			var pet_mat := _make_mat(Color(1.0, 0.94, 0.72), 0.2, 0.0, 0.15, Color(1.0, 0.9, 0.6))
			var pet := SphereMesh.new()
			pet.radius = 0.042
			pet.height = 0.075
			for fi in range(5):
				var fa := float(fi) * TAU / 5.0
				_add_mesh(fl_root, pet, pet_mat, Vector3(cos(fa) * 0.055, sin(fa) * 0.055, 0), Vector3.ZERO, Vector3(1.0, 1.0, 0.45), false)
			_add_mesh(fl_root, pet, gold_mat, Vector3(0, 0, 0.015), Vector3.ZERO, Vector3(0.75, 0.75, 0.5), false)

		"chapeau_fedora":
			var fed_root := Node3D.new()
			fed_root.position = Vector3(0, BODY_CENTER_Y + 0.275, -0.01)
			fed_root.rotation_degrees = Vector3(-10, 0, 6)
			_cosmetic_root.add_child(fed_root)
			var fed_mat := _make_mat(Color(0.56, 0.30, 0.12), 0.38, 0.04)
			var band_mat := _make_mat(Color(0.16, 0.09, 0.05), 0.36, 0.05)
			var brim := CylinderMesh.new()
			brim.top_radius = 0.455
			brim.bottom_radius = 0.475
			brim.height = 0.038
			brim.radial_segments = 28
			_add_mesh(fed_root, brim, fed_mat, Vector3(0, 0.0, 0.02), Vector3.ZERO, Vector3(0.95, 1.0, 1.10))
			var crown := CylinderMesh.new()
			crown.top_radius = 0.22
			crown.bottom_radius = 0.28
			crown.height = 0.22
			_add_mesh(fed_root, crown, fed_mat, Vector3(0, 0.11, 0.0))
			var band := TorusMesh.new()
			band.inner_radius = 0.24
			band.outer_radius = 0.295
			_add_mesh(fed_root, band, band_mat, Vector3(0, 0.04, 0.0), Vector3.ZERO, Vector3(1.0, 0.85, 1.0))

		"casque_viking":
			# Riveted steel Viking helmet with smooth lofted curved ivory horns!
			var helm_root := Node3D.new()
			helm_root.position = Vector3(0, BODY_CENTER_Y + 0.185, -0.01)
			helm_root.rotation_degrees = Vector3(-10, 0, 0)
			_cosmetic_root.add_child(helm_root)
			var dome := SphereMesh.new()
			dome.radius = 0.364
			dome.height = 0.44
			_add_mesh(helm_root, dome, silver_mat, Vector3(0, 0.05, 0))
			# Center steel ridge band
			var ridge_pts := PackedVector3Array()
			var ridge_rads := PackedFloat32Array()
			for ri in range(11):
				var ra := lerpf(-1.05, 1.05, float(ri) / 10.0)
				ridge_pts.append(Vector3(0, 0.05 + cos(ra) * 0.225, sin(ra) * 0.366))
				ridge_rads.append(0.024)
			_add_mesh(helm_root, _build_tube_mesh(ridge_pts, ridge_rads, 8, true), steel_dark_mat, Vector3.ZERO)
			var rim := TorusMesh.new()
			rim.inner_radius = 0.312
			rim.outer_radius = 0.380
			_add_mesh(helm_root, rim, steel_dark_mat, Vector3(0, -0.015, 0), Vector3.ZERO, Vector3(1.0, 1.45, 1.0))
			var rivet := SphereMesh.new()
			rivet.radius = 0.021
			rivet.height = 0.042
			for r_i in range(7):
				var ra := lerpf(-1.30, 1.30, float(r_i) / 6.0)
				_add_mesh(helm_root, rivet, gold_mat, Vector3(sin(ra) * 0.376, -0.01, cos(ra) * 0.376))
			# Smooth curved tapering ivory horns
			var sock := CylinderMesh.new()
			sock.top_radius = 0.062
			sock.bottom_radius = 0.072
			sock.height = 0.052
			for side in [-1.0, 1.0]:
				_add_mesh(helm_root, sock, gold_mat, Vector3(side * 0.34, 0.06, 0.02), Vector3(0, 0, -side * 72))
				var horn_pts := PackedVector3Array([
					Vector3(side * 0.34, 0.06, 0.02),
					Vector3(side * 0.44, 0.09, 0.025),
					Vector3(side * 0.51, 0.165, 0.03),
					Vector3(side * 0.525, 0.265, 0.035),
					Vector3(side * 0.485, 0.345, 0.04),
				])
				var horn_rads := PackedFloat32Array([0.058, 0.050, 0.038, 0.024, 0.008])
				_add_mesh(helm_root, _build_tube_mesh(horn_pts, horn_rads, 12, true), ivory_mat, Vector3.ZERO)

		"casque_chevalier":
			var kh_root := Node3D.new()
			kh_root.position = Vector3(0, BODY_CENTER_Y + 0.185, -0.01)
			kh_root.rotation_degrees = Vector3(-8, 0, 0)
			_cosmetic_root.add_child(kh_root)
			var dome := SphereMesh.new()
			dome.radius = 0.368
			dome.height = 0.46
			_add_mesh(kh_root, dome, silver_mat, Vector3(0, 0.05, 0))
			var brow := TorusMesh.new()
			brow.inner_radius = 0.314
			brow.outer_radius = 0.382
			_add_mesh(kh_root, brow, gold_mat, Vector3(0, -0.015, 0), Vector3.ZERO, Vector3(1.0, 1.35, 1.0))
			# Nose guard bar
			var nguard := BoxMesh.new()
			nguard.size = Vector3(0.036, 0.18, 0.028)
			_add_mesh(kh_root, nguard, silver_mat, Vector3(0, -0.09, 0.375), Vector3(8, 0, 0))
			# Flowing sculpted crimson knight plume
			var plume_mat := _make_mat(Color(0.95, 0.08, 0.14), 0.28, 0.05, 0.16, Color(1.0, 0.14, 0.20))
			var pl_pts := PackedVector3Array([
				Vector3(0, 0.26, 0.10),
				Vector3(0, 0.36, -0.02),
				Vector3(0, 0.34, -0.18),
				Vector3(0, 0.24, -0.32),
				Vector3(0, 0.12, -0.38),
			])
			var pl_rads := PackedFloat32Array([0.042, 0.068, 0.072, 0.054, 0.024])
			_add_mesh(kh_root, _build_tube_mesh(pl_pts, pl_rads, 12, true), plume_mat, Vector3.ZERO)

func _build_eyes_slot(
	eyes_id: String,
	black_mat: Material,
	lens_dark_mat: Material,
	white_mat: Material,
	orange_mat: Material,
	orange_glow_mat: Material,
	silver_mat: Material,
	led_cyan_mat: Material
) -> void:
	match eyes_id:
		"lunettes_pixel":
			# ICONIC 8-BIT STEPPED PIXEL SUNGLASSES (following orb curvature cleanly — Profile 01!)
			_glasses_root = Node3D.new()
			_glasses_root.position = Vector3(0, BODY_CENTER_Y + 0.070, _orb_rz() + 0.016)
			_cosmetic_root.add_child(_glasses_root)

			var px_black := _make_accessory_mat(Color(0.04, 0.04, 0.06), 2, 135.0, 0.06, 0.52, 0.06)
			var px_white := _make_mat(Color(0.98, 0.98, 1.0), 0.24, 0.0, 0.24, Color(0.98, 0.98, 1.0))

			var px := 0.028
			var depth := 0.036

			var top_bar := BoxMesh.new()
			top_bar.size = Vector3(px * 17.5, px * 1.45, depth)
			_add_mesh(_glasses_root, top_bar, px_black, Vector3(0, px * 2.0, 0.0))

			for side in [-1.0, 1.0]:
				var sf: float = float(side)
				var arm_pts := PackedVector3Array([
					Vector3(sf * (px * 8.4), px * 1.9, -0.005),
					Vector3(sf * (_orb_rx() - 0.014), px * 1.5, -0.145),
					Vector3(sf * (_orb_rx() + 0.006), px * 0.9, -0.320),
					Vector3(sf * (_orb_rx() - 0.012), -px * 0.3, -0.410),
				])
				var arm_rads := PackedFloat32Array([0.016, 0.015, 0.014, 0.011])
				_add_mesh(_glasses_root, _build_tube_mesh(arm_pts, arm_rads, 8, true), px_black, Vector3.ZERO)

			# Stepped-pixel tapered lenses (exact 3-tier pixel stair-step silhouette)
			var tier_1 := BoxMesh.new()
			tier_1.size = Vector3(px * 6.8, px * 1.5, depth)
			var tier_2 := BoxMesh.new()
			tier_2.size = Vector3(px * 5.6, px * 1.4, depth)
			var tier_3 := BoxMesh.new()
			tier_3.size = Vector3(px * 4.0, px * 1.25, depth)
			var glint_cube := BoxMesh.new()
			glint_cube.size = Vector3(px * 0.96, px * 0.96, 0.012)

			for side in [-1.0, 1.0]:
				var lx: float = side * (px * 4.95)
				var ry: float = -side * 13.0
				var lens := Node3D.new()
				lens.position = Vector3(lx, 0.0, -0.008)
				lens.rotation_degrees = Vector3(0, ry, 0)
				_glasses_root.add_child(lens)
				_add_mesh(lens, tier_1, px_black, Vector3(0, px * 0.65, 0))
				_add_mesh(lens, tier_2, px_black, Vector3(0, -px * 0.65, 0))
				_add_mesh(lens, tier_3, px_black, Vector3(0, -px * 1.85, 0))
				# Exact crisp 8-bit diagonal white reflection pixel clusters (matching bleu_turn.png!)
				var glints := [
					Vector2(-1.6, 0.72), Vector2(-0.55, -0.32), Vector2(0.50, -1.35),
					Vector2(0.75, 0.72), Vector2(1.80, -0.32),
				]
				for g in glints:
					_add_mesh(lens, glint_cube, px_white, Vector3(g.x * px, g.y * px, depth * 0.5 + 0.003), Vector3.ZERO, Vector3.ONE, false)

		"lunettes_noires", "lunettes_orange", "lunettes_neon":
			# Sleek tinted sunglasses hugging facial contour (Profile 04!)
			_glasses_root = Node3D.new()
			_glasses_root.position = Vector3(0, BODY_CENTER_Y + 0.070, _orb_rz() + 0.018)
			_cosmetic_root.add_child(_glasses_root)

			var frame_mat: Material = orange_mat if eyes_id == "lunettes_neon" else black_mat
			var lens_mat: Material = orange_glow_mat if eyes_id == "lunettes_orange" else lens_dark_mat

			var bridge := CapsuleMesh.new()
			bridge.radius = 0.018
			bridge.height = 0.125
			_add_mesh(_glasses_root, bridge, frame_mat, Vector3(0, 0.030, 0.014), Vector3(0, 0, 90))

			for side in [-1.0, 1.0]:
				var sf: float = float(side)
				var tp := PackedVector3Array([
					Vector3(sf * 0.238, 0.030, -0.022),
					Vector3(sf * (_orb_rx() - 0.006), 0.026, -0.165),
					Vector3(sf * (_orb_rx() + 0.008), 0.010, -0.345),
				])
				_add_mesh(_glasses_root, _build_tube_mesh(tp, PackedFloat32Array([0.015, 0.014, 0.012]), 8, true), frame_mat, Vector3.ZERO)

			var frame_m := CylinderMesh.new()
			frame_m.top_radius = 0.098
			frame_m.bottom_radius = 0.092
			frame_m.height = 0.036
			frame_m.radial_segments = 24
			var lens_m := CylinderMesh.new()
			lens_m.top_radius = 0.082
			lens_m.bottom_radius = 0.078
			lens_m.height = 0.040
			lens_m.radial_segments = 24
			var glare_bar := CapsuleMesh.new()
			glare_bar.radius = 0.008
			glare_bar.height = 0.085
			var glare_mat := _make_mat(Color(1, 1, 1, 0.48), 0.05, 0.0, 0.35, Color(1, 1, 1), false)
			glare_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

			for side in [-1.0, 1.0]:
				var lx: float = float(side) * 0.136
				var ry: float = -float(side) * 16.0
				_add_mesh(_glasses_root, frame_m, frame_mat, Vector3(lx, -0.004, -0.006), Vector3(90, -ry, 0), Vector3(1.18, 1.0, 0.88))
				_add_mesh(_glasses_root, lens_m, lens_mat, Vector3(lx, -0.004, 0.001), Vector3(90, -ry, 0), Vector3(1.10, 1.0, 0.82))
				_add_mesh(_glasses_root, glare_bar, glare_mat, Vector3(lx - 0.032, 0.012, 0.022), Vector3(0, ry, -34), Vector3.ONE, false)

			if eyes_id == "lunettes_noires":
				var rivet := SphereMesh.new()
				rivet.radius = 0.014
				rivet.height = 0.028
				_add_mesh(_glasses_root, rivet, silver_mat, Vector3(-0.232, 0.026, -0.024), Vector3.ZERO, Vector3.ONE, false)
				_add_mesh(_glasses_root, rivet, silver_mat, Vector3(0.232, 0.026, -0.024), Vector3.ZERO, Vector3.ONE, false)

		"lunettes_coeur":
			_glasses_root = Node3D.new()
			_glasses_root.position = Vector3(0, BODY_CENTER_Y + 0.080, 0.396)
			_cosmetic_root.add_child(_glasses_root)
			var bridge := CapsuleMesh.new()
			bridge.radius = 0.015
			bridge.height = 0.12
			_add_mesh(_glasses_root, bridge, white_mat, Vector3(0, 0.024, 0.012), Vector3(0, 0, 90))
			var lobe := SphereMesh.new()
			lobe.radius = 0.058
			lobe.height = 0.116
			var tip := CylinderMesh.new()
			tip.top_radius = 0.088
			tip.bottom_radius = 0.012
			tip.height = 0.095
			for side in [-1.0, 1.0]:
				var heart := Node3D.new()
				heart.position = Vector3(side * 0.136, 0.0, -0.004)
				heart.rotation_degrees = Vector3(0, -side * 14.0, 0)
				_glasses_root.add_child(heart)
				_add_mesh(heart, lobe, white_mat, Vector3(-0.040, 0.028, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 0.42))
				_add_mesh(heart, lobe, white_mat, Vector3(0.040, 0.028, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 0.42))
				_add_mesh(heart, tip, white_mat, Vector3(0.0, -0.032, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 0.42))
				_add_mesh(heart, lobe, lens_dark_mat, Vector3(-0.034, 0.026, 0.008), Vector3.ZERO, Vector3(0.80, 0.80, 0.38))
				_add_mesh(heart, lobe, lens_dark_mat, Vector3(0.034, 0.026, 0.008), Vector3.ZERO, Vector3(0.80, 0.80, 0.38))
				_add_mesh(heart, tip, lens_dark_mat, Vector3(0.0, -0.026, 0.008), Vector3.ZERO, Vector3(0.80, 0.80, 0.38))

		"visiere_cyber":
			_glasses_root = Node3D.new()
			_glasses_root.position = Vector3(0, BODY_CENTER_Y + 0.070, 0.375)
			_cosmetic_root.add_child(_glasses_root)
			var strap := TorusMesh.new()
			strap.inner_radius = 0.365
			strap.outer_radius = 0.408
			_add_mesh(_glasses_root, strap, _make_mat(Color(0.14, 0.22, 0.48), 0.35, 0.1), Vector3(0, 0.0, -0.375), Vector3.ZERO, Vector3(1.0, 1.45, 1.0))
			var visor_frame := CapsuleMesh.new()
			visor_frame.radius = 0.094
			visor_frame.height = 0.38
			_add_mesh(_glasses_root, visor_frame, _make_mat(Color(0.08, 0.14, 0.32), 0.16, 0.35), Vector3(0, 0.0, -0.01), Vector3(0, 0, 90), Vector3(1.0, 1.0, 0.58))
			var visor_lens := CapsuleMesh.new()
			visor_lens.radius = 0.074
			visor_lens.height = 0.35
			var lens_mat := _make_mat(Color(0.68, 0.18, 0.96), 0.08, 0.45, 0.65, Color(0.24, 0.88, 1.0))
			_add_mesh(_glasses_root, visor_lens, lens_mat, Vector3(0, 0.0, 0.02), Vector3(0, 0, 90), Vector3(1.0, 1.0, 0.45), false)
			_add_mesh(_glasses_root, visor_lens, led_cyan_mat, Vector3(0, 0.048, 0.036), Vector3(0, 0, 90), Vector3(0.22, 0.96, 0.22), false)

		"lunettes_volets":
			_glasses_root = Node3D.new()
			_glasses_root.position = Vector3(0, BODY_CENTER_Y + 0.075, 0.388)
			_cosmetic_root.add_child(_glasses_root)
			var y_mat := _make_mat(Color(1.0, 0.86, 0.12), 0.16, 0.1, 0.25, Color(1.0, 0.84, 0.10))
			var bar := CapsuleMesh.new()
			bar.radius = 0.013
			bar.height = 0.18
			var bridge := CapsuleMesh.new()
			bridge.radius = 0.016
			bridge.height = 0.14
			_add_mesh(_glasses_root, bridge, y_mat, Vector3(0, 0.028, 0.015), Vector3(0, 0, 90))
			for side in [-1.0, 1.0]:
				var sx: float = side * 0.136
				var ry: float = -side * 14.0
				for sy in [-0.044, -0.014, 0.016, 0.046]:
					_add_mesh(_glasses_root, bar, y_mat, Vector3(sx, sy, 0.008), Vector3(0, ry, 90), Vector3(1.0, 1.0, 0.65), false)

func _build_audio_slot(
	audio_id: String,
	has_full_hat: bool,
	black_mat: Material,
	white_mat: Material,
	orange_mat: Material,
	orange_glow_mat: Material,
	gold_mat: Material,
	steel_dark_mat: Material,
	led_cyan_mat: Material
) -> void:
	if audio_id == "none":
		return
	if audio_id == "ecouteurs_sans_fil":
		var bud_sp := SphereMesh.new()
		bud_sp.radius = 0.040
		bud_sp.height = 0.072
		var stem := CapsuleMesh.new()
		stem.radius = 0.014
		stem.height = 0.105
		for side in [-1.0, 1.0]:
			var eb := Node3D.new()
			eb.position = Vector3(side * 0.398, BODY_CENTER_Y + 0.01, 0.04)
			_cosmetic_root.add_child(eb)
			_add_mesh(eb, bud_sp, white_mat, Vector3.ZERO)
			_add_mesh(eb, stem, white_mat, Vector3(side * 0.016, -0.056, 0.014), Vector3(12, 0, side * 14))
		return

	var band_mat: Material = steel_dark_mat
	var cup_mat: Material = black_mat
	var cushion_mat: Material = black_mat
	var ring_mat: Material = led_cyan_mat
	match audio_id:
		"casque_noir_orange":
			band_mat = black_mat
			cup_mat = black_mat
			cushion_mat = steel_dark_mat
			ring_mat = orange_glow_mat
		"casque_blanc_or":
			band_mat = white_mat
			cup_mat = white_mat
			cushion_mat = black_mat
			ring_mat = gold_mat
		"casque_orange_blanc":
			band_mat = orange_mat
			cup_mat = white_mat
			cushion_mat = white_mat
			ring_mat = orange_mat
		"casque_dj_neon":
			band_mat = black_mat
			cup_mat = steel_dark_mat
			cushion_mat = black_mat
			ring_mat = led_cyan_mat
		_:
			return

	var hp_root := Node3D.new()
	hp_root.position = Vector3(0, BODY_CENTER_Y + 0.014, -0.018)
	_cosmetic_root.add_child(hp_root)

	# Smooth continuous arched circum-aural headband hugging skull contour (Profile 04!)
	var arch_r: float = (_orb_rx() + 0.038) if has_full_hat else (_orb_rx() + 0.018)
	var arch_pts := PackedVector3Array()
	var arch_rads := PackedFloat32Array()
	for i in range(25):
		var t := float(i) / 24.0
		var ang := lerpf(-1.46, 1.46, t)
		arch_pts.append(Vector3(sin(ang) * arch_r, cos(ang) * (arch_r * 0.95), 0.0))
		arch_rads.append(lerpf(0.025, 0.035, sin(t * PI)))
	_add_mesh(hp_root, _build_tube_mesh(arch_pts, arch_rads, 12, false), band_mat, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.0, 1.32))

	var led_subtle_mat := _make_mat(Color(0.08, 0.88, 1.0), 0.14, 0.12, 1.15, Color(0.08, 0.88, 1.0))
	var ear_ring_mat: Material = led_subtle_mat if audio_id == "casque_dj_neon" else ring_mat
	var cup_sp := SphereMesh.new()
	cup_sp.radius = 0.128
	cup_sp.height = 0.256
	var cushion_ring := TorusMesh.new()
	cushion_ring.inner_radius = 0.092
	cushion_ring.outer_radius = 0.132
	var accent_ring := TorusMesh.new()
	accent_ring.inner_radius = 0.072
	accent_ring.outer_radius = 0.096
	for side in [-1.0, 1.0]:
		var sf: float = float(side)
		_add_mesh(hp_root, cushion_ring, cushion_mat, Vector3(sf * (_orb_rx() - 0.006), 0.01, 0), Vector3(0, 0, 90))
		_add_mesh(hp_root, cup_sp, cup_mat, Vector3(sf * (_orb_rx() + 0.026), 0.01, 0), Vector3.ZERO, Vector3(0.46, 1.0, 1.0))
		_add_mesh(hp_root, accent_ring, ear_ring_mat, Vector3(sf * (_orb_rx() + 0.068), 0.01, 0), Vector3(0, 0, 90), Vector3.ONE, false)

func _build_bandana_slot(
	bandana_id: String,
	black_mat: Material,
	white_mat: Material,
	orange_mat: Material,
	gold_mat: Material,
	silver_mat: Material
) -> void:
	if bandana_id == "none":
		return
	if bandana_id == "bandeau_ninja" or bandana_id == "bandeau_tete_orange":
		var is_ninja := (bandana_id == "bandeau_ninja")
		# Respect selected color variant (orange_mat carries the variant cloth material!)
		var cloth_mat: Material = orange_mat
		var band_root := Node3D.new()
		band_root.position = Vector3(0, BODY_CENTER_Y + 0.185, 0)
		band_root.rotation_degrees = Vector3(-12, 0, 0)
		_cosmetic_root.add_child(band_root)
		var band_ring := TorusMesh.new()
		band_ring.inner_radius = 0.285
		band_ring.outer_radius = 0.348
		band_ring.rings = 32
		band_ring.ring_segments = 14
		_add_mesh(band_root, band_ring, cloth_mat, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.42, 1.0))
		if is_ninja:
			var plate := BoxMesh.new()
			plate.size = Vector3(0.21, 0.080, 0.026)
			_add_mesh(band_root, plate, white_mat if char_id == "vert" else silver_mat, Vector3(0, 0.01, 0.336), Vector3(-6, 0, 0))
			var swirl := _build_spiral_mesh(1.8, 0.028, 0.0045)
			_add_mesh(band_root, swirl, black_mat, Vector3(0, 0.01, 0.352), Vector3(-6, 0, 0), Vector3.ONE, false)
		else:
			var stripe := SphereMesh.new()
			stripe.radius = 0.036
			stripe.height = 0.072
			for sx in [-0.14, 0.0, 0.14]:
				_add_mesh(band_root, stripe, black_mat, Vector3(sx, 0.0, 0.348 - absf(sx) * 0.22), Vector3.ZERO, Vector3(1.1, 1.2, 0.45), false)
		var knot := SphereMesh.new()
		knot.radius = 0.055
		knot.height = 0.110
		_add_mesh(band_root, knot, cloth_mat, Vector3(0, 0.0, -0.358))
		_bandana_tails_root = Node3D.new()
		_bandana_tails_root.position = Vector3(0, 0.0, -0.368)
		band_root.add_child(_bandana_tails_root)
		var tail_pts_l := PackedVector3Array([Vector3(0, 0, 0), Vector3(-0.05, -0.09, -0.05), Vector3(-0.09, -0.20, -0.08)])
		var tail_pts_r := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.05, -0.10, -0.06), Vector3(0.10, -0.23, -0.09)])
		var tail_rads := PackedFloat32Array([0.028, 0.024, 0.016])
		_add_mesh(_bandana_tails_root, _build_tube_mesh(tail_pts_l, tail_rads, 8, true), cloth_mat, Vector3.ZERO, Vector3.ZERO, Vector3(1.1, 1.0, 0.45))
		_add_mesh(_bandana_tails_root, _build_tube_mesh(tail_pts_r, tail_rads, 8, true), cloth_mat, Vector3.ZERO, Vector3.ZERO, Vector3(1.1, 1.0, 0.45))
		return

	# Neck Bandanas & Scarves
	var main_mat: Material = orange_mat
	var accent_mat: Material = gold_mat
	match bandana_id:
		"bandana_orange":
			main_mat = orange_mat; accent_mat = gold_mat
		"bandana_noir_couronne":
			main_mat = black_mat; accent_mat = gold_mat
		"bandana_blanc_motif":
			main_mat = white_mat; accent_mat = gold_mat
		"bandana_damier":
			main_mat = orange_mat; accent_mat = black_mat
		_:
			return

	var scarf_root := Node3D.new()
	scarf_root.position = Vector3(0, 0.275, 0.02)
	_cosmetic_root.add_child(scarf_root)
	var collar := TorusMesh.new()
	collar.inner_radius = 0.315
	collar.outer_radius = 0.378
	collar.rings = 30
	collar.ring_segments = 14
	_add_mesh(scarf_root, collar, main_mat, Vector3.ZERO, Vector3(14, 0, 0), Vector3(1.0, 1.15, 1.0))
	var bib := CylinderMesh.new()
	bib.top_radius = 0.165
	bib.bottom_radius = 0.018
	bib.height = 0.175
	bib.radial_segments = 16
	_add_mesh(scarf_root, bib, main_mat, Vector3(0, -0.095, 0.342), Vector3(16, 0, 0), Vector3(1.15, 1.0, 0.34))
	var knot := SphereMesh.new()
	knot.radius = 0.048
	knot.height = 0.096
	_add_mesh(scarf_root, knot, main_mat, Vector3(0, -0.01, -0.370))
	if bandana_id == "bandana_noir_couronne":
		_add_mini_crown(scarf_root, gold_mat, Vector3(0, -0.075, 0.382), Vector3(16, 0, 0), 0.86)
	elif bandana_id == "bandana_damier":
		var dot := SphereMesh.new()
		dot.radius = 0.028
		dot.height = 0.056
		for dp in [Vector3(-0.07, -0.055, 0.374), Vector3(0.07, -0.055, 0.374), Vector3(0.0, -0.105, 0.368)]:
			_add_mesh(scarf_root, dot, accent_mat, dp, Vector3.ZERO, Vector3(1.0, 1.0, 0.45), false)
	elif bandana_id == "bandana_blanc_motif":
		var trim := SphereMesh.new()
		trim.radius = 0.020
		trim.height = 0.040
		for dp in [Vector3(-0.06, -0.055, 0.374), Vector3(0.0, -0.085, 0.372), Vector3(0.06, -0.055, 0.374)]:
			_add_mesh(scarf_root, trim, accent_mat, dp, Vector3.ZERO, Vector3(1.0, 1.0, 0.45), false)

func _build_neck_slot(neck_id: String, gold_mat: Material, ruby_mat: Material, sapphire_mat: Material) -> void:
	if neck_id == "none":
		return
	if neck_id == "anneaux_or" or neck_id == "chaine_et_anneaux":
		var hoop := TorusMesh.new()
		hoop.inner_radius = 0.044
		hoop.outer_radius = 0.064
		_add_mesh(_cosmetic_root, hoop, gold_mat, Vector3(-0.405, 0.41, 0.04), Vector3(0, 90, 0))
		_add_mesh(_cosmetic_root, hoop, gold_mat, Vector3(0.405, 0.41, 0.04), Vector3(0, 90, 0))

	if neck_id == "chaine_or" or neck_id == "chaine_et_anneaux" or neck_id == "collier_etoile":
		var is_thick := (neck_id != "collier_etoile")
		# Dense, interlocking 360-degree chunky Cuban gold chain (ZERO gaps between links!)
		var link_mesh := TorusMesh.new()
		link_mesh.inner_radius = 0.011 if is_thick else 0.009
		link_mesh.outer_radius = 0.028 if is_thick else 0.023
		link_mesh.rings = 16
		link_mesh.ring_segments = 10
		var link_count := 54
		for li in range(link_count):
			var ang := float(li) * TAU / float(link_count)
			var y := BODY_CENTER_Y - 0.114 - cos(ang) * 0.128
			var dy := (y - BODY_CENTER_Y) / _orb_ry()
			var horiz_r := sqrt(maxf(0.08, 1.0 - dy * dy)) * _orb_rx() + 0.014
			var lp := Vector3(sin(ang) * horiz_r, y, cos(ang) * horiz_r)
			var yaw_d := rad_to_deg(ang)
			var twist := 18.0 if (li % 2 == 0) else 76.0
			_add_mesh(_cosmetic_root, link_mesh, gold_mat, lp, Vector3(twist, yaw_d, 16.0), Vector3(1.26, 0.96, 1.08), false)

		var pend_y := BODY_CENTER_Y - 0.252
		var pend_root := Node3D.new()
		pend_root.position = Vector3(0, pend_y, _orb_z_at(0.0, pend_y - BODY_CENTER_Y) + 0.024)
		pend_root.rotation_degrees = Vector3(34, 0, 0)
		_cosmetic_root.add_child(pend_root)
		if is_thick:
			_add_mini_crown(pend_root, gold_mat, Vector3(0, 0.0, 0.01), Vector3.ZERO, 1.08)
		else:
			var star_m := _build_star_mesh(0.068, 0.032, 0.018)
			_add_mesh(pend_root, star_m, gold_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE)

func _build_wrists_slot(
	wrists_id: String,
	black_mat: Material,
	white_mat: Material,
	orange_mat: Material,
	gold_mat: Material,
	silver_mat: Material,
	steel_dark_mat: Material,
	led_cyan_mat: Material
) -> void:
	if wrists_id == "none":
		return
	var cuff_ring := TorusMesh.new()
	cuff_ring.inner_radius = 0.056
	cuff_ring.outer_radius = 0.080
	for w_root in [_left_wrist_root, _right_wrist_root]:
		if w_root == null:
			continue
		match wrists_id:
			"bracelets_or":
				_add_mesh(w_root, cuff_ring, gold_mat, Vector3.ZERO, Vector3.ZERO, Vector3(1.04, 1.35, 1.04))
				var rim_trim := TorusMesh.new()
				rim_trim.inner_radius = 0.062
				rim_trim.outer_radius = 0.082
				_add_mesh(w_root, rim_trim, silver_mat, Vector3(0, 0.016, 0), Vector3.ZERO, Vector3(1.0, 0.42, 1.0), false)
			"bracelets_perles_orange", "bracelets_perles_blanc":
				var is_orange := (wrists_id == "bracelets_perles_orange")
				var bead := SphereMesh.new()
				bead.radius = 0.022
				bead.height = 0.044
				var mats: Array[Material] = [black_mat, white_mat, orange_mat]
				if not is_orange:
					mats = [white_mat, gold_mat, black_mat]
				for bi in range(8):
					var ba := float(bi) * TAU / 8.0
					_add_mesh(w_root, bead, mats[bi % mats.size()], Vector3(cos(ba) * 0.072, 0, sin(ba) * 0.072))
			"bracelets_led":
				_add_mesh(w_root, cuff_ring, steel_dark_mat, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.25, 1.0))
				var led_band := TorusMesh.new()
				led_band.inner_radius = 0.060
				led_band.outer_radius = 0.084
				_add_mesh(w_root, led_band, led_cyan_mat, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.55, 1.0), false)
			"bracelets_cloutes":
				_add_mesh(w_root, cuff_ring, black_mat, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.35, 1.0))
				var stud := SphereMesh.new()
				stud.radius = 0.014
				stud.height = 0.028
				for si in range(6):
					var sa := float(si) * TAU / 6.0
					_add_mesh(w_root, stud, silver_mat, Vector3(cos(sa) * 0.082, 0, sin(sa) * 0.082))

func _build_back_slot(back_id: String, black_mat: Material, white_mat: Material, orange_mat: Material, gold_mat: Material) -> void:
	if back_id == "none":
		return
	var cape_mat: Material = black_mat
	var trim_mat: Material = orange_mat
	var has_crown_emblem := false
	var is_ermine := false
	match back_id:
		"cape_noir_orange":
			cape_mat = black_mat; trim_mat = orange_mat
		"cape_blanc_orange":
			cape_mat = white_mat; trim_mat = orange_mat
		"cape_noir_couronne":
			cape_mat = black_mat; trim_mat = gold_mat; has_crown_emblem = true
		"cape_orange_noir":
			cape_mat = orange_mat; trim_mat = black_mat
		"cape_blanc_couronne":
			cape_mat = white_mat; trim_mat = gold_mat; has_crown_emblem = true
		"cape_royale":
			var crimson := Color(0.82, 0.05, 0.09)
			cape_mat = _make_accessory_mat(crimson, 0, 125.0, 0.095, 0.88, 0.0)
			trim_mat = _make_accessory_mat(Color(0.96, 0.95, 0.94), 3, 145.0, 0.12, 0.94, 0.0)
			is_ermine = true
		"cape_heroique":
			var hero_col := base_color.lightened(0.06)
			cape_mat = _make_accessory_mat(hero_col, 0, 125.0, 0.09, 0.86, 0.0)
			trim_mat = gold_mat
		_:
			return

	# Plush scalloped ermine fur collar wrap + golden royal front clasp hugging the spherical body seamlessly!
	var collar_ring := TorusMesh.new()
	collar_ring.inner_radius = 0.332
	collar_ring.outer_radius = 0.404
	collar_ring.rings = 32
	_add_mesh(_cosmetic_root, collar_ring, trim_mat, Vector3(0, BODY_CENTER_Y - 0.048, -0.02), Vector3(18, 0, 0), Vector3(1.03, 1.04, 1.03))

	if is_ermine:
		var puff_sp := SphereMesh.new()
		puff_sp.radius = 0.044
		puff_sp.height = 0.072
		puff_sp.radial_segments = 14
		for pi in range(18):
			var pa := float(pi) * TAU / 18.0
			var py := BODY_CENTER_Y - 0.048 - cos(pa) * 0.118
			var pz := cos(pa) * 0.376 - 0.02
			var px := sin(pa) * 0.380
			_add_mesh(_cosmetic_root, puff_sp, trim_mat, Vector3(px, py, pz), Vector3.ZERO, Vector3(1.15, 0.85, 0.90), false)
		var spot := SphereMesh.new()
		spot.radius = 0.012
		spot.height = 0.024
		for si in range(9):
			var sa := lerpf(-1.45, 1.45, float(si) / 8.0)
			_add_mesh(_cosmetic_root, spot, black_mat, Vector3(sin(sa) * 0.394, BODY_CENTER_Y - 0.056 - cos(sa) * 0.114, cos(sa) * 0.390 - 0.015), Vector3.ZERO, Vector3(0.75, 1.15, 0.45), false)

	var clasp := SphereMesh.new()
	clasp.radius = 0.036
	clasp.height = 0.072
	var clasp_y := BODY_CENTER_Y - 0.170
	var clasp_z := _orb_z_at(0.048, -0.170) + 0.022
	_add_mesh(_cosmetic_root, clasp, gold_mat, Vector3(-0.048, clasp_y, clasp_z), Vector3.ZERO, Vector3(1.0, 1.0, 0.55))
	_add_mesh(_cosmetic_root, clasp, gold_mat, Vector3(0.048, clasp_y, clasp_z), Vector3.ZERO, Vector3(1.0, 1.0, 0.55))
	var cord := CapsuleMesh.new()
	cord.radius = 0.014
	cord.height = 0.10
	_add_mesh(_cosmetic_root, cord, gold_mat, Vector3(0, clasp_y, clasp_z + 0.008), Vector3(0, 0, 90))

	# Smooth curved billowing draped 3D cape mesh!
	_cape_root = Node3D.new()
	_cape_root.position = Vector3(0, 0.0, 0.0)
	_cosmetic_root.add_child(_cape_root)
	_add_mesh(_cape_root, _build_draped_cape_mesh(), cape_mat, Vector3.ZERO)
	if has_crown_emblem:
		_add_mini_crown(_cape_root, gold_mat, Vector3(0, 0.30, -0.49), Vector3(14, 180, 0), 1.45)

func _build_aura_slot(aura_id: String) -> void:
	match aura_id:
		"aureole_neon":
			_halo_root = Node3D.new()
			_halo_root.position = Vector3(0, BODY_CENTER_Y + _orb_ry() + 0.24, 0)
			_cosmetic_root.add_child(_halo_root)
			var halo_mat := _make_mat(Color(0.28, 1.0, 0.42), 0.12, 0.1, 2.0, Color(0.28, 1.0, 0.42), false)
			var halo_ring := TorusMesh.new()
			halo_ring.inner_radius = 0.19
			halo_ring.outer_radius = 0.235
			_add_mesh(_halo_root, halo_ring, halo_mat, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.55, 1.0), false)

		"aura_flamme":
			_flame_aura_root = Node3D.new()
			_flame_aura_root.position = Vector3(0, 0.24, 0)
			_cosmetic_root.add_child(_flame_aura_root)
			var fl_mat := _make_mat(accent_color, 0.15, 0.0, 2.2, accent_color, false)
			fl_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			fl_mat.albedo_color.a = 0.78
			var fl_pts := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.02, 0.16, 0), Vector3(-0.02, 0.34, 0)])
			var fl_rads := PackedFloat32Array([0.056, 0.036, 0.008])
			var wisp := _build_tube_mesh(fl_pts, fl_rads, 8, true)
			for fi in range(8):
				var fa := float(fi) * TAU / 8.0
				_add_mesh(_flame_aura_root, wisp, fl_mat, Vector3(cos(fa) * 0.47, 0.0, sin(fa) * 0.47), Vector3(0, -rad_to_deg(fa), 0), Vector3.ONE, false)

		"ailes_ange", "ailes_demon":
			var is_angel := (aura_id == "ailes_ange")
			var w_mat := _make_mat(Color(0.24, 0.88, 1.0), 0.14, 0.15, 1.35, Color(0.24, 0.88, 1.0)) if is_angel else _make_mat(Color(0.84, 0.08, 0.14), 0.24, 0.2, 0.55, Color(0.95, 0.12, 0.18))
			_wings_left_root = Node3D.new()
			_wings_left_root.position = Vector3(-0.14, 0.56, -0.36)
			_cosmetic_root.add_child(_wings_left_root)
			_wings_right_root = Node3D.new()
			_wings_right_root.position = Vector3(0.14, 0.56, -0.36)
			_cosmetic_root.add_child(_wings_right_root)

			var f1 := CapsuleMesh.new()
			f1.radius = 0.048
			f1.height = 0.38
			var f2 := CapsuleMesh.new()
			f2.radius = 0.042
			f2.height = 0.31
			var f3 := CapsuleMesh.new()
			f3.radius = 0.036
			f3.height = 0.23
			for side_idx in range(2):
				var s: float = -1.0 if side_idx == 0 else 1.0
				var wr: Node3D = _wings_left_root if side_idx == 0 else _wings_right_root
				_add_mesh(wr, f1, w_mat, Vector3(s * 0.21, 0.15, -0.06), Vector3(0, s * 24, s * 60), Vector3(1.0, 1.0, 0.42))
				_add_mesh(wr, f2, w_mat, Vector3(s * 0.19, 0.03, -0.05), Vector3(0, s * 20, s * 78), Vector3(1.0, 1.0, 0.42))
				_add_mesh(wr, f3, w_mat, Vector3(s * 0.14, -0.08, -0.04), Vector3(0, s * 16, s * 98), Vector3(1.0, 1.0, 0.42))

# ==============================================================================
# EXPRESSIONS & SIGNATURE PERSONALITY POSES (MATCHING BIBLE VISUELLE!)
# ==============================================================================

func set_expression(expr: String, hold_duration: float = 2.0) -> void:
	current_expression = expr
	_expr_timer = hold_duration
	expression_changed.emit(player_id, expr)
	_apply_expression_pose()

func _apply_expression_pose() -> void:
	if _face_root == null:
		return
	_mouth_smile.visible = false
	_mouth_smirk.visible = false
	_mouth_grin.visible = false
	_mouth_open.visible = false
	_mouth_angry.visible = false
	_mouth_shock.visible = false
	_mouth_cry.visible = false
	_mouth_dizzy.visible = false
	_mouth_frown.visible = false

	_left_squint.visible = false
	_right_squint.visible = false
	_left_spiral.visible = false
	_right_spiral.visible = false
	_joy_tear_left.visible = false
	_joy_tear_right.visible = false
	if _left_lid != null:
		_left_lid.visible = false
	if _right_lid != null:
		_right_lid.visible = false

	_dizzy_stars.visible = false
	_steam_left.visible = false
	_steam_right.visible = false
	_sweat_drop.visible = false
	_sweat_drop_2.visible = false
	_rage_aura.visible = false
	_tear_left.visible = false
	_tear_right.visible = false

	var has_shades := (_glasses_root != null)
	if has_shades:
		_glasses_root.position = Vector3(0, BODY_CENTER_Y + 0.070, _orb_rz() + 0.018)
		_glasses_root.rotation_degrees = Vector3.ZERO
		_left_eye.visible = false
		_right_eye.visible = false
		# Profile 01: Keep eyebrows cleanly visible above shades so emotions always read!
		_left_brow.visible = true
		_right_brow.visible = true
	else:
		_left_eye.visible = true
		_right_eye.visible = true
		_left_brow.visible = true
		_right_brow.visible = true
		_left_eye.scale = Vector3.ONE
		_right_eye.scale = Vector3.ONE
		_left_pupil.position = Vector3(0.014, -0.004, 0.036)
		_right_pupil.position = Vector3(-0.014, -0.004, 0.036)

	# Default character-authentic eyebrow geometry & angle!
	var def_brow_l := 12.0
	var def_brow_y := 0.172 if has_shades else 0.158
	if char_id in ["rouge", "violet", "gris_anthracite", "vert_lime", "noir"]:
		def_brow_l = -28.0
		def_brow_y = 0.170 if has_shades else 0.136
	elif char_id in ["vert", "marron_chocolat"]:
		def_brow_l = -25.0
		def_brow_y = 0.170 if has_shades else 0.138
	elif char_id == "jaune":
		def_brow_l = 18.0
		def_brow_y = 0.176 if has_shades else 0.156
	var def_brow_r := -def_brow_l
	var brow_z := _orb_z_at(-0.108, def_brow_y) + 0.022
	_left_brow.position = Vector3(-0.108, def_brow_y, brow_z)
	_right_brow.position = Vector3(0.108, def_brow_y, brow_z)
	_left_brow.rotation_degrees = Vector3(0, 0, def_brow_l)
	_right_brow.rotation_degrees = Vector3(0, 0, def_brow_r)

	match current_expression:
		"idle":
			match char_id:
				"bleu":
					# Profile 01: Asymmetric cocky smirk + pixel sunglasses + visible expressive brows!
					_mouth_smirk.visible = true
					_left_brow.rotation_degrees.z = -10.0
					_right_brow.rotation_degrees.z = -18.0
				"rouge":
					# Profile 02: Fierce clenched white-teeth brawler scowl + thick heavily angled V-brows!
					_mouth_angry.visible = true
					_mouth_angry.scale = Vector3(0.92, 0.88, 1.0)
				"vert":
					# Profile 03: Sly white-toothed calculating smirk + lowered eyelids + steep V-brows!
					_mouth_grin.visible = true
					_mouth_grin.scale = Vector3(0.90, 0.72, 1.0)
					if not has_shades and _left_lid != null and _right_lid != null:
						_left_lid.visible = true
						_right_lid.visible = true
				"jaune":
					# Profile 04: Big joyful laughing open mouth with bright red tongue & white teeth!
					_mouth_open.visible = true
					_mouth_open.scale = Vector3(1.04, 1.04, 1.0)
					if not has_shades:
						_left_eye.visible = false
						_right_eye.visible = false
						_left_squint.visible = true
						_right_squint.visible = true
						_joy_tear_left.visible = true
						_joy_tear_right.visible = true
				_:
					if char_id in ["violet", "gris_anthracite"]:
						_mouth_frown.visible = true
					elif char_id in ["orange", "cyan", "magenta", "turquoise", "indigo"]:
						_mouth_open.visible = true
						_mouth_open.scale = Vector3(0.92, 0.90, 1.0)
					else:
						_mouth_smile.visible = true

		"happy":
			_mouth_open.visible = true
			_mouth_open.scale = Vector3(1.08, 1.08, 1.0)
			if not has_shades:
				_left_eye.visible = false
				_right_eye.visible = false
				_left_squint.visible = true
				_right_squint.visible = true
				_left_brow.position.y = 0.184
				_right_brow.position.y = 0.184
				_left_brow.rotation_degrees.z = 20.0
				_right_brow.rotation_degrees.z = -20.0
				if char_id == "jaune":
					_joy_tear_left.visible = true
					_joy_tear_right.visible = true
			else:
				_glasses_root.position.y = BODY_CENTER_Y + 0.095

		"smug":
			# Confident white-teeth grin (like Bleu's 3/4 view!) or sly smirk
			if char_id in ["bleu", "jaune", "orange", "cyan"]:
				_mouth_grin.visible = true
			else:
				_mouth_smile.visible = true
			if not has_shades:
				_left_eye.scale = Vector3(1.0, 0.78, 1.0)
				_right_eye.scale = Vector3(1.0, 0.88, 1.0)
				_left_brow.position.y = 0.145
				_right_brow.position.y = 0.182
				_left_brow.rotation_degrees.z = -18.0
				_right_brow.rotation_degrees.z = 20.0
			else:
				_glasses_root.rotation_degrees.z = -6.0

		"pout":
			_mouth_frown.visible = true
			if not has_shades:
				_left_eye.scale = Vector3(1.0, 0.75, 1.0)
				_right_eye.scale = Vector3(1.0, 0.75, 1.0)
				_left_brow.position.y = 0.136
				_right_brow.position.y = 0.136
				_left_brow.rotation_degrees.z = -26.0
				_right_brow.rotation_degrees.z = 26.0
			else:
				_glasses_root.rotation_degrees.x = 12.0

		"cry":
			_mouth_cry.visible = true
			_tear_left.visible = true
			_tear_right.visible = true
			if not has_shades:
				_left_eye.visible = false
				_right_eye.visible = false
				_left_squint.visible = true
				_right_squint.visible = true
				_left_brow.position.y = 0.178
				_right_brow.position.y = 0.178
				_left_brow.rotation_degrees.z = 28.0
				_right_brow.rotation_degrees.z = -28.0
			else:
				_glasses_root.position.y = BODY_CENTER_Y + 0.145
				_glasses_root.rotation_degrees.x = -18.0
				_left_squint.visible = true
				_right_squint.visible = true

		"angry":
			_mouth_angry.visible = true
			_steam_left.visible = true
			_steam_right.visible = true
			_rage_aura.visible = true
			if not has_shades:
				_left_eye.scale = Vector3(1.04, 0.90, 1.0)
				_right_eye.scale = Vector3(1.04, 0.90, 1.0)
				_left_brow.position.y = 0.134
				_right_brow.position.y = 0.134
				_left_brow.rotation_degrees.z = -30.0
				_right_brow.rotation_degrees.z = 30.0
			else:
				_glasses_root.rotation_degrees.x = 10.0
				_left_brow.visible = true
				_right_brow.visible = true
				_left_brow.position.y = 0.185
				_right_brow.position.y = 0.185
				_left_brow.rotation_degrees.z = -26.0
				_right_brow.rotation_degrees.z = 26.0

		"surprised":
			_mouth_shock.visible = true
			_sweat_drop.visible = true
			_sweat_drop_2.visible = is_panicking
			if has_shades:
				# Glasses slip down onto nose so wide shocked eyes peek above (exact Bleu Choc/Surprise!)
				_glasses_root.position = Vector3(0, BODY_CENTER_Y + 0.010, 0.410)
				_glasses_root.rotation_degrees = Vector3(14.0, 0.0, 4.0)
				_left_eye.visible = true
				_right_eye.visible = true
				_left_brow.visible = true
				_right_brow.visible = true
			_left_eye.scale = Vector3(1.18, 1.22, 1.0)
			_right_eye.scale = Vector3(1.18, 1.22, 1.0)
			_left_brow.position.y = 0.194
			_right_brow.position.y = 0.194
			_left_brow.rotation_degrees.z = 22.0
			_right_brow.rotation_degrees.z = -22.0

		"dizzy":
			_mouth_dizzy.visible = true
			_dizzy_stars.visible = true
			_left_eye.visible = false
			_right_eye.visible = false
			_left_spiral.visible = true
			_right_spiral.visible = true
			if has_shades:
				_glasses_root.position = Vector3(0, BODY_CENTER_Y + 0.008, 0.412)
				_glasses_root.rotation_degrees = Vector3(14.0, 0.0, -10.0)
			else:
				_left_brow.position.y = 0.175
				_right_brow.position.y = 0.175
				_left_brow.rotation_degrees.z = 22.0
				_right_brow.rotation_degrees.z = -22.0

	_apply_default_stance_pose()

func _apply_default_stance_pose() -> void:
	if _left_arm == null or _right_arm == null:
		return
	match char_id:
		"bleu":
			# Confident hands-on-hips (akimbo) turnaround pose!
			_left_arm.rotation_degrees = Vector3(8.0, 22.0, 6.0)
			_right_arm.rotation_degrees = Vector3(8.0, -22.0, -6.0)
		"rouge":
			# Muscular brawler fists-down stance!
			_left_arm.rotation_degrees = Vector3(-10.0, 8.0, -8.0)
			_right_arm.rotation_degrees = Vector3(-10.0, -8.0, 8.0)
		"vert":
			# Scheming low-fists stance!
			_left_arm.rotation_degrees = Vector3(-12.0, 16.0, -4.0)
			_right_arm.rotation_degrees = Vector3(-12.0, -16.0, 4.0)
		"jaune":
			# Joyful energetic bouncy arms-out stance!
			_left_arm.rotation_degrees = Vector3(-14.0, 4.0, -18.0)
			_right_arm.rotation_degrees = Vector3(-14.0, -4.0, 18.0)
		_:
			_left_arm.rotation_degrees = Vector3(-8.0, 8.0, -10.0)
			_right_arm.rotation_degrees = Vector3(-8.0, -8.0, 10.0)

func set_panic(active: bool) -> void:
	if is_panicking == active:
		return
	is_panicking = active
	if _sweat_drop_2:
		_sweat_drop_2.visible = active
	if active:
		if not _is_victory_dancing and current_expression in ["idle", "happy", "smug"]:
			set_expression("surprised", 0.0)
	else:
		if current_expression == "surprised" and _expr_timer <= 0.0:
			set_expression("idle", 0.0)

func _update_ground_shadow() -> void:
	if _shadow_disc == null or _shadow_mat == null or _visual_root == null or _body_pivot == null:
		return
	var air_h := maxf(0.0, _visual_root.position.y)
	# Subtle sole contact AO fades cleanly when jumping while real 4K PCSS shadow moves naturally across the board!
	var height_atten := 1.0 / (1.0 + air_h * 3.2)
	var body_w := clampf(_body_pivot.scale.x, 0.84, 1.24)
	_shadow_disc.scale = Vector3(body_w * lerpf(0.62, 1.0, height_atten), body_w * lerpf(0.62, 1.0, height_atten), 1.0)
	var stealth_mult := 0.20 if is_stealth else 1.0
	var alpha := clampf(0.38 * height_atten * stealth_mult, 0.0, 0.42)
	_shadow_mat.set_shader_parameter("shadow_color", Color(0.03, 0.02, 0.09, alpha))

func _get_active_mouth_node() -> Node3D:
	for m in [_mouth_open, _mouth_angry, _mouth_grin, _mouth_smirk, _mouth_smile, _mouth_frown, _mouth_shock, _mouth_cry, _mouth_dizzy]:
		if m != null and m.visible:
			return m
	return null

func start_talking(expr: String, duration: float = 2.4, look_target: Vector3 = Vector3.ZERO) -> void:
	_talk_timer = maxf(0.6, duration)
	_talk_phase = 0.0
	set_expression(expr, maxf(duration, 1.8))
	if is_spectating_arena:
		# Spectators on the bleachers ALWAYS watch the arena — NEVER turn their back to the match!
		spectate_watch_point(_spectate_arena_center)
		return
	if look_target != Vector3.ZERO and _visual_root != null and not _is_animating:
		if not _has_saved_talk_yaw:
			_saved_yaw_before_talk = _visual_root.rotation.y
			_has_saved_talk_yaw = true
		# Turn partially toward the camera so players see the expressive 3D face clearly while talking!
		var to_cam := look_target - global_position
		to_cam.y = 0.0
		if to_cam.length() > 0.1:
			var cam_yaw := atan2(to_cam.x, to_cam.z)
			var delta_y := wrapf(cam_yaw - _visual_root.rotation.y, -PI, PI)
			var target_y := _visual_root.rotation.y + clampf(delta_y, -1.25, 1.25)
			if _turn_tween != null and _turn_tween.is_valid():
				_turn_tween.kill()
			_turn_tween = create_tween()
			_turn_tween.tween_property(_visual_root, "rotation:y", target_y, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func stop_talking() -> void:
	_talk_timer = 0.0
	var am := _get_active_mouth_node()
	if am != null:
		am.scale = Vector3.ONE
	if _face_root != null:
		_face_root.position.y = BODY_CENTER_Y
	if _has_saved_talk_yaw and _visual_root != null and not _is_animating:
		_has_saved_talk_yaw = false
		if _turn_tween != null and _turn_tween.is_valid():
			_turn_tween.kill()
		_turn_tween = create_tween()
		_turn_tween.tween_property(_visual_root, "rotation:y", _saved_yaw_before_talk, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func animate_turn_ready() -> void:
	if _is_animating or _body_pivot == null:
		return
	_is_animating = true
	set_expression("smug" if char_id in ["bleu", "vert"] else "happy", 0.9)
	var tw := _start_anim_tween()
	tw.tween_property(_body_pivot, "scale", Vector3(1.13, 0.86, 1.13), 0.055).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(u: float) -> void:
		_visual_root.position.y = 0.24 * (4.0 * u * (1.0 - u))
		var lift := sin(u * PI)
		_left_arm.rotation_degrees = Vector3(-22.0 * lift, 8.0, -78.0 * lift)
		_right_arm.rotation_degrees = Vector3(-22.0 * lift, -8.0, 78.0 * lift)
		_update_ground_shadow()
	, 0.0, 1.0, 0.22)
	tw.tween_property(_body_pivot, "scale", Vector3(1.10, 0.90, 1.10), 0.045)
	tw.tween_property(_body_pivot, "scale", Vector3.ONE, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	_visual_root.position.y = 0.0
	_body_pivot.scale = Vector3.ONE
	_update_ground_shadow()
	_is_animating = false

func animate_wall_cast(wall_world: Vector3) -> void:
	if _is_animating or _body_pivot == null:
		set_expression("smug", 1.4)
		return
	_is_animating = true
	_face_toward(wall_world)
	set_expression("smug" if char_id in ["bleu", "vert"] else "angry", 1.5)
	var tw := _start_anim_tween()
	tw.set_parallel(true)
	tw.tween_property(_right_arm, "rotation_degrees", Vector3(-118, -12, 34), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_body_pivot, "scale", Vector3(0.94, 1.10, 0.94), 0.10)
	tw.tween_property(_body_pivot, "rotation_degrees:x", -10.0, 0.10)
	tw.chain().set_parallel(true)
	tw.tween_property(_right_arm, "rotation_degrees", Vector3(28, 12, -14), 0.09).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_property(_body_pivot, "scale", Vector3(1.16, 0.85, 1.16), 0.09)
	tw.tween_property(_body_pivot, "rotation_degrees:x", 12.0, 0.09)
	tw.chain().set_parallel(true)
	tw.tween_property(_body_pivot, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_body_pivot, "rotation_degrees:x", 0.0, 0.14)
	await tw.finished
	_body_pivot.scale = Vector3.ONE
	_body_pivot.rotation_degrees = Vector3.ZERO
	_is_animating = false

func _process(delta: float) -> void:
	# Smooth, natural, grounded breathing rhythm (no frantic jitter!)
	var speed_mult := 3.4 if is_active_turn else 1.95
	if char_id == "vert":
		speed_mult *= 1.15
	elif char_id == "jaune":
		speed_mult *= 1.12
	elif char_id == "rouge":
		speed_mult *= 0.92
	_bob_time += delta * speed_mult
	if is_panicking:
		_panic_time += delta * 18.0

	# Natural living automatic eye blinks every 2.4–4.6s when eyes are open!
	if _left_eye != null and _right_eye != null and _left_eye.visible:
		if _blink_elapsed >= 0.0:
			_blink_elapsed += delta
			var blink_dur := 0.115
			if _blink_elapsed >= blink_dur:
				_blink_elapsed = -1.0
				_blink_timer = randf_range(2.4, 4.6)
				_left_eye.scale.y = 1.0
				_right_eye.scale.y = 1.0
			else:
				var bu := sin((_blink_elapsed / blink_dur) * PI)
				var sy := lerpf(1.0, 0.08, bu)
				_left_eye.scale.y = sy
				_right_eye.scale.y = sy
		else:
			_blink_timer -= delta
			if _blink_timer <= 0.0:
				_blink_elapsed = 0.0

	# Live rhythmic facial talking animation (mouth chatter + brow pulse + expressive head nod!)
	if _talk_timer > 0.0:
		_talk_timer -= delta
		_talk_phase += delta * 14.5
		var syl := maxf(0.0, sin(_talk_phase) * 0.65 + sin(_talk_phase * 2.13) * 0.35)
		var am := _get_active_mouth_node()
		if am != null:
			am.scale = Vector3(1.0 + syl * 0.16, 0.84 + syl * 0.42, 1.0)
		if _face_root != null:
			_face_root.position.y = BODY_CENTER_Y + syl * 0.014
		if _body_pivot != null and not _is_animating:
			_body_pivot.scale = Vector3(1.0 + syl * 0.04, 1.0 - syl * 0.03 + 0.02, 1.0 + syl * 0.04)
		if _talk_timer <= 0.0:
			stop_talking()

	if _expr_timer > 0.0 and not _is_victory_dancing:
		_expr_timer -= delta
		if _expr_timer <= 0.0:
			var fallback := "surprised" if is_panicking else "idle"
			if current_expression != fallback:
				set_expression(fallback, 0.0)

	if _dizzy_stars and _dizzy_stars.visible:
		_dizzy_stars.rotation.y += delta * 4.8

	if _sweat_drop and _sweat_drop.visible:
		var sd := fmod(_bob_time * 1.1 + _panic_time * 0.15, 1.0)
		_sweat_drop.position = Vector3(0.37 + sd * 0.05, 0.74 - sd * 0.22, 0.22)
		_sweat_drop.scale = Vector3(0.82, 1.25, 0.82) * (0.7 + 0.5 * sin(sd * PI))
	if _sweat_drop_2 and _sweat_drop_2.visible:
		var sd2 := fmod(_bob_time * 1.1 + _panic_time * 0.15 + 0.5, 1.0)
		_sweat_drop_2.position = Vector3(-0.37 - sd2 * 0.05, 0.72 - sd2 * 0.22, 0.20)
		_sweat_drop_2.scale = Vector3(0.74, 1.12, 0.74) * (0.7 + 0.5 * sin(sd2 * PI))

	if _tear_left and _tear_left.visible and _tear_right:
		var tsc := 0.92 + 0.12 * sin(_bob_time * 3.5)
		_tear_left.scale = Vector3(1.0, tsc, 1.0)
		_tear_right.scale = Vector3(1.0, tsc, 1.0)

	if _steam_left and _steam_left.visible:
		var p := fmod(_bob_time * 1.3, 1.0)
		_steam_left.position = Vector3(-0.48 - p * 0.26, 0.64 + p * 0.20, 0.0)
		_steam_right.position = Vector3(0.48 + p * 0.26, 0.64 + p * 0.20, 0.0)
		var sc := 0.58 + sin(p * PI) * 0.78
		_steam_left.scale = Vector3.ONE * sc
		_steam_right.scale = Vector3.ONE * sc

	if _rage_aura and _rage_aura.visible:
		var pulse := 1.0 + 0.14 * sin(_bob_time * 3.0)
		_rage_aura.scale = Vector3(pulse, 0.45, pulse)

	# Secondary cosmetic physics!
	if _spring_root:
		var w_amp := 24.0 if is_panicking else (16.0 if is_active_turn else 9.0)
		_spring_root.rotation_degrees = Vector3(cos(_bob_time * 2.1) * (w_amp * 0.5), 0.0, sin(_bob_time * 2.7) * w_amp)
	if _crown_root:
		var tilt := sin(_bob_time * 0.85) * (4.5 if is_active_turn else 2.2)
		if is_panicking:
			tilt = sin(_panic_time * 1.1) * 9.0
		_crown_root.rotation_degrees = Vector3(0.0, 0.0, tilt)
	if _tuft_root and _tuft_root.visible:
		_tuft_root.rotation_degrees = Vector3(sin(_bob_time * 1.4) * 4.0, 0.0, cos(_bob_time * 1.6) * (7.0 if char_id == "jaune" else 3.5))
	if _cape_root:
		_cape_root.rotation_degrees.x = sin(_bob_time * 1.6) * (6.0 if is_active_turn else 3.0)
	if _bandana_tails_root:
		_bandana_tails_root.rotation_degrees.x = sin(_bob_time * 2.2) * 12.0
		_bandana_tails_root.rotation_degrees.y = cos(_bob_time * 1.5) * 8.0
	if _wings_left_root and _wings_right_root:
		var flap := sin(_bob_time * 2.4) * 16.0
		_wings_left_root.rotation_degrees.y = -flap
		_wings_right_root.rotation_degrees.y = flap
	if _halo_root:
		_halo_root.position.y = BODY_CENTER_Y + _orb_ry() + 0.24 + sin(_bob_time * 1.8) * 0.045
		_halo_root.rotation.y += delta * 1.4
	if _flame_aura_root:
		_flame_aura_root.rotation.y += delta * 2.8
		_flame_aura_root.position.y = 0.24 + sin(_bob_time * 2.5) * 0.04
	if _jetpack_flames_root:
		var flick := 0.85 + 0.35 * absf(sin(_bob_time * 8.5))
		_jetpack_flames_root.scale = Vector3(1.0, flick, 1.0)
	if _back_banner_root:
		_back_banner_root.rotation_degrees.x = sin(_bob_time * 1.9) * 5.0
		_back_banner_root.rotation_degrees.z = cos(_bob_time * 1.4) * 3.5
	if _feet_fx_root and _feet_fx_root.get_child_count() > 0:
		_feet_fx_root.rotation.y += delta * 3.4

	# Grounded, physical weight-bearing idle / active / panic animation (FEET STAY PLANTED ON y = 0!)
	if _body_pivot and not _is_animating:
		var breath := sin(_bob_time)
		var blend := clampf(delta * 14.0, 0.0, 1.0)

		if is_panicking and not _is_victory_dancing:
			_visual_root.position = _visual_root.position.lerp(Vector3(sin(_panic_time * 1.3) * 0.028, 0.0, cos(_panic_time * 1.7) * 0.018), blend)
			_body_pivot.position.y = lerpf(_body_pivot.position.y, -0.012 + absf(sin(_panic_time * 0.6)) * 0.022, blend)
			_body_pivot.scale = _body_pivot.scale.lerp(Vector3(0.97 + sin(_panic_time) * 0.04, 1.03 - sin(_panic_time) * 0.04, 0.97 + sin(_panic_time) * 0.04), blend)
			_body_pivot.rotation_degrees = _body_pivot.rotation_degrees.lerp(Vector3(2.0, 0.0, sin(_panic_time * 0.9) * 6.5), blend)
			_left_arm.rotation_degrees = _left_arm.rotation_degrees.lerp(Vector3(-35, 0, -98 + sin(_panic_time * 0.8) * 20.0), blend)
			_right_arm.rotation_degrees = _right_arm.rotation_degrees.lerp(Vector3(-35, 0, 98 - sin(_panic_time * 0.8) * 20.0), blend)
			_left_foot.rotation_degrees = _left_foot.rotation_degrees.lerp(Vector3.ZERO, blend)
			_right_foot.rotation_degrees = _right_foot.rotation_degrees.lerp(Vector3.ZERO, blend)
		elif current_expression == "pout":
			_visual_root.position = _visual_root.position.lerp(Vector3.ZERO, blend)
			_body_pivot.position.y = lerpf(_body_pivot.position.y, -0.018, blend)
			_body_pivot.scale = _body_pivot.scale.lerp(Vector3(1.05, 0.93 + breath * 0.014, 1.05), blend)
			_body_pivot.rotation_degrees = _body_pivot.rotation_degrees.lerp(Vector3(9.0, -14.0, -4.5), blend)
			_left_arm.rotation_degrees = _left_arm.rotation_degrees.lerp(Vector3(-42, 32, 16), blend)
			_right_arm.rotation_degrees = _right_arm.rotation_degrees.lerp(Vector3(-42, -32, -16), blend)
			_left_foot.rotation_degrees = _left_foot.rotation_degrees.lerp(Vector3.ZERO, blend)
			_right_foot.rotation_degrees = _right_foot.rotation_degrees.lerp(Vector3.ZERO, blend)
		elif current_expression == "cry":
			var sob := absf(sin(_bob_time * 2.2))
			_visual_root.position = _visual_root.position.lerp(Vector3(sin(_bob_time * 4.5) * 0.008, 0.0, 0.0), blend)
			_body_pivot.position.y = lerpf(_body_pivot.position.y, -0.016 + sob * 0.020, blend)
			_body_pivot.scale = _body_pivot.scale.lerp(Vector3(1.03 - sob * 0.03, 0.94 + sob * 0.05, 1.03 - sob * 0.03), blend)
			_body_pivot.rotation_degrees = _body_pivot.rotation_degrees.lerp(Vector3(9.0, 0.0, sin(_bob_time * 2.2) * 4.0), blend)
			_left_arm.rotation_degrees = _left_arm.rotation_degrees.lerp(Vector3(-64, 24, -26 + sob * 10.0), blend)
			_right_arm.rotation_degrees = _right_arm.rotation_degrees.lerp(Vector3(-64, -24, 26 - sob * 10.0), blend)
			_left_foot.rotation_degrees = _left_foot.rotation_degrees.lerp(Vector3.ZERO, blend)
			_right_foot.rotation_degrees = _right_foot.rotation_degrees.lerp(Vector3.ZERO, blend)
		elif _is_victory_dancing:
			# Continuous energetic podium victory dance tailored to each mascot's personality!
			var groove := _bob_time * 1.45
			var bounce := absf(sin(groove))
			_visual_root.position = _visual_root.position.lerp(Vector3(0.0, bounce * 0.14, 0.0), blend)
			_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.0, blend)
			_body_pivot.scale = _body_pivot.scale.lerp(Vector3(1.0 + (1.0 - bounce) * 0.07, 0.94 + bounce * 0.10, 1.0 + (1.0 - bounce) * 0.07), blend)
			if char_id in ["vert", "noir"]:
				_body_pivot.rotation_degrees = _body_pivot.rotation_degrees.lerp(Vector3(sin(groove * 0.5) * 6.0, sin(groove) * 18.0, cos(groove) * 8.0), blend)
				_left_arm.rotation_degrees = _left_arm.rotation_degrees.lerp(Vector3(-34, 18, -112 + sin(groove * 2.0) * 18.0), blend)
				_right_arm.rotation_degrees = _right_arm.rotation_degrees.lerp(Vector3(-34, -18, 112 - sin(groove * 2.0) * 18.0), blend)
			elif char_id in ["rouge", "orange", "vert_lime"]:
				_body_pivot.rotation_degrees = _body_pivot.rotation_degrees.lerp(Vector3(-6.0 + bounce * 8.0, 0.0, sin(groove * 0.7) * 7.0), blend)
				_left_arm.rotation_degrees = _left_arm.rotation_degrees.lerp(Vector3(-42, 0, -124 + bounce * 18.0), blend)
				_right_arm.rotation_degrees = _right_arm.rotation_degrees.lerp(Vector3(-42, 0, 124 - bounce * 18.0), blend)
			else:
				_body_pivot.rotation_degrees = _body_pivot.rotation_degrees.lerp(Vector3(0.0, sin(groove * 0.6) * 14.0, sin(groove) * 11.0), blend)
				_left_arm.rotation_degrees = _left_arm.rotation_degrees.lerp(Vector3(-24, 0, -116 + sin(groove * 2.0) * 22.0), blend)
				_right_arm.rotation_degrees = _right_arm.rotation_degrees.lerp(Vector3(-24, 0, 116 + sin(groove * 2.0) * 22.0), blend)
			_left_foot.rotation_degrees = _left_foot.rotation_degrees.lerp(Vector3(sin(groove) * 14.0, 0.0, 0.0), blend)
			_right_foot.rotation_degrees = _right_foot.rotation_degrees.lerp(Vector3(-sin(groove) * 14.0, 0.0, 0.0), blend)
		else:
			# Feet remain 100% anchored on the floor (y = 0.0); weight shifts organically through _body_pivot!
			_visual_root.position = _visual_root.position.lerp(Vector3.ZERO, blend)
			_left_foot.rotation_degrees = _left_foot.rotation_degrees.lerp(Vector3.ZERO, blend)
			_right_foot.rotation_degrees = _right_foot.rotation_degrees.lerp(Vector3.ZERO, blend)

			var target_scale := Vector3.ONE
			var target_rot := Vector3.ZERO
			var target_by := 0.0
			match char_id:
				"bleu", "noir", "blanc", "cyan":
					var sy := 1.0 + breath * (0.034 if is_active_turn else 0.018)
					var sxz := 1.0 - breath * (0.022 if is_active_turn else 0.012)
					target_scale = Vector3(sxz, sy, sxz)
					target_by = breath * (0.012 if is_active_turn else 0.006)
					target_rot = Vector3(sin(_bob_time) * (3.8 if is_active_turn else 1.8), sin(_bob_time * 0.5) * 4.0, sin(_bob_time * 0.5) * 2.2)
				"rouge", "orange", "vert_lime":
					var sy := 1.0 + cos(_bob_time) * (0.042 if is_active_turn else 0.022)
					var sxz := 1.0 - cos(_bob_time) * (0.028 if is_active_turn else 0.015)
					target_scale = Vector3(sxz, sy, sxz)
					target_by = cos(_bob_time) * (0.014 if is_active_turn else 0.007)
					target_rot = Vector3(-2.5 + sin(_bob_time) * 2.0, 0.0, sin(_bob_time * 0.5) * (4.0 if is_active_turn else 2.0))
				"vert", "violet", "gris_anthracite", "marron_chocolat":
					var twitch := sin(_bob_time * 1.1)
					var sy := 1.0 + twitch * (0.034 if is_active_turn else 0.018)
					var sxz := 1.0 - twitch * (0.022 if is_active_turn else 0.012)
					target_scale = Vector3(sxz, sy, sxz)
					target_by = twitch * (0.010 if is_active_turn else 0.005)
					target_rot = Vector3(3.5, sin(_bob_time * 0.65) * 6.0, sin(_bob_time * 0.9) * 2.5)
				_:
					var sy := 1.0 + breath * (0.052 if is_active_turn else 0.026)
					var sxz := 1.0 - breath * (0.034 if is_active_turn else 0.017)
					target_scale = Vector3(sxz, sy, sxz)
					target_by = breath * (0.016 if is_active_turn else 0.008)
					target_rot = Vector3(0.0, 0.0, sin(_bob_time * 0.85) * (5.5 if is_active_turn else 2.8))

			_body_pivot.scale = _body_pivot.scale.lerp(target_scale, blend)
			_body_pivot.position.y = lerpf(_body_pivot.position.y, target_by, blend)
			_body_pivot.rotation_degrees = _body_pivot.rotation_degrees.lerp(target_rot, blend)

			var arm_l_target := Vector3.ZERO
			var arm_r_target := Vector3.ZERO
			if current_expression == "happy" or _is_victory_dancing:
				arm_l_target = Vector3(-24, 0, -108 + sin(_bob_time * 2.2) * 14.0)
				arm_r_target = Vector3(-24, 0, 108 - sin(_bob_time * 2.2) * 14.0)
			elif current_expression == "angry":
				arm_l_target = Vector3(-40, 0, -30 + sin(_bob_time * 3.5) * 12.0)
				arm_r_target = Vector3(-40, 0, 30 - sin(_bob_time * 3.5) * 12.0)
			elif current_expression == "surprised":
				arm_l_target = Vector3(-28, 0, -88)
				arm_r_target = Vector3(-28, 0, 88)
			elif current_expression == "dizzy":
				arm_l_target = Vector3(14, 0, -18 + sin(_bob_time * 1.8) * 14.0)
				arm_r_target = Vector3(-14, 0, 18 + cos(_bob_time * 1.8) * 14.0)
			else:
				var sway := sin(_bob_time) * (8.5 if is_active_turn else 4.0)
				if char_id == "bleu":
					arm_l_target = Vector3(8.0 + sway * 0.35, 22.0, 6.0 - sway * 0.25)
					arm_r_target = Vector3(8.0 - sway * 0.35, -22.0, -6.0 + sway * 0.25)
				elif char_id in ["rouge", "orange", "vert_lime"]:
					arm_l_target = Vector3(-10.0 + sway * 0.45, 8.0, -8.0)
					arm_r_target = Vector3(-10.0 - sway * 0.45, -8.0, 8.0)
				elif char_id in ["vert", "marron_chocolat"]:
					arm_l_target = Vector3(-12.0 + sway * 0.5, 16.0, -4.0)
					arm_r_target = Vector3(-12.0 - sway * 0.5, -16.0, 4.0)
				elif char_id in ["jaune", "magenta", "turquoise"]:
					arm_l_target = Vector3(-14.0 + sway, 4.0, -18.0 + sin(_bob_time * 1.2) * 9.0)
					arm_r_target = Vector3(-14.0 - sway, -4.0, 18.0 - sin(_bob_time * 1.2) * 9.0)
				elif char_id in ["violet", "gris_anthracite", "noir"]:
					arm_l_target = Vector3(-34, 26, 12)
					arm_r_target = Vector3(-34, -26, -12)
				else:
					arm_l_target = Vector3(-10.0 + sway * 0.45, 10.0, -10.0)
					arm_r_target = Vector3(-10.0 - sway * 0.45, -10.0, 10.0)

			_left_arm.rotation_degrees = _left_arm.rotation_degrees.lerp(arm_l_target, blend)
			_right_arm.rotation_degrees = _right_arm.rotation_degrees.lerp(arm_r_target, blend)

	_update_ground_shadow()

	# Turn ring glow (ONLY visible on the active player's turn and NEVER when hidden from viewer!)
	if _ring_mesh != null:
		var show_ring := _ring_allowed and is_active_turn and not is_hidden_from_viewer
		_ring_mesh.visible = show_ring
		if show_ring and _ring_mat != null:
			var pulse := 1.25 + 0.50 * sin(_bob_time * 1.5)
			_ring_mat.emission_energy_multiplier = pulse
			_ring_mesh.scale = Vector3(1.14, 0.28, 1.14)

func set_active_turn(active: bool) -> void:
	is_active_turn = active
	if _ring_mesh != null:
		_ring_mesh.visible = (_ring_allowed and is_active_turn and not is_hidden_from_viewer)

func set_stealth(stealth: bool) -> void:
	set_stealth_visibility(stealth, true)

func set_stealth_visibility(stealth: bool, visible_to_viewer: bool) -> void:
	is_stealth = stealth
	is_hidden_from_viewer = stealth and not visible_to_viewer
	visible = not is_hidden_from_viewer
	if _ring_mesh != null:
		_ring_mesh.visible = (_ring_allowed and is_active_turn and not is_hidden_from_viewer)
	if _shadow_disc != null:
		_shadow_disc.visible = not is_hidden_from_viewer
	# When stealthed AND viewed by the stealth owner themselves, render mystical translucent phantom look!
	var ghost_mode := stealth and visible_to_viewer
	for m in _all_mats:
		if ghost_mode:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color.a = 0.42
		else:
			m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			m.albedo_color.a = 1.0
	for entry in _stealth_entries:
		var mi: MeshInstance3D = entry["mesh"]
		if is_instance_valid(mi):
			mi.material_override = _stealth_mat if ghost_mode else entry["mat"]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if stealth else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_update_ground_shadow()

func _start_anim_tween() -> Tween:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = create_tween()
	return _active_tween

func set_initial_facing(target_world: Vector3) -> void:
	if _turn_tween != null and _turn_tween.is_valid():
		_turn_tween.kill()
	_has_saved_talk_yaw = false
	var dir := target_world - position
	dir.y = 0.0
	if dir.length() > 0.05 and _visual_root != null:
		_facing_yaw = atan2(dir.x, dir.z)
		_visual_root.rotation.y = _facing_yaw

func enter_spectator_bleachers(arena_center: Vector3) -> void:
	is_spectating_arena = true
	_spectate_arena_center = arena_center
	set_initial_facing(arena_center)

func spectate_watch_point(world_pos: Vector3) -> void:
	if not is_spectating_arena or _visual_root == null or _is_animating:
		return
	var to_center := _spectate_arena_center - position
	to_center.y = 0.0
	if to_center.length() < 0.05:
		return
	var base_yaw := atan2(to_center.x, to_center.z)
	var to_focus := world_pos - position
	to_focus.y = 0.0
	var desired_yaw := base_yaw
	if to_focus.length() > 0.15:
		var focus_yaw := atan2(to_focus.x, to_focus.z)
		var delta := clampf(wrapf(focus_yaw - base_yaw, -PI, PI), -0.68, 0.68)
		desired_yaw = base_yaw + delta
	_facing_yaw = _visual_root.rotation.y + wrapf(desired_yaw - _visual_root.rotation.y, -PI, PI)
	if _turn_tween != null and _turn_tween.is_valid():
		_turn_tween.kill()
	_turn_tween = create_tween()
	_turn_tween.tween_property(_visual_root, "rotation:y", _facing_yaw, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _face_toward(target_world: Vector3) -> void:
	var dir := target_world - position
	dir.y = 0.0
	if dir.length() > 0.05 and _visual_root != null:
		var target_yaw := atan2(dir.x, dir.z)
		# Shortest angular path so turning across ±PI never spins 340 degrees backwards!
		_facing_yaw = _visual_root.rotation.y + wrapf(target_yaw - _visual_root.rotation.y, -PI, PI)
		if _turn_tween != null and _turn_tween.is_valid():
			_turn_tween.kill()
		_turn_tween = create_tween()
		_turn_tween.tween_property(_visual_root, "rotation:y", _facing_yaw, 0.09).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func animate_hop_to(target_world: Vector3, base_duration: float = 0.24) -> void:
	_is_animating = true
	_face_toward(target_world)
	set_expression("happy", 0.55)

	var start_pos := position
	var horiz_dist := Vector2(target_world.x - start_pos.x, target_world.z - start_pos.z).length()
	var is_vault := (horiz_dist > 1.65) # 2-tile jump over rival vs normal 1-tile step
	var tempo := clampf(anim_tempo, 0.88, 1.22)
	var air_dur := clampf((0.29 if is_vault else base_duration) / tempo, 0.17, 0.34)
	var hop_h := 0.72 if is_vault else 0.35
	if char_id == "rouge":
		hop_h *= 0.90
	elif char_id == "jaune":
		hop_h *= 1.08

	var tw := _start_anim_tween()

	# 1. Grounded anticipation squat (feet stay locked on y = 0!)
	_visual_root.position.y = 0.0
	tw.tween_property(_body_pivot, "scale", Vector3(1.15, 0.83, 1.15), 0.048).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_body_pivot, "position:y", -0.022, 0.048)
	tw.parallel().tween_property(_body_pivot, "rotation_degrees:x", 8.0, 0.048)
	tw.parallel().tween_property(_left_arm, "rotation_degrees", Vector3(22.0, 12.0, -24.0), 0.048)
	tw.parallel().tween_property(_right_arm, "rotation_degrees", Vector3(22.0, -12.0, 24.0), 0.048)

	# 2. True Newtonian parabolic gravity arc: y(u) = 4 * H * u * (1 - u)
	tw.tween_method(func(u: float) -> void:
		var horiz_u := lerpf(u, smoothstep(0.0, 1.0, u), 0.35)
		position = start_pos.lerp(target_world, horiz_u)
		var parabola := 4.0 * u * (1.0 - u)
		_visual_root.position.y = hop_h * parabola

		# Vertical velocity proxy vy in [-1..+1]: +1 at takeoff, 0 at apex, -1 at touchdown
		var vy := 1.0 - 2.0 * u
		var stretch := absf(vy) * 0.11
		_body_pivot.scale = Vector3(1.0 - stretch * 0.65, 1.0 + stretch, 1.0 - stretch * 0.65)
		_body_pivot.position.y = 0.0
		_body_pivot.rotation_degrees.x = vy * 11.0

		# Athletic leg push-off -> mid-air stride -> landing reach
		var stride := sin(u * PI)
		_left_foot.rotation_degrees.x = lerpf(24.0, -18.0, u) * stride
		_right_foot.rotation_degrees.x = lerpf(16.0, -24.0, u) * stride
		_left_arm.rotation_degrees = Vector3(-28.0 * stride, 8.0, -18.0 - 54.0 * stride)
		_right_arm.rotation_degrees = Vector3(-28.0 * stride, -8.0, 18.0 + 54.0 * stride)
		_update_ground_shadow()
	, 0.0, 1.0, air_dur)

	# 3. Weighty grounded touchdown compression & crisp elastic settle (zero cutoff or snap!)
	tw.tween_callback(func() -> void:
		position = target_world
		_visual_root.position = Vector3.ZERO
		_left_foot.rotation_degrees = Vector3.ZERO
		_right_foot.rotation_degrees = Vector3.ZERO
	)
	tw.tween_property(_body_pivot, "scale", Vector3(1.16, 0.82, 1.16), 0.042).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_body_pivot, "position:y", -0.024, 0.042)
	tw.parallel().tween_property(_body_pivot, "rotation_degrees:x", 5.0, 0.042)

	tw.tween_property(_body_pivot, "scale", Vector3.ONE, 0.095).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_body_pivot, "position:y", 0.0, 0.095).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_body_pivot, "rotation_degrees", Vector3.ZERO, 0.095).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	await tw.finished
	position = target_world
	_visual_root.position = Vector3.ZERO
	_body_pivot.position = Vector3.ZERO
	_body_pivot.scale = Vector3.ONE
	_body_pivot.rotation_degrees = Vector3.ZERO
	_left_foot.rotation_degrees = Vector3.ZERO
	_right_foot.rotation_degrees = Vector3.ZERO
	_update_ground_shadow()
	_is_animating = false

func animate_taunt(target_world: Vector3 = Vector3.ZERO) -> void:
	if _is_animating:
		set_expression("smug", 2.2)
		return
	_is_animating = true
	if target_world != Vector3.ZERO:
		_face_toward(target_world)
	set_expression("smug" if char_id in ["bleu", "vert"] else "happy", 2.2)

	var tw := _start_anim_tween()
	match char_id:
		"bleu":
			tw.tween_property(_right_arm, "rotation_degrees", Vector3(-75, 0, 22), 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_body_pivot, "rotation_degrees:z", -10.0, 0.11)
			tw.parallel().tween_property(_body_pivot, "scale", Vector3(0.95, 1.07, 0.95), 0.11)
			tw.tween_interval(0.14)
			tw.tween_property(_body_pivot, "rotation_degrees:z", 0.0, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_body_pivot, "scale", Vector3.ONE, 0.14)
		"rouge":
			for _i in range(2):
				tw.tween_property(_body_pivot, "scale", Vector3(1.14, 0.87, 1.14), 0.09).set_trans(Tween.TRANS_SINE)
				tw.tween_property(_body_pivot, "scale", Vector3(0.95, 1.08, 0.95), 0.09).set_trans(Tween.TRANS_SINE)
			tw.tween_property(_body_pivot, "scale", Vector3.ONE, 0.10)
		"vert":
			for _i in range(3):
				tw.tween_property(_body_pivot, "rotation_degrees:z", 13.0, 0.07).set_trans(Tween.TRANS_SINE)
				tw.tween_property(_body_pivot, "rotation_degrees:z", -13.0, 0.07).set_trans(Tween.TRANS_SINE)
			tw.tween_property(_body_pivot, "rotation_degrees:z", 0.0, 0.08)
		_:
			tw.tween_method(func(u: float) -> void:
				_visual_root.position.y = 0.34 * (4.0 * u * (1.0 - u))
				_update_ground_shadow()
			, 0.0, 1.0, 0.28)
			tw.tween_property(_body_pivot, "scale", Vector3(1.14, 0.85, 1.14), 0.05)
			tw.tween_property(_body_pivot, "scale", Vector3.ONE, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	await tw.finished
	_visual_root.position = Vector3.ZERO
	_body_pivot.scale = Vector3.ONE
	_body_pivot.rotation_degrees = Vector3.ZERO
	_update_ground_shadow()
	_is_animating = false

func animate_turret_hit(target_world: Vector3) -> void:
	_is_animating = true
	set_expression("surprised", 0.5)
	var start_pos := position
	var start_yaw := _visual_root.rotation.y
	var tw := _start_anim_tween()
	tw.tween_method(func(u: float) -> void:
		position = start_pos.lerp(target_world, smoothstep(0.0, 1.0, u))
		_visual_root.position.y = 0.62 * (4.0 * u * (1.0 - u))
		_visual_root.rotation.y = start_yaw + u * TAU
		_body_pivot.rotation_degrees.x = sin(u * PI) * -28.0
		_update_ground_shadow()
	, 0.0, 1.0, 0.36)
	tw.tween_property(_body_pivot, "scale", Vector3(1.28, 0.70, 1.28), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_body_pivot, "rotation_degrees:x", 0.0, 0.08)
	tw.tween_property(_body_pivot, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	position = target_world
	_visual_root.position = Vector3.ZERO
	_body_pivot.scale = Vector3.ONE
	_body_pivot.rotation_degrees = Vector3.ZERO
	_update_ground_shadow()
	set_expression("dizzy", 3.2)
	_is_animating = false

func animate_hammer_smash(wall_world: Vector3) -> void:
	_is_animating = true
	_face_toward(wall_world)
	set_expression("angry", 2.0)
	_hammer_prop.visible = true

	var wind := create_tween()
	wind.set_parallel(true)
	wind.tween_property(_right_arm, "rotation_degrees", Vector3(-135, 0, 25), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	wind.tween_property(_body_pivot, "rotation_degrees:x", -16.0, 0.22)
	wind.tween_property(_body_pivot, "scale", Vector3(0.92, 1.15, 0.92), 0.22)
	await wind.finished

	var smash := create_tween()
	smash.set_parallel(true)
	smash.tween_property(_right_arm, "rotation_degrees", Vector3(58, 0, 10), 0.11).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	smash.tween_property(_body_pivot, "rotation_degrees:x", 22.0, 0.11)
	smash.tween_property(_body_pivot, "scale", Vector3(1.28, 0.74, 1.28), 0.11)
	await smash.finished

	var rec := create_tween()
	rec.set_parallel(true)
	rec.tween_property(_body_pivot, "rotation_degrees:x", 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rec.tween_property(_body_pivot, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await rec.finished

	_hammer_prop.visible = false
	set_expression("smug", 1.8)
	_is_animating = false

func animate_celebrate() -> void:
	_is_animating = true
	set_expression("happy", 2.2)
	var start_yaw := _visual_root.rotation.y
	var tw := _start_anim_tween()
	tw.tween_property(_body_pivot, "scale", Vector3(1.15, 0.83, 1.15), 0.05)
	tw.tween_method(func(u: float) -> void:
		_visual_root.position.y = 0.52 * (4.0 * u * (1.0 - u))
		_visual_root.rotation.y = start_yaw + smoothstep(0.0, 1.0, u) * TAU
		_left_arm.rotation_degrees = Vector3(-20, 0, -125)
		_right_arm.rotation_degrees = Vector3(-20, 0, 125)
		_update_ground_shadow()
	, 0.0, 1.0, 0.36)
	tw.tween_property(_body_pivot, "scale", Vector3(1.16, 0.83, 1.16), 0.05)
	tw.tween_property(_body_pivot, "scale", Vector3.ONE, 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	_visual_root.position = Vector3.ZERO
	_update_ground_shadow()
	_is_animating = false

func animate_angry_steam() -> void:
	if _is_animating:
		set_expression("angry", 2.4)
		return
	_is_animating = true
	set_expression("angry", 2.6)
	var tw := _start_anim_tween()
	for _i in range(2):
		tw.tween_property(_body_pivot, "scale", Vector3(1.18, 0.84, 1.18), 0.09).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(_body_pivot, "rotation_degrees:z", 10.0, 0.09)
		tw.tween_property(_body_pivot, "scale", Vector3(0.95, 1.08, 0.95), 0.09).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(_body_pivot, "rotation_degrees:z", -10.0, 0.09)
	tw.tween_property(_body_pivot, "scale", Vector3.ONE, 0.10)
	tw.parallel().tween_property(_body_pivot, "rotation_degrees:z", 0.0, 0.10)
	await tw.finished
	_is_animating = false

func animate_slip_to(target_world: Vector3) -> void:
	_is_animating = true
	set_expression("surprised", 0.5)
	var start_pos := position
	var start_yaw := _visual_root.rotation.y
	var tw := _start_anim_tween()
	tw.tween_method(func(u: float) -> void:
		# Fast frictionless ice/banana slide along the floor with tilted wobble!
		var slide_u := 1.0 - pow(1.0 - u, 2.2)
		position = start_pos.lerp(target_world, slide_u)
		_visual_root.position.y = 0.18 * sin(u * PI)
		_visual_root.rotation.y = start_yaw + u * TAU * 1.5
		_body_pivot.rotation_degrees.z = sin(u * PI) * 24.0
		_update_ground_shadow()
	, 0.0, 1.0, 0.44)
	tw.tween_property(_body_pivot, "scale", Vector3(1.26, 0.72, 1.26), 0.07)
	tw.parallel().tween_property(_body_pivot, "rotation_degrees:z", 0.0, 0.12)
	tw.tween_property(_body_pivot, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	position = target_world
	_visual_root.position = Vector3.ZERO
	_body_pivot.scale = Vector3.ONE
	_body_pivot.rotation_degrees = Vector3.ZERO
	_update_ground_shadow()
	set_expression("dizzy", 3.2)
	_is_animating = false

func animate_warp_to(target_world: Vector3) -> void:
	_is_animating = true
	set_expression("surprised", 1.2)
	var tw := _start_anim_tween()
	tw.set_parallel(true)
	tw.tween_property(_visual_root, "scale", Vector3(0.05, 0.05, 0.05), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(_visual_root, "rotation_degrees:y", _visual_root.rotation_degrees.y + 360.0, 0.24)
	await tw.finished
	position = target_world
	var tw2 := _start_anim_tween()
	tw2.tween_property(_visual_root, "scale", Vector3.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw2.finished
	_update_ground_shadow()
	set_expression("dizzy", 2.6)
	_is_animating = false

func animate_pout() -> void:
	if _is_animating:
		set_expression("pout", 2.8)
		return
	_is_animating = true
	set_expression("pout", 2.8)
	var tw := _start_anim_tween()
	tw.set_parallel(true)
	tw.tween_property(_body_pivot, "scale", Vector3(1.10, 0.88, 1.10), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_body_pivot, "rotation_degrees", Vector3(10.0, -20.0, -6.0), 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_left_arm, "rotation_degrees", Vector3(-42, 34, 18), 0.18)
	tw.tween_property(_right_arm, "rotation_degrees", Vector3(-42, -34, -18), 0.18)
	tw.chain().tween_interval(0.32)
	tw.tween_property(_body_pivot, "scale", Vector3(1.04, 0.94, 1.04), 0.16)
	await tw.finished
	_is_animating = false

func animate_cry() -> void:
	if _is_animating:
		set_expression("cry", 2.8)
		return
	_is_animating = true
	set_expression("cry", 2.8)
	var tw := _start_anim_tween()
	for _i in range(3):
		tw.tween_property(_body_pivot, "scale", Vector3(1.08, 0.90, 1.08), 0.11).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(_body_pivot, "rotation_degrees:z", 6.0, 0.11)
		tw.tween_property(_body_pivot, "scale", Vector3(0.96, 1.05, 0.96), 0.11).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(_body_pivot, "rotation_degrees:z", -6.0, 0.11)
	tw.tween_property(_body_pivot, "scale", Vector3.ONE, 0.12)
	tw.parallel().tween_property(_body_pivot, "rotation_degrees:z", 0.0, 0.12)
	await tw.finished
	_is_animating = false

func animate_laugh() -> void:
	if _is_animating:
		set_expression("happy", 2.4)
		return
	_is_animating = true
	set_expression("happy", 2.4)
	var tw := _start_anim_tween()
	for _i in range(2):
		tw.tween_method(func(u: float) -> void:
			_visual_root.position.y = 0.20 * (4.0 * u * (1.0 - u))
			_update_ground_shadow()
		, 0.0, 1.0, 0.18)
		tw.tween_property(_body_pivot, "scale", Vector3(1.12, 0.88, 1.12), 0.05)
	tw.tween_property(_body_pivot, "scale", Vector3.ONE, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	_visual_root.position = Vector3.ZERO
	_update_ground_shadow()
	_is_animating = false

func animate_panic_burst() -> void:
	if _is_animating:
		set_expression("surprised", 2.4)
		return
	_is_animating = true
	set_expression("surprised", 2.4)
	if _sweat_drop_2:
		_sweat_drop_2.visible = true
	var tw := _start_anim_tween()
	for _i in range(4):
		tw.tween_property(_visual_root, "position:x", 0.045, 0.045)
		tw.parallel().tween_property(_body_pivot, "rotation_degrees:z", 7.5, 0.045)
		tw.tween_property(_visual_root, "position:x", -0.045, 0.045)
		tw.parallel().tween_property(_body_pivot, "rotation_degrees:z", -7.5, 0.045)
	tw.tween_property(_visual_root, "position:x", 0.0, 0.06)
	tw.parallel().tween_property(_body_pivot, "rotation_degrees:z", 0.0, 0.06)
	await tw.finished
	_is_animating = false

func play_emote_reaction(expr: String) -> void:
	if expr == "angry":
		animate_angry_steam()
	elif expr == "pout":
		animate_pout()
	elif expr == "cry":
		animate_cry()
	elif expr == "happy":
		animate_laugh()
	elif expr == "smug":
		animate_taunt()
	else:
		set_expression(expr, 2.6)

func animate_victory_dance() -> void:
	_is_victory_dancing = true
	is_panicking = false
	set_expression("happy", 99.0)
	_play_signature_victory_dance()

func _play_signature_victory_dance() -> void:
	_is_animating = true
	var start_yaw := _visual_root.rotation.y
	var tw := _start_anim_tween()
	if char_id in ["vert", "noir", "cyan"]:
		# SIGNATURE NINJA FRONT-FLIP + SHADOW LANDING POSE!
		tw.tween_property(_body_pivot, "scale", Vector3(1.18, 0.80, 1.18), 0.06)
		tw.tween_method(func(u: float) -> void:
			_visual_root.position.y = 0.74 * (4.0 * u * (1.0 - u))
			_body_pivot.rotation_degrees.x = u * 360.0
			_left_arm.rotation_degrees = Vector3(-40, 0, -130)
			_right_arm.rotation_degrees = Vector3(-40, 0, 130)
			_update_ground_shadow()
		, 0.0, 1.0, 0.44)
		tw.tween_property(_body_pivot, "scale", Vector3(1.22, 0.78, 1.22), 0.06)
		tw.tween_property(_body_pivot, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	elif char_id in ["rouge", "orange", "vert_lime"]:
		# SIGNATURE ROYAL IMPERIAL LEAP + FIST PUMP + REGAL BOW!
		tw.tween_property(_body_pivot, "scale", Vector3(1.16, 0.84, 1.16), 0.06)
		tw.tween_method(func(u: float) -> void:
			_visual_root.position.y = 0.62 * (4.0 * u * (1.0 - u))
			_left_arm.rotation_degrees = Vector3(-28, 0, -135)
			_right_arm.rotation_degrees = Vector3(-28, 0, 135)
			_update_ground_shadow()
		, 0.0, 1.0, 0.36)
		tw.tween_property(_body_pivot, "scale", Vector3(1.18, 0.82, 1.18), 0.06)
		tw.tween_property(_body_pivot, "rotation_degrees:x", 18.0, 0.14).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(_body_pivot, "scale", Vector3.ONE, 0.14)
		tw.tween_property(_body_pivot, "rotation_degrees:x", 0.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	elif char_id in ["jaune", "magenta", "turquoise", "rose_saumon"]:
		# SIGNATURE ELECTRO DOUBLE-BOUNCE + 720 DISCO SPIN!
		tw.tween_method(func(u: float) -> void:
			_visual_root.position.y = 0.50 * absf(sin(u * PI * 2.0))
			_visual_root.rotation.y = start_yaw + u * TAU * 2.0
			_body_pivot.rotation_degrees.z = sin(u * PI * 4.0) * 14.0
			_left_arm.rotation_degrees = Vector3(-20, 0, -125 + sin(u * PI * 4.0) * 24.0)
			_right_arm.rotation_degrees = Vector3(-20, 0, 125 + sin(u * PI * 4.0) * 24.0)
			_update_ground_shadow()
		, 0.0, 1.0, 0.56)
		tw.tween_property(_body_pivot, "rotation_degrees:z", 0.0, 0.10)
	else:
		# SIGNATURE BLUEMASTER STREETWEAR 360 BREAKDANCE SPIN + COOL FLEX!
		tw.tween_property(_body_pivot, "scale", Vector3(1.16, 0.83, 1.16), 0.05)
		tw.tween_method(func(u: float) -> void:
			_visual_root.position.y = 0.54 * (4.0 * u * (1.0 - u))
			_visual_root.rotation.y = start_yaw + smoothstep(0.0, 1.0, u) * TAU
			_body_pivot.rotation_degrees.z = sin(u * PI) * -14.0
			_left_arm.rotation_degrees = Vector3(-24, 0, -120)
			_right_arm.rotation_degrees = Vector3(-70, 0, 95)
			_update_ground_shadow()
		, 0.0, 1.0, 0.42)
		tw.tween_property(_body_pivot, "scale", Vector3(1.16, 0.84, 1.16), 0.05)
		tw.tween_property(_body_pivot, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(_body_pivot, "rotation_degrees:z", 0.0, 0.12)
	tw.finished.connect(func() -> void:
		if not is_instance_valid(self) or _visual_root == null or _body_pivot == null:
			return
		_visual_root.position = Vector3.ZERO
		if is_spectating_arena:
			set_initial_facing(_spectate_arena_center)
		else:
			_visual_root.rotation.y = start_yaw
		_body_pivot.scale = Vector3.ONE
		_body_pivot.rotation_degrees = Vector3.ZERO
		_update_ground_shadow()
		_is_animating = false
	)
