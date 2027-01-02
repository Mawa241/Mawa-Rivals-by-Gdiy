---
trigger: always_on
description: Protocole Studio AAA MAWA RIVALS (.studio/rules 00-07 & Gate QA bloquante studio_qa_gate.py)
---

# STUDIO GAMES AAA PROTOCOL — MAWA RIVALS

Ce dépôt embarque la constitution qualité `.studio/` (`STYLIZED_PREMIUM`, 60 FPS) :
- Règles détaillées : `.studio/rules/00-studio-constitution.md` à `07-code-perf-qa.md` et `.studio/STUDIO_ORCHESTRATOR.md`.
- Garde-fous MAWA RIVALS : Tone Mapping AgX unifié (`High Quality` & `Performance`), HDR Glow `threshold >= 1.52`, DoF limité à l'arrière-plan 16:9 (zéro `Volumetric Fog` / `SSR` sur le plateau 9×9), unique base mesh `MawaCharacter.tscn` (`Y = 0`), 5 bus audio avec Limiter `-1 dB` sur `Master` + Ducking dynamique, GDScript 100 % typé (`-> Type`) sans chemin `../../`.
- Avant de clôturer toute modification de code, de scène ou d'asset, exécute `python .studio/scripts/studio_qa_gate.py --project .` et assure `STATUS: PASS`.
