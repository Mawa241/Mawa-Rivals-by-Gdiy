import os
import shutil
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance

ROOT = os.getcwd()
ARENAS_DIR = os.path.join(ROOT, "assets", "ui", "arenas")
BACKUP_DIR = r"C:\Users\HP VICTUS\.gemini\antigravity\brain\06900796-7d54-4b59-a9ed-8f2d928966db\scratch\orig_9_backup"
OUT_ART = r"C:\Users\HP VICTUS\.gemini\antigravity\brain\06900796-7d54-4b59-a9ed-8f2d928966db"

BASE_9 = [
    "atlantis_abysses", "base_lunaire", "vaisseau_amiral",
    "table_festin", "venise_canaux", "chateau_royal",
    "savane_soleil", "lagon_pirates", "temple_maya",
]

# Backup original 9 base paintings once so repeated iterations always start from clean originals!
os.makedirs(BACKUP_DIR, exist_ok=True)
for aid in BASE_9:
    src = os.path.join(ARENAS_DIR, f"bg_{aid}.jpg")
    dst = os.path.join(BACKUP_DIR, f"bg_{aid}.jpg")
    if not os.path.exists(dst) and os.path.exists(src):
        shutil.copy2(src, dst)


def load_orig(aid: str) -> Image.Image:
    bp = os.path.join(BACKUP_DIR, f"bg_{aid}.jpg")
    if os.path.exists(bp):
        return Image.open(bp).convert("RGB")
    return Image.open(os.path.join(ARENAS_DIR, f"bg_{aid}.jpg")).convert("RGB")


def load_ref(aid: str) -> Image.Image:
    return Image.open(os.path.join(ARENAS_DIR, f"bg_{aid}.jpg")).convert("RGB")


def find_persp_coeffs(dst_pts, src_pts):
    """Return 8 PIL PERSPECTIVE coefficients mapping dst pixel (x,y) -> src pixel (u,v)."""
    matrix = []
    for (x, y), (u, v) in zip(dst_pts, src_pts):
        matrix.append([x, y, 1, 0, 0, 0, -u * x, -u * y])
        matrix.append([0, 0, 0, x, y, 1, -v * x, -v * y])
    A = np.array(matrix, dtype=np.float64)
    B = np.array([c for pt in src_pts for c in pt], dtype=np.float64)
    res = np.linalg.solve(A, B)
    return tuple(res.tolist())


def warp_quad(src_img: Image.Image, src_quad_norm, dst_quad_norm, out_size):
    sw, sh = src_img.size
    dw, dh = out_size
    s_pts = [(x * sw, y * sh) for x, y in src_quad_norm]
    d_pts = [(x * dw, y * dh) for x, y in dst_quad_norm]
    coeffs = find_persp_coeffs(d_pts, s_pts)
    return src_img.transform((dw, dh), Image.Transform.PERSPECTIVE, coeffs, Image.Resampling.BICUBIC)


def make_poly_mask(size, quad_norm, feather: float = 0.0) -> Image.Image:
    w, h = size
    m = Image.new("L", (w, h), 0)
    dr = ImageDraw.Draw(m)
    pts = [(x * w, y * h) for x, y in quad_norm]
    dr.polygon(pts, fill=255)
    if feather > 0.0:
        m = m.filter(ImageFilter.GaussianBlur(radius=feather))
    return m


def make_rect_mask(size, x0, y0, x1, y1, feather: float = 14.0) -> Image.Image:
    w, h = size
    m = Image.new("L", (w, h), 0)
    dr = ImageDraw.Draw(m)
    dr.rectangle([x0 * w, y0 * h, x1 * w, y1 * h], fill=255)
    if feather > 0.0:
        m = m.filter(ImageFilter.GaussianBlur(radius=feather))
    return m


def laplacian_blend(bg_img: Image.Image, fg_img: Image.Image, mask_img: Image.Image, levels: int = 4) -> Image.Image:
    """Multi-band Laplacian Pyramid Seamless Blending (Burt & Adelson) in pure NumPy + PIL."""
    w, h = bg_img.size
    A = np.asarray(fg_img.resize((w, h), Image.Resampling.BICUBIC), dtype=np.float32)
    B = np.asarray(bg_img, dtype=np.float32)
    M = np.asarray(mask_img.resize((w, h), Image.Resampling.BILINEAR), dtype=np.float32) / 255.0

    def blur_arr(arr, rad):
        if arr.ndim == 2:
            im = Image.fromarray(np.clip(arr * 255.0, 0, 255).astype(np.uint8))
            return np.asarray(im.filter(ImageFilter.GaussianBlur(radius=rad)), dtype=np.float32) / 255.0
        im = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))
        return np.asarray(im.filter(ImageFilter.GaussianBlur(radius=rad)), dtype=np.float32)

    radii = [2.0, 6.0, 16.0, 36.0][:levels]
    gA = [A]
    gB = [B]
    gM = [M]
    for r in radii:
        gA.append(blur_arr(gA[-1], r))
        gB.append(blur_arr(gB[-1], r))
        gM.append(blur_arr(gM[-1], r))

    out = np.zeros_like(A)
    for i in range(len(radii)):
        lA = gA[i] - gA[i + 1]
        lB = gB[i] - gB[i + 1]
        m3 = gM[i][:, :, None]
        out += lA * m3 + lB * (1.0 - m3)
    m_last = gM[-1][:, :, None]
    out += gA[-1] * m_last + gB[-1] * (1.0 - m_last)
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))


def color_match_region(src_img: Image.Image, target_img: Image.Image, src_box, tgt_box, strength: float = 0.85, std_clamp=(0.65, 1.45)) -> Image.Image:
    """Transfer mean & contrast per RGB channel from target_img[tgt_box] to src_img (calibrated on src_img[src_box])."""
    sw, sh = src_img.size
    tw, th = target_img.size
    s_arr = np.asarray(src_img, dtype=np.float32)
    s_crop = s_arr[int(src_box[1]*sh):int(src_box[3]*sh), int(src_box[0]*sw):int(src_box[2]*sw)]
    t_arr = np.asarray(target_img, dtype=np.float32)
    t_crop = t_arr[int(tgt_box[1]*th):int(tgt_box[3]*th), int(tgt_box[0]*tw):int(tgt_box[2]*tw)]

    out = s_arr.copy()
    for ch in range(3):
        sm = float(s_crop[:, :, ch].mean())
        ss = max(5.0, float(s_crop[:, :, ch].std()))
        tm = float(t_crop[:, :, ch].mean())
        ts = max(5.0, float(t_crop[:, :, ch].std()))
        ratio = np.clip(ts / ss, std_clamp[0], std_clamp[1])
        matched = (s_arr[:, :, ch] - sm) * ratio + tm
        out[:, :, ch] = s_arr[:, :, ch] * (1.0 - strength) + matched * strength
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))


def tile_patch_fill(img: Image.Image, sample_boxes, dst_poly_norm, feather: float = 16.0, mirror_x: bool = True) -> Image.Image:
    """Cleanly replace a rotated platform area with natural seamlessly-tiled surrounding water/ground texture."""
    w, h = img.size
    # Build seamless mirror-tiled fill canvas from sample_boxes
    crops = []
    for (x0, y0, x1, y1) in sample_boxes:
        c = img.crop((int(x0 * w), int(y0 * h), int(x1 * w), int(y1 * h)))
        crops.append(c)
    # Assemble a smooth symmetric water/ground strip
    patch = crops[0]
    if len(crops) >= 2:
        pw = crops[0].width + crops[1].width
        ph = max(crops[0].height, crops[1].height)
        c0 = crops[0].resize((crops[0].width, ph), Image.Resampling.BICUBIC)
        c1 = crops[1].resize((crops[1].width, ph), Image.Resampling.BICUBIC)
        # Crossfade center overlap so zero seam!
        strip = Image.new("RGB", (w, ph))
        left_h = c0.resize((w // 2 + 40, ph), Image.Resampling.BICUBIC)
        right_h = c1.resize((w - w // 2 + 40, ph), Image.Resampling.BICUBIC)
        strip.paste(left_h, (0, 0))
        mask_r = Image.new("L", right_h.size, 255)
        mr = np.asarray(mask_r, dtype=np.float32)
        ramp = np.linspace(0.0, 255.0, 80, dtype=np.float32)
        mr[:, :80] = ramp[None, :]
        strip.paste(right_h, (w // 2 - 40, 0), Image.fromarray(mr.astype(np.uint8)))
        patch = strip
    # Stretch smoothly across target vertical band with slight vertical perspective softening
    xs = [p[0] for p in dst_poly_norm]
    ys = [p[1] for p in dst_poly_norm]
    min_y, max_y = max(0.0, min(ys) - 0.04), min(1.0, max(ys) + 0.04)
    fill_canvas = img.copy()
    band_h = max(16, int((max_y - min_y) * h))
    band = patch.resize((w, band_h), Image.Resampling.BICUBIC)
    fill_canvas.paste(band, (0, int(min_y * h)))
    mask = make_poly_mask((w, h), dst_poly_norm, feather=feather)
    return laplacian_blend(img, fill_canvas, mask, levels=4)


def composite_front_platform_from_ref(
    target_img: Image.Image,
    ref_img: Image.Image,
    ref_poly_norm,
    color_ref_box,
    color_tgt_box,
    color_source_img: Image.Image = None,
    feather: float = 10.0,
    color_strength: float = 0.88,
    y_shift: float = 0.0,
    scale_x: float = 1.0,
    drop_shadow_alpha: float = 0.22,
    bright_mul: float = 1.0,
) -> Image.Image:
    """Transfer a 100% user-approved front-facing 1-point symmetrical architectural platform onto target_img."""
    w, h = target_img.size
    ref_resized = ref_img.resize((w, h), Image.Resampling.LANCZOS)
    col_tgt = color_source_img if color_source_img is not None else target_img
    matched = color_match_region(ref_resized, col_tgt, color_ref_box, color_tgt_box, strength=color_strength)
    if abs(bright_mul - 1.0) > 0.01:
        matched = ImageEnhance.Brightness(matched).enhance(bright_mul)

    if abs(y_shift) > 0.001 or abs(scale_x - 1.0) > 0.001:
        # Gently shift/scale the reference platform vertically/horizontally to lock perfectly
        cx = 0.5
        dst_poly = [((x - cx) * scale_x + cx, y + y_shift) for (x, y) in ref_poly_norm]
        src_quad = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
        dst_quad = [
            ((0.0 - cx) * scale_x + cx, 0.0 + y_shift),
            ((1.0 - cx) * scale_x + cx, 0.0 + y_shift),
            ((1.0 - cx) * scale_x + cx, 1.0 + y_shift),
            ((0.0 - cx) * scale_x + cx, 1.0 + y_shift),
        ]
        matched = warp_quad(matched, src_quad, dst_quad, (w, h))
        mask = make_poly_mask((w, h), dst_poly, feather=feather)
        shadow_poly = [(x, min(1.0, y + 0.018)) for (x, y) in dst_poly]
    else:
        mask = make_poly_mask((w, h), ref_poly_norm, feather=feather)
        shadow_poly = [(x, min(1.0, y + 0.018)) for (x, y) in ref_poly_norm]

    base = target_img.copy()
    if drop_shadow_alpha > 0.01:
        sh_m = np.asarray(make_poly_mask((w, h), shadow_poly, feather=22.0), dtype=np.float32) / 255.0
        arr = np.asarray(base, dtype=np.float32)
        arr *= (1.0 - sh_m[:, :, None] * drop_shadow_alpha)
        base = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))

    return laplacian_blend(base, matched, mask, levels=3)


def make_soft_shadow_under_poly(img: Image.Image, poly_norm, offset_xy=(0.010, 0.022), strength=0.36, blur=18.0) -> Image.Image:
    w, h = img.size
    sh_poly = [(x + offset_xy[0], y + offset_xy[1]) for (x, y) in poly_norm]
    sh_m = np.asarray(make_poly_mask((w, h), sh_poly, feather=blur), dtype=np.float32) / 255.0
    arr = np.asarray(img, dtype=np.float32)
    arr *= (1.0 - sh_m[:, :, None] * strength)
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))


# ==============================================================================
# SURGICAL FIXES FOR ALL 9 BASE WORLDS -> 100% STRICT FRONT-FACING 0-DEG YAW!
# ==============================================================================

def fix_lagon_pirates() -> Image.Image:
    """#26 Lagon des Pirates: Erase 45-deg diamond raft, composite front-facing pirate timber & stone deck."""
    orig = load_orig("lagon_pirates")
    w, h = orig.size

    # 1. Cleanly restore turquoise lagoon water over the entire rotated 45-deg diamond raft (y=46%..100%)
    clean = tile_patch_fill(
        orig,
        sample_boxes=[(0.02, 0.62, 0.21, 0.96), (0.79, 0.62, 0.98, 0.96)],
        dst_poly_norm=[(0.20, 0.56), (0.50, 0.44), (0.80, 0.56), (0.82, 0.78), (0.58, 1.00), (0.42, 1.00), (0.18, 0.78)],
        feather=20.0,
    )

    # 2. Composite 100% front-facing waterfront timber & stone deck from sanctuaire_sakura's EXACT perspective,
    #    color-matched strictly to ORIG's warm driftwood timber & coastal sandstone (NOT water)!
    ref_sakura = load_ref("sanctuaire_sakura")
    sakura_deck_poly = [
        (0.285, 0.375), (0.715, 0.375),
        (0.756, 0.870), (0.756, 0.945),
        (0.244, 0.945), (0.244, 0.870),
    ]
    out = composite_front_platform_from_ref(
        clean, ref_sakura, sakura_deck_poly,
        color_ref_box=(0.34, 0.48, 0.66, 0.80),
        color_tgt_box=(0.40, 0.58, 0.60, 0.72),
        color_source_img=orig,
        feather=9.0, color_strength=0.90, y_shift=0.015, scale_x=0.98, drop_shadow_alpha=0.22, bright_mul=1.08,
    )
    # 3. Overlay clean rectified horizontal golden wood planks sampled strictly INSIDE the flat plank interior (zero stone curl!)
    wood_src = [(0.38, 0.60), (0.50, 0.535), (0.62, 0.60), (0.50, 0.715)]
    wood_dst = [(0.312, 0.432), (0.688, 0.432), (0.724, 0.835), (0.276, 0.835)]
    warped_wood = warp_quad(orig, wood_src, wood_dst, (w, h))
    out = laplacian_blend(out, warped_wood, make_poly_mask((w, h), wood_dst, feather=7.0), levels=3)
    return out


def fix_atlantis_abysses() -> Image.Image:
    """#17 Atlantis Engloutie: Keep symmetrical outer colonnade ring, replace 45-deg inner diamond with front-facing marble terrace."""
    orig = load_orig("atlantis_abysses")
    w, h = orig.size

    clean = tile_patch_fill(
        orig,
        sample_boxes=[(0.06, 0.68, 0.20, 0.92), (0.80, 0.68, 0.94, 0.92)],
        dst_poly_norm=[(0.19, 0.66), (0.50, 0.46), (0.81, 0.66), (0.68, 1.00), (0.32, 1.00)],
        feather=18.0,
    )
    ref_ice = load_ref("royaume_glace")
    ice_poly = [
        (0.295, 0.405), (0.705, 0.405),
        (0.755, 0.865), (0.735, 0.960),
        (0.265, 0.960), (0.245, 0.865),
    ]
    out = composite_front_platform_from_ref(
        clean, ref_ice, ice_poly,
        color_ref_box=(0.34, 0.50, 0.66, 0.82),
        color_tgt_box=(0.40, 0.56, 0.60, 0.74),
        color_source_img=orig,
        feather=11.0, color_strength=0.88, y_shift=-0.01, scale_x=0.99, drop_shadow_alpha=0.22,
    )
    marb_src = [(0.36, 0.62), (0.50, 0.54), (0.64, 0.62), (0.50, 0.74)]
    marb_dst = [(0.318, 0.435), (0.682, 0.435), (0.725, 0.835), (0.275, 0.835)]
    warped_m = warp_quad(orig, marb_src, marb_dst, (w, h))
    out = laplacian_blend(out, warped_m, make_poly_mask((w, h), marb_dst, feather=9.0), levels=3)
    return out


def fix_base_lunaire() -> Image.Image:
    """#18 Base Lunaire: Keep centered Earth, towers & solar panels; replace 45-deg diamond metal pad with straight front-facing sci-fi pad."""
    orig = load_orig("base_lunaire")
    w, h = orig.size

    clean = tile_patch_fill(
        orig,
        sample_boxes=[(0.01, 0.56, 0.18, 0.96), (0.82, 0.56, 0.99, 0.96)],
        dst_poly_norm=[(0.16, 0.58), (0.28, 0.44), (0.72, 0.44), (0.84, 0.58), (0.82, 0.80), (0.64, 0.99), (0.36, 0.99), (0.18, 0.80)],
        feather=22.0,
    )
    ref_st = load_ref("cite_steampunk")
    st_poly = [
        (0.295, 0.345), (0.705, 0.345),
        (0.752, 0.865), (0.742, 0.915),
        (0.258, 0.915), (0.248, 0.865),
    ]
    out = composite_front_platform_from_ref(
        clean, ref_st, st_poly,
        color_ref_box=(0.32, 0.45, 0.68, 0.78),
        color_tgt_box=(0.38, 0.52, 0.62, 0.72),
        color_source_img=orig,
        feather=10.0, color_strength=0.92, y_shift=0.025, scale_x=0.98, drop_shadow_alpha=0.34, bright_mul=1.05,
    )
    pad_src = [(0.36, 0.58), (0.50, 0.49), (0.64, 0.58), (0.50, 0.72)]
    pad_dst = [(0.315, 0.400), (0.685, 0.400), (0.730, 0.835), (0.270, 0.835)]
    warped_pad = warp_quad(orig, pad_src, pad_dst, (w, h))
    out = laplacian_blend(out, warped_pad, make_poly_mask((w, h), pad_dst, feather=8.0), levels=3)
    return out


def fix_vaisseau_amiral() -> Image.Image:
    """#19 Pont du Vaisseau Amiral: 100% symmetrical starship command deck + centered un-mirrored spiral galaxy!"""
    orig = load_orig("vaisseau_amiral")
    w, h = orig.size

    right_half = orig.crop((w // 2, 0, w, h))
    left_mirrored = right_half.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    sym_bridge = Image.new("RGB", (w, h))
    sym_bridge.paste(left_mirrored, (0, 0))
    sym_bridge.paste(right_half, (w // 2, 0))

    # Preserve un-mirrored spiral galaxy dead-center in panoramic window
    gal_src = orig.crop((int(0.36 * w), int(0.14 * h), int(0.84 * w), int(0.45 * h)))
    gal_canvas = sym_bridge.copy()
    gal_canvas.paste(gal_src.resize((int(0.48 * w), int(0.31 * h)), Image.Resampling.LANCZOS), (int(0.26 * w), int(0.14 * h)))
    gal_mask = make_poly_mask((w, h), [(0.31, 0.16), (0.69, 0.16), (0.72, 0.43), (0.28, 0.43)], feather=16.0)
    sym_bridge = laplacian_blend(sym_bridge, gal_canvas, gal_mask, levels=3)

    # Rectify white-titanium deck & mirror right-half cleanly onto left-half so trim is 100.0% symmetrical!
    deck_src = [(0.42, 0.60), (0.68, 0.56), (0.74, 0.86), (0.42, 0.86)]
    deck_dst = [(0.500, 0.430), (0.698, 0.430), (0.758, 0.865), (0.500, 0.865)]
    warped_r = warp_quad(orig, deck_src, deck_dst, (w, h))
    r_half = warped_r.crop((w // 2, 0, w, h))
    sym_deck = Image.new("RGB", (w, h))
    sym_deck.paste(r_half.transpose(Image.Transpose.FLIP_LEFT_RIGHT), (0, 0))
    sym_deck.paste(r_half, (w // 2, 0))

    full_dst = [(0.302, 0.430), (0.698, 0.430), (0.758, 0.865), (0.242, 0.865)]
    out = make_soft_shadow_under_poly(sym_bridge, full_dst, offset_xy=(0.0, 0.022), strength=0.30, blur=16.0)
    out = laplacian_blend(out, sym_deck, make_poly_mask((w, h), full_dst, feather=8.0), levels=3)
    return out


def fix_table_festin() -> Image.Image:
    """#21 Table du Banquet Géant: Erase tilted 13-deg wooden tray, restore oak table, place EXACT same tray rectified to 0.0 deg horizontal!"""
    orig = load_orig("table_festin")
    w, h = orig.size

    clean = tile_patch_fill(
        orig,
        sample_boxes=[(0.00, 0.72, 0.15, 0.99), (0.76, 0.72, 0.94, 0.99)],
        dst_poly_norm=[(0.13, 0.78), (0.22, 0.46), (0.78, 0.48), (0.77, 0.99), (0.12, 0.99)],
        feather=18.0,
    )
    tray_src = [(0.232, 0.465), (0.775, 0.515), (0.722, 0.975), (0.138, 0.822)]
    tray_dst = [(0.295, 0.415), (0.705, 0.415), (0.762, 0.880), (0.238, 0.880)]
    warped_tray = warp_quad(orig, tray_src, tray_dst, (w, h))
    out = make_soft_shadow_under_poly(clean, tray_dst, offset_xy=(0.014, 0.028), strength=0.40, blur=16.0)
    out = laplacian_blend(out, warped_tray, make_poly_mask((w, h), tray_dst, feather=5.0), levels=2)
    return out


def fix_venise_canaux() -> Image.Image:
    """#22 Grand Canal de Venise: Keep symmetric Grand Canal & palazzos; replace angled piazza with warm sunlit cream Venetian marble plaza."""
    orig = load_orig("venise_canaux")
    w, h = orig.size

    clean = tile_patch_fill(
        orig,
        sample_boxes=[(0.04, 0.74, 0.22, 0.99), (0.78, 0.76, 0.97, 0.99)],
        dst_poly_norm=[(0.16, 0.76), (0.28, 0.53), (0.74, 0.55), (0.82, 0.80), (0.78, 0.99), (0.20, 0.99)],
        feather=18.0,
    )
    ref_paris = load_ref("paris_eiffel")
    paris_poly = [
        (0.282, 0.462), (0.718, 0.462),
        (0.765, 0.880), (0.765, 0.955),
        (0.235, 0.955), (0.235, 0.880),
    ]
    # Color match strictly from ORIG's sunlit cream Venetian marble piazza (NOT green canal water!)
    out = composite_front_platform_from_ref(
        clean, ref_paris, paris_poly,
        color_ref_box=(0.34, 0.54, 0.66, 0.82),
        color_tgt_box=(0.40, 0.60, 0.64, 0.80),
        color_source_img=orig,
        feather=9.0, color_strength=0.92, y_shift=-0.015, scale_x=0.98, drop_shadow_alpha=0.20, bright_mul=1.06,
    )
    return out


def fix_chateau_royal() -> Image.Image:
    """#23 Château Royal Médiéval: Smoothly center castle keep with ZERO seam + bright warm sunlit horizontal limestone moat terrace!"""
    orig = load_orig("chateau_royal")
    w, h = orig.size

    # Crop slightly zoomed on the gorgeous castle keep (x=0.00..0.88, y=0.00..0.94 -> castle keep moves cleanly to center x=0.49 with ZERO seam!)
    cropped = orig.crop((0, 0, int(0.86 * w), int(0.94 * h))).resize((w, h), Image.Resampling.LANCZOS)

    # Restore clean sky-blue moat water under the tilted lower courtyard
    clean = tile_patch_fill(
        cropped,
        sample_boxes=[(0.00, 0.66, 0.16, 0.96), (0.84, 0.64, 1.00, 0.96)],
        dst_poly_norm=[(0.16, 0.64), (0.28, 0.50), (0.74, 0.50), (0.84, 0.66), (0.84, 1.00), (0.16, 1.00)],
        feather=18.0,
    )

    # Composite 100% front-facing horizontal royal stone courtyard from machu_picchu,
    # strictly color-matched to ORIG's bright sunlit cream medieval stone (NOT blue moat water!)
    ref_mp = load_ref("machu_picchu")
    mp_poly = [
        (0.285, 0.460), (0.715, 0.460),
        (0.762, 0.875), (0.762, 0.980),
        (0.238, 0.980), (0.238, 0.875),
    ]
    out = composite_front_platform_from_ref(
        clean, ref_mp, mp_poly,
        color_ref_box=(0.34, 0.54, 0.66, 0.82),
        color_tgt_box=(0.34, 0.62, 0.62, 0.82),
        color_source_img=orig,
        feather=10.0, color_strength=0.92, y_shift=-0.015, scale_x=0.99, drop_shadow_alpha=0.18, bright_mul=1.08,
    )
    return out


def fix_savane_soleil() -> Image.Image:
    """#24 Savane du Kilimandjaro: Keep Kilimanjaro, acacias & waterfalls; replace angled ochre platform with warm sunlit horizontal sandstone terrace."""
    orig = load_orig("savane_soleil")
    w, h = orig.size

    clean = tile_patch_fill(
        orig,
        sample_boxes=[(0.02, 0.66, 0.18, 0.98), (0.82, 0.66, 0.98, 0.98)],
        dst_poly_norm=[(0.14, 0.68), (0.28, 0.50), (0.74, 0.50), (0.85, 0.70), (0.82, 0.99), (0.16, 0.99)],
        feather=20.0,
    )
    ref_gz = load_ref("pyramides_gizeh")
    gz_poly = [
        (0.285, 0.455), (0.715, 0.455),
        (0.762, 0.880), (0.762, 0.985),
        (0.238, 0.985), (0.238, 0.880),
    ]
    # Color match strictly from ORIG's bright sunlit ochre sandstone (NOT dark grass!)
    out = composite_front_platform_from_ref(
        clean, ref_gz, gz_poly,
        color_ref_box=(0.34, 0.54, 0.66, 0.82),
        color_tgt_box=(0.34, 0.58, 0.66, 0.80),
        color_source_img=orig,
        feather=11.0, color_strength=0.92, y_shift=-0.015, scale_x=0.99, drop_shadow_alpha=0.16, bright_mul=1.08,
    )
    return out


def fix_temple_maya() -> Image.Image:
    """#28 Pyramide Maya: Keep twin Mayan pyramids, waterfalls & golden jaguars; replace 45-deg diamond altar with warm horizontal Mayan stone terrace."""
    orig = load_orig("temple_maya")
    w, h = orig.size

    clean = tile_patch_fill(
        orig,
        sample_boxes=[(0.08, 0.66, 0.22, 0.95), (0.78, 0.66, 0.92, 0.95)],
        dst_poly_norm=[(0.17, 0.72), (0.30, 0.52), (0.70, 0.52), (0.83, 0.72), (0.76, 0.99), (0.24, 0.99)],
        feather=18.0,
    )
    ref_jg = load_ref("jungle_royale")
    jg_poly = [
        (0.290, 0.440), (0.710, 0.440),
        (0.760, 0.875), (0.760, 0.980),
        (0.240, 0.980), (0.240, 0.875),
    ]
    out = composite_front_platform_from_ref(
        clean, ref_jg, jg_poly,
        color_ref_box=(0.34, 0.52, 0.66, 0.82),
        color_tgt_box=(0.36, 0.60, 0.64, 0.80),
        color_source_img=orig,
        feather=11.0, color_strength=0.90, y_shift=-0.010, scale_x=0.99, drop_shadow_alpha=0.20, bright_mul=1.06,
    )
    return out


def make_night_vista(day_img: Image.Image) -> Image.Image:
    """High-craft Pixar Day-for-Night matte painting (deep indigo moonlight, warm glowing lanterns/windows, starry sky)."""
    arr = np.asarray(day_img.convert("RGB"), dtype=np.float32) / 255.0
    h, w, _ = arr.shape
    yy = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, w, dtype=np.float32)[None, :]

    lum = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
    warmth = np.clip((arr[:, :, 0] - arr[:, :, 2]) * 1.4, 0.0, 1.0)
    # Warm glowing torches/windows/lanterns stay warmly lit at night!
    warm_glow_mask = np.clip((lum - 0.52) * 3.0, 0.0, 1.0) * np.clip(warmth * 2.2, 0.0, 1.0)
    # Cool cyan tech/crystal emissions stay bright too!
    cyan_glow_mask = np.clip((arr[:, :, 1] + arr[:, :, 2] - 1.3 * arr[:, :, 0] - 0.45) * 2.4, 0.0, 1.0) * np.clip((lum - 0.42) * 2.5, 0.0, 1.0)
    emissive = np.clip(warm_glow_mask + cyan_glow_mask, 0.0, 1.0)

    # Rich moonlight blue-indigo night grade (darker top sky, readable moonlit foreground)
    sky_dark = 0.52 + 0.48 * np.clip((yy - 0.05) / 0.65, 0.0, 1.0)
    night = np.zeros_like(arr)
    night[:, :, 0] = arr[:, :, 0] * 0.28 * sky_dark + 0.018
    night[:, :, 1] = arr[:, :, 1] * 0.38 * sky_dark + 0.028
    night[:, :, 2] = np.clip(arr[:, :, 2] * 0.64 * sky_dark + 0.082 * (1.0 - yy * 0.35), 0.0, 1.0)

    # Preserve warm lanterns & glowing cyan crystals/LEDs
    glow_col = np.stack([
        np.clip(arr[:, :, 0] * 1.25 + 0.14 * warm_glow_mask, 0.0, 1.0),
        np.clip(arr[:, :, 1] * 1.12 + 0.08 * cyan_glow_mask, 0.0, 1.0),
        np.clip(arr[:, :, 2] * 1.15 + 0.16 * cyan_glow_mask, 0.0, 1.0),
    ], axis=2)
    out = night * (1.0 - emissive[:, :, None] * 0.85) + glow_col * (emissive[:, :, None] * 0.85)

    # Subtle twinkling stars in upper sky (where original luminance was bright sky)
    rng = np.random.default_rng(1337)
    sky_mask = (yy < 0.36) & (lum > 0.45)
    star_noise = rng.random((h, w))
    stars = (star_noise > 0.9988) & sky_mask
    out[stars] = np.clip(out[stars] + np.array([0.55, 0.65, 0.85], dtype=np.float32), 0.0, 1.0)

    return Image.fromarray(np.clip(out * 255.0, 0, 255).astype(np.uint8))


def main():
    fixers = {
        "lagon_pirates": fix_lagon_pirates,
        "atlantis_abysses": fix_atlantis_abysses,
        "base_lunaire": fix_base_lunaire,
        "vaisseau_amiral": fix_vaisseau_amiral,
        "table_festin": fix_table_festin,
        "venise_canaux": fix_venise_canaux,
        "chateau_royal": fix_chateau_royal,
        "savane_soleil": fix_savane_soleil,
        "temple_maya": fix_temple_maya,
    }

    for aid, fn in fixers.items():
        img = fn()
        day_p = os.path.join(ARENAS_DIR, f"bg_{aid}.jpg")
        night_p = os.path.join(ARENAS_DIR, f"bg_{aid}_night.jpg")
        img.save(day_p, quality=93, subsampling=0)
        make_night_vista(img).save(night_p, quality=92, subsampling=0)
        print(f"FIXED BASE + NIGHT: {aid}")


if __name__ == "__main__":
    main()
