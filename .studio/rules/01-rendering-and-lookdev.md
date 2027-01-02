# 01 — RENDU, ÉCLAIRAGE & SHADERS (AUTO-LOOKDEV)

## SOCLE OBLIGATOIRE SUR TOUTE SCÈNE 3D (NE JAMAIS OMETTRE)
Toute scène 3D DOIT embarquer un `WorldEnvironment` / Post-Process Stack configuré dès l'initialisation avec :
1. **Tone Mapping :** `ACES Filmic` ou `AgX` OBLIGATOIRE. Interdiction absolue du mode `Linear` ou `Reinhard` brut.
2. **Soft Directional Shadows :** Lumière principale (Soleil/Key Light) avec ombres douces filtrées (PCF/PCSS), biais calibré pour zéro *shadow acne* et zéro *peter-panning*.
3. **Ambient Occlusion (SSAO / GTAO) :** Activé par défaut pour ancrer les objets au sol et marquer les creux.
4. **Fresnel Rim Light :** Liseré lumineux subtil sur les personnages, ennemis et objets interactifs pour les détacher instantanément de l'arrière-plan.
5. **Emissive Bloom :** Activé avec un seuil (`threshold > 1.0`) pour que seuls les matériaux HDR émissifs (projectiles, néons, feux, pickups) rayonnent, sans jamais laver l'image.

## PIPELINE MATÉRIAUX PBR STRICT (ZÉRO SURFACE PLATE)
- Tout matériau 3D DOIT posséder au minimum : `Albedo` + `Roughness Map` + `Normal Map`.
- **Contraste de matière obligatoire :** Séparer rigoureusement les valeurs de `Roughness` (métaux/eau : `0.08–0.30` ; bois/tissu/pierre/peau : `0.55–0.92`).
- **Procedural Noise :** Si aucune texture peinte/scannée n'existe, injecter OBLIGATOIREMENT un bruit procédural (Perlin/Simplex/Voronoi) dans le shader pour casser l'uniformité de l'albedo et de la roughness (sable, sol, murs, roches, herbe).

## EFFETS CONTEXTUELS AUTOMATIQUES
- **Tissus, voiles, feuillages, peau, cire :** Activer `Subsurface Scattering` (SSS) ou transmission lumineuse.
- **Scènes extérieures / grandes arènes :** Activer `Volumetric Fog` ou brouillard atmosphérique de profondeur (léger, teinté selon la lumière du ciel) pour séparer premier plan, plan moyen et horizon.
- **Dès qu'un plan d'eau est présent :** Appliquer OBLIGATOIREMENT un shader d'eau dédié combinant `Planar Reflection` (ou SSR/Cubemap haute qualité selon le budget GPU), distorsion de normales animée et `Water Caustics` projetées sur les fonds peu profonds.

## ADAPTATION MULTI-STYLES (MATRICE DE SURCHARGE)
- **`REALISTIC_PBR` :** Appliquer les 12 clés intégralement (Noise, Normal, Roughness, SSAO, Soft Shadows, SSS, Planar Reflections, Caustics, Fresnel, Volumetric Fog, Emissive Bloom, ACES).
- **`STYLIZED_PREMIUM` :** Conserver ACES, Soft Shadows, SSAO, Roughness différenciée, Fresnel Rim Light et Emissive Bloom. Remplacer le bruit réaliste haute fréquence par des gradients propres et des textures stylisées. Ombres teintées (bleu/violet/chaud selon l'ambiance) — JAMAIS noires.
- **`CEL_SHADED` :** Remplacer le PBR standard par un Toon Shader à paliers de lumière nets + Outlines dynamiques (épaisseur compensée par la distance) + spéculaire stylisé + Fresnel marqué + ACES.
- **`2D_OR_HD2D` :** Pixel-grid strict (zéro *mixels*, zéro rotation non-entière sur pixel art pur), parallaxe minimum sur 3 plans, éclairage 2D avec `Normal Maps` sur sprites, ombres portées au sol obligatoires et Bloom sélectif.