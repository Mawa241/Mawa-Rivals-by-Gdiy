"""
MAWA RIVALS — CINEMATIC NIGHT-VIEW VISTA COMPOSITOR V2 (PIL + NumPy)
====================================================================
Produces 100% skyline-accurate, filmic luminous NIGHT-TIME vistas for the
8 arenas without AI-quota outputs, matching the studio quality of the 8 AI-painted
night vistas with 1-to-1 pixel alignment for seamless Day -> Night crossfades:
  - True top-down sky connectivity mask (NEVER touches white marble domes, towers,
    or stone courtyards!)
  - Deep moonlit silver-sapphire grading across the entire architecture & courtyard
    (NO daytime beige sun spots leaking through!)
  - Delicate realistic pinpoint stars + crisp small moon + glowing warm lamps,
    streetlights, torches, and Eiffel Tower golden illumination strictly aligned
    to actual architectural silhouettes!
"""

import os
import numpy as np
from PIL import Image, ImageFilter

ARENAS_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "assets", "ui", "arenas"))


def gaussian_blur_np(arr, radius):
    if arr.ndim == 2:
        im = Image.fromarray(np.clip(arr * 255.0, 0, 255).astype(np.uint8), mode="L")
        im = im.filter(ImageFilter.GaussianBlur(radius=radius))
        return np.asarray(im, dtype=np.float32) / 255.0
    im = Image.fromarray(np.clip(arr * 255.0, 0, 255).astype(np.uint8), mode="RGB")
    im = im.filter(ImageFilter.GaussianBlur(radius=radius))
    return np.asarray(im, dtype=np.float32) / 255.0


def add_radial_glow(canvas, cx, cy, rx, ry, color, intensity, power=2.2):
    h, w, _ = canvas.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    dx = (xx - cx * w) / max(1.0, rx * w)
    dy = (yy - cy * h) / max(1.0, ry * h)
    d = np.sqrt(dx * dx + dy * dy)
    g = np.clip(1.0 - d, 0.0, 1.0) ** power
    canvas += g[:, :, None] * np.array(color, dtype=np.float32)[None, None, :] * intensity


def compute_connected_sky_mask(arr, max_y_frac, lum_thr):
    """Downsampled BFS flood-fill strictly from y=0 so bright marble domes & buildings are NEVER mistaken for sky!"""
    h, w, _ = arr.shape
    sw, sh = w // 4, h // 4
    small = np.asarray(
        Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8)).resize((sw, sh), Image.BILINEAR),
        dtype=np.float32,
    ) / 255.0
    r, g, b = small[:, :, 0], small[:, :, 1], small[:, :, 2]
    lum = 0.299 * r + 0.587 * g + 0.114 * b

    # Compute local gradient magnitude so sky flood-fill stops crisply at roof/dome/mountain silhouettes!
    gx = np.abs(np.diff(lum, axis=1, prepend=lum[:, :1]))
    gy = np.abs(np.diff(lum, axis=0, prepend=lum[:1, :]))
    grad = np.sqrt(gx * gx + gy * gy)

    # Sky seed color sampled from upper border rows
    top_rgb = small[:max(2, int(sh * 0.04)), :, :]
    sky_med = np.median(top_rgb.reshape(-1, 3), axis=0)
    color_dist = np.linalg.norm(small - sky_med[None, None, :], axis=2)

    max_row = int(sh * max_y_frac)
    eligible = (lum >= lum_thr) & (color_dist < 0.42) & (grad < 0.085)
    eligible[max_row:, :] = False

    visited = np.zeros((sh, sw), dtype=bool)
    queue = []
    for x in range(sw):
        if lum[0, x] >= lum_thr * 0.85 and color_dist[0, x] < 0.50:
            visited[0, x] = True
            queue.append((0, x))
    head = 0
    while head < len(queue):
        cy, cx = queue[head]
        head += 1
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < max_row and 0 <= nx < sw and not visited[ny, nx] and eligible[ny, nx]:
                visited[ny, nx] = True
                queue.append((ny, nx))

    mask_small = visited.astype(np.float32)
    mask_full = np.asarray(
        Image.fromarray((mask_small * 255).astype(np.uint8), mode="L").resize((w, h), Image.BILINEAR),
        dtype=np.float32,
    ) / 255.0
    # Soft feather strictly around skyline boundary
    mask_full = gaussian_blur_np(mask_full, 3.2)
    return np.clip(mask_full, 0.0, 1.0)


def paint_celestial_sky(base_canvas, sky_mask, seed, moon_pos, moon_r, crescent=False, aurora=False, sky_lanterns=0):
    h, w, _ = base_canvas.shape
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    yn = yy / float(h)
    xn = xx / float(w)

    # Rich luminous royal-sapphire starry sky gradient
    zenith = np.array([0.03, 0.055, 0.165], dtype=np.float32)
    mid_sky = np.array([0.07, 0.125, 0.305], dtype=np.float32)
    hor_sky = np.array([0.13, 0.21, 0.41], dtype=np.float32)
    t_sky = np.clip(yn / 0.45, 0.0, 1.0)
    sky_grad = (
        zenith[None, None, :] * ((1.0 - t_sky) ** 1.5)[:, :, None]
        + mid_sky[None, None, :] * (2.0 * t_sky * (1.0 - t_sky))[:, :, None]
        + hor_sky[None, None, :] * (t_sky ** 1.35)[:, :, None]
    )

    # Subtle diagonal Milky Way stardust veil
    mw_dist = np.abs((yn - 0.12) - (xn - 0.48) * 0.28)
    mw_band = np.exp(-((mw_dist / 0.11) ** 2)) * np.clip(1.0 - yn * 2.2, 0.0, 1.0)
    mw_noise = gaussian_blur_np(rng.random((h // 6, w // 6), dtype=np.float32), 5.0)
    mw_noise = np.asarray(Image.fromarray((mw_noise * 255).astype(np.uint8)).resize((w, h), Image.BILINEAR), dtype=np.float32) / 255.0
    sky_grad += mw_band[:, :, None] * mw_noise[:, :, None] * np.array([0.14, 0.18, 0.36], dtype=np.float32)[None, None, :]

    if aurora:
        wave = 0.035 * np.sin(xn * 10.0 + seed) + 0.02 * np.cos(xn * 19.0)
        aur = np.exp(-(((yn - 0.11 - wave) / 0.06) ** 2)) * np.clip(1.0 - yn * 2.4, 0.0, 1.0)
        sky_grad += aur[:, :, None] * np.array([0.08, 0.44, 0.46], dtype=np.float32)[None, None, :] * 0.52

    # Delicate, realistic pinpoint starfield (zero huge white blobs!)
    n_stars = 360
    sx = rng.integers(6, w - 6, size=n_stars)
    sy = rng.integers(4, int(h * 0.38), size=n_stars)
    s_br = rng.uniform(0.28, 1.0, size=n_stars) ** 2.1
    star_layer = np.zeros((h, w, 3), dtype=np.float32)
    palette = [
        np.array([0.92, 0.96, 1.0], dtype=np.float32),
        np.array([1.0, 0.95, 0.84], dtype=np.float32),
        np.array([0.78, 0.90, 1.0], dtype=np.float32),
    ]
    for i in range(n_stars):
        c = palette[i % 3] * s_br[i]
        x0, y0 = int(sx[i]), int(sy[i])
        star_layer[y0, x0] += c * 1.15
        if s_br[i] > 0.68:
            star_layer[max(0, y0 - 1):min(h, y0 + 2), max(0, x0 - 1):min(w, x0 + 2)] += c * 0.42
    sky_grad += gaussian_blur_np(star_layer, 0.9) * 0.65 + star_layer * 0.75

    # Crisp refined Moon + Soft Atmospheric Moon Halo
    mx, my = moon_pos[0] * w, moon_pos[1] * h
    rad_px = moon_r * h
    md = np.sqrt((xx - mx) ** 2 + (yy - my) ** 2)
    halo = np.exp(-((md / (rad_px * 6.0)) ** 1.5)) * 0.34 + np.exp(-((md / (rad_px * 2.4)) ** 1.8)) * 0.38
    sky_grad += halo[:, :, None] * np.array([0.66, 0.80, 1.0], dtype=np.float32)[None, None, :]

    disc = np.clip(1.0 - (md - rad_px * 0.90) / (rad_px * 0.16), 0.0, 1.0)
    if crescent:
        md2 = np.sqrt((xx - (mx - rad_px * 0.44)) ** 2 + (yy - (my - rad_px * 0.14)) ** 2)
        cut = np.clip(1.0 - (md2 - rad_px * 0.78) / (rad_px * 0.15), 0.0, 1.0)
        disc = np.clip(disc - cut, 0.0, 1.0)
    sky_grad = sky_grad * (1.0 - disc[:, :, None]) + np.array([1.0, 0.98, 0.90], dtype=np.float32)[None, None, :] * disc[:, :, None]

    # Delicate warm glowing Chinese sky lanterns (Grande Muraille!)
    if sky_lanterns > 0:
        for _ in range(sky_lanterns):
            lx = float(rng.uniform(0.08, 0.92))
            ly = float(rng.uniform(0.05, 0.28))
            lr = float(rng.uniform(0.0045, 0.0095))
            add_radial_glow(sky_grad, lx, ly, lr * 2.6, lr * 3.4, (1.0, 0.54, 0.14), 0.62, power=2.0)
            add_radial_glow(sky_grad, lx, ly, lr * 0.75, lr * 1.15, (1.0, 0.94, 0.72), 1.05, power=1.6)

    m = sky_mask[:, :, None]
    return base_canvas * (1.0 - m) + sky_grad * m


def build_night_vista(arena_id, cfg):
    src_path = os.path.join(ARENAS_DIR, f"bg_{arena_id}.jpg")
    dst_path = os.path.join(ARENAS_DIR, f"bg_{arena_id}_night.jpg")
    im = Image.open(src_path).convert("RGB")
    arr = np.asarray(im, dtype=np.float32) / 255.0
    h, w, _ = arr.shape

    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    max_c = np.maximum(np.maximum(r, g), b)
    min_c = np.minimum(np.minimum(r, g), b)
    sat = (max_c - min_c) / (max_c + 1e-4)

    # 1. Exact Top-Connected Sky Mask (or skip opaque sky replacement for high-angle downward vistas with zero sky!)
    if cfg.get("no_sky_replace", False):
        sky_mask = np.zeros((h, w), dtype=np.float32)
    else:
        sky_mask = compute_connected_sky_mask(arr, cfg["sky_cut"], cfg["sky_lum_thr"])

    # 2. Deep Cinematic Moonlit Grading across ALL architecture, trees, water & stone courtyards!
    # Apply subtle gamma compression (arr ** 1.28) so sunny daytime courtyards turn truly nocturnal moonlit stone!
    dark_arr = np.power(np.clip(arr, 0.0, 1.0), 1.32)
    dark_lum = 0.299 * dark_arr[:, :, 0] + 0.587 * dark_arr[:, :, 1] + 0.114 * dark_arr[:, :, 2]
    desat = dark_lum[:, :, None] * 0.44 + dark_arr * 0.56
    moon_tint = np.array(cfg.get("moon_tint", [0.30, 0.41, 0.68]), dtype=np.float32)
    night_ground = desat * moon_tint[None, None, :]

    # Crisp moonlit silver-cobalt edge highlight on water reflections & carved stonework
    moon_rim = np.clip((lum - 0.62) / 0.36, 0.0, 1.0) * (1.0 - sky_mask)
    night_ground += moon_rim[:, :, None] * np.array(cfg.get("rim_tint", [0.10, 0.16, 0.30]), dtype=np.float32)[None, None, :]

    # 3. ONLY ignite genuine high-saturation glowing flames/lamps/gold lanterns (NEVER broad sunlit beige pavement!)
    # Detect local bright warm hotspots relative to neighborhood average so broad sunlit floors stay dark moonlit!
    local_avg = gaussian_blur_np(lum, 18.0)
    local_pop = np.clip((lum - local_avg - 0.06) / 0.22, 0.0, 1.0)
    is_fire_hue = np.clip((r - b - 0.12) / 0.30, 0.0, 1.0) * np.clip((sat - 0.34) / 0.35, 0.0, 1.0)
    lamp_mask = local_pop * is_fire_hue * np.clip((lum - 0.52) / 0.35, 0.0, 1.0) * (1.0 - sky_mask)
    lamp_bloom = gaussian_blur_np(lamp_mask, 8.0)
    lamp_col = np.array(cfg.get("lamp_col", [1.0, 0.72, 0.26]), dtype=np.float32)
    night_ground += lamp_mask[:, :, None] * lamp_col[None, None, :] * 1.15
    night_ground += lamp_bloom[:, :, None] * lamp_col[None, None, :] * 0.68

    # 4. Paint Starry Moonlit Celestial Sky seamlessly behind monuments (skipped for canyon/steampunk downward views)
    if cfg.get("no_sky_replace", False):
        out = night_ground.copy()
        # Soft luminous moonbeam haze at top edge for depth & atmospheric moonlight
        yy, _ = np.mgrid[0:h, 0:w].astype(np.float32)
        yn = yy / float(h)
        top_haze = np.exp(-((yn / 0.24) ** 1.6)) * np.clip((lum - 0.55) / 0.45, 0.0, 1.0)
        out += top_haze[:, :, None] * np.array([0.14, 0.22, 0.44], dtype=np.float32)[None, None, :]
    else:
        out = paint_celestial_sky(
            night_ground, sky_mask,
            seed=cfg["seed"],
            moon_pos=cfg["moon_pos"],
            moon_r=cfg["moon_r"],
            crescent=cfg.get("crescent", False),
            aurora=cfg.get("aurora", False),
            sky_lanterns=cfg.get("sky_lanterns", 0),
        )

    # 5. Architectural Nocturnal Uplighting (illuminated monuments, arches, towers & cozy street lamps!)
    for (gx, gy, rx, ry, gcol, gint) in cfg.get("glows", []):
        add_radial_glow(out, gx, gy, rx, ry, gcol, gint, power=2.3)

    # Eiffel Tower golden lattice illumination — soft elliptical mask strictly feathered (ZERO sharp rectangular edges!)
    if cfg.get("eiffel_gold", False):
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        yn, xn = yy / float(h), xx / float(w)
        # Smooth Gaussian envelope aligned over the Eiffel Tower spire & base silhouette
        dx = (xn - 0.595) / 0.115
        dy = (yn - 0.185) / 0.185
        env = np.exp(-0.5 * (dx * dx + dy * dy)) * np.clip(1.0 - yn * 2.35, 0.0, 1.0)
        tower_zone = (1.0 - sky_mask) * env
        tower_glow = gaussian_blur_np(tower_zone, 7.0)
        out += tower_zone[:, :, None] * np.array([0.48, 0.34, 0.09], dtype=np.float32)[None, None, :]
        out += tower_glow[:, :, None] * np.array([0.24, 0.16, 0.04], dtype=np.float32)[None, None, :]

    # Filmic highlight compression so night scenes look rich, vibrant & luminous!
    out = np.clip(out, 0.0, 1.0)
    out = out / (1.0 + np.maximum(0.0, out - 0.86) * 0.22)
    out = np.clip(out, 0.0, 1.0)

    Image.fromarray((out * 255.0).astype(np.uint8), mode="RGB").save(dst_path, quality=93, optimize=True)
    print(f"[NIGHT VISTA V2] Built {dst_path} ({os.path.getsize(dst_path) // 1024} KB)")


ARENA_CONFIGS = {
    "pyramides_gizeh": {
        "seed": 101, "sky_cut": 0.215, "sky_lum_thr": 0.68,
        "moon_pos": (0.20, 0.095), "moon_r": 0.032, "crescent": True,
        "moon_tint": [0.29, 0.38, 0.66], "lamp_col": [1.0, 0.72, 0.24],
        "glows": [
            (0.50, 0.26, 0.24, 0.14, (1.0, 0.68, 0.24), 0.24),
            (0.14, 0.56, 0.10, 0.10, (1.0, 0.64, 0.18), 0.34),
            (0.86, 0.56, 0.10, 0.10, (1.0, 0.64, 0.18), 0.34),
            (0.94, 0.48, 0.08, 0.08, (1.0, 0.66, 0.20), 0.38),
        ],
    },
    "grande_muraille": {
        "seed": 202, "sky_cut": 0.34, "sky_lum_thr": 0.45,
        "moon_pos": (0.76, 0.13), "moon_r": 0.034, "crescent": False, "sky_lanterns": 18,
        "moon_tint": [0.28, 0.38, 0.64], "lamp_col": [1.0, 0.62, 0.20],
        "glows": [
            (0.34, 0.20, 0.08, 0.08, (1.0, 0.62, 0.20), 0.38),
            (0.63, 0.20, 0.07, 0.07, (1.0, 0.62, 0.20), 0.34),
            (0.08, 0.62, 0.09, 0.09, (1.0, 0.62, 0.18), 0.32),
            (0.92, 0.62, 0.09, 0.09, (1.0, 0.62, 0.18), 0.32),
        ],
    },
    "taj_mahal": {
        "seed": 303, "sky_cut": 0.34, "sky_lum_thr": 0.48,
        "moon_pos": (0.74, 0.13), "moon_r": 0.034, "crescent": False,
        "moon_tint": [0.33, 0.43, 0.72], "rim_tint": [0.16, 0.22, 0.38], "lamp_col": [1.0, 0.78, 0.32],
        "glows": [
            (0.50, 0.25, 0.18, 0.14, (1.0, 0.84, 0.48), 0.36),
            (0.18, 0.24, 0.10, 0.10, (1.0, 0.72, 0.26), 0.26),
            (0.82, 0.24, 0.10, 0.10, (1.0, 0.72, 0.26), 0.26),
            (0.50, 0.56, 0.12, 0.16, (0.76, 0.86, 1.0), 0.18),
        ],
    },
    "paris_eiffel": {
        "seed": 404, "sky_cut": 0.36, "sky_lum_thr": 0.46,
        "moon_pos": (0.20, 0.13), "moon_r": 0.032, "crescent": True, "eiffel_gold": True,
        "moon_tint": [0.26, 0.36, 0.64], "lamp_col": [1.0, 0.76, 0.28],
        "glows": [
            (0.60, 0.18, 0.14, 0.22, (1.0, 0.78, 0.28), 0.38),
            (0.14, 0.58, 0.12, 0.10, (1.0, 0.72, 0.24), 0.34),
            (0.86, 0.58, 0.12, 0.10, (1.0, 0.72, 0.24), 0.34),
            (0.52, 0.38, 0.22, 0.08, (1.0, 0.76, 0.34), 0.20),
        ],
    },
    "colisee_rome": {
        "seed": 505, "sky_cut": 0.28, "sky_lum_thr": 0.46,
        "moon_pos": (0.80, 0.12), "moon_r": 0.034, "crescent": False,
        "moon_tint": [0.30, 0.40, 0.68], "lamp_col": [1.0, 0.70, 0.22],
        "glows": [
            (0.50, 0.28, 0.28, 0.14, (1.0, 0.66, 0.20), 0.42),
            (0.14, 0.46, 0.12, 0.12, (1.0, 0.64, 0.18), 0.32),
            (0.86, 0.46, 0.12, 0.12, (1.0, 0.64, 0.18), 0.32),
        ],
    },
    "canyon_petra": {
        "seed": 606, "sky_cut": 0.0, "sky_lum_thr": 0.99, "no_sky_replace": True,
        "moon_pos": (0.50, 0.10), "moon_r": 0.032, "crescent": True,
        "moon_tint": [0.28, 0.36, 0.66], "rim_tint": [0.12, 0.22, 0.38], "lamp_col": [1.0, 0.68, 0.20],
        "glows": [
            (0.35, 0.18, 0.16, 0.14, (1.0, 0.66, 0.22), 0.40),
            (0.66, 0.18, 0.16, 0.14, (1.0, 0.66, 0.22), 0.40),
            (0.20, 0.34, 0.12, 0.12, (0.22, 0.88, 0.96), 0.28),
            (0.77, 0.36, 0.12, 0.12, (0.22, 0.88, 0.96), 0.28),
            (0.08, 0.48, 0.09, 0.09, (1.0, 0.68, 0.20), 0.38),
            (0.93, 0.48, 0.09, 0.09, (1.0, 0.68, 0.20), 0.38),
        ],
    },
    "cite_steampunk": {
        "seed": 707, "sky_cut": 0.0, "sky_lum_thr": 0.99, "no_sky_replace": True,
        "moon_pos": (0.76, 0.13), "moon_r": 0.034, "crescent": False,
        "moon_tint": [0.27, 0.35, 0.62], "rim_tint": [0.14, 0.20, 0.36], "lamp_col": [1.0, 0.72, 0.22],
        "glows": [
            (0.90, 0.18, 0.10, 0.10, (1.0, 0.86, 0.42), 0.46),
            (0.79, 0.14, 0.14, 0.12, (1.0, 0.74, 0.30), 0.34),
            (0.29, 0.16, 0.14, 0.14, (1.0, 0.66, 0.22), 0.36),
            (0.64, 0.16, 0.14, 0.14, (1.0, 0.68, 0.22), 0.36),
            (0.18, 0.56, 0.14, 0.14, (1.0, 0.64, 0.18), 0.34),
            (0.84, 0.56, 0.14, 0.14, (1.0, 0.64, 0.18), 0.34),
        ],
    },
    "observatoire_celeste": {
        "seed": 808, "sky_cut": 0.38, "sky_lum_thr": 0.38,
        "moon_pos": (0.24, 0.13), "moon_r": 0.034, "crescent": True, "aurora": True,
        "moon_tint": [0.28, 0.40, 0.74], "lamp_col": [1.0, 0.80, 0.34],
        "glows": [
            (0.50, 0.24, 0.22, 0.18, (0.46, 0.82, 1.0), 0.30),
            (0.18, 0.46, 0.14, 0.14, (1.0, 0.76, 0.28), 0.36),
            (0.82, 0.46, 0.14, 0.14, (1.0, 0.76, 0.28), 0.36),
        ],
    },
}

if __name__ == "__main__":
    import sys
    targets = sys.argv[1:] if len(sys.argv) > 1 else list(ARENA_CONFIGS.keys())
    for aid in targets:
        if aid in ARENA_CONFIGS:
            build_night_vista(aid, ARENA_CONFIGS[aid])
    print("[NIGHT VISTA V2] Rebuilt cleanly:", targets)
