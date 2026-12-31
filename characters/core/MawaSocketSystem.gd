extends Node
class_name MawaSocketSystem

const SNEAKER_SHADER: Shader = preload("res://characters/shaders/mawa_sneaker.gdshader")
const LED_PULSE_SHADER: Shader = preload("res://characters/shaders/mawa_led_pulse.gdshader")
const ACCESSORY_PBR_SHADER: Shader = preload("res://shaders/accessory_pbr.gdshader")

signal accessory_changed(slot: int, item: MawaAccessoryData)

var _skeleton: Skeleton3D
var _sockets: Dictionary = {} # int(SocketSlot) -> Array[Marker3D]
var _socket_rest_transforms: Dictionary = {} # Marker3D -> Transform3D
var _equipped_data: Dictionary = {} # int(SocketSlot) -> MawaAccessoryData
var _equipped_nodes: Dictionary = {} # int(SocketSlot) -> Array[Node3D]
var _sneaker_mat: ShaderMaterial
var _spring_sim: Node
var _current_expression: int = MawaAccessoryData.ExpressionType.IDLE

func setup(skeleton: Skeleton3D) -> void:
	_skeleton = skeleton
	_sockets.clear()
	_socket_rest_transforms.clear()
	_equipped_data.clear()
	_equipped_nodes.clear()
	if _skeleton == null:
		return

	_sneaker_mat = ShaderMaterial.new()
	_sneaker_mat.shader = SNEAKER_SHADER

	# Canonical world-rest coordinates in Godot Y-up space (+Z = Front, +Y = Up, +X = Character Left)
	# Matching Blender Z-up generator coordinates via Godot(x, y, z) = Blender(x, z, -y)!
	_register_socket(MawaAccessoryData.SocketSlot.HEAD_TOP, "HeadTop", Vector3(0.0, 1.29, 0.0), Basis.IDENTITY)
	_register_socket(MawaAccessoryData.SocketSlot.FOREHEAD, "Body", Vector3(0.0, 1.200, 0.0), Basis.IDENTITY)
	_register_socket(MawaAccessoryData.SocketSlot.EARS, "Body", Vector3(0.0, 1.01, 0.0), Basis.IDENTITY)
	_register_socket(MawaAccessoryData.SocketSlot.EYES, "Bone_Glasses", Vector3(0.0, 1.022, 0.490), Basis.IDENTITY)
	_register_socket(MawaAccessoryData.SocketSlot.NECK, "Body", Vector3(0.0, 0.86, 0.0), Basis.IDENTITY)
	_register_socket(MawaAccessoryData.SocketSlot.NECK_PENDANT, "Chain_Pendant_0", Vector3(0.0, 0.738, 0.456), Basis.IDENTITY)
	_register_socket(MawaAccessoryData.SocketSlot.BACK, "Body", Vector3(0.0, 0.84, 0.0), Basis.IDENTITY)

	# Dual Symmetric WRISTS aligned strictly along Forearm_L / Forearm_R cylinder axis!
	var axis_l := (Vector3(0.69, 0.56, 0.02) - Vector3(0.57, 0.71, 0.01)).normalized()
	var axis_r := (Vector3(-0.69, 0.56, 0.02) - Vector3(-0.57, 0.71, 0.01)).normalized()
	_register_socket(MawaAccessoryData.SocketSlot.WRISTS, "Forearm_L", Vector3(0.665, 0.590, 0.018), _basis_with_y(axis_l))
	_register_socket(MawaAccessoryData.SocketSlot.WRISTS, "Forearm_R", Vector3(-0.665, 0.590, 0.018), _basis_with_y(axis_r))

	# Dual Symmetric FEET anchored strictly so sneaker soles sit at ground Y = 0.000!
	_register_socket(MawaAccessoryData.SocketSlot.FEET, "Foot_L", Vector3(0.21, 0.0, 0.0), Basis.IDENTITY)
	_register_socket(MawaAccessoryData.SocketSlot.FEET, "Foot_R", Vector3(-0.21, 0.0, 0.0), Basis.IDENTITY)

	_setup_spring_bone_simulator()

func _basis_with_y(y_dir: Vector3) -> Basis:
	var y_n := y_dir.normalized()
	var ref := Vector3.FORWARD if absf(y_n.dot(Vector3.FORWARD)) < 0.92 else Vector3.RIGHT
	var x_n := y_n.cross(ref).normalized()
	var z_n := x_n.cross(y_n).normalized()
	return Basis(x_n, y_n, z_n).orthonormalized()

func _register_socket(slot: int, bone_name: String, world_rest_pos: Vector3, world_rest_basis: Basis) -> void:
	var b_idx := _skeleton.find_bone(bone_name)
	if b_idx < 0:
		push_warning("MawaSocketSystem: Bone '%s' not found for slot %d" % [bone_name, slot])
		return
	var att := BoneAttachment3D.new()
	att.name = "Attach_%s_%d" % [bone_name, slot]
	att.bone_name = bone_name
	_skeleton.add_child(att)

	var marker := Marker3D.new()
	marker.name = "Socket_%d_%s" % [slot, bone_name]
	var bone_rest_inv := _skeleton.get_bone_global_rest(b_idx).affine_inverse()
	var exact_local := bone_rest_inv * Transform3D(world_rest_basis, world_rest_pos)
	marker.transform = exact_local
	att.add_child(marker)

	if not _sockets.has(slot):
		_sockets[slot] = []
	(_sockets[slot] as Array).append(marker)
	_socket_rest_transforms[marker] = exact_local

func _setup_spring_bone_simulator() -> void:
	# Native Godot 4.5 SpringBoneSimulator3D for secondary physics on Pendant, Ninja Tails & Royal Cape!
	if not ClassDB.class_exists(&"SpringBoneSimulator3D"):
		return
	var sim: Node = ClassDB.instantiate(&"SpringBoneSimulator3D")
	if sim == null:
		return
	sim.name = "MawaSpringBoneSimulator3D"
	_skeleton.add_child(sim)
	_spring_sim = sim

	var chains := [
		["Chain_Pendant_0", "Chain_Pendant_2", 0.55, 0.45, 0.35],
		["Headband_Tail_L_0", "Headband_Tail_L_2", 0.35, 0.38, 0.25],
		["Headband_Tail_R_0", "Headband_Tail_R_2", 0.35, 0.38, 0.25],
		["Cape_0", "Cape_3", 0.42, 0.45, 0.32],
	]
	var idx := 0
	for c in chains:
		var root_b: String = str(c[0])
		var end_b: String = str(c[1])
		if _skeleton.find_bone(root_b) < 0 or _skeleton.find_bone(end_b) < 0:
			continue
		if sim.has_method("set_setting_count"):
			sim.call("set_setting_count", idx + 1)
			sim.call("set_root_bone_name", idx, root_b)
			sim.call("set_end_bone_name", idx, end_b)
			if sim.has_method("set_stiffness"):
				sim.call("set_stiffness", idx, float(c[2]))
			if sim.has_method("set_drag"):
				sim.call("set_drag", idx, float(c[3]))
			if sim.has_method("set_gravity"):
				sim.call("set_gravity", idx, float(c[4]))
			idx += 1

func equip_accessory(item: MawaAccessoryData) -> void:
	if item == null or _skeleton == null:
		return
	var slot: int = int(item.slot)

	# 1. Anti-conflict exclusivity rule: unequip any existing item sharing an exclusive_tag!
	if not item.exclusive_tags.is_empty():
		var to_remove: Array[int] = []
		for other_slot_raw in _equipped_data:
			var other_slot: int = int(other_slot_raw)
			if other_slot == slot:
				continue
			var other_item: MawaAccessoryData = _equipped_data[other_slot]
			if other_item == null:
				continue
			for tag in item.exclusive_tags:
				if other_item.exclusive_tags.has(tag):
					to_remove.append(other_slot)
					break
		for rem_s in to_remove:
			unequip_slot(rem_s)

	# 2. Replace any item already on this slot
	unequip_slot(slot)

	var markers: Array = _sockets.get(slot, [])
	if markers.is_empty():
		return

	var spawned: Array[Node3D] = []
	for i in range(markers.size()):
		var mk: Marker3D = markers[i]
		var scene_to_use: PackedScene = item.mesh_scene
		if i == 1 and item.mesh_scene_right != null:
			scene_to_use = item.mesh_scene_right
		if scene_to_use == null:
			continue
		var inst := scene_to_use.instantiate() as Node3D
		if inst == null:
			continue
		inst.position = item.local_offset
		inst.rotation_degrees = item.local_rotation_deg
		inst.scale = item.local_scale
		mk.add_child(inst)
		spawned.append(inst)

		# Apply AAA PBR tactile shaders cleanly (Organic Velvet, Plush Ermine, Brushed Metal, Matte Polymer!)
		if slot == MawaAccessoryData.SocketSlot.FEET:
			_apply_material_recursive(inst, _sneaker_mat)
		else:
			_upgrade_accessory_materials_pbr(inst, item)
		if not item.recolorable_zones.is_empty():
			_apply_recolor_zones(inst, item.recolorable_zones)

	_equipped_data[slot] = item
	_equipped_nodes[slot] = spawned
	apply_expression_rules(_current_expression)
	accessory_changed.emit(slot, item)

func unequip_slot(slot: int) -> void:
	if _equipped_nodes.has(slot):
		for n in (_equipped_nodes[slot] as Array):
			if is_instance_valid(n):
				n.queue_free()
		_equipped_nodes.erase(slot)
	var had := _equipped_data.has(slot)
	_equipped_data.erase(slot)
	# Reset any expression offset on that socket
	for mk in (_sockets.get(slot, []) as Array):
		if _socket_rest_transforms.has(mk):
			(mk as Marker3D).transform = _socket_rest_transforms[mk]
	if had:
		accessory_changed.emit(slot, null)

func clear_all(keep_feet: bool = false) -> void:
	var keys := _equipped_data.keys()
	for k in keys:
		var s: int = int(k)
		if keep_feet and s == MawaAccessoryData.SocketSlot.FEET:
			continue
		unequip_slot(s)

func get_equipped_item(slot: int) -> MawaAccessoryData:
	return _equipped_data.get(slot, null)

func get_all_equipped() -> Dictionary:
	return _equipped_data.duplicate()

func get_equipped_nodes(slot: int) -> Array:
	return _equipped_nodes.get(slot, [])

func get_all_equipped_nodes() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for arr_raw in _equipped_nodes.values():
		var arr: Array = arr_raw
		for n in arr:
			if is_instance_valid(n) and n is Node3D:
				out.append(n as Node3D)
	return out

func tint_slot_materials(slot: int, primary_col: Color, secondary_col: Color) -> void:
	var nodes: Array = _equipped_nodes.get(slot, [])
	for n in nodes:
		if is_instance_valid(n):
			_tint_slot_node_recursive(n as Node, slot, primary_col, secondary_col)

func _tint_slot_node_recursive(node: Node, slot: int, c1: Color, c2: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s_idx in range(mi.mesh.get_surface_count()):
				var orig_mat: Material = mi.mesh.surface_get_material(s_idx)
				var mname: String = str(orig_mat.resource_name) if orig_mat != null else mi.name
				var ov_mat: Material = mi.get_surface_override_material(s_idx)
				if ov_mat is ShaderMaterial:
					var sm := ov_mat as ShaderMaterial
					if sm.shader == LED_PULSE_SHADER:
						sm.set_shader_parameter("led_color", c2)
					elif sm.shader == ACCESSORY_PBR_SHADER:
						match slot:
							MawaAccessoryData.SocketSlot.HEAD_TOP:
								if mname.contains("Gold") or mname.contains("Trim"):
									sm.set_shader_parameter("albedo_color", c1)
							MawaAccessoryData.SocketSlot.FOREHEAD:
								if mname.contains("Headband") or mname.contains("Velvet"):
									sm.set_shader_parameter("albedo_color", c1)
								elif mname.contains("Silver") or mname.contains("Gold"):
									sm.set_shader_parameter("albedo_color", c2)
							MawaAccessoryData.SocketSlot.EARS:
								if not mname.contains("LED"):
									sm.set_shader_parameter("albedo_color", c1)
							MawaAccessoryData.SocketSlot.EYES:
								if not mname.contains("Lens") and not mname.contains("PixelWhite"):
									sm.set_shader_parameter("albedo_color", c1)
							MawaAccessoryData.SocketSlot.NECK, MawaAccessoryData.SocketSlot.NECK_PENDANT, MawaAccessoryData.SocketSlot.WRISTS:
								sm.set_shader_parameter("albedo_color", c1)
							MawaAccessoryData.SocketSlot.BACK:
								if mname.contains("Velvet"):
									sm.set_shader_parameter("albedo_color", c1)
								elif mname.contains("Ermine"):
									sm.set_shader_parameter("albedo_color", c2)
								elif mname.contains("Gold") or mname.contains("Trim"):
									sm.set_shader_parameter("albedo_color", c2 if c2.get_luminance() > 0.35 else c1.lightened(0.25))
				elif orig_mat is StandardMaterial3D:
					var std_dup: StandardMaterial3D = (ov_mat if ov_mat is StandardMaterial3D else orig_mat.duplicate()) as StandardMaterial3D
					if slot == MawaAccessoryData.SocketSlot.HEAD_TOP and mname.contains("Ruby"):
						std_dup.albedo_color = c2
						std_dup.emission = c2
						mi.set_surface_override_material(s_idx, std_dup)
					elif slot == MawaAccessoryData.SocketSlot.EYES and mname.contains("PixelWhite"):
						std_dup.albedo_color = c2
						mi.set_surface_override_material(s_idx, std_dup)
					elif slot == MawaAccessoryData.SocketSlot.EYES and mname.contains("Lens") and c2.get_luminance() > 0.20 and c2.s > 0.35:
						std_dup.albedo_color = c2.darkened(0.45)
						mi.set_surface_override_material(s_idx, std_dup)
	for c in node.get_children():
		_tint_slot_node_recursive(c, slot, c1, c2)

func requires_crown_spike_tuck() -> bool:
	for item_raw in _equipped_data.values():
		var item: MawaAccessoryData = item_raw
		if item != null and item.tucks_crown_spikes:
			return true
	return false

func set_sneaker_palette(upper: Color, stripe: Color, laces: Color, sole: Color, stripe_metal: float = 0.0) -> void:
	if _sneaker_mat == null:
		return
	_sneaker_mat.set_shader_parameter("upper_color", upper)
	_sneaker_mat.set_shader_parameter("stripe_color", stripe)
	_sneaker_mat.set_shader_parameter("laces_color", laces)
	_sneaker_mat.set_shader_parameter("sole_color", sole)
	_sneaker_mat.set_shader_parameter("stripe_metallic", stripe_metal)

func apply_expression_rules(expr: int) -> void:
	_current_expression = expr
	for slot_raw in _equipped_data:
		var slot: int = int(slot_raw)
		var item: MawaAccessoryData = _equipped_data[slot]
		var nodes: Array = _equipped_nodes.get(slot, [])
		var markers: Array = _sockets.get(slot, [])
		if item == null:
			continue

		# Rule 1: hide_on_expressions (e.g., sunglasses automatically hidden on LAUGH_VICTORY!)
		var should_hide := item.hide_on_expressions.has(expr)
		for n in nodes:
			if is_instance_valid(n):
				(n as Node3D).visible = not should_hide

		# Rule 2: expression_offset_overrides (e.g., tilt Bone_Glasses crooked on HURT_DAMAGE!)
		var ov: Dictionary = {}
		if item.expression_offset_overrides.has(expr):
			ov = item.expression_offset_overrides[expr]
		elif item.expression_offset_overrides.has(str(expr)):
			ov = item.expression_offset_overrides[str(expr)]

		var pos_off: Vector3 = ov.get("pos", Vector3.ZERO)
		var rot_deg: Vector3 = ov.get("rot_deg", Vector3.ZERO)

		var driven_by_bone := false
		# Drive Bone_Glasses pose override directly if EYES slot has an expression offset (avoids double-rotation)
		if slot == MawaAccessoryData.SocketSlot.EYES and _skeleton != null:
			var gb := _skeleton.find_bone("Bone_Glasses")
			if gb >= 0:
				var q := Quaternion.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
				_skeleton.set_bone_pose_rotation(gb, _skeleton.get_bone_rest(gb).basis.get_rotation_quaternion() * q)
				driven_by_bone = true

		for n in nodes:
			if is_instance_valid(n):
				var n3 := n as Node3D
				n3.position = item.local_offset + pos_off
				n3.rotation_degrees = item.local_rotation_deg if driven_by_bone else (item.local_rotation_deg + rot_deg)

		# Restore marker rest transform cleanly
		for mk in markers:
			if _socket_rest_transforms.has(mk):
				(mk as Marker3D).transform = _socket_rest_transforms[mk]

func _apply_material_recursive(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
	for c in node.get_children():
		_apply_material_recursive(c, mat)

func _upgrade_accessory_materials_pbr(node: Node, item: MawaAccessoryData) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s_idx in range(mi.mesh.get_surface_count()):
				var orig_mat: Material = mi.mesh.surface_get_material(s_idx)
				var mname: String = str(orig_mat.resource_name) if orig_mat != null else mi.name
				var std: StandardMaterial3D = orig_mat as StandardMaterial3D
				var base_col: Color = std.albedo_color if std != null else Color.WHITE

				# 1. Pulsing Electric Cyan LED Ring
				if item.uses_led_pulse and (mi.name.contains("LED") or mname.contains("LED")):
					var lm := ShaderMaterial.new()
					lm.shader = LED_PULSE_SHADER
					lm.set_shader_parameter("led_color", item.led_color)
					mi.set_surface_override_material(s_idx, lm)
					continue

				# 2. Glossy Dark Lenses & Faceted Ruby Gems stay crisp refractive-looking StandardMaterial3D
				if mname.contains("Lens") or mname.contains("Ruby") or mname.contains("PixelWhite"):
					continue

				# 3. Map every tactile material class onto shaders/accessory_pbr.gdshader!
				var pbr := ShaderMaterial.new()
				pbr.shader = ACCESSORY_PBR_SHADER
				pbr.set_shader_parameter("albedo_color", base_col)

				if mname.contains("Ermine"):
					# Class 3: Ultra-Plush Matte White Ermine Fur (ZERO plastic shine!)
					pbr.set_shader_parameter("material_class", 3)
					pbr.set_shader_parameter("pattern_scale", 110.0)
					pbr.set_shader_parameter("relief_strength", 0.14)
					pbr.set_shader_parameter("roughness_val", 0.94)
					pbr.set_shader_parameter("metallic_val", 0.0)
				elif mname.contains("Spot"):
					# Class 3: Matte Black Fur Ermine Spots
					pbr.set_shader_parameter("material_class", 3)
					pbr.set_shader_parameter("pattern_scale", 95.0)
					pbr.set_shader_parameter("relief_strength", 0.10)
					pbr.set_shader_parameter("roughness_val", 0.90)
					pbr.set_shader_parameter("metallic_val", 0.0)
				elif mname.contains("Velvet") or mname.contains("HeadbandRed"):
					# Class 0: Rich Woven Velvet / Crimson Twill Cloth
					pbr.set_shader_parameter("material_class", 0)
					pbr.set_shader_parameter("pattern_scale", 92.0)
					pbr.set_shader_parameter("relief_strength", 0.11)
					pbr.set_shader_parameter("roughness_val", 0.84)
					pbr.set_shader_parameter("metallic_val", 0.0)
				elif mname.contains("Gold") or mname.contains("Silver") or mname.contains("Trim"):
					# Class 4: Brushed Satin Cast Metal (24K Crown Gold, Cuban Chains, Brushed Silver Plate)
					pbr.set_shader_parameter("material_class", 4)
					pbr.set_shader_parameter("pattern_scale", 85.0)
					pbr.set_shader_parameter("relief_strength", 0.075)
					pbr.set_shader_parameter("roughness_val", 0.28)
					pbr.set_shader_parameter("metallic_val", 0.88)
				else:
					# Class 2: Soft-Touch Matte Technical Polymer / Leather (DJ Headphones, Glasses Frames, Ink)
					pbr.set_shader_parameter("material_class", 2)
					pbr.set_shader_parameter("pattern_scale", 80.0)
					pbr.set_shader_parameter("relief_strength", 0.065)
					pbr.set_shader_parameter("roughness_val", 0.56)
					pbr.set_shader_parameter("metallic_val", 0.06)

				mi.set_surface_override_material(s_idx, pbr)
	for c in node.get_children():
		_upgrade_accessory_materials_pbr(c, item)

func _apply_recolor_zones(node: Node, zones: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s_idx in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(s_idx)
				if mat != null and zones.has(mat.resource_name):
					var dup := mat.duplicate() as StandardMaterial3D
					if dup != null:
						dup.albedo_color = zones[mat.resource_name]
						mi.set_surface_override_material(s_idx, dup)
	for c in node.get_children():
		_apply_recolor_zones(c, zones)
