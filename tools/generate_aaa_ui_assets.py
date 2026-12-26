import math
import os
from PIL import Image, ImageDraw, ImageFilter

OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "ui", "aaa")
os.makedirs(OUT_DIR, exist_ok=True)


def clamp(v, lo, hi):
    return lo if v < lo else (hi if v > hi else v)


def lerp(a, b, t):
    return a + (b - a) * t


def lerp_col(c1, c2, t):
    return tuple(lerp(c1[i], c2[i], t) for i in range(len(c1)))


def sd_rounded_box(px, py, bx, by, r):
    qx = abs(px) - bx + r
    qy = abs(py) - by + r
    return math.hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0) - r


def bake_glossy_9slice(
    filename,
    w,
    h,
    radius,
    pad,
    top_col,
    mid_col,
    bot_col,
    border_top_col,
    border_bot_col,
    border_w=3.0,
    lip_h=6.0,
    lip_col=None,
    gloss_strength=0.22,
    shadow_alpha=155,
    shadow_y=5.0,
    shadow_blur=8.0,
    skew_x=0.0,
    top_glow_col=None,
    bot_glow_col=None,
):
    """Render a 2x-supersampled crisp SDF rounded glossy AAA game button/card texture."""
    ss = 2
    sw, sh = w * ss, h * ss
    img = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    pxs = img.load()

    cx = sw * 0.5
    cy = sh * 0.5 - (shadow_y * ss * 0.25)
    bx = (w * 0.5 - pad) * ss
    by = (h * 0.5 - pad) * ss
    rad = radius * ss
    bw = border_w * ss
    lh = lip_h * ss

    for y in range(sh):
        ny_raw = (y - (cy - by)) / max(1.0, (2.0 * by))
        ny = clamp(ny_raw, 0.0, 1.0)
        # Apply gentle skew along X based on vertical offset
        skew_off = (ny - 0.5) * skew_x * ss
        for x in range(sw):
            rx = (x - cx) + skew_off
            ry = y - cy

            # Main shape SDF
            d = sd_rounded_box(rx, ry, bx, by, rad)

            # Drop shadow SDF (shifted down)
            ds = sd_rounded_box(rx, ry - shadow_y * ss, bx, by, rad)

            r_out, g_out, b_out, a_out = 0.0, 0.0, 0.0, 0.0

            # Soft outer shadow
            if ds < shadow_blur * ss:
                st = clamp(1.0 - max(0.0, ds) / max(1.0, shadow_blur * ss), 0.0, 1.0)
                sa = (st * st) * (shadow_alpha / 255.0)
                r_out, g_out, b_out, a_out = 8.0, 4.0, 26.0, sa

            # Main silhouette coverage (1.5px AA)
            cov = clamp(0.5 - d / 1.6, 0.0, 1.0)
            if cov > 0.0:
                # 3-stop vertical gradient
                if ny < 0.52:
                    body = lerp_col(top_col, mid_col, ny / 0.52)
                else:
                    body = lerp_col(mid_col, bot_col, (ny - 0.52) / 0.48)

                cr, cg, cb, ca = body[0], body[1], body[2], body[3]

                # 3D bottom lip bevel inside silhouette
                if lip_col is not None and lh > 0.0:
                    bot_dist = (by - ry)
                    if bot_dist < lh:
                        lt = clamp(1.0 - bot_dist / max(1.0, lh), 0.0, 1.0)
                        lt = lt * lt
                        cr = lerp(cr, lip_col[0], lt * 0.92)
                        cg = lerp(cg, lip_col[1], lt * 0.92)
                        cb = lerp(cb, lip_col[2], lt * 0.92)

                # Glossy top specular sheen (arched across top 42%)
                if gloss_strength > 0.0 and ny < 0.48:
                    nx = abs(rx) / max(1.0, bx)
                    arch = 0.38 - 0.10 * (nx * nx)
                    if ny < arch:
                        gt = clamp(1.0 - ny / max(0.01, arch), 0.0, 1.0)
                        gl = gloss_strength * (0.45 + 0.55 * gt)
                        cr = lerp(cr, 255.0, gl)
                        cg = lerp(cg, 255.0, gl)
                        cb = lerp(cb, 255.0, gl)

                # Optional top inner glow (for active tab or gold cards)
                if top_glow_col is not None and ny < 0.36:
                    t_g = clamp(1.0 - ny / 0.36, 0.0, 1.0)
                    t_g = t_g * t_g * (top_glow_col[3] / 255.0)
                    cr = lerp(cr, top_glow_col[0], t_g)
                    cg = lerp(cg, top_glow_col[1], t_g)
                    cb = lerp(cb, top_glow_col[2], t_g)

                # Optional bottom inner glow (for active bottom tab golden floor glow)
                if bot_glow_col is not None and ny > 0.72:
                    b_g = clamp((ny - 0.72) / 0.28, 0.0, 1.0)
                    b_g = b_g * b_g * (bot_glow_col[3] / 255.0)
                    cr = lerp(cr, bot_glow_col[0], b_g)
                    cg = lerp(cg, bot_glow_col[1], b_g)
                    cb = lerp(cb, bot_glow_col[2], b_g)

                # Crisp luminous gradient border
                if bw > 0.0 and d > -bw - 1.2:
                    b_cov = clamp((d + bw) / 1.5, 0.0, 1.0)
                    b_col = lerp_col(border_top_col, border_bot_col, ny)
                    # Extra bright specular rim right at top edge
                    if ny < 0.14:
                        sp = (1.0 - ny / 0.14) * 0.45
                        b_col = (lerp(b_col[0], 255.0, sp), lerp(b_col[1], 255.0, sp), lerp(b_col[2], 255.0, sp), b_col[3])
                    cr = lerp(cr, b_col[0], b_cov * (b_col[3] / 255.0))
                    cg = lerp(cg, b_col[1], b_cov * (b_col[3] / 255.0))
                    cb = lerp(cb, b_col[2], b_cov * (b_col[3] / 255.0))
                    ca = max(ca, b_col[3] * b_cov)

                # Composite over shadow
                src_a = (ca / 255.0) * cov
                inv_a = 1.0 - src_a
                out_a = src_a + a_out * inv_a
                if out_a > 1e-5:
                    r_out = (cr * src_a + r_out * a_out * inv_a) / out_a
                    g_out = (cg * src_a + g_out * a_out * inv_a) / out_a
                    b_out = (cb * src_a + b_out * a_out * inv_a) / out_a
                    a_out = out_a

            pxs[x, y] = (
                int(clamp(round(r_out), 0, 255)),
                int(clamp(round(g_out), 0, 255)),
                int(clamp(round(b_out), 0, 255)),
                int(clamp(round(a_out * 255.0), 0, 255)),
            )

    final = img.resize((w, h), Image.Resampling.LANCZOS)
    final.save(os.path.join(OUT_DIR, filename))
    print(f"[BAKED 9-SLICE] {filename} ({w}x{h})")


def bake_all_9slices():
    # 1. Primary Gold CTA (JOUER) - Normal, Hover, Pressed
    bake_glossy_9slice(
        "btn_gold_norm.png", 160, 112, radius=24, pad=10,
        top_col=(255, 240, 68, 255), mid_col=(255, 198, 12, 255), bot_col=(246, 146, 4, 255),
        border_top_col=(255, 253, 185, 255), border_bot_col=(224, 110, 0, 255),
        border_w=3.2, lip_h=9.0, lip_col=(214, 96, 0), gloss_strength=0.26, shadow_alpha=185, shadow_y=7.0, shadow_blur=9.0,
    )
    bake_glossy_9slice(
        "btn_gold_hover.png", 160, 112, radius=24, pad=10,
        top_col=(255, 248, 110, 255), mid_col=(255, 214, 34, 255), bot_col=(255, 162, 16, 255),
        border_top_col=(255, 255, 225, 255), border_bot_col=(242, 128, 10, 255),
        border_w=3.5, lip_h=9.5, lip_col=(226, 108, 4), gloss_strength=0.34, shadow_alpha=210, shadow_y=8.0, shadow_blur=10.0,
    )
    bake_glossy_9slice(
        "btn_gold_press.png", 160, 112, radius=24, pad=10,
        top_col=(242, 196, 22, 255), mid_col=(236, 166, 6, 255), bot_col=(214, 116, 0, 255),
        border_top_col=(255, 240, 130, 255), border_bot_col=(188, 86, 0, 255),
        border_w=3.0, lip_h=4.0, lip_col=(180, 78, 0), gloss_strength=0.14, shadow_alpha=120, shadow_y=3.0, shadow_blur=5.0,
    )

    # 2. Secondary Electric Violet CTA (REJOINDRE SALON) - Normal, Hover, Pressed
    bake_glossy_9slice(
        "btn_purple_norm.png", 160, 104, radius=22, pad=10,
        top_col=(154, 88, 255, 255), mid_col=(104, 42, 244, 255), bot_col=(68, 20, 194, 255),
        border_top_col=(212, 178, 255, 255), border_bot_col=(92, 42, 215, 255),
        border_w=2.8, lip_h=8.0, lip_col=(46, 10, 146), gloss_strength=0.22, shadow_alpha=175, shadow_y=6.5, shadow_blur=8.5,
    )
    bake_glossy_9slice(
        "btn_purple_hover.png", 160, 104, radius=22, pad=10,
        top_col=(174, 112, 255, 255), mid_col=(124, 62, 255, 255), bot_col=(82, 32, 218, 255),
        border_top_col=(232, 208, 255, 255), border_bot_col=(120, 68, 245, 255),
        border_w=3.2, lip_h=8.5, lip_col=(56, 16, 168), gloss_strength=0.30, shadow_alpha=200, shadow_y=7.5, shadow_blur=9.5,
    )
    bake_glossy_9slice(
        "btn_purple_press.png", 160, 104, radius=22, pad=10,
        top_col=(122, 62, 232, 255), mid_col=(84, 30, 210, 255), bot_col=(54, 14, 164, 255),
        border_top_col=(186, 152, 255, 255), border_bot_col=(72, 28, 185, 255),
        border_w=2.6, lip_h=3.5, lip_col=(36, 8, 120), gloss_strength=0.12, shadow_alpha=110, shadow_y=3.0, shadow_blur=5.0,
    )

    # 2B. Compact AAA Glossy Pill Buttons (for 36px-62px UI buttons with zero corner pinching!)
    bake_glossy_9slice(
        "btn_gold_sm_norm.png", 140, 56, radius=18, pad=5,
        top_col=(255, 240, 72, 255), mid_col=(255, 198, 12, 255), bot_col=(244, 144, 4, 255),
        border_top_col=(255, 253, 190, 255), border_bot_col=(218, 104, 0, 255),
        border_w=2.4, lip_h=5.0, lip_col=(208, 92, 0), gloss_strength=0.25, shadow_alpha=150, shadow_y=4.0, shadow_blur=5.0,
    )
    bake_glossy_9slice(
        "btn_gold_sm_hover.png", 140, 56, radius=18, pad=5,
        top_col=(255, 248, 118, 255), mid_col=(255, 214, 34, 255), bot_col=(255, 162, 16, 255),
        border_top_col=(255, 255, 228, 255), border_bot_col=(238, 124, 10, 255),
        border_w=2.6, lip_h=5.5, lip_col=(220, 104, 4), gloss_strength=0.32, shadow_alpha=175, shadow_y=4.5, shadow_blur=5.5,
    )
    bake_glossy_9slice(
        "btn_gold_sm_press.png", 140, 56, radius=18, pad=5,
        top_col=(240, 192, 20, 255), mid_col=(234, 164, 6, 255), bot_col=(212, 114, 0, 255),
        border_top_col=(255, 238, 130, 255), border_bot_col=(186, 84, 0, 255),
        border_w=2.2, lip_h=2.5, lip_col=(176, 76, 0), gloss_strength=0.14, shadow_alpha=95, shadow_y=2.0, shadow_blur=3.0,
    )
    bake_glossy_9slice(
        "btn_purple_sm_norm.png", 140, 56, radius=18, pad=5,
        top_col=(152, 86, 255, 255), mid_col=(102, 40, 242, 255), bot_col=(66, 18, 190, 255),
        border_top_col=(212, 178, 255, 255), border_bot_col=(92, 42, 215, 255),
        border_w=2.2, lip_h=5.0, lip_col=(44, 10, 142), gloss_strength=0.20, shadow_alpha=145, shadow_y=4.0, shadow_blur=5.0,
    )
    bake_glossy_9slice(
        "btn_purple_sm_hover.png", 140, 56, radius=18, pad=5,
        top_col=(172, 110, 255, 255), mid_col=(122, 60, 255, 255), bot_col=(82, 32, 218, 255),
        border_top_col=(232, 208, 255, 255), border_bot_col=(120, 68, 245, 255),
        border_w=2.4, lip_h=5.5, lip_col=(56, 16, 166), gloss_strength=0.28, shadow_alpha=170, shadow_y=4.5, shadow_blur=5.5,
    )
    bake_glossy_9slice(
        "btn_purple_sm_press.png", 140, 56, radius=18, pad=5,
        top_col=(120, 60, 228, 255), mid_col=(82, 28, 208, 255), bot_col=(52, 14, 162, 255),
        border_top_col=(186, 152, 255, 255), border_bot_col=(72, 28, 185, 255),
        border_w=2.0, lip_h=2.5, lip_col=(36, 8, 120), gloss_strength=0.12, shadow_alpha=90, shadow_y=2.0, shadow_blur=3.0,
    )

    # 3. Left Sidebar Quick Cards (Dark Glossy Indigo + Gold/Violet Rim) - Normal & Hover
    bake_glossy_9slice(
        "card_side_norm.png", 148, 86, radius=16, pad=8,
        top_col=(56, 26, 142, 244), mid_col=(34, 15, 96, 246), bot_col=(20, 9, 64, 248),
        border_top_col=(182, 140, 255, 255), border_bot_col=(104, 66, 212, 230),
        border_w=2.2, lip_h=3.5, lip_col=(14, 6, 46), gloss_strength=0.14, shadow_alpha=160, shadow_y=5.0, shadow_blur=7.5,
    )
    bake_glossy_9slice(
        "card_side_hover.png", 148, 86, radius=16, pad=8,
        top_col=(76, 38, 178, 250), mid_col=(48, 22, 128, 250), bot_col=(28, 13, 86, 252),
        border_top_col=(255, 224, 96, 255), border_bot_col=(156, 104, 255, 255),
        border_w=2.6, lip_h=4.0, lip_col=(22, 10, 68), gloss_strength=0.22, shadow_alpha=190, shadow_y=6.0, shadow_blur=8.5,
    )
    bake_glossy_9slice(
        "card_side_gold.png", 148, 86, radius=16, pad=8,
        top_col=(68, 34, 152, 246), mid_col=(38, 17, 104, 248), bot_col=(22, 10, 68, 250),
        border_top_col=(255, 220, 90, 255), border_bot_col=(136, 90, 235, 235),
        border_w=2.4, lip_h=3.5, lip_col=(16, 8, 50), gloss_strength=0.16, shadow_alpha=165, shadow_y=5.0, shadow_blur=7.5,
        top_glow_col=(255, 200, 60, 52),
    )

    # 4. Featured Tournament Promo Card (Right Sidebar)
    bake_glossy_9slice(
        "card_tournoi.png", 160, 160, radius=20, pad=10,
        top_col=(48, 24, 148, 248), mid_col=(24, 14, 96, 250), bot_col=(14, 8, 62, 252),
        border_top_col=(150, 210, 255, 255), border_bot_col=(118, 76, 245, 245),
        border_w=2.6, lip_h=4.5, lip_col=(10, 6, 44), gloss_strength=0.18, shadow_alpha=190, shadow_y=6.5, shadow_blur=9.0,
        top_glow_col=(90, 165, 255, 70),
    )

    # 5. Top-Left Profile Card & Top-Right Currency Pills
    bake_glossy_9slice(
        "card_profile.png", 160, 88, radius=18, pad=8,
        top_col=(46, 22, 134, 242), mid_col=(28, 13, 88, 246), bot_col=(17, 8, 58, 248),
        border_top_col=(168, 138, 255, 255), border_bot_col=(92, 66, 204, 225),
        border_w=2.2, lip_h=3.0, lip_col=(12, 6, 42), gloss_strength=0.14, shadow_alpha=155, shadow_y=5.0, shadow_blur=7.0,
    )
    bake_glossy_9slice(
        "pill_currency.png", 136, 56, radius=22, pad=6,
        top_col=(36, 18, 108, 242), mid_col=(22, 10, 74, 246), bot_col=(14, 7, 50, 248),
        border_top_col=(150, 118, 245, 240), border_bot_col=(82, 58, 188, 220),
        border_w=2.0, lip_h=2.0, lip_col=(10, 5, 36), gloss_strength=0.12, shadow_alpha=135, shadow_y=3.5, shadow_blur=5.5,
    )

    # 6. Bottom Dock Tabs (Active Golden Bevel Glow vs Inactive Dark Glass)
    bake_glossy_9slice(
        "tab_active_gold.png", 160, 86, radius=14, pad=4,
        top_col=(118, 72, 22, 250), mid_col=(46, 24, 96, 252), bot_col=(28, 14, 72, 254),
        border_top_col=(255, 232, 92, 255), border_bot_col=(255, 178, 18, 255),
        border_w=2.6, lip_h=4.0, lip_col=(255, 198, 24), gloss_strength=0.14, shadow_alpha=120, shadow_y=2.0, shadow_blur=4.0,
        top_glow_col=(255, 210, 54, 128), bot_glow_col=(255, 196, 36, 145),
    )
    bake_glossy_9slice(
        "tab_inactive.png", 160, 86, radius=14, pad=4,
        top_col=(40, 22, 114, 244), mid_col=(25, 12, 78, 248), bot_col=(15, 7, 52, 252),
        border_top_col=(136, 108, 232, 210), border_bot_col=(56, 36, 134, 180),
        border_w=1.8, lip_h=2.0, lip_col=(10, 4, 36), gloss_strength=0.10, shadow_alpha=90, shadow_y=2.0, shadow_blur=3.0,
    )
    bake_glossy_9slice(
        "tab_hover.png", 160, 86, radius=14, pad=4,
        top_col=(62, 34, 152, 248), mid_col=(38, 18, 108, 250), bot_col=(22, 10, 72, 252),
        border_top_col=(190, 162, 255, 245), border_bot_col=(102, 68, 212, 220),
        border_w=2.2, lip_h=2.5, lip_col=(16, 8, 52), gloss_strength=0.16, shadow_alpha=110, shadow_y=2.0, shadow_blur=3.5,
    )


def make_ss_icon(filename, draw_fn, out_size=96):
    ss = 4
    s = out_size * ss
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    draw_fn(d, s)
    final = img.resize((out_size, out_size), Image.Resampling.LANCZOS)
    final.save(os.path.join(OUT_DIR, filename))
    print(f"[BAKED ICON] {filename} ({out_size}x{out_size})")


def bake_all_vector_icons():
    W = (255, 255, 255, 255)
    GOLD = (255, 212, 42, 255)
    GOLD_HI = (255, 244, 148, 255)
    GOLD_DK = (206, 128, 6, 255)
    RUBY = (232, 46, 82, 255)

    # 1. House (ACCUEIL)
    def draw_home(d, s):
        # Roof
        roof = [(s * 0.50, s * 0.14), (s * 0.12, s * 0.50), (s * 0.22, s * 0.54), (s * 0.50, s * 0.28), (s * 0.78, s * 0.54), (s * 0.88, s * 0.50)]
        d.polygon(roof, fill=W)
        # Chimney
        d.rounded_rectangle([s * 0.67, s * 0.20, s * 0.78, s * 0.42], radius=s * 0.03, fill=W)
        # Body
        d.rounded_rectangle([s * 0.22, s * 0.46, s * 0.78, s * 0.86], radius=s * 0.06, fill=W)
        # Door cutout (transparent)
        d.rounded_rectangle([s * 0.41, s * 0.62, s * 0.59, s * 0.88], radius=s * 0.04, fill=(0, 0, 0, 0))
    make_ss_icon("nav_home.png", draw_home, 96)

    # 2. Gamepad (JEU SOLO)
    def draw_solo(d, s):
        # Main controller body + grips
        d.ellipse([s * 0.10, s * 0.28, s * 0.48, s * 0.78], fill=W)
        d.ellipse([s * 0.52, s * 0.28, s * 0.90, s * 0.78], fill=W)
        d.rounded_rectangle([s * 0.24, s * 0.26, s * 0.76, s * 0.62], radius=s * 0.12, fill=W)
        # D-pad cutout (left)
        d.rounded_rectangle([s * 0.24, s * 0.41, s * 0.38, s * 0.49], radius=s * 0.02, fill=(0, 0, 0, 0))
        d.rounded_rectangle([s * 0.27, s * 0.37, s * 0.35, s * 0.53], radius=s * 0.02, fill=(0, 0, 0, 0))
        # Action buttons cutout (right)
        for bx, by in [(0.68, 0.38), (0.76, 0.45), (0.68, 0.52), (0.60, 0.45)]:
            r = s * 0.036
            d.ellipse([s * bx - r, s * by - r, s * bx + r, s * by + r], fill=(0, 0, 0, 0))
    make_ss_icon("nav_solo.png", draw_solo, 96)

    # 3. Trophy Silhouette (COLLECTION)
    def draw_collection(d, s):
        # Cup body
        d.rounded_rectangle([s * 0.27, s * 0.14, s * 0.73, s * 0.54], radius=s * 0.12, fill=W)
        d.ellipse([s * 0.27, s * 0.26, s * 0.73, s * 0.64], fill=W)
        # Left & right handles
        d.arc([s * 0.11, s * 0.20, s * 0.34, s * 0.48], start=90, end=270, fill=W, width=int(s * 0.065))
        d.arc([s * 0.66, s * 0.20, s * 0.89, s * 0.48], start=270, end=90, fill=W, width=int(s * 0.065))
        # Stem & pedestal
        d.rectangle([s * 0.44, s * 0.58, s * 0.56, s * 0.76], fill=W)
        d.rounded_rectangle([s * 0.30, s * 0.74, s * 0.70, s * 0.86], radius=s * 0.04, fill=W)
    make_ss_icon("nav_collection.png", draw_collection, 96)

    # 4. T-Shirt Silhouette (PERSONNALISATION)
    def draw_custom(d, s):
        pts = [
            (s * 0.34, s * 0.18),
            (s * 0.10, s * 0.34),
            (s * 0.20, s * 0.52),
            (s * 0.30, s * 0.44),
            (s * 0.30, s * 0.84),
            (s * 0.70, s * 0.84),
            (s * 0.70, s * 0.44),
            (s * 0.80, s * 0.52),
            (s * 0.90, s * 0.34),
            (s * 0.66, s * 0.18),
        ]
        d.polygon(pts, fill=W)
        # Crew neck cutout
        d.ellipse([s * 0.38, s * 0.10, s * 0.62, s * 0.30], fill=(0, 0, 0, 0))
    make_ss_icon("nav_custom.png", draw_custom, 96)

    # 5. Shopping Cart (BOUTIQUE)
    def draw_shop(d, s):
        lw = int(s * 0.075)
        # Handle + diagonal frame
        d.line([(s * 0.12, s * 0.22), (s * 0.24, s * 0.22), (s * 0.34, s * 0.66), (s * 0.78, s * 0.66)], fill=W, width=lw, joint="curve")
        # Basket polygon
        basket = [(s * 0.27, s * 0.32), (s * 0.86, s * 0.32), (s * 0.78, s * 0.58), (s * 0.33, s * 0.58)]
        d.polygon(basket, fill=W)
        # Wheels
        r = s * 0.075
        for wx in [0.40, 0.72]:
            d.ellipse([s * wx - r, s * 0.78 - r, s * wx + r, s * 0.78 + r], fill=W)
    make_ss_icon("nav_shop.png", draw_shop, 96)

    # 6. 3-Player Group Silhouette (REJOINDRE SALON)
    def draw_group(d, s):
        # Side people (smaller, slightly lower)
        for sx in [0.22, 0.78]:
            hr = s * 0.105
            d.ellipse([s * sx - hr, s * 0.30 - hr, s * sx + hr, s * 0.30 + hr], fill=W)
            d.pieslice([s * sx - s * 0.18, s * 0.44, s * sx + s * 0.18, s * 0.86], start=180, end=360, fill=W)
            d.rounded_rectangle([s * sx - s * 0.18, s * 0.62, s * sx + s * 0.18, s * 0.76], radius=s * 0.05, fill=W)
        # Center person (larger, front with crisp cutout outline)
        hr_c = s * 0.135
        d.ellipse([s * 0.50 - hr_c * 1.15, s * 0.24 - hr_c * 1.15, s * 0.50 + hr_c * 1.15, s * 0.24 + hr_c * 1.15], fill=(0, 0, 0, 0))
        d.pieslice([s * 0.25, s * 0.38, s * 0.75, s * 0.90], start=180, end=360, fill=(0, 0, 0, 0))
        d.ellipse([s * 0.50 - hr_c, s * 0.24 - hr_c, s * 0.50 + hr_c, s * 0.24 + hr_c], fill=W)
        d.pieslice([s * 0.28, s * 0.42, s * 0.72, s * 0.90], start=180, end=360, fill=W)
        d.rounded_rectangle([s * 0.28, s * 0.64, s * 0.72, s * 0.80], radius=s * 0.06, fill=W)
    make_ss_icon("ico_group_players.png", draw_group, 112)

    # 7. Notification Bell
    def draw_bell(d, s):
        d.ellipse([s * 0.43, s * 0.12, s * 0.57, s * 0.25], fill=W)
        d.pieslice([s * 0.24, s * 0.18, s * 0.76, s * 0.78], start=180, end=360, fill=W)
        d.rectangle([s * 0.24, s * 0.46, s * 0.76, s * 0.68], fill=W)
        d.rounded_rectangle([s * 0.16, s * 0.64, s * 0.84, s * 0.75], radius=s * 0.05, fill=W)
        d.ellipse([s * 0.40, s * 0.75, s * 0.60, s * 0.89], fill=W)
    make_ss_icon("ico_bell.png", draw_bell, 96)

    # 8. Settings Gear
    def draw_gear(d, s):
        cx, cy = s * 0.5, s * 0.5
        for i in range(8):
            ang = i * (math.pi / 4.0)
            tx = cx + math.cos(ang) * s * 0.34
            ty = cy + math.sin(ang) * s * 0.34
            r = s * 0.105
            d.ellipse([tx - r, ty - r, tx + r, ty + r], fill=W)
        r_out = s * 0.32
        r_in = s * 0.15
        d.ellipse([cx - r_out, cy - r_out, cx + r_out, cy + r_out], fill=W)
        d.ellipse([cx - r_in, cy - r_in, cx + r_in, cy + r_in], fill=(0, 0, 0, 0))
    make_ss_icon("ico_gear.png", draw_gear, 96)

    # 9. Missions Gold Medal (Ribbon + Star Medallion)
    def draw_medal(d, s):
        # Ribbon V
        d.polygon([(s * 0.26, s * 0.12), (s * 0.44, s * 0.12), (s * 0.54, s * 0.48), (s * 0.38, s * 0.48)], fill=(255, 190, 26, 255))
        d.polygon([(s * 0.74, s * 0.12), (s * 0.56, s * 0.12), (s * 0.46, s * 0.48), (s * 0.62, s * 0.48)], fill=RUBY)
        # Outer rim
        cx, cy = s * 0.50, s * 0.62
        r1 = s * 0.28
        r2 = s * 0.22
        d.ellipse([cx - r1, cy - r1, cx + r1, cy + r1], fill=GOLD_HI)
        d.ellipse([cx - r2, cy - r2, cx + r2, cy + r2], fill=GOLD_DK)
        # 5-point star
        pts = []
        for i in range(10):
            ang = -math.pi * 0.5 + i * math.pi / 5.0
            rad = s * 0.16 if i % 2 == 0 else s * 0.07
            pts.append((cx + math.cos(ang) * rad, cy + math.sin(ang) * rad))
        d.polygon(pts, fill=GOLD_HI)
    make_ss_icon("ico_medal.png", draw_medal, 96)

    # 10. Edit Pencil
    def draw_pencil(d, s):
        lw = int(s * 0.16)
        d.line([(s * 0.28, s * 0.72), (s * 0.74, s * 0.26)], fill=W, width=lw)
        d.polygon([(s * 0.16, s * 0.84), (s * 0.22, s * 0.62), (s * 0.38, s * 0.78)], fill=W)
    make_ss_icon("ico_pencil.png", draw_pencil, 64)

    # 11. Sleek Right Chevron (>)
    def draw_chevron(d, s):
        lw = int(s * 0.14)
        d.line([(s * 0.32, s * 0.18), (s * 0.68, s * 0.50), (s * 0.32, s * 0.82)], fill=W, width=lw, joint="curve")
    make_ss_icon("ico_chevron_right.png", draw_chevron, 64)

    # 12. Clock (Tournoi countdown)
    def draw_clock(d, s):
        cx, cy = s * 0.5, s * 0.5
        r = s * 0.38
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=GOLD_HI)
        r2 = s * 0.30
        d.ellipse([cx - r2, cy - r2, cx + r2, cy + r2], fill=(42, 24, 118, 255))
        lw = int(s * 0.08)
        d.line([(cx, cy - s * 0.20), (cx, cy), (cx + s * 0.16, cy + s * 0.06)], fill=GOLD_HI, width=lw)
    make_ss_icon("ico_clock.png", draw_clock, 64)

    # 13. Gleaming Golden Crown (Mini Avatar Crown + Tournoi Header Crown)
    def draw_crown(d, s):
        pts = [
            (s * 0.16, s * 0.74),
            (s * 0.10, s * 0.30),
            (s * 0.32, s * 0.50),
            (s * 0.50, s * 0.18),
            (s * 0.68, s * 0.50),
            (s * 0.90, s * 0.30),
            (s * 0.84, s * 0.74),
        ]
        d.polygon(pts, fill=GOLD)
        # Inner lighter highlight polygon
        pts_hi = [
            (s * 0.22, s * 0.66),
            (s * 0.17, s * 0.38),
            (s * 0.34, s * 0.54),
            (s * 0.50, s * 0.26),
            (s * 0.66, s * 0.54),
            (s * 0.83, s * 0.38),
            (s * 0.78, s * 0.66),
        ]
        d.polygon(pts_hi, fill=GOLD_HI)
        # Bottom gold band
        d.rounded_rectangle([s * 0.15, s * 0.68, s * 0.85, s * 0.84], radius=s * 0.06, fill=GOLD_DK)
        d.rounded_rectangle([s * 0.17, s * 0.70, s * 0.83, s * 0.80], radius=s * 0.04, fill=GOLD)
        # Crown tips pearls
        for bx, by in [(0.10, 0.28), (0.50, 0.16), (0.90, 0.28)]:
            r = s * 0.065
            d.ellipse([s * bx - r, s * by - r, s * bx + r, s * by + r], fill=GOLD_HI)
        # Center ruby gem
        d.ellipse([s * 0.44, s * 0.69, s * 0.56, s * 0.81], fill=RUBY)
    make_ss_icon("ico_crown_gold.png", draw_crown, 128)


if __name__ == "__main__":
    bake_all_9slices()
    bake_all_vector_icons()
    print("ALL_AAA_BASE_ASSETS_DONE")
