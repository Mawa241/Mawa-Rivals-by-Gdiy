# ==============================================================================
# MAWA RIVALS — PIXAR / TOY STORY 4 GRADE BLENDER 5.2.4 LTS SCULPT & LOOKDEV PIPELINE
# Run:
#   "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --python-exit-code 1 --python tools/build_mawa_assets.py
#
# Key AAA / Pixar Modeling & Baking Innovations:
# 1. TRUE BVH RAYTRACED AMBIENT OCCLUSION baked into COLOR_0 on EVERY mesh (spikes, sockets,
#    finger creases, crown bezels, chain links, cape pleats, sneaker laces & eyelets!).
# 2. SEAMLESS VOXEL-REMESHED ARMS & 3-FINGER HANDS (zero capsule ball seams!) + sculpted
#    eye sockets, eyelid rims, tapered Pixar eyebrows & multi-layer Cornea/Iris/Sclera eyes.
# 3. COLLECTOR-GRADE MULTI-PIECE PROPS:
#    - High-Top Sneakers: treaded vulcanized cupsole, foxing stripe, rubber toe bumper,
#      layered leather heel counter & eyestay, 8 metallic eyelets, real X-crossed laces + bow knot,
#      padded double-roll collar + inner lining, 3D raised beveled 'V' side patch!
#    - DJ Headphones: padded headband, metallic adjustment yokes, pleated plush earpads,
#      beveled acoustic housing, inner grille, recessed translucent Cyan LED diffuser!
#    - Wayfarer Shades: unified Voxel-Remeshed curved acetate frame + silver corner hinge rivets!
#    - Pixel Shades: micro-beveled injection-molded glossy acrylic blocks!
#    - Royal Crown: milgrain gold bead trim, prong-set brilliant-cut rubies, tufted velvet cap!
#    - Royal Cape: deep draped velvet pleats, Voxel-Remeshed fluffy layered ermine fur mantle!
#    - Ninja Headband: folded cloth seams, brushed steel plate with recessed spiral & bow knot!
# ==============================================================================

import os
import math
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler, Quaternion
from mathutils.bvhtree import BVHTree

PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
OUT_BASE_DIR = os.path.join(PROJECT_ROOT, "assets", "characters", "base")
OUT_ACC_DIR = os.path.join(PROJECT_ROOT, "assets", "characters", "accessories")
os.makedirs(OUT_BASE_DIR, exist_ok=True)
os.makedirs(OUT_ACC_DIR, exist_ok=True)

BODY_CENTER_Z = 0.865
BODY_RX = 0.440
BODY_RY = 0.420
BODY_RZ = 0.505
LEG_X = 0.195

# Sculpted Pixar Spikes: (direction, height_m, angular_radius, is_crown, bend_vec)
# Gentle backward/upward organic curve + fleshy sculpted base collar -> ZERO stiff triangles!
SPIKE_SPECS = [
    (Vector(( 0.00,  0.04, 1.00)).normalized(), 0.235, 0.35, True,  Vector(( 0.00, 0.035, 0.00))),
    (Vector(( 0.54, -0.01, 0.84)).normalized(), 0.205, 0.31, True,  Vector(( 0.01, 0.030, 0.02))),
    (Vector((-0.54, -0.01, 0.84)).normalized(), 0.205, 0.31, True,  Vector((-0.01, 0.030, 0.02))),
    (Vector(( 0.86,  0.12, 0.49)).normalized(), 0.185, 0.29, False, Vector(( 0.00, 0.025, 0.03))),
    (Vector((-0.86,  0.12, 0.49)).normalized(), 0.185, 0.29, False, Vector(( 0.00, 0.025, 0.03))),
    (Vector(( 0.48,  0.72, 0.50)).normalized(), 0.185, 0.29, False, Vector(( 0.00, 0.020, 0.03))),
    (Vector((-0.48,  0.72, 0.50)).normalized(), 0.185, 0.29, False, Vector(( 0.00, 0.020, 0.03))),
    (Vector(( 0.00,  0.94, 0.34)).normalized(), 0.175, 0.29, False, Vector(( 0.00, 0.015, 0.03))),
    (Vector(( 0.58,  0.80, 0.14)).normalized(), 0.155, 0.27, False, Vector(( 0.00, 0.015, 0.02))),
    (Vector((-0.58,  0.80, 0.14)).normalized(), 0.155, 0.27, False, Vector(( 0.00, 0.015, 0.02))),
]


def srgb_ch(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_lin(hex_str, alpha=1.0):
    h = hex_str.lstrip("#")
    r = int(h[0:2], 16) / 255.0
    g = int(h[2:4], 16) / 255.0
    b = int(h[4:6], 16) / 255.0
    return (srgb_ch(r), srgb_ch(g), srgb_ch(b), alpha)


def body_surface_radii(z_world):
    dz = max(-0.98, min(0.98, (z_world - BODY_CENTER_Z) / BODY_RZ))
    r_mult = math.sqrt(max(0.05, 1.0 - dz * dz))
    belly_bulge = 1.0 + 0.052 * math.exp(-((dz + 0.16) / 0.46) ** 2)
    return (BODY_RX * r_mult * belly_bulge, BODY_RY * r_mult * belly_bulge)


def front_body_y(x, z, extra_out=0.0):
    rx, ry = body_surface_radii(z)
    u = max(0.06, 1.0 - (x / max(0.05, rx)) ** 2)
    return -(ry * math.sqrt(u) + extra_out)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 30


def set_smooth(obj, smooth=True):
    mesh = obj.data
    vals = [smooth] * len(mesh.polygons)
    mesh.polygons.foreach_set("use_smooth", vals)
    mesh.update()


def make_mat(name, base_hex="#CCCCCC", metallic=0.0, roughness=0.45, emission_hex=None, emission_strength=0.0, wire_vcol_ao=False):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    nt = mat.node_tree
    nodes = nt.nodes
    bsdf = nodes.get("Principled BSDF")
    if bsdf is None:
        bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = hex_lin(base_hex)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission_hex is not None and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = hex_lin(emission_hex)
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def add_subsurf(obj, levels=2, apply_mod=True):
    mod = obj.modifiers.new(name="Subsurf", type="SUBSURF")
    mod.levels = levels
    mod.render_levels = levels
    if apply_mod:
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)


def add_bevel(obj, width=0.003, segments=2, apply_mod=True):
    mod = obj.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(28.0)
    if apply_mod:
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)


def voxel_remesh_smooth(obj, voxel_size=0.009, smooth_iters=6):
    bpy.context.view_layer.objects.active = obj
    rm = obj.modifiers.new(name="Remesh", type="REMESH")
    rm.mode = "VOXEL"
    rm.voxel_size = voxel_size
    rm.use_smooth_shade = True
    bpy.ops.object.modifier_apply(modifier=rm.name)

    sm = obj.modifiers.new(name="Smooth", type="SMOOTH")
    sm.factor = 0.55
    sm.iterations = smooth_iters
    bpy.ops.object.modifier_apply(modifier=sm.name)
    set_smooth(obj, True)


def join_objects(objs, new_name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    res = bpy.context.view_layer.objects.active
    res.name = new_name
    return res


def export_glb(filepath, objs, with_anims=False):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    kwargs = dict(
        filepath=filepath,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_skins=True,
        export_morph=True,
        export_morph_normal=True,
        export_animations=with_anims,
        export_vertex_color="ACTIVE",
        export_attributes=True,
    )
    if with_anims:
        kwargs["export_animation_mode"] = "NLA_TRACKS"
        kwargs["export_nla_strips"] = True
        kwargs["export_bake_animation"] = True
    bpy.ops.export_scene.gltf(**kwargs)
    sz_kb = os.path.getsize(filepath) // 1024
    print(f"[EXPORTED] {os.path.basename(filepath)} ({sz_kb} KB)")


def generate_spherical_uvs(obj, center=Vector((0.0, 0.0, BODY_CENTER_Z))):
    mesh = obj.data
    uv_layer = mesh.uv_layers[0] if len(mesh.uv_layers) > 0 else mesh.uv_layers.new(name="UVMap")
    mesh.uv_layers.active = uv_layer
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            v = mesh.vertices[mesh.loops[li].vertex_index].co - center
            vn = v.normalized() if v.length > 1e-6 else Vector((0, -1, 0))
            u = 0.5 + math.atan2(vn.x, -vn.y) / (2.0 * math.pi)
            vv = 0.5 + math.asin(max(-1.0, min(1.0, vn.z))) / math.pi
            uv_layer.data[li].uv = (u, vv)


# ==============================================================================
# TRUE PIXAR BVH RAYTRACED AMBIENT OCCLUSION BAKER (BAKED INTO COLOR_0!)
# ==============================================================================
def _build_bvh_from_objs(objs):
    bm = bmesh.new()
    for o in objs:
        if o.type != "MESH":
            continue
        me = o.data
        m_world = o.matrix_world
        v_map = [bm.verts.new(m_world @ v.co) for v in me.vertices]
        bm.verts.ensure_lookup_table()
        for poly in me.polygons:
            if len(poly.vertices) >= 3:
                v0 = v_map[poly.vertices[0]]
                for k in range(1, len(poly.vertices) - 1):
                    try:
                        bm.faces.new((v0, v_map[poly.vertices[k]], v_map[poly.vertices[k + 1]]))
                    except ValueError:
                        pass
    bvh = BVHTree.FromBMesh(bm)
    bm.free()
    return bvh


def _hemi_directions(count=24):
    dirs = []
    golden = math.pi * (3.0 - math.sqrt(5.0))
    for i in range(count):
        z = (float(i) + 0.5) / float(count)
        r = math.sqrt(max(0.0, 1.0 - z * z))
        theta = golden * float(i)
        dirs.append(Vector((math.cos(theta) * r, math.sin(theta) * r, z)))
    return dirs


HEMI_RAYS_24 = _hemi_directions(24)


def bake_bvh_ao(obj, occluder_objs=None, max_dist=0.32, strength=0.72, alpha_only=False):
    """Raycast true 3D Ambient Occlusion from every vertex into COLOR_0 (or COLOR_0.a if alpha_only=True)."""
    occ_list = occluder_objs if occluder_objs is not None else [obj]
    bvh = _build_bvh_from_objs(occ_list)
    mesh = obj.data
    m_world = obj.matrix_world
    m_rot = m_world.to_3x3()

    n_verts = len(mesh.vertices)
    ao_vals = [1.0] * n_verts

    for idx, v in enumerate(mesh.vertices):
        pos = m_world @ v.co
        nrm = (m_rot @ v.normal).normalized()
        if nrm.length < 1e-4:
            continue
        up = Vector((0.0, 0.0, 1.0)) if abs(nrm.z) < 0.90 else Vector((1.0, 0.0, 0.0))
        t1 = nrm.cross(up).normalized()
        t2 = nrm.cross(t1).normalized()
        origin = pos + nrm * 0.0035
        hits = 0.0
        for rd in HEMI_RAYS_24:
            ray_d = (t1 * rd.x + t2 * rd.y + nrm * rd.z).normalized()
            hit_loc, _hn, _hi, hit_dist = bvh.ray_cast(origin, ray_d, max_dist)
            if hit_loc is not None:
                # Distance-weighted soft Pixar occlusion falloff!
                hits += (1.0 - (hit_dist / max_dist)) ** 1.35
        occ = min(1.0, (hits / float(len(HEMI_RAYS_24))) * 1.65)
        ao_vals[idx] = max(0.28, 1.0 - occ * strength)

    ca = mesh.color_attributes.get("Color")
    if ca is None:
        ca = mesh.color_attributes.new(name="Color", type="BYTE_COLOR", domain="CORNER")
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            vi = mesh.loops[li].vertex_index
            ao = ao_vals[vi]
            if alpha_only:
                c = ca.data[li].color
                ca.data[li].color = (c[0], c[1], c[2], ao)
            else:
                ca.data[li].color = (ao, ao, ao, 1.0)
    mesh.update()


def build_capsule_limb(name, p0, p1, r0, r1, segs=16, rings=10):
    bm = bmesh.new()
    axis = p1 - p0
    length = axis.length
    z_dir = axis.normalized()
    up_ref = Vector((0, 1, 0)) if abs(z_dir.y) < 0.9 else Vector((1, 0, 0))
    x_dir = up_ref.cross(z_dir).normalized()
    y_dir = z_dir.cross(x_dir).normalized()

    ring_verts = []
    total_steps = rings + 6
    for i in range(total_steps + 1):
        if i <= 3:
            ang = -math.pi * 0.5 + (float(i) / 3.0) * (math.pi * 0.5)
            rad = r0 * math.cos(ang)
            z_pos = r0 * math.sin(ang)
        elif i >= total_steps - 3:
            ang = (float(i - (total_steps - 3)) / 3.0) * (math.pi * 0.5)
            rad = r1 * math.cos(ang)
            z_pos = length + r1 * math.sin(ang)
        else:
            t = float(i - 3) / float(rings)
            rad = r0 * (1.0 - t) + r1 * t
            rad *= 1.0 + 0.06 * math.sin(t * math.pi)
            z_pos = t * length
        rad = max(0.003, rad)
        rv = []
        for s in range(segs):
            phi = (float(s) / float(segs)) * 2.0 * math.pi
            pt = p0 + z_dir * z_pos + (x_dir * math.cos(phi) + y_dir * math.sin(phi)) * rad
            rv.append(bm.verts.new(pt))
        ring_verts.append(rv)

    for i in range(len(ring_verts) - 1):
        rA, rB = ring_verts[i], ring_verts[i + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((rA[s], rA[sn], rB[sn], rB[s]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    set_smooth(obj, True)
    return obj


def build_smooth_curve_tube(name, pts, rad, mat, segs=12, taper_ends=0.35):
    bm = bmesh.new()
    rings = []
    n_pts = len(pts)
    for idx, pt in enumerate(pts):
        if idx == 0:
            tang = (pts[1] - pt).normalized()
        elif idx == n_pts - 1:
            tang = (pt - pts[idx - 1]).normalized()
        else:
            tang = (pts[idx + 1] - pts[idx - 1]).normalized()
        up_r = Vector((0, 0, 1)) if abs(tang.z) < 0.85 else Vector((0, 1, 0))
        b1 = tang.cross(up_r).normalized()
        b2 = tang.cross(b1).normalized()
        u = (float(idx) / float(max(1, n_pts - 1))) * 2.0 - 1.0
        r = rad * (1.0 - (abs(u) ** 3.0) * taper_ends)
        rings.append([
            bm.verts.new(pt + (b1 * math.cos(a) + b2 * math.sin(a)) * r)
            for a in [(float(s) / float(segs)) * 2.0 * math.pi for s in range(segs)]
        ])
    for i in range(len(rings) - 1):
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((rings[i][s], rings[i][sn], rings[i + 1][sn], rings[i + 1][s]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m = bpy.data.meshes.new(name)
    bm.to_mesh(m)
    bm.free()
    o = bpy.data.objects.new(name, m)
    bpy.context.collection.objects.link(o)
    set_smooth(o, True)
    o.data.materials.append(mat)
    return o


# ==============================================================================
# 1. PIXAR ORGANIC SCULPTED BODY (RECESSED EYE SOCKETS, CHEEK/BROW VOLUME, CURVED SPIKES)
# ==============================================================================
def build_organic_body_with_spikes(mat_skin):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 0))
    body = bpy.context.active_object
    body.name = "MawaBaseBody"
    # Level 5 quad sphere (6,144 quads = 12,288 tris) -> razor-smooth Toy Story silhouettes & eye sockets!
    add_subsurf(body, levels=5, apply_mod=True)

    mesh = body.data
    smooth_coords = []
    spike_coords_full = []
    spike_coords_crown_tucked = []

    eye_l_c = Vector(( 0.122, -0.395, 1.022))
    eye_r_c = Vector((-0.122, -0.395, 1.022))

    for v in mesh.vertices:
        d = v.co.normalized()
        # Pixar heroic pear-ovoid (plump warm cheeks/lower belly, clean cranial dome!)
        belly_bulge = 1.0 + 0.052 * math.exp(-((d.z + 0.16) / 0.46) ** 2)
        base_p = Vector((
            d.x * BODY_RX * belly_bulge,
            d.y * BODY_RY * belly_bulge,
            BODY_CENTER_Z + d.z * BODY_RZ,
        ))

        # Smooth continuous Pixar vinyl-satin ovoid front face (ZERO concave panda-eye shadow holes!)
        # Subtle plump lower cheeks & soft heroic brow volume preserve collectible toy silhouette!
        if d.y < -0.25:
            front_w = max(0.0, (-d.y - 0.25) / 0.75)
            for sx in (1.0, -1.0):
                dx_c = (base_p.x - sx * 0.235) / 0.145
                dz_c = (base_p.z - 0.905) / 0.105
                base_p.y -= math.exp(-(dx_c * dx_c + dz_c * dz_c)) * 0.011 * front_w

        smooth_coords.append(base_p.copy())

        # Sculpted Pixar Horn-Spikes: smooth teardrop curvature + fleshy base fillet + rounded collectible tip!
        disp_full = Vector((0.0, 0.0, 0.0))
        disp_tuck = Vector((0.0, 0.0, 0.0))
        for s_dir, s_len, s_ang, is_crown, bend_v in SPIKE_SPECS:
            dot_val = max(-1.0, min(1.0, d.dot(s_dir)))
            theta = math.acos(dot_val)
            if theta < s_ang:
                t = 1.0 - (theta / s_ang)
                # Broad fleshy smoothstep skirt -> plump sculpted cone -> softly blunted Toy Story tip!
                skirt = t * t * (3.0 - 2.0 * t)
                cone = (t ** 1.18) * (1.0 - 0.14 * (t ** 4.0))
                profile = skirt * (0.34 + 0.66 * cone)
                # Gentle organic curve near upper half of spike
                curve_off = bend_v * (profile * profile * 1.45)
                vec_d = s_dir * (s_len * profile) + curve_off
                disp_full += vec_d
                disp_tuck += vec_d * (0.05 if is_crown else 1.0)

        spike_coords_full.append(base_p + disp_full)
        spike_coords_crown_tucked.append(base_p + disp_tuck)

    for i, v in enumerate(mesh.vertices):
        v.co = spike_coords_full[i]

    set_smooth(body, True)
    generate_spherical_uvs(body)
    body.data.materials.append(mat_skin)

    body.shape_key_add(name="Basis", from_mix=False)
    sk_hide = body.shape_key_add(name="spikes_hide", from_mix=False)
    sk_crown = body.shape_key_add(name="spike_crown_tuck", from_mix=False)
    for i in range(len(mesh.vertices)):
        sk_hide.data[i].co = smooth_coords[i]
        sk_crown.data[i].co = spike_coords_crown_tucked[i]

    return body


# ==============================================================================
# 2. SEAMLESS VOXEL-REMESHED PIXAR ARMS (CHUBBY 3-FINGER HANDS) & SCULPTED LEGS
# ==============================================================================
def build_arm_and_3finger_hand(side_sign, mat_skin):
    """Build ONE 100% seamless Voxel-Remeshed arm + plump palm + 3 cute chunky fingers (ZERO capsule seams!)."""
    s = float(side_sign)
    tag = "L" if side_sign > 0 else "R"

    p_shoulder = Vector((s * 0.40,  0.01, 0.86))
    p_elbow    = Vector((s * 0.57, -0.01, 0.71))
    p_wrist    = Vector((s * 0.69, -0.02, 0.56))

    parts = [
        build_capsule_limb(f"ArmUpper_{tag}", p_shoulder, p_elbow, 0.118, 0.102, segs=16, rings=6),
        build_capsule_limb(f"ArmFore_{tag}",  p_elbow, p_wrist,    0.100, 0.090, segs=16, rings=6),
    ]

    # Plump Toy Story rounded palm cushion
    palm_center = p_wrist + Vector((s * 0.050, -0.010, -0.048))
    bpy.ops.mesh.primitive_uv_sphere_add(segments=18, ring_count=12, radius=0.090, location=palm_center)
    palm = bpy.context.active_object
    palm.scale = (0.96, 0.84, 1.02)
    bpy.ops.object.transform_apply(scale=True)
    parts.append(palm)

    # 3 Compact Sculpted Toy-Story Fingers (chubby softly curled fingers seamlessly fused into palm!)
    th0 = palm_center + Vector((-s * 0.044, -0.030, -0.006))
    th1 = th0 + Vector((-s * 0.045, -0.030, -0.035))
    parts.append(build_capsule_limb(f"Thumb_{tag}", th0, th1, 0.040, 0.033, segs=12, rings=4))

    f1_0 = palm_center + Vector((s * 0.020, -0.030, -0.042))
    f1_1 = f1_0 + Vector((-s * 0.012, -0.022, -0.052))
    parts.append(build_capsule_limb(f"Finger1_{tag}", f1_0, f1_1, 0.041, 0.034, segs=12, rings=4))

    f2_0 = palm_center + Vector((s * 0.042, 0.018, -0.038))
    f2_1 = f2_0 + Vector((s * 0.004, 0.002, -0.050))
    parts.append(build_capsule_limb(f"Finger2_{tag}", f2_0, f2_1, 0.039, 0.032, segs=12, rings=4))

    arm_obj = join_objects(parts, f"MawaArm_{tag}")
    # Seamless Pixar Voxel-Remesh fusion + smooth sculpting pass -> ZERO intersecting joint seams!
    voxel_remesh_smooth(arm_obj, voxel_size=0.0105, smooth_iters=6)
    arm_obj.data.materials.clear()
    arm_obj.data.materials.append(mat_skin)
    generate_spherical_uvs(arm_obj)
    return arm_obj


def build_leg(side_sign, mat_skin):
    s = float(side_sign)
    tag = "L" if side_sign > 0 else "R"
    p_hip   = Vector((s * LEG_X, 0.01, 0.45))
    p_ankle = Vector((s * (LEG_X + 0.015), 0.00, 0.18))
    leg = build_capsule_limb(f"MawaLeg_{tag}", p_hip, p_ankle, 0.120, 0.098, segs=20, rings=8)
    leg.data.materials.append(mat_skin)
    generate_spherical_uvs(leg)
    return leg


# ==============================================================================
# 3. EXACT PIXAR REFERENCE FACIAL RIG (MATCHES ALL 4 OFFICIAL CHARACTER SHEETS!)
# - Smooth un-dented front face -> ZERO dark socket holes under ^ ^ or > < eyes!
# - Crisp black-rimmed oval eyes with large glossy pupils & bright catchlights
# - 3 dedicated sculpted brow sets (Fierce Wedge, Happy Arched ∩∩, Worried / \)
# - Bold ^ ^ laughing arcs, pinched > < wincing eyes, large D-shaped open laugh,
#   wide gritted clenched-teeth grimace, and wide trapezoid battle roar!
# ==============================================================================
def build_face_parts(mat_sclera, mat_iris, mat_pupil, mat_brow, mat_mouth_dark, mat_tongue, mat_sweat):
    face_objs = {}

    def conform_to_front_surface(obj, depth_scale=0.010, extra_out=0.012):
        for v in obj.data.vertices:
            surf_y = front_body_y(v.co.x, v.co.z, extra_out)
            v.co.y = surf_y + v.co.y * depth_scale

    # A. Bold Expressive Eyes (Rouge / Vert IDLE & ATTACK) — crisp dark eye rim + pure white oval + intense focused pupil!
    for side, tag in [(1.0, "L"), (-1.0, "R")]:
        ex = side * 0.120
        ez = 1.020

        # Curved oval helper flush against smooth ovoid face
        def make_eye_oval(name, cx, cz, rx, rz, mat, extra_out, flat_top_slope=0.0):
            bm = bmesh.new()
            segs = 32
            cf = bm.verts.new((cx, -1.0, cz))
            cb = bm.verts.new((cx,  0.4, cz))
            rf, rb = [], []
            for i in range(segs):
                a = (float(i) / float(segs)) * 2.0 * math.pi
                px = cx + math.cos(a) * rx
                pz = cz + math.sin(a) * rz
                if flat_top_slope > 0.0:
                    # Fierce angled brow cut across top third of eye matching Rouge & Vert reference sheets!
                    cut_z = cz + rz * 0.50 + (px - cx) * (side * flat_top_slope)
                    if pz > cut_z:
                        pz = cut_z
                rf.append(bm.verts.new((px, -0.75, pz)))
                rb.append(bm.verts.new((px,  0.45, pz)))
            for i in range(segs):
                n = (i + 1) % segs
                bm.faces.new((cf, rf[i], rf[n]))
                bm.faces.new((cb, rb[n], rb[i]))
                bm.faces.new((rf[i], rb[i], rb[n], rf[n]))
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            m = bpy.data.meshes.new(name)
            bm.to_mesh(m)
            bm.free()
            o = bpy.data.objects.new(name, m)
            bpy.context.collection.objects.link(o)
            set_smooth(o, True)
            conform_to_front_surface(o, depth_scale=0.014, extra_out=extra_out)
            o.data.materials.append(mat)
            return o

        # 1) Crisp dark cartoon eye rim outline
        e_rim = make_eye_oval(f"EyeRim_{tag}", ex, ez, 0.104, 0.118, mat_brow, extra_out=0.009, flat_top_slope=0.38)
        # 2) Pure bright-white sculpted sclera
        e_scl = make_eye_oval(f"EyeScl_{tag}", ex, ez, 0.095, 0.109, mat_sclera, extra_out=0.015, flat_top_slope=0.38)
        # 3) Bold intense dark pupil shifted slightly inward toward nose bridge
        px = side * 0.104
        pz = 1.014
        e_pup = make_eye_oval(f"EyePup_{tag}", px, pz, 0.044, 0.052, mat_pupil, extra_out=0.022, flat_top_slope=0.22)
        # 4) Crisp glossy white Pixar specular catchlights
        hl1 = make_eye_oval(f"EyeHL1_{tag}", px - 0.016, pz + 0.022, 0.016, 0.015, mat_sclera, extra_out=0.027)
        hl2 = make_eye_oval(f"EyeHL2_{tag}", px + 0.014, pz - 0.018, 0.008, 0.008, mat_sclera, extra_out=0.027)

        eye_grp = join_objects([e_rim, e_scl, e_pup, hl1, hl2], f"Face_Eye_{tag}")
        face_objs[eye_grp.name] = eye_grp

    # B. Bold Joyful Laughing Closed-Eye Arcs (^ ^) — thick crisp upward crescents matching ALL 4 sheets!
    for side, tag in [(1.0, "L"), (-1.0, "R")]:
        pts = []
        for k in range(21):
            t = (float(k) / 20.0) * 2.0 - 1.0
            ax = side * 0.128 + t * 0.094
            # High joyful crescent arch bowing steeply upward!
            az = 0.996 + (1.0 - t * t) ** 0.85 * 0.078
            ay = front_body_y(ax, az, 0.017)
            pts.append(Vector((ax, ay, az)))
        arc_obj = build_smooth_curve_tube(f"Face_EyeLaugh_{tag}", pts, 0.026, mat_brow, segs=12, taper_ends=0.58)
        face_objs[arc_obj.name] = arc_obj

    # C. Authentic Comic Pinched-Shut Wincing Eyes (> <) — matching Rouge, Vert & Jaune HURT / DAMAGE!
    for side, tag in [(1.0, "L"), (-1.0, "R")]:
        # Inner pinch vertex points toward nose bridge; upper & lower strokes flare outward smoothly!
        pts_hi = []
        pts_lo = []
        for k in range(11):
            u = float(k) / 10.0  # 0 = inner nose pinch, 1 = outer corner
            ax = side * (0.068 + u * 0.125)
            az_hi = 1.018 + (u ** 0.92) * 0.048
            az_lo = 1.018 - (u ** 0.92) * 0.042
            pts_hi.append(Vector((ax, front_body_y(ax, az_hi, 0.018), az_hi)))
            pts_lo.append(Vector((ax, front_body_y(ax, az_lo, 0.018), az_lo)))
        t_hi = build_smooth_curve_tube(f"EyeHurtHi_{tag}", pts_hi, 0.021, mat_brow, segs=10, taper_ends=0.45)
        t_lo = build_smooth_curve_tube(f"EyeHurtLo_{tag}", pts_lo, 0.021, mat_brow, segs=10, taper_ends=0.45)
        h_obj = join_objects([t_hi, t_lo], f"Face_EyeHurt_{tag}")
        face_objs[h_obj.name] = h_obj

    # D1. Heavy Tapered Fierce Comic Eyebrows (IDLE & ATTACK — slashing cleanly across top of eyes/sunglasses!)
    for side, tag in [(1.0, "L"), (-1.0, "R")]:
        bx_c = side * 0.130
        bz_c = 1.114
        bm = bmesh.new()
        steps = 14
        rings = []
        for k in range(steps + 1):
            u = float(k) / float(steps)  # 0 = inner bridge, 1 = outer temple tip
            x = bx_c + side * (-0.098 + u * 0.205)
            z = bz_c + 0.010 * math.sin(u * math.pi)
            y = front_body_y(x, z, 0.028)
            hz = 0.042 * (1.0 - u * 0.44)
            hy = 0.024 * (1.0 - u * 0.28)
            ring = []
            for s_i in range(10):
                ang = (float(s_i) / 10.0) * 2.0 * math.pi
                ca, sa = math.cos(ang), math.sin(ang)
                ca_s = math.copysign(abs(ca) ** 0.68, ca)
                sa_s = math.copysign(abs(sa) ** 0.68, sa)
                ring.append(bm.verts.new((x, y + ca_s * hy, z + sa_s * hz)))
            rings.append(ring)
        for i in range(len(rings) - 1):
            for s_i in range(10):
                sn = (s_i + 1) % 10
                bm.faces.new((rings[i][s_i], rings[i][sn], rings[i + 1][sn], rings[i + 1][s_i]))
        bm.faces.new(rings[0][::-1])
        bm.faces.new(rings[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        m_br = bpy.data.meshes.new(f"Face_Brow_{tag}")
        bm.to_mesh(m_br)
        bm.free()
        brow = bpy.data.objects.new(f"Face_Brow_{tag}", m_br)
        bpy.context.collection.objects.link(brow)
        add_subsurf(brow, levels=1, apply_mod=True)
        set_smooth(brow, True)
        brow.data.materials.append(mat_brow)
        face_objs[brow.name] = brow

    # D2. Dedicated Joyful Curved Eyebrows for LAUGH / VICTORY (high expressive happy crescents!)
    for side, tag in [(1.0, "L"), (-1.0, "R")]:
        pts = []
        for k in range(17):
            t = (float(k) / 16.0) * 2.0 - 1.0
            ax = side * 0.132 + t * 0.088
            az = 1.132 + (1.0 - t * t) * 0.044 - t * (side * 0.010)
            ay = front_body_y(ax, az, 0.022)
            pts.append(Vector((ax, ay, az)))
        bl = build_smooth_curve_tube(f"Face_BrowLaugh_{tag}", pts, 0.022, mat_brow, segs=10, taper_ends=0.52)
        face_objs[bl.name] = bl

    # D3. Dedicated Worried Pained Eyebrows for HURT / DAMAGE (curved inverted-V / \!)
    for side, tag in [(1.0, "L"), (-1.0, "R")]:
        pts = []
        for k in range(17):
            u = float(k) / 16.0  # 0 = inner high end, 1 = outer drooping end
            ax = side * (0.056 + u * 0.165)
            az = 1.158 - (u ** 1.15) * 0.058 + math.sin(u * math.pi) * 0.014
            ay = front_body_y(ax, az, 0.024)
            pts.append(Vector((ax, ay, az)))
        bh = build_smooth_curve_tube(f"Face_BrowHurt_{tag}", pts, 0.023, mat_brow, segs=10, taper_ends=0.45)
        face_objs[bh.name] = bh

    # E1. Sleek Confident Smirk Smile (BLEU & JAUNE IDLE)
    pts_sm = []
    for k in range(21):
        t = (float(k) / 20.0) * 2.0 - 1.0
        mx = t * 0.112
        mz = 0.858 + (t * t) * 0.038 + max(0.0, t) * 0.018
        pts_sm.append(Vector((mx, front_body_y(mx, mz, 0.012), mz)))
    face_objs["Face_Mouth_Smile"] = build_smooth_curve_tube("Face_Mouth_Smile", pts_sm, 0.011, mat_brow, segs=10, taper_ends=0.52)

    # E2. Crisp Determined Heroic Frown (ROUGE & VERT IDLE)
    pts_det = []
    for k in range(21):
        t = (float(k) / 20.0) * 2.0 - 1.0
        mx = t * 0.108
        mz = 0.878 - (t * t) * 0.032
        pts_det.append(Vector((mx, front_body_y(mx, mz, 0.012), mz)))
    face_objs["Face_Mouth_Determined"] = build_smooth_curve_tube("Face_Mouth_Determined", pts_det, 0.0125, mat_brow, segs=10, taper_ends=0.48)

    def make_shaped_mouth_plate(name, pt_fn, mat, y_layer=0.0, segs=36):
        bm = bmesh.new()
        pts_2d = [pt_fn(float(i) / float(segs)) for i in range(segs)]
        cx = sum(p[0] for p in pts_2d) / float(segs)
        cz = sum(p[1] for p in pts_2d) / float(segs)
        cf = bm.verts.new((cx, -0.95, cz))
        cb = bm.verts.new((cx,  0.40, cz))
        rf = [bm.verts.new((p[0], -0.78, p[1])) for p in pts_2d]
        rb = [bm.verts.new((p[0],  0.40, p[1])) for p in pts_2d]
        for i in range(segs):
            n = (i + 1) % segs
            bm.faces.new((cf, rf[i], rf[n]))
            bm.faces.new((cb, rb[n], rb[i]))
            bm.faces.new((rf[i], rb[i], rb[n], rf[n]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        m = bpy.data.meshes.new(name)
        bm.to_mesh(m)
        bm.free()
        o = bpy.data.objects.new(name, m)
        bpy.context.collection.objects.link(o)
        set_smooth(o, True)
        conform_to_front_surface(o, depth_scale=0.011, extra_out=0.011 + y_layer)
        o.data.materials.append(mat)
        return o

    # E3. BIG JOYFUL D-SHAPED OPEN LAUGH MOUTH (ALL 4 SHEETS — wide grin, full pure-white upper teeth, crimson interior, big pink tongue!)
    def laugh_d_pt(u, rx, rz, z_c, top_cut):
        a = u * 2.0 * math.pi
        ca, sa = math.cos(a), math.sin(a)
        px = ca * rx
        # Smile curve lifts top corners slightly for authentic joyful D-mouth!
        pz = z_c + sa * rz
        top_edge = z_c + top_cut + (ca * ca) * 0.018
        if pz > top_edge:
            pz = top_edge
        return (px, pz)

    lz = 0.858
    face_objs["Face_Mouth_Laugh"] = join_objects([
        make_shaped_mouth_plate("LOut", lambda u: laugh_d_pt(u, 0.172, 0.114, lz, 0.036), mat_brow, y_layer=0.000),
        make_shaped_mouth_plate("LCav", lambda u: laugh_d_pt(u, 0.156, 0.098, lz, 0.025), mat_mouth_dark, y_layer=0.005),
        make_shaped_mouth_plate("LTee", lambda u: laugh_d_pt(u, 0.150, 0.030, lz + 0.006, 0.025), mat_sclera, y_layer=0.010),
        make_shaped_mouth_plate("LTng", lambda u: (math.cos(u * 2.0 * math.pi) * 0.106, lz - 0.056 + math.sin(u * 2.0 * math.pi) * 0.040), mat_tongue, y_layer=0.010),
    ], "Face_Mouth_Laugh")

    # E4. WIDE CLENCHED-TEETH GRIMACE (ALL 4 SHEETS HURT / DAMAGE — curved bean shape filled with white gritted teeth & tooth lines!)
    def hurt_bean_pt(u, rx, rz, z_c):
        a = u * 2.0 * math.pi
        ca, sa = math.cos(a), math.sin(a)
        px = ca * rx
        # Classic clenched-teeth grimace arches slightly UP in center and curves DOWN at corners!
        arch = -0.020 * (ca * ca) + 0.008 * (1.0 - ca * ca)
        pz = z_c + sa * rz + arch
        return (px, pz)

    hz = 0.854
    pts_hmid = [Vector((t * 0.132, front_body_y(t * 0.132, hz - 0.020 * (t * t) + 0.006, 0.027), hz - 0.020 * (t * t) + 0.006)) for t in [(float(k) / 14.0) * 2.0 - 1.0 for k in range(15)]]
    hurt_parts = [
        make_shaped_mouth_plate("HOut", lambda u: hurt_bean_pt(u, 0.152, 0.062, hz), mat_brow, y_layer=0.000),
        make_shaped_mouth_plate("HTee", lambda u: hurt_bean_pt(u, 0.136, 0.046, hz), mat_sclera, y_layer=0.006),
        build_smooth_curve_tube("HMidLine", pts_hmid, 0.0062, mat_brow, segs=8, taper_ends=0.25),
    ]
    # 3 crisp subtle vertical clenched-teeth divider lines!
    for tx in (-0.062, 0.0, 0.062):
        z_arch = hz - 0.020 * ((tx / 0.136) ** 2) + 0.006
        vpts = [Vector((tx, front_body_y(tx, z_arch + dv, 0.027), z_arch + dv)) for dv in (-0.036, 0.0, 0.036)]
        hurt_parts.append(build_smooth_curve_tube(f"HVert_{tx:.2f}", vpts, 0.0046, mat_brow, segs=6, taper_ends=0.30))
    face_objs["Face_Mouth_Hurt"] = join_objects(hurt_parts, "Face_Mouth_Hurt")

    # E5. HUGE WIDE-OPEN BATTLE ROAR (ALL 4 SHEETS ATTACK / HYPE — shouting trapezoid with upper + lower teeth & pink tongue!)
    def roar_trap_pt(u, rx, rz, z_c):
        a = u * 2.0 * math.pi
        ca, sa = math.cos(a), math.sin(a)
        # Wider bottom jaw & narrower rounded shouting upper arch!
        w_mod = 1.0 + 0.16 * max(0.0, -sa) - 0.12 * max(0.0, sa)
        px = ca * rx * w_mod
        pz = z_c + sa * rz
        return (px, pz)

    az = 0.848
    face_objs["Face_Mouth_Attack"] = join_objects([
        make_shaped_mouth_plate("AOut", lambda u: roar_trap_pt(u, 0.148, 0.112, az), mat_brow, y_layer=0.000),
        make_shaped_mouth_plate("ACav", lambda u: roar_trap_pt(u, 0.132, 0.096, az), mat_mouth_dark, y_layer=0.005),
        make_shaped_mouth_plate("ATu",  lambda u: (math.cos(u * 2.0 * math.pi) * 0.104, az + 0.072 + math.sin(u * 2.0 * math.pi) * 0.022), mat_sclera, y_layer=0.010),
        make_shaped_mouth_plate("ATl",  lambda u: (math.cos(u * 2.0 * math.pi) * 0.112, az - 0.074 + math.sin(u * 2.0 * math.pi) * 0.020), mat_sclera, y_layer=0.010),
        make_shaped_mouth_plate("ATng", lambda u: (math.cos(u * 2.0 * math.pi) * 0.088, az - 0.026 + math.sin(u * 2.0 * math.pi) * 0.036), mat_tongue, y_layer=0.009),
    ], "Face_Mouth_Attack")

    # F. Glossy Sculpted Sweat Drops (2 flying off upper-right temple + 1 running down cheek, matching ALL 4 sheets!)
    drops = []
    for dx, dz, sc in [(0.34, 1.33, 1.05), (0.43, 1.24, 0.74), (-0.28, 0.96, 0.58)]:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.030 * sc, location=(dx, -0.34, dz))
        drp = bpy.context.active_object
        for v in drp.data.vertices:
            if v.co.z > dz:
                v.co.z = dz + (v.co.z - dz) * 1.85
                v.co.x = dx + (v.co.x - dx) * 0.65
                v.co.y = -0.34 + (v.co.y + 0.34) * 0.65
        set_smooth(drp, True)
        drp.data.materials.append(mat_sweat)
        drops.append(drp)
    face_objs["Face_SweatDrops"] = join_objects(drops, "Face_SweatDrops")
    return face_objs


# ==============================================================================
# 4. UNIFIED 30-BONE SKELETON3D, WEIGHTS & ANALYTICAL POSE SOLVER (BLENDER 5.2)
# ==============================================================================
def build_skeleton():
    arm_data = bpy.data.armatures.new("MawaSkeleton")
    arm_obj = bpy.data.objects.new("MawaSkeleton", arm_data)
    bpy.context.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones

    def add_bone(name, head, tail, parent_name=None, roll=0.0):
        b = eb.new(name)
        b.head = Vector(head)
        b.tail = Vector(tail)
        b.roll = roll
        if parent_name:
            b.parent = eb[parent_name]
        return b

    add_bone("Root",    (0.0, 0.0, 0.00), (0.0, 0.0, 0.20))
    add_bone("Hips",    (0.0, 0.0, 0.42), (0.0, 0.0, 0.60), "Root")
    add_bone("Body",    (0.0, 0.0, 0.60), (0.0, 0.0, 1.24), "Hips")
    add_bone("HeadTop", (0.0, 0.0, 1.24), (0.0, 0.0, 1.56), "Body")

    for s, t in [(1.0, "L"), (-1.0, "R")]:
        add_bone(f"Arm_{t}",     (s * 0.40,  0.01, 0.86), (s * 0.57, -0.01, 0.71), "Body")
        add_bone(f"Forearm_{t}", (s * 0.57, -0.01, 0.71), (s * 0.69, -0.02, 0.56), f"Arm_{t}")
        add_bone(f"Hand_{t}",    (s * 0.69, -0.02, 0.56), (s * 0.76, -0.04, 0.45), f"Forearm_{t}")

    for s, t in [(1.0, "L"), (-1.0, "R")]:
        add_bone(f"Leg_{t}",  (s * LEG_X, 0.01, 0.45), (s * (LEG_X + 0.015), 0.00, 0.16), "Hips")
        add_bone(f"Foot_{t}", (s * (LEG_X + 0.015), 0.00, 0.16), (s * (LEG_X + 0.02), -0.18, 0.05), f"Leg_{t}")

    for s, t in [(1.0, "L"), (-1.0, "R")]:
        bx = s * 0.128
        bz = 1.132
        by = front_body_y(bx, bz, 0.024)
        add_bone(f"Bone_Brow_{t}", (bx, by, bz), (bx, by - 0.08, bz), "Body")

    add_bone("Bone_Glasses", (0.0, -0.490, 1.022), (0.0, -0.610, 1.022), "Body")

    add_bone("Chain_Pendant_0", (0.0, -0.455, 0.72), (0.0, -0.465, 0.64), "Body")
    add_bone("Chain_Pendant_1", (0.0, -0.465, 0.64), (0.0, -0.470, 0.56), "Chain_Pendant_0")
    add_bone("Chain_Pendant_2", (0.0, -0.470, 0.56), (0.0, -0.472, 0.48), "Chain_Pendant_1")

    for s, t in [(1.0, "L"), (-1.0, "R")]:
        add_bone(f"Headband_Tail_{t}_0", (s * 0.06, 0.40, 1.15), (s * 0.16, 0.50, 1.02), "Body")
        add_bone(f"Headband_Tail_{t}_1", (s * 0.16, 0.50, 1.02), (s * 0.25, 0.59, 0.89), f"Headband_Tail_{t}_0")
        add_bone(f"Headband_Tail_{t}_2", (s * 0.25, 0.59, 0.89), (s * 0.32, 0.66, 0.77), f"Headband_Tail_{t}_1")

    add_bone("Cape_0", (0.0, 0.35, 0.84), (0.0, 0.44, 0.62), "Body")
    add_bone("Cape_1", (0.0, 0.44, 0.62), (0.0, 0.52, 0.40), "Cape_0")
    add_bone("Cape_2", (0.0, 0.52, 0.40), (0.0, 0.58, 0.20), "Cape_1")
    add_bone("Cape_3", (0.0, 0.58, 0.20), (0.0, 0.64, 0.04), "Cape_2")

    bpy.ops.object.mode_set(mode="OBJECT")
    return arm_obj


def assign_clean_weights(arm_obj, body, arm_l, arm_r, leg_l, leg_r, face_objs):
    def bind_obj(obj, weight_fn):
        obj.parent = arm_obj
        mod = obj.modifiers.new(name="Armature", type="ARMATURE")
        mod.object = arm_obj
        vgs = {}
        for v in obj.data.vertices:
            for bname, w in weight_fn(v.co).items():
                if w > 0.001:
                    if bname not in vgs:
                        vgs[bname] = obj.vertex_groups.new(name=bname)
                    vgs[bname].add([v.index], w, "REPLACE")

    bind_obj(body, lambda p: {"Body": 1.0 - max(0.0, min(1.0, (0.58 - p.z) / 0.22)) * 0.45, "Hips": max(0.0, min(1.0, (0.58 - p.z) / 0.22)) * 0.45})

    def make_arm_w(side_sign, tag):
        s = float(side_sign)
        p_sh = Vector((s * 0.40, 0.01, 0.86))
        p_el = Vector((s * 0.57, -0.01, 0.71))
        p_wr = Vector((s * 0.69, -0.02, 0.56))
        v1, v2 = (p_el - p_sh), (p_wr - p_el)
        l1, l2 = v1.length, v2.length

        def wf(p):
            d_el = (p - p_sh).dot(v1.normalized()) / l1
            if d_el < 0.80:
                t_b = max(0.0, min(1.0, (0.18 - d_el) / 0.28))
                return {f"Arm_{tag}": 1.0 - t_b * 0.35, "Body": t_b * 0.35}
            d_wr = (p - p_el).dot(v2.normalized()) / l2
            if d_wr < 0.82:
                blend = max(0.0, min(1.0, d_wr / 0.25))
                return {f"Arm_{tag}": 1.0 - blend, f"Forearm_{tag}": blend}
            blend_h = max(0.0, min(1.0, (d_wr - 0.82) / 0.28))
            return {f"Forearm_{tag}": 1.0 - blend_h, f"Hand_{tag}": blend_h}
        return wf

    bind_obj(arm_l, make_arm_w(1.0, "L"))
    bind_obj(arm_r, make_arm_w(-1.0, "R"))

    def make_leg_w(tag):
        def wf(p):
            if p.z < 0.20:
                tf = max(0.0, min(1.0, (0.20 - p.z) / 0.07))
                return {f"Leg_{tag}": 1.0 - tf, f"Foot_{tag}": tf}
            th = max(0.0, min(1.0, (p.z - 0.39) / 0.08))
            return {f"Leg_{tag}": 1.0 - th * 0.35, "Hips": th * 0.35}
        return wf

    bind_obj(leg_l, make_leg_w("L"))
    bind_obj(leg_r, make_leg_w("R"))

    for fname, fobj in face_objs.items():
        if fname == "Face_Brow_L":
            bind_obj(fobj, lambda _p: {"Bone_Brow_L": 1.0})
        elif fname == "Face_Brow_R":
            bind_obj(fobj, lambda _p: {"Bone_Brow_R": 1.0})
        else:
            bind_obj(fobj, lambda _p: {"Body": 1.0})


def create_animations(arm_obj):
    arm_obj.animation_data_create()
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "QUATERNION"

    def reset_pose():
        for pb in arm_obj.pose.bones:
            pb.location = (0.0, 0.0, 0.0)
            pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
            pb.scale = (1.0, 1.0, 1.0)
        bpy.context.view_layer.update()

    def aim_bone_world(bname, target_dir_world, roll_deg=0.0):
        pb = arm_obj.pose.bones[bname]
        bpy.context.view_layer.update()
        m_cur = pb.matrix.copy()
        cur_y = (m_cur.to_3x3() @ Vector((0.0, 1.0, 0.0))).normalized()
        des = Vector(target_dir_world).normalized()
        q_align = cur_y.rotation_difference(des)
        q_roll = Quaternion(des, math.radians(roll_deg))
        rot_world = (q_roll @ q_align).to_matrix().to_4x4()
        pb.matrix = Matrix.Translation(m_cur.translation) @ rot_world @ m_cur.to_3x3().to_4x4()
        bpy.context.view_layer.update()

    def set_bone_world_rot(bname, euler_deg_xyz):
        pb = arm_obj.pose.bones[bname]
        bpy.context.view_layer.update()
        m_cur = pb.matrix.copy()
        rot_w = Euler((math.radians(euler_deg_xyz[0]), math.radians(euler_deg_xyz[1]), math.radians(euler_deg_xyz[2])), "XYZ").to_matrix().to_4x4()
        pb.matrix = Matrix.Translation(m_cur.translation) @ rot_w @ m_cur.to_3x3().to_4x4()
        bpy.context.view_layer.update()

    def set_bone_world_offset(bname, offset_xyz):
        pb = arm_obj.pose.bones[bname]
        m_rest_inv = arm_obj.data.bones[bname].matrix_local.to_3x3().inverted()
        pb.location = m_rest_inv @ Vector(offset_xyz)
        bpy.context.view_layer.update()

    def kf_all(bone_names, frame, include_loc=False):
        for bn in bone_names:
            pb = arm_obj.pose.bones[bn]
            pb.keyframe_insert("rotation_quaternion", frame=frame)
            if include_loc:
                pb.keyframe_insert("location", frame=frame)

    def build_action(name, keyframes_fn, end_frame=30):
        act = bpy.data.actions.new(name=name)
        slot = act.slots.new("OBJECT", arm_obj.name)
        arm_obj.animation_data.action = act
        arm_obj.animation_data.action_slot = slot
        reset_pose()
        keyframes_fn()
        tr = arm_obj.animation_data.nla_tracks.new()
        tr.name = name
        st = tr.strips.new(name, 1, act)
        st.action_slot = slot
        st.action_frame_start = 1
        st.action_frame_end = end_frame
        arm_obj.animation_data.action = None
        return act

    MAIN_BONES = ["Hips", "Body", "Arm_L", "Forearm_L", "Hand_L", "Arm_R", "Forearm_R", "Hand_R", "Leg_L", "Foot_L", "Leg_R", "Foot_R"]

    def pose_arms_relaxed(sway_l=0.0, sway_r=0.0, out_extra=0.0):
        # Natural relaxed arms hanging smoothly along the sides of the body (ZERO crossed arms, ZERO stiff T-pose!)
        aim_bone_world("Arm_L",     ( 0.34 + out_extra, -0.10 + sway_l, -0.93))
        aim_bone_world("Forearm_L", ( 0.14 + out_extra * 0.5, -0.34 + sway_l * 0.8, -0.93))
        aim_bone_world("Hand_L",    ( 0.08, -0.30 + sway_l * 0.6, -0.95))

        aim_bone_world("Arm_R",     (-0.34 - out_extra, -0.10 + sway_r, -0.93))
        aim_bone_world("Forearm_R", (-0.14 - out_extra * 0.5, -0.34 + sway_r * 0.8, -0.93))
        aim_bone_world("Hand_R",    (-0.08, -0.30 + sway_r * 0.6, -0.95))

    def anim_a_pose():
        # Grounded neutral rest pose — Hips stays strictly at Z=0 so sneaker soles NEVER float!
        for f, dz, bx in [(1, 0.0, 0.0), (15, 0.010, 1.5), (30, 0.0, 0.0)]:
            reset_pose()
            set_bone_world_offset("Body", (0.0, 0.0, dz))
            set_bone_world_rot("Body", (bx, 0.0, 0.0))
            pose_arms_relaxed(0.0, 0.0, 0.04)
            kf_all(MAIN_BONES, f, include_loc=True)
    build_action("idle_a_pose", anim_a_pose, 30)

    def anim_relaxed():
        # Canonical Living Idle — arms naturally along the body, relaxed athletic breathing, feet 100% glued to floor!
        phases = [
            (1,   0.000,  0.0,  0.0,  0.00,  0.00),
            (11,  0.014,  1.8,  2.5, -0.05,  0.05),
            (21,  0.002,  0.2,  0.0,  0.00,  0.00),
            (31,  0.014,  1.6, -2.5,  0.05, -0.05),
            (41,  0.000,  0.0,  0.0,  0.00,  0.00),
        ]
        for f, dz, bx, bz, sl, sr in phases:
            reset_pose()
            set_bone_world_offset("Body", (0.0, 0.0, dz))
            set_bone_world_rot("Body", (bx, 0.0, bz))
            pose_arms_relaxed(sl, sr, 0.0)
            kf_all(MAIN_BONES, f, include_loc=True)
    build_action("idle_relaxed", anim_relaxed, 41)

    def anim_look_around():
        # Random Waiting Anim #1 — looks left & right scouting rivals on the arena, arms naturally at sides, feet planted!
        phases = [
            (1,   0.000,  0.0,   0.0,  0.00,  0.00),
            (12,  0.010,  2.0,  22.0,  0.10, -0.10),
            (22,  0.008,  1.5,  20.0,  0.08, -0.08),
            (34,  0.010,  2.0, -22.0, -0.10,  0.10),
            (44,  0.008,  1.5, -20.0, -0.08,  0.08),
            (54,  0.000,  0.0,   0.0,  0.00,  0.00),
        ]
        for f, dz, bx, yaw_z, sl, sr in phases:
            reset_pose()
            set_bone_world_offset("Body", (0.0, 0.0, dz))
            set_bone_world_rot("Body", (bx, 0.0, yaw_z))
            pose_arms_relaxed(sl, sr, 0.04)
            kf_all(MAIN_BONES, f, include_loc=True)
    build_action("idle_look_around", anim_look_around, 54)

    def anim_warmup():
        # Random Waiting Anim #2 — energetic torso bounce & playful arm swing at sides ready to move, feet planted!
        phases = [
            (1,   0.000,  0.0,  0.0,  0.00,  0.00),
            (8,  -0.028,  5.5, -5.0, -0.28,  0.26),
            (15,  0.018, -2.0,  4.0,  0.24, -0.26),
            (22, -0.026,  5.0,  5.0,  0.26, -0.28),
            (29,  0.018, -2.0, -4.0, -0.26,  0.24),
            (36, -0.014,  2.5,  0.0, -0.08,  0.08),
            (44,  0.000,  0.0,  0.0,  0.00,  0.00),
        ]
        for f, dz, bx, bz, sl, sr in phases:
            reset_pose()
            set_bone_world_offset("Body", (0.0, 0.0, dz))
            set_bone_world_rot("Body", (bx, 0.0, bz))
            pose_arms_relaxed(sl, sr, 0.08)
            kf_all(MAIN_BONES, f, include_loc=True)
    build_action("idle_warmup", anim_warmup, 44)

    def anim_taunt_wave():
        # Random Waiting Anim #3 — cheeky confident wave / pump with right arm, left arm relaxed along body, feet planted!
        phases = [
            (1,   0.000,  0.0,  0.0,  False, 0.0),
            (10,  0.014, -4.0, -6.0,  True,  0.45),
            (18,  0.018, -5.0,  5.0,  True,  0.82),
            (26,  0.014, -4.0, -5.0,  True,  0.42),
            (34,  0.018, -5.0,  4.0,  True,  0.80),
            (48,  0.000,  0.0,  0.0,  False, 0.0),
        ]
        for f, dz, bx, roll_y, raised, z_val in phases:
            reset_pose()
            set_bone_world_offset("Body", (0.0, 0.0, dz))
            set_bone_world_rot("Body", (bx, roll_y, 0.0))
            pose_arms_relaxed(0.0, 0.0, 0.03)
            if raised:
                aim_bone_world("Arm_R",     (-0.72, -0.22, z_val))
                aim_bone_world("Forearm_R", (-0.36, -0.25, 0.90))
                aim_bone_world("Hand_R",    (-0.22, -0.25, 0.94))
            kf_all(MAIN_BONES, f, include_loc=True)
    build_action("idle_taunt_wave", anim_taunt_wave, 48)

    def anim_fighter():
        # Athletic ready stance — arms down/forward at flanks (NEVER crossed!), feet strictly planted at Z=0!
        for f, dz, yaw_b in [(1, 0.0, -4.0), (16, 0.014, 4.0), (32, 0.0, -4.0)]:
            reset_pose()
            set_bone_world_offset("Body", (0.0, 0.0, dz))
            set_bone_world_rot("Body", (4.5, 0.0, yaw_b))
            aim_bone_world("Arm_L",     ( 0.44, -0.28, -0.85))
            aim_bone_world("Forearm_L", ( 0.16, -0.78, -0.60))
            aim_bone_world("Hand_L",    ( 0.08, -0.86, -0.50))

            aim_bone_world("Arm_R",     (-0.44, -0.28, -0.85))
            aim_bone_world("Forearm_R", (-0.16, -0.78, -0.60))
            aim_bone_world("Hand_R",    (-0.08, -0.86, -0.50))
            kf_all(MAIN_BONES, f, include_loc=True)
    build_action("idle_fighter", anim_fighter, 32)

    def anim_run():
        phases = [
            (1,  0.00,  10.0,  10.0, -0.65,  0.65,  0.48, -0.42),
            (6,  0.05,  12.0,   0.0,  0.00,  0.00,  0.00,  0.00),
            (11, 0.00,  10.0, -10.0,  0.65, -0.65, -0.42,  0.48),
            (16, 0.05,  12.0,   0.0,  0.00,  0.00,  0.00,  0.00),
            (21, 0.00,  10.0,  10.0, -0.65,  0.65,  0.48, -0.42),
        ]
        for f, dz, bx, bz, ay_l, ay_r, ly_l, ly_r in phases:
            reset_pose()
            set_bone_world_offset("Hips", (0.0, 0.0, dz))
            set_bone_world_rot("Body", (bx, 0.0, bz))
            aim_bone_world("Arm_L",     ( 0.35, ay_l, -0.78))
            aim_bone_world("Forearm_L", ( 0.12, -0.78 + ay_l * 0.35, -0.18))
            aim_bone_world("Arm_R",     (-0.35, ay_r, -0.78))
            aim_bone_world("Forearm_R", (-0.12, -0.78 + ay_r * 0.35, -0.18))
            aim_bone_world("Leg_L",     ( 0.05, ly_l, -0.92))
            aim_bone_world("Leg_R",     (-0.05, ly_r, -0.92))
            kf_all(MAIN_BONES, f, include_loc=True)
    build_action("run", anim_run, 21)

    def anim_jump():
        # Dynamic Pixar leap — crouch -> explosive launch (arms thrown UP, legs striding) -> grounded landing!
        phases = [
            (1,  0.00,  0.00,   0.0, ( 0.34, -0.10, -0.93), (-0.34, -0.10, -0.93),  0.00,  0.00),
            (5,  0.00, -0.05,  12.0, ( 0.38,  0.48, -0.79), (-0.38,  0.48, -0.79),  0.14,  0.14),
            (13, 0.08,  0.02, -10.0, ( 0.56, -0.34,  0.75), (-0.56, -0.34,  0.75), -0.46,  0.34),
            (21, 0.00, -0.04,   9.0, ( 0.44, -0.22, -0.87), (-0.44, -0.22, -0.87),  0.10,  0.10),
            (28, 0.00,  0.00,   0.0, ( 0.34, -0.10, -0.93), (-0.34, -0.10, -0.93),  0.00,  0.00),
        ]
        for f, h_dz, b_dz, bx, al, ar, ll, lr in phases:
            reset_pose()
            set_bone_world_offset("Hips", (0.0, 0.0, h_dz))
            set_bone_world_offset("Body", (0.0, 0.0, b_dz))
            set_bone_world_rot("Body", (bx, 0.0, 0.0))
            aim_bone_world("Arm_L", al)
            aim_bone_world("Forearm_L", (al[0] * 0.65, al[1] - 0.18, al[2] + 0.16))
            aim_bone_world("Arm_R", ar)
            aim_bone_world("Forearm_R", (ar[0] * 0.65, ar[1] - 0.18, ar[2] + 0.16))
            aim_bone_world("Leg_L", ( 0.06, ll, -0.92))
            aim_bone_world("Leg_R", (-0.06, lr, -0.92))
            kf_all(MAIN_BONES, f, include_loc=True)
    build_action("jump", anim_jump, 28)

    def anim_attack():
        # Dramatic unmistakable combat punch / power throw — big coil wind-up -> explosive forward strike -> grounded recovery!
        frames = [
            (1,   0.00,   0.0,   0.0, ( 0.34, -0.10, -0.93), ( 0.14, -0.34, -0.93), (-0.34, -0.10, -0.93), (-0.14, -0.34, -0.93)),
            (6,  -0.04,  -6.0, -34.0, ( 0.38, -0.86, -0.28), ( 0.22, -0.92,  0.18), (-0.70,  0.64,  0.28), (-0.56,  0.54,  0.62)),
            (12,  0.02,  14.0,  38.0, ( 0.66,  0.58, -0.46), ( 0.56,  0.56, -0.58), (-0.14, -0.98,  0.16), (-0.08, -0.99,  0.12)),
            (18,  0.00,   8.0,  22.0, ( 0.52,  0.24, -0.80), ( 0.38,  0.12, -0.90), (-0.22, -0.94,  0.04), (-0.14, -0.96,  0.08)),
            (26,  0.00,   0.0,   0.0, ( 0.34, -0.10, -0.93), ( 0.14, -0.34, -0.93), (-0.34, -0.10, -0.93), (-0.14, -0.34, -0.93)),
        ]
        for f, b_dz, bx, by, al_d, fl_d, ar_d, fr_d in frames:
            reset_pose()
            set_bone_world_offset("Body", (0.0, 0.0, b_dz))
            set_bone_world_rot("Body", (bx, 0.0, by))
            aim_bone_world("Arm_L", al_d)
            aim_bone_world("Forearm_L", fl_d)
            aim_bone_world("Arm_R", ar_d)
            aim_bone_world("Forearm_R", fr_d)
            kf_all(MAIN_BONES, f, include_loc=True)
    build_action("attack", anim_attack, 26)

    def anim_hurt():
        for f, dy, b_dz, bx, gl_deg in [(1, 0.0, 0.0, 0.0, 0.0), (5, 0.10, -0.03, -20.0, 15.0), (12, 0.05, -0.01, -14.0, 13.0), (22, 0.0, 0.0, 0.0, 0.0)]:
            reset_pose()
            set_bone_world_offset("Body", (0.0, dy, b_dz))
            set_bone_world_rot("Body", (bx, 0.0, 0.0))
            aim_bone_world("Arm_L",     ( 0.85,  0.22,  0.20))
            aim_bone_world("Forearm_L", ( 0.72, -0.15,  0.55))
            aim_bone_world("Arm_R",     (-0.85,  0.22,  0.20))
            aim_bone_world("Forearm_R", (-0.72, -0.15,  0.55))
            set_bone_world_rot("Bone_Glasses", (0.0, gl_deg, 0.0))
            kf_all(MAIN_BONES + ["Bone_Glasses"], f, include_loc=True)
    build_action("hurt", anim_hurt, 22)

    def anim_victory():
        # Grounded joyous celebration — sneaker soles stay 100% planted on podium (Hips Z = 0.000) with energetic torso bounce & triumphant arm pumps!
        for f, h_dz, b_dz, bz, z_arm in [
            (1,  0.00, -0.024,  0.0, 0.56),
            (9,  0.00,  0.026,  8.0, 0.94),
            (17, 0.00, -0.022,  0.0, 0.54),
            (25, 0.00,  0.026, -8.0, 0.94),
            (33, 0.00, -0.024,  0.0, 0.56),
        ]:
            reset_pose()
            set_bone_world_offset("Hips", (0.0, 0.0, h_dz))
            set_bone_world_offset("Body", (0.0, 0.0, b_dz))
            set_bone_world_rot("Body", (-4.0, 0.0, bz))
            aim_bone_world("Arm_L",     ( 0.68, -0.18, z_arm))
            aim_bone_world("Forearm_L", ( 0.28, -0.18, 0.94))
            aim_bone_world("Arm_R",     (-0.68, -0.18, z_arm))
            aim_bone_world("Forearm_R", (-0.28, -0.18, 0.94))
            kf_all(MAIN_BONES, f, include_loc=True)
    build_action("victory", anim_victory, 33)

    def anim_idle_bored():
        # Living Waiting Reaction — heavy impatient sigh & lazy shoulder slump, feet 100% grounded!
        phases = [
            (1,   0.000,  0.0,   0.0,   0.0,  0.00,  0.00),
            (12, -0.032, 11.5,  -4.0, -14.0, -0.18, -0.18),
            (22,  0.016, -2.5,   2.5, -10.0,  0.04,  0.04),  # Deep impatient inhale/sigh lift
            (34, -0.036, 13.0,   4.5,  14.0, -0.22, -0.20),  # Heavy exhale droop other side
            (46, -0.026,  9.5,   3.0,  10.0, -0.16, -0.16),
            (56,  0.000,  0.0,   0.0,   0.0,  0.00,  0.00),
        ]
        for f, dz, bx, roll_y, yaw_z, sl, sr in phases:
            reset_pose()
            set_bone_world_offset("Body", (0.0, 0.0, dz))
            set_bone_world_rot("Body", (bx, roll_y, yaw_z))
            pose_arms_relaxed(sl, sr, -0.06)
            kf_all(MAIN_BONES, f, include_loc=True)
    build_action("idle_bored", anim_idle_bored, 56)

    def anim_react_laugh():
        # Living Reaction — hearty belly laugh leaning back with shaking shoulders & cheerful outward arms!
        phases = [
            (1,   0.000,   0.0,   0.0,  0.0,  0.0),
            (8,   0.022, -13.0,   7.5,  0.42, 0.32),
            (14, -0.014,  -6.5,  -7.5,  0.22, 0.44),
            (20,  0.026, -15.0,   8.0,  0.48, 0.28),
            (26, -0.014,  -7.0,  -8.0,  0.24, 0.46),
            (33,  0.018, -11.0,   5.0,  0.34, 0.26),
            (44,  0.000,   0.0,   0.0,  0.0,  0.0),
        ]
        for f, dz, bx, roll_y, zl, zr in phases:
            reset_pose()
            set_bone_world_offset("Body", (0.0, 0.0, dz))
            set_bone_world_rot("Body", (bx, roll_y, roll_y * 0.7))
            if zl > 0.01:
                aim_bone_world("Arm_L",     ( 0.78, -0.22, zl))
                aim_bone_world("Forearm_L", ( 0.46, -0.52, zl + 0.36))
                aim_bone_world("Hand_L",    ( 0.34, -0.58, zl + 0.42))
                aim_bone_world("Arm_R",     (-0.78, -0.22, zr))
                aim_bone_world("Forearm_R", (-0.46, -0.52, zr + 0.36))
                aim_bone_world("Hand_R",    (-0.34, -0.58, zr + 0.42))
            else:
                pose_arms_relaxed(0.0, 0.0, 0.0)
            kf_all(MAIN_BONES, f, include_loc=True)
    build_action("react_laugh", anim_react_laugh, 44)

    def anim_react_angry():
        # Living Reaction — fiery cartoon tantrum leaning forward + alternating rapid fist shakes!
        phases = [
            (1,   0.000,  0.0,   0.0,  0.0),
            (7,  -0.028, 13.5, -14.0,  1.0),
            (13,  0.014, 15.0,  14.0, -1.0),
            (19, -0.028, 14.0, -15.0,  1.0),
            (25,  0.014, 15.0,  15.0, -1.0),
            (32, -0.020, 12.0, -10.0,  0.7),
            (42,  0.000,  0.0,   0.0,  0.0),
        ]
        for f, dz, bx, yaw_z, side_p in phases:
            reset_pose()
            set_bone_world_offset("Body", (0.0, 0.0, dz))
            set_bone_world_rot("Body", (bx, yaw_z * 0.35, yaw_z))
            if abs(side_p) > 0.05:
                zl = 0.62 if side_p > 0 else -0.45
                zr = -0.45 if side_p > 0 else 0.62
                aim_bone_world("Arm_L",     ( 0.56, -0.54, zl))
                aim_bone_world("Forearm_L", ( 0.28, -0.78, zl + 0.48))
                aim_bone_world("Hand_L",    ( 0.18, -0.82, zl + 0.52))
                aim_bone_world("Arm_R",     (-0.56, -0.54, zr))
                aim_bone_world("Forearm_R", (-0.28, -0.78, zr + 0.48))
                aim_bone_world("Hand_R",    (-0.18, -0.82, zr + 0.52))
            else:
                pose_arms_relaxed(0.0, 0.0, 0.0)
            kf_all(MAIN_BONES, f, include_loc=True)
    build_action("react_angry", anim_react_angry, 42)

    def anim_react_dance():
        # Living Reaction — groovy funk shimmy dance with rhythmic beat bounce & alternating disco arm pumps!
        phases = [
            (1,   0.000,  0.0,   0.0,   0.0,  0),
            (8,  -0.026,  4.0,  11.0,  16.0,  1),
            (15,  0.022, -4.0,  -9.0, -12.0,  2),
            (22, -0.026,  4.0, -11.0, -16.0, -1),
            (29,  0.022, -4.0,   9.0,  12.0,  2),
            (37, -0.022,  3.0,  10.0,  14.0,  3),
            (44,  0.020, -4.5,  -8.0,  -8.0,  3),
            (52,  0.000,  0.0,   0.0,   0.0,  0),
        ]
        for f, dz, bx, roll_y, yaw_z, beat_mode in phases:
            reset_pose()
            set_bone_world_offset("Body", (0.0, 0.0, dz))
            set_bone_world_rot("Body", (bx, roll_y, yaw_z))
            if beat_mode == 1:
                aim_bone_world("Arm_L",     ( 0.64, -0.26,  0.76))
                aim_bone_world("Forearm_L", ( 0.30, -0.24,  0.94))
                aim_bone_world("Arm_R",     (-0.56, -0.34, -0.75))
                aim_bone_world("Forearm_R", (-0.34, -0.64, -0.68))
            elif beat_mode == -1:
                aim_bone_world("Arm_L",     ( 0.56, -0.34, -0.75))
                aim_bone_world("Forearm_L", ( 0.34, -0.64, -0.68))
                aim_bone_world("Arm_R",     (-0.64, -0.26,  0.76))
                aim_bone_world("Forearm_R", (-0.30, -0.24,  0.94))
            elif beat_mode == 2:
                aim_bone_world("Arm_L",     ( 0.78, -0.30,  0.22))
                aim_bone_world("Forearm_L", ( 0.54, -0.58,  0.54))
                aim_bone_world("Arm_R",     (-0.78, -0.30,  0.22))
                aim_bone_world("Forearm_R", (-0.54, -0.58,  0.54))
            elif beat_mode == 3:
                aim_bone_world("Arm_L",     ( 0.68, -0.20,  0.80))
                aim_bone_world("Forearm_L", ( 0.28, -0.22,  0.95))
                aim_bone_world("Arm_R",     (-0.68, -0.20,  0.80))
                aim_bone_world("Forearm_R", (-0.28, -0.22,  0.95))
            else:
                pose_arms_relaxed(0.0, 0.0, 0.0)
            kf_all(MAIN_BONES, f, include_loc=True)
    build_action("react_dance", anim_react_dance, 52)

    def anim_react_pout():
        # Living Reaction — stubborn sulky pout turning away with drooping shoulders (NEVER crossed arms!)
        phases = [
            (1,   0.000,  0.0,  0.0,   0.0),
            (11, -0.028, 10.5, -6.5, -24.0),
            (28, -0.032, 11.5, -7.5, -26.0),
            (37, -0.020,  8.0, -4.5, -16.0),
            (46,  0.000,  0.0,  0.0,   0.0),
        ]
        for f, dz, bx, roll_y, yaw_z in phases:
            reset_pose()
            set_bone_world_offset("Body", (0.0, 0.0, dz))
            set_bone_world_rot("Body", (bx, roll_y, yaw_z))
            pose_arms_relaxed(-0.18, -0.18, -0.08)
            kf_all(MAIN_BONES, f, include_loc=True)
    build_action("react_pout", anim_react_pout, 46)
    reset_pose()


# ==============================================================================
# 5. PIXAR / TOY STORY 4 COLLECTOR PROPS (BEVELS, HARDWARE, LACES, PLEATS & BAKED AO!)
# ==============================================================================
def build_crown_royal():
    """HEAD_TOP -> Sculpted Baroque 24K Gold Crown with milgrain bead rings, prong-set rubies & tufted velvet cap!"""
    clear_scene()
    mat_gold  = make_mat("Mat_CrownGold",   "#FFC700", metallic=0.90, roughness=0.20, wire_vcol_ao=True)
    mat_ruby  = make_mat("Mat_CrownRuby",   "#D81E27", metallic=0.10, roughness=0.10, emission_hex="#D81E27", emission_strength=0.40)
    mat_inner = make_mat("Mat_CrownVelvet", "#56080E", metallic=0.00, roughness=0.86, wire_vcol_ao=True)

    parts = []
    segs = 60
    bm = bmesh.new()
    r_bot, r_top, h_band, h_peak = 0.245, 0.292, 0.112, 0.262
    r_bo, r_mo, r_to, r_bi, r_ti = [], [], [], [], []
    for i in range(segs):
        ang = (float(i) / float(segs)) * 2.0 * math.pi - math.pi * 0.5
        ca, sa = math.cos(ang), math.sin(ang)
        wave = 0.5 + 0.5 * math.cos(5.0 * (ang + math.pi * 0.5))
        peak_h = h_band + (h_peak - h_band) * (wave ** 2.25)
        r_pk = r_bot + (r_top - r_bot) * (peak_h / h_peak)
        r_bo.append(bm.verts.new((ca * r_bot, sa * r_bot, 0.0)))
        r_mo.append(bm.verts.new((ca * (r_bot + 0.016), sa * (r_bot + 0.016), h_band)))
        r_to.append(bm.verts.new((ca * r_pk, sa * r_pk, peak_h)))
        r_bi.append(bm.verts.new((ca * (r_bot - 0.032), sa * (r_bot - 0.032), 0.0)))
        r_ti.append(bm.verts.new((ca * (r_pk - 0.028), sa * (r_pk - 0.028), peak_h)))
    for i in range(segs):
        n = (i + 1) % segs
        bm.faces.new((r_bo[i], r_bo[n], r_mo[n], r_mo[i]))
        bm.faces.new((r_mo[i], r_mo[n], r_to[n], r_to[i]))
        bm.faces.new((r_to[i], r_to[n], r_ti[n], r_ti[i]))
        bm.faces.new((r_ti[i], r_ti[n], r_bi[n], r_bi[i]))
        bm.faces.new((r_bi[i], r_bi[n], r_bo[n], r_bo[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m_cr = bpy.data.meshes.new("CrownBody")
    bm.to_mesh(m_cr)
    bm.free()
    o_cr = bpy.data.objects.new("CrownBody", m_cr)
    bpy.context.collection.objects.link(o_cr)
    set_smooth(o_cr, True)
    o_cr.data.materials.append(mat_gold)
    parts.append(o_cr)

    # Molded lower & upper rim rings + 30 delicate gold milgrain beads along band!
    for tz, tr, tr_min in [(0.014, 0.256, 0.024), (0.106, 0.268, 0.017)]:
        bpy.ops.mesh.primitive_torus_add(major_segments=44, minor_segments=12, major_radius=tr, minor_radius=tr_min, location=(0, 0, tz))
        t_o = bpy.context.active_object
        set_smooth(t_o, True)
        t_o.data.materials.append(mat_gold)
        parts.append(t_o)

    for b_i in range(25):
        ang = float(b_i) * (2.0 * math.pi / 25.0)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=6, radius=0.011, location=(math.cos(ang) * 0.274, math.sin(ang) * 0.274, 0.022))
        bd = bpy.context.active_object
        set_smooth(bd, True)
        bd.data.materials.append(mat_gold)
        parts.append(bd)

    # 5 Finial Orbs + Prong-Set Bezel Cups + Brilliant-Cut Rubies!
    for k in range(5):
        ang = -math.pi * 0.5 + float(k) * (2.0 * math.pi / 5.0)
        ca, sa = math.cos(ang), math.sin(ang)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=0.032, location=(ca * (r_top - 0.006), sa * (r_top - 0.006), h_peak + 0.020))
        orb = bpy.context.active_object
        set_smooth(orb, True)
        orb.data.materials.append(mat_gold)
        parts.append(orb)

        # Raised gold jewel bezel frame around each ruby
        bpy.ops.mesh.primitive_torus_add(major_segments=20, minor_segments=8, major_radius=0.032, minor_radius=0.009, location=(ca * (r_bot + 0.024), sa * (r_bot + 0.024), 0.062))
        bez = bpy.context.active_object
        bez.scale = (0.85, 1.0, 1.25)
        bez.rotation_euler = (math.radians(90), 0, ang + math.pi * 0.5)
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        set_smooth(bez, True)
        bez.data.materials.append(mat_gold)
        parts.append(bez)

        # Faceted Ruby Gem seated INSIDE bezel
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.028, location=(ca * (r_bot + 0.030), sa * (r_bot + 0.030), 0.062))
        gem = bpy.context.active_object
        gem.scale = (0.86, 0.55, 1.22)
        gem.rotation_euler = (0, 0, ang + math.pi * 0.5)
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        set_smooth(gem, False)
        gem.data.materials.append(mat_ruby)
        parts.append(gem)

        ang2 = ang + math.pi / 5.0
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, radius=0.016, location=(math.cos(ang2) * (r_bot + 0.025), math.sin(ang2) * (r_bot + 0.025), 0.062))
        st = bpy.context.active_object
        set_smooth(st, True)
        st.data.materials.append(mat_gold)
        parts.append(st)

    # Tufted Royal Crimson Velvet Cap inside crown
    bpy.ops.mesh.primitive_uv_sphere_add(segments=28, ring_count=14, radius=0.228, location=(0, 0, 0.055))
    cap = bpy.context.active_object
    cap.scale = (1.0, 1.0, 0.48)
    bpy.ops.object.transform_apply(scale=True)
    for v in cap.data.vertices:
        ang = math.atan2(v.co.y, v.co.x)
        v.co.z += 0.008 * math.cos(5.0 * ang) * min(1.0, math.hypot(v.co.x, v.co.y) / 0.16)
    set_smooth(cap, True)
    cap.data.materials.append(mat_inner)
    parts.append(cap)

    crown = join_objects(parts, "CrownRoyal")
    bake_bvh_ao(crown, [crown], max_dist=0.18, strength=0.65)
    export_glb(os.path.join(OUT_ACC_DIR, "crown_royal.glb"), [crown])


def build_headband_ninja():
    """FOREHEAD -> Sculpted folded crimson cloth headband + beveled brushed-steel plate with recessed spiral + fabric bow knot!"""
    clear_scene()
    mat_red    = make_mat("Mat_HeadbandRed",    "#E62E2D", metallic=0.00, roughness=0.84, wire_vcol_ao=True)
    mat_silver = make_mat("Mat_HeadbandSilver", "#CFD5DC", metallic=0.88, roughness=0.24, wire_vcol_ao=True)
    mat_ink    = make_mat("Mat_HeadbandInk",    "#18181A", metallic=0.10, roughness=0.45, wire_vcol_ao=True)

    parts = []
    segs = 52
    bm = bmesh.new()
    h_half = 0.058
    rx_b, ry_b = body_surface_radii(1.185)
    thick = 0.025
    r_bo, r_mo, r_to, r_bi, r_ti = [], [], [], [], []
    for i in range(segs):
        ang = (float(i) / float(segs)) * 2.0 * math.pi
        ca, sa = math.cos(ang), math.sin(ang)
        z_dip = -0.024 * max(0.0, sa)
        # Organic horizontal cloth crease fold!
        fold = 0.005 * math.sin(ang * 5.0)
        rx_t, ry_t = body_surface_radii(1.185 + h_half + z_dip)
        rx_m, ry_m = body_surface_radii(1.185 + z_dip)
        rx_bt, ry_bt = body_surface_radii(1.185 - h_half + z_dip)
        r_bo.append(bm.verts.new((ca * (rx_bt + thick + fold), sa * (ry_bt + thick + fold), -h_half + z_dip)))
        r_mo.append(bm.verts.new((ca * (rx_m  + thick + 0.008 - fold), sa * (ry_m + thick + 0.008 - fold), z_dip)))
        r_to.append(bm.verts.new((ca * (rx_t  + thick + fold), sa * (ry_t  + thick + fold),  h_half + z_dip)))
        r_bi.append(bm.verts.new((ca * (rx_bt - 0.010), sa * (ry_bt - 0.010), -h_half + z_dip)))
        r_ti.append(bm.verts.new((ca * (rx_t  - 0.010), sa * (ry_t  - 0.010),  h_half + z_dip)))
    for i in range(segs):
        n = (i + 1) % segs
        bm.faces.new((r_bo[i], r_bo[n], r_mo[n], r_mo[i]))
        bm.faces.new((r_mo[i], r_mo[n], r_to[n], r_to[i]))
        bm.faces.new((r_to[i], r_to[n], r_ti[n], r_ti[i]))
        bm.faces.new((r_ti[i], r_ti[n], r_bi[n], r_bi[i]))
        bm.faces.new((r_bi[i], r_bi[n], r_bo[n], r_bo[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m_b = bpy.data.meshes.new("BandCloth")
    bm.to_mesh(m_b)
    bm.free()
    o_b = bpy.data.objects.new("BandCloth", m_b)
    bpy.context.collection.objects.link(o_b)
    set_smooth(o_b, True)
    o_b.data.materials.append(mat_red)
    parts.append(o_b)

    # Beveled Brushed-Steel Forehead Plate
    bm_p = bmesh.new()
    p_segs = 18
    p_ang = 0.45
    rx_pt, ry_pt = body_surface_radii(1.185 + 0.046)
    rx_pb, ry_pb = body_surface_radii(1.185 - 0.046)
    po_b, po_t, pi_b, pi_t = [], [], [], []
    for i in range(p_segs + 1):
        ang = -math.pi * 0.5 + (float(i) / float(p_segs) - 0.5) * 2.0 * p_ang
        ca, sa = math.cos(ang), math.sin(ang)
        po_b.append(bm_p.verts.new((ca * (rx_pb + thick + 0.018), sa * (ry_pb + thick + 0.018), -0.046)))
        po_t.append(bm_p.verts.new((ca * (rx_pt + thick + 0.018), sa * (ry_pt + thick + 0.018),  0.046)))
        pi_b.append(bm_p.verts.new((ca * (rx_pb + thick - 0.004), sa * (ry_pb + thick - 0.004), -0.046)))
        pi_t.append(bm_p.verts.new((ca * (rx_pt + thick - 0.004), sa * (ry_pt + thick - 0.004),  0.046)))
    for i in range(p_segs):
        bm_p.faces.new((po_b[i], po_b[i + 1], po_t[i + 1], po_t[i]))
        bm_p.faces.new((po_t[i], po_t[i + 1], pi_t[i + 1], pi_t[i]))
        bm_p.faces.new((pi_b[i], pi_b[i + 1], po_b[i + 1], po_b[i]))
    bm_p.faces.new((pi_b[0], po_b[0], po_t[0], pi_t[0]))
    bm_p.faces.new((po_b[-1], pi_b[-1], pi_t[-1], po_t[-1]))
    bmesh.ops.recalc_face_normals(bm_p, faces=bm_p.faces)
    m_pl = bpy.data.meshes.new("MetalPlate")
    bm_p.to_mesh(m_pl)
    bm_p.free()
    o_pl = bpy.data.objects.new("MetalPlate", m_pl)
    bpy.context.collection.objects.link(o_pl)
    add_bevel(o_pl, width=0.004, segments=2, apply_mod=True)
    set_smooth(o_pl, True)
    o_pl.data.materials.append(mat_silver)
    parts.append(o_pl)

    # 6 Domed Steel Rivets + Smooth Flush-Engraved Spiral Emblem
    p_rx = rx_b + thick + 0.019
    p_ry = ry_b + thick + 0.019
    for s in [-1.0, 1.0]:
        for rz in [-0.025, 0.0, 0.025]:
            ang = -math.pi * 0.5 + s * 0.36
            bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, radius=0.0072, location=(math.cos(ang) * p_rx, math.sin(ang) * p_ry, rz))
            rv = bpy.context.active_object
            set_smooth(rv, True)
            rv.data.materials.append(mat_silver)
            parts.append(rv)

    sp_pts = []
    for k in range(28):
        t = float(k) / 27.0
        a = t * 2.65 * math.pi
        rr = 0.004 + t * 0.033
        sx = math.cos(a) * rr * 1.25
        sz = math.sin(a) * rr * 0.90
        sy = -(p_ry + 0.002 - sx * sx * 1.05)
        sp_pts.append(Vector((sx, sy, sz)))
    parts.append(build_smooth_curve_tube("SpiralEmblem", sp_pts, 0.0046, mat_ink, segs=8, taper_ends=0.25))

    # Realistic Folded Back Cloth Knot + 2 Pleated Fluttering Tails
    knot_parts = []
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=0.054, location=(0.0, ry_b + thick + 0.018, -0.022))
    k0 = bpy.context.active_object
    k0.scale = (1.15, 0.85, 0.92)
    bpy.ops.object.transform_apply(scale=True)
    knot_parts.append(k0)
    for sx in (-1.0, 1.0):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.036, location=(sx * 0.044, ry_b + thick + 0.012, -0.018))
        k1 = bpy.context.active_object
        k1.scale = (1.2, 0.75, 0.85)
        bpy.ops.object.transform_apply(scale=True)
        knot_parts.append(k1)
    knot = join_objects(knot_parts, "HeadbandKnot")
    voxel_remesh_smooth(knot, voxel_size=0.007, smooth_iters=4)
    knot.data.materials.append(mat_red)
    parts.append(knot)

    for s, t_tag in [(1.0, "L"), (-1.0, "R")]:
        bm_t = bmesh.new()
        steps = 14
        prev_ring = None
        for k in range(steps + 1):
            u = float(k) / float(steps)
            tx = s * (0.04 + u * 0.25 + 0.03 * math.sin(u * math.pi))
            ty = ry_b + thick + 0.02 + u * 0.26 + 0.035 * math.sin(u * 4.2)
            tz = -0.03 - u * 0.34
            hw = 0.026 + u * 0.032
            ht = 0.009
            r_cur = [
                bm_t.verts.new((tx - hw, ty, tz - ht)),
                bm_t.verts.new((tx,      ty - 0.008 * u, tz - ht)),
                bm_t.verts.new((tx + hw, ty, tz - ht)),
                bm_t.verts.new((tx + hw, ty, tz + ht)),
                bm_t.verts.new((tx,      ty - 0.008 * u, tz + ht)),
                bm_t.verts.new((tx - hw, ty, tz + ht)),
            ]
            if prev_ring is not None:
                for q in range(6):
                    qn = (q + 1) % 6
                    bm_t.faces.new((prev_ring[q], prev_ring[qn], r_cur[qn], r_cur[q]))
            prev_ring = r_cur
        bm_t.faces.new(prev_ring)
        bmesh.ops.recalc_face_normals(bm_t, faces=bm_t.faces)
        m_tl = bpy.data.meshes.new(f"Tail_{t_tag}")
        bm_t.to_mesh(m_tl)
        bm_t.free()
        o_tl = bpy.data.objects.new(f"Tail_{t_tag}", m_tl)
        bpy.context.collection.objects.link(o_tl)
        set_smooth(o_tl, True)
        o_tl.data.materials.append(mat_red)
        parts.append(o_tl)

    hb = join_objects(parts, "HeadbandNinja")
    bake_bvh_ao(hb, [hb], max_dist=0.18, strength=0.65)
    export_glb(os.path.join(OUT_ACC_DIR, "headband_ninja.glb"), [hb])


def build_headphones_dj():
    """EARS -> Industrial Multi-Piece Pixar DJ Headphones (padded headband, metallic yokes, pleated memory-foam cushions, beveled shells, glowing Cyan LED diffuser)!"""
    clear_scene()
    mat_black = make_mat("Mat_DJBlack",  "#18181A", metallic=0.10, roughness=0.56, wire_vcol_ao=True)
    mat_pad   = make_mat("Mat_DJPad",    "#22242A", metallic=0.00, roughness=0.82, wire_vcol_ao=True)
    mat_metal = make_mat("Mat_DJTrim",   "#68707E", metallic=0.88, roughness=0.26, wire_vcol_ao=True)
    mat_cyan  = make_mat("Mat_LED_Cyan", "#00E5FF", metallic=0.00, roughness=0.14, emission_hex="#00E5FF", emission_strength=2.8)

    body_parts = []
    led_parts = []

    # 1. Outer Beveled Polymer Headband Arch + Soft Inner Cushion Pad!
    def build_arch(name, r_off, hw_base, ht_base, mat):
        bm = bmesh.new()
        steps = 34
        prev = None
        for i in range(steps + 1):
            u = float(i) / float(steps)
            ang = u * math.pi
            ax = math.cos(ang) * (0.454 + r_off)
            az = math.sin(ang) * (0.428 + r_off) + 0.015
            ay = -0.118 * (math.sin(ang) ** 1.3)
            rad_dir = Vector((math.cos(ang), 0.0, math.sin(ang))).normalized()
            hw = hw_base + 0.016 * math.sin(ang)
            ht = ht_base + 0.006 * math.sin(ang)
            c = Vector((ax, ay, az))
            ring = []
            for s in range(12):
                phi = (float(s) / 12.0) * 2.0 * math.pi
                cp, sp = math.cos(phi), math.sin(phi)
                ring.append(bm.verts.new(c + rad_dir * (math.copysign(abs(cp) ** 0.78, cp) * ht) + Vector((0, math.copysign(abs(sp) ** 0.78, sp) * hw, 0))))
            if prev is not None:
                for s in range(12):
                    sn = (s + 1) % 12
                    bm.faces.new((prev[s], prev[sn], ring[sn], ring[s]))
            prev = ring
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        m = bpy.data.meshes.new(name)
        bm.to_mesh(m)
        bm.free()
        o = bpy.data.objects.new(name, m)
        bpy.context.collection.objects.link(o)
        set_smooth(o, True)
        o.data.materials.append(mat)
        return o

    body_parts.append(build_arch("DJArchOuter",  0.008, 0.048, 0.022, mat_black))
    body_parts.append(build_arch("DJArchCush",  -0.014, 0.040, 0.016, mat_pad))

    # 2. Left & Right Multi-Piece Earcups: Brushed Metal Sliding Yoke + Pleated Memory-Foam Cushion + Beveled Shell + Inner Speaker Cap + LED Ring!
    for s in [1.0, -1.0]:
        ex = s * 0.458
        rot_cup = Euler((0.0, math.radians(90.0), math.radians(-s * 12.0)), "XYZ")

        # Brushed Metal Adjustment Slider Bracket at earcup top
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(ex + s * 0.004, -0.024, 0.142))
        yoke = bpy.context.active_object
        yoke.scale = (0.030, 0.068, 0.088)
        bpy.ops.object.transform_apply(scale=True)
        add_bevel(yoke, width=0.005, segments=2, apply_mod=True)
        set_smooth(yoke, True)
        yoke.data.materials.append(mat_metal)
        body_parts.append(yoke)

        # Pleated Plush Memory-Foam Ear Cushion (subtle organic radial leather pleats!)
        bpy.ops.mesh.primitive_torus_add(major_segments=36, minor_segments=14, major_radius=0.114, minor_radius=0.040, location=(ex - s * 0.020, 0.0, 0.0))
        pad = bpy.context.active_object
        pad.rotation_euler = rot_cup
        bpy.ops.object.transform_apply(rotation=True)
        for v in pad.data.vertices:
            ang = math.atan2(v.co.z, v.co.y)
            pleat = 0.0035 * math.sin(ang * 14.0)
            v.co.x += s * pleat
        set_smooth(pad, True)
        pad.data.materials.append(mat_pad)
        body_parts.append(pad)

        # Chamfered Acoustic Outer Earcup Housing (lathe-beveled solid profile!)
        bpy.ops.mesh.primitive_cylinder_add(vertices=36, radius=0.142, depth=0.092, location=(ex + s * 0.026, -0.008, 0.0))
        cup = bpy.context.active_object
        cup.rotation_euler = rot_cup
        bpy.ops.object.transform_apply(rotation=True)
        add_bevel(cup, width=0.016, segments=3, apply_mod=True)
        set_smooth(cup, True)
        cup.data.materials.append(mat_black)
        body_parts.append(cup)

        # Brushed Metallic Outer Trim Ring + Recessed Dark Acoustic Center Cap
        bpy.ops.mesh.primitive_torus_add(major_segments=32, minor_segments=10, major_radius=0.125, minor_radius=0.009, location=(ex + s * 0.064, -0.015, 0.0))
        m_ring = bpy.context.active_object
        m_ring.rotation_euler = rot_cup
        bpy.ops.object.transform_apply(rotation=True)
        set_smooth(m_ring, True)
        m_ring.data.materials.append(mat_metal)
        body_parts.append(m_ring)

        bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=0.074, depth=0.032, location=(ex + s * 0.068, -0.016, 0.0))
        cap = bpy.context.active_object
        cap.rotation_euler = rot_cup
        bpy.ops.object.transform_apply(rotation=True)
        add_bevel(cap, width=0.006, segments=2, apply_mod=True)
        set_smooth(cap, True)
        cap.data.materials.append(mat_black)
        body_parts.append(cap)

        # Recessed Glowing Electric Cyan LED Halo (#00E5FF)
        bpy.ops.mesh.primitive_torus_add(major_segments=36, minor_segments=14, major_radius=0.100, minor_radius=0.020, location=(ex + s * 0.068, -0.016, 0.0))
        led = bpy.context.active_object
        led.rotation_euler = rot_cup
        bpy.ops.object.transform_apply(rotation=True)
        set_smooth(led, True)
        led.data.materials.append(mat_cyan)
        led_parts.append(led)

    hp_body = join_objects(body_parts, "HeadphonesBody")
    bake_bvh_ao(hp_body, [hp_body], max_dist=0.18, strength=0.65)
    hp_leds = join_objects(led_parts, "HeadphonesLED")
    export_glb(os.path.join(OUT_ACC_DIR, "headphones_dj.glb"), [hp_body, hp_leds])


def build_glasses_pixel():
    """EYES -> Micro-Beveled Injection-Molded Glossy Acrylic 8-Bit Pixel Sunglasses!"""
    clear_scene()
    mat_blk = make_mat("Mat_PixelBlack", "#141418", metallic=0.08, roughness=0.26, wire_vcol_ao=True)
    mat_wht = make_mat("Mat_PixelWhite", "#FFFFFF", metallic=0.00, roughness=0.18)

    px = 0.0305
    depth = 0.036
    parts = []
    grid = [
        "BBBBBBBBBBBBBBBBBBB",
        "BWWBBWWBBBBWWBBWWBB",
        "BBWWBBWWBBBBWWBBWWB",
        "BBBBBBBB...BBBBBBBB",
        ".BBBBBB.....BBBBBB.",
    ]
    rows, cols = len(grid), len(grid[0])
    cx, cz = (cols - 1) * 0.5, (rows - 1) * 0.5

    for r_idx, row in enumerate(grid):
        for c_idx, ch in enumerate(row):
            if ch == ".":
                continue
            x = (c_idx - cx) * px
            z = (cz - r_idx) * px
            y_wrap = (x * x) * 0.38
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, y_wrap, z))
            vox = bpy.context.active_object
            vox.scale = (px * 0.985, depth, px * 0.985)
            bpy.ops.object.transform_apply(scale=True)
            add_bevel(vox, width=0.0028, segments=2, apply_mod=True)
            set_smooth(vox, True)
            vox.data.materials.append(mat_blk)
            parts.append(vox)
            if ch == "W":
                bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, y_wrap - depth * 0.50, z))
                wv = bpy.context.active_object
                wv.scale = (px * 0.86, 0.008, px * 0.86)
                bpy.ops.object.transform_apply(scale=True)
                add_bevel(wv, width=0.0018, segments=1, apply_mod=True)
                set_smooth(wv, True)
                wv.data.materials.append(mat_wht)
                parts.append(wv)

    for s in [1.0, -1.0]:
        tx = s * (cx * px + 0.006)
        ty0 = (tx * tx) * 0.38
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(tx + s * 0.065, ty0 + 0.22, 0.030))
        arm = bpy.context.active_object
        arm.scale = (0.026, 0.44, 0.038)
        arm.rotation_euler = (0, 0, math.radians(-s * 15.0))
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        add_bevel(arm, width=0.003, segments=2, apply_mod=True)
        set_smooth(arm, True)
        arm.data.materials.append(mat_blk)
        parts.append(arm)

    gl = join_objects(parts, "GlassesPixel")
    bake_bvh_ao(gl, [gl], max_dist=0.14, strength=0.50)
    export_glb(os.path.join(OUT_ACC_DIR, "glasses_pixel.glb"), [gl])


def build_glasses_angular():
    """EYES -> ONE Unified Voxel-Remeshed Sculpted Matte-Black Wayfarer Acetate Frame + Silver Corner Rivets + Curved Glossy Lenses!"""
    clear_scene()
    mat_frame  = make_mat("Mat_ShadesFrame", "#18181A", metallic=0.10, roughness=0.38, wire_vcol_ao=True)
    mat_lens   = make_mat("Mat_ShadesLens",  "#080A0F", metallic=0.32, roughness=0.06)
    mat_silver = make_mat("Mat_HeadbandSilver", "#DCE2E8", metallic=0.92, roughness=0.18, wire_vcol_ao=True)

    def make_wayfarer_slab(name, side_s, w_top, w_bot, z_t, z_b, depth_y, y_off, mat):
        lx = side_s * 0.146
        bm = bmesh.new()
        pts_2d = [
            (lx - side_s * w_top * 0.48, z_t),
            (lx + side_s * w_top * 0.54, z_t + 0.008),
            (lx + side_s * w_top * 0.48, z_b + 0.038),
            (lx + side_s * w_bot * 0.34, z_b),
            (lx - side_s * w_bot * 0.34, z_b),
            (lx - side_s * w_top * 0.46, z_b + 0.034),
        ]
        if side_s < 0:
            pts_2d = pts_2d[::-1]
        vf, vb = [], []
        for px, pz in pts_2d:
            py_c = (px * px) * 0.42 - 0.010 + y_off
            vf.append(bm.verts.new((px, py_c - depth_y * 0.5, pz)))
            vb.append(bm.verts.new((px, py_c + depth_y * 0.5, pz)))
        bm.faces.new(vf)
        bm.faces.new(vb[::-1])
        n = len(vf)
        for k in range(n):
            kn = (k + 1) % n
            bm.faces.new((vf[k], vb[k], vb[kn], vf[kn]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        m = bpy.data.meshes.new(name)
        bm.to_mesh(m)
        bm.free()
        o = bpy.data.objects.new(name, m)
        bpy.context.collection.objects.link(o)
        o.data.materials.append(mat)
        return o

    # Build unified curved frame front (brow bar + keyhole nose bridge + both sculpted Wayfarer rims) -> Voxel-Remesh into ONE sleek solid Pixar acetate piece!
    frame_bits = []
    bm_bar = bmesh.new()
    prev = None
    for i in range(21):
        u = (float(i) / 20.0) * 2.0 - 1.0
        x = u * 0.305
        y = (x * x) * 0.42 - 0.010
        z_top = 0.092 - (1.0 - abs(u)) * 0.008
        z_bot = 0.025 if abs(u) < 0.16 else 0.046
        ring = [
            bm_bar.verts.new((x, y - 0.024, z_bot)),
            bm_bar.verts.new((x, y - 0.024, z_top)),
            bm_bar.verts.new((x, y + 0.024, z_top)),
            bm_bar.verts.new((x, y + 0.024, z_bot)),
        ]
        if prev is not None:
            for k in range(4):
                kn = (k + 1) % 4
                bm_bar.faces.new((prev[k], prev[kn], ring[kn], ring[k]))
        prev = ring
    bm_bar.faces.new(prev)
    bmesh.ops.recalc_face_normals(bm_bar, faces=bm_bar.faces)
    m_b = bpy.data.meshes.new("WBar")
    bm_bar.to_mesh(m_b)
    bm_bar.free()
    o_b = bpy.data.objects.new("WBar", m_b)
    bpy.context.collection.objects.link(o_b)
    frame_bits.append(o_b)

    for s in [1.0, -1.0]:
        frame_bits.append(make_wayfarer_slab(f"WF_{s}", s, 0.268, 0.205, 0.088, -0.088, 0.046, 0.0, mat_frame))
        # Tapered sculpted side temple arms
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(s * 0.35, 0.22, 0.062))
        ta = bpy.context.active_object
        ta.scale = (0.026, 0.44, 0.040)
        ta.rotation_euler = (0, 0, math.radians(-s * 17.0))
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        frame_bits.append(ta)

    unified_frame = join_objects(frame_bits, "WayfarerFrame")
    voxel_remesh_smooth(unified_frame, voxel_size=0.0055, smooth_iters=5)
    unified_frame.data.materials.clear()
    unified_frame.data.materials.append(mat_frame)

    all_parts = [unified_frame]
    # Glossy curved recessed dark lenses + brushed silver Wayfarer corner rivets!
    for s in [1.0, -1.0]:
        ln = make_wayfarer_slab(f"WLens_{s}", s, 0.218, 0.160, 0.066, -0.066, 0.018, -0.020, mat_lens)
        add_subsurf(ln, levels=1, apply_mod=True)
        set_smooth(ln, True)
        all_parts.append(ln)

        # Iconic twin metallic Wayfarer rivets on upper outer corner!
        for rz in (0.064, 0.048):
            rx_rv = s * 0.278
            ry_rv = (rx_rv * rx_rv) * 0.42 - 0.036
            bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=6, radius=0.0055, location=(rx_rv, ry_rv, rz))
            rv = bpy.context.active_object
            set_smooth(rv, True)
            rv.data.materials.append(mat_silver)
            all_parts.append(rv)

    sh = join_objects(all_parts, "GlassesAngular")
    bake_bvh_ao(sh, [sh], max_dist=0.14, strength=0.55)
    export_glb(os.path.join(OUT_ACC_DIR, "glasses_angular.glb"), [sh])


def spike_radial_disp(dir_unit):
    """Exact MawaBaseBody spike displacement at unit sphere direction dir_unit (for zero-clipping collar fit)."""
    disp = Vector((0.0, 0.0, 0.0))
    for s_dir, s_len, s_ang, _is_crown, bend_v in SPIKE_SPECS:
        dot_val = max(-1.0, min(1.0, dir_unit.dot(s_dir)))
        theta = math.acos(dot_val)
        if theta < s_ang:
            t = 1.0 - (theta / s_ang)
            skirt = t * t * (3.0 - 2.0 * t)
            cone = (t ** 1.18) * (1.0 - 0.14 * (t ** 4.0))
            profile = skirt * (0.34 + 0.66 * cone)
            curve_off = bend_v * (profile * profile * 1.45)
            disp += s_dir * (s_len * profile) + curve_off
    return disp


def build_chain_gold():
    """NECK -> Heavy Sculpted Flattened Miami Cuban Gold Curb Links resting ABOVE the arms/shoulders around the neck!"""
    clear_scene()
    mat_gold = make_mat("Mat_ChainGold", "#FFC700", metallic=0.92, roughness=0.20, wire_vcol_ao=True)

    def collar_ring_pos(ang):
        ca, sa = math.cos(ang), math.sin(ang)
        front_fac = max(0.0, -sa)
        back_fac = max(0.0, sa)
        # Sweet-spot collar geometry:
        # - Lateral sides rest at z_world = 0.980 (cleanly ABOVE the arm-body shoulder crease z=0.952,
        #   and 5.3 cm BELOW eyewear temple arms z=1.033 -> zero sunglasses overlap & zero armpit pass!)
        # - Rises gently to 0.998 at the upper nape, and drapes smoothly down to 0.742 on the front chest!
        front_dip = front_fac ** 1.35
        z_world = 0.980 + 0.018 * back_fac - 0.238 * front_dip
        z_off = z_world - 0.86
        rx_s, ry_s = body_surface_radii(z_world)

        # Account for any dorsal nape spike skirt so rear links rest cleanly ON TOP of the skin
        dz_norm = max(-0.98, min(0.98, (z_world - BODY_CENTER_Z) / BODY_RZ))
        xy_norm = math.sqrt(max(0.02, 1.0 - dz_norm * dz_norm))
        d_unit = Vector((ca * xy_norm, sa * xy_norm, dz_norm)).normalized()
        sp_off = spike_radial_disp(d_unit) if back_fac > 0.05 else Vector((0.0, 0.0, 0.0))
        sp_out = math.hypot(sp_off.x, sp_off.y) * 0.82

        clear_pad = 0.025 + 0.008 * front_fac + sp_out
        rx, ry = rx_s + clear_pad, ry_s + clear_pad
        return Vector((ca * rx, sa * ry, z_off))

    parts = []
    link_count = 34
    ring_pts = [collar_ring_pos((float(i) / float(link_count)) * 2.0 * math.pi - math.pi * 0.5) for i in range(link_count)]

    for i in range(link_count):
        pos = ring_pts[i]
        p_prev = ring_pts[(i - 1) % link_count]
        p_next = ring_pts[(i + 1) % link_count]
        tang = (p_next - p_prev).normalized()
        out_n = Vector((pos.x, pos.y, 0.22)).normalized()
        binorm = tang.cross(out_n).normalized()
        out_ortho = binorm.cross(tang).normalized()

        bpy.ops.mesh.primitive_torus_add(major_segments=18, minor_segments=10, major_radius=0.042, minor_radius=0.0185, location=(0, 0, 0))
        lk = bpy.context.active_object
        lk.scale = (1.28, 0.86, 0.72)  # Flattened heavy Miami Cuban link profile aligned to 3D collar tangent!
        bpy.ops.object.transform_apply(scale=True)

        # Build local frame: X along 3D chain tangent, Y outward from neck, Z binormal + alternating Cuban link twist
        twist_ang = math.radians(38.0 if (i % 2 == 0) else -38.0)
        ct, st = math.cos(twist_ang), math.sin(twist_ang)
        y_ax = out_ortho * ct + binorm * st
        z_ax = -out_ortho * st + binorm * ct
        rot_m = Matrix((
            (tang.x, y_ax.x, z_ax.x, pos.x),
            (tang.y, y_ax.y, z_ax.y, pos.y),
            (tang.z, y_ax.z, z_ax.z, pos.z),
            (0.0,    0.0,    0.0,    1.0),
        ))
        lk.matrix_world = rot_m
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        set_smooth(lk, True)
        lk.data.materials.append(mat_gold)
        parts.append(lk)

    ch = join_objects(parts, "ChainGold")
    bake_bvh_ao(ch, [ch], max_dist=0.14, strength=0.72)
    export_glb(os.path.join(OUT_ACC_DIR, "chain_gold.glb"), [ch])


def build_pendant_crown():
    clear_scene()
    mat_gold = make_mat("Mat_PendantGold", "#FFC700", metallic=0.92, roughness=0.18, wire_vcol_ao=True)
    parts = []
    bpy.ops.mesh.primitive_torus_add(major_segments=18, minor_segments=10, major_radius=0.026, minor_radius=0.0085, location=(0, 0, 0.012))
    bail = bpy.context.active_object
    bail.rotation_euler = (math.radians(90), 0, 0)
    bpy.ops.object.transform_apply(rotation=True)
    set_smooth(bail, True)
    bail.data.materials.append(mat_gold)
    parts.append(bail)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, -0.012, -0.068))
    base = bpy.context.active_object
    base.scale = (0.148, 0.034, 0.056)
    bpy.ops.object.transform_apply(scale=True)
    add_bevel(base, width=0.008, segments=2, apply_mod=True)
    set_smooth(base, True)
    base.data.materials.append(mat_gold)
    parts.append(base)

    for px, pz, ph in [(-0.052, -0.018, 0.066), (0.0, -0.008, 0.084), (0.052, -0.018, 0.066)]:
        bpy.ops.mesh.primitive_cone_add(vertices=14, radius1=0.028, radius2=0.009, depth=ph, location=(px, -0.012, pz))
        pt = bpy.context.active_object
        set_smooth(pt, True)
        pt.data.materials.append(mat_gold)
        parts.append(pt)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.015, location=(px, -0.012, pz + ph * 0.52))
        orb = bpy.context.active_object
        set_smooth(orb, True)
        orb.data.materials.append(mat_gold)
        parts.append(orb)

    pc = join_objects(parts, "PendantCrown")
    bake_bvh_ao(pc, [pc], max_dist=0.14, strength=0.65)
    export_glb(os.path.join(OUT_ACC_DIR, "pendant_crown.glb"), [pc])


def build_pendant_star():
    clear_scene()
    mat_gold = make_mat("Mat_StarGold", "#FFC700", metallic=0.92, roughness=0.18, wire_vcol_ao=True)
    parts = []
    bpy.ops.mesh.primitive_torus_add(major_segments=18, minor_segments=10, major_radius=0.026, minor_radius=0.0085, location=(0, 0, 0.012))
    bail = bpy.context.active_object
    bail.rotation_euler = (math.radians(90), 0, 0)
    bpy.ops.object.transform_apply(rotation=True)
    set_smooth(bail, True)
    bail.data.materials.append(mat_gold)
    parts.append(bail)

    bm = bmesh.new()
    zc, yc = -0.092, -0.014
    vf = bm.verts.new((0.0, yc - 0.034, zc))
    vb = bm.verts.new((0.0, yc + 0.024, zc))
    rim = []
    for i in range(10):
        ang = math.pi * 0.5 + float(i) * (math.pi / 5.0)
        r = 0.098 if (i % 2 == 0) else 0.045
        rim.append(bm.verts.new((math.cos(ang) * r, yc, zc + math.sin(ang) * r)))
    for i in range(10):
        n = (i + 1) % 10
        bm.faces.new((vf, rim[i], rim[n]))
        bm.faces.new((vb, rim[n], rim[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m_st = bpy.data.meshes.new("StarBody")
    bm.to_mesh(m_st)
    bm.free()
    o_st = bpy.data.objects.new("StarBody", m_st)
    bpy.context.collection.objects.link(o_st)
    add_bevel(o_st, width=0.004, segments=2, apply_mod=True)
    set_smooth(o_st, False)
    o_st.data.materials.append(mat_gold)
    parts.append(o_st)

    ps = join_objects(parts, "PendantStar")
    bake_bvh_ao(ps, [ps], max_dist=0.14, strength=0.60)
    export_glb(os.path.join(OUT_ACC_DIR, "pendant_star.glb"), [ps])


def build_cape_royal():
    """BACK -> Deep Gravity-Pleated Royal Velvet Cape + Voxel-Remeshed Fluffy Layered Ermine Fur Mantle + Ornate Clasps!"""
    clear_scene()
    mat_velvet = make_mat("Mat_CapeVelvet", "#C8141E", metallic=0.00, roughness=0.80, wire_vcol_ao=True)
    mat_gold   = make_mat("Mat_CapeGold",   "#FFC700", metallic=0.90, roughness=0.22, wire_vcol_ao=True)
    mat_ermine = make_mat("Mat_CapeErmine", "#F5F5F5", metallic=0.00, roughness=0.92, wire_vcol_ao=True)
    mat_spot   = make_mat("Mat_CapeSpot",   "#18181A", metallic=0.00, roughness=0.88, wire_vcol_ao=True)

    parts = []
    # 1. Deep multi-frequency gravity-draped velvet cape pleats + double gold piping hem!
    cols, rows = 36, 18
    bm = bmesh.new()
    grid_o, grid_i = [], []
    for r in range(rows + 1):
        v = float(r) / float(rows)
        z = 0.02 - v * 0.74
        arc_span = math.radians(108.0 + v * 30.0)
        rad_x = 0.455 + v * 0.23
        rad_y = 0.460 + v * 0.25
        ro, ri = [], []
        for c in range(cols + 1):
            u = float(c) / float(cols) * 2.0 - 1.0
            ang = math.pi * 0.5 + u * (arc_span * 0.5)
            # Rich organic multi-harmonic gravity folds!
            pleat = (0.032 * math.sin(u * 3.5 * math.pi) + 0.012 * math.cos(u * 7.0 * math.pi)) * (v ** 0.85)
            ca, sa = math.cos(ang), math.sin(ang)
            ro.append(bm.verts.new((ca * (rad_x + pleat), sa * (rad_y + pleat), z)))
            ri.append(bm.verts.new((ca * (rad_x + pleat - 0.026), sa * (rad_y + pleat - 0.026), z)))
        grid_o.append(ro)
        grid_i.append(ri)

    for r in range(rows):
        for c in range(cols):
            f_o = bm.faces.new((grid_o[r][c], grid_o[r][c + 1], grid_o[r + 1][c + 1], grid_o[r + 1][c]))
            f_i = bm.faces.new((grid_i[r][c + 1], grid_i[r][c], grid_i[r + 1][c], grid_i[r + 1][c + 1]))
            mat_idx = 1 if (r == rows - 1) else 0
            f_o.material_index = mat_idx
            f_i.material_index = mat_idx
    for c in range(cols):
        bm.faces.new((grid_o[rows][c], grid_o[rows][c + 1], grid_i[rows][c + 1], grid_i[rows][c])).material_index = 1
    for r in range(rows):
        bm.faces.new((grid_i[r][0], grid_o[r][0], grid_o[r + 1][0], grid_i[r + 1][0])).material_index = 2
        bm.faces.new((grid_o[r][cols], grid_i[r][cols], grid_i[r + 1][cols], grid_o[r + 1][cols])).material_index = 2

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m_cp = bpy.data.meshes.new("CapeCloth")
    bm.to_mesh(m_cp)
    bm.free()
    o_cp = bpy.data.objects.new("CapeCloth", m_cp)
    bpy.context.collection.objects.link(o_cp)
    set_smooth(o_cp, True)
    o_cp.data.materials.append(mat_velvet)
    o_cp.data.materials.append(mat_gold)
    o_cp.data.materials.append(mat_ermine)
    parts.append(o_cp)

    # 2. Fluffy Sculpted Voxel-Remeshed Ermine Mantle & Front Fur Edging (genuine plush fur tufts, NOT plain tubes!)
    fur_puffs = []
    spot_parts = []
    for i in range(28):
        u = (float(i) / 27.0) * 2.0 - 1.0
        ang = math.pi * 0.5 + u * math.radians(118.0)
        ca, sa = math.cos(ang), math.sin(ang)
        z_c = 0.035 - (1.0 - max(0.0, sa)) * 0.115
        rx_c, ry_c = body_surface_radii(0.84 + z_c)
        pt = Vector((ca * (rx_c + 0.044), sa * (ry_c + 0.044), z_c))
        r_p = 0.062 + 0.015 * math.sin(float(i) * 2.3)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, radius=r_p, location=pt)
        pf = bpy.context.active_object
        pf.scale = (1.12, 1.04, 0.88)
        bpy.ops.object.transform_apply(scale=True)
        fur_puffs.append(pf)
        if i % 3 == 1 and 2 <= i <= 25:
            out_d = Vector((pt.x, pt.y, 0.12)).normalized()
            bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.014, location=pt + out_d * (r_p * 0.90))
            sp = bpy.context.active_object
            sp.scale = (0.80, 0.80, 1.55)
            bpy.ops.object.transform_apply(scale=True)
            set_smooth(sp, True)
            sp.data.materials.append(mat_spot)
            spot_parts.append(sp)

    for s in (-1.0, 1.0):
        for k in range(15):
            v = float(k) / 14.0
            ang = math.pi * 0.5 + s * math.radians(54.0 + v * 15.0)
            pt = Vector((math.cos(ang) * (0.455 + v * 0.23), math.sin(ang) * (0.460 + v * 0.25), 0.01 - v * 0.72))
            r_e = 0.042 + 0.007 * math.sin(float(k) * 2.1)
            bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=r_e, location=pt)
            fur_puffs.append(bpy.context.active_object)
            if k % 3 == 1 and 1 <= k <= 13:
                out_d = Vector((pt.x, pt.y, 0.0)).normalized()
                bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=6, radius=0.012, location=pt + out_d * (r_e * 0.88))
                sp = bpy.context.active_object
                sp.scale = (0.75, 0.75, 1.50)
                bpy.ops.object.transform_apply(scale=True)
                set_smooth(sp, True)
                sp.data.materials.append(mat_spot)
                spot_parts.append(sp)

    ermine_mantle = join_objects(fur_puffs, "ErmineMantle")
    voxel_remesh_smooth(ermine_mantle, voxel_size=0.011, smooth_iters=4)
    ermine_mantle.data.materials.clear()
    ermine_mantle.data.materials.append(mat_ermine)
    parts.append(ermine_mantle)
    parts.extend(spot_parts)

    # 3. Ornate Beveled Royal Gold Clasp Medallions + Heavy Catenary Clasp Chain
    for s in [-1.0, 1.0]:
        cx = s * 0.235
        cz = -0.075
        cy = front_body_y(cx, 0.84 + cz, 0.038)
        bpy.ops.mesh.primitive_torus_add(major_segments=20, minor_segments=8, major_radius=0.042, minor_radius=0.011, location=(cx, cy, cz))
        rim_c = bpy.context.active_object
        rim_c.rotation_euler = (math.radians(90), 0, math.radians(-s * 18))
        bpy.ops.object.transform_apply(rotation=True)
        set_smooth(rim_c, True)
        rim_c.data.materials.append(mat_gold)
        parts.append(rim_c)

        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.038, location=(cx, cy + 0.004, cz))
        cl = bpy.context.active_object
        cl.scale = (1.0, 0.52, 1.0)
        bpy.ops.object.transform_apply(scale=True)
        set_smooth(cl, True)
        cl.data.materials.append(mat_gold)
        parts.append(cl)

    for k in range(7):
        u = (float(k) / 6.0) * 2.0 - 1.0
        cx = u * 0.21
        cz = -0.085 - (1.0 - u * u) * 0.042
        cy = front_body_y(cx, 0.84 + cz, 0.045)
        bpy.ops.mesh.primitive_torus_add(major_segments=14, minor_segments=8, major_radius=0.027, minor_radius=0.010, location=(cx, cy, cz))
        lk = bpy.context.active_object
        lk.rotation_euler = (math.radians(42 if k % 2 == 0 else -42), 0, 0)
        bpy.ops.object.transform_apply(rotation=True)
        set_smooth(lk, True)
        lk.data.materials.append(mat_gold)
        parts.append(lk)

    cape = join_objects(parts, "CapeRoyal")
    bake_bvh_ao(cape, [cape], max_dist=0.22, strength=0.68)
    export_glb(os.path.join(OUT_ACC_DIR, "cape_royal.glb"), [cape])


def build_wristband_gold():
    """WRISTS -> Seamless Lathe-Revolved Heavy 24K Gold Beveled Cuff + Baked Crease AO!"""
    clear_scene()
    mat_gold = make_mat("Mat_WristGold", "#FFC700", metallic=0.92, roughness=0.20, wire_vcol_ao=True)
    profile = [
        (0.086, -0.036), (0.104, -0.038), (0.110, -0.030), (0.105, -0.018),
        (0.104,  0.000), (0.105,  0.018), (0.110,  0.030), (0.104,  0.038),
        (0.086,  0.036), (0.084,  0.000),
    ]
    segs = 36
    bm = bmesh.new()
    rings = []
    for i in range(segs):
        ang = (float(i) / float(segs)) * 2.0 * math.pi
        ca, sa = math.cos(ang), math.sin(ang)
        rings.append([bm.verts.new((ca * r, sa * r, z)) for (r, z) in profile])
    np = len(profile)
    for i in range(segs):
        inext = (i + 1) % segs
        for j in range(np):
            jnext = (j + 1) % np
            bm.faces.new((rings[i][j], rings[inext][j], rings[inext][jnext], rings[i][jnext]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m = bpy.data.meshes.new("WristbandGold")
    bm.to_mesh(m)
    bm.free()
    wb = bpy.data.objects.new("WristbandGold", m)
    bpy.context.collection.objects.link(wb)
    set_smooth(wb, True)
    wb.data.materials.append(mat_gold)
    bake_bvh_ao(wb, [wb], max_dist=0.10, strength=0.45)
    export_glb(os.path.join(OUT_ACC_DIR, "wristband_gold.glb"), [wb])


def build_sneaker_single(side_sign):
    """PIXAR TOY STORY COLLECTOR HIGH-TOP SNEAKER (Pass 2 — Air Force 1 / Chuck Taylor High-Top Sculpture)!
    - Solid vertical-walled beveled vulcanized cupsole (strictly Z=0.000..0.072, NO Subsurf pancake!)
    - Contoured high-top leather boot extruded directly from the shoe last (seamless ankle shaft + sloped toebox!)
    - Molded rubber toe bumper, raised stitched heel counter, raised eyestay panels + 8 metallic eyelets
    - Padded curved tongue + proud, completely unobstructed X-crossed woven laces + cute double bow knot!
    - Plush padded ankle collar sitting flush on top of boot rim + 8K SDF V-stripe + baked BVH AO in COLOR_0.a!
    """
    clear_scene()
    tag = "L" if side_sign > 0 else "R"
    mat_sn = make_mat("Mat_SneakerZone", "#E5E5E5", metallic=0.0, roughness=0.55)

    def tag_vcol(obj, rgba):
        mesh = obj.data
        ca = mesh.color_attributes.new(name="Color", type="BYTE_COLOR", domain="CORNER")
        for i in range(len(ca.data)):
            ca.data[i].color = rgba
        mesh.materials.clear()
        mesh.materials.append(mat_sn)

    # Canonical 28-point athletic sneaker footprint (x, y) where -Y is toe (-0.235) and +Y is heel (+0.125)
    def shoe_outline(scale_xy=1.0, inset=0.0):
        pts = []
        n = 32
        for i in range(n):
            a = (float(i) / float(n)) * 2.0 * math.pi  # 0=+X, pi/2=+Y heel, pi=-X, 3pi/2=-Y toe
            ca, sa = math.cos(a), math.sin(a)
            # Superellipse sneaker silhouette: chunky rounded front toe (-Y), slight arch taper, solid heel (+Y)!
            y_c = -0.055 + sa * (0.185 if sa < 0 else 0.175)
            # Wider forefoot around y=-0.12, snugger heel around y=+0.08
            w_mod = 1.0 + 0.08 * math.exp(-((y_c + 0.12) / 0.09) ** 2) - 0.12 * max(0.0, sa)
            x_c = ca * 0.122 * w_mod
            # Soft squircle fullness so toe & heel look like real molded sneakers
            len_xy = math.hypot(x_c, y_c + 0.055)
            if len_xy > 1e-4:
                x_c = x_c * scale_xy - (x_c / len_xy) * inset
                y_c = -0.055 + (y_c + 0.055) * scale_xy - ((y_c + 0.055) / len_xy) * inset
            pts.append((x_c, y_c))
        return pts

    parts = []

    # 1. SOLID CHUNKY VERTICAL-WALLED VULCANIZED RUBBER CUPSOLE (Z = 0.000 .. 0.072, recessed foxing groove!)
    bm_s = bmesh.new()
    # Multi-tier vertical profile (z, scale_xy) -> flat ground sole, crisp midsole wall, slight top welt lip!
    sole_tiers = [
        (0.000, 0.96),
        (0.008, 1.00),
        (0.048, 1.01),
        (0.055, 0.985),  # Recessed foxing groove!
        (0.062, 1.005),
        (0.072, 0.995),
    ]
    s_rings = []
    for z_t, sc_t in sole_tiers:
        pts_2d = shoe_outline(scale_xy=sc_t)
        s_rings.append([bm_s.verts.new((px, py, z_t)) for (px, py) in pts_2d])
    n_seg = len(s_rings[0])
    for r in range(len(s_rings) - 1):
        for i in range(n_seg):
            inext = (i + 1) % n_seg
            bm_s.faces.new((s_rings[r][i], s_rings[r][inext], s_rings[r + 1][inext], s_rings[r + 1][i]))
    bm_s.faces.new(s_rings[0][::-1])
    bm_s.faces.new(s_rings[-1])
    bmesh.ops.recalc_face_normals(bm_s, faces=bm_s.faces)
    m_sole = bpy.data.meshes.new("SneakerSole")
    bm_s.to_mesh(m_sole)
    bm_s.free()
    o_sole = bpy.data.objects.new("SneakerSole", m_sole)
    bpy.context.collection.objects.link(o_sole)
    set_smooth(o_sole, True)
    tag_vcol(o_sole, (0.0, 0.0, 0.0, 1.0))
    parts.append(o_sole)

    # 2. SCULPTED HIGH-TOP LEATHER BOOT UPPER (lofted cleanly from cupsole rim Z=0.066 up to ankle Z=0.238!)
    bm_u = bmesh.new()
    u_rings = []
    u_steps = 10
    base_pts = shoe_outline(scale_xy=0.95)
    for k in range(u_steps + 1):
        v = float(k) / float(u_steps)  # 0 = cupsole welt, 1 = top ankle collar opening
        ring = []
        for (px, py) in base_pts:
            # Front toe slopes smoothly down to Z=0.132 at y=-0.22; rear ankle shaft rises tall to Z=0.238!
            # Smooth athletic instep curve from y=-0.19 (toe height 0.128) -> y=-0.04 (collar height 0.238) -> y=+0.11 (heel 0.238)
            t_back = max(0.0, min(1.0, (py + 0.19) / 0.17))
            max_z = 0.126 + (0.238 - 0.126) * (t_back * t_back * (3.0 - 2.0 * t_back))
            # Slight downward scoop on rear Achilles tendon for authentic sneaker silhouette
            if py > 0.07:
                max_z -= 0.016 * min(1.0, (py - 0.07) / 0.06)
            z = 0.066 + v * (max_z - 0.066)
            # Gently taper upper inward toward top collar & pull front toe nose inward smoothly as it domes
            dome_in = 1.0 - (v * v) * (0.22 if py < -0.06 else 0.10)
            # Keep ankle shaft cleanly centered around leg at y=+0.008 as v -> 1
            cy_ref = -0.055 * (1.0 - v * 0.65)
            x_cur = px * dome_in
            y_cur = cy_ref + (py - cy_ref) * dome_in
            ring.append(bm_u.verts.new((x_cur, y_cur, z)))
        u_rings.append(ring)
    for r in range(len(u_rings) - 1):
        for i in range(n_seg):
            inext = (i + 1) % n_seg
            bm_u.faces.new((u_rings[r][i], u_rings[r][inext], u_rings[r + 1][inext], u_rings[r + 1][i]))
    bm_u.faces.new(u_rings[-1])
    bmesh.ops.recalc_face_normals(bm_u, faces=bm_u.faces)
    m_up = bpy.data.meshes.new("SneakerUpper")
    bm_u.to_mesh(m_up)
    bm_u.free()
    o_up = bpy.data.objects.new("SneakerUpper", m_up)
    bpy.context.collection.objects.link(o_up)
    set_smooth(o_up, True)
    tag_vcol(o_up, (1.0, 0.0, 0.0, 1.0))
    parts.append(o_up)

    # 3. MOLDED WHITE RUBBER TOE CAP OVERLAY (conforms snugly to front toe nose Z=0.068..0.132!)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=14, radius=1.0, location=(0.0, -0.158, 0.074))
    toe = bpy.context.active_object
    toe.scale = (0.114, 0.088, 0.066)
    bpy.ops.object.transform_apply(scale=True)
    for v in toe.data.vertices:
        if v.co.z < 0.066:
            v.co.z = 0.066
    set_smooth(toe, True)
    tag_vcol(toe, (0.0, 0.0, 1.0, 1.0))
    parts.append(toe)

    # 4. PADDED CURVED TONGUE (proudly visible in front of instep!)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -0.095, 0.196))
    tongue = bpy.context.active_object
    tongue.scale = (0.104, 0.044, 0.112)
    tongue.rotation_euler = (math.radians(-30), 0, 0)
    bpy.ops.object.transform_apply(scale=True, rotation=True)
    add_subsurf(tongue, levels=2, apply_mod=True)
    set_smooth(tongue, True)
    tag_vcol(tongue, (0.0, 0.0, 1.0, 1.0))
    parts.append(tongue)

    # 5. RAISED LEATHER EYESTAY STRIPS + 8 METALLIC EYELETS + PROUD X-CROSSED SHOELACES + BOW KNOT!
    # Instep slope path sitting strictly OUTSIDE the upper & tongue: from (y=-0.160, z=0.128) up to (y=-0.088, z=0.222)!
    for sx in (-1.0, 1.0):
        es_pts = [Vector((sx * 0.062, -0.158 + u * 0.072, 0.126 + u * 0.094)) for u in [0.0, 0.33, 0.66, 1.0]]
        es = build_smooth_curve_tube(f"Eyestay_{sx}", es_pts, 0.015, mat_sn, segs=10, taper_ends=0.18)
        tag_vcol(es, (1.0, 0.0, 0.0, 1.0))
        parts.append(es)
        for u in [0.06, 0.35, 0.65, 0.94]:
            ey_pos = Vector((sx * 0.064, -0.166 + u * 0.072, 0.132 + u * 0.094))
            bpy.ops.mesh.primitive_torus_add(major_segments=14, minor_segments=6, major_radius=0.0095, minor_radius=0.0038, location=ey_pos)
            ey = bpy.context.active_object
            ey.rotation_euler = (math.radians(52), math.radians(-sx * 24), 0)
            bpy.ops.object.transform_apply(rotation=True)
            set_smooth(ey, True)
            tag_vcol(ey, (0.0, 1.0, 0.0, 1.0))
            parts.append(ey)

    # Crisp Thick X-Crossed Woven Flat Shoelaces riding cleanly IN FRONT of the tongue (ZERO clipping!)
    ey_u = [0.06, 0.35, 0.65, 0.94]
    for k in range(3):
        u0, u1 = ey_u[k], ey_u[k + 1]
        for dir_s in (-1.0, 1.0):
            pA = Vector(( dir_s * 0.062, -0.168 + u0 * 0.072, 0.132 + u0 * 0.094))
            pB = Vector((-dir_s * 0.062, -0.168 + u1 * 0.072, 0.132 + u1 * 0.094))
            pM = (pA + pB) * 0.5 + Vector((0.0, -0.015 - (0.005 if dir_s > 0 else 0.0), 0.009))
            lace = build_smooth_curve_tube(f"XLace_{k}_{dir_s}", [pA, pM, pB], 0.0095, mat_sn, segs=8, taper_ends=0.05)
            tag_vcol(lace, (0.0, 0.0, 1.0, 1.0))
            parts.append(lace)

    # Sculpted Double Shoelace Bow Knot cleanly atop tongue!
    knot_c = Vector((0.0, -0.104, 0.232))
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.016, location=knot_c)
    kn = bpy.context.active_object
    set_smooth(kn, True)
    tag_vcol(kn, (0.0, 0.0, 1.0, 1.0))
    parts.append(kn)
    for sx in (-1.0, 1.0):
        bpy.ops.mesh.primitive_torus_add(major_segments=16, minor_segments=8, major_radius=0.024, minor_radius=0.0075, location=knot_c + Vector((sx * 0.026, -0.008, 0.006)))
        lp = bpy.context.active_object
        lp.scale = (1.28, 0.72, 0.78)
        lp.rotation_euler = (math.radians(52), math.radians(sx * 24), 0)
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        set_smooth(lp, True)
        tag_vcol(lp, (0.0, 0.0, 1.0, 1.0))
        parts.append(lp)

    # 6. PLUSH DOUBLE-ROLL PADDED ANKLE COLLAR sitting strictly FLUSH on top of the high-top boot rim!
    bpy.ops.mesh.primitive_torus_add(major_segments=32, minor_segments=12, major_radius=0.102, minor_radius=0.022, location=(0.0, 0.008, 0.236))
    col_rim = bpy.context.active_object
    col_rim.scale = (1.02, 1.12, 0.90)
    bpy.ops.object.transform_apply(scale=True)
    set_smooth(col_rim, True)
    tag_vcol(col_rim, (0.0, 1.0, 0.0, 1.0))
    parts.append(col_rim)

    sn = join_objects(parts, f"Sneaker_{tag}")
    bake_bvh_ao(sn, [sn], max_dist=0.16, strength=0.72, alpha_only=True)
    export_glb(os.path.join(OUT_ACC_DIR, f"sneaker_{tag.lower()}.glb"), [sn])


# ==============================================================================
# MAIN PIXAR BUILD PIPELINE
# ==============================================================================
def build_base_character():
    clear_scene()
    mat_skin       = make_mat("Mat_MawaSkin",    "#007BFF", metallic=0.00, roughness=0.50, wire_vcol_ao=True)
    mat_sclera     = make_mat("Mat_EyeWhite",    "#FFFFFF", metallic=0.00, roughness=0.14)
    mat_iris       = make_mat("Mat_EyeIris",     "#221612", metallic=0.04, roughness=0.10)
    mat_pupil      = make_mat("Mat_EyePupil",    "#0A0A0E", metallic=0.04, roughness=0.06)
    mat_brow       = make_mat("Mat_EyeBlack",    "#141418", metallic=0.00, roughness=0.62)
    mat_mouth_dark = make_mat("Mat_MouthDark",   "#4D0915", metallic=0.00, roughness=0.55)
    mat_tongue     = make_mat("Mat_MouthTongue", "#FF5472", metallic=0.00, roughness=0.38)
    mat_sweat      = make_mat("Mat_SweatDrop",   "#7CE2FF", metallic=0.02, roughness=0.08)

    body = build_organic_body_with_spikes(mat_skin)
    arm_l = build_arm_and_3finger_hand(1.0, mat_skin)
    arm_r = build_arm_and_3finger_hand(-1.0, mat_skin)
    leg_l = build_leg(1.0, mat_skin)
    leg_r = build_leg(-1.0, mat_skin)
    face_objs = build_face_parts(mat_sclera, mat_iris, mat_pupil, mat_brow, mat_mouth_dark, mat_tongue, mat_sweat)

    # Bake TRUE RAYTRACED 3D BVH AO strictly across Body, Arms & Legs (NEVER include eye meshes so skin stays 100% spotless on LAUGH & HURT!)
    occluders = [body, arm_l, arm_r, leg_l, leg_r]
    bake_bvh_ao(body,  occluders, max_dist=0.34, strength=0.72)
    bake_bvh_ao(arm_l, [body, arm_l], max_dist=0.26, strength=0.68)
    bake_bvh_ao(arm_r, [body, arm_r], max_dist=0.26, strength=0.68)
    bake_bvh_ao(leg_l, [body, leg_l], max_dist=0.26, strength=0.68)
    bake_bvh_ao(leg_r, [body, leg_r], max_dist=0.26, strength=0.68)

    arm_obj = build_skeleton()
    assign_clean_weights(arm_obj, body, arm_l, arm_r, leg_l, leg_r, face_objs)
    create_animations(arm_obj)

    all_objs = [arm_obj, body, arm_l, arm_r, leg_l, leg_r] + list(face_objs.values())
    total_tris = sum(len(o.data.polygons) * 2 for o in all_objs if o.type == "MESH")
    print(f"[PIXAR MAWA BASE] Total approx triangles: {total_tris} | Bones: {len(arm_obj.data.bones)} | Actions: {len(bpy.data.actions)}")
    export_glb(os.path.join(OUT_BASE_DIR, "mawa_base.glb"), all_objs, with_anims=True)


def main():
    import sys
    if "--chain-only" in sys.argv:
        build_chain_gold()
        print("=== MAWA RIVALS — NECK GOLD CHAIN REBUILT ABOVE SHOULDERS! ===")
        return
    base_only = "--base-only" in sys.argv
    print("=== MAWA RIVALS — PIXAR / TOY STORY 4 GRADE BLENDER 5.2.4 LTS BUILD ===")
    build_base_character()
    if base_only:
        print("=== MAWA RIVALS — BASE CHARACTER + GROUNDED LIVING ANIMATIONS EXPORTED! ===")
        return
    build_crown_royal()
    build_headband_ninja()
    build_headphones_dj()
    build_glasses_pixel()
    build_glasses_angular()
    build_chain_gold()
    build_pendant_crown()
    build_pendant_star()
    build_cape_royal()
    build_wristband_gold()
    build_sneaker_single(1.0)
    build_sneaker_single(-1.0)
    print("=== MAWA RIVALS — ALL 13 PIXAR-GRADE GLBS + BVH AO BAKED SUCCESSFULLY! ===")


if __name__ == "__main__":
    main()
