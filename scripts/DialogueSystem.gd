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
			"cool":      ["Route barrée, {target} !", "Fais le tour (+{detour}c) !", "Joli détour, {target} !", "C'est fermé ici !", "Par là ? Jamais !", "Bien tenté, mais non !"],
			"fiery":     ["TU PASSES PAS, {target} !", "DEMI-TOUR IMMÉDIAT !", "+{detour} CASES DANS LES DENTS !", "FERMÉ À DOUBLE TOUR !", "PAS CHEZ MOI !", "BLOQUÉ NET !"],
			"sneaky":    ["Petit détour (+{detour}c)…", "Calculé pile poil !", "Bonne balade, {target}…", "Adieu ton raccourci !", "Beau labyrinthe, non ?", "Par ici, c'est clos…"],
			"clown":     ["Boum, un mur !", "Prends un GPS !", "Travaux (+{detour}c) !", "Toc toc, c'est fermé !", "Joli mur tout neuf !", "Demi-tour surprise !"],
			"grumpy":    ["Passe ailleurs, {target}.", "+{detour} cases. Bien fait.", "Fermé. Point.", "Pas par ici.", "Fais le tour.", "Bloqué. Suivant."],
			"bubbly":    ["Oups, un mur !", "Fais le grand tour !", "+{detour}c, désolée !", "Coucou le barrage !", "Pas par là, hihi !", "Cadeau mur !"],
			"gentleman": ["Détour de +{detour}c, ami.", "Passage clos !", "Permettez ce mur.", "Voie fermée !", "Barrage soigné.", "Contournement requis."],
			"diva":      ["Accès VIP refusé !", "Pas devant moi !", "Adieu raccourci !", "Route privée !", "Mur royal !", "Contourne, merci !"],
		},
		"victim": {
			"cool":      ["Sérieux, +{detour} cases ?!", "Je retiens ce mur !", "Tu ne m'arrêtes pas !", "Beau mur, je contourne.", "Juste devant moi ?!", "Pas sympa {actor} !"],
			"fiery":     ["ENLÈVE CE MUR !!", "+{detour}c ?! TU VAS PAYER !", "OSE ENCORE ME BLOQUER !", "UN MUR DEVANT MOI ?!", "JE VAIS TOUT CASSER !", "GRRR ! MAUVAISE IDÉE !"],
			"sneaky":    ["Bien joué… je retiens.", "+{detour}c… tu paieras.", "Mur calculé… grr.", "Tu te crois malin ?", "J'ai un plan B…", "Note : bloquer {actor}."],
			"clown":     ["Aïe mon nez !", "Il était pas là !", "+{detour}c ?! Mes jambes !", "Qui a posé ça ?!", "Presque passé !", "Tourisme forcé !"],
			"grumpy":    ["Pfff… merci {actor}.", "+{detour} cases. Super.", "Toujours sur moi !", "Rien d'autre à faire ?", "Encore un mur…", "Grrr…"],
			"bubbly":    ["Oh non, pas ce mur !", "Méchant barrage !", "J'étais presque passée !", "Pourquoi moi ?!", "Je fais le tour !", "Tu vas voir !"],
			"gentleman": ["Quel affront !", "+{detour}c… peu courtois !", "Barrage malvenu !", "Je riposterai !", "Détour fâcheux.", "Jeu serré, {actor}."],
			"diva":      ["Oser ME bloquer ?!", "Ce mur gâche tout !", "+{detour}c ?! Scandale !", "Tu vas regretter !", "Barrage inacceptable !", "Ma route !"],
		},
		"observer": {
			"cool":      ["Joli barrage !", "+{detour}c, bien vu !", "Aïe, bien coincé.", "Propre ce mur !", "Bien bloqué !", "Ça le ralentit !"],
			"fiery":     ["BIEN FAIT !", "ENFERMEZ-LE !", "OUI, BLOQUE-LE !", "MAGNIFIQUE MUR !", "+{detour} CASES ! BOOM !", "NE LE LAISSEZ PAS !"],
			"sneaky":    ["Joli coup… parfait.", "Pendant ce temps…", "+{detour}c… délicieux.", "Bloquez-vous, héhé.", "Ça m'arrange !", "Beau détour !"],
			"clown":     ["HAHA ! Dans le mur !", "Paf ! +{detour} cases !", "Aïe le GPS !", "Bon voyage !", "Bim ! Barré !", "10/10 le mur !"],
			"grumpy":    ["Bien bloqué.", "Pas sur moi !", "Mur bien placé.", "+{detour}c… dur.", "Chacun son tour.", "Tant mieux."],
			"bubbly":    ["Ouh là, bloqué !", "Bien joué {actor} !", "Hihi, quel détour !", "Ça chauffe ici !", "Joli mur !", "Bonne balade !"],
			"gentleman": ["Superbe barrage !", "Coup de maître !", "+{detour}c, habile !", "Bien ralenti !", "Belle défense.", "Bien muré !"],
			"diva":      ["Quel drama !", "Adieu son raccourci !", "Très chic ce mur !", "Moi j'avance !", "Blocage magistral !", "Beau duel !"],
		},
	},
	"revenge_hit": {
		"actor": {
			"cool":      ["Pour tout à l'heure !", "On est quittes !", "Je n'oublie rien !", "Retour à l'envoyeur !", "Facture réglée !"],
			"fiery":     ["VENGEANCE !!", "POUR TON COUP BAS !", "À MON TOUR !", "TIENS, RENDU !", "RETOUR DE BÂTON !"],
			"sneaky":    ["Je n'oublie jamais…", "Douce vengeance…", "Juste retour, héhé.", "Voilà ma réponse !", "Compte réglé…"],
			"clown":     ["Vengeance surprise !", "Bim ! Avec intérêts !", "Chacun son tour !", "Paf, rendu !", "Haha, vengeance !"],
			"grumpy":    ["On est quittes.", "Tu l'as cherché.", "Rendu. Point.", "Fallait pas !", "Justice faite."],
			"bubbly":    ["Pour tout à l'heure !", "Petite vengeance !", "À moi maintenant !", "Rendu avec sourire !", "Retour envoyé !"],
			"gentleman": ["Dette honorée !", "Juste riposte !", "Réciprocité !", "Je réplique !", "Un partout !"],
			"diva":      ["Vengeance royale !", "Le prix de l'audace !", "Dernier mot !", "Rendu au centuple !", "On ne me bloque pas !"],
		},
		"victim": {
			"cool":      ["Ok, je l'ai cherché.", "Rancunier !", "Bien rendu !", "Tu lâches rien !"],
			"fiery":     ["RANCUNIER !!", "GUERRE TOTALE !", "TU L'AURAS VOULU !", "ON RÈGLE ÇA !"],
			"sneaky":    ["Touché… bien rendu.", "Bonne mémoire…", "Intéressant…"],
			"clown":     ["Oups ! Rancunier !", "On fait la paix ?", "Bien joué !"],
			"grumpy":    ["Rancunier… pfff.", "On est quittes.", "Grrr…"],
			"bubbly":    ["Quelle rancune !", "Aïe, bien rendu !", "Bien joué !"],
			"gentleman": ["Rancune tenace !", "Riposte élégante !", "Bien rendu !"],
			"diva":      ["Vengeance sur MOI ?!", "Guerre déclarée !", "Quelle audace !"],
		},
	},
	"last_wall": {
		"actor": {
			"cool":      ["Dernier mur ! Sprint !", "0 mur, tout à fond !", "Place à la course !"],
			"fiery":     ["DERNIER MUR ! FONCE !", "ALL-IN VICTOIRE !", "QUE DE LA VITESSE !"],
			"sneaky":    ["Dernier mur posé…", "Stock bien investi.", "Ultime barrage…"],
			"clown":     ["Mon tout dernier mur !", "Poches vides, on court !", "Plus de briques !"],
			"grumpy":    ["Dernier mur. Enfin.", "Plus de murs.", "Place à la course."],
			"bubbly":    ["Tout dernier mur !", "C'est parti sprint !", "On fonce !"],
			"gentleman": ["Ultime muraille !", "Cap sur l'arrivée.", "Dernier rempart."],
			"diva":      ["Ultime chef-d'œuvre !", "Place au spectacle !", "Regardez-moi gagner !"],
		},
	},
	"arena_special_boost": {
		"actor": {
			"cool":      ["Merci le boost !", "Propulsion parfaite !", "Quel raccourci !", "Vitesse éclair !"],
			"fiery":     ["TURBO ACTIVÉ !", "REGARDEZ-MOI FILER !", "PROPULSION MAX !", "BOUM, TURBO !"],
			"sneaky":    ["Bonus exploité…", "Saut calculé…", "Merci l'arène !", "Saut gratuit…"],
			"clown":     ["WOUHOU ! Rebond !", "Youpi trampoline !", "ZOOOM ! Rapide !", "Encore !"],
			"grumpy":    ["Pratique ce truc.", "Gain de temps.", "Pas mal."],
			"bubbly":    ["Wouah, quel bond !", "J'adore ça !", "Trop vite, hihi !", "Propulsée !"],
			"gentleman": ["Fort utile !", "Déplacement rapide !", "L'arène me sourit."],
			"diva":      ["Entrée de star !", "L'arène m'aide !", "Quelle classe !"],
		},
	},
	"arena_special_broke": {
		"actor": {
			"cool":      ["Mécanisme cassé !", "Dernière charge !", "Pile à temps !", "Plus pour vous !"],
			"fiery":     ["RESSORT CASSÉ ! HAHA !", "DERNIÈRE CHARGE !", "RIEN POUR VOUS !"],
			"sneaky":    ["Dernière charge…", "Brisé après moi !", "Parfait timing…"],
			"clown":     ["Oups ! Cassé !", "CRAC ! Plus rien !", "C'est pas moi !"],
			"grumpy":    ["Enfin cassé.", "Un truc de moins.", "Usé à fond."],
			"bubbly":    ["Oh ! Tout cassé !", "Juste à temps !", "Oups, brisé !"],
			"gentleman": ["Dernière charge !", "Idéal timing !", "Hors service !"],
			"diva":      ["Réservé pour moi !", "Cassé ! Timing star !", "Personne après moi !"],
		},
	},
	"arena_special_hazard": {
		"actor": {
			"cool":      ["Aïe ! Le geyser !", "Ça brûle ici !", "Repoussé…"],
			"fiery":     ["MAUDIT GEYSER !!", "ÇA CHAUFFE TROP !", "MAUDITE LAVE !"],
			"sneaky":    ["Mauvais cycle…", "Repoussé… grr.", "Geyser pénible…"],
			"clown":     ["OUILLE ! Mes pieds !", "Chaud devant !", "J'ai volé !"],
			"grumpy":    ["Geyser stupide.", "Toujours sur moi.", "Pfff…"],
			"bubbly":    ["Wouah, c'est chaud !", "Aïe, repoussée !", "Méchant volcan !"],
			"gentleman": ["Éruption malvenue !", "Quelle chaleur !", "Arène capricieuse."],
			"diva":      ["Mes chaussures !!", "Inacceptable !", "L'arène m'en veut !"],
		},
	},
	"wall_eroded": {
		"observer": {
			"cool":      ["Un mur a cédé !", "La voie s'ouvre !", "Passage libéré !"],
			"fiery":     ["BRÈCHE OUVERTE !", "VOIE LIBRE ! FONCEZ !", "LE MUR CÈDE !"],
			"sneaky":    ["Passage ouvert…", "L'érosion m'aide.", "Nouvelle route…"],
			"clown":     ["Le mur a fondu !", "Passage secret !", "C'est reparti !"],
			"grumpy":    ["Un mur en moins.", "Pas trop tôt.", "Voie ouverte."],
			"bubbly":    ["Mur cassé, youpi !", "Nouveau passage !", "On avance !"],
			"gentleman": ["Brèche salvatrice !", "Route dégagée !", "Mur érodé !"],
			"diva":      ["Voie libre !", "Place au spectacle !", "Les murs s'écartent !"],
		},
	},
	"lead_overtake": {
		"actor": {
			"cool":      ["Je prends la tête !", "1re place ({dist}c) !", "Je passe devant !", "Devant tous !"],
			"fiery":     ["JE PASSE PREMIER !", "PLUS QUE {dist}c !", "POUSSE-TOI !"],
			"sneaky":    ["Doublé en silence…", "En tête ({dist}c)…", "Pas vu passer ?"],
			"clown":     ["Coucou, je double !", "Bip bip ! 1er !", "Plus que {dist}c !"],
			"grumpy":    ["Devant. Enfin.", "En tête ({dist}c).", "Doublé !"],
			"bubbly":    ["Youpi, première !", "Je te dépasse !", "Plus que {dist}c !"],
			"gentleman": ["Je prends la tête.", "1er ({dist}c) !", "Avantage pris."],
			"diva":      ["1re place, normal !", "Regarde mon dos !", "{dist}c vers la gloire !"],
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
			"cool":      ["Trou Noir ?! Retour départ !", "Tout à refaire, sérieux ?!", "Laissez-moi gagner !"],
			"fiery":     ["UN TROU ?! RETOUR DÉPART !", "C'EST DE LA TRICHE !", "LAISSEZ-MOI GAGNER !!"],
			"sneaky":    ["Aspiré jusqu'au départ…", "Tout mon plan à l'eau…", "Qui a creusé ça ?!"],
			"clown":     ["ASPIRÉ !! Coucou la case départ !", "Aïe, retour à zéro !", "Laissez-moi gagner !"],
			"grumpy":    ["Retour au début… pfff.", "Qui a mis ce trou ?!", "Laissez-moi gagner…"],
			"bubbly":    ["Wouaaah, case départ !", "Oh non, le trou !", "Laissez-moi gagner !"],
			"gentleman": ["Case départ… quel affront !", "Un trou sur ma route ?!", "Tout recommencer…"],
			"diva":      ["Case départ ?! Scandale !", "Mon avance envolée !", "Laissez-moi gagner !"],
		},
		"actor": {
			"cool":      ["Tu avances ou tu recules ?", "C'est montéééééé...!!!", "Direction case départ !"],
			"fiery":     ["TU AVANCES OU TU RECULES ?", "C'EST MONTÉÉÉÉÉÉ...!!!", "RETOUR À LA CASE ZÉRO !"],
			"sneaky":    ["Tu avances ou tu recules ?", "C'est montéééééé...!!!", "Bon voyage au départ !"],
			"clown":     ["Tu avances ou tu recules ?", "C'est montéééééé...!!!", "ZOUUUP ! Case départ !"],
			"grumpy":    ["Tu avances ou tu recules ?", "Retour au début. Suivant.", "C'est montéééééé...!!!"],
			"bubbly":    ["Tu avances ou tu recules ?", "C'est montéééééé...!!!", "Coucou le départ, hihi !"],
			"gentleman": ["Tu avances ou tu recules ?", "Case départ, très cher !", "C'est montéééééé...!!!"],
			"diva":      ["Tu avances ou tu recules ?", "C'est montéééééé...!!!", "Adieu, rival !"],
		},
		"observer": {
			"cool":      ["Tu avances ou tu recules ?", "C'est montéééééé...!!!", "Retour à zéro, haha !"],
			"fiery":     ["TU AVANCES OU TU RECULES ?", "HAHAHA ! CASE DÉPART !", "C'EST MONTÉÉÉÉÉÉ...!!!"],
			"sneaky":    ["Tu avances ou tu recules ?", "C'est montéééééé...!!!", "Magnifique plongeon !"],
			"clown":     ["Tu avances ou tu recules ?", "C'est montéééééé...!!!", "MDR, tout au début !"],
			"grumpy":    ["Tu avances ou tu recules ?", "Un rival de moins.", "Bien fait."],
			"bubbly":    ["Tu avances ou tu recules ?", "C'est montéééééé...!!!", "Oups, retour départ !"],
			"gentleman": ["Tu avances ou tu recules ?", "Quel retournement !", "C'est montéééééé...!!!"],
			"diva":      ["Tu avances ou tu recules ?", "C'est montéééééé...!!!", "Trop drôle !"],
		},
	},
	"snowball_hit": {
		"actor": {
			"cool":      ["Glaçon express !", "T'as froid ? C'est montéééééé...!!!", "Reste figé 1 tour !"],
			"fiery":     ["CONGELÉ ! HAHA !", "BOULE DE NEIGE EN PLEIN NEZ !", "C'EST MONTÉÉÉÉÉÉ...!!!"],
			"sneaky":    ["Un petit tour au frigo…", "Figé net, héhé !", "Profite de la glace !"],
			"clown":     ["Brrr ! Bonhomme de neige !", "Tu passes ton tour, haha !", "C'est montéééééé...!!!"],
			"grumpy":    ["Reste gelé.", "Ça te calme 1 tour.", "Bien visé."],
			"bubbly":    ["Coucou la boule de neige !", "Glaçon surprise, hihi !", "C'est montéééééé...!!!"],
			"gentleman": ["Un peu de fraîcheur !", "Gelé pour un tour.", "Tir glacé parfait !"],
			"diva":      ["Glaçon VIP !", "Freeze, darling !", "C'est montéééééé...!!!"],
		},
		"victim": {
			"cool":      ["Brrr ! Congelé 1 tour ?!", "Je sens plus mes baskets !", "Laissez-moi gagner !"],
			"fiery":     ["DÉGÈLE-MOI TOUT DE SUITE !", "QUI A LANCÉ ÇA ?!", "LAISSEZ-MOI GAGNER !!"],
			"sneaky":    ["Glaçon… tu vas payer !", "1 tour perdu… grrr.", "Ma vengeance sera glaciale."],
			"clown":     ["Brrr ! J'ai le nez gelé !", "Je suis un esquimau !", "Laissez-moi gagner !"],
			"grumpy":    ["Pfff… congelé.", "Super, je regarde passer.", "Grrr, il fait froid."],
			"bubbly":    ["Brrr, ça caille !", "Pas juste, je suis gelée !", "Laissez-moi gagner !"],
			"gentleman": ["Quelle fraîcheur brutale !", "Gelé sur place !", "Peu fair-play !"],
			"diva":      ["Un glaçon sur MOI ?!", "Scandale polaire !", "Laissez-moi gagner !"],
		},
		"observer": {
			"cool":      ["Joli glaçon !", "C'est montéééééé...!!!", "Un tour au frigo !"],
			"fiery":     ["HAHAHA ! CONGELÉ !", "C'EST MONTÉÉÉÉÉÉ...!!!", "BIEN VISÉ !"],
			"sneaky":    ["Parfait, 1 tour de gagné.", "Quel beau glaçon…", "C'est montéééééé...!!!"],
			"clown":     ["MDR le bonhomme de neige !", "Brrr haha !", "C'est montéééééé...!!!"],
			"grumpy":    ["Bien fait, reste gelé.", "Un rival bloqué.", "Pas mal."],
			"bubbly":    ["Hihi, tout glacé !", "C'est montéééééé...!!!", "Trop drôle !"],
			"gentleman": ["Tir de précision !", "Un tour d'arrêt !", "Magnifique."],
			"diva":      ["Tellement froid !", "C'est montéééééé...!!!", "Bravo le tir !"],
		},
	},
	"pistol_hit": {
		"actor": {
			"cool":      ["PAN ! -3 cases direct !", "Tu avances ou tu recules ?", "C'est montéééééé...!!!"],
			"fiery":     ["RECULE DE 3 CASES !", "PAN ! DANS LE MILLE !", "C'EST MONTÉÉÉÉÉÉ...!!!"],
			"sneaky":    ["Tir précis : -3 cases !", "Tu avances ou tu recules ?", "C'est montéééééé...!!!"],
			"clown":     ["PIOU PIOU ! -3 cases !", "Tu avances ou tu recules ?", "C'est montéééééé...!!!"],
			"grumpy":    ["Recule de 3 cases.", "Tu avances ou tu recules ?", "Hors de ma route."],
			"bubbly":    ["Piou ! Recule de 3 cases !", "C'est montéééééé...!!!", "Tu avances ou tu recules ?"],
			"gentleman": ["Tir chirurgical : -3c !", "Tu avances ou tu recules ?", "C'est montéééééé...!!!"],
			"diva":      ["PAN ! Recule, merci !", "C'est montéééééé...!!!", "Tu avances ou tu recules ?"],
		},
		"victim": {
			"cool":      ["3 cases arrière ?!", "Hé ! Qui m'a tiré dessus ?!", "Laissez-moi gagner !"],
			"fiery":     ["UN PISTOLET ?! -3 CASES !", "TU VAS LE REGRETTER !", "LAISSEZ-MOI GAGNER !!"],
			"sneaky":    ["-3 cases… tu paieras cher !", "Coup bas ce pistolet !", "Je retiens ton nom…"],
			"clown":     ["Aïe ! J'ai volé 3 cases !", "Qui a un pistolet ?!", "Laissez-moi gagner !"],
			"grumpy":    ["-3 cases… pfff.", "Toujours sur moi !", "Laissez-moi gagner…"],
			"bubbly":    ["Wouah, -3 cases !", "Pas le pistolet !", "Laissez-moi gagner !"],
			"gentleman": ["Un tir en plein vol ?!", "-3 cases… brutal !", "Je riposterai !"],
			"diva":      ["Tirer sur une star ?!", "-3 cases ?! Scandale !", "Laissez-moi gagner !"],
		},
	},
	"teleport_used": {
		"actor": {
			"cool":      ["Téléportation ! C'est montéééééé...!!!", "Ciao vos murs !", "Coucou, je suis devant !"],
			"fiery":     ["TÉLÉPORTATION ! C'EST MONTÉÉÉÉÉÉ...!!!", "ADIEU LES MURS !", "ATTRAPEZ-MOI !"],
			"sneaky":    ["Disparu… réapparu devant !", "C'est montéééééé...!!!", "Vos murs ne servent à rien !"],
			"clown":     ["POUF ! Téléporté !", "C'est montéééééé...!!!", "Magie express, haha !"],
			"grumpy":    ["Téléportation. Pratique.", "C'est montéééééé...!!!", "Fini le détour."],
			"bubbly":    ["Zoup ! Téléportée !", "C'est montéééééé...!!!", "Coucou par ici !"],
			"gentleman": ["Téléportation magistrale !", "C'est montéééééé...!!!", "Au revoir les murs !"],
			"diva":      ["Entrée magique !", "C'est montéééééé...!!!", "Trop rapide pour vous !"],
		},
		"observer": {
			"cool":      ["Il traverse les murs ?!", "Arrêtez-le vite !", "Téléportation ?!"],
			"fiery":     ["ARRÊTEZ-LE !!", "IL S'EST TÉLÉPORTÉ !", "C'EST DE LA MAGIE NOIRE !"],
			"sneaky":    ["Téléporté de 3 cases…", "Arrêtez-le !", "Pas mal ce coup…"],
			"clown":     ["OÙ IL EST PASSÉ ?!", "Arrêtez-le !", "Il a triché ! Haha !"],
			"grumpy":    ["Téléportation… pfff.", "Arrêtez-le.", "N'importe quoi."],
			"bubbly":    ["Wouah, téléporté !", "Arrêtez-le vite !", "Trop fort !"],
			"gentleman": ["Saut spatial impressionnant !", "Arrêtez-le !", "Quelle manœuvre !"],
			"diva":      ["Arrêtez-le tout de suite !", "Quelle audace !", "Moi aussi j'en veux !"],
		},
	},
	"night_falling": {
		"actor": {
			"cool":      ["La nuit tombe, dépêchons !", "Nuit étoilée, j'accélère !", "Mode nuit, ça chauffe !"],
			"fiery":     ["LA NUIT TOMBE, DÉPÊCHONS !", "PAS LE TEMPS DE DORMIR !", "JE FINIS AVANT MINUIT !"],
			"sneaky":    ["La nuit tombe, dépêchons !", "Parfait pour mes pièges…", "L'ombre m'avantage !"],
			"clown":     ["La nuit tombe, dépêchons !", "Qui a éteint le soleil ?!", "J'espère y'a pas de fantômes !"],
			"grumpy":    ["La nuit tombe, dépêchons.", "Il fait nuit et on joue encore…", "Vite, finissons ça !"],
			"bubbly":    ["La nuit tombe, dépêchons !", "Oh, les jolies étoiles !", "Vite avant dodo !"],
			"gentleman": ["La nuit tombe, dépêchons !", "Soirée de duel !", "Accélérons le rythme !"],
			"diva":      ["La nuit tombe, dépêchons !", "Les projecteurs, vite !", "Je brille même la nuit !"],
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
			"cool":      ["Bloquez {actor} ! ({dist}c)", "Alerte ! {actor} va gagner !", "Stoppez {actor} vite !", "Tous sur {actor} !"],
			"fiery":     ["BLOQUEZ {actor} !!", "PAS QUESTION ! STOP !", "MUR DEVANT {actor} !", "ARRÊTEZ {actor} VITE !"],
			"sneaky":    ["{actor} à {dist}c… bloquez !", "Alerte : stoppez {actor} !", "Freinez {actor} !", "Piégez {actor} vite !"],
			"clown":     ["AU SECOURS ! {actor} !", "Bloquez {actor} ! Vite !", "Balle de match ! Panique !", "Arrêtez {actor} !"],
			"grumpy":    ["Bloquez {actor} ({dist}c).", "Ne le laissez pas finir.", "Un mur devant {actor}."],
			"bubbly":    ["Vite, bloquez {actor} !", "{actor} est à {dist}c !", "Stop {actor} !"],
			"gentleman": ["Freinons {actor} !", "Union contre {actor} !", "Empêchons-le !"],
			"diva":      ["Bloquez {actor} vite !", "Intolérable ! Stop !", "Un mur devant {actor} !"],
		},
		"actor": {
			"cool":      ["Balle de match !", "Plus que {dist}c !", "Essayez de m'arrêter !", "Ligne en vue !"],
			"fiery":     ["PLUS QUE {dist}c ! À MOI !", "BALLE DE MATCH !", "RIEN NE M'ARRÊTE !", "LA COUPE EST À MOI !"],
			"sneaky":    ["À {dist}c… échec et mat.", "Trop tard pour moi…", "Un pas et c'est fini…"],
			"clown":     ["Youhou ! Plus que {dist}c !", "Coucou la ligne !", "Je vois les confettis !"],
			"grumpy":    ["Plus que {dist}c.", "Laissez passer.", "Bientôt fini."],
			"bubbly":    ["Youpi ! Plus que {dist}c !", "J'y suis presque !", "Balle de match !"],
			"gentleman": ["Balle de match !", "Plus que {dist}c !", "Permettez que je gagne."],
			"diva":      ["Tapis rouge, {dist}c !", "Balle de match VIP !", "Bientôt sur le podium !"],
		},
	},
	"ally_assist": {
		"actor": {
			"cool":      ["Voie libre {target}, fonce !", "Je te couvre, {target} !", "Duo imbattable !", "À toi de conclure !"],
			"fiery":     ["FONCE {target} !", "ON ÉCRASE TOUT !", "FINIS-LES {target} !", "DUO ROYAL !"],
			"sneaky":    ["Voie sûre pour {target}…", "Combo parfait !", "Fonce, je bloque !", "Duo chirurgical !"],
			"clown":     ["Allez {target}, fonce !", "Super duo ! High five !", "Je bloque, tu gagnes !", "Meilleur duo !"],
			"grumpy":    ["Fonce {target}.", "Bien joué, allié.", "Duo efficace."],
			"bubbly":    ["Allez {target} ! Go !", "Trop fort notre duo !", "Je te couvre, fonce !", "Invincibles !"],
			"gentleman": ["La voie est vôtre !", "Quelle synergie !", "À vous l'honneur !"],
			"diva":      ["Fonce {target}, on brille !", "Duo de stars !", "Victoire garantie !"],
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
		"trap_hit_blackhole", "trap_hit_hole":
			return "black_hole"
		"dynamite_hit":
			return "dynamite"
		"snowball", "frozen":
			return "snowball_hit"
		"pistol":
			return "pistol_hit"
		"teleport":
			return "teleport_used"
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
