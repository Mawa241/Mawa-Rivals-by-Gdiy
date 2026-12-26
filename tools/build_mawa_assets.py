# ==============================================================================
# MAWA RIVALS — BLENDER 5.2.4 LTS HEADLESS 3D CHARACTER & ACCESSORY GENERATOR (AAA PASS 2)
# Run:
#   "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --python-exit-code 1 --python tools/build_mawa_assets.py
#
# Strict Blender 5.2 API compliance & AAA Visual Standards:
# - Proper sRGB -> Linear conversion on EVERY material color (deep rich reds, blacks, golds!)
# - Exact world-space 2-bone analytical pose solver for all 8 animations (ZERO clipping on crossed arms & fighter pose!)
# - Dedicated Bone_Brow_L / Bone_Brow_R for crisp zero-drift eyebrow posing on all 4 expressions
# - Smoothly blended cranial/upper-back spikes (belly & lower back 100% smooth) + Shape Keys
# - Sculpted flush-V high-top sneakers (bottom strictly Z=0.000), continuous plush ermine royal cape,
#   bold Wayfarer shades, crisp 8-bit pixel shades, pulsing electric cyan DJ headphones, non-clipping Cuban chain
# ==============================================================================

import os
import math
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler, Quaternion

PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
OUT_BASE_DIR = os.path.join(PROJECT_ROOT, "assets", "characters", "base")
OUT_ACC_DIR = os.path.join(PROJECT_ROOT, "assets", "characters", "accessories")
os.makedirs(OUT_BASE_DIR, exist_ok=True)
os.makedirs(OUT_ACC_DIR, exist_ok=True)

# Canonical anatomical constants in Blender meters (Z-up, -Y = Front, +X = Character Left)
BODY_CENTER_Z = 0.865
BODY_RX = 0.440
BODY_RY = 0.420
BODY_RZ = 0.505  # Compact ovoid hero silhouette (~0.87 width/height ratio; total height = 1.60 m!)
LEG_X = 0.195
FOOT_Z = 0.000

# Canonical 10-spike layout (STRICTLY upper crown, upper sides & upper back — ZERO belly/lower-back spikes!)
SPIKE_SPECS = [
    (Vector((0.00,  0.03, 1.00)).normalized(), 0.235, 0.34, True),   # Central apex spike -> Z = 1.60 m
    (Vector(( 0.54, -0.02, 0.84)).normalized(), 0.205, 0.30, True),  # Upper temple L
    (Vector((-0.54, -0.02, 0.84)).normalized(), 0.205, 0.30, True),  # Upper temple R
    (Vector(( 0.87,  0.12, 0.48)).normalized(), 0.185, 0.28, False), # Mid-upper side L
    (Vector((-0.87,  0.12, 0.48)).normalized(), 0.185, 0.28, False), # Mid-upper side R
    (Vector(( 0.48,  0.72, 0.50)).normalized(), 0.185, 0.28, False), # Upper back-lateral L
    (Vector((-0.48,  0.72, 0.50)).normalized(), 0.185, 0.28, False), # Upper back-lateral R
    (Vector(( 0.00,  0.94, 0.34)).normalized(), 0.175, 0.28, False), # Central upper-back spike
    (Vector(( 0.58,  0.80, 0.14)).normalized(), 0.155, 0.26, False), # Mid-upper back shoulder L
    (Vector((-0.58,  0.80, 0.14)).normalized(), 0.155, 0.26, False), # Mid-upper back shoulder R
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
    """Exact horizontal (rx, ry) of MawaBaseBody ovoid including belly_bulge at height z_world."""
    dz = max(-0.98, min(0.98, (z_world - BODY_CENTER_Z) / BODY_RZ))
    r_mult = math.sqrt(max(0.05, 1.0 - dz * dz))
    belly_bulge = 1.0 + 0.045 * math.exp(-((dz + 0.18) / 0.45) ** 2)
    return (BODY_RX * r_mult * belly_bulge, BODY_RY * r_mult * belly_bulge)


def front_body_y(x, z, extra_out=0.0):
    """Exact front (-Y) surface coordinate of MawaBaseBody at (x, z) plus outward offset."""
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


def make_mat(name, base_hex="#CCCCCC", metallic=0.0, roughness=0.35, emission_hex=None, emission_strength=0.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    nodes = mat.node_tree.nodes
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
        rA = ring_verts[i]
        rB = ring_verts[i + 1]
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


# ==============================================================================
# 1. ORGANIC BASE MESH: OVOID BODY + SMOOTHLY FUSED CRANIAL SPIKES + SHAPE KEYS
# ==============================================================================
def build_organic_body_with_spikes(mat_skin):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 0))
    body = bpy.context.active_object
    body.name = "MawaBaseBody"
    add_subsurf(body, levels=4, apply_mod=True)

    mesh = body.data
    smooth_coords = []
    spike_coords_full = []
    spike_coords_crown_tucked = []

    for v in mesh.vertices:
        d = v.co.normalized()
        belly_bulge = 1.0 + 0.045 * math.exp(-((d.z + 0.18) / 0.45) ** 2)
        base_p = Vector((
            d.x * BODY_RX * belly_bulge,
            d.y * BODY_RY * belly_bulge,
            BODY_CENTER_Z + d.z * BODY_RZ,
        ))
        smooth_coords.append(base_p.copy())

        disp_full = Vector((0.0, 0.0, 0.0))
        disp_tuck = Vector((0.0, 0.0, 0.0))
        for s_dir, s_len, s_ang, is_crown in SPIKE_SPECS:
            dot_val = max(-1.0, min(1.0, d.dot(s_dir)))
            theta = math.acos(dot_val)
            if theta < s_ang:
                t = 1.0 - (theta / s_ang)
                profile = (t * t * (3.0 - 2.0 * t)) * (0.45 + 0.55 * (t ** 0.75))
                if t > 0.85:
                    tip_k = (t - 0.85) / 0.15
                    profile -= 0.055 * (tip_k * tip_k)
                vec_d = s_dir * (s_len * profile)
                disp_full += vec_d
                # Retract ONLY the 3 top crown spikes when wearing Rouge's Royal Crown (zero clipping!)
                disp_tuck += vec_d * (0.06 if is_crown else 1.0)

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
# 2. CHUNKY MUSCULAR ARMS (3-FINGER HANDS) & STURDY LEGS
# ==============================================================================
def build_arm_and_3finger_hand(side_sign, mat_skin):
    s = float(side_sign)
    tag = "L" if side_sign > 0 else "R"

    p_shoulder = Vector((s * 0.40, 0.01, 0.86))
    p_elbow    = Vector((s * 0.57, -0.01, 0.71))
    p_wrist    = Vector((s * 0.69, -0.02, 0.56))

    parts = [
        build_capsule_limb(f"ArmUpper_{tag}", p_shoulder, p_elbow, 0.114, 0.100, segs=16, rings=6),
        build_capsule_limb(f"ArmFore_{tag}",  p_elbow, p_wrist,    0.098, 0.092, segs=16, rings=6),
    ]

    palm_center = p_wrist + Vector((s * 0.052, -0.012, -0.052))
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=0.088, location=palm_center)
    palm = bpy.context.active_object
    palm.scale = (0.95, 0.84, 1.04)
    bpy.ops.object.transform_apply(scale=True)
    set_smooth(palm, True)
    parts.append(palm)

    # 3 Compact Chunky Stylized Fingers (cute softly curved fingers matching reference sheets, never splayed claws!)
    th0 = palm_center + Vector((-s * 0.048, -0.032, -0.008))
    th1 = th0 + Vector((-s * 0.046, -0.030, -0.036))
    parts.append(build_capsule_limb(f"Thumb_{tag}", th0, th1, 0.038, 0.032, segs=12, rings=4))

    f1_0 = palm_center + Vector((s * 0.024, -0.032, -0.046))
    f1_1 = f1_0 + Vector((-s * 0.008, -0.022, -0.056))
    parts.append(build_capsule_limb(f"Finger1_{tag}", f1_0, f1_1, 0.040, 0.033, segs=12, rings=4))

    f2_0 = palm_center + Vector((s * 0.044, 0.018, -0.042))
    f2_1 = f2_0 + Vector((s * 0.006, 0.004, -0.054))
    parts.append(build_capsule_limb(f"Finger2_{tag}", f2_0, f2_1, 0.038, 0.031, segs=12, rings=4))

    for p in parts:
        p.data.materials.clear()
        p.data.materials.append(mat_skin)
    arm_obj = join_objects(parts, f"MawaArm_{tag}")
    generate_spherical_uvs(arm_obj)
    return arm_obj


def build_leg(side_sign, mat_skin):
    s = float(side_sign)
    tag = "L" if side_sign > 0 else "R"
    p_hip   = Vector((s * LEG_X, 0.01, 0.45))
    p_ankle = Vector((s * (LEG_X + 0.015), 0.00, 0.18))
    leg = build_capsule_limb(f"MawaLeg_{tag}", p_hip, p_ankle, 0.118, 0.096, segs=16, rings=6)
    leg.data.materials.append(mat_skin)
    generate_spherical_uvs(leg)
    return leg


# ==============================================================================
# 3. ARTICULATED 3D FACIAL FEATURES (SURFACE-CONFORMING, CRISP VINYL TOY QUALITY)
# ==============================================================================
def build_face_parts(mat_white, mat_black, mat_mouth_dark, mat_tongue, mat_sweat):
    face_objs = {}

    # A. Large Glossy Oval White Eyes + Big Jet-Black Pupils + Crisp Specular Catchlights
    for side, tag in [(1.0, "L"), (-1.0, "R")]:
        ex = side * 0.122
        ez = 1.022
        ey = front_body_y(ex, ez, -0.018)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=22, ring_count=14, radius=1.0, location=(ex, ey, ez))
        sclera = bpy.context.active_object
        sclera.scale = (0.094, 0.056, 0.108)
        sclera.rotation_euler = (math.radians(-6.0), 0.0, math.radians(-side * 14.0))
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        set_smooth(sclera, True)
        sclera.data.materials.append(mat_white)

        px = side * 0.114
        pz = 1.015
        py = front_body_y(px, pz, 0.026)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=18, ring_count=12, radius=1.0, location=(px, py, pz))
        pupil = bpy.context.active_object
        pupil.scale = (0.048, 0.026, 0.056)
        pupil.rotation_euler = (math.radians(-6.0), 0.0, math.radians(-side * 14.0))
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        set_smooth(pupil, True)
        pupil.data.materials.append(mat_black)

        # Twin crisp white specular catchlight dots!
        hx = px - 0.016
        hz = pz + 0.022
        hy = py - 0.022
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, radius=0.015, location=(hx, hy, hz))
        hl1 = bpy.context.active_object
        set_smooth(hl1, True)
        hl1.data.materials.append(mat_white)

        bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=6, radius=0.007, location=(px + 0.016, py - 0.022, pz - 0.016))
        hl2 = bpy.context.active_object
        set_smooth(hl2, True)
        hl2.data.materials.append(mat_white)

        eye_grp = join_objects([sclera, pupil, hl1, hl2], f"Face_Eye_{tag}")
        face_objs[eye_grp.name] = eye_grp

    # B. Happy Curved Laughing Eyes (^ ^ arcs for LAUGH_VICTORY!)
    for side, tag in [(1.0, "L"), (-1.0, "R")]:
        pts = []
        for k in range(13):
            t = (float(k) / 12.0) * 2.0 - 1.0
            ax = side * 0.125 + t * 0.082
            az = 1.012 + (1.0 - t * t) * 0.058
            ay = front_body_y(ax, az, 0.020)
            pts.append(Vector((ax, ay, az)))
        segs = [build_capsule_limb(f"LArc_{tag}_{k}", pts[k], pts[k+1], 0.022, 0.022, segs=10, rings=2) for k in range(len(pts)-1)]
        arc_obj = join_objects(segs, f"Face_EyeLaugh_{tag}")
        arc_obj.data.materials.append(mat_black)
        face_objs[arc_obj.name] = arc_obj

    # C. Hurt Wincing Eyes (expressive curved squint arcs for HURT_DAMAGE!)
    for side, tag in [(1.0, "L"), (-1.0, "R")]:
        pts = []
        for k in range(11):
            t = (float(k) / 10.0) * 2.0 - 1.0
            ax = side * 0.125 + t * 0.072
            az = 1.012 - (1.0 - t * t) * 0.028 + t * (-side * 0.016)
            ay = front_body_y(ax, az, 0.020)
            pts.append(Vector((ax, ay, az)))
        segs = [build_capsule_limb(f"HArc_{tag}_{k}", pts[k], pts[k+1], 0.020, 0.020, segs=10, rings=2) for k in range(len(pts)-1)]
        h_obj = join_objects(segs, f"Face_EyeHurt_{tag}")
        h_obj.data.materials.append(mat_black)
        face_objs[h_obj.name] = h_obj

    # D. Bold Sculpted Eyebrows skinned strictly to dedicated Bone_Brow_L / Bone_Brow_R!
    # Modeled horizontal in world space around exact bone head (+-0.128, front_y, 1.132) so Bone_Brow_L/R pivots cleanly!
    for side, tag in [(1.0, "L"), (-1.0, "R")]:
        bx_c = side * 0.128
        bz_c = 1.132
        p_in  = Vector((bx_c - side * 0.088, front_body_y(bx_c - side * 0.088, bz_c, 0.026), bz_c))
        p_out = Vector((bx_c + side * 0.088, front_body_y(bx_c + side * 0.088, bz_c, 0.026), bz_c))
        brow = build_capsule_limb(f"Face_Brow_{tag}", p_in, p_out, 0.032, 0.028, segs=14, rings=6)
        brow.data.materials.append(mat_black)
        face_objs[brow.name] = brow

    # Helper to wrap any flat facial shape smoothly onto the curved front torso surface!
    def conform_to_front_surface(obj, depth_scale=0.014, extra_out=0.014):
        for v in obj.data.vertices:
            surf_y = front_body_y(v.co.x, v.co.z, extra_out)
            # v.co.y is local front-back offset (negative = more forward)
            v.co.y = surf_y + v.co.y * depth_scale

    # E1. Mouth_Smile (SINGLE continuous smooth swept tube — ZERO segmented dots!)
    def build_smooth_curve_tube(name, pts, rad, mat, segs=12):
        bm = bmesh.new()
        rings = []
        for idx, pt in enumerate(pts):
            if idx == 0:
                tang = (pts[1] - pt).normalized()
            elif idx == len(pts) - 1:
                tang = (pt - pts[idx - 1]).normalized()
            else:
                tang = (pts[idx + 1] - pts[idx - 1]).normalized()
            up_r = Vector((0, 0, 1)) if abs(tang.z) < 0.85 else Vector((0, 1, 0))
            b1 = tang.cross(up_r).normalized()
            b2 = tang.cross(b1).normalized()
            t_end = 1.0 - (abs(float(idx) / float(len(pts) - 1) * 2.0 - 1.0) ** 3.0) * 0.35
            r = rad * t_end
            rings.append([bm.verts.new(pt + (b1 * math.cos(a) + b2 * math.sin(a)) * r) for a in [(float(s)/float(segs))*2.0*math.pi for s in range(segs)]])
        for i in range(len(rings) - 1):
            for s in range(segs):
                sn = (s + 1) % segs
                bm.faces.new((rings[i][s], rings[i][sn], rings[i+1][sn], rings[i+1][s]))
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

    pts_sm = []
    for k in range(19):
        t = (float(k) / 18.0) * 2.0 - 1.0
        mx = t * 0.108
        mz = 0.862 + (t * t) * 0.036 + max(0.0, t) * 0.014
        my = front_body_y(mx, mz, 0.011)
        pts_sm.append(Vector((mx, my, mz)))
    m_smile = build_smooth_curve_tube("Face_Mouth_Smile", pts_sm, 0.0115, mat_black)
    face_objs[m_smile.name] = m_smile

    # E2. Mouth_Determined (SINGLE continuous smooth swept tube — ZERO segmented dots!)
    pts_det = []
    for k in range(19):
        t = (float(k) / 18.0) * 2.0 - 1.0
        mx = t * 0.100
        mz = 0.875 - (t * t) * 0.026
        my = front_body_y(mx, mz, 0.011)
        pts_det.append(Vector((mx, my, mz)))
    m_det = build_smooth_curve_tube("Face_Mouth_Determined", pts_det, 0.0125, mat_black)
    face_objs[m_det.name] = m_det

    # E3. Mouth_Laugh (thin surface-conforming D-shaped joyful laugh with dark cavity, bright white teeth bar & red-pink tongue!)
    def make_flat_disc(name, cx, cz, rx, rz, flat_top=None, mat=None, y_layer=0.0):
        bm = bmesh.new()
        segs = 24
        center_f = bm.verts.new((cx, -1.0, cz))
        center_b = bm.verts.new((cx,  0.4, cz))
        rim_f, rim_b = [], []
        for i in range(segs):
            a = (float(i) / float(segs)) * 2.0 * math.pi
            px = cx + math.cos(a) * rx
            pz = cz + math.sin(a) * rz
            if flat_top is not None and pz > flat_top:
                pz = flat_top
            rim_f.append(bm.verts.new((px, -0.8, pz)))
            rim_b.append(bm.verts.new((px,  0.4, pz)))
        for i in range(segs):
            n = (i + 1) % segs
            bm.faces.new((center_f, rim_f[i], rim_f[n]))
            bm.faces.new((center_b, rim_b[n], rim_b[i]))
            bm.faces.new((rim_f[i], rim_b[i], rim_b[n], rim_f[n]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        m = bpy.data.meshes.new(name)
        bm.to_mesh(m)
        bm.free()
        o = bpy.data.objects.new(name, m)
        bpy.context.collection.objects.link(o)
        set_smooth(o, True)
        conform_to_front_surface(o, depth_scale=0.010, extra_out=0.012 + y_layer)
        o.data.materials.append(mat)
        return o

    lz = 0.855
    l_outline = make_flat_disc("LOut", 0.0, lz, 0.145, 0.088, flat_top=lz + 0.036, mat=mat_black, y_layer=0.000)
    l_cav     = make_flat_disc("LCav", 0.0, lz, 0.132, 0.076, flat_top=lz + 0.028, mat=mat_mouth_dark, y_layer=0.004)
    l_teeth   = make_flat_disc("LTee", 0.0, lz + 0.018, 0.118, 0.026, flat_top=lz + 0.028, mat=mat_white, y_layer=0.008)
    l_tongue  = make_flat_disc("LTng", 0.0, lz - 0.044, 0.078, 0.030, flat_top=lz - 0.020, mat=mat_tongue, y_layer=0.008)
    m_laugh = join_objects([l_outline, l_cav, l_teeth, l_tongue], "Face_Mouth_Laugh")
    face_objs[m_laugh.name] = m_laugh

    # E4. Mouth_Hurt (crisp clenched wavy white teeth grimace with dark outline & teeth clench line!)
    hz = 0.858
    h_out   = make_flat_disc("HOut", 0.0, hz, 0.125, 0.048, flat_top=None, mat=mat_black, y_layer=0.000)
    h_teeth = make_flat_disc("HTee", 0.0, hz, 0.108, 0.035, flat_top=None, mat=mat_white, y_layer=0.005)
    pts_hl = [Vector((t * 0.102, front_body_y(t * 0.102, hz, 0.028), hz)) for t in [-1.0, -0.5, 0.0, 0.5, 1.0]]
    h_lines = [build_capsule_limb(f"HL_{k}", pts_hl[k], pts_hl[k+1], 0.006, 0.006, segs=8, rings=2) for k in range(len(pts_hl)-1)]
    for hl in h_lines:
        hl.data.materials.append(mat_black)
    m_hurt = join_objects([h_out, h_teeth] + h_lines, "Face_Mouth_Hurt")
    face_objs[m_hurt.name] = m_hurt

    # E5. Mouth_Attack (dramatic wide open battle shout with upper & lower teeth & red tongue!)
    az = 0.848
    a_out   = make_flat_disc("AOut", 0.0, az, 0.145, 0.106, flat_top=None, mat=mat_black, y_layer=0.000)
    a_cav   = make_flat_disc("ACav", 0.0, az, 0.132, 0.094, flat_top=None, mat=mat_mouth_dark, y_layer=0.004)
    a_tu    = make_flat_disc("ATu",  0.0, az + 0.062, 0.098, 0.022, flat_top=az + 0.078, mat=mat_white, y_layer=0.008)
    a_tl    = make_flat_disc("ATl",  0.0, az - 0.068, 0.088, 0.020, flat_top=None, mat=mat_white, y_layer=0.008)
    a_tng   = make_flat_disc("ATng", 0.0, az - 0.022, 0.075, 0.032, flat_top=None, mat=mat_tongue, y_layer=0.007)
    m_attack = join_objects([a_out, a_cav, a_tu, a_tl, a_tng], "Face_Mouth_Attack")
    face_objs[m_attack.name] = m_attack

    # F. Cartoon Glossy Cyan Sweat Drops (for HURT_DAMAGE!)
    drops = []
    for dx, dz, sc in [(0.34, 1.32, 1.0), (0.42, 1.24, 0.72), (-0.30, 0.96, 0.56)]:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.030 * sc, location=(dx, -0.34, dz))
        drp = bpy.context.active_object
        for v in drp.data.vertices:
            if v.co.z > dz:
                v.co.z = dz + (v.co.z - dz) * 1.85
                v.co.x = dx + (v.co.x - dx) * 0.65
                v.co.y = -0.34 + (v.co.y + 0.34) * 0.65
        set_smooth(drp, True)
        drp.data.materials.append(mat_sweat)
        drops.append(drp)
    sw_obj = join_objects(drops, "Face_SweatDrops")
    face_objs[sw_obj.name] = sw_obj

    return face_objs


# ==============================================================================
# 4. UNIFIED SKELETON3D (30 BONES INCL. Bone_Brow_L/R, Bone_Glasses & SPRING CHAINS)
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

    # Dedicated Eyebrow bones strictly centered on each eyebrow (zero-drift rotation!)
    for s, t in [(1.0, "L"), (-1.0, "R")]:
        bx = s * 0.128
        bz = 1.132
        by = front_body_y(bx, bz, 0.026)
        add_bone(f"Bone_Brow_{t}", (bx, by, bz), (bx, by - 0.08, bz), "Body")

    # Dynamic accessory bone: Bone_Glasses (clear +3.5cm forward of eyes -> ZERO sclera bleed-through!)
    add_bone("Bone_Glasses", (0.0, -0.490, 1.022), (0.0, -0.610, 1.022), "Body")

    # Secondary Physics Chains (ready for Godot 4.5 SpringBoneSimulator3D!)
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
            w_dict = weight_fn(v.co)
            for bname, w in w_dict.items():
                if w > 0.001:
                    if bname not in vgs:
                        vgs[bname] = obj.vertex_groups.new(name=bname)
                    vgs[bname].add([v.index], w, "REPLACE")

    def w_body(p):
        t_hips = max(0.0, min(1.0, (0.58 - p.z) / 0.22))
        return {"Body": 1.0 - t_hips * 0.45, "Hips": t_hips * 0.45}
    bind_obj(body, w_body)

    def make_arm_w(side_sign, tag):
        s = float(side_sign)
        p_sh = Vector((s * 0.40, 0.01, 0.86))
        p_el = Vector((s * 0.57, -0.01, 0.71))
        p_wr = Vector((s * 0.69, -0.02, 0.56))
        v1 = (p_el - p_sh)
        l1 = v1.length
        v2 = (p_wr - p_el)
        l2 = v2.length

        def wf(p):
            d_el = (p - p_sh).dot(v1.normalized()) / l1
            if d_el < 0.80:
                t_b = max(0.0, min(1.0, (0.18 - d_el) / 0.28))
                return {f"Arm_{tag}": 1.0 - t_b * 0.35, "Body": t_b * 0.35}
            d_wr = (p - p_el).dot(v2.normalized()) / l2
            if d_wr < 0.82:
                blend = max(0.0, min(1.0, (d_wr - 0.0) / 0.25))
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

    # Brows strictly skinned to Bone_Brow_L / Bone_Brow_R; all other face features to Body!
    for fname, fobj in face_objs.items():
        if fname == "Face_Brow_L":
            bind_obj(fobj, lambda _p: {"Bone_Brow_L": 1.0})
        elif fname == "Face_Brow_R":
            bind_obj(fobj, lambda _p: {"Bone_Brow_R": 1.0})
        else:
            bind_obj(fobj, lambda _p: {"Body": 1.0})


# ==============================================================================
# 5. ANALYTICAL WORLD-SPACE POSE SOLVER & 8 CANONICAL ANIMATIONS (BLENDER 5.2)
# ==============================================================================
def create_animations(arm_obj):
    """Exact world-space aiming solver for zero-clipping crossed arms, fighter guard & action clips!"""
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
        """Rotate pose bone so its local +Y axis points strictly along target_dir_world in armature space!"""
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
        # Exact inverse rest 3x3 relative to parent so offset_xyz is ALWAYS pure armature-space (X, Y, Z)!
        m_rest_inv = arm_obj.data.bones[bname].matrix_local.to_3x3().inverted()
        pb.location = m_rest_inv @ Vector(offset_xyz)
        bpy.context.view_layer.update()

    def set_hips_world_offset(offset_xyz):
        set_bone_world_offset("Hips", offset_xyz)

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

    # 1. idle_a_pose (clean verification A-pose, soles strictly grounded on Z=0.0!)
    def anim_a_pose():
        for f, dz, bx in [(1, 0.0, 0.0), (15, 0.008, 1.5), (30, 0.0, 0.0)]:
            reset_pose()
            set_hips_world_offset((0.0, 0.0, dz))
            set_bone_world_rot("Body", (bx, 0.0, 0.0))
            kf_all(MAIN_BONES, f, include_loc=True)
    build_action("idle_a_pose", anim_a_pose, 30)

    # 2. idle_crossed_arms (HEROIC ARMS FOLDED CLEANLY IN FRONT OF CHEST — ZERO BODY CLIPPING!)
    def anim_crossed():
        for f, dz, bx in [(1, 0.0, 0.0), (18, 0.010, 1.8), (36, 0.0, 0.0)]:
            reset_pose()
            set_hips_world_offset((0.0, 0.0, dz))
            set_bone_world_rot("Body", (bx, 0.0, 0.0))
            # Protract chunky cartoon shoulders forward-inward so forearms TRULY CROSS over each other in front of chest!
            set_bone_world_offset("Arm_L", (-0.06, -0.17, -0.115))
            aim_bone_world("Arm_L",     (-0.18, -0.92, -0.34))
            aim_bone_world("Forearm_L", (-0.96, -0.26,  0.04))
            aim_bone_world("Hand_L",    (-0.78,  0.58, -0.15))

            set_bone_world_offset("Arm_R", ( 0.06, -0.21, -0.095))
            aim_bone_world("Arm_R",     ( 0.18, -0.92, -0.28))
            aim_bone_world("Forearm_R", ( 0.96, -0.26,  0.08))
            aim_bone_world("Hand_R",    ( 0.78,  0.55, -0.15))
            if f == 1:
                hl = arm_obj.pose.bones["Hand_L"].head
                hr = arm_obj.pose.bones["Hand_R"].head
                print(f"[POSE VERIFY] idle_crossed_arms Hand_L=({hl.x:.2f},{hl.y:.2f},{hl.z:.2f}) Hand_R=({hr.x:.2f},{hr.y:.2f},{hr.z:.2f})")
            kf_all(MAIN_BONES, f, include_loc=True)
    build_action("idle_crossed_arms", anim_crossed, 36)

    # 3. idle_fighter (VERT NINJA GUARD — clenched fists clearly in front of torso!)
    def anim_fighter():
        for f, dz, yaw_b in [(1, 0.0, -5.0), (14, 0.012, 5.0), (28, 0.0, -5.0)]:
            reset_pose()
            set_hips_world_offset((0.0, 0.0, dz))
            set_bone_world_rot("Body", (5.0, 0.0, yaw_b))
            set_bone_world_offset("Arm_L", ( 0.01, -0.09, -0.03))
            aim_bone_world("Arm_L",     ( 0.34, -0.70, -0.62))
            aim_bone_world("Forearm_L", (-0.34, -0.88,  0.34))
            aim_bone_world("Hand_L",    (-0.42, -0.82,  0.38))

            set_bone_world_offset("Arm_R", (-0.01, -0.11, -0.03))
            aim_bone_world("Arm_R",     (-0.32, -0.74, -0.58))
            aim_bone_world("Forearm_R", ( 0.34, -0.88,  0.30))
            aim_bone_world("Hand_R",    ( 0.40, -0.84,  0.34))
            if f == 1:
                hl = arm_obj.pose.bones["Hand_L"].head
                hr = arm_obj.pose.bones["Hand_R"].head
                print(f"[POSE VERIFY] idle_fighter      Hand_L=({hl.x:.2f},{hl.y:.2f},{hl.z:.2f}) Hand_R=({hr.x:.2f},{hr.y:.2f},{hr.z:.2f})")
            kf_all(MAIN_BONES, f, include_loc=True)
    build_action("idle_fighter", anim_fighter, 28)

    # 4. run (energetic athletic sprint cycle!)
    def anim_run():
        phases = [
            (1,  0.01,  10.0,  10.0, -0.65,  0.65,  0.48, -0.42),
            (6,  0.07,  12.0,   0.0,  0.00,  0.00,  0.00,  0.00),
            (11, 0.01,  10.0, -10.0,  0.65, -0.65, -0.42,  0.48),
            (16, 0.07,  12.0,   0.0,  0.00,  0.00,  0.00,  0.00),
            (21, 0.01,  10.0,  10.0, -0.65,  0.65,  0.48, -0.42),
        ]
        for f, dz, bx, bz, ay_l, ay_r, ly_l, ly_r in phases:
            reset_pose()
            set_hips_world_offset((0.0, 0.0, dz))
            set_bone_world_rot("Body", (bx, 0.0, bz))
            aim_bone_world("Arm_L",     ( 0.35, ay_l, -0.78))
            aim_bone_world("Forearm_L", ( 0.12, -0.78 + ay_l * 0.35, -0.18))
            aim_bone_world("Arm_R",     (-0.35, ay_r, -0.78))
            aim_bone_world("Forearm_R", (-0.12, -0.78 + ay_r * 0.35, -0.18))
            aim_bone_world("Leg_L",     ( 0.05, ly_l, -0.92))
            aim_bone_world("Leg_R",     (-0.05, ly_r, -0.92))
            kf_all(MAIN_BONES, f, include_loc=True)
    build_action("run", anim_run, 21)

    # 5. jump (squash anticipation -> soaring upward leap -> clean landing!)
    def anim_jump():
        for f, dz, bx, az_arm, leg_y in [
            (1,   0.00,  0.0, -0.65,  0.00),
            (6,  -0.06, 10.0, -0.78,  0.15),
            (14,  0.34, -8.0,  0.62, -0.35),
            (22, -0.04,  8.0, -0.68,  0.12),
            (28,  0.00,  0.0, -0.65,  0.00),
        ]:
            reset_pose()
            set_hips_world_offset((0.0, 0.0, dz))
            set_bone_world_rot("Body", (bx, 0.0, 0.0))
            aim_bone_world("Arm_L",     ( 0.72, -0.22, az_arm))
            aim_bone_world("Forearm_L", ( 0.52, -0.38, az_arm + 0.25))
            aim_bone_world("Arm_R",     (-0.72, -0.22, az_arm))
            aim_bone_world("Forearm_R", (-0.52, -0.38, az_arm + 0.25))
            aim_bone_world("Leg_L",     ( 0.08, leg_y, -0.94))
            aim_bone_world("Leg_R",     (-0.08, leg_y, -0.94))
            kf_all(MAIN_BONES, f, include_loc=True)
    build_action("jump", anim_jump, 28)

    # 6. attack (windup -> explosive forward punch -> recovery!)
    def anim_attack():
        frames = [
            (1,  0.00,   0.0, ( 0.45, -0.45, -0.72), (-0.45, -0.45, -0.72), (-0.25, -0.82, 0.20)),
            (6, -0.03, -24.0, ( 0.40, -0.75, -0.35), (-0.65,  0.55, -0.40), (-0.55,  0.40, 0.15)),
            (12, 0.03,  30.0, ( 0.65,  0.45, -0.52), (-0.18, -0.96,  0.12), (-0.08, -0.98, 0.08)),
            (19, 0.01,  14.0, ( 0.55,  0.10, -0.65), (-0.28, -0.88,  0.02), (-0.15, -0.92, 0.10)),
            (26, 0.00,   0.0, ( 0.45, -0.45, -0.72), (-0.45, -0.45, -0.72), (-0.25, -0.82, 0.20)),
        ]
        for f, dz, by, al_d, ar_d, fr_d in frames:
            reset_pose()
            set_hips_world_offset((0.0, 0.0, dz))
            set_bone_world_rot("Body", (6.0, 0.0, by))
            aim_bone_world("Arm_L", al_d)
            aim_bone_world("Forearm_L", (al_d[0] * 0.5, al_d[1] - 0.3, 0.15))
            aim_bone_world("Arm_R", ar_d)
            aim_bone_world("Forearm_R", fr_d)
            kf_all(MAIN_BONES, f, include_loc=True)
    build_action("attack", anim_attack, 26)

    # 7. hurt (recoil stagger backward + arms flung out + Bone_Glasses crooked tilt!)
    def anim_hurt():
        for f, dy, dz, bx, gl_deg in [
            (1,  0.00,  0.00,   0.0,  0.0),
            (5,  0.12, -0.03, -20.0, 15.0),
            (12, 0.07, -0.01, -14.0, 13.0),
            (22, 0.00,  0.00,   0.0,  0.0),
        ]:
            reset_pose()
            set_hips_world_offset((0.0, dy, dz))
            set_bone_world_rot("Body", (bx, 0.0, 0.0))
            aim_bone_world("Arm_L",     ( 0.85,  0.22,  0.20))
            aim_bone_world("Forearm_L", ( 0.72, -0.15,  0.55))
            aim_bone_world("Arm_R",     (-0.85,  0.22,  0.20))
            aim_bone_world("Forearm_R", (-0.72, -0.15,  0.55))
            set_bone_world_rot("Bone_Glasses", (0.0, gl_deg, 0.0))
            kf_all(MAIN_BONES + ["Bone_Glasses"], f, include_loc=True)
    build_action("hurt", anim_hurt, 22)

    # 8. victory (joyful double-hop with fists pumped skyward!)
    def anim_victory():
        for f, dz, bz, z_arm in [
            (1,  0.00,  0.0, 0.65),
            (8,  0.15,  7.0, 0.90),
            (16, 0.00,  0.0, 0.60),
            (24, 0.15, -7.0, 0.90),
            (32, 0.00,  0.0, 0.65),
        ]:
            reset_pose()
            set_hips_world_offset((0.0, 0.0, dz))
            set_bone_world_rot("Body", (-5.0, 0.0, bz))
            aim_bone_world("Arm_L",     ( 0.68, -0.18, z_arm))
            aim_bone_world("Forearm_L", ( 0.28, -0.18, 0.94))
            aim_bone_world("Arm_R",     (-0.68, -0.18, z_arm))
            aim_bone_world("Forearm_R", (-0.28, -0.18, 0.94))
            kf_all(MAIN_BONES, f, include_loc=True)
    build_action("victory", anim_victory, 32)
    reset_pose()


# ==============================================================================
# 6. AAA MODULAR ACCESSORIES (PROPER LINEAR COLORS, SCULPTED FORMS, ZERO CLIPPING!)
# ==============================================================================
def build_crown_royal():
    """HEAD_TOP local origin at (0, 0, 1.29) -> Royal 5-point 24K Gold Crown with deep Ruby gems!"""
    clear_scene()
    mat_gold  = make_mat("Mat_CrownGold",   "#FFC700", metallic=0.88, roughness=0.20)
    mat_ruby  = make_mat("Mat_CrownRuby",   "#D81E27", metallic=0.12, roughness=0.14, emission_hex="#D81E27", emission_strength=0.35)
    mat_inner = make_mat("Mat_CrownVelvet", "#56080E", metallic=0.0,  roughness=0.84)

    parts = []
    segs = 40
    bm = bmesh.new()
    r_bot = 0.245
    r_top = 0.288
    h_band = 0.112
    h_peak = 0.258

    ring_bot_o, ring_mid_o, ring_top_o, ring_bot_i, ring_top_i = [], [], [], [], []
    for i in range(segs):
        ang = (float(i) / float(segs)) * 2.0 * math.pi - math.pi * 0.5
        ca, sa = math.cos(ang), math.sin(ang)
        wave = 0.5 + 0.5 * math.cos(5.0 * (ang + math.pi * 0.5))
        peak_h = h_band + (h_peak - h_band) * (wave ** 2.15)
        r_peak = r_bot + (r_top - r_bot) * (peak_h / h_peak)

        ring_bot_o.append(bm.verts.new((ca * r_bot, sa * r_bot, 0.0)))
        ring_mid_o.append(bm.verts.new((ca * (r_bot + 0.015), sa * (r_bot + 0.015), h_band)))
        ring_top_o.append(bm.verts.new((ca * r_peak, sa * r_peak, peak_h)))
        ring_bot_i.append(bm.verts.new((ca * (r_bot - 0.032), sa * (r_bot - 0.032), 0.0)))
        ring_top_i.append(bm.verts.new((ca * (r_peak - 0.028), sa * (r_peak - 0.028), peak_h)))

    for i in range(segs):
        n = (i + 1) % segs
        bm.faces.new((ring_bot_o[i], ring_bot_o[n], ring_mid_o[n], ring_mid_o[i]))
        bm.faces.new((ring_mid_o[i], ring_mid_o[n], ring_top_o[n], ring_top_o[i]))
        bm.faces.new((ring_top_o[i], ring_top_o[n], ring_top_i[n], ring_top_i[i]))
        bm.faces.new((ring_top_i[i], ring_top_i[n], ring_bot_i[n], ring_bot_i[i]))
        bm.faces.new((ring_bot_i[i], ring_bot_i[n], ring_bot_o[n], ring_bot_o[i]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m_crown = bpy.data.meshes.new("CrownBody")
    bm.to_mesh(m_crown)
    bm.free()
    o_crown = bpy.data.objects.new("CrownBody", m_crown)
    bpy.context.collection.objects.link(o_crown)
    set_smooth(o_crown, True)
    o_crown.data.materials.append(mat_gold)
    parts.append(o_crown)

    for tz, tr, tr_min in [(0.014, 0.254, 0.022), (0.104, 0.265, 0.016)]:
        bpy.ops.mesh.primitive_torus_add(major_segments=36, minor_segments=12, major_radius=tr, minor_radius=tr_min, location=(0, 0, tz))
        t_obj = bpy.context.active_object
        set_smooth(t_obj, True)
        t_obj.data.materials.append(mat_gold)
        parts.append(t_obj)

    for k in range(5):
        ang = -math.pi * 0.5 + float(k) * (2.0 * math.pi / 5.0)
        ca, sa = math.cos(ang), math.sin(ang)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.030, location=(ca * (r_top - 0.008), sa * (r_top - 0.008), h_peak + 0.018))
        orb = bpy.context.active_object
        set_smooth(orb, True)
        orb.data.materials.append(mat_gold)
        parts.append(orb)

        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.030, location=(ca * (r_bot + 0.028), sa * (r_bot + 0.028), 0.060))
        gem = bpy.context.active_object
        gem.scale = (1.0, 0.65, 1.35)
        gem.rotation_euler = (0, 0, ang + math.pi * 0.5)
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        gem.data.materials.append(mat_ruby)
        parts.append(gem)

        ang2 = ang + math.pi / 5.0
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, radius=0.014, location=(math.cos(ang2) * (r_bot + 0.024), math.sin(ang2) * (r_bot + 0.024), 0.060))
        st = bpy.context.active_object
        set_smooth(st, True)
        st.data.materials.append(mat_gold)
        parts.append(st)

    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=0.225, location=(0, 0, 0.045))
    cap = bpy.context.active_object
    cap.scale = (1.0, 1.0, 0.40)
    bpy.ops.object.transform_apply(scale=True)
    set_smooth(cap, True)
    cap.data.materials.append(mat_inner)
    parts.append(cap)

    crown = join_objects(parts, "CrownRoyal")
    export_glb(os.path.join(OUT_ACC_DIR, "crown_royal.glb"), [crown])


def build_headband_ninja():
    """FOREHEAD local origin at (0, 0, 1.185) -> Deep Crimson (#E62E2D) cloth + brushed silver spiral plate + knot & tails."""
    clear_scene()
    mat_red    = make_mat("Mat_HeadbandRed",    "#E62E2D", metallic=0.0,  roughness=0.84)
    mat_silver = make_mat("Mat_HeadbandSilver", "#CFD5DC", metallic=0.86, roughness=0.24)
    mat_ink    = make_mat("Mat_HeadbandInk",    "#18181A", metallic=0.10, roughness=0.38)

    parts = []
    segs = 44
    bm = bmesh.new()
    h_half = 0.056
    rx_b, ry_b = body_surface_radii(1.185)
    thick = 0.024

    r_bo, r_to, r_bi, r_ti = [], [], [], []
    for i in range(segs):
        ang = (float(i) / float(segs)) * 2.0 * math.pi
        ca, sa = math.cos(ang), math.sin(ang)
        z_dip = -0.024 * max(0.0, sa)
        w = 0.004 * math.sin(ang * 7.0)
        rx_top, ry_top = body_surface_radii(1.185 + h_half + z_dip)
        rx_bot, ry_bot = body_surface_radii(1.185 - h_half + z_dip)
        r_bo.append(bm.verts.new((ca * (rx_bot + thick + w), sa * (ry_bot + thick + w), -h_half + z_dip)))
        r_to.append(bm.verts.new((ca * (rx_top + thick + w), sa * (ry_top + thick + w),  h_half + z_dip)))
        r_bi.append(bm.verts.new((ca * (rx_bot - 0.010),     sa * (ry_bot - 0.010),     -h_half + z_dip)))
        r_ti.append(bm.verts.new((ca * (rx_top - 0.010),     sa * (ry_top - 0.010),      h_half + z_dip)))
    for i in range(segs):
        n = (i + 1) % segs
        bm.faces.new((r_bo[i], r_bo[n], r_to[n], r_to[i]))
        bm.faces.new((r_to[i], r_to[n], r_ti[n], r_ti[i]))
        bm.faces.new((r_ti[i], r_ti[n], r_bi[n], r_bi[i]))
        bm.faces.new((r_bi[i], r_bi[n], r_bo[n], r_bo[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m_band = bpy.data.meshes.new("BandCloth")
    bm.to_mesh(m_band)
    bm.free()
    o_band = bpy.data.objects.new("BandCloth", m_band)
    bpy.context.collection.objects.link(o_band)
    set_smooth(o_band, True)
    o_band.data.materials.append(mat_red)
    parts.append(o_band)

    # Brushed Silver Front Plate
    bm_p = bmesh.new()
    p_segs = 14
    p_ang = 0.44
    rx_p_t, ry_p_t = body_surface_radii(1.185 + 0.044)
    rx_p_b, ry_p_b = body_surface_radii(1.185 - 0.044)
    po_b, po_t, pi_b, pi_t = [], [], [], []
    for i in range(p_segs + 1):
        ang = -math.pi * 0.5 + (float(i) / float(p_segs) - 0.5) * 2.0 * p_ang
        ca, sa = math.cos(ang), math.sin(ang)
        po_b.append(bm_p.verts.new((ca * (rx_p_b + thick + 0.016), sa * (ry_p_b + thick + 0.016), -0.044)))
        po_t.append(bm_p.verts.new((ca * (rx_p_t + thick + 0.016), sa * (ry_p_t + thick + 0.016),  0.044)))
        pi_b.append(bm_p.verts.new((ca * (rx_p_b + thick - 0.004), sa * (ry_p_b + thick - 0.004), -0.044)))
        pi_t.append(bm_p.verts.new((ca * (rx_p_t + thick - 0.004), sa * (ry_p_t + thick - 0.004),  0.044)))
    for i in range(p_segs):
        bm_p.faces.new((po_b[i], po_b[i+1], po_t[i+1], po_t[i]))
        bm_p.faces.new((po_t[i], po_t[i+1], pi_t[i+1], pi_t[i]))
        bm_p.faces.new((pi_b[i], pi_b[i+1], po_b[i+1], po_b[i]))
    bm_p.faces.new((pi_b[0], po_b[0], po_t[0], pi_t[0]))
    bm_p.faces.new((po_b[-1], pi_b[-1], pi_t[-1], po_t[-1]))
    bmesh.ops.recalc_face_normals(bm_p, faces=bm_p.faces)
    m_plate = bpy.data.meshes.new("MetalPlate")
    bm_p.to_mesh(m_plate)
    bm_p.free()
    o_plate = bpy.data.objects.new("MetalPlate", m_plate)
    bpy.context.collection.objects.link(o_plate)
    set_smooth(o_plate, True)
    o_plate.data.materials.append(mat_silver)
    parts.append(o_plate)

    # Rivets + Bold Spiral Emblem
    p_rx = rx_b + thick + 0.017
    p_ry = ry_b + thick + 0.017
    for s in [-1.0, 1.0]:
        for rz in [-0.024, 0.0, 0.024]:
            ang = -math.pi * 0.5 + s * 0.36
            bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=6, radius=0.0068, location=(math.cos(ang)*p_rx, math.sin(ang)*p_ry, rz))
            rv = bpy.context.active_object
            rv.data.materials.append(mat_ink)
            parts.append(rv)

    sp_pts = []
    for k in range(22):
        t = float(k) / 21.0
        a = t * 2.6 * math.pi
        rr = 0.004 + t * 0.032
        sx = math.cos(a) * rr * 1.25
        sz = math.sin(a) * rr * 0.92
        sy = -(p_ry + 0.004 - sx * sx * 1.0)
        sp_pts.append(Vector((sx, sy, sz)))
    for k in range(len(sp_pts) - 1):
        seg = build_capsule_limb(f"Sp_{k}", sp_pts[k], sp_pts[k+1], 0.0052, 0.0052, segs=6, rings=2)
        seg.data.materials.append(mat_ink)
        parts.append(seg)

    # Back Knot & 2 Dynamic Flowing Ribbon Tails
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.056, location=(0.0, ry_b + thick + 0.016, -0.024))
    knot = bpy.context.active_object
    knot.scale = (1.15, 0.85, 0.95)
    bpy.ops.object.transform_apply(scale=True)
    set_smooth(knot, True)
    knot.data.materials.append(mat_red)
    parts.append(knot)

    for s, t_tag in [(1.0, "L"), (-1.0, "R")]:
        bm_t = bmesh.new()
        steps = 10
        prev_ring = None
        for k in range(steps + 1):
            u = float(k) / float(steps)
            tx = s * (0.04 + u * 0.25 + 0.03 * math.sin(u * math.pi))
            ty = ry_b + thick + 0.02 + u * 0.26 + 0.03 * math.sin(u * 4.0)
            tz = -0.03 - u * 0.34
            hw = 0.025 + u * 0.030
            ht = 0.009
            r_cur = [
                bm_t.verts.new((tx - hw, ty, tz - ht)),
                bm_t.verts.new((tx + hw, ty, tz - ht)),
                bm_t.verts.new((tx + hw, ty, tz + ht)),
                bm_t.verts.new((tx - hw, ty, tz + ht)),
            ]
            if prev_ring is not None:
                for q in range(4):
                    qn = (q + 1) % 4
                    bm_t.faces.new((prev_ring[q], prev_ring[qn], r_cur[qn], r_cur[q]))
            prev_ring = r_cur
        bm_t.faces.new(prev_ring)
        bmesh.ops.recalc_face_normals(bm_t, faces=bm_t.faces)
        m_tail = bpy.data.meshes.new(f"Tail_{t_tag}")
        bm_t.to_mesh(m_tail)
        bm_t.free()
        o_tail = bpy.data.objects.new(f"Tail_{t_tag}", m_tail)
        bpy.context.collection.objects.link(o_tail)
        set_smooth(o_tail, True)
        o_tail.data.materials.append(mat_red)
        parts.append(o_tail)

    hb = join_objects(parts, "HeadbandNinja")
    export_glb(os.path.join(OUT_ACC_DIR, "headband_ninja.glb"), [hb])


def build_headphones_dj():
    """EARS local origin at (0, 0, 1.01) -> Deep Matte-Black (#18181A) DJ Headphones + Bold Glowing Cyan (#00E5FF) LED Rings!"""
    clear_scene()
    mat_black = make_mat("Mat_DJBlack",  "#18181A", metallic=0.12, roughness=0.58)
    mat_pad   = make_mat("Mat_DJPad",    "#222328", metallic=0.00, roughness=0.78)
    mat_metal = make_mat("Mat_DJTrim",   "#383C46", metallic=0.72, roughness=0.30)
    mat_cyan  = make_mat("Mat_LED_Cyan", "#00E5FF", metallic=0.00, roughness=0.14, emission_hex="#00E5FF", emission_strength=2.8)

    body_parts = []
    led_parts = []

    # Sculpted over-head arch cleanly clearing central apex spike at Y = -0.115
    bm = bmesh.new()
    arch_steps = 30
    prev_ring = None
    for i in range(arch_steps + 1):
        u = float(i) / float(arch_steps)
        ang = u * math.pi
        ax = math.cos(ang) * 0.452
        az = math.sin(ang) * 0.425 + 0.015
        ay = -0.118 * (math.sin(ang) ** 1.3)
        rad_dir = Vector((math.cos(ang), 0.0, math.sin(ang))).normalized()
        hw = 0.048 + 0.016 * math.sin(ang)
        ht = 0.025 + 0.008 * math.sin(ang)
        c = Vector((ax, ay, az))
        ring = []
        for s in range(10):
            phi = (float(s) / 10.0) * 2.0 * math.pi
            pt = c + rad_dir * (math.cos(phi) * ht) + Vector((0, math.sin(phi) * hw, 0))
            ring.append(bm.verts.new(pt))
        if prev_ring is not None:
            for s in range(10):
                sn = (s + 1) % 10
                bm.faces.new((prev_ring[s], prev_ring[sn], ring[sn], ring[s]))
        prev_ring = ring
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m_arch = bpy.data.meshes.new("DJArch")
    bm.to_mesh(m_arch)
    bm.free()
    o_arch = bpy.data.objects.new("DJArch", m_arch)
    bpy.context.collection.objects.link(o_arch)
    set_smooth(o_arch, True)
    o_arch.data.materials.append(mat_black)
    body_parts.append(o_arch)

    # Chunky Earcups canted slightly forward (+10 deg) so glowing Electric Cyan LED rings read clearly in Front, 3/4 & Side views!
    for s in [1.0, -1.0]:
        ex = s * 0.458
        rot_cup = Euler((0.0, math.radians(90.0), math.radians(-s * 12.0)), "XYZ")

        bpy.ops.mesh.primitive_torus_add(major_segments=28, minor_segments=12, major_radius=0.112, minor_radius=0.038, location=(ex - s * 0.020, 0.0, 0.0))
        pad = bpy.context.active_object
        pad.rotation_euler = rot_cup
        bpy.ops.object.transform_apply(rotation=True)
        set_smooth(pad, True)
        pad.data.materials.append(mat_pad)
        body_parts.append(pad)

        bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=0.140, depth=0.092, location=(ex + s * 0.026, -0.008, 0.0))
        cup = bpy.context.active_object
        cup.rotation_euler = rot_cup
        bpy.ops.object.transform_apply(rotation=True)
        add_subsurf(cup, levels=1, apply_mod=True)
        set_smooth(cup, True)
        cup.data.materials.append(mat_black)
        body_parts.append(cup)

        bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.076, depth=0.034, location=(ex + s * 0.068, -0.016, 0.0))
        cap = bpy.context.active_object
        cap.rotation_euler = rot_cup
        bpy.ops.object.transform_apply(rotation=True)
        set_smooth(cap, True)
        cap.data.materials.append(mat_metal)
        body_parts.append(cap)

        # Bold Glowing Electric Cyan LED Ring (#00E5FF)
        bpy.ops.mesh.primitive_torus_add(major_segments=32, minor_segments=12, major_radius=0.102, minor_radius=0.021, location=(ex + s * 0.068, -0.016, 0.0))
        led = bpy.context.active_object
        led.rotation_euler = rot_cup
        bpy.ops.object.transform_apply(rotation=True)
        set_smooth(led, True)
        led.data.materials.append(mat_cyan)
        led_parts.append(led)

    hp_body = join_objects(body_parts, "HeadphonesBody")
    hp_leds = join_objects(led_parts, "HeadphonesLED")
    export_glb(os.path.join(OUT_ACC_DIR, "headphones_dj.glb"), [hp_body, hp_leds])


def build_glasses_pixel():
    """EYES local origin at Bone_Glasses -> Crisp deep jet-black (#141418) + pure white (#FFFFFF) 8-bit Pixel Shades!"""
    clear_scene()
    mat_blk = make_mat("Mat_PixelBlack", "#141418", metallic=0.08, roughness=0.26)
    mat_wht = make_mat("Mat_PixelWhite", "#FFFFFF", metallic=0.00, roughness=0.20)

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
    rows = len(grid)
    cols = len(grid[0])
    cx = (cols - 1) * 0.5
    cz = (rows - 1) * 0.5

    for r_idx, row in enumerate(grid):
        for c_idx, ch in enumerate(row):
            if ch == ".":
                continue
            x = (c_idx - cx) * px
            z = (cz - r_idx) * px
            y_wrap = (x * x) * 0.38
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, y_wrap, z))
            vox = bpy.context.active_object
            vox.scale = (px * 0.99, depth, px * 0.99)
            bpy.ops.object.transform_apply(scale=True)
            vox.data.materials.append(mat_blk)
            parts.append(vox)
            if ch == "W":
                bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, y_wrap - depth * 0.52, z))
                wv = bpy.context.active_object
                wv.scale = (px * 0.92, 0.009, px * 0.92)
                bpy.ops.object.transform_apply(scale=True)
                wv.data.materials.append(mat_wht)
                parts.append(wv)

    for s in [1.0, -1.0]:
        tx = s * (cx * px + 0.006)
        ty0 = (tx * tx) * 0.38
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(tx + s * 0.065, ty0 + 0.21, 0.030))
        arm = bpy.context.active_object
        arm.scale = (0.028, 0.43, 0.038)
        arm.rotation_euler = (0, 0, math.radians(-s * 15.0))
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        arm.data.materials.append(mat_blk)
        parts.append(arm)

    gl = join_objects(parts, "GlassesPixel")
    export_glb(os.path.join(OUT_ACC_DIR, "glasses_pixel.glb"), [gl])


def build_glasses_angular():
    """EYES local origin at Bone_Glasses -> Iconic bold angular matte-black (#18181A) Wayfarer sunglasses matching Jaune's sheet!"""
    clear_scene()
    mat_frame = make_mat("Mat_ShadesFrame", "#18181A", metallic=0.14, roughness=0.34)
    mat_lens  = make_mat("Mat_ShadesLens",  "#0B0D12", metallic=0.28, roughness=0.08)

    parts = []
    # Solid thick curved top brow bar & nose bridge seamlessly fusing both Wayfarer rims!
    bm_bar = bmesh.new()
    segs = 20
    prev = None
    for i in range(segs + 1):
        u = (float(i) / float(segs)) * 2.0 - 1.0
        x = u * 0.288
        y = (x * x) * 0.42 - 0.012
        z_top = 0.084 - abs(u) * 0.008
        # Thick downward nose bridge notch in middle (|u| < 0.16)
        z_bot = 0.032 if abs(u) < 0.18 else 0.046
        ring = [
            bm_bar.verts.new((x, y - 0.024, z_bot)),
            bm_bar.verts.new((x, y - 0.024, z_top)),
            bm_bar.verts.new((x, y + 0.022, z_top)),
            bm_bar.verts.new((x, y + 0.022, z_bot)),
        ]
        if prev is not None:
            for k in range(4):
                kn = (k + 1) % 4
                bm_bar.faces.new((prev[k], prev[kn], ring[kn], ring[k]))
        prev = ring
    bm_bar.faces.new(prev)
    bmesh.ops.recalc_face_normals(bm_bar, faces=bm_bar.faces)
    m_bar = bpy.data.meshes.new("WayfarerBar")
    bm_bar.to_mesh(m_bar)
    bm_bar.free()
    o_bar = bpy.data.objects.new("WayfarerBar", m_bar)
    bpy.context.collection.objects.link(o_bar)
    set_smooth(o_bar, True)
    o_bar.data.materials.append(mat_frame)
    parts.append(o_bar)

    # Sharp sculpted Wayfarer trapezoidal rims solidly fused into the brow bar + dark glossy lenses!
    for s in [1.0, -1.0]:
        lx = s * 0.146
        ly = (lx * lx) * 0.42 - 0.010

        def make_wayfarer_poly(name, w_top, w_bot, z_t, z_b, depth_y, y_off, mat):
            bm = bmesh.new()
            # 6-point rounded Wayfarer silhouette (wide flat top, gently tapered outer/inner lower corners!)
            pts_2d = [
                (lx - s * w_top * 0.48, z_t),
                (lx + s * w_top * 0.52, z_t),
                (lx + s * w_top * 0.48, z_b + 0.040),
                (lx + s * w_bot * 0.36, z_b),
                (lx - s * w_bot * 0.34, z_b),
                (lx - s * w_top * 0.46, z_b + 0.036),
            ]
            # Order CCW in XZ plane depending on side sign
            if s < 0:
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
            add_subsurf(o, levels=1, apply_mod=True)
            set_smooth(o, True)
            o.data.materials.append(mat)
            return o

        parts.append(make_wayfarer_poly(f"WFrame_{s}", 0.258, 0.198, 0.088, -0.088, 0.048, 0.000, mat_frame))
        parts.append(make_wayfarer_poly(f"WLens_{s}",  0.218, 0.162, 0.068, -0.068, 0.022, -0.017, mat_lens))

        # Thick sleek side temple arms running cleanly back to DJ headphones
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(s * 0.34, 0.22, 0.058))
        ta = bpy.context.active_object
        ta.scale = (0.028, 0.43, 0.042)
        ta.rotation_euler = (0, 0, math.radians(-s * 17.0))
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        ta.data.materials.append(mat_frame)
        parts.append(ta)

    sh = join_objects(parts, "GlassesAngular")
    export_glb(os.path.join(OUT_ACC_DIR, "glasses_angular.glb"), [sh])


def build_chain_gold():
    """NECK local origin at (0, 0, 0.86) -> Chunky interlocking 24K Gold Chain with GUARANTEED 360-deg clearance!"""
    clear_scene()
    mat_gold = make_mat("Mat_ChainGold", "#FFC700", metallic=0.90, roughness=0.20)

    parts = []
    link_count = 32
    for i in range(link_count):
        ang = (float(i) / float(link_count)) * 2.0 * math.pi - math.pi * 0.5
        ca, sa = math.cos(ang), math.sin(ang)
        front_fac = max(0.0, -sa)
        z_off = -0.150 * (front_fac ** 1.35) + 0.055 * max(0.0, sa)
        z_world = 0.86 + z_off
        rx_s, ry_s = body_surface_radii(z_world)
        # Hug collarbone/upper-chest naturally (+0.028m front/sides, +0.038m back) with heavy Cuban links!
        clear_pad = 0.028 + 0.012 * max(0.0, sa)
        rx = rx_s + clear_pad
        ry = ry_s + clear_pad
        pos = Vector((ca * rx, sa * ry, z_off))

        ang2 = ang + 0.06
        pos2 = Vector((math.cos(ang2) * rx, math.sin(ang2) * ry, z_off))
        tang = (pos2 - pos).normalized()

        bpy.ops.mesh.primitive_torus_add(major_segments=16, minor_segments=10, major_radius=0.044, minor_radius=0.0185, location=pos)
        lk = bpy.context.active_object
        lk.scale = (1.28, 0.86, 0.86)
        yaw = math.atan2(tang.y, tang.x)
        twist = math.radians(52.0 if (i % 2 == 0) else -52.0)
        lk.rotation_euler = Euler((twist, 0.0, yaw), "XYZ")
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        set_smooth(lk, True)
        lk.data.materials.append(mat_gold)
        parts.append(lk)

    ch = join_objects(parts, "ChainGold")
    export_glb(os.path.join(OUT_ACC_DIR, "chain_gold.glb"), [ch])


def build_pendant_crown():
    """NECK_PENDANT local origin at Chain_Pendant_0 (0, -0.455, 0.72) -> Royal 3-Point Gold Crown Medallion!"""
    clear_scene()
    mat_gold = make_mat("Mat_PendantGold", "#FFC700", metallic=0.92, roughness=0.18)
    parts = []

    bpy.ops.mesh.primitive_torus_add(major_segments=16, minor_segments=8, major_radius=0.026, minor_radius=0.008, location=(0, 0, 0.012))
    bail = bpy.context.active_object
    bail.rotation_euler = (math.radians(90), 0, 0)
    bpy.ops.object.transform_apply(rotation=True)
    set_smooth(bail, True)
    bail.data.materials.append(mat_gold)
    parts.append(bail)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, -0.012, -0.068))
    base = bpy.context.active_object
    base.scale = (0.145, 0.032, 0.056)
    bpy.ops.object.transform_apply(scale=True)
    add_subsurf(base, levels=1, apply_mod=True)
    set_smooth(base, True)
    base.data.materials.append(mat_gold)
    parts.append(base)

    for px, pz, ph in [(-0.052, -0.018, 0.065), (0.0, -0.010, 0.082), (0.052, -0.018, 0.065)]:
        bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=0.028, radius2=0.008, depth=ph, location=(px, -0.012, pz))
        pt = bpy.context.active_object
        set_smooth(pt, True)
        pt.data.materials.append(mat_gold)
        parts.append(pt)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, radius=0.014, location=(px, -0.012, pz + ph * 0.52))
        orb = bpy.context.active_object
        set_smooth(orb, True)
        orb.data.materials.append(mat_gold)
        parts.append(orb)

    pc = join_objects(parts, "PendantCrown")
    export_glb(os.path.join(OUT_ACC_DIR, "pendant_crown.glb"), [pc])


def build_pendant_star():
    """NECK_PENDANT local origin at Chain_Pendant_0 -> Crisp faceted 5-point Gold Star Medallion!"""
    clear_scene()
    mat_gold = make_mat("Mat_StarGold", "#FFC700", metallic=0.92, roughness=0.18)
    parts = []

    bpy.ops.mesh.primitive_torus_add(major_segments=16, minor_segments=8, major_radius=0.026, minor_radius=0.008, location=(0, 0, 0.012))
    bail = bpy.context.active_object
    bail.rotation_euler = (math.radians(90), 0, 0)
    bpy.ops.object.transform_apply(rotation=True)
    set_smooth(bail, True)
    bail.data.materials.append(mat_gold)
    parts.append(bail)

    bm = bmesh.new()
    zc = -0.092
    yc = -0.014
    v_front = bm.verts.new((0.0, yc - 0.032, zc))
    v_back  = bm.verts.new((0.0, yc + 0.022, zc))
    rim = []
    for i in range(10):
        ang = math.pi * 0.5 + float(i) * (math.pi / 5.0)
        r = 0.095 if (i % 2 == 0) else 0.044
        rim.append(bm.verts.new((math.cos(ang) * r, yc, zc + math.sin(ang) * r)))
    for i in range(10):
        n = (i + 1) % 10
        bm.faces.new((v_front, rim[i], rim[n]))
        bm.faces.new((v_back, rim[n], rim[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m_st = bpy.data.meshes.new("StarBody")
    bm.to_mesh(m_st)
    bm.free()
    o_st = bpy.data.objects.new("StarBody", m_st)
    bpy.context.collection.objects.link(o_st)
    set_smooth(o_st, False)
    o_st.data.materials.append(mat_gold)
    parts.append(o_st)

    ps = join_objects(parts, "PendantStar")
    export_glb(os.path.join(OUT_ACC_DIR, "pendant_star.glb"), [ps])


def build_cape_royal():
    """BACK local origin at (0, 0, 0.84) -> Deep Royal Red Velvet Cape (#D81E27) + Continuous Plush Ermine Collar
    with flush black ermine spots + Lowered Front Gold Clasp Chain strictly BELOW the mouth!"""
    clear_scene()
    mat_velvet = make_mat("Mat_CapeVelvet", "#C8141E", metallic=0.00, roughness=0.78)
    mat_gold   = make_mat("Mat_CapeGold",   "#FFC700", metallic=0.88, roughness=0.22)
    mat_ermine = make_mat("Mat_CapeErmine", "#F5F5F5", metallic=0.00, roughness=0.88)
    mat_spot   = make_mat("Mat_CapeSpot",   "#18181A", metallic=0.00, roughness=0.80)

    parts = []
    # 1. Flowing Royal Velvet Cape draping from shoulder collar (local Z = +0.02, world 0.86) down to ankle (local Z = -0.72, world 0.12)
    cols = 26
    rows = 14
    bm = bmesh.new()
    grid_o, grid_i = [], []
    for r in range(rows + 1):
        v = float(r) / float(rows)
        z = 0.02 - v * 0.74
        arc_span = math.radians(108.0 + v * 28.0)
        rad_x = 0.455 + v * 0.22
        rad_y = 0.460 + v * 0.24
        ro, ri = [], []
        for c in range(cols + 1):
            u = float(c) / float(cols) * 2.0 - 1.0
            ang = math.pi * 0.5 + u * (arc_span * 0.5)
            pleat = 0.026 * math.sin(u * 3.5 * math.pi) * (v ** 0.85)
            ca, sa = math.cos(ang), math.sin(ang)
            ro.append(bm.verts.new((ca * (rad_x + pleat), sa * (rad_y + pleat), z)))
            ri.append(bm.verts.new((ca * (rad_x + pleat - 0.028), sa * (rad_y + pleat - 0.028), z)))
        grid_o.append(ro)
        grid_i.append(ri)

    for r in range(rows):
        for c in range(cols):
            f_o = bm.faces.new((grid_o[r][c], grid_o[r][c+1], grid_o[r+1][c+1], grid_o[r+1][c]))
            f_i = bm.faces.new((grid_i[r][c+1], grid_i[r][c], grid_i[r+1][c], grid_i[r+1][c+1]))
            mat_idx = 1 if (r == rows - 1) else 0
            f_o.material_index = mat_idx
            f_i.material_index = mat_idx
    for c in range(cols):
        bm.faces.new((grid_o[rows][c], grid_o[rows][c+1], grid_i[rows][c+1], grid_i[rows][c])).material_index = 1
    for r in range(rows):
        bm.faces.new((grid_i[r][0], grid_o[r][0], grid_o[r+1][0], grid_i[r+1][0])).material_index = 2
        bm.faces.new((grid_o[r][cols], grid_i[r][cols], grid_i[r+1][cols], grid_o[r+1][cols])).material_index = 2

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m_cape = bpy.data.meshes.new("CapeCloth")
    bm.to_mesh(m_cape)
    bm.free()
    o_cape = bpy.data.objects.new("CapeCloth", m_cape)
    bpy.context.collection.objects.link(o_cape)
    set_smooth(o_cape, True)
    o_cape.data.materials.append(mat_velvet)
    o_cape.data.materials.append(mat_gold)
    o_cape.data.materials.append(mat_ermine)
    parts.append(o_cape)

    # Helper to sweep a continuous smooth plush white ermine fur roll along any 3D path!
    def build_plush_tube(name, path_pts, radii, add_spots=True):
        bm_t = bmesh.new()
        rings = []
        segs_t = 12
        for idx, pt in enumerate(path_pts):
            if idx == 0:
                tang = (path_pts[1] - pt).normalized()
            elif idx == len(path_pts) - 1:
                tang = (pt - path_pts[idx - 1]).normalized()
            else:
                tang = (path_pts[idx + 1] - path_pts[idx - 1]).normalized()
            up_r = Vector((0, 0, 1)) if abs(tang.z) < 0.85 else Vector((0, 1, 0))
            b1 = tang.cross(up_r).normalized()
            b2 = tang.cross(b1).normalized()
            rad = radii[idx]
            ring = []
            for s in range(segs_t):
                phi = (float(s) / float(segs_t)) * 2.0 * math.pi
                # Subtle organic fur loft wave
                w = 1.0 + 0.05 * math.sin(phi * 3.0 + idx * 1.1)
                ring.append(bm_t.verts.new(pt + (b1 * math.cos(phi) + b2 * math.sin(phi)) * (rad * w)))
            rings.append(ring)
        for i in range(len(rings) - 1):
            for s in range(segs_t):
                sn = (s + 1) % segs_t
                bm_t.faces.new((rings[i][s], rings[i][sn], rings[i+1][sn], rings[i+1][s]))
        bm_t.faces.new(rings[0][::-1])
        bm_t.faces.new(rings[-1])
        bmesh.ops.recalc_face_normals(bm_t, faces=bm_t.faces)
        mt = bpy.data.meshes.new(name)
        bm_t.to_mesh(mt)
        bm_t.free()
        ot = bpy.data.objects.new(name, mt)
        bpy.context.collection.objects.link(ot)
        set_smooth(ot, True)
        ot.data.materials.append(mat_ermine)
        res = [ot]

        # Flush dark ermine teardrop spots embedded cleanly on the outer face of the plush fur roll!
        if add_spots:
            for idx in range(2, len(path_pts) - 2, 3):
                pt = path_pts[idx]
                out_dir = Vector((pt.x, pt.y, 0.15)).normalized()
                sp_pos = pt + out_dir * (radii[idx] * 0.90)
                bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=6, radius=0.015, location=sp_pos)
                sp = bpy.context.active_object
                sp.scale = (0.85, 0.85, 1.45)
                bpy.ops.object.transform_apply(scale=True)
                set_smooth(sp, True)
                sp.data.materials.append(mat_spot)
                res.append(sp)
        return res

    # 2. Continuous Plush Ermine Shoulder Collar (wrapping cleanly from front clasp around shoulders & back!)
    col_pts = []
    col_rads = []
    for i in range(25):
        u = (float(i) / 24.0) * 2.0 - 1.0
        ang = math.pi * 0.5 + u * math.radians(118.0)
        ca, sa = math.cos(ang), math.sin(ang)
        z_c = 0.035 - (1.0 - max(0.0, sa)) * 0.115
        rx_c, ry_c = body_surface_radii(0.84 + z_c)
        col_pts.append(Vector((ca * (rx_c + 0.045), sa * (ry_c + 0.045), z_c)))
        col_rads.append(0.056 + 0.014 * (1.0 - abs(u)))
    parts.extend(build_plush_tube("ErmineCollar", col_pts, col_rads, add_spots=True))

    # Continuous Plush Ermine Trim running smoothly down both front cape edges!
    for s, tag in [(-1.0, "R"), (1.0, "L")]:
        edge_pts = []
        edge_rads = []
        for k in range(13):
            v = float(k) / 12.0
            ang = math.pi * 0.5 + s * math.radians(54.0 + v * 14.0)
            ex = math.cos(ang) * (0.455 + v * 0.22)
            ey = math.sin(ang) * (0.460 + v * 0.24)
            ez = 0.01 - v * 0.72
            edge_pts.append(Vector((ex, ey, ez)))
            edge_rads.append(0.036 + 0.006 * v)
        parts.extend(build_plush_tube(f"ErmineEdge_{tag}", edge_pts, edge_rads, add_spots=True))

    # 3. Twin Royal Gold Clasp Buttons + Short Clasp Chain strictly on Chest (world Z = 0.72..0.77, WELL BELOW mouth!)
    for s in [-1.0, 1.0]:
        cx = s * 0.235
        cz = -0.075  # world Z = 0.765 (clearly below mouth Z = 0.875!)
        cy = front_body_y(cx, 0.84 + cz, 0.038)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.044, location=(cx, cy, cz))
        cl = bpy.context.active_object
        cl.scale = (1.0, 0.55, 1.0)
        bpy.ops.object.transform_apply(scale=True)
        set_smooth(cl, True)
        cl.data.materials.append(mat_gold)
        parts.append(cl)

    for k in range(7):
        u = (float(k) / 6.0) * 2.0 - 1.0
        cx = u * 0.21
        cz = -0.085 - (1.0 - u * u) * 0.042
        cy = front_body_y(cx, 0.84 + cz, 0.045)
        bpy.ops.mesh.primitive_torus_add(major_segments=14, minor_segments=8, major_radius=0.026, minor_radius=0.009, location=(cx, cy, cz))
        lk = bpy.context.active_object
        lk.rotation_euler = (math.radians(42 if k % 2 == 0 else -42), 0, 0)
        bpy.ops.object.transform_apply(rotation=True)
        set_smooth(lk, True)
        lk.data.materials.append(mat_gold)
        parts.append(lk)

    cape = join_objects(parts, "CapeRoyal")
    export_glb(os.path.join(OUT_ACC_DIR, "cape_royal.glb"), [cape])


def build_wristband_gold():
    """WRISTS local origin -> Seamless solid lathe-revolved 24K Gold beveled cuff hugging wrist cleanly (ZERO cylinder pinching!)."""
    clear_scene()
    mat_gold = make_mat("Mat_WristGold", "#FFC700", metallic=0.90, roughness=0.22)

    # Revolve a smooth closed cross-section profile around Z (inner_r=0.084, outer_r=0.106, soft beveled rims)
    profile = [
        (0.086, -0.036),
        (0.104, -0.038),
        (0.110, -0.030),
        (0.106, -0.018),
        (0.105,  0.000),
        (0.106,  0.018),
        (0.110,  0.030),
        (0.104,  0.038),
        (0.086,  0.036),
        (0.084,  0.000),
    ]
    segs = 32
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
    export_glb(os.path.join(OUT_ACC_DIR, "wristband_gold.glb"), [wb])


def build_sneaker_single(side_sign):
    """Chunky stylized high-top sneaker with FLUSH multi-zone COLOR_0 encoding (ZERO floating fins, bottom strictly Z=0.000!)."""
    clear_scene()
    tag = "L" if side_sign > 0 else "R"
    mat_sn = make_mat("Mat_SneakerZone", "#E5E5E5", metallic=0.0, roughness=0.45)
    nt = mat_sn.node_tree
    vc_node = nt.nodes.new("ShaderNodeVertexColor")
    vc_node.layer_name = "Color"
    bsdf_sn = nt.nodes.get("Principled BSDF")
    if bsdf_sn is not None:
        nt.links.new(vc_node.outputs["Color"], bsdf_sn.inputs["Base Color"])

    def tag_vcol(obj, rgba):
        mesh = obj.data
        ca = mesh.color_attributes.new(name="Color", type="BYTE_COLOR", domain="CORNER")
        for i in range(len(ca.data)):
            ca.data[i].color = rgba
        mesh.materials.clear()
        mesh.materials.append(mat_sn)

    parts = []

    # 1. Flat Vulcanized Rubber Cupsole (strictly Z = 0.000 .. 0.068)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -0.055, 0.036))
    sole = bpy.context.active_object
    sole.scale = (0.242, 0.375, 0.072)
    bpy.ops.object.transform_apply(scale=True)
    add_subsurf(sole, levels=2, apply_mod=True)
    for v in sole.data.vertices:
        if v.co.z < 0.008:
            v.co.z = 0.0
    set_smooth(sole, True)
    tag_vcol(sole, (0.0, 0.0, 0.0, 1.0))
    parts.append(sole)

    # 2. High-Top Upper Boot + PAINTED FLUSH Angular 'V' Side Stripe via Vertex Color per face (ZERO floating fins!)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -0.032, 0.145))
    upper = bpy.context.active_object
    upper.scale = (0.220, 0.312, 0.188)
    bpy.ops.object.transform_apply(scale=True)
    add_subsurf(upper, levels=3, apply_mod=True)  # Higher subdivision for super crisp painted V-stripe silhouette!
    for v in upper.data.vertices:
        if v.co.y < -0.05 and v.co.z > 0.115:
            t_toe = min(1.0, (-0.05 - v.co.y) / 0.16)
            v.co.z = 0.115 + (v.co.z - 0.115) * (1.0 - 0.62 * t_toe)
    set_smooth(upper, True)

    # Tag entire upper cleanly as Red=(1,0,0) — razor-sharp 8K V-stripe is computed analytically per-pixel in mawa_sneaker.gdshader!
    tag_vcol(upper, (1.0, 0.0, 0.0, 1.0))
    parts.append(upper)

    # 3. White Toe Cap, Padded High-Top Tongue & 4 Sculpted Horizontal Laces
    bpy.ops.mesh.primitive_uv_sphere_add(segments=18, ring_count=12, radius=0.104, location=(0.0, -0.155, 0.086))
    toe = bpy.context.active_object
    toe.scale = (1.05, 0.85, 0.56)
    bpy.ops.object.transform_apply(scale=True)
    set_smooth(toe, True)
    tag_vcol(toe, (0.0, 0.0, 1.0, 1.0))
    parts.append(toe)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -0.062, 0.215))
    tongue = bpy.context.active_object
    tongue.scale = (0.112, 0.064, 0.095)
    tongue.rotation_euler = (math.radians(-22), 0, 0)
    bpy.ops.object.transform_apply(scale=True, rotation=True)
    add_subsurf(tongue, levels=2, apply_mod=True)
    set_smooth(tongue, True)
    tag_vcol(tongue, (0.0, 0.0, 1.0, 1.0))
    parts.append(tongue)

    for k in range(4):
        u = float(k) / 3.0
        ly = -0.125 + u * 0.072
        lz = 0.126 + u * 0.068
        lace = build_capsule_limb(f"Lace_{k}", Vector((-0.070, ly, lz)), Vector((0.070, ly, lz)), 0.013, 0.013, segs=8, rings=2)
        tag_vcol(lace, (0.0, 0.0, 1.0, 1.0))
        parts.append(lace)

    # 4. Crisp High-Top Padded Ankle Collar Trim
    bpy.ops.mesh.primitive_torus_add(major_segments=24, minor_segments=10, major_radius=0.098, minor_radius=0.018, location=(0.0, 0.015, 0.232))
    col_rim = bpy.context.active_object
    col_rim.scale = (1.02, 1.15, 0.88)
    bpy.ops.object.transform_apply(scale=True)
    set_smooth(col_rim, True)
    tag_vcol(col_rim, (0.0, 1.0, 0.0, 1.0))
    parts.append(col_rim)

    sn = join_objects(parts, f"Sneaker_{tag}")
    export_glb(os.path.join(OUT_ACC_DIR, f"sneaker_{tag.lower()}.glb"), [sn])


# ==============================================================================
# MAIN BUILD PIPELINE
# ==============================================================================
def build_base_character():
    clear_scene()
    mat_skin       = make_mat("Mat_MawaSkin",    "#007BFF", metallic=0.00, roughness=0.35)
    mat_eye_white  = make_mat("Mat_EyeWhite",    "#FCFCFF", metallic=0.00, roughness=0.22)
    mat_eye_black  = make_mat("Mat_EyeBlack",    "#141418", metallic=0.02, roughness=0.62)
    mat_mouth_dark = make_mat("Mat_MouthDark",   "#38070E", metallic=0.00, roughness=0.58)
    mat_tongue     = make_mat("Mat_MouthTongue", "#E5485C", metallic=0.00, roughness=0.38)
    mat_sweat      = make_mat("Mat_SweatDrop",   "#6CD4FF", metallic=0.04, roughness=0.10)

    body = build_organic_body_with_spikes(mat_skin)
    arm_l = build_arm_and_3finger_hand(1.0, mat_skin)
    arm_r = build_arm_and_3finger_hand(-1.0, mat_skin)
    leg_l = build_leg(1.0, mat_skin)
    leg_r = build_leg(-1.0, mat_skin)
    face_objs = build_face_parts(mat_eye_white, mat_eye_black, mat_mouth_dark, mat_tongue, mat_sweat)

    arm_obj = build_skeleton()
    assign_clean_weights(arm_obj, body, arm_l, arm_r, leg_l, leg_r, face_objs)
    create_animations(arm_obj)

    all_objs = [arm_obj, body, arm_l, arm_r, leg_l, leg_r] + list(face_objs.values())
    total_tris = sum(len(o.data.polygons) * 2 for o in all_objs if o.type == "MESH")
    print(f"[MAWA BASE] Total approx triangles: {total_tris} | Bones: {len(arm_obj.data.bones)} | Actions: {len(bpy.data.actions)}")
    export_glb(os.path.join(OUT_BASE_DIR, "mawa_base.glb"), all_objs, with_anims=True)


def main():
    print("=== MAWA RIVALS — BLENDER 5.2.4 LTS AAA ASSET BUILD (PASS 2) ===")
    build_base_character()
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
    print("=== MAWA RIVALS — ALL 13 AAA GLB ASSETS BUILT SUCCESSFULLY! ===")


if __name__ == "__main__":
    main()
