# 06 — UI / UX PREMIUM (ZERO CLUTTER)

## ESTHÉTIQUE & MINIMALISME
- **Style par défaut :** Épuré, aéré, lisible au premier coup d'œil (hiérarchie claire, marges généreuses, alignements parfaits sur une grille de 8px).
- **Interdiction absolue :**
  - Jamais de thème brut du moteur (boutons gris plats, bordures par défaut).
  - Jamais d'écran saturé de chiffres, de sous-menus inutiles ou de paragraphes de texte pendant le jeu.
- **Diégétique d'abord :** Privilégier les signaux dans le monde (jauges intégrées, halos au sol, changements de couleur/état de l'objet) avant d'ajouter un widget sur le HUD.

## TYPOGRAPHIE & CONTRASTE
- Maximum **2 polices** par projet : 1 police d'impact (titres/scores) + 1 police géométrique ultra-lisible (labels/boutons).
- Contraste texte/fond conforme au ratio minimum `4.5:1` (ombre portée douce ou panneau glassmorphism/sombre subtil derrière tout texte superposé à la 3D).

## MICRO-INTERACTIONS OBLIGATOIRES
- **Chaque élément interactif** (bouton, carte, icône, onglet) DOIT réagir aux 3 états : `Hover` (légère mise à l'échelle `1.04` + surbrillance), `Pressed` (légère compression `0.96`), `Focus` (compatible clavier/manette dès le jour 1).
- **Transitions fluides :** Toutes les apparitions/disparitions de panneaux, scores et menus utilisent des *Tweens* (`120 ms à 250 ms`, courbe `Cubic` ou `Back Out`) accompagnés d'un micro-SFX discret.
- **Responsive :** Interface testée pour s'adapter proprement du 16:9 Desktop au 9:16 Mobile sans chevauchement ni débordement.