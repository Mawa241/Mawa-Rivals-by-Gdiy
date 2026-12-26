"""
MAWA RIVALS — AAA STUDIO MUSIC, WORLD AMBIENCE & FOLEY SFX GENERATOR (V27)
==========================================================================
Generates:
  1) 48 bespoke multi-instrument stereo .ogg music tracks (3 distinct moods per
     arena across ALL 16 arenas: 'calm', 'fun', 'action') with authentic regional
     scales, instruments, stereo hall reverb, seamless loop-tail wrap, and
     balanced studio mastering!
  2) 17 seamless stereo .ogg world ambience / atmosphere beds (1 tailored biome
     atmosphere per arena + 1 reactive nocturnal 'amb_night_world.ogg' layer)!
  3) 16 crisp AAA layered Foley & Action .wav SFX (surface footsteps, jump
     whoosh, stone tile press, smoke bomb hiss, spring boing, team tactical ping,
     material wall slams, crowd reactions, upgraded turret & gift foley)!
"""

import os
import math
import subprocess
import tempfile
import wave
from concurrent.futures import ProcessPoolExecutor, as_completed
import numpy as np

SR = 44100
ROOT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
AUDIO_DIR = os.path.join(ROOT_DIR, "assets", "audio")
MUSIC_DIR = os.path.join(AUDIO_DIR, "music")
AMBIENCE_DIR = os.path.join(AUDIO_DIR, "ambience")

FFMPEG_CANDIDATES = [
    os.path.join(
        os.environ.get("USERPROFILE", ""),
        "AppData", "Local", "Microsoft", "WinGet", "Packages",
        "Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe",
        "ffmpeg-9.0.2-full_build", "bin", "ffmpeg.exe",
    ),
    "ffmpeg",
]


def find_ffmpeg():
    for c in FFMPEG_CANDIDATES:
        if c == "ffmpeg" or os.path.isfile(c):
            return c
    return "ffmpeg"


FFMPEG_BIN = find_ffmpeg()


def midi_to_hz(m):
    return 440.0 * (2.0 ** ((m - 69.0) / 12.0))


def write_wav_stereo(path, stereo):
    stereo = np.clip(stereo, -0.99, 0.99)
    pcm = (stereo * 32767.0).astype(np.int16)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def encode_ogg_stereo(dst_ogg, stereo, quality="3"):
    os.makedirs(os.path.dirname(dst_ogg), exist_ok=True)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        tmp_wav = tf.name
    try:
        write_wav_stereo(tmp_wav, stereo)
        cmd = [
            FFMPEG_BIN, "-y", "-loglevel", "error",
            "-i", tmp_wav,
            "-c:a", "libvorbis", "-q:a", str(quality),
            "-ar", str(SR), "-ac", "2",
            dst_ogg,
        ]
        subprocess.run(cmd, check=True)
    finally:
        if os.path.exists(tmp_wav):
            os.remove(tmp_wav)


def one_pole_lp(sig, cutoff_hz):
    """Fast vectorized FFT lowpass filter for crisp warm analog tone."""
    n = len(sig)
    if n < 8:
        return sig
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    spec = np.fft.rfft(sig)
    H = 1.0 / np.sqrt(1.0 + (freqs / max(20.0, cutoff_hz)) ** 4)
    return np.fft.irfft(spec * H, n=n).astype(np.float32)


def bandpass_fft(sig, low_hz, high_hz):
    n = len(sig)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    spec = np.fft.rfft(sig)
    hp = 1.0 / np.sqrt(1.0 + (max(15.0, low_hz) / np.maximum(freqs, 1e-3)) ** 4)
    lp = 1.0 / np.sqrt(1.0 + (freqs / max(40.0, high_hz)) ** 4)
    return np.fft.irfft(spec * hp * lp, n=n).astype(np.float32)


def pink_noise(n, rng):
    w = rng.standard_normal(n).astype(np.float32)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    spec = np.fft.rfft(w)
    scale = 1.0 / np.maximum(freqs, 12.0) ** 0.55
    scale[0] = 0.0
    out = np.fft.irfft(spec * scale, n=n).astype(np.float32)
    m = np.max(np.abs(out)) + 1e-6
    return out / m


def add_stereo_note(buf, start_idx, sig, pan=0.0, gain=1.0):
    """Add mono note into looping stereo buffer with seamless wrap-around at loop end."""
    total = buf.shape[0]
    n = len(sig)
    if n == 0:
        return
    ang = (pan * 0.5 + 0.5) * (math.pi * 0.5)
    gL = math.cos(ang) * gain
    gR = math.sin(ang) * gain
    idx = start_idx % total
    end = idx + n
    if end <= total:
        buf[idx:end, 0] += sig * gL
        buf[idx:end, 1] += sig * gR
    else:
        first = total - idx
        buf[idx:total, 0] += sig[:first] * gL
        buf[idx:total, 1] += sig[:first] * gR
        rem = n - first
        if rem > total:
            rem = total
        buf[0:rem, 0] += sig[first:first + rem] * gL
        buf[0:rem, 1] += sig[first:first + rem] * gR


def apply_looping_reverb(stereo, wet=0.24, decay=0.45):
    """Seamless circular stereo hall reverb — tail wraps cleanly around loop boundary!"""
    n = stereo.shape[0]
    wet_L = np.zeros(n, dtype=np.float32)
    wet_R = np.zeros(n, dtype=np.float32)
    taps_L = [(int(0.031 * SR), 0.55), (int(0.067 * SR), 0.38), (int(0.119 * SR), 0.26), (int(0.193 * SR), 0.16)]
    taps_R = [(int(0.037 * SR), 0.52), (int(0.079 * SR), 0.36), (int(0.137 * SR), 0.24), (int(0.221 * SR), 0.15)]
    src_L = stereo[:, 0]
    src_R = stereo[:, 1]
    for d, g in taps_L:
        wet_L += np.roll(src_L, d) * (g * decay) + np.roll(src_R, d + 240) * (g * decay * 0.45)
    for d, g in taps_R:
        wet_R += np.roll(src_R, d) * (g * decay) + np.roll(src_L, d + 310) * (g * decay * 0.45)
    wet_L = one_pole_lp(wet_L, 3800.0)
    wet_R = one_pole_lp(wet_R, 3600.0)
    out = np.empty_like(stereo)
    out[:, 0] = stereo[:, 0] * (1.0 - wet * 0.25) + wet_L * wet
    out[:, 1] = stereo[:, 1] * (1.0 - wet * 0.25) + wet_R * wet
    return out


def master_track(stereo, target_rms=0.175):
    """Warm studio bus glue + consistent RMS normalization across all 48 tracks."""
    # Remove DC
    stereo = stereo - np.mean(stereo, axis=0, keepdims=True)
    # Gentle saturation glue
    peak = np.max(np.abs(stereo)) + 1e-6
    stereo = stereo / max(1.0, peak * 0.92)
    rms = float(np.sqrt(np.mean(stereo * stereo))) + 1e-6
    stereo = stereo * (target_rms / rms)
    # Soft limiter ceiling at -1 dBFS
    stereo = np.tanh(stereo * 1.12) / math.tanh(1.12) * 0.89
    return stereo.astype(np.float32)


# ==============================================================================
# STUDIO INSTRUMENT SYNTHESIZERS
# ==============================================================================

def synth_note(inst, freq, dur, vel=0.8, rng=None):
    n = max(64, int(dur * SR))
    t = np.arange(n, dtype=np.float32) / SR
    w = 2.0 * math.pi * freq

    if inst in ("harp", "guzheng", "koto", "charango", "mandolin", "guitar", "harpsichord"):
        decay_r = {
            "harp": 3.4, "guzheng": 3.0, "koto": 5.2, "charango": 6.4,
            "mandolin": 6.0, "guitar": 4.2, "harpsichord": 4.8,
        }[inst]
        env = np.minimum(1.0, t / 0.005) * np.exp(-t * decay_r)
        if inst == "harpsichord":
            y = (0.55 * np.sin(w * t) + 0.36 * np.sin(2 * w * t) + 0.24 * np.sin(3 * w * t) + 0.16 * np.sin(4 * w * t) + 0.10 * np.sin(6 * w * t))
        elif inst == "koto":
            pitch_bend = 1.0 + 0.018 * np.exp(-t * 28.0)
            ph = np.cumsum(w * pitch_bend / SR)
            y = (0.60 * np.sin(ph) + 0.32 * np.sin(2 * ph) + 0.20 * np.sin(3 * ph) * np.exp(-t * 6.0) + 0.12 * np.sin(5 * ph) * np.exp(-t * 11.0))
        elif inst == "guzheng":
            vib = 0.005 * np.sin(2 * math.pi * 5.2 * t) * np.minimum(1.0, t / 0.12)
            ph = np.cumsum(w * (1.0 + vib) / SR)
            y = (0.64 * np.sin(ph) + 0.28 * np.sin(2 * ph) + 0.18 * np.sin(3 * ph) * np.exp(-t * 4.5) + 0.09 * np.sin(4 * ph) * np.exp(-t * 8.0))
        else:
            y = (0.68 * np.sin(w * t) + 0.28 * np.sin(2 * w * t) * np.exp(-t * 2.5)
                 + 0.14 * np.sin(3 * w * t) * np.exp(-t * 5.0) + 0.07 * np.sin(4 * w * t) * np.exp(-t * 9.0))
        # Crisp finger/plectrum pluck transient
        if rng is not None:
            pluck = rng.standard_normal(n).astype(np.float32) * np.exp(-t * 140.0) * 0.16
            y = y + pluck
        return (y * env * vel).astype(np.float32)

    if inst in ("sitar", "oud"):
        # Sympathetic jawari buzz shimmer for Sitar; warm woody pluck for Oud
        bend = 1.0 - (0.014 if inst == "sitar" else 0.006) * np.exp(-t * 18.0)
        vib = 0.007 * np.sin(2 * math.pi * 5.8 * t) * np.minimum(1.0, t / 0.15)
        ph = np.cumsum(w * bend * (1.0 + vib) / SR)
        env = np.minimum(1.0, t / 0.008) * np.exp(-t * (2.6 if inst == "sitar" else 3.8))
        if inst == "sitar":
            y = (0.48 * np.sin(ph) + 0.30 * np.sin(2 * ph) + 0.24 * np.sin(3 * ph)
                 + 0.18 * np.sin(5 * ph) * np.exp(-t * 3.0) + 0.14 * np.sin(7 * ph) * np.exp(-t * 4.5))
        else:
            y = 0.65 * np.sin(ph) + 0.26 * np.sin(2 * ph) + 0.15 * np.sin(3 * ph) * np.exp(-t * 5.5)
        return (y * env * vel).astype(np.float32)

    if inst in ("marimba", "celesta", "rhodes", "handpan"):
        env = np.minimum(1.0, t / 0.004) * np.exp(-t * (6.2 if inst == "marimba" else (2.4 if inst == "celesta" else 3.1)))
        if inst == "marimba":
            y = 0.78 * np.sin(w * t) + 0.22 * np.sin(4.0 * w * t) * np.exp(-t * 18.0)
        elif inst == "celesta":
            y = 0.68 * np.sin(w * t) + 0.28 * np.sin(2.0 * w * t) * np.exp(-t * 3.5) + 0.18 * np.sin(5.4 * w * t) * np.exp(-t * 12.0)
        elif inst == "handpan":
            y = 0.65 * np.sin(w * t) + 0.26 * np.sin(2.0 * w * t) * np.exp(-t * 4.0) + 0.14 * np.sin(3.0 * w * t) * np.exp(-t * 6.0)
        else:  # rhodes
            trem = 1.0 + 0.10 * np.sin(2 * math.pi * 4.2 * t)
            y = (0.72 * np.sin(w * t) + 0.22 * np.sin(2 * w * t) * np.exp(-t * 5.0) + 0.14 * np.sin(7 * w * t) * np.exp(-t * 28.0)) * trem
        return (y * env * vel).astype(np.float32)

    if inst in ("pan_flute", "shakuhachi", "bansuri", "erhu"):
        att = 0.055 if inst != "shakuhachi" else 0.085
        rel = max(0.06, dur * 0.24)
        env = np.minimum(1.0, t / att) * np.minimum(1.0, np.maximum(0.0, (dur - t) / rel))
        vib_rate = 5.4 if inst == "erhu" else 4.8
        vib_amt = 0.011 if inst == "erhu" else 0.006
        vib = vib_amt * np.sin(2 * math.pi * vib_rate * t) * np.minimum(1.0, t / 0.18)
        ph = np.cumsum(w * (1.0 + vib) / SR)
        if inst == "erhu":
            y = 0.56 * np.sin(ph) + 0.30 * np.sin(2 * ph) + 0.18 * np.sin(3 * ph) + 0.10 * np.sin(4 * ph)
        else:
            y = 0.76 * np.sin(ph) + 0.16 * np.sin(2 * ph) + 0.07 * np.sin(3 * ph)
            if rng is not None:
                breath = bandpass_fft(rng.standard_normal(n).astype(np.float32), freq * 0.9, min(8000.0, freq * 3.8))
                y = y + breath * (0.14 if inst == "shakuhachi" else 0.08)
        return (y * env * vel).astype(np.float32)

    if inst in ("accordion", "brass_horn", "analog_lead"):
        att = 0.025 if inst != "brass_horn" else 0.048
        rel = max(0.05, dur * 0.20)
        env = np.minimum(1.0, t / att) * np.minimum(1.0, np.maximum(0.0, (dur - t) / rel))
        if inst == "accordion":
            # Classic Parisian musette 3-voice detuned reed!
            y = (0.42 * np.sin(w * t) + 0.28 * np.sin(w * 1.0032 * t) + 0.28 * np.sin(w * 0.9968 * t)
                 + 0.20 * np.sin(2 * w * t) + 0.14 * np.sin(3 * w * t) + 0.08 * np.sin(4 * w * t))
        elif inst == "brass_horn":
            swell = 0.45 + 0.55 * np.minimum(1.0, t / 0.11)
            y = (0.52 * np.sin(w * t) + 0.34 * swell * np.sin(2 * w * t)
                 + 0.22 * swell * np.sin(3 * w * t) + 0.12 * swell * np.sin(4 * w * t))
        else:  # analog_lead
            vib = 0.005 * np.sin(2 * math.pi * 5.5 * t) * np.minimum(1.0, t / 0.14)
            ph1 = np.cumsum(w * (1.003 + vib) / SR)
            ph2 = np.cumsum(w * (0.997 + vib) / SR)
            saw1 = 2.0 * ((ph1 / (2 * math.pi)) % 1.0) - 1.0
            saw2 = 2.0 * ((ph2 / (2 * math.pi)) % 1.0) - 1.0
            y = one_pole_lp(0.5 * (saw1 + saw2), min(5200.0, freq * 5.2))
        return (y * env * vel).astype(np.float32)

    if inst in ("choir_pad", "warm_strings"):
        att = min(0.32, dur * 0.30)
        rel = min(0.38, dur * 0.32)
        env = np.minimum(1.0, t / att) * np.minimum(1.0, np.maximum(0.0, (dur - t) / rel))
        y = (0.44 * np.sin(w * t) + 0.26 * np.sin(w * 1.004 * t) + 0.26 * np.sin(w * 0.996 * t)
             + 0.18 * np.sin(2 * w * t) + (0.09 if inst == "warm_strings" else 0.05) * np.sin(3 * w * t))
        return (y * env * vel * 0.72).astype(np.float32)

    if inst in ("funk_bass", "moog_bass", "tuba_bass", "upright_bass"):
        dec = 4.6 if inst in ("funk_bass", "upright_bass") else 2.8
        env = np.minimum(1.0, t / 0.006) * np.exp(-t * dec) * np.minimum(1.0, np.maximum(0.0, (dur - t) / 0.04))
        if inst == "moog_bass":
            saw = 2.0 * ((freq * t) % 1.0) - 1.0
            y = one_pole_lp(0.65 * np.sin(w * t) + 0.45 * saw, 620.0)
        elif inst == "funk_bass":
            y = 0.70 * np.sin(w * t) + 0.32 * np.sin(2 * w * t) * np.exp(-t * 7.0) + 0.16 * np.sin(3 * w * t) * np.exp(-t * 14.0)
        elif inst == "tuba_bass":
            y = 0.68 * np.sin(w * t) + 0.34 * np.sin(2 * w * t) + 0.16 * np.sin(3 * w * t)
        else:  # upright_bass
            y = 0.80 * np.sin(w * t) + 0.22 * np.sin(2 * w * t) * np.exp(-t * 8.0)
        return (y * env * vel).astype(np.float32)

    # Default warm tone
    env = np.minimum(1.0, t / 0.01) * np.exp(-t * 4.0)
    return (np.sin(w * t) * env * vel).astype(np.float32)


def synth_drum(kind, vel=0.8, rng=None):
    if rng is None:
        rng = np.random.default_rng(1)
    if kind == "kick":
        n = int(0.24 * SR)
        t = np.arange(n, dtype=np.float32) / SR
        f = 48.0 + 115.0 * np.exp(-t * 36.0)
        ph = np.cumsum(2.0 * math.pi * f / SR)
        y = np.sin(ph) * np.exp(-t * 12.0) + 0.18 * rng.standard_normal(n).astype(np.float32) * np.exp(-t * 140.0)
        return (y * vel).astype(np.float32)
    if kind == "taiko":
        n = int(0.45 * SR)
        t = np.arange(n, dtype=np.float32) / SR
        f = 58.0 + 70.0 * np.exp(-t * 22.0)
        ph = np.cumsum(2.0 * math.pi * f / SR)
        y = (0.85 * np.sin(ph) + 0.24 * np.sin(1.58 * ph) * np.exp(-t * 14.0)) * np.exp(-t * 6.8)
        y += bandpass_fft(rng.standard_normal(n).astype(np.float32), 200, 1400) * np.exp(-t * 45.0) * 0.28
        return (y * vel).astype(np.float32)
    if kind == "snare":
        n = int(0.18 * SR)
        t = np.arange(n, dtype=np.float32) / SR
        body = np.sin(2 * math.pi * 185.0 * t) * np.exp(-t * 28.0) * 0.45
        noise = bandpass_fft(rng.standard_normal(n).astype(np.float32), 1100, 7200) * np.exp(-t * 19.0) * 0.72
        return ((body + noise) * vel).astype(np.float32)
    if kind in ("djembe", "darbuka", "tabla", "bombo"):
        n = int(0.22 * SR)
        t = np.arange(n, dtype=np.float32) / SR
        f0 = {"djembe": 145.0, "darbuka": 225.0, "tabla": 280.0, "bombo": 82.0}[kind]
        f = f0 + 65.0 * np.exp(-t * 42.0)
        ph = np.cumsum(2.0 * math.pi * f / SR)
        y = (0.78 * np.sin(ph) + 0.25 * np.sin(2.1 * ph) * np.exp(-t * 22.0)) * np.exp(-t * 15.0)
        slap = bandpass_fft(rng.standard_normal(n).astype(np.float32), 800, 4200) * np.exp(-t * 75.0) * 0.22
        return ((y + slap) * vel).astype(np.float32)
    if kind == "hihat":
        n = int(0.075 * SR)
        t = np.arange(n, dtype=np.float32) / SR
        noise = bandpass_fft(rng.standard_normal(n).astype(np.float32), 5200, 12500) * np.exp(-t * 58.0)
        return (noise * vel * 0.42).astype(np.float32)
    if kind == "shaker":
        n = int(0.085 * SR)
        t = np.arange(n, dtype=np.float32) / SR
        noise = bandpass_fft(rng.standard_normal(n).astype(np.float32), 3800, 10500) * np.minimum(1.0, t / 0.012) * np.exp(-t * 36.0)
        return (noise * vel * 0.34).astype(np.float32)
    if kind == "clock_tick":
        n = int(0.045 * SR)
        t = np.arange(n, dtype=np.float32) / SR
        y = (np.sin(2 * math.pi * 2400 * t) + 0.6 * np.sin(2 * math.pi * 4150 * t)) * np.exp(-t * 120.0)
        return (y * vel * 0.32).astype(np.float32)
    return np.zeros(64, dtype=np.float32)


# ==============================================================================
# 16 ARENAS × 3 DISTINCT MOODS ('calm', 'fun', 'action') = 48 BESPOKE TRACKS
# ==============================================================================

SCALES = {
    "major":      [0, 2, 4, 5, 7, 9, 11],
    "lydian":     [0, 2, 4, 6, 7, 9, 11],
    "mixolydian": [0, 2, 4, 5, 7, 9, 10],
    "dorian":     [0, 2, 3, 5, 7, 9, 10],
    "minor":      [0, 2, 3, 5, 7, 8, 10],
    "phrygian":   [0, 1, 3, 5, 7, 8, 10],
    "hijaz":      [0, 1, 4, 5, 7, 8, 10],
    "pent_maj":   [0, 2, 4, 7, 9],
    "hirajoshi":  [0, 2, 3, 7, 8],
    "yo_jap":     [0, 2, 5, 7, 9],
    "raga_bhup":  [0, 2, 4, 7, 9],
}


def scale_midi(root, scale_name, degree, oct_shift=0):
    sc = SCALES[scale_name]
    ln = len(sc)
    oct_add = degree // ln
    idx = degree % ln
    return root + sc[idx] + 12 * (oct_add + oct_shift)


ARENA_MUSIC_SPECS = {
    "ciel_eternel": {
        "root": 62, "scales": ("lydian", "major", "dorian"),
        "lead": ("harp", "pan_flute", "brass_horn"),
        "arp": "harp", "pad": "choir_pad", "bass": "upright_bass",
        "perc": ("shaker", "djembe", "taiko"),
        "bpms": (92, 120, 136), "seed": 1101,
    },
    "mont_volcanique": {
        "root": 57, "scales": ("phrygian", "dorian", "phrygian"),
        "lead": ("oud", "marimba", "brass_horn"),
        "arp": "marimba", "pad": "warm_strings", "bass": "moog_bass",
        "perc": ("taiko", "djembe", "taiko"),
        "bpms": (90, 122, 142), "seed": 1202,
    },
    "neo_metropolis": {
        "root": 60, "scales": ("dorian", "mixolydian", "minor"),
        "lead": ("rhodes", "analog_lead", "analog_lead"),
        "arp": "rhodes", "pad": "choir_pad", "bass": "funk_bass",
        "perc": ("hihat", "snare", "kick"),
        "bpms": (96, 124, 138), "seed": 1303,
    },
    "royaume_glace": {
        "root": 64, "scales": ("major", "lydian", "minor"),
        "lead": ("celesta", "celesta", "brass_horn"),
        "arp": "harp", "pad": "warm_strings", "bass": "upright_bass",
        "perc": ("shaker", "shaker", "taiko"),
        "bpms": (88, 118, 134), "seed": 1404,
    },
    "jungle_royale": {
        "root": 60, "scales": ("mixolydian", "pent_maj", "dorian"),
        "lead": ("handpan", "marimba", "pan_flute"),
        "arp": "marimba", "pad": "warm_strings", "bass": "funk_bass",
        "perc": ("djembe", "djembe", "taiko"),
        "bpms": (96, 124, 138), "seed": 1505,
    },
    "arene_galactique": {
        "root": 59, "scales": ("lydian", "mixolydian", "minor"),
        "lead": ("celesta", "analog_lead", "analog_lead"),
        "arp": "analog_lead", "pad": "choir_pad", "bass": "moog_bass",
        "perc": ("hihat", "snare", "kick"),
        "bpms": (94, 126, 140), "seed": 1606,
    },
    "sanctuaire_sakura": {
        "root": 62, "scales": ("hirajoshi", "yo_jap", "hirajoshi"),
        "lead": ("shakuhachi", "koto", "koto"),
        "arp": "koto", "pad": "choir_pad", "bass": "upright_bass",
        "perc": ("shaker", "taiko", "taiko"),
        "bpms": (84, 116, 136), "seed": 1707,
    },
    "machu_picchu": {
        "root": 64, "scales": ("pent_maj", "major", "dorian"),
        "lead": ("pan_flute", "pan_flute", "brass_horn"),
        "arp": "charango", "pad": "warm_strings", "bass": "upright_bass",
        "perc": ("bombo", "bombo", "taiko"),
        "bpms": (90, 120, 134), "seed": 1808,
    },
    "pyramides_gizeh": {
        "root": 62, "scales": ("hijaz", "hijaz", "phrygian"),
        "lead": ("oud", "oud", "brass_horn"),
        "arp": "oud", "pad": "warm_strings", "bass": "upright_bass",
        "perc": ("darbuka", "darbuka", "taiko"),
        "bpms": (88, 118, 136), "seed": 1909,
    },
    "grande_muraille": {
        "root": 60, "scales": ("pent_maj", "pent_maj", "yo_jap"),
        "lead": ("erhu", "guzheng", "brass_horn"),
        "arp": "guzheng", "pad": "warm_strings", "bass": "upright_bass",
        "perc": ("shaker", "taiko", "taiko"),
        "bpms": (86, 118, 138), "seed": 2010,
    },
    "taj_mahal": {
        "root": 62, "scales": ("raga_bhup", "major", "hijaz"),
        "lead": ("bansuri", "sitar", "sitar"),
        "arp": "sitar", "pad": "choir_pad", "bass": "upright_bass",
        "perc": ("tabla", "tabla", "taiko"),
        "bpms": (88, 122, 138), "seed": 2111,
    },
    "paris_eiffel": {
        "root": 60, "scales": ("major", "major", "minor"),
        "lead": ("accordion", "accordion", "accordion"),
        "arp": "guitar", "pad": "warm_strings", "bass": "upright_bass",
        "perc": ("shaker", "snare", "kick"),
        "bpms": (94, 124, 136), "seed": 2212,
    },
    "colisee_rome": {
        "root": 62, "scales": ("dorian", "major", "minor"),
        "lead": ("mandolin", "mandolin", "brass_horn"),
        "arp": "mandolin", "pad": "warm_strings", "bass": "tuba_bass",
        "perc": ("bombo", "snare", "taiko"),
        "bpms": (92, 122, 140), "seed": 2313,
    },
    "canyon_petra": {
        "root": 60, "scales": ("dorian", "hijaz", "phrygian"),
        "lead": ("handpan", "oud", "brass_horn"),
        "arp": "handpan", "pad": "warm_strings", "bass": "upright_bass",
        "perc": ("darbuka", "darbuka", "taiko"),
        "bpms": (88, 118, 136), "seed": 2414,
    },
    "cite_steampunk": {
        "root": 59, "scales": ("dorian", "mixolydian", "minor"),
        "lead": ("harpsichord", "accordion", "brass_horn"),
        "arp": "harpsichord", "pad": "warm_strings", "bass": "tuba_bass",
        "perc": ("clock_tick", "snare", "kick"),
        "bpms": (96, 126, 140), "seed": 2515,
    },
    "observatoire_celeste": {
        "root": 65, "scales": ("lydian", "major", "dorian"),
        "lead": ("celesta", "rhodes", "analog_lead"),
        "arp": "celesta", "pad": "choir_pad", "bass": "moog_bass",
        "perc": ("shaker", "hihat", "taiko"),
        "bpms": (84, 116, 134), "seed": 2616,
    },
}


def compose_arena_track(args):
    arena_id, mood_idx = args
    mood_name = ("calm", "fun", "action")[mood_idx]
    spec = ARENA_MUSIC_SPECS[arena_id]
    rng = np.random.default_rng(spec["seed"] * 17 + mood_idx * 97 + 13)

    bpm = spec["bpms"][mood_idx]
    scale_name = spec["scales"][mood_idx]
    root = spec["root"] + (0 if mood_idx != 1 else 2)  # Fresh key lift on Fun tracks!
    lead_inst = spec["lead"][mood_idx]
    arp_inst = spec["arp"]
    pad_inst = spec["pad"]
    bass_inst = spec["bass"]
    perc_inst = spec["perc"][mood_idx]

    beat_sec = 60.0 / float(bpm)
    step_sec = beat_sec * 0.25  # 16th-note resolution
    bars = 8 if mood_idx == 0 else 12  # ~20–24s seamless rich A-B form!
    steps_per_bar = 16
    total_steps = bars * steps_per_bar
    total_samples = int(round(total_steps * step_sec * SR))
    buf = np.zeros((total_samples, 2), dtype=np.float32)

    # Distinct harmonic chord progressions per mood!
    if mood_idx == 0:  # Calm / Emotional
        prog_a = [0, 3, 5, 4]
        prog_b = [2, 5, 3, 4]
    elif mood_idx == 1:  # Fun / Joyful / Groovy
        prog_a = [0, 4, 5, 3]
        prog_b = [3, 4, 2, 5]
    else:  # Action / Epic / Heroic
        prog_a = [0, 0, 5, 6]
        prog_b = [3, 4, 5, 6]

    # Craft memorable catchy 2-bar motif A and contrasting 2-bar motif B
    def make_motif(density, leap_max):
        motif = []
        deg = int(rng.choice([0, 2, 4]))
        for s in range(32):
            if s % 2 == 0 and rng.random() < density:
                step_d = int(rng.integers(-leap_max, leap_max + 1))
                deg = max(-1, min(9, deg + step_d))
                dur_steps = int(rng.choice([2, 2, 3, 4])) if mood_idx != 2 else int(rng.choice([1, 2, 2, 3]))
                motif.append((s, deg, dur_steps))
            elif mood_idx == 1 and s % 4 == 3 and rng.random() < 0.35:
                # Joyful syncopated anticipation!
                deg = max(0, min(8, deg + int(rng.choice([-1, 1, 2]))))
                motif.append((s, deg, 2))
        return motif

    motif_a = make_motif(0.46 if mood_idx == 0 else (0.62 if mood_idx == 1 else 0.72), 2 if mood_idx == 0 else 3)
    motif_b = make_motif(0.50 if mood_idx == 0 else (0.68 if mood_idx == 1 else 0.78), 3)

    # Pre-synthesize reusable drum hits
    kick_hit = synth_drum("kick", 0.90, rng)
    taiko_hit = synth_drum("taiko", 0.92, rng)
    snare_hit = synth_drum("snare", 0.68, rng)
    hh_hit = synth_drum("hihat", 0.48, rng)
    shaker_hit = synth_drum("shaker", 0.42, rng)
    eth_hit = synth_drum(perc_inst, 0.72, rng)
    tick_hit = synth_drum("clock_tick", 0.46, rng)

    for bar in range(bars):
        is_b = (bar >= bars // 2)
        prog = prog_b if is_b else prog_a
        chord_deg = prog[bar % len(prog)]
        bar_step = bar * steps_per_bar
        bar_idx = int(round(bar_step * step_sec * SR))

        # 1. Warm Stereo Pad / Strings Chord (root + 3rd + 5th + 7th shimmer)
        pad_gain = 0.24 if mood_idx == 0 else (0.16 if mood_idx == 1 else 0.18)
        for ci, off in enumerate((0, 2, 4, 6 if mood_idx == 0 else 4)):
            m_note = scale_midi(root, scale_name, chord_deg + off, -1 if ci == 0 else 0)
            sig = synth_note(pad_inst, midi_to_hz(m_note), beat_sec * 3.9, vel=pad_gain, rng=rng)
            add_stereo_note(buf, bar_idx, sig, pan=-0.55 + ci * 0.36, gain=1.0)

        # 2. Rhythmic Arpeggio / Regional Accompaniment (panned lightly stereo)
        arp_pattern = (
            [0, 2, 4, 2, 0, 4, 5, 4] if mood_idx == 0
            else ([0, 4, 2, 4, 5, 4, 2, 4] if mood_idx == 1 else [0, 0, 4, 2, 0, 4, 5, 4])
        )
        arp_step_div = 2 if mood_idx != 2 else 2
        for ai in range(8):
            st_i = bar_step + ai * arp_step_div
            if mood_idx == 0 and ai % 2 == 1 and rng.random() < 0.25:
                continue
            deg = chord_deg + arp_pattern[ai % len(arp_pattern)]
            m_n = scale_midi(root, scale_name, deg, 0)
            dur_a = step_sec * (3.2 if mood_idx == 0 else 1.8)
            vel_a = 0.24 if mood_idx == 0 else 0.28
            sig = synth_note(arp_inst, midi_to_hz(m_n), dur_a, vel=vel_a, rng=rng)
            add_stereo_note(buf, int(round(st_i * step_sec * SR)), sig, pan=0.38 if ai % 2 == 0 else -0.32, gain=1.0)

        # 3. Bassline (smooth root pedal in Calm, bouncy syncopated groove in Fun, driving octaves in Action!)
        if mood_idx == 0:
            bass_steps = [(0, 0, 8), (8, 4 if bar % 2 == 1 else 0, 8)]
        elif mood_idx == 1:
            bass_steps = [(0, 0, 3), (3, 0, 2), (6, 2, 2), (8, 4, 3), (11, 2, 2), (14, 0, 2)]
        else:
            bass_steps = [(0, 0, 2), (2, 0, 2), (4, 4, 2), (6, 0, 2), (8, 0, 2), (10, 2, 2), (12, 4, 2), (14, 5, 2)]
        for bs, boff, bdur in bass_steps:
            m_b = scale_midi(root, scale_name, chord_deg + boff, -2)
            sig = synth_note(bass_inst, midi_to_hz(m_b), step_sec * bdur * 0.95, vel=0.52 if mood_idx > 0 else 0.36, rng=rng)
            add_stereo_note(buf, int(round((bar_step + bs) * step_sec * SR)), sig, pan=0.0, gain=1.0)

        # 4. Expressive Lead Melody (repeats motif with organic 2-bar phrasing & harmonies in section B!)
        if bar % 2 == 0:
            motif = motif_b if is_b else motif_a
            for ms, mdeg, mdur in motif:
                st_idx = int(round((bar_step + ms) * step_sec * SR))
                m_l = scale_midi(root, scale_name, chord_deg + mdeg, 1 if lead_inst in ("celesta", "pan_flute", "shakuhachi", "bansuri") else 0)
                sig = synth_note(lead_inst, midi_to_hz(m_l), step_sec * mdur * 1.12, vel=0.46 if mood_idx == 0 else 0.52, rng=rng)
                add_stereo_note(buf, st_idx, sig, pan=-0.16 if not is_b else 0.14, gain=1.0)
                # Harmonize section B in 3rds or octaves for emotional lift!
                if is_b and ms % 4 == 0:
                    m_h = scale_midi(root, scale_name, chord_deg + mdeg + 2, 0)
                    sigh = synth_note(arp_inst, midi_to_hz(m_h), step_sec * mdur * 1.05, vel=0.22, rng=rng)
                    add_stereo_note(buf, st_idx, sigh, pan=0.26, gain=1.0)

        # 5. Percussion & Rhythm Groove (distinct per mood & biome!)
        for s in range(16):
            si = int(round((bar_step + s) * step_sec * SR))
            if mood_idx == 0:
                # Calm: soft pulsing shaker / clock / gentle ethnic pulse
                if s in (0, 8):
                    add_stereo_note(buf, si, eth_hit, pan=-0.12, gain=0.32)
                if s in (4, 12):
                    add_stereo_note(buf, si, shaker_hit, pan=0.28, gain=0.35)
                if perc_inst == "clock_tick" and s % 4 == 0:
                    add_stereo_note(buf, si, tick_hit, pan=0.32, gain=0.36)
            elif mood_idx == 1:
                # Fun & Joyful: lively bouncy groove!
                if s in (0, 6, 10):
                    add_stereo_note(buf, si, kick_hit, pan=0.0, gain=0.68)
                if s in (4, 12):
                    add_stereo_note(buf, si, snare_hit if perc_inst in ("snare", "kick", "hihat") else eth_hit, pan=0.08, gain=0.62)
                if s % 2 == 0:
                    add_stereo_note(buf, si, hh_hit if s % 4 == 2 else shaker_hit, pan=-0.24 if s % 4 == 0 else 0.24, gain=0.46)
                if s in (3, 11, 14):
                    add_stereo_note(buf, si, eth_hit, pan=-0.28, gain=0.42)
            else:
                # Action & Epic: driving heroic percussion!
                if s in (0, 3, 6, 8, 10, 14):
                    add_stereo_note(buf, si, taiko_hit if s in (0, 8) else kick_hit, pan=0.0, gain=0.76)
                if s in (4, 12):
                    add_stereo_note(buf, si, snare_hit, pan=0.05, gain=0.72)
                if s in (2, 7, 11, 15):
                    add_stereo_note(buf, si, eth_hit, pan=0.30 if s < 8 else -0.30, gain=0.52)
                if s % 2 == 1:
                    add_stereo_note(buf, si, hh_hit, pan=0.22, gain=0.48)

    buf = apply_looping_reverb(buf, wet=0.30 if mood_idx == 0 else 0.22, decay=0.52 if mood_idx == 0 else 0.42)
    buf = master_track(buf, target_rms=0.165 if mood_idx == 0 else (0.180 if mood_idx == 1 else 0.190))

    out_path = os.path.join(MUSIC_DIR, f"bgm_{arena_id}_{mood_name}.ogg")
    encode_ogg_stereo(out_path, buf, quality="3")
    return f"{arena_id}_{mood_name} ({os.path.getsize(out_path) // 1024} KB)"


# ==============================================================================
# 17 SEAMLESS STEREO WORLD ATMOSPHERE / AMBIENCE BEDS
# ==============================================================================

AMBIENCE_SPECS = {
    "ciel_eternel":       {"kind": "sky_wind",     "seed": 301},
    "mont_volcanique":    {"kind": "volcano",      "seed": 302},
    "neo_metropolis":     {"kind": "cyber_city",   "seed": 303},
    "royaume_glace":      {"kind": "arctic_wind",  "seed": 304},
    "jungle_royale":      {"kind": "jungle",       "seed": 305},
    "arene_galactique":   {"kind": "cosmic",       "seed": 306},
    "sanctuaire_sakura":  {"kind": "sakura_zen",   "seed": 307},
    "machu_picchu":       {"kind": "sky_wind",     "seed": 308},
    "pyramides_gizeh":    {"kind": "desert_wind",  "seed": 309},
    "grande_muraille":    {"kind": "mountain_breeze", "seed": 310},
    "taj_mahal":          {"kind": "water_garden", "seed": 311},
    "paris_eiffel":       {"kind": "river_city",   "seed": 312},
    "colisee_rome":       {"kind": "arena_torch",  "seed": 313},
    "canyon_petra":       {"kind": "canyon_water", "seed": 314},
    "cite_steampunk":     {"kind": "steampunk",    "seed": 315},
    "observatoire_celeste": {"kind": "cosmic",     "seed": 316},
    "night_world":        {"kind": "night_crickets", "seed": 317},
}


def build_ambience_bed(args):
    amb_id, spec = args
    rng = np.random.default_rng(spec["seed"])
    dur = 12.0
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float32) / SR
    buf = np.zeros((n, 2), dtype=np.float32)
    kind = spec["kind"]

    # Periodic LFO helper so the loop boundary at t=0 / t=12s is 100% seamless!
    def lfo(cycles, ph=0.0):
        return 0.5 + 0.5 * np.sin(2.0 * math.pi * cycles * (t / dur) + ph)

    pL = pink_noise(n, rng)
    pR = pink_noise(n, rng)

    if kind in ("sky_wind", "mountain_breeze", "desert_wind"):
        lo, hi = (160, 780) if kind == "sky_wind" else ((180, 920) if kind == "mountain_breeze" else (240, 1250))
        wL = bandpass_fft(pL, lo, hi) * (0.45 + 0.55 * lfo(2, 0.0))
        wR = bandpass_fft(pR, lo * 1.08, hi * 1.05) * (0.45 + 0.55 * lfo(2, 1.4))
        buf[:, 0] += wL * 0.45
        buf[:, 1] += wR * 0.45
        # Soft airy whistle gust
        whistle = bandpass_fft(pL, 620, 1450) * (lfo(1, 0.6) ** 2.2) * 0.16
        buf[:, 0] += whistle
        buf[:, 1] += np.roll(whistle, int(0.18 * SR))
        if kind == "sky_wind":
            # Distant crystalline wind chimes
            for _ in range(7):
                pos = int(rng.integers(0, n))
                f = float(rng.choice([880.0, 1046.5, 1318.5, 1568.0, 1760.0]))
                ch = synth_note("celesta", f, 1.8, vel=0.14, rng=rng)
                add_stereo_note(buf, pos, ch, pan=float(rng.uniform(-0.7, 0.7)), gain=1.0)

    elif kind == "volcano":
        # Deep seismic magma rumble + fiery crackles
        rumbleL = bandpass_fft(pL, 28, 125) * (0.65 + 0.35 * lfo(2, 0.0))
        rumbleR = bandpass_fft(pR, 30, 135) * (0.65 + 0.35 * lfo(3, 1.1))
        hiss = bandpass_fft(pL, 500, 2600) * (0.25 + 0.35 * lfo(4, 0.5)) * 0.16
        buf[:, 0] += rumbleL * 0.62 + hiss
        buf[:, 1] += rumbleR * 0.62 + np.roll(hiss, 2100)
        for _ in range(42):
            pos = int(rng.integers(0, n))
            cn = int(0.03 * SR)
            ct = np.arange(cn, dtype=np.float32) / SR
            pop = bandpass_fft(rng.standard_normal(cn).astype(np.float32), 1400, 6500) * np.exp(-ct * 110.0)
            add_stereo_note(buf, pos, pop, pan=float(rng.uniform(-0.85, 0.85)), gain=float(rng.uniform(0.15, 0.38)))

    elif kind == "arctic_wind":
        wL = bandpass_fft(pL, 260, 1850) * (0.35 + 0.65 * lfo(2, 0.3))
        wR = bandpass_fft(pR, 300, 2100) * (0.35 + 0.65 * lfo(3, 2.0))
        buf[:, 0] += wL * 0.44
        buf[:, 1] += wR * 0.44
        for _ in range(9):
            pos = int(rng.integers(0, n))
            f = float(rng.choice([1760.0, 2093.0, 2349.3, 2637.0]))
            ch = synth_note("celesta", f, 1.5, vel=0.11, rng=rng)
            add_stereo_note(buf, pos, ch, pan=float(rng.uniform(-0.8, 0.8)), gain=1.0)

    elif kind == "jungle":
        # Lush canopy breeze + waterfall bed + distant tropical bird chirps!
        breezeL = bandpass_fft(pL, 220, 1400) * 0.28
        breezeR = bandpass_fft(pR, 240, 1500) * 0.28
        cicada = bandpass_fft(pL, 3800, 6200) * (0.35 + 0.65 * lfo(6, 0.0)) * 0.10
        buf[:, 0] += breezeL + cicada
        buf[:, 1] += breezeR + np.roll(cicada, 1800)
        for _ in range(11):
            pos = int(rng.integers(0, n))
            bn = int(0.18 * SR)
            bt = np.arange(bn, dtype=np.float32) / SR
            f0 = float(rng.uniform(1650.0, 2900.0))
            f1 = f0 * float(rng.uniform(1.18, 1.48))
            f_sw = f0 + (f1 - f0) * np.sin(math.pi * bt / 0.18)
            bird = np.sin(np.cumsum(2.0 * math.pi * f_sw / SR)) * np.sin(math.pi * bt / 0.18) ** 1.5
            add_stereo_note(buf, pos, bird.astype(np.float32), pan=float(rng.uniform(-0.85, 0.85)), gain=0.14)

    elif kind == "cyber_city":
        # Neon skyline hum + soft rain hiss + distant hover-vehicle Doppler sweeps!
        hum = (0.30 * np.sin(2 * math.pi * 65.4 * t) + 0.18 * np.sin(2 * math.pi * 130.8 * t)) * 0.24
        rainL = bandpass_fft(pL, 1200, 5800) * 0.18
        rainR = bandpass_fft(pR, 1300, 6100) * 0.18
        buf[:, 0] += hum + rainL
        buf[:, 1] += hum + rainR
        for _ in range(4):
            pos = int(rng.integers(0, n))
            sn = int(1.4 * SR)
            st = np.arange(sn, dtype=np.float32) / SR
            f_sw = 240.0 * np.exp(-st * 0.65) + 95.0
            whoosh = (np.sin(np.cumsum(2.0 * math.pi * f_sw / SR)) * 0.35 + bandpass_fft(rng.standard_normal(sn).astype(np.float32), 250, 950) * 0.45)
            whoosh *= np.sin(math.pi * st / 1.4) ** 2
            add_stereo_note(buf, pos, whoosh.astype(np.float32), pan=float(rng.uniform(-0.7, 0.7)), gain=0.18)

    elif kind in ("sakura_zen", "water_garden", "canyon_water"):
        # Gentle temple stream / koi waterfall + delicate bamboo wind chimes!
        waterL = bandpass_fft(pL, 380, 3200) * (0.62 + 0.38 * lfo(3, 0.2)) * 0.28
        waterR = bandpass_fft(pR, 420, 3400) * (0.62 + 0.38 * lfo(4, 1.7)) * 0.28
        breeze = bandpass_fft(pL, 140, 620) * (0.4 + 0.6 * lfo(2, 0.9)) * 0.26
        buf[:, 0] += waterL + breeze
        buf[:, 1] += waterR + np.roll(breeze, 3200)
        if kind == "sakura_zen":
            for _ in range(6):
                pos = int(rng.integers(0, n))
                f = float(rng.choice([587.33, 659.25, 880.0, 1174.66]))
                ch = synth_note("handpan", f, 2.0, vel=0.14, rng=rng)
                add_stereo_note(buf, pos, ch, pan=float(rng.uniform(-0.75, 0.75)), gain=1.0)

    elif kind in ("arena_torch", "river_city"):
        breezeL = bandpass_fft(pL, 150, 880) * (0.5 + 0.5 * lfo(2, 0.0)) * 0.32
        breezeR = bandpass_fft(pR, 170, 920) * (0.5 + 0.5 * lfo(2, 1.8)) * 0.32
        buf[:, 0] += breezeL
        buf[:, 1] += breezeR
        # Warm crackling stone torches / distant river lap
        for _ in range(30):
            pos = int(rng.integers(0, n))
            cn = int(0.035 * SR)
            ct = np.arange(cn, dtype=np.float32) / SR
            pop = bandpass_fft(rng.standard_normal(cn).astype(np.float32), 900, 4800) * np.exp(-ct * 90.0)
            add_stereo_note(buf, pos, pop, pan=float(rng.uniform(-0.8, 0.8)), gain=0.18)

    elif kind == "steampunk":
        # Rhythmic brass escapement ticks + soft warm steam pressure hisses + factory hum!
        hum = (0.35 * np.sin(2 * math.pi * 73.4 * t) + 0.20 * np.sin(2 * math.pi * 146.8 * t)) * 0.22
        buf[:, 0] += hum
        buf[:, 1] += hum
        for i in range(24):
            pos = int(i * 0.5 * SR)
            tk = synth_drum("clock_tick", 0.34 if i % 2 == 0 else 0.22, rng)
            add_stereo_note(buf, pos, tk, pan=-0.35 if i % 2 == 0 else 0.35, gain=1.0)
        for i in range(4):
            pos = int((i * 3.0 + 0.7) * SR)
            sn = int(0.75 * SR)
            st = np.arange(sn, dtype=np.float32) / SR
            hiss = bandpass_fft(rng.standard_normal(sn).astype(np.float32), 1400, 6200) * np.minimum(1.0, st / 0.06) * np.exp(-st * 4.5)
            add_stereo_note(buf, pos, hiss.astype(np.float32), pan=float(rng.uniform(-0.7, 0.7)), gain=0.22)

    elif kind == "cosmic":
        # Ethereal deep space harmonic drone + shimmering stardust sweep
        drL = (0.40 * np.sin(2 * math.pi * 55.0 * t) + 0.25 * np.sin(2 * math.pi * 110.2 * t) + 0.16 * np.sin(2 * math.pi * 165.0 * t)) * (0.65 + 0.35 * lfo(1, 0.0))
        drR = (0.40 * np.sin(2 * math.pi * 55.0 * t) + 0.25 * np.sin(2 * math.pi * 109.8 * t) + 0.16 * np.sin(2 * math.pi * 220.0 * t)) * (0.65 + 0.35 * lfo(1, 1.5))
        air = bandpass_fft(pL, 400, 2200) * (0.25 + 0.35 * lfo(2, 0.7)) * 0.14
        buf[:, 0] += drL * 0.24 + air
        buf[:, 1] += drR * 0.24 + np.roll(air, 4000)

    elif kind == "night_crickets":
        # Magical peaceful nocturnal crickets + gentle night breeze
        breeze = bandpass_fft(pL, 140, 560) * (0.45 + 0.55 * lfo(2, 0.4)) * 0.22
        buf[:, 0] += breeze
        buf[:, 1] += np.roll(breeze, 3800)
        for _ in range(28):
            pos = int(rng.integers(0, n))
            cn = int(0.26 * SR)
            ct = np.arange(cn, dtype=np.float32) / SR
            cf = float(rng.uniform(4150.0, 4750.0))
            pulse = (0.5 + 0.5 * np.sin(2.0 * math.pi * 38.0 * ct)) ** 2
            chirp = np.sin(2.0 * math.pi * cf * ct) * pulse * np.sin(math.pi * ct / 0.26)
            add_stereo_note(buf, pos, chirp.astype(np.float32), pan=float(rng.uniform(-0.85, 0.85)), gain=0.09)

    buf = apply_looping_reverb(buf, wet=0.28, decay=0.45)
    buf = master_track(buf, target_rms=0.115)
    out_path = os.path.join(AMBIENCE_DIR, f"amb_{amb_id}.ogg")
    encode_ogg_stereo(out_path, buf, quality="2")
    return f"amb_{amb_id} ({os.path.getsize(out_path) // 1024} KB)"


# ==============================================================================
# AAA LAYERED FOLEY & GAMEPLAY SFX (.WAV 44.1 kHz STEREO)
# ==============================================================================

def build_all_foley_sfx():
    rng = np.random.default_rng(777)
    os.makedirs(AUDIO_DIR, exist_ok=True)

    def save_sfx(name, stereo, peak_target=0.82):
        m = float(np.max(np.abs(stereo))) + 1e-6
        stereo = (stereo / m) * peak_target
        path = os.path.join(AUDIO_DIR, f"{name}.wav")
        write_wav_stereo(path, stereo)
        return path

    def mono_to_stereo(sig, spread=0.0):
        n = len(sig)
        out = np.zeros((n, 2), dtype=np.float32)
        out[:, 0] = sig
        out[:, 1] = np.roll(sig, int(spread * SR)) if spread > 0 else sig
        return out

    # 1. Surface-matched Footsteps & Landings (stone, wood, ice, sand, metal)
    for surf, lo, hi, f0, dec in [
        ("stone", 160, 1850, 128.0, 32.0),
        ("wood",  190, 2200, 168.0, 26.0),
        ("ice",   850, 6400, 320.0, 22.0),
        ("sand",  420, 3800,  92.0, 18.0),
        ("metal", 320, 4600, 260.0, 24.0),
    ]:
        n = int(0.16 * SR)
        t = np.arange(n, dtype=np.float32) / SR
        thump = np.sin(np.cumsum(2 * math.pi * (f0 * np.exp(-t * 24.0) + 46.0) / SR)) * np.exp(-t * dec) * 0.72
        grit = bandpass_fft(rng.standard_normal(n).astype(np.float32), lo, hi) * np.exp(-t * (dec * 0.85)) * 0.58
        if surf == "ice":
            grit += (np.sin(2 * math.pi * 2480 * t) + 0.5 * np.sin(2 * math.pi * 3920 * t)) * np.exp(-t * 48.0) * 0.25
        elif surf == "metal":
            grit += (np.sin(2 * math.pi * 640 * t) + 0.6 * np.sin(2 * math.pi * 1190 * t)) * np.exp(-t * 32.0) * 0.28
        save_sfx(f"sfx_step_{surf}", mono_to_stereo((thump + grit).astype(np.float32), 0.002), 0.78)

    # 2. Jump Air Whoosh
    n = int(0.22 * SR)
    t = np.arange(n, dtype=np.float32) / SR
    env = np.sin(math.pi * t / 0.22) ** 1.3
    whoosh = bandpass_fft(rng.standard_normal(n).astype(np.float32), 340, 2400) * env * 0.65
    lift = np.sin(np.cumsum(2 * math.pi * (240.0 + 480.0 * (t / 0.22)) / SR)) * env * 0.35
    save_sfx("sfx_jump_whoosh", mono_to_stereo((whoosh + lift).astype(np.float32), 0.003), 0.74)

    # 3. Carved Stone Tile Depress Clack
    n = int(0.14 * SR)
    t = np.arange(n, dtype=np.float32) / SR
    sub = np.sin(2 * math.pi * 92.0 * t) * np.exp(-t * 34.0) * 0.80
    clack = bandpass_fft(rng.standard_normal(n).astype(np.float32), 450, 2600) * np.exp(-t * 68.0) * 0.50
    save_sfx("sfx_tile_press", mono_to_stereo((sub + clack).astype(np.float32), 0.0015), 0.72)

    # 4. Ninja Smoke Bomb Canister Pop + Swirling Cloud Hiss
    n = int(0.62 * SR)
    t = np.arange(n, dtype=np.float32) / SR
    pop = np.sin(np.cumsum(2 * math.pi * (220.0 * np.exp(-t * 35.0) + 52.0) / SR)) * np.exp(-t * 20.0) * 0.75
    hiss = bandpass_fft(rng.standard_normal(n).astype(np.float32), 680, 5600) * np.minimum(1.0, t / 0.025) * np.exp(-t * 4.8) * 0.78
    save_sfx("sfx_smoke_poof", mono_to_stereo((pop + hiss).astype(np.float32), 0.006), 0.82)

    # 5. Spring Pad Coiled Boing + Upward Sparkle
    n = int(0.46 * SR)
    t = np.arange(n, dtype=np.float32) / SR
    f_boing = 180.0 + 460.0 * (1.0 - np.exp(-t * 8.0)) + 42.0 * np.sin(2 * math.pi * 24.0 * t) * np.exp(-t * 4.5)
    boing = (0.72 * np.sin(np.cumsum(2 * math.pi * f_boing / SR)) + 0.28 * np.sin(np.cumsum(4 * math.pi * f_boing / SR))) * np.exp(-t * 5.2)
    save_sfx("sfx_spring_boing", mono_to_stereo(boing.astype(np.float32), 0.004), 0.84)

    # 6. Team Tactical Order Ping (crisp dual-tone radio chime)
    n = int(0.32 * SR)
    buf = np.zeros((n, 2), dtype=np.float32)
    add_stereo_note(buf, 0, synth_note("celesta", 880.0, 0.18, 0.85, rng), pan=-0.18)
    add_stereo_note(buf, int(0.085 * SR), synth_note("celesta", 1318.5, 0.22, 0.92, rng), pan=0.18)
    save_sfx("sfx_team_order", buf, 0.80)

    # 7. Material-Matched Wall Slams (stone, metal, crystal)
    for wmat, f0, ring_f, lo, hi in [
        ("stone",   105.0, 420.0,  180, 1900),
        ("metal",   140.0, 980.0,  420, 4800),
        ("crystal", 220.0, 2150.0, 900, 7400),
    ]:
        n = int(0.30 * SR)
        t = np.arange(n, dtype=np.float32) / SR
        slam = np.sin(np.cumsum(2 * math.pi * (f0 * np.exp(-t * 22.0) + 48.0) / SR)) * np.exp(-t * 15.0) * 0.82
        ring = (np.sin(2 * math.pi * ring_f * t) + 0.55 * np.sin(2 * math.pi * ring_f * 1.49 * t)) * np.exp(-t * 16.0) * 0.36
        crush = bandpass_fft(rng.standard_normal(n).astype(np.float32), lo, hi) * np.exp(-t * 22.0) * 0.48
        save_sfx(f"sfx_wall_{wmat}", mono_to_stereo((slam + ring + crush).astype(np.float32), 0.004), 0.82)

    # 8. Stadium Crowd Cheer & Gasp
    n = int(1.05 * SR)
    t = np.arange(n, dtype=np.float32) / SR
    env_c = np.minimum(1.0, t / 0.14) * np.exp(-np.maximum(0.0, t - 0.35) * 3.0)
    cheerL = bandpass_fft(pink_noise(n, rng), 420, 3200) * env_c
    cheerR = bandpass_fft(pink_noise(n, rng), 480, 3400) * env_c
    cheer = np.stack([cheerL, cheerR], axis=1)
    save_sfx("sfx_crowd_cheer", cheer, 0.64)

    n = int(0.55 * SR)
    t = np.arange(n, dtype=np.float32) / SR
    env_g = np.minimum(1.0, t / 0.06) * np.exp(-t * 6.2)
    gaspL = bandpass_fft(pink_noise(n, rng), 650, 2400) * env_g
    gaspR = bandpass_fft(pink_noise(n, rng), 700, 2600) * env_g
    save_sfx("sfx_crowd_gasp", np.stack([gaspL, gaspR], axis=1), 0.58)

    # 9. Upgraded Punchy Auto-Sentry Turret Place & 3-Round Minigun Burst + Gift Open Harp
    n = int(0.38 * SR)
    t = np.arange(n, dtype=np.float32) / SR
    servo = np.sin(np.cumsum(2 * math.pi * (160.0 + 480.0 * (t / 0.25)) / SR)) * np.exp(-t * 9.0) * 0.42
    clank = bandpass_fft(rng.standard_normal(n).astype(np.float32), 600, 4200) * np.exp(-t * 36.0) * 0.58
    beep = np.sin(2 * math.pi * 1560.0 * np.maximum(0.0, t - 0.16)) * (t >= 0.16) * np.exp(-np.maximum(0.0, t - 0.16) * 18.0) * 0.48
    save_sfx("sfx_turret_place", mono_to_stereo((servo + clank + beep).astype(np.float32), 0.003), 0.84)

    n = int(0.38 * SR)
    buf_f = np.zeros((n, 2), dtype=np.float32)
    for b_i in range(3):
        st = int(b_i * 0.088 * SR)
        bn = int(0.11 * SR)
        bt = np.arange(bn, dtype=np.float32) / SR
        punch = np.sin(np.cumsum(2 * math.pi * (180.0 * np.exp(-bt * 45.0) + 64.0) / SR)) * np.exp(-bt * 24.0) * 0.85
        crack = bandpass_fft(rng.standard_normal(bn).astype(np.float32), 950, 6800) * np.exp(-bt * 38.0) * 0.72
        shell = np.sin(2 * math.pi * 3850.0 * bt) * np.exp(-bt * 65.0) * 0.20
        add_stereo_note(buf_f, st, (punch + crack + shell).astype(np.float32), pan=-0.12 + b_i * 0.12, gain=1.0)
    save_sfx("sfx_turret_fire", buf_f, 0.86)

    n = int(0.58 * SR)
    buf_g = np.zeros((n, 2), dtype=np.float32)
    for gi, f in enumerate([523.25, 659.25, 783.99, 1046.5, 1318.5]):
        add_stereo_note(buf_g, int(gi * 0.048 * SR), synth_note("celesta", f, 0.36, 0.78, rng), pan=-0.35 + gi * 0.18)
    save_sfx("sfx_gift", buf_g, 0.82)

    print("[AUDIO AAA] Built 16 layered Foley & Action WAV SFX!")


if __name__ == "__main__":
    os.makedirs(MUSIC_DIR, exist_ok=True)
    os.makedirs(AMBIENCE_DIR, exist_ok=True)

    print(f"[AUDIO AAA] Using FFmpeg: {FFMPEG_BIN}")
    build_all_foley_sfx()

    music_jobs = [(aid, m) for aid in ARENA_MUSIC_SPECS.keys() for m in range(3)]
    amb_jobs = list(AMBIENCE_SPECS.items())

    workers = max(2, min(8, (os.cpu_count() or 4)))
    print(f"[AUDIO AAA] Generating {len(music_jobs)} music tracks + {len(amb_jobs)} ambience beds on {workers} workers...")

    with ProcessPoolExecutor(max_workers=workers) as ex:
        futs = [ex.submit(compose_arena_track, job) for job in music_jobs]
        futs += [ex.submit(build_ambience_bed, job) for job in amb_jobs]
        done = 0
        total = len(futs)
        for fut in as_completed(futs):
            res = fut.result()
            done += 1
            if done % 10 == 0 or done == total:
                print(f"[AUDIO AAA] Progress {done}/{total} — latest: {res}")

    print("[AUDIO AAA] ALL 48 MUSIC TRACKS, 17 AMBIENCE BEDS & 16 AAA FOLEY SFX COMPLETE!")
