# 03 — GAME FEEL, CONTRÔLES & JUICE (ANTI-RIGIDITÉ)

## CONTRÔLES NERVEUX ET TOLÉRANTS (OBLIGATOIRE)
- **Accélération & Décélération :** Toujours utiliser des courbes (ease-out au démarrage, friction rapide à l'arrêt) ou un lissage exponentiel indépendant du framerate (`1 - exp(-speed * delta)`).
- **Input Buffering :** Enregistrer les actions clés (saut, esquive, attaque, tir) dans une fenêtre de `100 ms à 150 ms` avant leur disponibilité effective.
- **Coyote Time :** Sur toute mécanique incluant du saut ou des rebords, accorder `100 ms à 140 ms` de grâce après avoir quitté une plateforme.
- **Réactivité :** Délai maximal entre pression d'une touche et premier retour visuel/sonore = `1 frame`.

## CHAÎNE D'IMPACT COMPLÈTE (OBLIGATOIRE SUR TOUTE ACTION SIGNIFICATIVE)
Chaque coup porté, collision critique, explosion ou collecte importante DOIT déclencher au moins 4 des 5 éléments suivants :
1. **Hitstop (Freeze-frame) :** Micro-gel local ou global de `30 ms à 65 ms` sur les impacts lourds (jamais sur les dégâts continus/DOT).
2. **Screen Shake directionnel :** Impulsion orientée selon le vecteur d'impact, avec décroissance exponentielle rapide (zéro tremblement sinusoïdal infini).
3. **Flash visuel :** Flash blanc/émissif de `60 ms à 100 ms` sur la cible touchée + *Knockback* physique proportionnel.
4. **Particules & Traînées :** Éclats directionnels, poussière de contact au sol, *motion trails* sur les projectiles/coups rapides, marques temporaires au sol (*decals*).
5. **Anticipation & Squash/Stretch :** Micro-compression avant un saut/tir et étirement subtil sur l'impact (particulièrement marqué en stylisé/arcade).

## RYTHME & BOUCLE DE JEU
- Récompenser l'action du joueur dans les 10 premières secondes.
- Chaque action doit être compréhensible sans mur de texte (signaux visuels clairs : zone d'effet au sol, pré-chargement lumineux avant attaque ennemie).