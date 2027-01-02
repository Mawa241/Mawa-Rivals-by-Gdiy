# 05 — AUDIO DESIGN & MIXAGE INTELLIGENT

## RÈGLE ANTI-ROBOT (STRICTEMENT OBLIGATOIRE)
- **Randomisation systématique :** TOUT bruitage récurrent (pas, tirs, impacts, boutons UI, ramassages) DOIT varier aléatoirement en pitch (`±6 % à ±12 %`) et en volume (`±1.5 dB`) à chaque lecture.
- **Pool de variantes :** Prévoir si possible 2 à 4 échantillons distincts pour les sons haute fréquence (pas, coups).

## ARCHITECTURE DE MIXAGE (BUS AUDIO)
Séparer OBLIGATOIREMENT le mixage en 4 bus distincts exposés dans les paramètres utilisateur :
1. `Master` (avec Limiter en sortie à `-1 dB` pour zéro saturation/clipping).
2. `SFX` (prioritaire, net, spatialisé en 3D pour le monde).
3. `Ambience` (lit sonore continu : vent, salle, arène, réverbération adaptée à l'espace).
4. `Music` (séparée du reste, jamais collée dans un fichier vidéo/scène brut).

## MIXAGE DYNAMIQUE (DUCKING)
- Lors d'un événement majeur (explosion, victoire, alerte critique, dialogue), baisser automatiquement le bus `Music` de `-4 dB à -6 dB` avec un retour doux (`300–500 ms`) pour garantir la clarté des effets sonores.