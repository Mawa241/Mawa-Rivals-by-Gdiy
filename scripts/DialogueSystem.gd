extends RefCounted
class_name DialogueSystem

# ==============================================================================
# MAWA RIVALS — 100% CONTEXTUAL EVENT DIALOGUE & SILENT REACTION ENGINE
# - ZERO random or off-topic banter: every line directly reacts to a real event
# - Full personality profiles for all 16 playable characters
# - Dedicated silent reaction mappings (pout, cry, laugh, panic, angry_steam, taunt)
# ==============================================================================

enum Emotion {
	PANIQUE,
	SURPRISE,
	COLERE,
	JOIE,
	PEUR,
	FRUSTRATION,
	FIERTE,
	AMUSEMENT,
	SUSPICION,
}

enum Intention {
	ACCUSER,
	DENONCER,
	PROVOQUER,
	SE_VANTER,
	PROTESTER,
	SE_MOQUER,
	AVERTIR,
	CELEBRER,
	SE_DEFENDRE,
}

const CAT_PANIC := "PANIC"
const CAT_SURPRISE := "SURPRISE"
const CAT_MOCKERY := "MOCKERY"
const CAT_BRAGGING := "BRAGGING"
const CAT_DENUNCIATION := "DENUNCIATION"
const CAT_ACCUSATION := "ACCUSATION"
const CAT_PROTEST := "PROTEST"
const CAT_PROVOCATION := "PROVOCATION"
const CAT_LAUGHTER := "LAUGHTER"
const CAT_SUSPICION := "SUSPICION"
const CAT_FRUSTRATION := "FRUSTRATION"
const CAT_CELEBRATION := "CELEBRATION"
const CAT_WARNING := "WARNING"
const CAT_DEFENSE := "DEFENSE"
const CAT_REACTION := "REACTION"

const CATEGORY_META: Dictionary = {
	CAT_PANIC: {"tag": "Panique", "color": Color(1.0, 0.38, 0.22), "expr": "surprised", "anim": "panic"},
	CAT_SURPRISE: {"tag": "Choc", "color": Color(1.0, 0.68, 0.16), "expr": "surprised", "anim": ""},
	CAT_MOCKERY: {"tag": "Moquerie", "color": Color(0.92, 0.42, 1.0), "expr": "smug", "anim": "taunt"},
	CAT_BRAGGING: {"tag": "Frime", "color": Color(0.24, 0.88, 1.0), "expr": "smug", "anim": "taunt"},
	CAT_DENUNCIATION: {"tag": "Dénonciation", "color": Color(1.0, 0.34, 0.20), "expr": "surprised", "anim": ""},
	CAT_ACCUSATION: {"tag": "Accusation", "color": Color(1.0, 0.28, 0.42), "expr": "angry", "anim": "angry_steam"},
	CAT_PROTEST: {"tag": "Contestation", "color": Color(1.0, 0.46, 0.24), "expr": "angry", "anim": "angry_steam"},
	CAT_PROVOCATION: {"tag": "Provocation", "color": Color(1.0, 0.62, 0.14), "expr": "smug", "anim": "taunt"},
	CAT_LAUGHTER: {"tag": "Rire", "color": Color(1.0, 0.84, 0.18), "expr": "happy", "anim": "laugh"},
	CAT_SUSPICION: {"tag": "Soupçon", "color": Color(0.32, 0.92, 0.48), "expr": "smug", "anim": ""},
	CAT_FRUSTRATION: {"tag": "Rage", "color": Color(0.98, 0.24, 0.32), "expr": "angry", "anim": "angry_steam"},
	CAT_CELEBRATION: {"tag": "Victoire", "color": Color(1.0, 0.88, 0.22), "expr": "happy", "anim": "laugh"},
	CAT_WARNING: {"tag": "Alerte", "color": Color(1.0, 0.56, 0.16), "expr": "surprised", "anim": "panic"},
	CAT_DEFENSE: {"tag": "Démenti", "color": Color(0.42, 0.82, 1.0), "expr": "surprised", "anim": ""},
	CAT_REACTION: {"tag": "Réaction", "color": Color(0.84, 0.78, 1.0), "expr": "happy", "anim": ""},
}

# Personality profiles for all 16 characters
# Archetypes: cool, fiery, sneaky, clown, grumpy, bubbly, gentleman, diva
const PERSONALITIES: Dictionary = {
	"bleu":            {"archetype": "cool",      "fav_categories": [CAT_BRAGGING, CAT_MOCKERY, CAT_PROVOCATION],  "sad_style": "pout"},
	"rouge":           {"archetype": "fiery",     "fav_categories": [CAT_PROTEST, CAT_FRUSTRATION, CAT_ACCUSATION], "sad_style": "angry_steam"},
	"vert":            {"archetype": "sneaky",    "fav_categories": [CAT_SUSPICION, CAT_DENUNCIATION, CAT_MOCKERY], "sad_style": "pout"},
	"jaune":           {"archetype": "clown",     "fav_categories": [CAT_LAUGHTER, CAT_PANIC, CAT_SURPRISE],        "sad_style": "cry"},
	"noir":            {"archetype": "cool",      "fav_categories": [CAT_BRAGGING, CAT_SUSPICION, CAT_MOCKERY],     "sad_style": "pout"},
	"blanc":           {"archetype": "cool",      "fav_categories": [CAT_BRAGGING, CAT_DEFENSE, CAT_MOCKERY],       "sad_style": "pout"},
	"orange":          {"archetype": "fiery",     "fav_categories": [CAT_PROVOCATION, CAT_CELEBRATION, CAT_PROTEST],"sad_style": "angry_steam"},
	"violet":          {"archetype": "grumpy",    "fav_categories": [CAT_FRUSTRATION, CAT_PROTEST, CAT_SUSPICION],  "sad_style": "pout"},
	"cyan":            {"archetype": "cool",      "fav_categories": [CAT_BRAGGING, CAT_WARNING, CAT_MOCKERY],       "sad_style": "panic"},
	"magenta":         {"archetype": "bubbly",    "fav_categories": [CAT_LAUGHTER, CAT_BRAGGING, CAT_SURPRISE],     "sad_style": "cry"},
	"vert_lime":       {"archetype": "fiery",     "fav_categories": [CAT_PROVOCATION, CAT_FRUSTRATION, CAT_ACCUSATION], "sad_style": "angry_steam"},
	"rose_saumon":     {"archetype": "bubbly",    "fav_categories": [CAT_MOCKERY, CAT_SUSPICION, CAT_LAUGHTER],     "sad_style": "cry"},
	"marron_chocolat": {"archetype": "gentleman", "fav_categories": [CAT_BRAGGING, CAT_SUSPICION, CAT_PROTEST],     "sad_style": "pout"},
	"gris_anthracite": {"archetype": "grumpy",    "fav_categories": [CAT_FRUSTRATION, CAT_ACCUSATION, CAT_PROTEST], "sad_style": "pout"},
	"indigo":          {"archetype": "diva",      "fav_categories": [CAT_BRAGGING, CAT_MOCKERY, CAT_CELEBRATION],   "sad_style": "pout"},
	"turquoise":       {"archetype": "clown",     "fav_categories": [CAT_LAUGHTER, CAT_MOCKERY, CAT_PROVOCATION],   "sad_style": "cry"},
}

# ==============================================================================
# 100% CONTEXTUAL EVENT LINES (1-4 punchy French words per situation & archetype)
# Keys: event_key -> role ("actor", "victim", "observer") -> archetype -> lines
# ==============================================================================
const CONTEXTUAL_LINES: Dictionary = {
	"laser_wall_block": {
		"actor": {
			"cool":      ["Mur Laser !", "Haute tension !", "Indestructible !"],
			"fiery":     ["LASER VERROUILLÉ !", "ZAP ! BLOQUÉ !", "CASSE ÇA !"],
			"sneaky":    ["Barrière laser…", "Marteau inutile…", "3 tours d'enfer."],
			"clown":     ["BZZT ! Un laser !", "Pas touche, ça pique !", "Mur néon !"],
			"grumpy":    ["Laser posé.", "Essaie de casser.", "Route grillée."],
			"bubbly":    ["Joli laser !", "BZZT, fermé !", "Trop stylé !"],
			"gentleman": ["Barrière laser.", "Haute technologie.", "Inviolable."],
			"diva":      ["Laser VIP !", "Trop brillant !", "Accès interdit !"],
		},
		"victim": {
			"cool":      ["Un Mur Laser ?!", "Mon marteau sert à rien !", "3 tours ?!"],
			"fiery":     ["UN LASER ?! GRRR !", "C'EST DE LA TRICHE !", "ZAP ?! NON !"],
			"sneaky":    ["Indestructible… grr.", "Bien joué ce laser…", "Gênant…"],
			"clown":     ["BZZT ! Ça chatouille !", "Un mur lumineux ?!", "Oh le laser !"],
			"grumpy":    ["Pfff, un laser.", "Encore 3 tours…", "Fatigant."],
			"bubbly":    ["Oh ! Un laser !", "Ça pique !", "Pas juste !"],
			"gentleman": ["Diable, un laser !", "Ingénieux…", "Quelle barrière !"],
			"diva":      ["Un laser devant MOI ?!", "Scandale néon !", "Inacceptable !"],
		},
		"observer": {
			"cool":      ["Beau laser !", "Bien bloqué.", "Haute tension !"],
			"fiery":     ["ZAP ! BIEN FAIT !", "GRILLÉ !", "MAGNIFIQUE !"],
			"sneaky":    ["Un laser… héhé.", "Bloqué 3 tours…", "Malin."],
			"clown":     ["BZZT ! Haha !", "Oh les lumières !", "Laser surprise !"],
			"grumpy":    ["Un laser de plus.", "Bien fait.", "Chaud devant."],
			"bubbly":    ["Ouh, joli laser !", "BZZT, hihi !", "Trop beau !"],
			"gentleman": ["Superbe barrière.", "Tactique brillante.", "Chapeau."],
			"diva":      ["Quelle mise en scène !", "Très futuriste !", "Bien joué !"],
		},
	},
	"wall_placed": {
		"actor": {
			"cool":      ["Mur posé !", "Accès fermé.", "Par ici, non."],
			"fiery":     ["BARRAGE !", "Mur en place !", "Personne passe !"],
			"sneaky":    ["Petit mur…", "Juste là…", "Couloir fermé."],
			"clown":     ["Coucou le mur !", "Et hop, un mur !", "Bim, fermé !"],
			"grumpy":    ["Mur posé. Bof.", "Reste là-bas.", "Passage bloqué."],
			"bubbly":    ["Joli mur !", "Fermé, hihi !", "Pas par là !"],
			"gentleman": ["Mur tactique.", "Route barrée.", "Belle défense."],
			"diva":      ["Zone VIP !", "Mur parfait !", "Accès refusé."],
		},
	},
	"wall_block": {
		"actor": {
			"cool":      ["Route barrée, {target} !", "Fais le tour, {target} (+{detour}c) !", "Joli détour de +{detour} cases !", "Désolé {target}, c'est fermé.", "Par là ? Même pas en rêve !", "Bien tenté {target}, mais non."],
			"fiery":     ["TU PASSES PAS, {target} !", "DEMI-TOUR IMMÉDIAT !", "+{detour} CASES DANS LES DENTS !", "FERMÉ À DOUBLE TOUR !", "PAS CHEZ MOI, {target} !", "BLOQUÉ NET !"],
			"sneaky":    ["Petit détour de +{detour}c…", "Calculé au millimètre, {target}.", "Bonne balade, {target}…", "Oups, j'ai fermé ton raccourci.", "Tu vas adorer ce labyrinthe.", "Par ici, ça ne passe plus…"],
			"clown":     ["Boum, un mur pour {target} !", "Prends un GPS, {target} !", "Route en travaux (+{detour}c) !", "Toc toc, c'est fermé !", "Oh le beau mur tout neuf !", "Demi-tour les vacances !"],
			"grumpy":    ["Dégage ailleurs, {target}.", "+{detour} cases. Bien fait.", "Passage fermé. Point.", "Ne passe pas par ici.", "Fais le tour et tais-toi.", "Bloqué. Suivant."],
			"bubbly":    ["Oups, un mur devant {target} !", "Fais le grand tour, hihi !", "+{detour} cases, désolée !", "Coucou le barrage !", "Pas par ce chemin-là !", "Joli mur juste pour toi !"],
			"gentleman": ["Détour de +{detour} cases, {target}.", "Échec au passage, cher ami.", "Permettez que je ferme ici.", "La voie est close, {target}.", "Un barrage des plus soignés.", "Contournement obligatoire."],
			"diva":      ["Accès VIP refusé, {target} !", "Tu ne passes pas devant moi.", "Adieu ton raccourci (+{detour}c) !", "Route privée, chéri !", "Un mur à ma hauteur !", "Contourne, merci !"],
		},
		"victim": {
			"cool":      ["Sérieux {actor}, +{detour} cases ?!", "Ok {actor}, je retiens ce mur.", "Tu crois vraiment m'arrêter ?", "Beau mur {actor}, mais je contourne.", "T'as posé ça juste pour moi ?", "Ça ne m'empêchera pas de passer."],
			"fiery":     ["{actor} !! ENLÈVE CE MUR !", "+{detour} CASES ?! TU VAS PAYER !", "OSE ENCORE ME BLOQUER {actor} !", "UN MUR PILE DEVANT MON NEZ ?!", "JE VAIS TOUT CASSER !", "GRRR ! MAUVAISE IDÉE {actor} !"],
			"sneaky":    ["Bien joué {actor}… je m'en souviendrai.", "+{detour} cases… tu me le paieras.", "Un mur calculé… intéressant.", "Tu te crois malin, {actor} ?", "J'ai déjà un autre chemin…", "Note mentale : bloquer {actor}."],
			"clown":     ["Aïe mon nez ! Merci {actor} !", "Hé ! Il était pas là ce mur !", "+{detour} cases à pied ?! Mes jambes !", "Qui a commandé un mur ici ?!", "Pas sympa {actor}, j'avais presque fini !", "Bon ben… tourisme forcé !"],
			"grumpy":    ["Pfff… merci {actor}.", "+{detour} cases de plus. Super.", "Évidemment, toujours sur moi.", "T'as rien d'autre à faire, {actor} ?", "Encore un mur. Fatigant.", "Grrr… tu me cherches."],
			"bubbly":    ["Oh non {actor}, pas ce mur !", "Méchant barrage (+{detour}c) !", "Hé, j'étais presque passée !", "Pourquoi toujours moi ?!", "Bon, je vais faire le tour !", "Tu ne perds rien pour attendre !"],
			"gentleman": ["Quel affront, {actor} !", "+{detour} cases… peu courtois !", "Un barrage fort inopportun.", "Bien joué {actor}, mais je riposterai.", "Un détour fâcheux, en effet.", "Vous jouez serré, {actor}."],
			"diva":      ["{actor} ose ME bloquer ?!", "Ce mur gâche ma vue !", "+{detour} cases ?! Scandaleux !", "Tu vas le regretter, {actor} !", "Inacceptable ce barrage !", "Personne ne ferme ma route !"],
		},
		"observer": {
			"cool":      ["Joli barrage sur {target} !", "+{detour} cases, bien vu {actor}.", "Aïe, {target} est coincé.", "C'est propre ce mur.", "Bien bloqué !", "Ça ralentit bien {target}."],
			"fiery":     ["BIEN FAIT POUR {target} !", "ENFERMEZ-LE !", "OUI {actor}, BLOQUE-LE !", "MAGNIFIQUE BARRAGE !", "BIEN JOUÉ, +{detour} CASES !", "NE LE LAISSEZ PAS PASSER !"],
			"sneaky":    ["Joli coup {actor}… ça m'arrange.", "Pendant que {target} tourne, j'avance…", "+{detour} cases… délicieux.", "Continuez à vous bloquer, héhé.", "Parfait pour moi…", "Quel beau détour."],
			"clown":     ["HAHA ! {target} dans le mur !", "Paf le mur ! +{detour} cases !", "Ouh, ça fait mal au GPS !", "Bon voyage autour du plateau !", "Bim ! Route barrée !", "10/10 le barrage !"],
			"grumpy":    ["Bien bloqué. Tant mieux.", "Au moins c'est pas sur moi.", "Un mur bien placé.", "+{detour} cases… dur.", "Chacun son tour.", "Ça me laisse du temps."],
			"bubbly":    ["Ouh là, pauvre {target} !", "Bien bloqué {actor} !", "Hihi, quel détour !", "Ça chauffe entre vous deux !", "Oh le joli mur !", "Bonne balade {target} !"],
			"gentleman": ["Superbe barrage, {actor}.", "Un coup tactique de maître.", "+{detour} cases, fort habile.", "Voilà {target} bien ralenti.", "Magnifique défense.", "Bien muré !"],
			"diva":      ["Quel drama entre vous deux !", "Adieu le raccourci de {target} !", "Bien joué {actor}, très chic.", "Pendant ce temps, j'avance !", "Quel blocage magistral !", "Fascinant duel."],
		},
	},
	"revenge_hit": {
		"actor": {
			"cool":      ["Ça, c'est pour tout à l'heure, {target} !", "On est quittes maintenant, {target}.", "Tu croyais que j'avais oublié ?", "Retour à l'envoyeur, {target} !", "La facture est réglée."],
			"fiery":     ["VENGEANCE, {target} !!", "POUR TON COUP BAS DE TOUT À L'HEURE !", "À MON TOUR DE RIRE !", "ON NE ME BLOQUE PAS IMPUNÉMENT !", "TIENS, RETOUR À L'ENVOYEUR !"],
			"sneaky":    ["Je n'oublie jamais, {target}…", "La vengeance se savoure…", "Juste retour des choses, héhé.", "Tu m'avais bloqué ? Voilà ma réponse.", "Compte réglé…"],
			"clown":     ["Haha ! Vengeance surprise, {target} !", "Bim ! Rendu avec les intérêts !", "T'avais oublié ton coup bas ?", "Chacun son tour, hihi !", "Et paf, retour de bâton !"],
			"grumpy":    ["On est quittes, {target}.", "Tu l'as bien cherché.", "C'est rendu. Point.", "Fallait pas commencer.", "Justice est faite."],
			"bubbly":    ["Tiens {target}, ça c'est pour avant !", "Vengeance toute douce, hihi !", "À moi de jouer maintenant !", "Rendu avec le sourire !", "Oups, retour à l'envoyeur !"],
			"gentleman": ["Dette honorée, cher {target}.", "La politesse exigeait une riposte.", "Juste réciprocité, {target}.", "Vous m'aviez gêné, je réplique.", "Un partout, balle au centre."],
			"diva":      ["On ne me bloque pas sans suite, {target} !", "Vengeance royale !", "Voilà le prix de ton audace !", "Toujours le dernier mot !", "Rendu au centuple !"],
		},
		"victim": {
			"cool":      ["Ok, j'avoue, je l'ai cherché.", "Rancunier, {actor} !", "Bien rendu, {actor}.", "Tu lâches rien toi !"],
			"fiery":     ["RANCUNIER !! {actor} !", "C'EST LA GUERRE TOTALE !", "OK, TU L'AURAS VOULU !", "ON RÈGLE ÇA SUR LE PLATEAU !"],
			"sneaky":    ["Touché… bien rendu {actor}.", "Tu as bonne mémoire…", "La partie devient intéressante."],
			"clown":     ["Oups ! Il est rancunier {actor} !", "Aïe ! On peut faire la paix ?", "Bon d'accord, bien joué !"],
			"grumpy":    ["Rancunier… pfff.", "C'est bon, on est quittes.", "Grrr…"],
			"bubbly":    ["Oh là là, quelle rancune !", "Aïe, j'aurais dû me méfier !", "Bien joué {actor} !"],
			"gentleman": ["Rancune tenace, {actor} !", "Riposte élégante, je l'admets.", "Bien rendu, cher rival."],
			"diva":      ["Oser se venger sur MOI ?!", "Très bien {actor}, la guerre est déclarée !", "Quelle audace !"],
		},
	},
	"last_wall": {
		"actor": {
			"cool":      ["Mon dernier mur ! À fond maintenant.", "0 mur en réserve, tout à la course !", "Le dernier mur est posé, place au sprint."],
			"fiery":     ["DERNIER MUR POSÉ ! MAINTENANT JE FONCE !", "PLUS DE MURS, QUE DE LA VITESSE !", "ALL-IN SUR LA LIGNE D'ARRIVÉE !"],
			"sneaky":    ["Dernier mur placé… il me reste le recyclage.", "Stock vide, mais bien investi.", "Mon ultime barrage…"],
			"clown":     ["Et voilà mon tout dernier mur !", "Poches vides, jambes chaudes !", "Plus de briques, on court !"],
			"grumpy":    ["Dernier mur. Enfin.", "Plus de murs, tant pis.", "Place à la course."],
			"bubbly":    ["Mon tout dernier mur !", "C'est parti pour le sprint !", "Plus de murs, on fonce !"],
			"gentleman": ["Mon ultime muraille est dressée.", "Réserve épuisée, cap sur l'arrivée.", "Dernier coup défensif."],
			"diva":      ["Mon ultime chef-d'œuvre !", "Plus de murs, place au spectacle !", "Maintenant, regardez-moi gagner !"],
		},
	},
	"arena_special_boost": {
		"actor": {
			"cool":      ["Merci le boost d'arène !", "Propulsion parfaite !", "Ça accélère sec ici !", "Quel raccourci génial !", "Vitesse éclair !"],
			"fiery":     ["TURBO ACTIVÉ !", "REGARDEZ-MOI FILER !", "PROPULSION MAXIMALE !", "PERSONNE NE ME RATTRAPE !", "BOUM, COUP D'ACCÉLÉRATEUR !"],
			"sneaky":    ["Bonus de terrain bien exploité…", "Téléportation calculée…", "Merci l'arène, héhé.", "Petit saut gratuit…"],
			"clown":     ["WOUHOU ! Ça rebondit !", "Youpi, le trampoline !", "ZOOOM ! Trop rapide !", "Encore un tour de manège !"],
			"grumpy":    ["Pratique ce truc.", "Ça fait gagner du temps.", "Pas mal, l'arène."],
			"bubbly":    ["Wouah, quel bond !", "J'adore cette case !", "Trop vite, hihi !", "Propulsée vers la victoire !"],
			"gentleman": ["Fort utile, ce mécanisme.", "Déplacement des plus rapides.", "L'arène me sourit."],
			"diva":      ["Entrée spectaculaire !", "Même l'arène m'aide !", "Quelle classe ce boost !"],
		},
	},
	"arena_special_broke": {
		"actor": {
			"cool":      ["Le mécanisme vient de lâcher !", "Dernière charge utilisée, pile à temps !", "Cassé après mon passage, parfait !", "Plus personne ne l'aura !"],
			"fiery":     ["J'AI CASSÉ LE RESSORT ! HAHA !", "DERNIÈRE CHARGE POUR MOI !", "EXPLOSÉ ! RIEN POUR VOUS !"],
			"sneaky":    ["Dernière charge siphonnée… cassé.", "Brisé juste après moi… parfait.", "Personne d'autre n'en profitera."],
			"clown":     ["Oups ! Je l'ai cassé !", "CRAC ! Plus de ressort !", "C'est pas moi, il était déjà usé !"],
			"grumpy":    ["Il a fini par casser.", "Une chose de moins.", "Usé jusqu'à la corde."],
			"bubbly":    ["Oh ! Il s'est brisé !", "Juste à temps avant qu'il casse !", "Oups, tout cassé !"],
			"gentleman": ["Épuisé après mon passage, idéal.", "La dernière charge était pour moi.", "Mécanisme hors service."],
			"diva":      ["La dernière charge m'était réservée !", "Cassé ! Personne après moi !", "Timing parfait !"],
		},
	},
	"arena_special_hazard": {
		"actor": {
			"cool":      ["Aïe ! Mauvais timing sur le geyser !", "Ça brûle ici !", "Repoussé par l'arène…"],
			"fiery":     ["MAUDIT GEYSER !!", "ÇA CHAUFFE TROP ICI !", "QUI A ALLUMÉ LA LAVE ?!"],
			"sneaky":    ["J'ai mal calculé le cycle…", "Repoussé… quel gâchis.", "Geyser pénible…"],
			"clown":     ["OUILLE ! Ça pique les pieds !", "Chaud devant, chaud derrière !", "J'ai sauté trop haut !"],
			"grumpy":    ["Geyser stupide.", "Évidemment il explose sur moi.", "Pfff…"],
			"bubbly":    ["Wouah, c'est chaud !", "Aïe, repoussée !", "Méchant volcan !"],
			"gentleman": ["Éruption fort malvenue !", "Quelle chaleur soudaine !", "L'arène est capricieuse."],
			"diva":      ["Mes chaussures ! Ce geyser !", "Inacceptable cette lave !", "L'arène m'en veut !"],
		},
	},
	"wall_eroded": {
		"observer": {
			"cool":      ["Un vieux mur vient de céder !", "La voie se rouvre !", "L'arène libère le passage !"],
			"fiery":     ["LE MUR S'EFFONDRE ! EN AVANT !", "VOIE LIBRE ! FONCEZ !", "ENFIN UNE BRÈCHE !"],
			"sneaky":    ["Un passage s'ouvre… intéressant.", "L'érosion fait mon affaire.", "Nouvelle route disponible…"],
			"clown":     ["Oh ! Le vieux mur a fondu !", "Passage secret ouvert !", "C'est reparti !"],
			"grumpy":    ["Enfin un mur qui dégage.", "Pas trop tôt.", "Le chemin s'ouvre."],
			"bubbly":    ["Chouette, le mur s'est cassé !", "Nouveau passage !", "Youpi, on avance !"],
			"gentleman": ["Le temps a raison des murailles.", "Une brèche salvatrice.", "La route se dégage."],
			"diva":      ["Même les murs s'écartent devant moi !", "Voie libre !", "Place au spectacle !"],
		},
	},
	"lead_overtake": {
		"actor": {
			"cool":      ["Pardon {target}, je prends la tête !", "Direction la 1re place ({dist}c) !", "Je passe devant, {target} !", "Devant tout le monde maintenant."],
			"fiery":     ["JE PASSE PREMIER ! REGARDE {target} !", "PLUS QUE {dist} CASES ! À MOI LA VICTOIRE !", "POUSSE-TOI {target}, JE PRENDS LA TÊTE !"],
			"sneaky":    ["Et doucement… je passe devant {target}.", "En tête sans faire de bruit ({dist}c)…", "Tu ne m'as pas vu doubler, {target} ?"],
			"clown":     ["Coucou {target}, je te double !", "Bip bip ! Premier de la course !", "Plus que {dist} cases, youhou !"],
			"grumpy":    ["Je passe devant. Enfin.", "En tête ({dist}c). Laissez-moi.", "Doublé, {target}."],
			"bubbly":    ["Youpi, je passe première !", "Coucou {target}, je te dépasse !", "Plus que {dist} cases !"],
			"gentleman": ["Permettez que je prenne la tête, {target}.", "En première position ({dist}c).", "Je prends l'avantage."],
			"diva":      ["À ma place légitime : 1re !", "Regarde mon dos, {target} !", "Plus que {dist} cases vers la gloire !"],
		},
	},
	"wall_broken": {
		"actor": {
			"cool":      ["Mur pulvérisé !", "Passage ouvert !", "Plus de mur."],
			"fiery":     ["CRAC ! BRISÉ !", "MUR EN MIETTES !", "JE PASSE !"],
			"sneaky":    ["Brèche ouverte…", "Adieu ton mur.", "Passage libre !"],
			"clown":     ["CRAC BOUM !", "Cassé en deux !", "Plus de mur !"],
			"grumpy":    ["Mur détruit.", "Enfin dégagé.", "Hors de ma route."],
			"bubbly":    ["Bim, cassé !", "Coucou la brèche !", "Fini le mur !"],
			"gentleman": ["Ouverture nette.", "Mur démoli.", "Passage dégagé."],
			"diva":      ["Rien ne m'arrête !", "Mur effacé !", "Place libre !"],
		},
		"victim": {
			"cool":      ["Mon mur !", "Vandale !", "Mon beau mur…"],
			"fiery":     ["MON MUR !!", "TU L'AS CASSÉ !", "GRRR, MON MUR !"],
			"sneaky":    ["Mon mur… grrr.", "Brèche fâcheuse…", "Dommage…"],
			"clown":     ["Oh, mon mur !", "Cassé comme biscuit !", "Aïe mon mur !"],
			"grumpy":    ["Pfff, mon mur.", "Tout ce mur…", "Agacant."],
			"bubbly":    ["Hé ! Mon mur !", "Pas mon mur !", "Méchant !"],
			"gentleman": ["Mon ouvrage !", "Quelle brute !", "Mur ruiné…"],
			"diva":      ["Mon chef-d'œuvre !", "Quelle audace !", "Inacceptable !"],
		},
	},
	"wall_recycle": {
		"actor": {
			"cool":      ["Mur récupéré.", "Recyclage malin.", "Dans ma poche."],
			"fiery":     ["Je reprends ça !", "Mur récupéré !", "Ça va resservir !"],
			"sneaky":    ["Optimisation…", "Je reprends ce mur.", "Bon recyclage."],
			"clown":     ["Hop, récupéré !", "Dans la poche !", "Recyclage !"],
			"grumpy":    ["Je le reprends.", "Autant le garder.", "Récupéré."],
			"bubbly":    ["Hop, un mur !", "Je le garde !", "Recyclé, hihi !"],
			"gentleman": ["Récupération fine.", "Mur repris.", "Prévoyant."],
			"diva":      ["Je reprends mon mur.", "Toujours prête.", "Malin, non ?"],
		},
	},
	"trap_placed": {
		"actor": {
			"cool":      ["Petit piège…", "Surprise posée.", "Chut, piège."],
			"fiery":     ["Terrain miné !", "Piège armé !", "Osez avancer !"],
			"sneaky":    ["Piège discret…", "Hé hé…", "Surprise cachée."],
			"clown":     ["Chut, un piège !", "Surprise par terre !", "Hihi, caché !"],
			"grumpy":    ["Piège posé.", "Bonne chance.", "Méfiez-vous."],
			"bubbly":    ["Cadeau caché !", "Chut, surprise !", "Piège prêt !"],
			"gentleman": ["Piège élégant.", "Terrain préparé.", "Embuscade prête."],
			"diva":      ["Piège chic !", "Regardez vos pieds.", "Surprise !"],
		},
		"observer": {
			"cool":      ["Piège repéré !", "Pas discret !", "Gaffe là-bas !"],
			"fiery":     ["UN PIÈGE ! LÂCHE !", "JE T'AI VU !", "TERRAIN MINÉ !"],
			"sneaky":    ["Case mémorisée…", "Piège là-bas…", "Très suspect."],
			"clown":     ["OH ! Un piège !", "Alerte piège !", "C'est caché là !"],
			"grumpy":    ["Un piège… pfff.", "Évitez ce coin.", "Lâche."],
			"bubbly":    ["Hé, un piège !", "Faites gaffe !", "Je l'ai vu !"],
			"gentleman": ["Piège détecté.", "Méfiance ici.", "Coup sournois."],
			"diva":      ["Piège ridicule !", "Je ne tomberai pas.", "Trop visible !"],
		},
	},
	"banana_slip": {
		"victim": {
			"cool":      ["Une banane ?!", "J'ai glissé !", "Mes lunettes !"],
			"fiery":     ["UNE BANANE ?!", "JE GLISSE ! NON !", "TRAHISON !"],
			"sneaky":    ["Pas vue venir…", "Aïe, la banane…", "3 cases arrière…"],
			"clown":     ["WHOAAA ! Banane !", "J'ai glissé !", "Ouille mes fesses !"],
			"grumpy":    ["Pfff… une banane.", "Ridicule…", "Grrr, glissade."],
			"bubbly":    ["Wouah, ça glisse !", "Oh non, banane !", "Aïe aïe !"],
			"gentleman": ["Quelle chute !", "Une banane ?!", "Peu distingué…"],
			"diva":      ["Ma coiffure !", "Une banane, sérieux ?!", "Quelle horreur !"],
		},
		"actor": {
			"cool":      ["10/10 la glissade !", "Ma banane !", "Ça glisse ?"],
			"fiery":     ["À TERRE ! HAHA !", "BOUM, BANANE !", "BIEN GLISSÉ !"],
			"sneaky":    ["En plein dedans…", "Ma banane, héhé.", "3 cases arrière !"],
			"clown":     ["WOUHOU ! Banane !", "Strike glissant !", "HAHAHA, glissé !"],
			"grumpy":    ["Ma banane. Bien.", "Regarde tes pieds.", "Mérité."],
			"bubbly":    ["Hihi, glissé !", "Bravo ma banane !", "Oups, glissade !"],
			"gentleman": ["Glissade exquise.", "Piège réussi.", "Splendide chute."],
			"diva":      ["Chute royale !", "Ma banane gagne !", "Trop drôle !"],
		},
		"observer": {
			"cool":      ["Belle glissade !", "10/10 le salto.", "Quelle chute !"],
			"fiery":     ["HAHAHA ! À terre !", "QUELLE CHUTE !", "BIEN FAIT !"],
			"sneaky":    ["Délicieuse chute…", "Magnifique glissade.", "Hihihi…"],
			"clown":     ["AHAHAHA ! Banane !", "Encore ! Encore !", "MDR la chute !"],
			"grumpy":    ["Regarde où tu vas.", "Pathétique.", "Bof, glissé."],
			"bubbly":    ["Hihi, quelle glissade !", "Aïe, ça glisse !", "Trop marrant !"],
			"gentleman": ["Quelle acrobatie !", "Chute mémorable.", "Haha, splendide."],
			"diva":      ["Zéro grâce !", "Quelle chute !", "Pathétique !"],
		},
	},
	"black_hole": {
		"victim": {
			"cool":      ["Trou Noir ?!", "Case départ ?!", "Non, mon avance !"],
			"fiery":     ["TROU NOIR ?! NON !", "RETOUR DÉPART ?!", "SORCELLERIE !"],
			"sneaky":    ["Aspiré… non…", "Tout à refaire…", "Vortex maudit…"],
			"clown":     ["ASPIRÉ !! Où suis-je ?", "Tout tourne !", "Retour début ?!"],
			"grumpy":    ["Grrr… Trou Noir.", "Retour au début…", "Quelle purge."],
			"bubbly":    ["Wouaaah, aspirée !", "Non, au départ !", "Tout tourne !"],
			"gentleman": ["Aspiré au départ !", "Quel vortex !", "Coup terrible."],
			"diva":      ["Mon avance aspirée !", "Horrible Trou Noir !", "Injuste !"],
		},
		"actor": {
			"cool":      ["Bon voyage !", "Direction départ !", "Aspiré net."],
			"fiery":     ["RETOUR DÉPART !", "ÉJECTÉ ! HAHA !", "DISPARAIS !"],
			"sneaky":    ["Avalé par le vide…", "Bon retour, héhé.", "Vortex parfait."],
			"clown":     ["ZOUUUP ! Aspiré !", "Coucou le départ !", "Chomp chomp !"],
			"grumpy":    ["Retour au début.", "Bien aspiré.", "Hors de ma vue."],
			"bubbly":    ["Bon voyage, hihi !", "Zoup, au départ !", "Bye bye !"],
			"gentleman": ["Retour à la case 0.", "Vortex magistral.", "Adieu l'avance."],
			"diva":      ["Direction le fond !", "Adieu, rival !", "Trou Noir parfait !"],
		},
		"observer": {
			"cool":      ["Ouf, aspiré !", "Direction départ !", "Dur le Trou Noir."],
			"fiery":     ["HAHAHA ! ASPIRÉ !", "AU DÉPART !", "BIEN FAIT !"],
			"sneaky":    ["Quelle chute…", "Trou Noir brutal.", "Tant mieux…"],
			"clown":     ["ZOUUUP ! Disparu !", "HAHAHA, au début !", "Waaah le trou !"],
			"grumpy":    ["Un rival de moins.", "Bien fait.", "Retour départ."],
			"bubbly":    ["Oh la vache !", "Aspiré tout cru !", "Oups, au début !"],
			"gentleman": ["Quel retournement !", "Vortex implacable.", "Impressionnant."],
			"diva":      ["Quel drama !", "Adieu son avance !", "Brutal !"],
		},
	},
	"dynamite": {
		"actor": {
			"cool":      ["Feu d'artifice !", "BOUM tactique.", "Ménage explosif."],
			"fiery":     ["KABOUM !!", "EXPLOSION !", "JE RASE TOUT !"],
			"sneaky":    ["Démolition propre.", "Grand BOUM…", "Nettoyage express."],
			"clown":     ["KABOUM !! Wouhou !", "Trop de poudre !", "BOUM ! Étincelles !"],
			"grumpy":    ["BOUM. Dégagé.", "Explosion utile.", "Faites place."],
			"bubbly":    ["Feu d'artifice !", "BOUM ! Joli !", "Kaboum, hihi !"],
			"gentleman": ["Démolition précise.", "BOUM magistral.", "Terrain dégagé."],
			"diva":      ["Entrée explosive !", "KABOUM chic !", "Place à la star !"],
		},
		"victim": {
			"cool":      ["Wouah, la dynamite !", "Ça chauffe !", "Un peu brutal !"],
			"fiery":     ["DYNAMITE ?! LÂCHE !", "TU VAS PAYER !", "AÏE ! BOUM !"],
			"sneaky":    ["Explosion imprévue…", "Aïe, soufflé…", "Plan en fumée…"],
			"clown":     ["BOUM ! Mes oreilles !", "J'ai volé !", "Ça décoiffe !"],
			"grumpy":    ["Aïe… dynamite.", "Pfff, brutal.", "Grrr, soufflé."],
			"bubbly":    ["Wouah ! Ça pique !", "Oh non, explosée !", "Aïe aïe !"],
			"gentleman": ["Quelle violence !", "Soufflé par le blast !", "Peu civilisé !"],
			"diva":      ["De la dynamite ?!", "Mon style ruiné !", "Quelle brute !"],
		},
	},
	"turret_placed": {
		"actor": {
			"cool":      ["Tourelle en ligne.", "Zone sécurisée.", "Accès interdit."],
			"fiery":     ["TOURELLE PRÊTE !", "APPROCHEZ VOIR !", "ARTILLERIE !"],
			"sneaky":    ["Sentinelle posée…", "Couloir verrouillé.", "Piège armé."],
			"clown":     ["Coucou la tourelle !", "Attention, ça mord !", "Rat-tat-tat !"],
			"grumpy":    ["Tourelle posée.", "Ne passez pas là.", "Zone fermée."],
			"bubbly":    ["Jolie tourelle !", "Garde-moi ça !", "Attention, piou !"],
			"gentleman": ["Défense déployée.", "Sentinelle active.", "Zone gardée."],
			"diva":      ["Garde du corps !", "Tourelle VIP !", "Restez loin !"],
		},
		"observer": {
			"cool":      ["Tourelle repérée !", "Zone dangereuse.", "On contourne."],
			"fiery":     ["UNE TOURELLE ?!", "FERRAILLE !", "PEUR DE MOI ?!"],
			"sneaky":    ["Couloir piégé…", "Je reste loin.", "Bien placée…"],
			"clown":     ["Alerte tourelle !", "Elle bouge !", "Je passe loin !"],
			"grumpy":    ["Super, une tourelle.", "Encore un obstacle.", "Je contourne."],
			"bubbly":    ["Oh, une tourelle !", "Trop dangereux !", "Loin de là !"],
			"gentleman": ["Artillerie en place.", "Prudence requise.", "Zone à éviter."],
			"diva":      ["Quelle ferraille !", "Je passe ailleurs.", "Ridicule !"],
		},
	},
	"turret_hit": {
		"victim": {
			"cool":      ["Aïe, la tourelle !", "Ça pique !", "Touché !"],
			"fiery":     ["CETTE FERRAILLE !", "AÏE ! DÉTRUISEZ-LA !", "GRRR, TOUCHÉ !"],
			"sneaky":    ["Portée ratée… aïe.", "Touché… grrr.", "Repoussé !"],
			"clown":     ["Aïe ouille !", "Elle tire vrai !", "Plein d'étoiles !"],
			"grumpy":    ["Aïe… maudite tourelle.", "Pfff, repoussé.", "Grrr…"],
			"bubbly":    ["Aïe ! Méchante !", "Touchée ! Ouille !", "Pas gentil !"],
			"gentleman": ["Touché par le tir !", "Coup sévère.", "Diantre !"],
			"diva":      ["Tirer sur MOI ?!", "Inadmissible !", "Aïe ! Scandale !"],
		},
		"actor": {
			"cool":      ["Rat-tat-tat !", "Zone VIP refusée.", "Cible touchée."],
			"fiery":     ["FEU À VOLONTÉ !", "REPOUSSÉ ! HAHA !", "BIM, TOUCHÉ !"],
			"sneaky":    ["Tir chirurgical…", "Cible verrouillée.", "Comme prévu."],
			"clown":     ["Rat-tat-tat ! Hihi !", "Douche d'étincelles !", "Bim bam boum !"],
			"grumpy":    ["Bien tiré.", "Reste derrière.", "Efficace."],
			"bubbly":    ["Bravo ma tourelle !", "Piou piou, touché !", "Hihi, repoussé !"],
			"gentleman": ["Tir de précision.", "Défense impeccable.", "Bien visé."],
			"diva":      ["Distance respectée !", "Touché net !", "Parfait !"],
		},
	},
	"gift_opened": {
		"actor": {
			"cool":      ["Bonus en poche !", "Merci le cadeau !", "Juste parfait."],
			"fiery":     ["À MOI LE CADEAU !", "EXCELLENT BONUS !", "TREMBLER !"],
			"sneaky":    ["Exactement ça…", "Joli cadeau, héhé.", "Intéressant…"],
			"clown":     ["Youpi, un cadeau !", "Surprise !", "Trop bien !"],
			"grumpy":    ["Enfin un bonus.", "Ça va servir.", "Pas mal."],
			"bubbly":    ["Oh, un cadeau !", "Youpiii !", "Merci beaucoup !"],
			"gentleman": ["Agréable surprise.", "Bonus bienvenu.", "Fort utile."],
			"diva":      ["Un cadeau pour moi !", "Évidemment !", "J'adore ça !"],
		},
		"observer": {
			"cool":      ["Il a un bonus !", "Méfiez-vous !", "Cadeau volé !"],
			"fiery":     ["C'ÉTAIT MON CADEAU !", "IL EST ARMÉ !", "VOLEUR !"],
			"sneaky":    ["Il cache quoi ?…", "Bonus suspect…", "Surveillez-le."],
			"clown":     ["Il a quoi ?!", "Partage un peu !", "Ouh là, un bonus !"],
			"grumpy":    ["Encore un bonus…", "Gaffe à lui.", "Pfff, chanceux."],
			"bubbly":    ["Hé, un cadeau !", "J'en voulais un !", "Attention à lui !"],
			"gentleman": ["Arme récupérée.", "Prudence, messieurs.", "Cadeau dangereux."],
			"diva":      ["C'était pour moi !", "Surveillez ce bonus !", "Jalouse ? Non."],
		},
	},
	"swap_used": {
		"actor": {
			"cool":      ["Merci la place !", "Échange de génie.", "Je prends devant."],
			"fiery":     ["TA PLACE EST À MOI !", "JE PASSE DEVANT !", "DÉGAGE !"],
			"sneaky":    ["Échange tactique…", "Merci du trajet !", "Équitable, non ?"],
			"clown":     ["Abracadabra !", "On inverse ! Hihi !", "Raccourci gratuit !"],
			"grumpy":    ["Je prends ta place.", "Merci bien.", "Plus simple."],
			"bubbly":    ["Hop, échangé !", "Coucou devant !", "Merci la place !"],
			"gentleman": ["Permettez, j'échange.", "Place fort agréable.", "Merci infiniment."],
			"diva":      ["Place VIP pour moi !", "Échange fabuleux !", "Adieu le fond !"],
		},
		"victim": {
			"cool":      ["Hé ! Ma place !", "Tout au fond ?!", "Quel hold-up !"],
			"fiery":     ["TRICHERIE ! MA PLACE !", "RENDS MA CASE !", "HAUTE TRAHISON !"],
			"sneaky":    ["Pas vu l'Échange…", "Tout mon trajet…", "Coup bas !"],
			"clown":     ["Pourquoi là-bas ?!", "Magie noire !", "Rends mes pieds !"],
			"grumpy":    ["Pfff… échangé.", "Tout à refaire.", "Grrr."],
			"bubbly":    ["Hé ! Ma place !", "Pas juste !", "Tout au fond ?!"],
			"gentleman": ["Quel retournement !", "Vol de position !", "Diable !"],
			"diva":      ["M'envoyer au fond ?!", "Quelle audace !", "Rends ma place !"],
		},
	},
	"ninja_used": {
		"actor": {
			"cool":      ["Mode fantôme.", "Furtif activé.", "Invisible."],
			"fiery":     ["DANS L'OMBRE !", "MODE NINJA !", "INTUABLE !"],
			"sneaky":    ["Fumigène… héhé.", "Ni vu ni connu.", "Furtivité totale."],
			"clown":     ["Pfiou ! Invisible !", "Coucou caché !", "Ninja !"],
			"grumpy":    ["Laissez-moi seul.", "Fumigène.", "Disparition."],
			"bubbly":    ["Pouf ! Cachée !", "Mode ninja, hihi !", "Coucou !"],
			"gentleman": ["Discrétion absolue.", "Écran de fumée.", "Furtif."],
			"diva":      ["Mystère total !", "Effet fumée chic !", "Attrapez-moi !"],
		},
		"observer": {
			"cool":      ["On te voit quand même.", "Fumigène repéré.", "Malin…"],
			"fiery":     ["FUMIGÈNE DE LÂCHE !", "MONTRE-TOI !", "NINJA ? PFF !"],
			"sneaky":    ["Passage en furtif…", "Gardez l'œil.", "Suspect…"],
			"clown":     ["Je te vois encore !", "Coucou fantôme !", "Pfiou !"],
			"grumpy":    ["Pfff, fumigène.", "On voit tes pas.", "Gadget."],
			"bubbly":    ["Oh, un fantôme !", "Où es-tu ?", "Caché, hihi !"],
			"gentleman": ["Manœuvre furtive.", "Restons vigilants.", "Astucieux."],
			"diva":      ["Fumée ? Démodé.", "On te repère !", "Bof."],
		},
	},
	"jump_over": {
		"actor": {
			"cool":      ["Pardon, je saute !", "Saut stylé !", "Par-dessus !"],
			"fiery":     ["BAISSE LA TÊTE !", "HOP, DOUBLÉ !", "TREMPLIN !"],
			"sneaky":    ["Doublé par les airs !", "Merci du tremplin.", "Hop !"],
			"clown":     ["Saute-mouton !", "Boing ! Coucou !", "Youpi, sauté !"],
			"grumpy":    ["Pousse-toi.", "Je passe au-dessus.", "Hop."],
			"bubbly":    ["Hop, par-dessus !", "Pardon, hihi !", "Boing !"],
			"gentleman": ["Pardonnez ce bond.", "Saut élégant.", "Je vous double."],
			"diva":      ["Excusez-moi, star !", "Saut gracieux !", "Doublé !"],
		},
		"victim": {
			"cool":      ["Mes lunettes !", "Hé, doucement !", "Saut osé !"],
			"fiery":     ["REVIENS ICI !", "SAUTER SUR MOI ?!", "GRRR !"],
			"sneaky":    ["Profite du saut…", "Bien joué…", "Tu verras."],
			"clown":     ["Wouah, quel saut !", "Attends-moi !", "Hé !"],
			"grumpy":    ["Fais gaffe.", "Pfff, saute-mouton.", "Grrr."],
			"bubbly":    ["Oh ! Par-dessus !", "Hé, ma tête !", "Wouah !"],
			"gentleman": ["Quelle impolitesse !", "Attention au chapeau !", "Diantre !"],
			"diva":      ["Ma coiffure !", "Oser me sauter ?!", "Quelle audace !"],
		},
	},
	"near_victory": {
		"actor": {
			"cool":      ["Presque arrivé !", "Ligne en vue !", "Dernière ligne !"],
			"fiery":     ["VICTOIRE PROCHE !", "PLUS QU'UN PAS !", "IMBATTABLE !"],
			"sneaky":    ["Presque fini…", "Échec et mat proche.", "Plus qu'un pas…"],
			"clown":     ["Presque gagné !", "J'y suis presque !", "Youpiii !"],
			"grumpy":    ["Bientôt fini.", "Ligne en vue.", "Enfin."],
			"bubbly":    ["J'arrive au bord !", "Presque gagné !", "Youpi !"],
			"gentleman": ["La ligne approche.", "Victoire imminente.", "Dernier effort."],
			"diva":      ["Le podium m'attend !", "Presque couronnée !", "Admirez !"],
		},
		"observer": {
			"cool":      ["BLOQUEZ-LE !", "Il va gagner !", "Posez un mur !"],
			"fiery":     ["STOPPEZ-LE !!", "IL TOUCHE LA LIGNE !", "TOUS SUR LUI !"],
			"sneaky":    ["Alerte rouge !", "Fermez sa route !", "Il va gagner…"],
			"clown":     ["AU SECOURS !", "Il gagne ! Vite !", "Bloquez-le !"],
			"grumpy":    ["Quelqu'un le bloque !", "Il passe !", "Mur devant lui !"],
			"bubbly":    ["Vite, bloquez-le !", "Oh non, il arrive !", "Arrêtez-le !"],
			"gentleman": ["Urgence absolue !", "Barrez-lui la route !", "Il approche !"],
			"diva":      ["Hors de question !", "Bloquez-le vite !", "Pas avant moi !"],
		},
	},
	"victory": {
		"actor": {
			"cool":      ["Victoire facile !", "Sans rival !", "C'est gagné !"],
			"fiery":     ["VICTOIRE TOTALE !", "JE DOMINE !", "BOOM ! GAGNÉ !"],
			"sneaky":    ["Échec et mat.", "Victoire calculée !", "Parfait…"],
			"clown":     ["YOUPIIII ! GAGNÉ !", "CHAMPION !", "WOUHOU !"],
			"grumpy":    ["Fini. Gagné.", "C'était logique.", "Victoire."],
			"bubbly":    ["OUIII ! Victoire !", "Trop contente !", "Gagné, hihi !"],
			"gentleman": ["Victoire méritée.", "Quelle partie !", "Triomphe !"],
			"diva":      ["Applaudissez !", "La star gagne !", "Couronne méritée !"],
		},
	},
	"turn_timeout": {
		"actor": {
			"cool":      ["Oups, le chrono !", "Temps écoulé !", "Trop juste…"],
			"fiery":     ["DÉJÀ FINI LE TEMPS ?!", "CHRONO TROP COURT !", "GRRR !"],
			"sneaky":    ["Temps écoulé…", "Trop réfléchi…", "Oups."],
			"clown":     ["Bip bip ! Trop tard !", "Oups, le temps !", "Déjà zéro ?!"],
			"grumpy":    ["Pfff, le chrono.", "Trop rapide ce tour.", "Grrr."],
			"bubbly":    ["Oups, plus de temps !", "Déjà fini ?!", "Aïe, chrono !"],
			"gentleman": ["Temps expiré !", "Pris par le temps.", "Fâcheux."],
			"diva":      ["Un chrono ? Quelle presse !", "Déjà écoulé ?!", "Trop court !"],
		},
		"observer": {
			"cool":      ["Réveille-toi !", "Chrono à zéro !", "Trop lent !"],
			"fiery":     ["BOUGE-TOI !", "TROP LENT !", "DÉPÊCHE !"],
			"sneaky":    ["Hésitation fatale…", "Chrono expiré.", "Trop lent…"],
			"clown":     ["Tic tac ! Trop tard !", "Hihi, endormi !", "Dring dring !"],
			"grumpy":    ["Enfin.", "Trop lent.", "Réveil."],
			"bubbly":    ["Tic tac, fini !", "Hihi, trop tard !", "Oups, chrono !"],
			"gentleman": ["Le temps n'attend pas.", "Trop hésitant.", "Chrono écoulé."],
			"diva":      ["On s'endort ?", "Tic tac, trop lent !", "Enfin !"],
		},
	},
	"stunned": {
		"actor": {
			"cool":      ["Aïe, étourdi…", "Tout tourne…", "Tour perdu."],
			"fiery":     ["ÉTOURDI ?! GRRR !", "MA TÊTE !", "RAGEANT !"],
			"sneaky":    ["Étourdi… fâcheux.", "Tour sauté…", "Aïe…"],
			"clown":     ["Plein d'étoiles !", "Aïe ma tête…", "Ça tourne !"],
			"grumpy":    ["Étourdi. Super.", "Ma tête…", "Pfff."],
			"bubbly":    ["Ouh là, ça tourne !", "Aïe ma tête !", "Étourdie…"],
			"gentleman": ["Légèrement sonné.", "Tour compromis.", "Aïe…"],
			"diva":      ["Étourdie ? Horreur !", "Ma pauvre tête !", "Scandale !"],
		},
	},
	"match_point": {
		"observer": {
			"cool":      ["BALLE DE MATCH ! Bloquez {actor} !", "{actor} à {dist} case(s) ! Tous dessus !", "Alerte rouge : {actor} va gagner !", "Stoppez {actor} tout de suite !", "C'est maintenant ou jamais contre {actor} !"],
			"fiery":     ["TOUT SUR {actor} ! IL VA GAGNER !", "BLOQUEZ {actor} À {dist} CASE(S) !", "PAS QUESTION QUE {actor} PASSE !", "MUR D'URGENCE DEVANT {actor} !", "ARRÊTEZ {actor} TOUT DE SUITE !"],
			"sneaky":    ["{actor} à {dist} case(s)… tous les murs sur lui !", "Alerte critique : stoppez {actor} !", "On s'unit pour freiner {actor}…", "Trop proche, {actor}… bloquez-le !", "Dernière chance de piéger {actor} !"],
			"clown":     ["OUH LÀ ! {actor} est presque arrivé !", "AU SECOURS ! {actor} à {dist} case(s) !", "Jetez tout sur {actor} ! Vite !", "Balle de match pour {actor} ! Panique !", "Mais arrêtez-le, {actor} fonce !"],
			"grumpy":    ["{actor} à {dist} case(s)… bloquez-le.", "Ne laissez pas {actor} finir.", "Faites quelque chose contre {actor}.", "Trop près de la ligne, {actor}.", "Mettez un mur à {actor}."],
			"bubbly":    ["Oh non ! {actor} est à {dist} case(s) !", "Vite vite, bloquez {actor} !", "Alerte ! {actor} touche au but !", "On ne laisse pas {actor} gagner !", "Stop {actor} ! Pas si vite !"],
			"gentleman": ["Balle de match : freinons {actor} !", "{actor} n'est plus qu'à {dist} case(s) !", "Union tactique contre {actor} !", "Intervention urgente face à {actor} !", "Empêchons {actor} de conclure !"],
			"diva":      ["Hors de question que {actor} gagne !", "Bloquez {actor} sur-le-champ !", "{actor} à {dist} case(s) ? Intolérable !", "La vedette c'est moi, stoppez {actor} !", "Un mur devant {actor}, vite !"],
		},
		"actor": {
			"cool":      ["Balle de match… je vois déjà la coupe.", "Plus que {dist} case(s), tentez votre chance.", "Essayez toujours de m'arrêter.", "La ligne d'arrivée m'appelle !", "Dernière ligne droite, zéro stress."],
			"fiery":     ["PLUS QUE {dist} CASE(S) ! PERSONNE M'ARRÊTE !", "LA VICTOIRE EST À MOI !", "BALLE DE MATCH ! TREMBLER !", "RIEN NE PEUT STOPPER LE ROI !", "JE FONCE VERS LA COUPE !"],
			"sneaky":    ["À {dist} case(s)… échec et mat imminent.", "Votre panique est délicieuse…", "Trop tard pour me bloquer…", "Un pas de plus et c'est plié…", "Tout était prévu depuis le début."],
			"clown":     ["Youhou ! Plus que {dist} case(s) !", "Coucou la ligne d'arrivée !", "Tapez pas trop fort, j'arrive !", "Balle de match ! Trop drôle !", "Je vois déjà les confettis !"],
			"grumpy":    ["Plus que {dist} case(s). Laissez passer.", "J'en finis maintenant.", "Poussez-vous, j'arrive.", "Bientôt terminé.", "Encore un effort."],
			"bubbly":    ["Youpi ! Plus que {dist} case(s) !", "J'y suis presque ! Trop excitant !", "La ligne brille juste devant moi !", "Balle de match ! Allez !", "Encore un tout petit pas !"],
			"gentleman": ["Balle de match, chers rivaux.", "Plus que {dist} case(s) vers le triomphe.", "L'élégance s'apprête à vaincre.", "Permettez que je conclue.", "Un final digne d'un grand maître."],
			"diva":      ["Préparez le tapis rouge, {dist} case(s) !", "Balle de match pour la star !", "Admirez cette fin magistrale !", "Bientôt sur le podium !", "Personne ne peut gâcher mon final !"],
		},
	},
	"ally_assist": {
		"actor": {
			"cool":      ["Voie libre {target}, fonce !", "Je couvre tes arrières, {target} !", "Duo imbattable avec {target} !", "Bien joué partenaire, à toi de conclure !", "L'équipe gère ce plateau !"],
			"fiery":     ["FONCE {target} ! JE BLOQUE TOUT !", "EN AVANT PARTENAIRE ! ON ÉCRASE TOUT !", "BIEN JOUÉ {target} ! FINIS-LES !", "PERSONNE TOUCHE À MON ALLIÉ !", "TRAVAIL D'ÉQUIPE ROYAL !"],
			"sneaky":    ["Passage sécurisé pour {target}…", "Combo d'équipe parfait, {target}.", "Je piège pendant que tu files, {target}.", "Duo chirurgical… héhé.", "Fonce, je m'occupe des rivaux."],
			"clown":     ["Allez {target}, t'es le meilleur !", "Super équipe ! Vas-y fonce !", "High five {target} ! On gère !", "Je les ralentis, toi tu gagnes !", "Meilleur duo de l'arène !"],
			"grumpy":    ["Fonce {target}, je bloque.", "Bonne action, partenaire.", "Ne gâche pas mon mur, {target}.", "On finit vite cette partie.", "Duo efficace."],
			"bubbly":    ["Allez {target} ! On va gagner !", "Trop fort notre duo !", "Je te couvre, fonce vers la ligne !", "Super équipe {target} !", "Ensemble on est invincibles !"],
			"gentleman": ["La voie est vôtre, cher {target}.", "Quelle synergie remarquable !", "Je contiens l'adversaire pour vous.", "Un jeu d'équipe exemplaire !", "À vous l'honneur de conclure !"],
			"diva":      ["Fonce {target}, on brille ensemble !", "Quel duo de stars !", "Je m'occupe des jaloux, file !", "Le meilleur duo du stade !", "Victoire en équipe garantie !"],
		},
	},
	"alliance_betrayal": {
		"victim": {
			"cool":      ["TRAÎTRE !", "Bloque le premier !", "Sérieux ? Moi ?!"],
			"fiery":     ["TRAHISON !!", "BLOQUE LE LEADER !", "COMPLOT !"],
			"sneaky":    ["Belle trahison…", "Mauvaise cible !", "Coup de couteau…"],
			"clown":     ["TRAÎTRE ! Pas moi !", "C'est pas du jeu !", "Bloque le premier !"],
			"grumpy":    ["Traître.", "Mauvaise cible.", "Pfff, complot."],
			"bubbly":    ["Traître ! Méchant !", "Pourquoi moi ?!", "Pas gentil !"],
			"gentleman": ["Quelle trahison !", "Visez le meneur !", "Perfide !"],
			"diva":      ["Trahison pure !", "Oser me viser moi ?!", "Traître !"],
		},
		"actor": {
			"cool":      ["Rien de personnel.", "Chacun pour soi.", "Oups."],
			"fiery":     ["CHACUN POUR SOI !", "PERSONNE PASSE !", "HAHA !"],
			"sneaky":    ["Pardon… héhé.", "Stratégie pure.", "Rien de personnel."],
			"clown":     ["Oups ! Hihi !", "C'est le jeu !", "Pardon !"],
			"grumpy":    ["Chacun sa route.", "Pas d'alliance.", "Tant pis."],
			"bubbly":    ["Oups, pardon !", "Chacun pour soi !", "Hihi !"],
			"gentleman": ["Les affaires, cher ami.", "Rien de personnel.", "Stratégie."],
			"diva":      ["Une seule gagnante !", "Désolée, chéri !", "Rien de personnel."],
		},
	},
}

var _recent_lines_by_char: Dictionary = {}
var _used_templates_by_pool: Dictionary = {}
var _last_pool_idx: Dictionary = {}
var _recent_speakers: Array[int] = []
var _speak_counts: Dictionary = {}

func reset_match_memory() -> void:
	_recent_lines_by_char.clear()
	_used_templates_by_pool.clear()
	_last_pool_idx.clear()
	_recent_speakers.clear()
	_speak_counts.clear()

func get_archetype(char_id: String) -> String:
	var pers: Dictionary = PERSONALITIES.get(char_id, {})
	return str(pers.get("archetype", "cool"))

func get_sad_style(char_id: String) -> String:
	var pers: Dictionary = PERSONALITIES.get(char_id, {})
	return str(pers.get("sad_style", "pout"))

func normalize_event_key(event_key: String) -> String:
	match event_key:
		"wall_blocked_me":
			return "wall_block"
		"hammer_smash":
			return "wall_broken"
		"trap_hit_banana":
			return "banana_slip"
		"trap_hit_blackhole":
			return "black_hole"
		"dynamite_hit":
			return "dynamite"
		"gift_steal", "snitch_item":
			return "gift_opened"
		"near_win":
			return "near_victory"
		"trap_triggered":
			return "banana_slip"
		_:
			return event_key

func _interpolate_context(raw: String, vars: Dictionary) -> String:
	var out := raw
	for k in vars:
		out = out.replace("{%s}" % str(k), str(vars[k]))
	out = out.replace("{target}", "rival")
	out = out.replace("{actor}", "toi")
	out = out.replace("{detour}", "2")
	out = out.replace("{dist}", "2")
	out = out.replace("{power}", "un bonus")
	return out

func pick_contextual_line(event_key: String, role: String, char_id: String, vars: Dictionary = {}) -> String:
	var norm_key := normalize_event_key(event_key)
	if not CONTEXTUAL_LINES.has(norm_key):
		return ""
	var roles_dict: Dictionary = CONTEXTUAL_LINES[norm_key]
	if not roles_dict.has(role):
		return ""
	var arch_dict: Dictionary = roles_dict[role]
	var arch := get_archetype(char_id)
	var pool: Array = arch_dict.get(arch, arch_dict.get("cool", []))
	if pool.is_empty():
		return ""

	var recent: Array = _recent_lines_by_char.get(char_id, [])
	var pool_key := "%s_%s_%s" % [char_id, norm_key, role]
	var used_in_pool: Array = _used_templates_by_pool.get(pool_key, [])
	var last_idx: int = int(_last_pool_idx.get(pool_key, -1))

	# Priority 1: Unused in this pool AND not in recent character memory AND != last_idx
	var valid_indices: Array[int] = []
	for i in range(pool.size()):
		var raw_cand := str(pool[i])
		if i != last_idx and not (i in used_in_pool) and not (raw_cand in recent):
			valid_indices.append(i)
	# Priority 2: If all templates in this pool have been used once, reset pool history while still forbidding immediate repeat!
	if valid_indices.is_empty():
		used_in_pool.clear()
		for i in range(pool.size()):
			var raw_cand := str(pool[i])
			if i != last_idx and not (raw_cand in recent):
				valid_indices.append(i)
	if valid_indices.is_empty():
		for i in range(pool.size()):
			if i != last_idx:
				valid_indices.append(i)
	if valid_indices.is_empty():
		valid_indices.append(0)

	var chosen_idx: int = valid_indices[randi() % valid_indices.size()]
	_last_pool_idx[pool_key] = chosen_idx
	used_in_pool.append(chosen_idx)
	_used_templates_by_pool[pool_key] = used_in_pool
	var raw_chosen := str(pool[chosen_idx])

	recent.append(raw_chosen)
	if recent.size() > 14:
		recent.pop_front()
	_recent_lines_by_char[char_id] = recent
	return _interpolate_context(raw_chosen, vars)

func get_silent_reaction_for_event(event_key: String, role: String, char_id: String) -> Dictionary:
	var norm_key := normalize_event_key(event_key)
	var sad := get_sad_style(char_id)
	match norm_key:
		"wall_block", "laser_wall_block", "alliance_betrayal":
			if role == "victim":
				if sad == "cry":
					return {"expr": "cry", "anim": "cry"}
				elif sad == "angry_steam":
					return {"expr": "angry", "anim": "angry_steam"}
				return {"expr": "pout", "anim": "pout"}
			elif role == "actor":
				return {"expr": "smug", "anim": "taunt"}
			else:
				return {"expr": "happy", "anim": "laugh"}
		"banana_slip", "black_hole", "turret_hit", "dynamite":
			if role == "victim":
				if randf() < 0.50 or sad == "cry":
					return {"expr": "cry", "anim": "cry"}
				elif sad == "pout":
					return {"expr": "pout", "anim": "pout"}
				return {"expr": "angry", "anim": "angry_steam"}
			elif role == "actor":
				return {"expr": "happy", "anim": "laugh"}
			else:
				return {"expr": "happy", "anim": "laugh"}
		"wall_broken":
			if role == "victim":
				return {"expr": "pout" if sad == "pout" else "angry", "anim": sad}
			return {"expr": "smug", "anim": "taunt"}
		"gift_opened":
			if role == "actor":
				return {"expr": "happy", "anim": "laugh"}
			return {"expr": "pout" if sad == "pout" else "surprised", "anim": "pout" if sad == "pout" else ""}
		"near_victory":
			if role == "actor":
				return {"expr": "smug", "anim": "taunt"}
			return {"expr": "surprised", "anim": "panic"}
		"turn_timeout", "stunned":
			if role == "actor":
				return {"expr": "cry" if sad == "cry" else "pout", "anim": "cry" if sad == "cry" else "pout"}
			return {"expr": "happy", "anim": "laugh"}
		"trap_placed", "turret_placed", "wall_placed", "wall_recycle", "ninja_used", "jump_over", "swap_used":
			if role == "victim":
				return {"expr": "pout" if sad == "pout" else "surprised", "anim": "pout" if sad == "pout" else "panic"}
			elif role == "actor":
				return {"expr": "smug", "anim": "taunt"}
			return {"expr": "surprised", "anim": ""}
		_:
			return {"expr": "", "anim": ""}

func record_speaker(player_id: int) -> void:
	_recent_speakers.append(player_id)
	if _recent_speakers.size() > 4:
		_recent_speakers.pop_front()
	_speak_counts[player_id] = int(_speak_counts.get(player_id, 0)) + 1

func pick_balanced_speaker(candidates: Array, players: Array, preferred_archetypes: Array = []) -> int:
	if candidates.is_empty():
		return -1
	if candidates.size() == 1:
		return int(candidates[0])

	var last_speaker := _recent_speakers[_recent_speakers.size() - 1] if not _recent_speakers.is_empty() else -1
	var best_id := int(candidates[0])
	var best_score := -9999.0

	for raw_pid in candidates:
		var pid: int = int(raw_pid)
		var score := randf_range(0.0, 2.0)
		if pid == last_speaker:
			score -= 4.5
		for idx in range(_recent_speakers.size()):
			if _recent_speakers[idx] == pid:
				score -= (0.9 + float(idx) * 0.4)
		score -= float(int(_speak_counts.get(pid, 0))) * 0.35
		if not preferred_archetypes.is_empty() and pid >= 0 and pid < players.size():
			var arch := get_archetype(str(players[pid].get("char_id", "bleu")))
			if arch in preferred_archetypes:
				score += 1.2
		if score > best_score:
			best_score = score
			best_id = pid
	return best_id

func _get_other_ids(players: Array, exclude_ids: Array) -> Array[int]:
	var res: Array[int] = []
	for pl in players:
		if bool(pl.get("finished", false)):
			continue # Finished players stay QUIET so they never pollute active match dialogue!
		var pid: int = int(pl["id"])
		if not (pid in exclude_ids):
			res.append(pid)
	return res

func _char_of(players: Array, pid: int) -> String:
	if pid >= 0 and pid < players.size():
		return str(players[pid].get("char_id", "bleu"))
	return "bleu"

func _make_contextual_entry(
	event_key: String,
	role: String,
	player_id: int,
	char_id: String,
	category: String,
	override_expr: String = "",
	override_anim: String = "",
	vars: Dictionary = {}
) -> Dictionary:
	var text := pick_contextual_line(event_key, role, char_id, vars)
	if text.is_empty():
		return {}
	var meta: Dictionary = CATEGORY_META.get(category, CATEGORY_META[CAT_REACTION])
	var expr := override_expr if not override_expr.is_empty() else str(meta["expr"])
	var anim := override_anim if not override_anim.is_empty() else str(meta["anim"])
	return {
		"player_id": player_id,
		"role": role,
		"text": text,
		"category": category,
		"tag": str(meta["tag"]),
		"tag_color": meta["color"],
		"expr": expr,
		"anim_action": anim,
	}

# ==============================================================================
# STRICTLY CONTEXTUAL EVENT SCENES (NO GENERIC FALLBACK, NO RANDOM BANTER!)
# ==============================================================================

func build_event_scene(
	event_key: String,
	actor_id: int,
	target_id: int,
	players: Array,
	context: Dictionary = {}
) -> Array[Dictionary]:
	var norm_key := normalize_event_key(event_key)
	if not CONTEXTUAL_LINES.has(norm_key):
		return []

	var scene: Array[Dictionary] = []
	var has_actor := actor_id >= 0 and actor_id < players.size() and (norm_key == "victory" or not bool(players[actor_id].get("finished", false)))
	var has_target := target_id >= 0 and target_id < players.size() and target_id != actor_id and not bool(players[target_id].get("finished", false))
	var vars := {
		"actor": str(players[actor_id].get("name", "Rival")) if (actor_id >= 0 and actor_id < players.size()) else "Rival",
		"target": str(players[target_id].get("name", "Rival")) if (target_id >= 0 and target_id < players.size()) else "ce rival",
		"detour": str(maxi(1, int(context.get("detour", 2)))),
		"dist": str(maxi(1, int(context.get("dist", context.get("leader_dist", 2))))),
		"power": str(context.get("power_name", "un bonus")),
	}
	var exclude: Array[int] = []
	if has_actor:
		exclude.append(actor_id)
	if has_target:
		exclude.append(target_id)
	var bystanders := _get_other_ids(players, exclude)

	match norm_key:
		"banana_slip", "black_hole", "turret_hit", "dynamite":
			if has_target:
				var v_expr := "dizzy" if norm_key != "black_hole" else "surprised"
				var e := _make_contextual_entry(norm_key, "victim", target_id, _char_of(players, target_id), CAT_PANIC, v_expr, "", vars)
				if not e.is_empty():
					scene.append(e)
			if has_actor:
				var e := _make_contextual_entry(norm_key, "actor", actor_id, _char_of(players, actor_id), CAT_MOCKERY, "smug", "taunt", vars)
				if not e.is_empty():
					scene.append(e)
			if not bystanders.is_empty() and norm_key in ["banana_slip", "black_hole"]:
				var obs_id := pick_balanced_speaker(bystanders, players, ["clown", "bubbly", "sneaky"])
				var e := _make_contextual_entry(norm_key, "observer", obs_id, _char_of(players, obs_id), CAT_LAUGHTER, "happy", "laugh", vars)
				if not e.is_empty():
					scene.append(e)

		"wall_block", "laser_wall_block", "revenge_hit":
			if has_actor and norm_key == "revenge_hit":
				var e_rev := _make_contextual_entry(norm_key, "actor", actor_id, _char_of(players, actor_id), CAT_MOCKERY, "smug", "taunt", vars)
				if not e_rev.is_empty():
					scene.append(e_rev)
			if has_target:
				var t_cid := _char_of(players, target_id)
				var t_sad := get_sad_style(t_cid)
				var t_expr := "pout" if t_sad == "pout" else "angry"
				var e := _make_contextual_entry(norm_key, "victim", target_id, t_cid, CAT_PROTEST, t_expr, t_sad, vars)
				if not e.is_empty():
					scene.append(e)
			if has_actor and norm_key != "revenge_hit":
				var e := _make_contextual_entry(norm_key, "actor", actor_id, _char_of(players, actor_id), CAT_BRAGGING, "smug", "taunt", vars)
				if not e.is_empty():
					scene.append(e)
			if not bystanders.is_empty() and norm_key != "revenge_hit":
				var obs_id := pick_balanced_speaker(bystanders, players, ["clown", "sneaky", "diva"])
				var e := _make_contextual_entry(norm_key, "observer", obs_id, _char_of(players, obs_id), CAT_MOCKERY, "happy", "laugh", vars)
				if not e.is_empty():
					scene.append(e)

		"last_wall", "arena_special_boost", "arena_special_broke", "arena_special_hazard", "lead_overtake":
			if has_actor:
				var cat_sp := CAT_FRUSTRATION if norm_key == "arena_special_hazard" else CAT_BRAGGING
				var expr_sp := "surprised" if norm_key == "arena_special_hazard" else "happy"
				var anim_sp := "panic" if norm_key == "arena_special_hazard" else "taunt"
				var e := _make_contextual_entry(norm_key, "actor", actor_id, _char_of(players, actor_id), cat_sp, expr_sp, anim_sp, vars)
				if not e.is_empty():
					scene.append(e)

		"wall_eroded":
			var pool_e := _get_other_ids(players, [])
			if not pool_e.is_empty():
				var obs_id := pick_balanced_speaker(pool_e, players, ["cool", "fiery", "clown"])
				var e := _make_contextual_entry(norm_key, "observer", obs_id, _char_of(players, obs_id), CAT_SURPRISE, "happy", "", vars)
				if not e.is_empty():
					scene.append(e)

		"wall_placed", "wall_recycle":
			if has_actor:
				var e := _make_contextual_entry(norm_key, "actor", actor_id, _char_of(players, actor_id), CAT_BRAGGING, "smug", "", vars)
				if not e.is_empty():
					scene.append(e)

		"wall_broken":
			if has_actor:
				var e := _make_contextual_entry(norm_key, "actor", actor_id, _char_of(players, actor_id), CAT_BRAGGING, "smug", "taunt")
				if not e.is_empty():
					scene.append(e)
			if has_target:
				var t_cid := _char_of(players, target_id)
				var t_sad := get_sad_style(t_cid)
				var e := _make_contextual_entry(norm_key, "victim", target_id, t_cid, CAT_PROTEST, "pout" if t_sad == "pout" else "angry", t_sad)
				if not e.is_empty():
					scene.append(e)

		"trap_placed", "turret_placed", "ninja_used":
			if has_actor:
				var e := _make_contextual_entry(norm_key, "actor", actor_id, _char_of(players, actor_id), CAT_REACTION, "smug", "")
				if not e.is_empty():
					scene.append(e)
			var obs_pool: Array[int] = []
			if not bystanders.is_empty():
				obs_pool = bystanders
			elif has_target:
				obs_pool = [target_id]
			if not obs_pool.is_empty():
				var obs_id := pick_balanced_speaker(obs_pool, players, ["sneaky", "cool", "fiery"])
				var e := _make_contextual_entry(norm_key, "observer", obs_id, _char_of(players, obs_id), CAT_SUSPICION, "surprised", "")
				if not e.is_empty():
					scene.append(e)

		"gift_opened":
			if has_actor:
				var e := _make_contextual_entry(norm_key, "actor", actor_id, _char_of(players, actor_id), CAT_BRAGGING, "happy", "laugh")
				if not e.is_empty():
					scene.append(e)
			var obs_pool: Array[int] = []
			if has_target:
				obs_pool = [target_id]
			else:
				obs_pool = bystanders
			if not obs_pool.is_empty():
				var obs_id := pick_balanced_speaker(obs_pool, players, ["fiery", "sneaky", "grumpy"])
				var e := _make_contextual_entry(norm_key, "observer", obs_id, _char_of(players, obs_id), CAT_DENUNCIATION, "surprised", "")
				if not e.is_empty():
					scene.append(e)

		"swap_used", "jump_over":
			if has_actor:
				var e := _make_contextual_entry(norm_key, "actor", actor_id, _char_of(players, actor_id), CAT_BRAGGING, "smug", "taunt")
				if not e.is_empty():
					scene.append(e)
			if has_target:
				var e := _make_contextual_entry(norm_key, "victim", target_id, _char_of(players, target_id), CAT_SURPRISE, "surprised", "panic")
				if not e.is_empty():
					scene.append(e)

		"near_victory", "match_point":
			var rivals: Array[int] = []
			if has_actor:
				rivals = _get_other_ids(players, [actor_id])
			if not rivals.is_empty():
				var w_id := pick_balanced_speaker(rivals, players, ["fiery", "cool", "clown"])
				var e := _make_contextual_entry(norm_key, "observer", w_id, _char_of(players, w_id), CAT_WARNING, "surprised", "panic", vars)
				if not e.is_empty():
					scene.append(e)
			if has_actor:
				var e := _make_contextual_entry(norm_key, "actor", actor_id, _char_of(players, actor_id), CAT_CELEBRATION, "smug", "taunt", vars)
				if not e.is_empty():
					scene.append(e)

		"ally_assist":
			if has_actor:
				var e := _make_contextual_entry(norm_key, "actor", actor_id, _char_of(players, actor_id), CAT_CELEBRATION, "happy", "taunt", vars)
				if not e.is_empty():
					scene.append(e)

		"victory":
			if has_actor:
				var e := _make_contextual_entry(norm_key, "actor", actor_id, _char_of(players, actor_id), CAT_CELEBRATION, "happy", "laugh")
				if not e.is_empty():
					scene.append(e)

		"turn_timeout":
			if has_actor:
				var a_cid := _char_of(players, actor_id)
				var a_sad := get_sad_style(a_cid)
				var e := _make_contextual_entry(norm_key, "actor", actor_id, a_cid, CAT_FRUSTRATION, "pout" if a_sad == "pout" else "surprised", a_sad)
				if not e.is_empty():
					scene.append(e)
			if not bystanders.is_empty():
				var obs_id := pick_balanced_speaker(bystanders, players, ["clown", "diva", "cool"])
				var e := _make_contextual_entry(norm_key, "observer", obs_id, _char_of(players, obs_id), CAT_MOCKERY, "happy", "laugh")
				if not e.is_empty():
					scene.append(e)

		"stunned":
			if has_actor:
				var e := _make_contextual_entry(norm_key, "actor", actor_id, _char_of(players, actor_id), CAT_FRUSTRATION, "dizzy", "")
				if not e.is_empty():
					scene.append(e)

		"alliance_betrayal":
			if has_target:
				var e := _make_contextual_entry(norm_key, "victim", target_id, _char_of(players, target_id), CAT_ACCUSATION, "angry", "angry_steam")
				if not e.is_empty():
					scene.append(e)
			if has_actor:
				var e := _make_contextual_entry(norm_key, "actor", actor_id, _char_of(players, actor_id), CAT_MOCKERY, "smug", "taunt")
				if not e.is_empty():
					scene.append(e)

	return scene

# Contextual emote reply (ONLY when the human player explicitly triggers an Emote)
func build_emote_reply(speaker_id: int, em_expr: String, players: Array) -> Dictionary:
	var others := _get_other_ids(players, [speaker_id])
	if others.is_empty():
		return {}
	var rid := pick_balanced_speaker(others, players, ["cool", "fiery", "clown", "diva"])
	var r_cid := _char_of(players, rid)
	var arch := get_archetype(r_cid)
	var pool: Array = []
	if em_expr in ["happy", "smug"]:
		match arch:
			"fiery": pool = ["RIGOLE PAS !", "TU VAS VOIR !"]
			"grumpy": pool = ["Pfff…", "Calme-toi."]
			"clown", "bubbly": pool = ["Hahaha !", "Même pas peur !"]
			_: pool = ["On verra bien !", "Pas si vite !"]
	else:
		match arch:
			"fiery": pool = ["VIENS ICI !", "PAS PEUR !"]
			"clown", "bubbly": pool = ["Hihi, calme-toi !", "Ouh là !"]
			_: pool = ["Du calme !", "Intéressant…"]
	var txt := str(pool[randi() % pool.size()])
	var expr := "angry" if arch == "fiery" else ("pout" if arch == "grumpy" else "smug")
	return {
		"player_id": rid,
		"role": "observer",
		"text": txt,
		"category": CAT_REACTION,
		"tag": "Réplique",
		"tag_color": Color(0.84, 0.78, 1.0),
		"expr": expr,
		"anim_action": "angry_steam" if expr == "angry" else ("pout" if expr == "pout" else "taunt"),
	}
