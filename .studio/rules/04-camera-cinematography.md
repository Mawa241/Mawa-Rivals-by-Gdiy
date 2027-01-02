# 04 — CAMÉRA & MISE EN SCÈNE

## MOUVEMENT DE CAMÉRA
- **Interdiction de la caméra enfant rigide :** La caméra DOIT utiliser un suivi amorti (*Spring Arm* / *Smooth Damp* indépendant du framerate) avec gestion automatique des collisions contre les murs.
- **Look-Ahead :** Décaler subtilement le point visé dans la direction du mouvement ou de la visée pour donner au joueur plus d'espace devant lui que derrière lui.
- **FOV Dynamique :** Moduler légèrement le champ de vision (`+4° à +10°` lissés) lors des phases de sprint, dash, boost ou chute rapide.

## COMPOSITION & POST-TRAITEMENT CINÉMATOGRAPHIQUE
- **Color Grading :** Appliquer une LUT ou des réglages de balance colorimétrique cohérents avec l'émotion de la zone.
- **Vignette subtile :** Intensité faible (`0.15 à 0.30`) pour recentrer naturellement le regard sur l'action.
- **Depth of Field (DoF) :** Léger et optionnel sur les arrière-plans très lointains ou les cinématiques/menus 3D (JAMAIS de flou gênant sur la zone de gameplay).
- **Transitions :** Aucune coupure brutale entre menu, jeu et écran de fin. Utiliser des fondus rapides (`200–350 ms`) ou des travellings fluides de caméra.