# 02 — DIRECTION ARTISTIQUE, LISIBILITÉ & ASSETS

## HIÉRARCHIE DES VALEURS & COULEURS (RÈGLE 60-30-10)
- **60 % (Environnement / Décor) :** Saturation faible à modérée, contraste doux. Le décor ne doit JAMAIS entrer en compétition visuelle avec le gameplay.
- **30 % (Structures / Points d'intérêt / Arène) :** Contraste intermédiaire, guidage visuel naturel vers les objectifs.
- **10 % (Joueur, Ennemis, Projectiles, Collectibles) :** Saturation et contraste maximaux, couleur signature unique par rôle/équipe.

## TEST DE SILHOUETTE & LISIBILITÉ INSTANTANÉE
- Tout personnage, ennemi ou objet interactif DOIT être identifiable en moins de 0,3 seconde uniquement par sa silhouette (en noir sur blanc).
- Interdiction de réutiliser la même silhouette pour deux entités aux rôles différents (ex. ennemi lent vs ennemi rapide, piège vs bonus).

## RIGUEUR 3D & MODULARITÉ
- **Échelle universelle :** 1 unité moteur = 1 mètre. Pivot strictement centré au sol (`Y = 0`) pour personnages et props posés. Orientation face avant verrouillée (`-Z` sous Godot, `+Z` sous Unity — cohérence absolue dans tout le projet).
- **Proportions modulaires uniformes :** Pour tout système de personnages personnalisables (skins, couleurs, accessoires), utiliser un rig et des proportions de base normalisés avec des sockets nommés (`socket_head`, `socket_back`, `socket_hand_r`, `socket_hand_l`) vérifiés contre tout clipping.
- **Propreté géométrique :** Zéro n-gons sur les zones déformables, normales unifiées vers l'extérieur, UV dépliées sans étirement visible.