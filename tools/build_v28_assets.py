"""
MAWA RIVALS — V28 ASSET PIPELINE (Night Vistas + 4 AAA Weapon Icons + 3D Biome Ambiences & Weapon SFX)
======================================================================================================
1) Installs Pyramide Maya backdrop & builds 12 pixel-aligned Night vistas for all 12 new AI worlds.
2) Paints 4 crisp 128x128 glossy Pixar-style weapon icons (snowball, pistol, hole, teleport).
3) Synthesizes 8 brand-new pure environmental 3D biome ambience beds (ZERO particle chimes/tinks!)
   AND refreshes Paris Eiffel & Sky Wind ambiences to pure realistic city/wind atmosphere.
4) Synthesizes 6 tactile 44.1 kHz weapon/rule SFX (snowball throw, ice freeze, ice shatter,
   pistol shock shot, teleport warp, pitfall hole fall).
"""

import os
import math
import shutil
import subprocess
import tempfile
import wave
from concurrent.futures import ProcessPoolExecutor, as_completed
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
ARENAS_DIR = os.path.join(ROOT_DIR, "assets", "ui", "arenas")
UI_DIR = os.path.join(ROOT_DIR, "assets", "ui")
AUDIO_DIR = os.path.join(ROOT_DIR, "assets", "audio")
AMB_DIR = os.path.join(AUDIO_DIR, "ambience")
BRAIN_DIR = r"C:\Users\HP VICTUS\.gemini\antigravity\brain\06900796-7d54-4b59-a9ed-8f2d928966db"
SR = 44100

# Import proven night-vista generator helpers
import sys
sys.path.insert(0, os.path.dirname(__file__))
import build_night_vistas as bnv


NEW_AI_NIGHT_CONFIGS = {
    "atlantis_abysses": {
        "seed": 901, "sky_cut": 0.0, "sky_lum_thr": 0.99, "no_sky_replace": True,
        "moon_pos": (0.50, 0.10), "moon_r": 0.030, "crescent": False,
        "moon_tint": [0.16, 0.34, 0.56], "rim_tint": [0.10, 0.34, 0.44], "lamp_col": [0.40, 0.96, 1.0],
        "glows": [
            (0.50, 0.16, 0.24, 0.18, (0.18, 0.84, 0.96), 0.32),
            (0.16, 0.62, 0.14, 0.14, (0.96, 0.42, 0.72), 0.26),
            (0.84, 0.62, 0.14, 0.14, (0.28, 0.96, 0.84), 0.28),
        ],
    },
    "base_lunaire": {
        "seed": 902, "sky_cut": 0.0, "sky_lum_thr": 0.99, "no_sky_replace": True,
        "moon_pos": (0.50, 0.12), "moon_r": 0.030, "crescent": False,
        "moon_tint": [0.22, 0.28, 0.46], "rim_tint": [0.18, 0.28, 0.46], "lamp_col": [0.34, 0.90, 1.0],
        "glows": [
            (0.50, 0.16, 0.22, 0.14, (0.34, 0.72, 1.0), 0.32),
            (0.28, 0.30, 0.10, 0.12, (0.22, 0.90, 1.0), 0.42),
            (0.82, 0.30, 0.10, 0.12, (0.22, 0.90, 1.0), 0.42),
        ],
    },
    "vaisseau_amiral": {
        "seed": 903, "sky_cut": 0.0, "sky_lum_thr": 0.99, "no_sky_replace": True,
        "moon_pos": (0.50, 0.10), "moon_r": 0.030, "crescent": False,
        "moon_tint": [0.22, 0.28, 0.50], "rim_tint": [0.16, 0.24, 0.42], "lamp_col": [0.36, 0.90, 1.0],
        "glows": [
            (0.60, 0.36, 0.22, 0.18, (0.98, 0.72, 0.30), 0.28),
            (0.14, 0.44, 0.12, 0.16, (0.24, 0.88, 1.0), 0.34),
            (0.88, 0.44, 0.12, 0.16, (0.24, 0.88, 1.0), 0.34),
        ],
    },
    "grotte_cristal": {
        "seed": 904, "sky_cut": 0.0, "sky_lum_thr": 0.99, "no_sky_replace": True,
        "moon_pos": (0.50, 0.10), "moon_r": 0.030, "crescent": False,
        "moon_tint": [0.22, 0.22, 0.46], "rim_tint": [0.18, 0.32, 0.48], "lamp_col": [0.76, 0.44, 1.0],
        "glows": [
            (0.12, 0.38, 0.12, 0.14, (0.76, 0.36, 1.0), 0.42),
            (0.76, 0.36, 0.12, 0.14, (0.24, 0.96, 0.72), 0.42),
            (0.46, 0.32, 0.18, 0.14, (0.24, 0.86, 0.96), 0.28),
        ],
    },
    "table_festin": {
        "seed": 905, "sky_cut": 0.0, "sky_lum_thr": 0.99, "no_sky_replace": True,
        "moon_pos": (0.50, 0.10), "moon_r": 0.030, "crescent": False,
        "moon_tint": [0.28, 0.26, 0.44], "rim_tint": [0.14, 0.12, 0.22], "lamp_col": [1.0, 0.78, 0.30],
        "glows": [
            (0.24, 0.16, 0.14, 0.14, (1.0, 0.74, 0.26), 0.48),
            (0.49, 0.16, 0.14, 0.14, (1.0, 0.74, 0.26), 0.48),
            (0.84, 0.16, 0.14, 0.14, (1.0, 0.74, 0.26), 0.48),
        ],
    },
    "venise_canaux": {
        "seed": 906, "sky_cut": 0.28, "sky_lum_thr": 0.62,
        "moon_pos": (0.74, 0.12), "moon_r": 0.032, "crescent": True,
        "moon_tint": [0.28, 0.36, 0.64], "lamp_col": [1.0, 0.74, 0.28],
        "glows": [
            (0.14, 0.46, 0.14, 0.14, (1.0, 0.72, 0.24), 0.38),
            (0.84, 0.48, 0.14, 0.14, (1.0, 0.72, 0.24), 0.38),
            (0.46, 0.38, 0.14, 0.10, (1.0, 0.78, 0.34), 0.30),
        ],
    },
    "chateau_royal": {
        "seed": 907, "sky_cut": 0.32, "sky_lum_thr": 0.56,
        "moon_pos": (0.76, 0.12), "moon_r": 0.034, "crescent": False,
        "moon_tint": [0.28, 0.38, 0.68], "lamp_col": [1.0, 0.76, 0.28],
        "glows": [
            (0.36, 0.36, 0.18, 0.14, (1.0, 0.74, 0.26), 0.36),
            (0.14, 0.48, 0.12, 0.12, (1.0, 0.70, 0.24), 0.30),
            (0.82, 0.50, 0.12, 0.12, (1.0, 0.70, 0.24), 0.30),
        ],
    },
    "savane_soleil": {
        "seed": 908, "sky_cut": 0.26, "sky_lum_thr": 0.64,
        "moon_pos": (0.24, 0.11), "moon_r": 0.034, "crescent": True,
        "moon_tint": [0.28, 0.34, 0.62], "lamp_col": [1.0, 0.70, 0.24],
        "glows": [
            (0.68, 0.16, 0.22, 0.12, (0.64, 0.78, 1.0), 0.20),
            (0.50, 0.54, 0.20, 0.14, (1.0, 0.68, 0.22), 0.26),
        ],
    },
    "bibliotheque_magique": {
        "seed": 909, "sky_cut": 0.0, "sky_lum_thr": 0.99, "no_sky_replace": True,
        "moon_pos": (0.50, 0.10), "moon_r": 0.030, "crescent": False,
        "moon_tint": [0.26, 0.24, 0.46], "rim_tint": [0.16, 0.16, 0.30], "lamp_col": [1.0, 0.78, 0.28],
        "glows": [
            (0.50, 0.18, 0.20, 0.18, (1.0, 0.80, 0.32), 0.44),
            (0.24, 0.16, 0.12, 0.14, (0.52, 0.74, 1.0), 0.30),
            (0.76, 0.16, 0.12, 0.14, (0.52, 0.74, 1.0), 0.30),
        ],
    },
    "lagon_pirates": {
        "seed": 910, "sky_cut": 0.16, "sky_lum_thr": 0.64,
        "moon_pos": (0.58, 0.08), "moon_r": 0.032, "crescent": False,
        "moon_tint": [0.22, 0.38, 0.64], "rim_tint": [0.12, 0.32, 0.44], "lamp_col": [1.0, 0.72, 0.22],
        "glows": [
            (0.78, 0.44, 0.14, 0.12, (1.0, 0.68, 0.20), 0.46),
            (0.18, 0.44, 0.12, 0.12, (1.0, 0.70, 0.22), 0.32),
            (0.50, 0.62, 0.24, 0.18, (0.22, 0.86, 0.94), 0.20),
        ],
    },
    "laboratoire_alchimie": {
        "seed": 911, "sky_cut": 0.0, "sky_lum_thr": 0.99, "no_sky_replace": True,
        "moon_pos": (0.50, 0.10), "moon_r": 0.030, "crescent": False,
        "moon_tint": [0.22, 0.26, 0.46], "rim_tint": [0.14, 0.26, 0.34], "lamp_col": [0.42, 1.0, 0.56],
        "glows": [
            (0.17, 0.64, 0.14, 0.14, (0.28, 1.0, 0.46), 0.48),
            (0.78, 0.54, 0.14, 0.14, (0.28, 1.0, 0.46), 0.48),
            (0.55, 0.44, 0.12, 0.12, (0.28, 0.92, 1.0), 0.44),
            (0.86, 0.76, 0.14, 0.14, (0.34, 1.0, 0.42), 0.46),
        ],
    },
    "temple_maya": {
        "seed": 912, "sky_cut": 0.20, "sky_lum_thr": 0.66,
        "moon_pos": (0.76, 0.10), "moon_r": 0.032, "crescent": True,
        "moon_tint": [0.24, 0.38, 0.58], "rim_tint": [0.12, 0.30, 0.36], "lamp_col": [1.0, 0.74, 0.22],
        "glows": [
            (0.24, 0.46, 0.14, 0.14, (0.22, 0.92, 0.88), 0.32),
            (0.76, 0.46, 0.14, 0.14, (0.22, 0.92, 0.88), 0.32),
            (0.50, 0.30, 0.18, 0.14, (1.0, 0.72, 0.22), 0.34),
        ],
    },
}


def paint_weapon_icons():
    """Paint 4 crisp 128x128 stylized Pixar/arcade weapon icons matching MAWA RIVALS UI."""
    os.makedirs(UI_DIR, exist_ok=True)
    sz = 128

    def make_badge(bg_top, bg_bot, border_col):
        im = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
        dr = ImageDraw.Draw(im)
        # Soft radial dark rim + vibrant glossy circle
        dr.ellipse((4, 4, sz - 4, sz - 4), fill=border_col)
        dr.ellipse((10, 10, sz - 10, sz - 10), fill=bg_bot)
        dr.ellipse((14, 12, sz - 14, sz - 28), fill=bg_top)
        return im, dr

    # 1. icon_snowball.png (frosty ice orb + crisp 6-point snowflake!)
    im, dr = make_badge((96, 224, 255, 255), (28, 126, 226, 255), (218, 248, 255, 255))
    dr.ellipse((28, 28, 100, 100), fill=(224, 248, 255, 255), outline=(110, 210, 255, 255), width=4)
    dr.ellipse((38, 34, 72, 62), fill=(255, 255, 255, 225))
    cx, cy = 64, 64
    for k in range(6):
        ang = k * math.pi / 3.0
        x2 = cx + int(math.cos(ang) * 24)
        y2 = cy + int(math.sin(ang) * 24)
        dr.line((cx, cy, x2, y2), fill=(36, 152, 238, 255), width=4)
    im.save(os.path.join(UI_DIR, "icon_snowball.png"))

    # 2. icon_pistol.png (stylized Pixar shock blaster pistol with glowing orange barrel!)
    im, dr = make_badge((255, 134, 52, 255), (194, 42, 28, 255), (255, 218, 86, 255))
    # Handle
    dr.polygon([(38, 66), (56, 66), (48, 100), (28, 96)], fill=(52, 46, 72, 255), outline=(255, 214, 92, 255))
    # Main sleek barrel body
    dr.rounded_rectangle((28, 42, 92, 68), radius=10, fill=(246, 248, 255, 255), outline=(34, 38, 56, 255), width=4)
    dr.rounded_rectangle((36, 48, 84, 58), radius=4, fill=(255, 198, 42, 255))
    # Glowing plasma muzzle blast
    dr.ellipse((86, 40, 114, 68), fill=(255, 248, 146, 255))
    dr.ellipse((92, 46, 108, 62), fill=(255, 255, 255, 255))
    im.save(os.path.join(UI_DIR, "icon_pistol.png"))

    # 3. icon_hole.png (swirling dark pitfall abyss with glowing violet-gold warning rim!)
    im, dr = make_badge((122, 64, 212, 255), (42, 16, 94, 255), (255, 206, 64, 255))
    dr.ellipse((18, 36, 110, 96), fill=(18, 10, 32, 255), outline=(192, 114, 255, 255), width=5)
    dr.ellipse((28, 44, 100, 88), fill=(8, 4, 16, 255), outline=(122, 54, 214, 255), width=3)
    # Downward arrow warning sign
    dr.polygon([(64, 82), (48, 56), (58, 56), (58, 26), (70, 26), (70, 56), (80, 56)], fill=(255, 214, 68, 255))
    im.save(os.path.join(UI_DIR, "icon_hole.png"))

    # 4. icon_teleport.png (electric cyan warp portal with 4-direction 3-tile arrows!)
    im, dr = make_badge((38, 232, 214, 255), (14, 108, 178, 255), (206, 255, 248, 255))
    dr.ellipse((34, 34, 94, 94), fill=(22, 58, 116, 255), outline=(124, 255, 244, 255), width=5)
    dr.ellipse((46, 46, 82, 82), fill=(196, 255, 252, 255))
    # 4 crisp cardinal arrows
    for (pts) in [
        [(64, 14), (54, 30), (74, 30)],
        [(64, 114), (54, 98), (74, 98)],
        [(14, 64), (30, 54), (30, 74)],
        [(114, 64), (98, 54), (98, 74)],
    ]:
        dr.polygon(pts, fill=(255, 238, 112, 255))
    im.save(os.path.join(UI_DIR, "icon_teleport.png"))
    print("[V28 ASSETS] Built 4 crisp weapon icons!")


# Import DSP helpers from build_mawa_audio_aaa
import build_mawa_audio_aaa as bma


def build_pure_ambience(args):
    """Pure realistic environmental soundscape beds — ZERO particle chimes or musical tinkles!"""
    amb_id, kind, seed = args
    rng = np.random.default_rng(seed)
    dur = 12.0
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float32) / SR
    buf = np.zeros((n, 2), dtype=np.float32)

    def lfo(cycles, ph=0.0):
        return 0.5 + 0.5 * np.sin(2.0 * math.pi * cycles * (t / dur) + ph)

    pL = bma.pink_noise(n, rng)
    pR = bma.pink_noise(n, rng)

    if kind == "underwater":
        # Deep ocean current swell + gentle muffled bubbles + warm sonar depth
        curL = bma.bandpass_fft(pL, 45, 340) * (0.55 + 0.45 * lfo(2, 0.0)) * 0.55
        curR = bma.bandpass_fft(pR, 50, 380) * (0.55 + 0.45 * lfo(2, 1.5)) * 0.55
        buf[:, 0] += curL
        buf[:, 1] += curR
        for _ in range(18):
            pos = int(rng.integers(0, n))
            bn = int(0.11 * SR)
            bt = np.arange(bn, dtype=np.float32) / SR
            f0 = float(rng.uniform(220.0, 540.0))
            f_sw = f0 * (1.0 + 1.4 * (bt / 0.11))
            bub = np.sin(np.cumsum(2 * math.pi * f_sw / SR)) * np.sin(math.pi * bt / 0.11)
            bma.add_stereo_note(buf, pos, bub.astype(np.float32), pan=float(rng.uniform(-0.8, 0.8)), gain=0.14)

    elif kind == "lunar_space":
        # Deep subtle space vacuum sub-hum + faint solar-wind radio sweep
        hum = (0.38 * np.sin(2 * math.pi * 48.0 * t) + 0.22 * np.sin(2 * math.pi * 96.0 * t)) * (0.6 + 0.4 * lfo(1, 0.2)) * 0.24
        airL = bma.bandpass_fft(pL, 180, 680) * (0.3 + 0.7 * lfo(1, 0.0)) * 0.16
        airR = bma.bandpass_fft(pR, 200, 720) * (0.3 + 0.7 * lfo(1, 2.2)) * 0.16
        buf[:, 0] += hum + airL
        buf[:, 1] += hum + airR

    elif kind == "starship":
        # Sleek flagship bridge engine turbine drone + ventilation airflow
        eng = (0.42 * np.sin(2 * math.pi * 62.0 * t) + 0.26 * np.sin(2 * math.pi * 124.0 * t) + 0.14 * np.sin(2 * math.pi * 186.0 * t)) * 0.26
        ventL = bma.bandpass_fft(pL, 260, 1450) * 0.20
        ventR = bma.bandpass_fft(pR, 280, 1520) * 0.20
        buf[:, 0] += eng + ventL
        buf[:, 1] += eng + ventR

    elif kind == "crystal_cave":
        # Hollow subterranean cavern air draft + echoing water droplets!
        cavL = bma.bandpass_fft(pL, 70, 420) * (0.5 + 0.5 * lfo(2, 0.4)) * 0.36
        cavR = bma.bandpass_fft(pR, 75, 450) * (0.5 + 0.5 * lfo(2, 1.9)) * 0.36
        buf[:, 0] += cavL
        buf[:, 1] += cavR
        for _ in range(9):
            pos = int(rng.integers(0, n))
            dn = int(0.09 * SR)
            dt = np.arange(dn, dtype=np.float32) / SR
            f0 = float(rng.uniform(780.0, 1420.0))
            f_sw = f0 * (1.0 + 0.65 * (dt / 0.09))
            drop = np.sin(np.cumsum(2 * math.pi * f_sw / SR)) * np.exp(-dt * 42.0)
            bma.add_stereo_note(buf, pos, drop.astype(np.float32), pan=float(rng.uniform(-0.8, 0.8)), gain=0.18)

    elif kind == "cozy_indoor":
        # Warm hall/hearth ambiance: gentle fireplace crackle + quiet wooden room air
        roomL = bma.bandpass_fft(pL, 90, 620) * 0.22
        roomR = bma.bandpass_fft(pR, 100, 660) * 0.22
        buf[:, 0] += roomL
        buf[:, 1] += roomR
        for _ in range(28):
            pos = int(rng.integers(0, n))
            cn = int(0.028 * SR)
            ct = np.arange(cn, dtype=np.float32) / SR
            pop = bma.bandpass_fft(rng.standard_normal(cn).astype(np.float32), 1100, 5200) * np.exp(-ct * 120.0)
            bma.add_stereo_note(buf, pos, pop, pan=float(rng.uniform(-0.75, 0.75)), gain=float(rng.uniform(0.10, 0.24)))

    elif kind == "coastal_lagoon":
        # Rolling turquoise ocean waves washing gently onto coral sand + warm sea breeze!
        waveL = bma.bandpass_fft(pL, 160, 1850) * (0.25 + 0.75 * (lfo(2, 0.0) ** 1.8)) * 0.42
        waveR = bma.bandpass_fft(pR, 180, 1950) * (0.25 + 0.75 * (lfo(2, 0.55) ** 1.8)) * 0.42
        breeze = bma.bandpass_fft(pL, 220, 920) * 0.20
        buf[:, 0] += waveL + breeze
        buf[:, 1] += waveR + np.roll(breeze, 3400)

    elif kind == "savanna_wind":
        # Warm sweeping golden grassland wind gusts + distant river waterfall rush!
        gustL = bma.bandpass_fft(pL, 180, 1180) * (0.35 + 0.65 * lfo(2, 0.2)) * 0.42
        gustR = bma.bandpass_fft(pR, 200, 1260) * (0.35 + 0.65 * lfo(3, 1.8)) * 0.42
        falls = bma.bandpass_fft(pL, 420, 2600) * 0.16
        buf[:, 0] += gustL + falls
        buf[:, 1] += gustR + np.roll(falls, 2600)

    elif kind == "festival_city":
        # Bustling Parisian / Tokyo city river breeze + warm distant boulevard & café murmur (zero harsh sirens!)
        breezeL = bma.bandpass_fft(pL, 140, 880) * (0.5 + 0.5 * lfo(2, 0.0)) * 0.26
        breezeR = bma.bandpass_fft(pR, 160, 920) * (0.5 + 0.5 * lfo(2, 1.5)) * 0.26
        murmurL = bma.bandpass_fft(pL, 320, 1650) * (0.55 + 0.45 * lfo(3, 0.7)) * 0.22
        murmurR = bma.bandpass_fft(pR, 350, 1720) * (0.55 + 0.45 * lfo(4, 2.1)) * 0.22
        buf[:, 0] += breezeL + murmurL
        buf[:, 1] += breezeR + murmurR

    elif kind == "pure_sky_wind":
        # Pure high-altitude wind & distant cloud waterfall — ZERO chimes!
        wL = bma.bandpass_fft(pL, 150, 820) * (0.40 + 0.60 * lfo(2, 0.0)) * 0.44
        wR = bma.bandpass_fft(pR, 170, 860) * (0.40 + 0.60 * lfo(2, 1.6)) * 0.44
        whistle = bma.bandpass_fft(pL, 540, 1280) * (lfo(1, 0.5) ** 2.4) * 0.14
        buf[:, 0] += wL + whistle
        buf[:, 1] += wR + np.roll(whistle, int(0.22 * SR))

    elif kind == "pure_arctic_wind":
        # Pure frosty mountain wind gusts — ZERO chimes!
        wL = bma.bandpass_fft(pL, 220, 1750) * (0.32 + 0.68 * lfo(2, 0.2)) * 0.44
        wR = bma.bandpass_fft(pR, 260, 1950) * (0.32 + 0.68 * lfo(3, 1.9)) * 0.44
        buf[:, 0] += wL
        buf[:, 1] += wR

    buf = bma.apply_looping_reverb(buf, wet=0.30, decay=0.48)
    buf = bma.master_track(buf, target_rms=0.12)
    out_path = os.path.join(AMB_DIR, f"amb_{amb_id}.ogg")
    bma.encode_ogg_stereo(out_path, buf, quality="2")
    return f"amb_{amb_id} ({os.path.getsize(out_path) // 1024} KB)"


def build_new_weapon_sfx():
    rng = np.random.default_rng(2828)

    def save_wav(name, stereo, peak=0.84):
        m = float(np.max(np.abs(stereo))) + 1e-6
        bma.write_wav_stereo(os.path.join(AUDIO_DIR, f"{name}.wav"), (stereo / m) * peak)

    def m2s(sig, spread=0.0025):
        out = np.zeros((len(sig), 2), dtype=np.float32)
        out[:, 0] = sig
        out[:, 1] = np.roll(sig, int(spread * SR))
        return out

    # 1. Snowball throw whoosh
    n = int(0.24 * SR)
    t = np.arange(n, dtype=np.float32) / SR
    env = np.sin(math.pi * t / 0.24) ** 1.2
    y = bma.bandpass_fft(rng.standard_normal(n).astype(np.float32), 620, 4200) * env * 0.72 + np.sin(np.cumsum(2 * math.pi * (520 - 240 * t / 0.24) / SR)) * env * 0.28
    save_wav("sfx_snowball_throw", m2s(y.astype(np.float32)), 0.80)

    # 2. Ice Freeze crystal lock!
    n = int(0.55 * SR)
    t = np.arange(n, dtype=np.float32) / SR
    frost = bma.bandpass_fft(rng.standard_normal(n).astype(np.float32), 1800, 9500) * np.minimum(1.0, t / 0.02) * np.exp(-t * 5.2) * 0.65
    ring = (0.5 * np.sin(2 * math.pi * 1980 * t) + 0.4 * np.sin(2 * math.pi * 2960 * t) + 0.3 * np.sin(2 * math.pi * 4180 * t)) * np.exp(-t * 7.5) * 0.55
    save_wav("sfx_ice_freeze", m2s((frost + ring).astype(np.float32), 0.004), 0.86)

    # 3. Ice Shatter thaw break!
    n = int(0.42 * SR)
    t = np.arange(n, dtype=np.float32) / SR
    crack = bma.bandpass_fft(rng.standard_normal(n).astype(np.float32), 1400, 10500) * np.exp(-t * 14.0) * 0.85
    shards = (np.sin(2 * math.pi * 3100 * t) + np.sin(2 * math.pi * 4650 * t)) * np.exp(-t * 18.0) * 0.45
    save_wav("sfx_ice_shatter", m2s((crack + shards).astype(np.float32), 0.005), 0.84)

    # 4. Pistol Shock Shot (punchy kinetic zap + mechanical pop!)
    n = int(0.32 * SR)
    t = np.arange(n, dtype=np.float32) / SR
    punch = np.sin(np.cumsum(2 * math.pi * (420.0 * np.exp(-t * 32.0) + 58.0) / SR)) * np.exp(-t * 16.0) * 0.88
    zap = np.sin(np.cumsum(2 * math.pi * (1650.0 * np.exp(-t * 18.0) + 220.0) / SR)) * np.exp(-t * 14.0) * 0.48
    crack = bma.bandpass_fft(rng.standard_normal(n).astype(np.float32), 900, 7400) * np.exp(-t * 28.0) * 0.68
    save_wav("sfx_pistol_shot", m2s((punch + zap + crack).astype(np.float32), 0.003), 0.88)

    # 5. Teleport Warp Flash (upward shimmering energy blink!)
    n = int(0.46 * SR)
    t = np.arange(n, dtype=np.float32) / SR
    f_up = 260.0 * (2.0 ** (t / 0.19))
    warp = (0.65 * np.sin(np.cumsum(2 * math.pi * f_up / SR)) + 0.35 * np.sin(np.cumsum(3 * math.pi * f_up / SR))) * np.sin(math.pi * t / 0.46) ** 0.8
    air = bma.bandpass_fft(rng.standard_normal(n).astype(np.float32), 900, 6200) * np.sin(math.pi * t / 0.46) * 0.35
    save_wav("sfx_teleport_warp", m2s((warp + air).astype(np.float32), 0.005), 0.84)

    # 6. Hole Fall Vortex (comic descending whistle + deep abyss whoosh!)
    n = int(0.62 * SR)
    t = np.arange(n, dtype=np.float32) / SR
    f_dn = 980.0 * np.exp(-t * 3.4) + 95.0
    fall = np.sin(np.cumsum(2 * math.pi * f_dn / SR)) * np.minimum(1.0, t / 0.03) * np.exp(-t * 2.2) * 0.72
    whoosh = bma.bandpass_fft(rng.standard_normal(n).astype(np.float32), 180, 1200) * np.exp(-t * 3.2) * 0.45
    save_wav("sfx_hole_fall", m2s((fall + whoosh).astype(np.float32), 0.005), 0.84)
    print("[V28 ASSETS] Built 6 crisp weapon & trap WAV SFX!")


if __name__ == "__main__":
    # 1. Copy Pyramide Maya
    maya_src = os.path.join(BRAIN_DIR, "pyramide_maya_backdrop_1798391639303.jpg")
    if os.path.isfile(maya_src):
        shutil.copyfile(maya_src, os.path.join(ARENAS_DIR, "bg_temple_maya.jpg"))
        print("[V28 ASSETS] Installed bg_temple_maya.jpg")

    # 2. Paint 4 weapon icons
    paint_weapon_icons()

    # 3. Build 6 new weapon SFX
    build_new_weapon_sfx()

    # 4. Build 12 Night vistas for the 12 new AI worlds
    for aid, cfg in NEW_AI_NIGHT_CONFIGS.items():
        bnv.build_night_vista(aid, cfg)

    # 5. Build 8 new pure environmental 3D biome ambiences + purify sky/ice/paris (ZERO particle chimes!)
    amb_jobs = [
        ("underwater",      "underwater",       401),
        ("lunar_space",     "lunar_space",      402),
        ("starship",        "starship",         403),
        ("crystal_cave",    "crystal_cave",     404),
        ("cozy_indoor",     "cozy_indoor",      405),
        ("coastal_lagoon",  "coastal_lagoon",   406),
        ("savanna_wind",    "savanna_wind",     407),
        ("festival_city",   "festival_city",    408),
        ("paris_eiffel",    "festival_city",    409),
        ("ciel_eternel",    "pure_sky_wind",    410),
        ("machu_picchu",    "pure_sky_wind",    411),
        ("royaume_glace",   "pure_arctic_wind", 412),
    ]
    with ProcessPoolExecutor(max_workers=6) as ex:
        futs = [ex.submit(build_pure_ambience, j) for j in amb_jobs]
        for fut in as_completed(futs):
            print("[V28 AMB]", fut.result())
    print("[V28 ASSETS] COMPLETE!")
