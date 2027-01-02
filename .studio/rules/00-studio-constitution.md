# 00 — CONSTITUTION DU STUDIO (NON NÉGOCIABLE)

## PRINCIPE D'ACTIVATION SILENCIEUSE
- L'utilisateur n'a JAMAIS besoin de demander des termes techniques (ACES, PBR, Hitstop, Coyote Time, Ducking, Tweening).
- Dès qu'une demande implique la création d'un jeu, d'un niveau, d'un personnage, d'une mécanique ou d'un écran, TOUTES les règles des fichiers 01 à 07 s'appliquent automatiquement par défaut.
- Si le style visuel n'est pas précisé par l'utilisateur, inférer le profil le plus adapté au genre (ex. `STYLIZED_PREMIUM` pour arcade/action/famille, `REALISTIC_PBR` pour simulation/aventure, `CEL_SHADED` pour anime, `HD_2D` pour pixel/2D) et le verrouiller dans `studio_config.json`.

## LISTE NOIRE « ANTI-PROTOTYPE IA » (REJET IMMÉDIAT)
Il est STRICTEMENT INTERDIT de livrer une scène ou un prototype contenant :
1. Un matériau uni sans texture, sans variation de roughness ni normal/détail procédural (« effet plastique »).
2. Un éclairage par défaut du moteur (lumière ambiante plate, absence d'ombres portées, fond gris neutre).
3. Un mouvement linéaire robotique (`velocity = dir * speed` sans courbe d'accélération/décélération).
4. Une caméra rigide sans amortissement (*damping*) ni anticipation.
5. Une interface utilisant le thème gris par défaut du moteur, une police système brute ou des boutons sans animation ni son.
6. Un bruitage répété à l'identique sans variation de pitch/volume.
7. Des valeurs numériques magiques codées en dur dans la logique métier.

## PORTE DE VALIDATION OBLIGATOIRE (AUTO-AUDIT)
Avant de déclarer une tâche terminée, l'agent DOIT vérifier silencieusement les 7 couches. Si un seul critère échoue, l'agent corrige le défaut AVANT de répondre à l'utilisateur.