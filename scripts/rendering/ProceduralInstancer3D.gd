extends RefCounted
class_name ProceduralInstancer3D

# ==============================================================================
# MAWA RIVALS — RENDERING CORE: PROCEDURAL & GPU MULTIMESH INSTANCER
# Concrete Godot 4.5 implementation of "Procedural Instancing" & "GPU Instancing":
# 1. Builds dynamic per-instance color/transform MultiMeshInstance3D swarms
#    (collapsing 40-60 atmospheric particle nodes into 1-2 GPU draw calls).
# 2. Automatically compacts repeated static decorative MeshInstance3D nodes
#    sharing identical (Mesh RID + Material RID + Shadow mode) into batched
#    MultiMeshInstance3D nodes without altering gameplay or animated nodes.
# ==============================================================================

const DEFAULT_PARTICLE_AABB := AABB(Vector3(-20.0, -6.0, -20.0), Vector3(40.0, 22.0, 40.0))

static func create_dynamic_particle_batch(
	parent: Node3D,
	batch_name: String,
	mesh: Mesh,
	material: Material,
	instance_count: int
) -> MultiMeshInstance3D:
	if parent == null or mesh == null or instance_count <= 0:
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = false
	mm.mesh = mesh
	mm.instance_count = instance_count

	var mmi := MultiMeshInstance3D.new()
	mmi.name = batch_name
	mmi.multimesh = mm
	mmi.material_override = material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = DEFAULT_PARTICLE_AABB
	parent.add_child(mmi)
	return mmi

static func create_static_batch(
	parent: Node3D,
	batch_name: String,
	mesh: Mesh,
	material: Material,
	transforms: Array[Transform3D],
	cast_shadow_mode: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	colors: Array[Color] = []
) -> MultiMeshInstance3D:
	if parent == null or mesh == null or transforms.is_empty():
		return null
	var use_col := (colors.size() == transforms.size())
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = use_col
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
		if use_col:
			mm.set_instance_color(i, colors[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = batch_name
	mmi.multimesh = mm
	if material != null:
		mmi.material_override = material
	mmi.cast_shadow = cast_shadow_mode
	parent.add_child(mmi)
	return mmi

static func compact_static_subtree(
	root: Node3D,
	excluded_nodes: Dictionary,
	min_group_size: int = 3
) -> Dictionary:
	if root == null or not is_instance_valid(root):
		return {"batches_created": 0, "instances_merged": 0, "draw_calls_saved": 0}

	# Purge previous auto-generated static batches before re-compacting
	var old_container := root.get_node_or_null("GPUInstancedBatches")
	if old_container != null:
		return {"batches_created": 0, "instances_merged": 0, "draw_calls_saved": 0}

	var candidates: Array[MeshInstance3D] = []
	_collect_static_leaf_meshes(root, excluded_nodes, candidates)

	var groups: Dictionary = {} # key -> Array[MeshInstance3D]
	var inv_root := root.global_transform.affine_inverse()
	for mi: MeshInstance3D in candidates:
		if mi.mesh == null:
			continue
		var mat: Material = mi.material_override
		if mat == null and mi.mesh.get_surface_count() > 0:
			mat = mi.get_active_material(0)
		var surf_ok := (mi.mesh is PrimitiveMesh) or (mi.mesh.get_surface_count() == 1)
		if mat == null or not surf_ok:
			continue
		var key := "%d_%d_%d" % [mi.mesh.get_instance_id(), mat.get_instance_id(), int(mi.cast_shadow)]
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(mi)

	var batch_holder: Node3D = null
	var batches_created := 0
	var instances_merged := 0

	for key_v in groups.keys():
		var bucket: Array = groups[key_v]
		if bucket.size() < min_group_size:
			continue
		if batch_holder == null:
			batch_holder = Node3D.new()
			batch_holder.name = "GPUInstancedBatches"
			root.add_child(batch_holder)

		var first_mi := bucket[0] as MeshInstance3D
		var mat: Material = first_mi.material_override
		if mat == null:
			mat = first_mi.get_active_material(0)
		var xforms: Array[Transform3D] = []
		for item_v in bucket:
			var item := item_v as MeshInstance3D
			xforms.append(inv_root * item.global_transform)

		var mmi := create_static_batch(
			batch_holder,
			"StaticBatch_%d" % batches_created,
			first_mi.mesh,
			mat,
			xforms,
			first_mi.cast_shadow
		)
		if mmi != null:
			batches_created += 1
			instances_merged += bucket.size()
			for item_v in bucket:
				var item := item_v as MeshInstance3D
				item.visible = false
				if item.get_parent() != null:
					item.get_parent().remove_child(item)
				item.queue_free()

	return {
		"batches_created": batches_created,
		"instances_merged": instances_merged,
		"draw_calls_saved": maxi(0, instances_merged - batches_created),
	}

static func _collect_static_leaf_meshes(
	node: Node,
	excluded_nodes: Dictionary,
	out_list: Array[MeshInstance3D]
) -> void:
	if node == null or excluded_nodes.has(node.get_instance_id()):
		return
	if node is MultiMeshInstance3D:
		return
	if node is MeshInstance3D and node.get_child_count() == 0:
		var mi := node as MeshInstance3D
		if mi.visible and mi.skin == null and not (mi.get_parent() is Skeleton3D):
			out_list.append(mi)
		return
	for ch in node.get_children():
		_collect_static_leaf_meshes(ch, excluded_nodes, out_list)
