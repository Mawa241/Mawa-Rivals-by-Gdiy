"""
MAWA RIVALS — 12 MUSEUM-GRADE PIXAR BIOME TRANSFORMATIONS (WORLDS #29 TO #40)
=============================================================================
Transforms high-resolution architectural masterworks with selective HSV biome
re-pigmenting, seasonal foliage/mineral shifts, celestial sky grading, luminous
elemental glows, and 1-to-1 pixel-aligned Day + Night vistas so ALL 40 WORLDS
share 100% identical Pixar/Nintendo AAA architectural craftsmanship!
"""

import os
import sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
import build_night_vistas as bnv

ROOT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
ARENAS_DIR = os.path.join(ROOT_DIR, "assets", "ui", "arenas")


def rgb_to_hsv_np(rgb):
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    maxc = np.maximum(np.maximum(r, g), b)
    minc = np.minimum(np.minimum(r, g), b)
    v = maxc
    deltac = maxc - minc
    s = np.where(maxc > 1e-5, deltac / (maxc + 1e-5), 0.0)
    h = np.zeros_like(maxc)
    mask = deltac > 1e-5
    rm = mask & (maxc == r)
    gm = mask & (maxc == g)
    bm = mask & (maxc == b)
    h[rm] = ((g[rm] - b[rm]) / deltac[rm]) % 6.0
    h[gm] = ((b[gm] - r[gm]) / deltac[gm]) + 2.0
    h[bm] = ((r[bm] - g[bm]) / deltac[bm]) + 4.0
    h = (h / 6.0) % 1.0
    return h.astype(np.float32), s.astype(np.float32), v.astype(np.float32)


def hsv_to_rgb_np(h, s, v):
    h6 = (h % 1.0) * 6.0
    i = np.floor(h6).astype(np.int32) % 6
    f = h6 - np.floor(h6)
    p = v * (1.0 - s)
    q = v * (1.0 - f * s)
    t = v * (1.0 - (1.0 - f) * s)
    r = np.choose(i, [v, q, p, p, t, v])
    g = np.choose(i, [t, v, v, q, p, p])
    b = np.choose(i, [p, p, t, v, v, q])
    return np.stack([r, g, b], axis=2).astype(np.float32)


def hue_dist(h, target):
    d = np.abs(h - target)
    return np.minimum(d, 1.0 - d)


def transform_world(wid, cfg):
    src_path = os.path.join(ARENAS_DIR, f"bg_{cfg['src']}.jpg")
    dst_day = os.path.join(ARENAS_DIR, f"bg_{wid}.jpg")
    im = Image.open(src_path).convert("RGB")
    arr = np.asarray(im, dtype=np.float32) / 255.0
    h, s, v = rgb_to_hsv_np(arr)

    # Selective hue remaps (e.g. pink sakura -> molten autumn gold, blue crystals -> blazing magma ruby!)
    for (src_h, width_h, dst_h, sat_mul, val_mul) in cfg.get("hue_remaps", []):
        w = np.clip(1.0 - hue_dist(h, src_h) / max(0.01, width_h), 0.0, 1.0)
        w = w * np.clip((s - 0.12) / 0.22, 0.0, 1.0)
        # Shortest-arc angular lerp on hue circle
        dh = ((dst_h - h + 0.5) % 1.0) - 0.5
        h = (h + dh * w) % 1.0
        s = np.clip(s * (1.0 + (sat_mul - 1.0) * w), 0.0, 1.0)
        v = np.clip(v * (1.0 + (val_mul - 1.0) * w), 0.0, 1.0)

    # Global hue / sat / contrast grading
    if "global_hue" in cfg:
        h = (h + cfg["global_hue"]) % 1.0
    s = np.clip(s * cfg.get("sat_mul", 1.0), 0.0, 1.0)
    out = hsv_to_rgb_np(h, s, v)

    # Color-temperature & studio tint grading
    tint = np.array(cfg.get("rgb_tint", [1.0, 1.0, 1.0]), dtype=np.float32)
    out = np.clip(out * tint[None, None, :], 0.0, 1.0)

    # Subtle lift/gamma for distinct atmospheric identity
    gamma = cfg.get("gamma", 1.0)
    if abs(gamma - 1.0) > 0.005:
        out = np.power(np.clip(out, 0.0, 1.0), gamma)

    # Atmospheric sunlight / elemental glow accents
    for (gx, gy, rx, ry, gcol, gint) in cfg.get("day_glows", []):
        bnv.add_radial_glow(out, gx, gy, rx, ry, gcol, gint, power=2.2)

    # Filmic highlight roll-off
    out = np.clip(out, 0.0, 1.0)
    out = out / (1.0 + np.maximum(0.0, out - 0.88) * 0.20)
    out = np.clip(out, 0.0, 1.0)

    Image.fromarray((out * 255.0).astype(np.uint8), mode="RGB").save(dst_day, quality=93, optimize=True)
    print(f"[PIXAR WORLD] Built Day {dst_day} ({os.path.getsize(dst_day) // 1024} KB)")

    # Immediately synthesize the 1-to-1 pixel-aligned Night vista from this freshly built Day world!
    bnv.build_night_vista(wid, cfg["night"])


PIXAR_12 = {
    "sanctuaire_automne": {
        "src": "sanctuaire_sakura",
        # Pink cherry blossoms -> fiery molten autumn maple red & gold!
        "hue_remaps": [
            (0.93, 0.14, 0.06, 1.48, 0.96),
            (0.02, 0.10, 0.09, 1.32, 1.02),
        ],
        "rgb_tint": [1.06, 0.97, 0.86],
        "day_glows": [(0.72, 0.16, 0.30, 0.20, (1.0, 0.72, 0.24), 0.22)],
        "night": {
            "seed": 921, "sky_cut": 0.22, "sky_lum_thr": 0.64,
            "moon_pos": (0.78, 0.11), "moon_r": 0.032, "crescent": True,
            "moon_tint": [0.30, 0.34, 0.62], "lamp_col": [1.0, 0.70, 0.20],
            "glows": [(0.18, 0.72, 0.12, 0.12, (1.0, 0.72, 0.22), 0.42), (0.82, 0.72, 0.12, 0.12, (1.0, 0.72, 0.22), 0.42)],
        },
    },
    "fjord_boreal": {
        "src": "royaume_glace",
        # Arctic blue glacier -> crisp frost-white cliffs, sapphire-emerald Nordic fjord water & violet-green aurora!
        "hue_remaps": [
            (0.56, 0.12, 0.49, 1.15, 0.98),
            (0.75, 0.14, 0.44, 1.25, 1.04),
        ],
        "rgb_tint": [0.94, 1.02, 1.02],
        "day_glows": [(0.50, 0.08, 0.42, 0.16, (0.28, 0.96, 0.78), 0.24)],
        "night": {
            "seed": 922, "sky_cut": 0.26, "sky_lum_thr": 0.56,
            "moon_pos": (0.24, 0.12), "moon_r": 0.034, "crescent": False, "aurora": True,
            "moon_tint": [0.18, 0.42, 0.60], "lamp_col": [0.32, 0.98, 0.78],
            "glows": [(0.50, 0.12, 0.40, 0.16, (0.18, 0.98, 0.74), 0.34), (0.16, 0.62, 0.14, 0.14, (0.34, 0.94, 0.88), 0.26)],
        },
    },
    "colonie_mars": {
        "src": "base_lunaire",
        # Silver-grey lunar regolith -> rich Martian terracotta crimson & ochre canyon dust!
        "hue_remaps": [(0.58, 0.12, 0.52, 1.15, 1.02)],
        "rgb_tint": [1.24, 0.78, 0.58],
        "sat_mul": 1.35,
        "day_glows": [(0.50, 0.18, 0.38, 0.18, (1.0, 0.56, 0.28), 0.24)],
        "night": {
            "seed": 923, "sky_cut": 0.0, "sky_lum_thr": 0.99, "no_sky_replace": True,
            "moon_pos": (0.50, 0.12), "moon_r": 0.030, "crescent": False,
            "moon_tint": [0.34, 0.24, 0.44], "rim_tint": [0.26, 0.18, 0.36], "lamp_col": [0.24, 0.94, 1.0],
            "glows": [(0.28, 0.30, 0.12, 0.12, (0.24, 0.92, 1.0), 0.44), (0.82, 0.30, 0.12, 0.12, (0.24, 0.92, 1.0), 0.44)],
        },
    },
    "station_supernova": {
        "src": "vaisseau_amiral",
        # Golden cobalt galaxy -> dazzling violet-magenta supernova plasma deck!
        "hue_remaps": [
            (0.11, 0.14, 0.88, 1.35, 1.05),
            (0.56, 0.14, 0.78, 1.25, 1.02),
        ],
        "rgb_tint": [1.02, 0.90, 1.10],
        "day_glows": [(0.60, 0.36, 0.24, 0.18, (0.98, 0.38, 0.88), 0.22)],
        "night": {
            "seed": 924, "sky_cut": 0.0, "sky_lum_thr": 0.99, "no_sky_replace": True,
            "moon_pos": (0.50, 0.10), "moon_r": 0.030, "crescent": False,
            "moon_tint": [0.26, 0.20, 0.48], "rim_tint": [0.22, 0.16, 0.42], "lamp_col": [0.96, 0.36, 1.0],
            "glows": [(0.60, 0.36, 0.22, 0.18, (0.98, 0.34, 0.86), 0.38), (0.14, 0.44, 0.12, 0.16, (0.34, 0.86, 1.0), 0.36)],
        },
    },
    "grotte_magma": {
        "src": "grotte_cristal",
        # Amethyst & turquoise crystals + blue river -> blazing ruby crystals & molten lava falls!
        "hue_remaps": [
            (0.50, 0.16, 0.06, 1.55, 1.10),
            (0.76, 0.16, 0.02, 1.45, 1.08),
            (0.38, 0.14, 0.09, 1.45, 1.05),
        ],
        "rgb_tint": [1.14, 0.86, 0.76],
        "day_glows": [(0.48, 0.34, 0.24, 0.18, (1.0, 0.46, 0.12), 0.28)],
        "night": {
            "seed": 925, "sky_cut": 0.0, "sky_lum_thr": 0.99, "no_sky_replace": True,
            "moon_pos": (0.50, 0.10), "moon_r": 0.030, "crescent": False,
            "moon_tint": [0.34, 0.20, 0.34], "rim_tint": [0.32, 0.18, 0.24], "lamp_col": [1.0, 0.50, 0.12],
            "glows": [(0.48, 0.34, 0.22, 0.16, (1.0, 0.44, 0.10), 0.46), (0.14, 0.40, 0.12, 0.14, (1.0, 0.26, 0.14), 0.42)],
        },
    },
    "cite_emeraude": {
        "src": "atlantis_abysses",
        # Turquoise sunlit Atlantis -> enchanted emerald-jade sunken bioluminescent citadel!
        "hue_remaps": [
            (0.54, 0.16, 0.41, 1.24, 1.02),
            (0.96, 0.12, 0.84, 1.30, 1.04),
        ],
        "rgb_tint": [0.88, 1.08, 0.94],
        "day_glows": [(0.50, 0.16, 0.28, 0.18, (0.28, 1.0, 0.68), 0.22)],
        "night": {
            "seed": 926, "sky_cut": 0.0, "sky_lum_thr": 0.99, "no_sky_replace": True,
            "moon_pos": (0.50, 0.10), "moon_r": 0.030, "crescent": False,
            "moon_tint": [0.16, 0.38, 0.46], "rim_tint": [0.14, 0.40, 0.34], "lamp_col": [0.32, 1.0, 0.72],
            "glows": [(0.50, 0.18, 0.24, 0.18, (0.24, 1.0, 0.66), 0.34), (0.84, 0.62, 0.14, 0.14, (0.94, 0.42, 0.96), 0.30)],
        },
    },
    "patisserie_royale": {
        "src": "table_festin",
        # Warm wooden dining table -> dreamy pastel strawberry-cream & rose-gold candy banquet!
        "hue_remaps": [
            (0.08, 0.10, 0.94, 1.15, 1.06),
            (0.32, 0.12, 0.46, 1.22, 1.04),
        ],
        "rgb_tint": [1.06, 0.96, 1.04],
        "day_glows": [(0.50, 0.16, 0.36, 0.20, (1.0, 0.80, 0.92), 0.18)],
        "night": {
            "seed": 927, "sky_cut": 0.0, "sky_lum_thr": 0.99, "no_sky_replace": True,
            "moon_pos": (0.50, 0.10), "moon_r": 0.030, "crescent": False,
            "moon_tint": [0.34, 0.24, 0.48], "rim_tint": [0.20, 0.14, 0.30], "lamp_col": [1.0, 0.80, 0.38],
            "glows": [(0.24, 0.16, 0.14, 0.14, (1.0, 0.76, 0.32), 0.48), (0.49, 0.16, 0.14, 0.14, (1.0, 0.76, 0.32), 0.48), (0.84, 0.16, 0.14, 0.14, (1.0, 0.76, 0.32), 0.48)],
        },
    },
    "venise_carnaval": {
        "src": "venise_canaux",
        # Afternoon Venice -> warm golden-rose Venetian Sunset Carnival!
        "hue_remaps": [
            (0.56, 0.14, 0.62, 1.20, 0.96),
            (0.08, 0.10, 0.04, 1.28, 1.00),
        ],
        "rgb_tint": [1.10, 0.92, 0.92],
        "day_glows": [(0.50, 0.14, 0.42, 0.20, (1.0, 0.62, 0.36), 0.24)],
        "night": {
            "seed": 928, "sky_cut": 0.28, "sky_lum_thr": 0.60,
            "moon_pos": (0.24, 0.12), "moon_r": 0.034, "crescent": False,
            "moon_tint": [0.30, 0.30, 0.62], "lamp_col": [1.0, 0.76, 0.28],
            "glows": [(0.14, 0.46, 0.14, 0.14, (1.0, 0.74, 0.26), 0.44), (0.84, 0.48, 0.14, 0.14, (1.0, 0.74, 0.26), 0.44)],
        },
    },
    "canyon_rubis": {
        "src": "canyon_petra",
        # Sandstone Petra -> blazing crimson-amber Ruby Gorge with turquoise waterfalls!
        "hue_remaps": [
            (0.07, 0.10, 0.98, 1.32, 0.98),
            (0.50, 0.14, 0.46, 1.38, 1.05),
        ],
        "rgb_tint": [1.10, 0.88, 0.90],
        "day_glows": [(0.50, 0.22, 0.30, 0.18, (1.0, 0.56, 0.26), 0.22)],
        "night": {
            "seed": 929, "sky_cut": 0.0, "sky_lum_thr": 0.99, "no_sky_replace": True,
            "moon_pos": (0.50, 0.10), "moon_r": 0.030, "crescent": True,
            "moon_tint": [0.34, 0.26, 0.56], "rim_tint": [0.22, 0.20, 0.38], "lamp_col": [1.0, 0.68, 0.22],
            "glows": [(0.35, 0.18, 0.16, 0.14, (1.0, 0.62, 0.22), 0.44), (0.66, 0.18, 0.16, 0.14, (1.0, 0.62, 0.22), 0.44)],
        },
    },
    "olympe_soleil": {
        "src": "ciel_eternel",
        # Sky islands -> Golden Aegean Sunrise Mount Olympus!
        "hue_remaps": [
            (0.58, 0.14, 0.56, 1.24, 1.02),
            (0.28, 0.14, 0.16, 1.26, 1.02),
        ],
        "rgb_tint": [1.08, 0.98, 0.86],
        "day_glows": [(0.50, 0.12, 0.44, 0.22, (1.0, 0.84, 0.42), 0.26)],
        "night": {
            "seed": 930, "sky_cut": 0.28, "sky_lum_thr": 0.54,
            "moon_pos": (0.76, 0.12), "moon_r": 0.034, "crescent": True, "aurora": True,
            "moon_tint": [0.28, 0.38, 0.68], "lamp_col": [1.0, 0.80, 0.30],
            "glows": [(0.16, 0.52, 0.14, 0.14, (1.0, 0.76, 0.28), 0.38), (0.84, 0.52, 0.14, 0.14, (1.0, 0.76, 0.28), 0.38)],
        },
    },
    "atoll_corail": {
        "src": "lagon_pirates",
        # Pirate Cove -> Electric Bora-Bora Sunset Turquoise & Hibiscus Coral Lagoon!
        "hue_remaps": [
            (0.48, 0.14, 0.51, 1.38, 1.08),
            (0.26, 0.14, 0.33, 1.22, 1.02),
        ],
        "rgb_tint": [1.02, 1.02, 1.06],
        "day_glows": [(0.50, 0.12, 0.38, 0.18, (1.0, 0.86, 0.56), 0.20)],
        "night": {
            "seed": 931, "sky_cut": 0.16, "sky_lum_thr": 0.64,
            "moon_pos": (0.34, 0.08), "moon_r": 0.032, "crescent": True,
            "moon_tint": [0.20, 0.40, 0.68], "rim_tint": [0.14, 0.38, 0.52], "lamp_col": [1.0, 0.74, 0.24],
            "glows": [(0.50, 0.58, 0.26, 0.18, (0.18, 0.94, 0.96), 0.28), (0.78, 0.44, 0.14, 0.12, (1.0, 0.70, 0.24), 0.40)],
        },
    },
    "archive_astrale": {
        "src": "bibliotheque_magique",
        # Warm oak library -> Enchanted Celestial Sapphire & Gold Arcane Archive!
        "hue_remaps": [
            (0.08, 0.12, 0.62, 0.92, 0.96),
            (0.14, 0.08, 0.13, 1.35, 1.08),
        ],
        "rgb_tint": [0.88, 0.96, 1.14],
        "day_glows": [(0.50, 0.16, 0.26, 0.20, (0.42, 0.86, 1.0), 0.24)],
        "night": {
            "seed": 932, "sky_cut": 0.0, "sky_lum_thr": 0.99, "no_sky_replace": True,
            "moon_pos": (0.50, 0.10), "moon_r": 0.030, "crescent": False,
            "moon_tint": [0.20, 0.28, 0.58], "rim_tint": [0.18, 0.32, 0.52], "lamp_col": [0.38, 0.90, 1.0],
            "glows": [(0.50, 0.18, 0.20, 0.18, (1.0, 0.84, 0.36), 0.46), (0.24, 0.16, 0.14, 0.14, (0.34, 0.88, 1.0), 0.40), (0.76, 0.16, 0.14, 0.14, (0.34, 0.88, 1.0), 0.40)],
        },
    },
}


if __name__ == "__main__":
    # Remove unused low-poly Blender JPGs so zero low-grade textures pollute the repo!
    old_blender = [
        "foret_champignons", "fjord_viking", "royaume_bonbons", "atelier_jouets",
        "stade_olympe", "chalet_alpes", "jardin_bonsai", "mine_or",
        "serre_royale", "tokyo_festival", "cyber_seoul", "atoll_bora",
    ]
    for ob in old_blender:
        for suf in ("", "_night"):
            p = os.path.join(ARENAS_DIR, f"bg_{ob}{suf}.jpg")
            if os.path.isfile(p):
                os.remove(p)

    for wid, cfg in PIXAR_12.items():
        transform_world(wid, cfg)
    print("[PIXAR WORLD] ALL 12 MUSEUM-GRADE WORLDS (24 DAY+NIGHT VISTAS) BUILT — 40 TOTAL AAA WORLDS READY!")
