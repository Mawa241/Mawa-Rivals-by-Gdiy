#!/usr/bin/env python3
"""
STUDIO QA GATE — Validateur bloquant des 7 couches qualité (MAWA RIVALS Edition).
Compatible scènes .tscn/.tres ET pipeline procédural GDScript (RenderingManager / UITheme).
Code de sortie 0 = PASS | Code de sortie 1 = FAIL (build bloqué).
"""

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Any, Dict, List, Optional

IGNORE_DIRS = {
    ".git",
    ".godot",
    ".studio",
    ".agents",
    "addons",
    "node_modules",
    "build",
    "dist",
    "pillowfort",
}


class AuditReport:
    def __init__(self) -> None:
        self.errors: List[str] = []
        self.warnings: List[str] = []

    def fail(self, layer: str, msg: str) -> None:
        self.errors.append(f"[FAIL][{layer}] {msg}")

    def warn(self, layer: str, msg: str) -> None:
        self.warnings.append(f"[WARN][{layer}] {msg}")

    def has_failures(self, strict: bool = False) -> bool:
        return len(self.errors) > 0 or (strict and len(self.warnings) > 0)


def iter_files(root: Path, extensions: set) -> List[Path]:
    found: List[Path] = []
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in IGNORE_DIRS]
        for fname in filenames:
            p = Path(dirpath) / fname
            if p.suffix.lower() in extensions:
                found.append(p)
    return found


def check_rendering_and_lookdev(root: Path, cfg: Dict[str, Any], report: AuditReport) -> None:
    """Couche 01 : ACES/AgX, SSAO, Bloom HDR >= 1.0, Soft Shadows, anti-matériau plastique."""
    env_files = iter_files(root, {".tres", ".tscn"})
    render_scripts = [
        p for p in iter_files(root, {".gd"})
        if "rendering" in p.parts or p.name in {"EnvironmentManager.gd", "PostProcessingManager.gd", "LightingManager.gd"}
    ]

    found_world_env = False
    has_tonemap = False
    has_ssao = False
    has_bloom = False
    has_soft_shadow = False
    min_thresh = float(cfg["rendering"]["min_bloom_threshold"])

    for fpath in env_files:
        text = fpath.read_text(encoding="utf-8", errors="ignore")
        if 'type="Environment"' in text or "WorldEnvironment" in text:
            found_world_env = True
            if re.search(r"tonemap_mode\s*=\s*(3|4)", text):
                has_tonemap = True
            if re.search(r"ssao_enabled\s*=\s*true", text):
                has_ssao = True
            if re.search(r"glow_enabled\s*=\s*true", text):
                has_bloom = True
                thresh = re.search(r"glow_hdr_threshold\s*=\s*([0-9.]+)", text)
                if thresh and float(thresh.group(1)) < min_thresh:
                    report.fail(
                        "01-RENDER",
                        f"{fpath}: glow_hdr_threshold ({thresh.group(1)}) < {min_thresh} (risque d'image lavée).",
                    )

        if "DirectionalLight3D" in text and re.search(r"shadow_enabled\s*=\s*true", text):
            has_soft_shadow = True

        if 'type="StandardMaterial3D"' in text:
            blocks = text.split('[sub_resource type="StandardMaterial3D"')
            for idx, blk in enumerate(blocks[1:], start=1):
                section = blk.split("\n[")[0]
                has_rough = "roughness" in section
                has_normal_or_tex = any(
                    k in section
                    for k in ("normal_enabled = true", "roughness_texture", "albedo_texture", "detail_enabled = true")
                )
                if not has_rough and not has_normal_or_tex:
                    report.fail(
                        "01-RENDER",
                        f"{fpath} (StandardMaterial3D #{idx}): matériau plat sans roughness ni normal/texture.",
                    )

    # Support du Rendering Core procédural GDScript (EnvironmentManager + PostProcessingManager)
    for rpath in render_scripts:
        rtext = rpath.read_text(encoding="utf-8", errors="ignore")
        if "TONE_MAPPER_AGX" in rtext or "TONE_MAPPER_ACES" in rtext:
            has_tonemap = True
        if "env.ssao_enabled" in rtext:
            has_ssao = True
        if "env.glow_enabled" in rtext:
            has_bloom = True
            const_m = re.search(r"HDR_GLOW_THRESHOLD\s*(?::\s*float)?\s*=\s*([0-9.]+)", rtext)
            if const_m and float(const_m.group(1)) < min_thresh:
                report.fail(
                    "01-RENDER",
                    f"{rpath}: HDR_GLOW_THRESHOLD ({const_m.group(1)}) < {min_thresh}.",
                )

    if env_files:
        if not found_world_env:
            report.fail("01-RENDER", "Aucun WorldEnvironment détecté dans le projet 3D.")
        else:
            if not has_tonemap:
                report.fail("01-RENDER", "Tone Mapping ACES (3) ou AgX (4) absent de l'Environment.")
            if cfg["rendering"]["require_ssao"] and not has_ssao:
                report.fail("01-RENDER", "Ambient Occlusion (SSAO) manquant.")
            if cfg["rendering"]["require_glow_bloom"] and not has_bloom:
                report.fail("01-RENDER", "Emissive Bloom (HDR Glow) manquant.")
        if not has_soft_shadow:
            report.warn("01-RENDER", "Aucune DirectionalLight3D avec shadow_enabled = true détectée.")


def check_character_modularity(root: Path, cfg: Dict[str, Any], report: AuditReport) -> None:
    """Couche 02 : Base mesh unique MawaCharacter + sockets canoniques normalisés."""
    req_sockets: List[str] = cfg.get("assets_3d", {}).get("required_character_sockets", [])
    if not req_sockets:
        return
    socket_candidates = [
        root / "characters" / "core" / "MawaSocketSystem.gd",
        root / "characters" / "core" / "MawaCharacter.tscn",
        root / "characters" / "core" / "MawaAccessoryData.gd",
    ]
    combined = ""
    for p in socket_candidates:
        if p.exists():
            combined += "\n" + p.read_text(encoding="utf-8", errors="ignore")
    if not combined:
        report.warn("02-ASSETS", "Système modulaire MawaCharacter non trouvé.")
        return
    for sock in req_sockets:
        if sock not in combined:
            report.fail("02-ASSETS", f"Socket modulaire obligatoire manquant : '{sock}'.")


def check_code_and_gamefeel(root: Path, cfg: Dict[str, Any], report: AuditReport) -> None:
    """Couches 03, 04, 05, 07 : Typage strict, delta time, anti-couplage, chaîne d'impact, audio."""
    scripts = [p for p in iter_files(root, {".gd"}) if "tests" not in p.parts and "tools" not in p.parts]
    has_hitstop = False
    has_shake = False
    has_impact_flash = False
    has_camera_damping = False
    has_audio_pitch_var = False
    has_audio_ducking = False

    for spath in scripts:
        lines = spath.read_text(encoding="utf-8", errors="ignore").splitlines()
        full_text = "\n".join(lines)
        low = full_text.lower()

        if "hitstop" in low:
            has_hitstop = True
        if "camera_shake" in low or "screen_shake" in low or "trauma" in low:
            has_shake = True
        if "hit_flash_amount" in low or "flash_impact" in low or "flash_hit" in low:
            has_impact_flash = True
        if any(k in low for k in ("springarm", "look_ahead", "lerp", "exp(-")):
            has_camera_damping = True
        if "pitch_scale" in full_text and ("randf_range" in full_text or "RandomNumberGenerator" in full_text):
            has_audio_pitch_var = True
        if "duck_music" in low or "_music_duck_db" in low:
            has_audio_ducking = True

        for lineno, line in enumerate(lines, start=1):
            stripped = line.strip()
            if stripped.startswith("#"):
                continue

            if "../../" in stripped:
                report.fail("07-CODE", f"{spath}:{lineno} — Chemin relatif fragile ('../../'). Utiliser un Signal ou @export.")

            if re.match(r"^func\s+\w+\s*\(.*\)\s*:", stripped) and "->" not in stripped:
                report.fail("07-CODE", f"{spath}:{lineno} — Fonction sans type de retour explicite ('-> void' / '-> Type').")

            if re.search(r"velocity\s*=\s*direction\s*\*\s*\w+\s*$", stripped):
                report.fail(
                    "03-FEEL",
                    f"{spath}:{lineno} — Mouvement linéaire brut interdit. Utiliser move_toward()/lerp().",
                )

    if scripts:
        if not (has_hitstop and has_shake and has_impact_flash):
            missing = [
                name
                for name, ok in (("hitstop", has_hitstop), ("screen_shake", has_shake), ("impact_flash", has_impact_flash))
                if not ok
            ]
            report.fail("03-FEEL", f"Chaîne d'impact incomplète — éléments manquants : {', '.join(missing)}.")
        if not has_camera_damping:
            report.warn("04-CAM", "Aucun amortissement caméra détecté dans les scripts.")
        if not has_audio_pitch_var:
            report.fail("05-AUDIO", "Aucune randomisation de pitch_scale détectée pour les SFX (règle Anti-Robot).")
        if cfg.get("audio", {}).get("require_ducking", False) and not has_audio_ducking:
            report.fail("05-AUDIO", "Aucun système d'Audio Ducking musical détecté sur événements majeurs.")


def check_audio_buses(root: Path, cfg: Dict[str, Any], report: AuditReport) -> None:
    """Couche 05 : Vérification des bus obligatoires + AudioEffectLimiter (-1 dB) sur Master."""
    bus_files = [p for p in iter_files(root, {".tres"}) if "bus_layout" in p.name.lower()]
    if not bus_files:
        report.fail("05-AUDIO", "Fichier default_bus_layout.tres introuvable (architecture multi-bus obligatoire).")
        return

    text = bus_files[0].read_text(encoding="utf-8", errors="ignore")
    for bus in cfg["audio"]["required_buses"]:
        if bus == "Master":
            continue
        if f'name = &"{bus}"' not in text and f'name = "{bus}"' not in text:
            report.fail("05-AUDIO", f"Bus audio obligatoire manquant : '{bus}' dans {bus_files[0].name}.")

    if cfg["audio"]["require_master_limiter"]:
        if "AudioEffectLimiter" not in text:
            report.fail("05-AUDIO", "AudioEffectLimiter manquant sur le bus Master (protection anti-clipping).")
        else:
            max_ceil = float(cfg["audio"].get("max_limiter_ceiling_db", -1.0))
            ceil_m = re.search(r"ceiling_db\s*=\s*(-?[0-9.]+)", text)
            if ceil_m and float(ceil_m.group(1)) > max_ceil + 0.05:
                report.fail("05-AUDIO", f"AudioEffectLimiter ceiling_db ({ceil_m.group(1)}) > {max_ceil} dB.")


def check_ui_design_system(root: Path, report: AuditReport) -> None:
    """Couche 06 : Vérification d'un Theme personnalisé (.tres + UITheme micro-interactions)."""
    themes = iter_files(root, {".tres", ".theme"})
    has_custom_theme = any('type="Theme"' in p.read_text(encoding="utf-8", errors="ignore") for p in themes)
    ui_theme_gd = root / "scripts" / "UITheme.gd"
    has_micro_interactions = False
    if ui_theme_gd.exists():
        utext = ui_theme_gd.read_text(encoding="utf-8", errors="ignore")
        has_micro_interactions = "bind_button_juice" in utext and "create_tween" in utext

    if not has_custom_theme:
        report.fail("06-UI", "Ressource Theme personnalisée (.tres) manquante (thème gris brut interdit).")
    if not has_micro_interactions:
        report.fail("06-UI", "Micro-interactions boutons (Hover/Pressed tween dans UITheme.gd) manquantes.")


def resolve_godot_binary(cfg: Dict[str, Any]) -> Optional[str]:
    env_bin = os.environ.get("GODOT_BIN", "").strip()
    if env_bin and Path(env_bin).exists():
        return env_bin
    which_bin = shutil.which(cfg.get("engine_binary", "godot"))
    if which_bin:
        return which_bin
    for cand in cfg.get("engine_binary_candidates", []):
        if Path(cand).exists():
            return str(Path(cand))
    return None


def run_headless_qa(root: Path, cfg: Dict[str, Any], report: AuditReport) -> None:
    """Couche 07 : Exécution réelle des tests unitaires et du boot headless moteur."""
    if not cfg["qa"].get("run_headless_smoke_test", True):
        return

    project_godot = root / "project.godot"
    if not project_godot.exists():
        report.warn("07-QA", "project.godot absent : test headless moteur ignoré.")
        return

    binary = resolve_godot_binary(cfg)
    if not binary:
        report.warn("07-QA", "Binaire Godot introuvable (GODOT_BIN / PATH) : test headless ignoré.")
        return

    timeout_s = int(cfg["qa"].get("headless_timeout_sec", 60))
    unit_scene = str(cfg["qa"].get("run_unit_tests_scene", "")).strip()

    if unit_scene:
        cmd_unit = [binary, "--headless", "--path", str(root), "--quit-after", "600", unit_scene]
        try:
            res = subprocess.run(cmd_unit, capture_output=True, text=True, timeout=timeout_s, check=False)
            combined = f"{res.stdout}\n{res.stderr}"
            if res.returncode != 0 or "SCRIPT ERROR:" in combined or "Parse Error:" in combined or "[FAIL]" in combined:
                report.fail("07-QA", f"Échec de la suite UnitTests ({unit_scene}) :\n{combined.strip()[-1000:]}")
        except subprocess.TimeoutExpired:
            report.fail("07-QA", f"Timeout ({timeout_s}s) lors de l'exécution de {unit_scene}.")

    cmd_boot = [binary, "--headless", "--path", str(root), "--quit-after", "3"]
    try:
        res = subprocess.run(cmd_boot, capture_output=True, text=True, timeout=timeout_s, check=False)
        combined = f"{res.stdout}\n{res.stderr}"
        if res.returncode != 0 or "SCRIPT ERROR:" in combined or "Parse Error:" in combined:
            report.fail("07-QA", f"Échec du boot headless de la scène principale :\n{combined.strip()[-800:]}")
    except subprocess.TimeoutExpired:
        report.fail("07-QA", "Timeout du boot headless de la scène principale.")


def main() -> int:
    parser = argparse.ArgumentParser(description="Studio QA Gate — MAWA RIVALS")
    parser.add_argument("--project", default=".", help="Racine du projet Godot")
    parser.add_argument("--skip-headless", action="store_true", help="Exécuter uniquement l'audit statique rapide")
    args = parser.parse_args()

    root = Path(args.project).resolve()
    cfg_path = root / ".studio" / "studio_config.json"
    if not cfg_path.exists():
        print(f"[FATAL] Fichier manquant : {cfg_path}")
        return 1

    cfg = json.loads(cfg_path.read_text(encoding="utf-8"))
    if args.skip_headless:
        cfg["qa"]["run_headless_smoke_test"] = False

    report = AuditReport()
    check_rendering_and_lookdev(root, cfg, report)
    check_character_modularity(root, cfg, report)
    check_code_and_gamefeel(root, cfg, report)
    check_audio_buses(root, cfg, report)
    check_ui_design_system(root, report)
    run_headless_qa(root, cfg, report)

    print("\n" + "=" * 64)
    print(f"STUDIO QA GATE — STYLE: {cfg['visual_style']} | ENGINE: {cfg['engine']}")
    print("=" * 64)
    for w in report.warnings:
        print(w)
    for e in report.errors:
        print(e)

    strict = cfg["qa"].get("strict_fail_on_warnings", False)
    if report.has_failures(strict=strict):
        print(f"\nSTATUS: FAIL ({len(report.errors)} erreur(s), {len(report.warnings)} warning(s))")
        print("Livraison BLOQUÉE. Corrige toutes les erreurs ci-dessus avant de continuer.")
        return 1

    print(f"\nSTATUS: PASS (0 erreur bloquante, {len(report.warnings)} warning(s))")
    return 0


if __name__ == "__main__":
    sys.exit(main())
