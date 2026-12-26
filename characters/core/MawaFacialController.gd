extends Node
class_name MawaFacialController

# ==============================================================================
# MAWA RIVALS — CANONICAL PIXAR FACIAL EXPRESSION CONTROLLER (4 OFFICIAL SHEETS)
# Drives dedicated sculpted expression geometries (Eyes, ^ ^ Laugh Arcs, > < Hurt
# Wince, Fierce Wedge / Happy Arched / Worried Brows, Smile / Determined / Big
# D-Laugh / Gritted Grimace / Battle Roar Mouths & Sweat Drops) with ZERO dark
# cast-shadow artifacts on the face!
# ==============================================================================

var _root: Node3D
var _skeleton: Skeleton3D
var _eye_l: Node3D
var _eye_r: Node3D
var _eye_laugh_l: Node3D
var _eye_laugh_r: Node3D
var _eye_hurt_l: Node3D
var _eye_hurt_r: Node3D
var _brow_l: Node3D
var _brow_r: Node3D
var _brow_laugh_l: Node3D
var _brow_laugh_r: Node3D
var _brow_hurt_l: Node3D
var _brow_hurt_r: Node3D
var _mouth_smile: Node3D
var _mouth_det: Node3D
var _mouth_laugh: Node3D
var _mouth_hurt: Node3D
var _mouth_attack: Node3D
var _sweat_drops: Node3D

var _brow_l_idx: int = -1
var _brow_r_idx: int = -1
var _current_expr: int = MawaAccessoryData.ExpressionType.IDLE
var _idle_mood: StringName = &"cool"
var _eyewear_occludes_eyes: bool = false
var _blink_timer: float = 2.8
var _blink_elapsed: float = -1.0
var _eye_l_rest_scale: Vector3 = Vector3.ONE
var _eye_r_rest_scale: Vector3 = Vector3.ONE

func setup(model_root: Node3D, skeleton: Skeleton3D = null) -> void:
	_root = model_root
	_skeleton = skeleton
	if _root == null:
		return
	if _skeleton == null:
		_skeleton = _find_skeleton(_root)

	_eye_l = _find_node("Face_Eye_L")
	_eye_r = _find_node("Face_Eye_R")
	if _eye_l != null:
		_eye_l_rest_scale = _eye_l.scale
	if _eye_r != null:
		_eye_r_rest_scale = _eye_r.scale
	_eye_laugh_l = _find_node("Face_EyeLaugh_L")
	_eye_laugh_r = _find_node("Face_EyeLaugh_R")
	_eye_hurt_l = _find_node("Face_EyeHurt_L")
	_eye_hurt_r = _find_node("Face_EyeHurt_R")
	_brow_l = _find_node("Face_Brow_L")
	_brow_r = _find_node("Face_Brow_R")
	_brow_laugh_l = _find_node("Face_BrowLaugh_L")
	_brow_laugh_r = _find_node("Face_BrowLaugh_R")
	_brow_hurt_l = _find_node("Face_BrowHurt_L")
	_brow_hurt_r = _find_node("Face_BrowHurt_R")
	_mouth_smile = _find_node("Face_Mouth_Smile")
	_mouth_det = _find_node("Face_Mouth_Determined")
	_mouth_laugh = _find_node("Face_Mouth_Laugh")
	_mouth_hurt = _find_node("Face_Mouth_Hurt")
	_mouth_attack = _find_node("Face_Mouth_Attack")
	_sweat_drops = _find_node("Face_SweatDrops")

	if _skeleton != null:
		_brow_l_idx = _skeleton.find_bone("Bone_Brow_L")
		_brow_r_idx = _skeleton.find_bone("Bone_Brow_R")

	_configure_clean_facial_materials()
	set_expression(_current_expr)

func _configure_clean_facial_materials() -> void:
	# Prevent flat facial layers from casting muddy dark double-shadows onto the vinyl skin!
	var all_face_nodes: Array[Node3D] = [
		_eye_l, _eye_r, _eye_laugh_l, _eye_laugh_r, _eye_hurt_l, _eye_hurt_r,
		_brow_l, _brow_r, _brow_laugh_l, _brow_laugh_r, _brow_hurt_l, _brow_hurt_r,
		_mouth_smile, _mouth_det, _mouth_laugh, _mouth_hurt, _mouth_attack, _sweat_drops,
	]
	for n in all_face_nodes:
		if n is GeometryInstance3D:
			(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Pixar Toy Story wet glossy clearcoat cornea on open eyes!
	for n in [_eye_l, _eye_r]:
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			for s_idx in range(mi.mesh.get_surface_count()):
				var orig := mi.mesh.surface_get_material(s_idx) as StandardMaterial3D
				if orig != null:
					var dup := orig.duplicate() as StandardMaterial3D
					dup.clearcoat_enabled = true
					dup.clearcoat = 0.88
					dup.clearcoat_roughness = 0.06
					mi.set_surface_override_material(s_idx, dup)

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var f := _find_skeleton(c)
		if f != null:
			return f
	return null

func _find_node(node_name: String) -> Node3D:
	if _root == null:
		return null
	return _root.find_child(node_name, true, false) as Node3D

func set_idle_mood(mood: StringName) -> void:
	_idle_mood = mood
	if _current_expr == MawaAccessoryData.ExpressionType.IDLE:
		set_expression(MawaAccessoryData.ExpressionType.IDLE)

func set_brow_color(col: Color) -> void:
	for n in [_brow_l, _brow_r, _brow_laugh_l, _brow_laugh_r, _brow_hurt_l, _brow_hurt_r, _eye_laugh_l, _eye_laugh_r, _eye_hurt_l, _eye_hurt_r]:
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var mat := StandardMaterial3D.new()
			mat.albedo_color = col
			mat.roughness = 0.58
			mat.metallic = 0.0
			mat.metallic_specular = 0.14
			mi.material_override = mat

func _set_vis(n: Node3D, v: bool) -> void:
	if n != null:
		n.visible = v

func set_eyewear_occludes_eyes(occluded: bool) -> void:
	_eyewear_occludes_eyes = occluded
	set_expression(_current_expr)

func set_expression(expr: int) -> void:
	_current_expr = expr

	_set_vis(_eye_l, false)
	_set_vis(_eye_r, false)
	_set_vis(_eye_laugh_l, false)
	_set_vis(_eye_laugh_r, false)
	_set_vis(_eye_hurt_l, false)
	_set_vis(_eye_hurt_r, false)
	_set_vis(_brow_l, false)
	_set_vis(_brow_r, false)
	_set_vis(_brow_laugh_l, false)
	_set_vis(_brow_laugh_r, false)
	_set_vis(_brow_hurt_l, false)
	_set_vis(_brow_hurt_r, false)
	_set_vis(_mouth_smile, false)
	_set_vis(_mouth_det, false)
	_set_vis(_mouth_laugh, false)
	_set_vis(_mouth_hurt, false)
	_set_vis(_mouth_attack, false)
	_set_vis(_sweat_drops, false)

	match expr:
		MawaAccessoryData.ExpressionType.IDLE:
			_set_vis(_eye_l, not _eyewear_occludes_eyes)
			_set_vis(_eye_r, not _eyewear_occludes_eyes)
			_set_vis(_brow_l, true)
			_set_vis(_brow_r, true)
			if _idle_mood == &"determined":
				_set_vis(_mouth_det, true)
				# Fierce focused V-brow (\ /) pressing right onto upper eyes (Rouge & Vert!)
				_pose_brows(Vector3(0.0, -0.012, 0.0), 18.0)
			else:
				_set_vis(_mouth_smile, true)
				# Confident cool V-brow perched just above sunglasses (Bleu & Jaune!)
				_pose_brows(Vector3(0.0, 0.002, 0.0), 13.0)

		MawaAccessoryData.ExpressionType.LAUGH_VICTORY:
			# Joyful closed curved happy eyes (^ ^) + big D-shaped open laugh + happy arched crescents!
			_set_vis(_eye_laugh_l, true)
			_set_vis(_eye_laugh_r, true)
			_set_vis(_mouth_laugh, true)
			if _brow_laugh_l != null and _brow_laugh_r != null:
				_set_vis(_brow_laugh_l, true)
				_set_vis(_brow_laugh_r, true)
				_pose_brows(Vector3.ZERO, 0.0)
			else:
				_set_vis(_brow_l, true)
				_set_vis(_brow_r, true)
				_pose_brows(Vector3(0.0, 0.026, 0.0), -10.0)

		MawaAccessoryData.ExpressionType.HURT_DAMAGE:
			# Pinched-shut wincing eyes (> <) + wide clenched-teeth grimace + worried curved brows (/ \) + sweat drops!
			_set_vis(_eye_hurt_l, true)
			_set_vis(_eye_hurt_r, true)
			_set_vis(_mouth_hurt, true)
			_set_vis(_sweat_drops, true)
			if _brow_hurt_l != null and _brow_hurt_r != null:
				_set_vis(_brow_hurt_l, true)
				_set_vis(_brow_hurt_r, true)
				_pose_brows(Vector3.ZERO, 0.0)
			else:
				_set_vis(_brow_l, true)
				_set_vis(_brow_r, true)
				_pose_brows(Vector3(0.0, 0.014, 0.0), -20.0)

		MawaAccessoryData.ExpressionType.ATTACK_HYPE:
			# Intense eyes + wide trapezoid battle roar mouth + deep furious V-brows (\ /)!
			_set_vis(_eye_l, not _eyewear_occludes_eyes)
			_set_vis(_eye_r, not _eyewear_occludes_eyes)
			_set_vis(_brow_l, true)
			_set_vis(_brow_r, true)
			_set_vis(_mouth_attack, true)
			_pose_brows(Vector3(0.0, -0.022, 0.0), 25.0)

func get_active_mouth_node() -> Node3D:
	for m in [_mouth_attack, _mouth_laugh, _mouth_hurt, _mouth_det, _mouth_smile]:
		if m != null and m.visible:
			return m
	return null

func _process(delta: float) -> void:
	# Natural Pixar living eye blink every 2.8–4.8s when eyes are open!
	if _eye_l == null or _eye_r == null or not _eye_l.visible:
		return
	if _blink_elapsed >= 0.0:
		_blink_elapsed += delta
		var blink_dur := 0.115
		if _blink_elapsed >= blink_dur:
			_blink_elapsed = -1.0
			_blink_timer = randf_range(2.8, 4.8)
			_eye_l.scale = _eye_l_rest_scale
			_eye_r.scale = _eye_r_rest_scale
		else:
			var bu := sin((_blink_elapsed / blink_dur) * PI)
			var sy := lerpf(1.0, 0.08, bu)
			_eye_l.scale = Vector3(_eye_l_rest_scale.x, _eye_l_rest_scale.y * sy, _eye_l_rest_scale.z)
			_eye_r.scale = Vector3(_eye_r_rest_scale.x, _eye_r_rest_scale.y * sy, _eye_r_rest_scale.z)
	else:
		_blink_timer -= delta
		if _blink_timer <= 0.0:
			_blink_elapsed = 0.0

func _pose_brows(body_pos_delta: Vector3, inner_down_deg: float) -> void:
	if _skeleton == null:
		return
	var body_idx := _skeleton.find_bone("Body")
	var body_rest_basis: Basis = _skeleton.get_bone_global_rest(body_idx).basis if body_idx >= 0 else Basis.IDENTITY
	var body_to_world_rot: Quaternion = body_rest_basis.get_rotation_quaternion()

	_apply_brow_bone(_brow_l_idx, body_pos_delta, inner_down_deg, body_to_world_rot)
	_apply_brow_bone(_brow_r_idx, body_pos_delta, -inner_down_deg, body_to_world_rot)

func _apply_brow_bone(b_idx: int, world_pos_delta: Vector3, world_z_deg: float, parent_global_rot: Quaternion) -> void:
	if b_idx < 0:
		return
	var rest: Transform3D = _skeleton.get_bone_rest(b_idx)
	var rest_q: Quaternion = rest.basis.get_rotation_quaternion()
	var world_q: Quaternion = Quaternion(Vector3.BACK, deg_to_rad(world_z_deg))
	var local_q: Quaternion = parent_global_rot.inverse() * world_q * parent_global_rot * rest_q
	var local_pos_delta: Vector3 = parent_global_rot.inverse() * world_pos_delta
	_skeleton.set_bone_pose_position(b_idx, rest.origin + local_pos_delta)
	_skeleton.set_bone_pose_rotation(b_idx, local_q.normalized())
