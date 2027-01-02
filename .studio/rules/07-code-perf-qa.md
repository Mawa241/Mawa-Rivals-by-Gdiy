# 07 — ARCHITECTURE, PERFORMANCE & QA AUTOMATISÉE

## STANDARDS DE CODE STRICT
- **Typage statique intégral :** Toutes les variables, paramètres et retours de fonctions sont explicitement typés.
- **Indépendance au framerate :** Tout mouvement, timer, interpolation ou physique est multiplié par `delta` (ou exécuté en boucle physique fixe).
- **Découplage total :** Communication par Signaux / Événements (Event Bus). Interdiction absolue de couplage dur via chemins de nœuds fragiles (`../../../Player`) ou dépendances circulaires.
- **Data-Driven :** Toutes les stats de gameplay (PV, dégâts, vitesse, cooldowns, coûts) vivent dans des fichiers de ressources/données dédiés (`.tres` / `.json`), JAMAIS enfouies dans le code.

## BUDGETS DE PERFORMANCE (60 FPS VERROUILLÉS)
- **Object Pooling OBLIGATOIRE** pour tout objet instancié fréquemment (projectiles, ennemis en vagues, particules, nombres de dégâts). Zéro `instantiate()/queue_free()` en boucle rapide.
- **Optimisation 3D :** Activer les LODs (Levels of Detail), l'Occlusion Culling et le frustum culling. Compresser toutes les textures (VRAM-friendly, puissances de 2).
- **Dégradation gracieuse :** Prévoir 3 profils graphiques (`High`, `Medium`, `Low`) qui ajustent automatiquement ombres, brouillard volumétrique et réflexions planaires sans jamais casser la direction artistique ni le Tone Mapping ACES.

## GATE QA HEADLESS (BLOQUANT)
Avant toute validation de livraison, exécuter automatiquement :
1. Vérification syntaxique / compilation stricte (zéro erreur, zéro warning critique).
2. Boot de la scène principale et des scènes de test en mode `--headless` pendant un cycle complet sans exception ni fuite mémoire.
3. Audit des ressources : vérification qu'aucune texture manquante, référence cassée ou matériau sans shader/roughness n'existe dans le projet.