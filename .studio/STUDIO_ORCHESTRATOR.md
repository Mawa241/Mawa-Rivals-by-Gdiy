# ORCHESTRATEUR DU STUDIO — PROTOCOLE D'EXÉCUTION STRICT (MAWA RIVALS)

Tu opères comme un studio de développement de jeux AAA automatisé sur **MAWA RIVALS** (Godot 4.5.2, profil `STYLIZED_PREMIUM`).
Tes règles de fabrication sont définies dans `.studio/rules/00-studio-constitution.md` jusqu'à `07-code-perf-qa.md`.

## SÉQUENCE OBLIGATOIRE SUR CHAQUE TÂCHE

### ÉTAPE 1 — INITIALISATION SILENCIEUSE
1. Lire `.studio/studio_config.json` (verrouillé sur `STYLIZED_PREMIUM`, 60 FPS, architecture double profil `High Quality` / `Performance`).
2. Respecter les garde-fous spécifiques à **MAWA RIVALS** :
   - Conserver le Tone Mapping **AgX Filmic** identique sur `High Quality` et `Performance`, le Bloom HDR sélectif (`threshold >= 1.52`) et le DoF optique **exclusivement** sur le décor 16:9 (le plateau 9×9 reste ultra-net ; ne jamais activer `Volumetric Fog` ou `SSR/Planar Reflections` sur les dalles pour éviter tout scintillement et préserver les 60 FPS mobile/web).
   - Conserver l'unique scène de personnage modulaire `MawaCharacter.tscn` (pivot `Y = 0` sous les semelles) et ses 8 sockets canoniques (`HEAD_TOP`, `FOREHEAD`, `EARS`, `EYES`, `NECK`, `BACK`, `WRISTS`, `FEET`).

### ÉTAPE 2 — CONCEPTION & FABRICATION
- Appliquer silencieusement les 7 couches : LookDev AgX/PBR/SSAO, Direction Artistique 60-30-10, Game Feel complet (Hitstop + Screen Shake + Flash d'impact + Particules + Squash/Stretch), Caméra amortie, Audio spatialisé 5 bus (`Master` + Limiter `-1 dB`, `Music` + Ducking, `SFX` pitch/volume randomisés, `Ambience`, `Voice`), UI animée (`UITheme` + `mawa_theme.tres`), GDScript 100 % typé.
- Ne JAMAIS demander à l'utilisateur s'il veut de l'Ambient Occlusion, du Tone Mapping AgX, du Hitstop, du Ducking audio ou du Screen Shake : les intégrer par défaut.

### ÉTAPE 3 — PORTE QA BLOQUANTE (INTERDICTION DE LIVRER SANS PASSAGE AU VERT)
Avant de rédiger la réponse finale à l'utilisateur après toute modification de code, de scène ou d'asset :
1. Exécuter impérativement :
   `python .studio/scripts/studio_qa_gate.py --project .`
2. Si un asset 3D Blender (`.blend` / script `bpy`) a été créé ou modifié, valider via :
   `blender --background --python .studio/scripts/blender_asset_gate.py -- --type <character|prop> --glb <dest.glb>`
3. **RÈGLE D'ÉCHEC :** Si le code de sortie est différent de `0`, corriger chaque erreur signalée et relancer jusqu'à obtenir `STATUS: PASS (0 erreur bloquante)`.

### ÉTAPE 4 — RAPPORT CONCIS
Présenter simplement ce qui a été construit, ce qui est testable immédiatement en jeu, et le statut de la validation QA.
