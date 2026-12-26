"""
MAWA RIVALS — PIXAR COLLECTOR 3D PROP GENERATOR (Blender 5.2.4 LTS Strict API)
==============================================================================
Generates 2 bespoke, multi-piece, BVH-AO-baked stylized Pixar 3D arena props:
  1. assets/props/mystery_gift_box.glb   (Royal Chest Gift Box: beveled base + lid,
     8 gold corner brackets, cross ribbons, glowing seam, front 3-point Crown Latch
     with keyhole, sculpted top 3D Bow + Mini Crown!)
  2. assets/props/auto_sentry_turret.glb (Spider-Tripod Minigun Sentry: 4 articulated
     legs with gold armored feet, glowing LED status ring, rotating TurretHead with
     crown, targeting visor & side gold ammo drum, and spinning 6-barrel RotaryBarrel!)

Blender 5.2.4 LTS Strict Compliance:
  - ZERO mesh.use_auto_smooth
  - export_vertex_color="ACTIVE" with Principled BSDF.Base Color unlinked so
    Godot reads pure BVH AO in COLOR.r while preserving crisp per-material slots!
"""

import math
import os
import bpy
import bmesh
from mathutils import Vector, Euler, Matrix
from mathutils.bvhtree import BVHTree

PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
OUT_PROPS_DIR = os.path.join(PROJECT_ROOT, "assets", "props")
os.makedirs(OUT_PROPS_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def hex_to_rgba(hex_str, alpha=1.0):
    s = hex_str.lstrip("#")
    def srgb_to_lin(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    r = srgb_to_lin(int(s[0:2], 16) / 255.0)
    g = srgb_to_lin(int(s[2:4], 16) / 255.0)
    b = srgb_to_lin(int(s[4:6], 16) / 255.0)
    return (r, g, b, alpha)


def make_mat(name, hex_col, metallic=0.0, roughness=0.45, emission_hex=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF") if nt else None
    if bsdf:
        bsdf.inputs["Base Color"].default_value = hex_to_rgba(hex_col)
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        if emission_hex and emission_strength > 0.0:
            if "Emission Color" in bsdf.inputs:
                bsdf.inputs["Emission Color"].default_value = hex_to_rgba(emission_hex)
            if "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def set_smooth(obj, smooth=True):
    mesh = obj.data
    mesh.polygons.foreach_set("use_smooth", [smooth] * len(mesh.polygons))
    mesh.update()


def add_bevel(obj, width=0.012, segments=2, apply_mod=True):
    mod = obj.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(28.0)
    if apply_mod:
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)


def join_objects(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    res = bpy.context.active_object
    res.name = name
    # Guarantee object origin is strictly at world (0,0,0) so parent-child offsets are 100% exact!
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return res


def bake_bvh_ao(target_obj, occluder_objs, max_dist=0.22, strength=0.68):
    """Raytraced multi-hemisphere BVH AO baked into active BYTE_COLOR vertex color attribute."""
    bm_occ = bmesh.new()
    deps = bpy.context.evaluated_depsgraph_get()
    for o in occluder_objs:
        eo = o.evaluated_get(deps)
        me = eo.to_mesh()
        bm_tmp = bmesh.new()
        bm_tmp.from_mesh(me)
        bmesh.ops.transform(bm_tmp, matrix=o.matrix_world, verts=bm_tmp.verts)
        for v in bm_tmp.verts:
            bm_occ.verts.new(v.co)
        bm_occ.verts.ensure_lookup_table()
        off = len(bm_occ.verts) - len(bm_tmp.verts)
        for f in bm_tmp.faces:
            try:
                bm_occ.faces.new([bm_occ.verts[off + v.index] for v in f.verts])
            except ValueError:
                pass
        bm_tmp.free()
        eo.to_mesh_clear()

    bvh = BVHTree.FromBMesh(bm_occ)
    bm_occ.free()

    # Golden-spiral hemisphere sample rays (22 rays = smooth studio occlusion, ultra fast!)
    n_rays = 22
    golden = math.pi * (3.0 - math.sqrt(5.0))
    hemi_dirs = []
    for i in range(n_rays):
        z = 0.14 + 0.84 * (float(i) + 0.5) / float(n_rays)
        r = math.sqrt(max(0.0, 1.0 - z * z))
        theta = golden * float(i)
        hemi_dirs.append(Vector((math.cos(theta) * r, math.sin(theta) * r, z)).normalized())

    mesh = target_obj.data
    mw = target_obj.matrix_world
    nmat = mw.to_3x3().inverted_safe().transposed()
    v_ao = [1.0] * len(mesh.vertices)

    for idx, v in enumerate(mesh.vertices):
        wp = mw @ v.co
        wn = (nmat @ v.normal).normalized()
        if wn.length < 1e-4:
            wn = Vector((0.0, 0.0, 1.0))
        up_ref = Vector((0.0, 0.0, 1.0)) if abs(wn.z) < 0.9 else Vector((1.0, 0.0, 0.0))
        tx = wn.cross(up_ref).normalized()
        ty = wn.cross(tx).normalized()
        occ = 0.0
        for d in hemi_dirs:
            rd = (tx * d.x + ty * d.y + wn * d.z).normalized()
            hit = bvh.ray_cast(wp + wn * 0.0035, rd, max_dist)
            if hit[0] is not None:
                occ += (1.0 - hit[3] / max_dist) ** 1.35
        v_ao[idx] = max(0.20, 1.0 - (occ / float(n_rays)) * strength * 1.45)

    # Ensure active BYTE_COLOR color attribute
    if "Color" in mesh.color_attributes:
        mesh.color_attributes.remove(mesh.color_attributes["Color"])
    ca = mesh.color_attributes.new(name="Color", type="BYTE_COLOR", domain="CORNER")
    mesh.color_attributes.active_color = ca
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            vi = mesh.loops[li].vertex_index
            a = v_ao[vi]
            ca.data[li].color = (a, a, a, 1.0)
    mesh.update()


def export_glb(filepath, objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        use_selection=True,
        export_apply=False,
        export_normals=True,
        export_vertex_color="ACTIVE",
        export_materials="EXPORT",
        export_yup=True,
    )
    print(f"[MAWA PROPS] Exported {filepath} ({os.path.getsize(filepath)} bytes)")


def build_mini_crown(name_prefix, center, scale_xyz, mat_gold, is_flat_front=False):
    """Sculpts a crisp stylized 3-point Royal Gold Crown with rounded finial pearls!"""
    parts = []
    sx, sy, sz = scale_xyz
    cx, cy, cz = center

    if is_flat_front:
        # Curved front-latch crown emblem (wide 3-point crest hugging the front lid face!)
        bm = bmesh.new()
        segs = 18
        r_b = []
        r_t = []
        r_bb = []
        r_tb = []
        thick = 0.022 * sy
        for i in range(segs + 1):
            u = (float(i) / float(segs)) * 2.0 - 1.0  # -1..1
            x = cx + u * 0.088 * sx
            # 3 crisp crown peaks at u = -0.86, 0.0, +0.86!
            p_mid = math.exp(-((u / 0.25) ** 2)) * 0.088
            p_side = (math.exp(-(((abs(u) - 0.86) / 0.24) ** 2))) * 0.068
            h_top = (0.032 + max(p_mid, p_side)) * sz
            z_b = cz
            z_t = cz + h_top
            y_f = cy - thick * 0.5
            y_bk = cy + thick * 0.5
            r_b.append(bm.verts.new((x, y_f, z_b)))
            r_t.append(bm.verts.new((x, y_f, z_t)))
            r_bb.append(bm.verts.new((x, y_bk, z_b)))
            r_tb.append(bm.verts.new((x, y_bk, z_t)))
        for i in range(segs):
            bm.faces.new((r_b[i], r_b[i + 1], r_t[i + 1], r_t[i]))
            bm.faces.new((r_bb[i + 1], r_bb[i], r_tb[i], r_tb[i + 1]))
            bm.faces.new((r_t[i], r_t[i + 1], r_tb[i + 1], r_tb[i]))
            bm.faces.new((r_bb[i], r_bb[i + 1], r_b[i + 1], r_b[i]))
        bm.faces.new((r_bb[0], r_b[0], r_t[0], r_tb[0]))
        bm.faces.new((r_b[-1], r_bb[-1], r_tb[-1], r_t[-1]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        m = bpy.data.meshes.new(f"{name_prefix}_crest")
        bm.to_mesh(m)
        bm.free()
        o = bpy.data.objects.new(f"{name_prefix}_crest", m)
        bpy.context.collection.objects.link(o)
        add_bevel(o, width=0.004, segments=2, apply_mod=True)
        set_smooth(o, True)
        o.data.materials.append(mat_gold)
        parts.append(o)

        for px_u, pz_h in [(-0.86, 0.103), (0.0, 0.124), (0.86, 0.103)]:
            bpy.ops.mesh.primitive_uv_sphere_add(
                segments=12, ring_count=8, radius=0.015 * sx,
                location=(cx + px_u * 0.088 * sx, cy, cz + pz_h * sz)
            )
            orb = bpy.context.active_object
            set_smooth(orb, True)
            orb.data.materials.append(mat_gold)
            parts.append(orb)
        return parts

    # Full 3D circular 3-point Royal Mini-Crown (for Top Bow & Turret Helmet!)
    segs = 36
    bm = bmesh.new()
    r_bot = 0.068 * sx
    r_top = 0.088 * sx
    h_band = 0.036 * sz
    h_peak = 0.102 * sz
    r_bo, r_to, r_bi, r_ti = [], [], [], []
    for i in range(segs):
        ang = (float(i) / float(segs)) * 2.0 * math.pi - math.pi * 0.5
        ca, sa = math.cos(ang), math.sin(ang)
        # 5-point radial crown (reads identically as 3 bold peaks from front & 3/4 view!)
        wave = 0.5 + 0.5 * math.cos(5.0 * (ang + math.pi * 0.5))
        peak_h = h_band + (h_peak - h_band) * (wave ** 2.15)
        r_pk = r_bot + (r_top - r_bot) * (peak_h / h_peak)
        r_bo.append(bm.verts.new((cx + ca * r_bot, cy + sa * r_bot, cz)))
        r_to.append(bm.verts.new((cx + ca * r_pk, cy + sa * r_pk, cz + peak_h)))
        r_bi.append(bm.verts.new((cx + ca * (r_bot * 0.72), cy + sa * (r_bot * 0.72), cz)))
        r_ti.append(bm.verts.new((cx + ca * (r_pk * 0.76), cy + sa * (r_pk * 0.76), cz + peak_h)))
    for i in range(segs):
        n = (i + 1) % segs
        bm.faces.new((r_bo[i], r_bo[n], r_to[n], r_to[i]))
        bm.faces.new((r_to[i], r_to[n], r_ti[n], r_ti[i]))
        bm.faces.new((r_ti[i], r_ti[n], r_bi[n], r_bi[i]))
        bm.faces.new((r_bi[i], r_bi[n], r_bo[n], r_bo[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m = bpy.data.meshes.new(f"{name_prefix}_ring")
    bm.to_mesh(m)
    bm.free()
    o = bpy.data.objects.new(f"{name_prefix}_ring", m)
    bpy.context.collection.objects.link(o)
    set_smooth(o, True)
    o.data.materials.append(mat_gold)
    parts.append(o)

    # Molded bottom base torus band
    bpy.ops.mesh.primitive_torus_add(
        major_segments=28, minor_segments=10,
        major_radius=r_bot * 1.02, minor_radius=0.011 * sx,
        location=(cx, cy, cz + 0.008 * sz)
    )
    band = bpy.context.active_object
    set_smooth(band, True)
    band.data.materials.append(mat_gold)
    parts.append(band)

    # 5 Finial Orbs on the peaks
    for k in range(5):
        ang = -math.pi * 0.5 + float(k) * (2.0 * math.pi / 5.0)
        bpy.ops.mesh.primitive_uv_sphere_add(
            segments=12, ring_count=8, radius=0.0145 * sx,
            location=(cx + math.cos(ang) * r_top * 0.96, cy + math.sin(ang) * r_top * 0.96, cz + h_peak + 0.008 * sz)
        )
        orb = bpy.context.active_object
        set_smooth(orb, True)
        orb.data.materials.append(mat_gold)
        parts.append(orb)
    return parts


def build_ribbon_loop(name, side_sign, mat_gold, z_base=0.452):
    """Builds a sculpted curved 3D gift-bow ribbon loop with inner curl & lush thickness."""
    bm = bmesh.new()
    steps = 26
    prev = None
    for i in range(steps + 1):
        u = float(i) / float(steps)  # 0..1 around teardrop loop
        ang = u * 2.0 * math.pi
        s_half = max(0.0, math.sin(ang * 0.5))
        # Plump heart/teardrop loop extending outward to |x| = 0.215, arching up to +0.115
        lx = side_sign * (0.020 + 0.195 * (s_half ** 1.15))
        lz = z_base + 0.025 + 0.092 * s_half * (0.65 + 0.48 * math.cos(ang))
        ly = 0.012 * math.sin(ang)
        # Tangent along loop for ribbon twist
        ang_n = min(1.0, u + 0.01) * 2.0 * math.pi
        if u > 0.98:
            ang_n = (u - 0.01) * 2.0 * math.pi
        s_half_n = max(0.0, math.sin(ang_n * 0.5))
        nx = side_sign * (0.020 + 0.195 * (s_half_n ** 1.15))
        nz = z_base + 0.025 + 0.092 * s_half_n * (0.65 + 0.48 * math.cos(ang_n))
        sign_t = -1.0 if u > 0.98 else 1.0
        tang = Vector(((nx - lx) * sign_t, 0.0, (nz - lz) * sign_t))
        if tang.length < 1e-5:
            tang = Vector((side_sign, 0.0, 0.0))
        else:
            tang.normalize()
        out_n = Vector((side_sign * -tang.z, 0.0, side_sign * tang.x)).normalized()

        # Ribbon width widens gracefully at outer belly of the loop!
        half_w = 0.032 + 0.036 * math.sin(u * math.pi)
        half_t = 0.012
        c = Vector((lx, ly, lz))
        ring = []
        for s in range(10):
            phi = (float(s) / 10.0) * 2.0 * math.pi
            cp, sp = math.cos(phi), math.sin(phi)
            pt = c + out_n * (cp * half_t) + Vector((0.0, sp * half_w, 0.0))
            ring.append(bm.verts.new(pt))
        if prev is not None:
            for s in range(10):
                sn = (s + 1) % 10
                bm.faces.new((prev[s], prev[sn], ring[sn], ring[s]))
        prev = ring
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m = bpy.data.meshes.new(name)
    bm.to_mesh(m)
    bm.free()
    o = bpy.data.objects.new(name, m)
    bpy.context.collection.objects.link(o)
    set_smooth(o, True)
    o.data.materials.append(mat_gold)
    return o


# ==============================================================================
# 1. MYSTERY GIFT BOX (assets/props/mystery_gift_box.glb)
# ==============================================================================
def build_mystery_gift_box():
    clear_scene()
    mat_body = make_mat("Mat_PropBody", "#5B1FD6", metallic=0.04, roughness=0.40)
    mat_trim = make_mat("Mat_PropTrim", "#FFC700", metallic=0.88, roughness=0.24)
    mat_glow = make_mat("Mat_PropGlow", "#FF2AD4", metallic=0.00, roughness=0.14, emission_hex="#FF2AD4", emission_strength=2.6)
    mat_dark = make_mat("Mat_PropDark", "#161224", metallic=0.25, roughness=0.55)

    parts = []

    # 1. Lower Beveled Chest Base (Z = 0.00 .. 0.255)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 0.128))
    base_box = bpy.context.active_object
    base_box.scale = (0.465, 0.465, 0.256)
    bpy.ops.object.transform_apply(scale=True)
    # Slight cute Pixar bottom taper (wider toward seam)
    for v in base_box.data.vertices:
        if v.co.z < 0.05:
            v.co.x *= 0.94
            v.co.y *= 0.94
    add_bevel(base_box, width=0.036, segments=3, apply_mod=True)
    set_smooth(base_box, True)
    base_box.data.materials.append(mat_body)
    parts.append(base_box)

    # 2. Glowing Neon Magic Seam tucked right between Base and Lid (Z = 0.244 .. 0.296)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 0.270))
    seam = bpy.context.active_object
    seam.scale = (0.456, 0.456, 0.052)
    bpy.ops.object.transform_apply(scale=True)
    add_bevel(seam, width=0.022, segments=2, apply_mod=True)
    set_smooth(seam, True)
    seam.data.materials.append(mat_glow)
    parts.append(seam)

    # 3. Slightly Overhanging Beveled Chest Lid (Z = 0.285 .. 0.445)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 0.365))
    lid_box = bpy.context.active_object
    lid_box.scale = (0.494, 0.494, 0.160)
    bpy.ops.object.transform_apply(scale=True)
    add_bevel(lid_box, width=0.036, segments=3, apply_mod=True)
    set_smooth(lid_box, True)
    lid_box.data.materials.append(mat_body)
    parts.append(lid_box)

    # 4. Crossed Gold Ribbon Straps wrapping all 4 faces + lid top!
    # Vertical X-band and Y-band (lower + upper lid split cleanly around glowing seam!)
    for is_y in (False, True):
        # Lower chest strap
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 0.126))
        rb_lo = bpy.context.active_object
        rb_lo.scale = (0.104, 0.490, 0.252) if not is_y else (0.490, 0.104, 0.252)
        bpy.ops.object.transform_apply(scale=True)
        add_bevel(rb_lo, width=0.012, segments=2, apply_mod=True)
        set_smooth(rb_lo, True)
        rb_lo.data.materials.append(mat_trim)
        parts.append(rb_lo)

        # Upper lid strap
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 0.368))
        rb_hi = bpy.context.active_object
        rb_hi.scale = (0.106, 0.518, 0.172) if not is_y else (0.518, 0.106, 0.172)
        bpy.ops.object.transform_apply(scale=True)
        add_bevel(rb_hi, width=0.012, segments=2, apply_mod=True)
        set_smooth(rb_hi, True)
        rb_hi.data.materials.append(mat_trim)
        parts.append(rb_hi)

    # 5. 8 Sculpted Beveled Gold Corner Armor Brackets (4 Top Corners + 4 Bottom Corners!)
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            # Bottom corner bracket
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(sx * 0.194, sy * 0.194, 0.056))
            cb = bpy.context.active_object
            cb.scale = (0.104, 0.104, 0.112)
            bpy.ops.object.transform_apply(scale=True)
            add_bevel(cb, width=0.022, segments=3, apply_mod=True)
            set_smooth(cb, True)
            cb.data.materials.append(mat_trim)
            parts.append(cb)

            # Top lid corner bracket
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(sx * 0.206, sy * 0.206, 0.398))
            ct = bpy.context.active_object
            ct.scale = (0.112, 0.112, 0.112)
            bpy.ops.object.transform_apply(scale=True)
            add_bevel(ct, width=0.022, segments=3, apply_mod=True)
            set_smooth(ct, True)
            ct.data.materials.append(mat_trim)
            parts.append(ct)

            # Cute metallic stud rivets on corner bracket faces
            for rz in (0.045, 0.405):
                bpy.ops.mesh.primitive_uv_sphere_add(
                    segments=8, ring_count=6, radius=0.010,
                    location=(sx * 0.246, sy * 0.220, rz)
                )
                rv = bpy.context.active_object
                set_smooth(rv, True)
                rv.data.materials.append(mat_trim)
                parts.append(rv)

    # 6. Front Royal Gold Crown Latch with Keyhole (on -Y front face -> +Z in Godot!)
    # Shield baseplate
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -0.248, 0.208))
    plate = bpy.context.active_object
    plate.scale = (0.138, 0.032, 0.108)
    bpy.ops.object.transform_apply(scale=True)
    # Taper bottom into regal shield point
    for v in plate.data.vertices:
        if v.co.z < 0.17:
            v.co.x *= 0.62
            v.co.z -= 0.018 * (1.0 - abs(v.co.x) / 0.06)
    add_bevel(plate, width=0.008, segments=2, apply_mod=True)
    set_smooth(plate, True)
    plate.data.materials.append(mat_trim)
    parts.append(plate)

    # Horizontal cylindrical hinge pin across the glowing seam
    bpy.ops.mesh.primitive_cylinder_add(vertices=18, radius=0.019, depth=0.146, location=(0.0, -0.258, 0.268))
    hinge = bpy.context.active_object
    hinge.rotation_euler = (0.0, math.radians(90.0), 0.0)
    bpy.ops.object.transform_apply(rotation=True)
    add_bevel(hinge, width=0.004, segments=2, apply_mod=True)
    set_smooth(hinge, True)
    hinge.data.materials.append(mat_trim)
    parts.append(hinge)

    # 3-Point Royal Crown crest perched on top of latch hinge
    parts.extend(build_mini_crown("LatchCrown", (0.0, -0.258, 0.278), (0.96, 1.0, 0.92), mat_trim, is_flat_front=True))

    # Recessed Dark Keyhole on shield plate
    bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.014, depth=0.016, location=(0.0, -0.263, 0.214))
    kh_top = bpy.context.active_object
    kh_top.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    bpy.ops.object.transform_apply(rotation=True)
    set_smooth(kh_top, True)
    kh_top.data.materials.append(mat_dark)
    parts.append(kh_top)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -0.263, 0.194))
    kh_slot = bpy.context.active_object
    kh_slot.scale = (0.015, 0.016, 0.028)
    bpy.ops.object.transform_apply(scale=True)
    set_smooth(kh_slot, False)
    kh_slot.data.materials.append(mat_dark)
    parts.append(kh_slot)

    # 2 decorative latch bolt rivets
    for sx in (-1.0, 1.0):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=6, radius=0.008, location=(sx * 0.044, -0.264, 0.224))
        rv = bpy.context.active_object
        set_smooth(rv, True)
        rv.data.materials.append(mat_trim)
        parts.append(rv)

    # 7. Top Sculpted 3D Crown Bow + Center Knot + Mini Crown Ornament!
    parts.append(build_ribbon_loop("BowLoop_L",  1.0, mat_trim, z_base=0.448))
    parts.append(build_ribbon_loop("BowLoop_R", -1.0, mat_trim, z_base=0.448))

    # 2 Swept Ribbon Tails draping down front-left and front-right lid edges
    for sx in (-1.0, 1.0):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(sx * 0.108, -0.095, 0.456))
        tail = bpy.context.active_object
        tail.scale = (0.068, 0.175, 0.020)
        tail.rotation_euler = (math.radians(-16.0), math.radians(sx * 10.0), math.radians(-sx * 32.0))
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        add_bevel(tail, width=0.006, segments=2, apply_mod=True)
        set_smooth(tail, True)
        tail.data.materials.append(mat_trim)
        parts.append(tail)

    # Lush Center Bow Knot Collar
    bpy.ops.mesh.primitive_uv_sphere_add(segments=18, ring_count=12, radius=0.064, location=(0.0, 0.0, 0.478))
    knot = bpy.context.active_object
    knot.scale = (1.15, 0.92, 0.80)
    bpy.ops.object.transform_apply(scale=True)
    set_smooth(knot, True)
    knot.data.materials.append(mat_trim)
    parts.append(knot)

    # Iconic 3D Mini Crown perched atop Bow Center!
    parts.extend(build_mini_crown("TopBowCrown", (0.0, 0.0, 0.514), (1.02, 1.02, 1.04), mat_trim, is_flat_front=False))

    gift = join_objects(parts, "MysteryGiftBox")
    bake_bvh_ao(gift, [gift], max_dist=0.20, strength=0.68)
    export_glb(os.path.join(OUT_PROPS_DIR, "mystery_gift_box.glb"), [gift])


# ==============================================================================
# 2. AUTO-SENTRY TURRET (assets/props/auto_sentry_turret.glb)
# Hierarchy: TurretBase -> TurretHead -> RotaryBarrel (animated independently!)
# ==============================================================================
def build_auto_sentry_turret():
    clear_scene()
    mat_body  = make_mat("Mat_PropBody",  "#5B1FD6", metallic=0.08, roughness=0.38)
    mat_trim  = make_mat("Mat_PropTrim",  "#FFC700", metallic=0.88, roughness=0.22)
    mat_metal = make_mat("Mat_PropMetal", "#2C3042", metallic=0.72, roughness=0.34)
    mat_glow  = make_mat("Mat_PropGlow",  "#00E5FF", metallic=0.00, roughness=0.12, emission_hex="#00E5FF", emission_strength=2.8)
    mat_dark  = make_mat("Mat_PropDark",  "#11131C", metallic=0.35, roughness=0.45)

    # ------------------------------------------------------------------
    # PART A: TURRET BASE (4-Legged Articulated Spider Tripod + LED Ring)
    # ------------------------------------------------------------------
    base_parts = []

    # Domed armored pedestal skirt (Z = 0.135 .. 0.252)
    bpy.ops.mesh.primitive_cylinder_add(vertices=36, radius=0.185, depth=0.115, location=(0.0, 0.0, 0.192))
    ped = bpy.context.active_object
    for v in ped.data.vertices:
        if v.co.z > 0.20:
            v.co.x *= 0.84
            v.co.y *= 0.84
    add_bevel(ped, width=0.020, segments=3, apply_mod=True)
    set_smooth(ped, True)
    ped.data.materials.append(mat_body)
    base_parts.append(ped)

    # Lower metallic under-chassis plate
    bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=0.145, depth=0.042, location=(0.0, 0.0, 0.122))
    uch = bpy.context.active_object
    add_bevel(uch, width=0.008, segments=2, apply_mod=True)
    set_smooth(uch, True)
    uch.data.materials.append(mat_metal)
    base_parts.append(uch)

    # Glowing Horizontal LED Status Ring (Scan Cyan -> switches to Alert Red when firing!)
    bpy.ops.mesh.primitive_torus_add(
        major_segments=36, minor_segments=12,
        major_radius=0.148, minor_radius=0.019,
        location=(0.0, 0.0, 0.252)
    )
    led_ring = bpy.context.active_object
    set_smooth(led_ring, True)
    led_ring.data.materials.append(mat_glow)
    base_parts.append(led_ring)

    # Dark gunmetal hydraulic swivel neck collar (Z = 0.255 .. 0.348)
    bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=0.115, depth=0.095, location=(0.0, 0.0, 0.302))
    neck = bpy.context.active_object
    add_bevel(neck, width=0.012, segments=2, apply_mod=True)
    set_smooth(neck, True)
    neck.data.materials.append(mat_metal)
    base_parts.append(neck)

    # Gold neck reinforcement ring
    bpy.ops.mesh.primitive_torus_add(
        major_segments=28, minor_segments=10,
        major_radius=0.116, minor_radius=0.013,
        location=(0.0, 0.0, 0.285)
    )
    n_trim = bpy.context.active_object
    set_smooth(n_trim, True)
    n_trim.data.materials.append(mat_trim)
    base_parts.append(n_trim)

    # 4 Articulated Spider Legs at 45°, 135°, 225°, 315° (grounded strictly at Z = 0.000!)
    for k in range(4):
        ang = math.radians(45.0 + k * 90.0)
        ca, sa = math.cos(ang), math.sin(ang)
        r_dir = Vector((ca, sa, 0.0))

        # Hip socket
        p_hip = r_dir * 0.158 + Vector((0.0, 0.0, 0.178))
        p_knee = r_dir * 0.258 + Vector((0.0, 0.0, 0.194))
        p_ankle = r_dir * 0.326 + Vector((0.0, 0.0, 0.056))
        p_foot = r_dir * 0.340 + Vector((0.0, 0.0, 0.028))

        # Upper thigh link
        mid_t = (p_hip + p_knee) * 0.5
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=mid_t)
        thigh = bpy.context.active_object
        thigh.scale = (0.118, 0.072, 0.068)
        thigh.rotation_euler = (0.0, math.radians(-10.0), ang)
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        add_bevel(thigh, width=0.012, segments=2, apply_mod=True)
        set_smooth(thigh, True)
        thigh.data.materials.append(mat_metal)
        base_parts.append(thigh)

        # Rounded Knee Joint Drum
        bpy.ops.mesh.primitive_cylinder_add(vertices=18, radius=0.044, depth=0.088, location=p_knee)
        knee = bpy.context.active_object
        knee.rotation_euler = (math.radians(90.0), 0.0, ang)
        bpy.ops.object.transform_apply(rotation=True)
        add_bevel(knee, width=0.007, segments=2, apply_mod=True)
        set_smooth(knee, True)
        knee.data.materials.append(mat_metal)
        base_parts.append(knee)

        # Lower angled armored shin strut
        mid_s = (p_knee + p_ankle) * 0.5
        shin_len = (p_ankle - p_knee).length
        pitch_s = math.atan2(p_knee.z - p_ankle.z, (Vector((p_ankle.x, p_ankle.y, 0.0)) - Vector((p_knee.x, p_knee.y, 0.0))).length)
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=mid_s)
        shin = bpy.context.active_object
        shin.scale = (shin_len + 0.028, 0.074, 0.068)
        shin.rotation_euler = (0.0, pitch_s, ang)
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        add_bevel(shin, width=0.012, segments=2, apply_mod=True)
        set_smooth(shin, True)
        shin.data.materials.append(mat_metal)
        base_parts.append(shin)

        # Heavy Beveled Gold Armored Foot Pad planted strictly flat at Z = 0.000!
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=p_foot)
        foot = bpy.context.active_object
        foot.scale = (0.128, 0.114, 0.056)
        foot.rotation_euler = (0.0, 0.0, ang)
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        # Taper top front toe slightly for sleek armored boot shape, clamp soles strictly at Z >= 0.0
        for v in foot.data.vertices:
            if v.co.z > 0.032:
                rel = v.co - p_foot
                v.co.x = p_foot.x + rel.x * 0.80
                v.co.y = p_foot.y + rel.y * 0.80
            if v.co.z < 0.001:
                v.co.z = 0.000
        add_bevel(foot, width=0.011, segments=2, apply_mod=True)
        for v in foot.data.vertices:
            if v.co.z < 0.001:
                v.co.z = 0.000
        set_smooth(foot, True)
        foot.data.materials.append(mat_trim)
        base_parts.append(foot)

    turret_base = join_objects(base_parts, "TurretBase")

    # ------------------------------------------------------------------
    # PART B: TURRET HEAD (Pivots cleanly around Z-up / Godot Y-up!)
    # Built in local space centered at HEAD_Z = 0.345
    # ------------------------------------------------------------------
    HEAD_Z = 0.315
    head_parts = []

    # Main chunky beveled rectangular-rounded armored chest housing
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 0.128))
    chest = bpy.context.active_object
    chest.scale = (0.335, 0.335, 0.256)
    bpy.ops.object.transform_apply(scale=True)
    add_bevel(chest, width=0.036, segments=3, apply_mod=True)
    set_smooth(chest, True)
    chest.data.materials.append(mat_body)
    head_parts.append(chest)

    # Upper rounded armored helmet dome sitting smoothly on top of chest
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.012, 0.278))
    helmet = bpy.context.active_object
    helmet.scale = (0.285, 0.292, 0.142)
    bpy.ops.object.transform_apply(scale=True)
    for v in helmet.data.vertices:
        if v.co.z > 0.30:
            v.co.x *= 0.86
            v.co.y *= 0.86
    add_bevel(helmet, width=0.038, segments=3, apply_mod=True)
    set_smooth(helmet, True)
    helmet.data.materials.append(mat_body)
    head_parts.append(helmet)

    # Bold Curved Gold Brow Trim Band wrapping around helmet visor brow!
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -0.020, 0.268))
    brow = bpy.context.active_object
    brow.scale = (0.308, 0.278, 0.044)
    bpy.ops.object.transform_apply(scale=True)
    add_bevel(brow, width=0.012, segments=2, apply_mod=True)
    set_smooth(brow, True)
    brow.data.materials.append(mat_trim)
    head_parts.append(brow)

    # Recessed Dark Visor Cavity on front of helmet (-Y face -> +Z in Godot)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -0.140, 0.270))
    vis_bg = bpy.context.active_object
    vis_bg.scale = (0.214, 0.056, 0.098)
    bpy.ops.object.transform_apply(scale=True)
    add_bevel(vis_bg, width=0.018, segments=2, apply_mod=True)
    set_smooth(vis_bg, True)
    vis_bg.data.materials.append(mat_dark)
    head_parts.append(vis_bg)

    # Expressive Glowing Cyber Targeting Visor Eye (switches Cyan -> Red when locked on!)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -0.165, 0.274))
    vis_eye = bpy.context.active_object
    vis_eye.scale = (0.160, 0.022, 0.052)
    bpy.ops.object.transform_apply(scale=True)
    # Iconic contoured targeting notch along bottom center!
    for v in vis_eye.data.vertices:
        if v.co.z < 0.260 and abs(v.co.x) > 0.035:
            v.co.z += 0.014
    add_bevel(vis_eye, width=0.008, segments=2, apply_mod=True)
    set_smooth(vis_eye, True)
    vis_eye.data.materials.append(mat_glow)
    head_parts.append(vis_eye)

    # Top 3-Point Royal Gold Crown perched on turret helmet!
    head_parts.extend(build_mini_crown("TurretCrown", (0.0, 0.005, 0.344), (1.06, 1.06, 1.12), mat_trim, is_flat_front=False))

    # Left & Right Gold Armored Shoulder Rings
    for sx in (-1.0, 1.0):
        bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.078, depth=0.048, location=(sx * 0.172, 0.012, 0.145))
        sh = bpy.context.active_object
        sh.rotation_euler = (0.0, math.radians(90.0), 0.0)
        bpy.ops.object.transform_apply(rotation=True)
        add_bevel(sh, width=0.010, segments=2, apply_mod=True)
        set_smooth(sh, True)
        sh.data.materials.append(mat_trim)
        head_parts.append(sh)

        bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.052, depth=0.058, location=(sx * 0.176, 0.012, 0.145))
        sh_in = bpy.context.active_object
        sh_in.rotation_euler = (0.0, math.radians(90.0), 0.0)
        bpy.ops.object.transform_apply(rotation=True)
        add_bevel(sh_in, width=0.006, segments=2, apply_mod=True)
        set_smooth(sh_in, True)
        sh_in.data.materials.append(mat_metal)
        head_parts.append(sh_in)

    # Right-Side Gold Cylindrical Ammo Drum (+X in Blender = Turret's right / Viewer's left in Front View!)
    # Curved gunmetal feeder arm
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.228, 0.012, 0.115))
    arm_f = bpy.context.active_object
    arm_f.scale = (0.088, 0.064, 0.105)
    arm_f.rotation_euler = (0.0, math.radians(24.0), 0.0)
    bpy.ops.object.transform_apply(scale=True, rotation=True)
    add_bevel(arm_f, width=0.010, segments=2, apply_mod=True)
    set_smooth(arm_f, True)
    arm_f.data.materials.append(mat_metal)
    head_parts.append(arm_f)

    # Chunky Gold Cylindrical Ammo Drum + Decorative Raised Rib Bands
    bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=0.092, depth=0.185, location=(0.268, 0.012, 0.055))
    drum = bpy.context.active_object
    drum.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    bpy.ops.object.transform_apply(rotation=True)
    add_bevel(drum, width=0.014, segments=2, apply_mod=True)
    set_smooth(drum, True)
    drum.data.materials.append(mat_trim)
    head_parts.append(drum)

    for dy in (-0.058, 0.058):
        bpy.ops.mesh.primitive_torus_add(
            major_segments=26, minor_segments=10,
            major_radius=0.090, minor_radius=0.013,
            location=(0.268, 0.012 + dy, 0.055)
        )
        dr = bpy.context.active_object
        dr.rotation_euler = (math.radians(90.0), 0.0, 0.0)
        bpy.ops.object.transform_apply(rotation=True)
        set_smooth(dr, True)
        dr.data.materials.append(mat_trim)
        head_parts.append(dr)

    # Rear armored cooling backpack vent (+Y back)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.172, 0.132))
    vent = bpy.context.active_object
    vent.scale = (0.165, 0.058, 0.145)
    bpy.ops.object.transform_apply(scale=True)
    add_bevel(vent, width=0.012, segments=2, apply_mod=True)
    set_smooth(vent, True)
    vent.data.materials.append(mat_metal)
    head_parts.append(vent)

    # Front chest armor rivets
    for sx in (-1.0, 1.0):
        for rz in (0.042, 0.192):
            bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=6, radius=0.010, location=(sx * 0.132, -0.168, rz))
            rv = bpy.context.active_object
            set_smooth(rv, True)
            rv.data.materials.append(mat_trim)
            head_parts.append(rv)

    turret_head = join_objects(head_parts, "TurretHead")
    turret_head.parent = turret_base
    turret_head.location = (0.0, 0.0, HEAD_Z)

    # ------------------------------------------------------------------
    # PART C: SPINNING 6-BARREL ROTARY MINIGUN (Child of TurretHead!)
    # Local origin at front chest socket (0.0, -0.168, 0.120); barrels extend along -Y (+Z in Godot!)
    # ------------------------------------------------------------------
    barrel_parts = []

    # Rear Gold Breech Mounting Collar
    bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=0.104, depth=0.058, location=(0.0, -0.024, 0.0))
    breech = bpy.context.active_object
    breech.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    bpy.ops.object.transform_apply(rotation=True)
    add_bevel(breech, width=0.010, segments=2, apply_mod=True)
    set_smooth(breech, True)
    breech.data.materials.append(mat_trim)
    barrel_parts.append(breech)

    # Central Drive Spindle
    bpy.ops.mesh.primitive_cylinder_add(vertices=18, radius=0.032, depth=0.255, location=(0.0, -0.138, 0.0))
    spindle = bpy.context.active_object
    spindle.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    bpy.ops.object.transform_apply(rotation=True)
    set_smooth(spindle, True)
    spindle.data.materials.append(mat_metal)
    barrel_parts.append(spindle)

    # Front Heavy Beveled Gold Muzzle Clamp Ring
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.098, depth=0.056, location=(0.0, -0.228, 0.0))
    clamp = bpy.context.active_object
    clamp.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    bpy.ops.object.transform_apply(rotation=True)
    add_bevel(clamp, width=0.012, segments=2, apply_mod=True)
    set_smooth(clamp, True)
    clamp.data.materials.append(mat_trim)
    barrel_parts.append(clamp)

    # 6 Distinct Cylindrical Gunmetal Barrels + Dark Recessed Muzzle Bores!
    r_ring = 0.062
    for i in range(6):
        ang = float(i) * (2.0 * math.pi / 6.0) + math.pi / 6.0
        bx = math.cos(ang) * r_ring
        bz = math.sin(ang) * r_ring
        bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.022, depth=0.268, location=(bx, -0.148, bz))
        bar = bpy.context.active_object
        bar.rotation_euler = (math.radians(90.0), 0.0, 0.0)
        bpy.ops.object.transform_apply(rotation=True)
        add_bevel(bar, width=0.004, segments=2, apply_mod=True)
        set_smooth(bar, True)
        bar.data.materials.append(mat_metal)
        barrel_parts.append(bar)

        # Dark hollow bore tip
        bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.014, depth=0.014, location=(bx, -0.281, bz))
        bore = bpy.context.active_object
        bore.rotation_euler = (math.radians(90.0), 0.0, 0.0)
        bpy.ops.object.transform_apply(rotation=True)
        set_smooth(bore, False)
        bore.data.materials.append(mat_dark)
        barrel_parts.append(bore)

    rotary_barrel = join_objects(barrel_parts, "RotaryBarrel")
    rotary_barrel.parent = turret_head
    rotary_barrel.location = (0.0, -0.162, 0.118)

    # Bake full cross-object BVH AO so legs, collar, head, crown, drum, and rotary barrels occlude one another!
    bpy.context.view_layer.update()
    all_objs = [turret_base, turret_head, rotary_barrel]
    for obj in all_objs:
        bake_bvh_ao(obj, all_objs, max_dist=0.20, strength=0.66)

    export_glb(os.path.join(OUT_PROPS_DIR, "auto_sentry_turret.glb"), all_objs)


if __name__ == "__main__":
    print("[MAWA PROPS] Building Mystery Gift Box & Auto-Sentry Turret in Blender 5.2...")
    build_mystery_gift_box()
    build_auto_sentry_turret()
    print("[MAWA PROPS] All Pixar 3D props exported cleanly!")
