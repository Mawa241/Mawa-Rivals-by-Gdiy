extends Node

const TURN_DURATION: float = 12.0
const MAX_POWERS_HELD: int = 2
const NINJA_DURATION_TURNS: int = 3

const CHARACTERS: Array[Dictionary] = [
	{
		"char_id": "bleu",
		"name": "BlueMaster",
		"title": "Mascotte Bleue",
		"style_label": "Prétentieux • Sarcastique",
		"personality": "cool",
		"color": Color(0.03, 0.34, 1.0),
		"accent": Color(0.28, 0.86, 1.0),
		"avatar": "res://assets/ui/avatar_bleu.png",
		"think_min": 0.70,
		"think_max": 1.10,
		"reply_min": 0.55,
		"reply_max": 0.80,
		"anim_tempo": 1.00,
		"wall_aggression": 0.56,
		"trap_chance": 0.72,
	},
	{
		"char_id": "rouge",
		"name": "Rouge-1X1",
		"title": "Roi Rouge",
		"style_label": "Colérique • Impulsif",
		"personality": "fiery",
		"color": Color(0.95, 0.06, 0.08),
		"accent": Color(1.0, 0.42, 0.22),
		"avatar": "res://assets/ui/avatar_rouge.png",
		"think_min": 0.35,
		"think_max": 0.65,
		"reply_min": 0.40,
		"reply_max": 0.60,
		"anim_tempo": 1.24,
		"wall_aggression": 0.76,
		"trap_chance": 0.80,
	},
	{
		"char_id": "vert",
		"name": "Vert-1X1",
		"title": "Rival Vert",
		"style_label": "Manipulateur • Fourbe",
		"personality": "sneaky",
		"color": Color(0.08, 0.78, 0.08),
		"accent": Color(0.42, 1.0, 0.24),
		"avatar": "res://assets/ui/avatar_vert.png",
		"think_min": 1.00,
		"think_max": 1.50,
		"reply_min": 0.70,
		"reply_max": 1.00,
		"anim_tempo": 0.90,
		"wall_aggression": 0.68,
		"trap_chance": 0.88,
	},
	{
		"char_id": "jaune",
		"name": "Jaune-1X1",
		"title": "Rigolo Jaune",
		"style_label": "Clown • Imprévisible",
		"personality": "clown",
		"color": Color(1.0, 0.74, 0.02),
		"accent": Color(1.0, 0.92, 0.32),
		"avatar": "res://assets/ui/avatar_jaune.png",
		"think_min": 0.40,
		"think_max": 1.30,
		"reply_min": 0.45,
		"reply_max": 0.95,
		"anim_tempo": 1.15,
		"wall_aggression": 0.48,
		"trap_chance": 0.86,
	},
	{
		"char_id": "noir",
		"name": "Noir",
		"title": "Ombre Royale",
		"style_label": "Cool • Mystérieux",
		"personality": "cool",
		"color": Color(0.11, 0.11, 0.15),
		"accent": Color(1.0, 0.82, 0.20),
		"avatar": "res://assets/ui/avatar_noir.png",
		"think_min": 0.65,
		"think_max": 1.05,
		"reply_min": 0.50,
		"reply_max": 0.80,
		"anim_tempo": 0.95,
		"wall_aggression": 0.70,
		"trap_chance": 0.78,
	},
	{
		"char_id": "blanc",
		"name": "Blanc",
		"title": "As de Platine",
		"style_label": "Serein • Classe",
		"personality": "cool",
		"color": Color(0.95, 0.96, 0.99),
		"accent": Color(1.0, 0.84, 0.26),
		"avatar": "res://assets/ui/avatar_blanc.png",
		"think_min": 0.55,
		"think_max": 0.95,
		"reply_min": 0.50,
		"reply_max": 0.78,
		"anim_tempo": 1.04,
		"wall_aggression": 0.60,
		"trap_chance": 0.74,
	},
	{
		"char_id": "orange",
		"name": "Orange",
		"title": "Flamme Solaire",
		"style_label": "Énergique • Flamboyant",
		"personality": "fiery",
		"color": Color(1.0, 0.48, 0.08),
		"accent": Color(1.0, 0.80, 0.24),
		"avatar": "res://assets/ui/avatar_orange.png",
		"think_min": 0.38,
		"think_max": 0.72,
		"reply_min": 0.42,
		"reply_max": 0.68,
		"anim_tempo": 1.22,
		"wall_aggression": 0.64,
		"trap_chance": 0.82,
	},
	{
		"char_id": "violet",
		"name": "Violet",
		"title": "Grognon Néon",
		"style_label": "Boudeur • Solitaire",
		"personality": "grumpy",
		"color": Color(0.56, 0.16, 0.92),
		"accent": Color(0.84, 0.50, 1.0),
		"avatar": "res://assets/ui/avatar_violet.png",
		"think_min": 0.75,
		"think_max": 1.25,
		"reply_min": 0.60,
		"reply_max": 0.90,
		"anim_tempo": 0.88,
		"wall_aggression": 0.74,
		"trap_chance": 0.76,
	},
	{
		"char_id": "cyan",
		"name": "Cyan",
		"title": "Éclair Glacé",
		"style_label": "Futuriste • Vif",
		"personality": "cool",
		"color": Color(0.08, 0.84, 0.98),
		"accent": Color(0.58, 0.96, 1.0),
		"avatar": "res://assets/ui/avatar_cyan.png",
		"think_min": 0.42,
		"think_max": 0.80,
		"reply_min": 0.45,
		"reply_max": 0.72,
		"anim_tempo": 1.18,
		"wall_aggression": 0.58,
		"trap_chance": 0.80,
	},
	{
		"char_id": "magenta",
		"name": "Magenta",
		"title": "Star Pétillante",
		"style_label": "Pétillante • Malicieuse",
		"personality": "bubbly",
		"color": Color(0.96, 0.16, 0.68),
		"accent": Color(1.0, 0.58, 0.86),
		"avatar": "res://assets/ui/avatar_magenta.png",
		"think_min": 0.48,
		"think_max": 0.92,
		"reply_min": 0.45,
		"reply_max": 0.75,
		"anim_tempo": 1.16,
		"wall_aggression": 0.54,
		"trap_chance": 0.84,
	},
	{
		"char_id": "vert_lime",
		"name": "Vert Lime",
		"title": "Volt Combatif",
		"style_label": "Combatif • Survolté",
		"personality": "fiery",
		"color": Color(0.62, 0.96, 0.12),
		"accent": Color(0.84, 1.0, 0.42),
		"avatar": "res://assets/ui/avatar_vert_lime.png",
		"think_min": 0.36,
		"think_max": 0.68,
		"reply_min": 0.38,
		"reply_max": 0.65,
		"anim_tempo": 1.26,
		"wall_aggression": 0.78,
		"trap_chance": 0.79,
	},
	{
		"char_id": "rose_saumon",
		"name": "Rose Saumon",
		"title": "Fleur d'Été",
		"style_label": "Douce • Rusée",
		"personality": "bubbly",
		"color": Color(1.0, 0.44, 0.54),
		"accent": Color(1.0, 0.74, 0.78),
		"avatar": "res://assets/ui/avatar_rose_saumon.png",
		"think_min": 0.62,
		"think_max": 1.05,
		"reply_min": 0.52,
		"reply_max": 0.84,
		"anim_tempo": 1.06,
		"wall_aggression": 0.62,
		"trap_chance": 0.86,
	},
	{
		"char_id": "marron_chocolat",
		"name": "Marron Chocolat",
		"title": "Baron Moustache",
		"style_label": "Gentleman • Stratège",
		"personality": "gentleman",
		"color": Color(0.46, 0.24, 0.10),
		"accent": Color(0.88, 0.60, 0.32),
		"avatar": "res://assets/ui/avatar_marron_chocolat.png",
		"think_min": 0.85,
		"think_max": 1.35,
		"reply_min": 0.65,
		"reply_max": 0.95,
		"anim_tempo": 0.92,
		"wall_aggression": 0.76,
		"trap_chance": 0.74,
	},
	{
		"char_id": "gris_anthracite",
		"name": "Gris Anthracite",
		"title": "Roc Sombre",
		"style_label": "Renfrogné • Implacable",
		"personality": "grumpy",
		"color": Color(0.26, 0.27, 0.31),
		"accent": Color(0.70, 0.74, 0.82),
		"avatar": "res://assets/ui/avatar_gris_anthracite.png",
		"think_min": 0.78,
		"think_max": 1.20,
		"reply_min": 0.60,
		"reply_max": 0.88,
		"anim_tempo": 0.86,
		"wall_aggression": 0.80,
		"trap_chance": 0.70,
	},
	{
		"char_id": "indigo",
		"name": "Indigo",
		"title": "Diva Solaire",
		"style_label": "Diva • Charismatique",
		"personality": "diva",
		"color": Color(0.96, 0.64, 0.12),
		"accent": Color(0.44, 0.52, 1.0),
		"avatar": "res://assets/ui/avatar_indigo.png",
		"think_min": 0.58,
		"think_max": 1.00,
		"reply_min": 0.50,
		"reply_max": 0.80,
		"anim_tempo": 1.08,
		"wall_aggression": 0.66,
		"trap_chance": 0.82,
	},
	{
		"char_id": "turquoise",
		"name": "Turquoise",
		"title": "DJ Lagon",
		"style_label": "Funky • Décontracté",
		"personality": "clown",
		"color": Color(0.08, 0.76, 0.78),
		"accent": Color(1.0, 0.88, 0.22),
		"avatar": "res://assets/ui/avatar_turquoise.png",
		"think_min": 0.45,
		"think_max": 0.95,
		"reply_min": 0.45,
		"reply_max": 0.80,
		"anim_tempo": 1.14,
		"wall_aggression": 0.52,
		"trap_chance": 0.84,
	},
]

const SLOT_GOALS: Array[String] = [
	"Bord Sud",
	"Bord Nord",
	"Bord Est",
	"Bord Ouest",
]

const POWERS: Dictionary = {
	"hammer": {
		"id": "hammer",
		"name": "Marteau Brise-Mur",
		"short_name": "Marteau",
		"desc": "Fracasse un mur adjacent à ton pion pour ouvrir un passage !",
		"icon": "res://assets/ui/icon_hammer.png",
		"target": "wall",
		"color": Color(1.0, 0.48, 0.14),
	},
	"dynamite": {
		"id": "dynamite",
		"name": "Dynamite",
		"short_name": "Dynamite",
		"desc": "Explose une case : détruit les murs autour et fait reculer tout rival touché de 3 cases !",
		"icon": "res://assets/ui/icon_dynamite.png",
		"target": "tile",
		"color": Color(1.0, 0.28, 0.16),
	},
	"banana": {
		"id": "banana",
		"name": "Peau de Banane",
		"short_name": "Banane",
		"desc": "Piège une case : fait glisser le prochain rival de 3 cases en arrière !",
		"icon": "res://assets/ui/icon_banana.png",
		"target": "tile",
		"color": Color(1.0, 0.84, 0.15),
	},
	"blackhole": {
		"id": "blackhole",
		"name": "Trou Noir",
		"short_name": "Trou Noir",
		"desc": "Piège une case : tomber dans ce trou renvoie immédiatement le rival à sa case départ !",
		"icon": "res://assets/ui/icon_blackhole.png",
		"target": "tile",
		"color": Color(0.78, 0.26, 1.0),
	},
	"hole": {
		"id": "hole",
		"name": "Piège Trou",
		"short_name": "Trou",
		"desc": "Creuse un trou piégé (même sous un cadeau) : quiconque y tombe retourne à sa case départ !",
		"icon": "res://assets/ui/icon_hole.png",
		"target": "tile",
		"color": Color(0.54, 0.28, 0.86),
	},
	"snowball": {
		"id": "snowball",
		"name": "Boule de Neige",
		"short_name": "Givre",
		"desc": "Fige un rival ciblé dans la glace : il rate son prochain tour pendant que tu avances !",
		"icon": "res://assets/ui/icon_snowball.png",
		"target": "rival",
		"color": Color(0.42, 0.90, 1.0),
	},
	"pistol": {
		"id": "pistol",
		"name": "Pistolet Choc",
		"short_name": "Pistolet",
		"desc": "Tire sur un rival ciblé et le fait reculer net de 3 cases en arrière !",
		"icon": "res://assets/ui/icon_pistol.png",
		"target": "rival",
		"color": Color(1.0, 0.42, 0.20),
	},
	"teleport": {
		"id": "teleport",
		"name": "Téléportation",
		"short_name": "Téléport",
		"desc": "Téléporte-toi librement jusqu'à 3 cases max (gauche, droite, haut ou bas), même par-dessus les murs !",
		"icon": "res://assets/ui/icon_teleport.png",
		"target": "tile",
		"color": Color(0.26, 0.96, 0.86),
	},
	"swap": {
		"id": "swap",
		"name": "Échange",
		"short_name": "Échange",
		"desc": "Échange ta position avec un rival (les joueurs à 1 case de la victoire sont protégés) !",
		"icon": "res://assets/ui/icon_swap.png",
		"target": "rival",
		"color": Color(0.18, 0.88, 0.98),
	},
	"ninja": {
		"id": "ninja",
		"name": "Fumigène Ninja",
		"short_name": "Fumigène",
		"desc": "Disparais totalement de l'arène ! Seul toi vois et guides ton pion pendant 3 mouvements avant de réapparaître !",
		"icon": "res://assets/ui/icon_ninja.png",
		"target": "instant",
		"color": Color(0.68, 0.42, 1.0),
	},
	"turret": {
		"id": "turret",
		"name": "Mitrailleuse Auto",
		"short_name": "Mitrailleuse",
		"desc": "Pose une tourelle auto : tire sur tout rival à 1 case autour et le repousse !",
		"icon": "res://assets/ui/icon_turret.png",
		"target": "tile",
		"color": Color(0.14, 0.88, 0.82),
	},
	"laser_wall": {
		"id": "laser_wall",
		"name": "Mur Laser",
		"short_name": "Mur Laser",
		"desc": "Pose gratuitement une barrière néon indestructible au Marteau pendant 3 tours !",
		"icon": "res://assets/ui/icon_wall.png",
		"target": "laser_wall",
		"color": Color(0.12, 0.92, 1.0),
	},
}

# Weight action-packed powers nicely (all 12 Mystery Powers & Weapons!)
const POWER_KEYS: Array[String] = [
	"snowball", "snowball",
	"pistol", "pistol",
	"teleport", "teleport",
	"hole", "hole",
	"dynamite", "dynamite",
	"turret", "turret",
	"laser_wall", "hammer",
	"banana", "blackhole", "swap", "ninja"
]

const BOT_DIFFICULTIES: Dictionary = {
	"auto_league": {"id": "auto_league", "label": "Ligue (Auto)", "skill": 0.78, "depth2": true, "wall_mult": 1.05, "trap_mult": 1.12, "color": Color(1.0, 0.82, 0.22)},
	"detente": {"id": "detente", "label": "Détente", "skill": 0.44, "depth2": false, "wall_mult": 0.70, "trap_mult": 0.72, "color": Color(0.14, 0.84, 0.36)},
	"chaos": {"id": "chaos", "label": "Aléatoire", "skill": 0.82, "depth2": true, "wall_mult": 1.12, "trap_mult": 1.24, "color": Color(1.0, 0.48, 0.16)},
	"champion": {"id": "champion", "label": "Grand Maître", "skill": 0.98, "depth2": true, "wall_mult": 1.35, "trap_mult": 1.42, "color": Color(0.94, 0.28, 0.88)},
	# Legacy aliases preserved for backward compatibility with existing saved settings
	"rival": {"id": "rival", "label": "Rival", "skill": 0.65, "depth2": true, "wall_mult": 0.92, "trap_mult": 0.95, "color": Color(0.14, 0.78, 1.0)},
	"stratege": {"id": "stratege", "label": "Stratège", "skill": 0.88, "depth2": true, "wall_mult": 1.12, "trap_mult": 1.18, "color": Color(0.76, 0.30, 1.0)},
	"legende": {"id": "legende", "label": "Légende", "skill": 1.00, "depth2": true, "wall_mult": 1.38, "trap_mult": 1.45, "color": Color(1.0, 0.72, 0.08)},
}

const COLORBLIND_SYMBOLS: Array[String] = ["●", "▲", "◆", "★"]

const EMOTES: Array[Dictionary] = [
	{"text": "Hahaha !", "expr": "happy"},
	{"text": "Trop facile !", "expr": "smug"},
	{"text": "Oups...", "expr": "surprised"},
	{"text": "Grrr !!!", "expr": "angry"},
]

# Contextual Call & Response Rivalry Dialogues (French, per character personality)
# Placeholders: {target}, {ally}, {leader}, {actor}, {dist}, {item}
const DIALOGUE_CALLS: Dictionary = {
	"wall_block": {
		"bleu": [
			"Route barrée, {target} ! Prends le chemin touristique, la vue est sympa.",
			"Beau mur, non ? Je l'ai posé rien que pour admirer ta tête, {target}.",
			"Demi-tour conseillé, {target} ! Le péage est fermé aujourd'hui.",
			"Oups, un embouteillage surprise devant {target}. Quel dommage !",
		],
		"rouge": [
			"Tu ne passes PAS, {target} ! Le Roi ferme l'autoroute !",
			"Hors de ma vue, {target} ! Va faire le tour du château !",
			"Bim, un mur royal dans les dents de {target} ! Remercie-moi plus tard !",
			"Tu croyais filer en douce, {target} ? Raté, demi-tour immédiat !",
		],
		"vert": [
			"Petit détour surprise pour {target}... tout était calculé depuis 3 tours, héhé !",
			"Je t'ai construit un joli labyrinthe perso, {target}. Bonne balade !",
			"C'est drôle, {target}, ton chemin vient mystérieusement de rallonger !",
			"Un mur ici, un soupir chez {target}... la stratégie, c'est un art.",
		],
		"jaune": [
			"Coucou le mur ! Pardon {target}, il est tombé de ma poche juste devant ton nez !",
			"Et hop, un mur cadeau pour {target} ! Pas besoin de me remercier, hihi !",
			"Boum, porte fermée ! T'as pensé à prendre un GPS, {target} ?",
			"Regardez tous : {target} vient de se prendre un mur tout neuf ! Trop marrant !",
		],
	},
	"trap_hit_banana": {
		"bleu": [
			"10/10 pour le triple salto, {target} ! Ma banane te salue bien bas.",
			"Attention, sol glissant ! Surtout quand on marche comme {target}.",
			"Quelle glissade artistique, {target} ! On dirait un pingouin sur patins.",
		],
		"rouge": [
			"HAHAHA ! À terre, {target} ! Une simple banane a terrassé mon rival !",
			"Regarde où tu mets tes pieds, {target} ! Le Roi t'offre un voyage arrière !",
			"Pathétique glissade, {target} ! Tout le stade se moque de toi !",
		],
		"vert": [
			"En plein dans ma banane, {target} ! Tellement prévisible, c'en est touchant.",
			"Héhé, {target} a testé la gravité pour nous. Résultat : 3 cases en arrière !",
			"Piège à 100% de réussite ! Merci d'être aussi naïf, {target}.",
		],
		"jaune": [
			"WOUHOUUU ! {target} a fait un strike en glissant ! Banane magique activée !",
			"Hahaha ! T'as vu tes pieds partir devant ta tête, {target} ?! Encore !",
			"Oups, j'avais oublié ma banane là ! Ça glisse bien, hein {target} ?",
		],
	},
	"trap_hit_blackhole": {
		"bleu": [
			"Bon voyage vers la case départ, {target} ! Envoie-nous une carte postale !",
			"Téléportation express en classe économique pour {target}. Adieu !",
			"Toute cette avance partie dans mon Trou Noir... dur, hein {target} ?",
		],
		"rouge": [
			"RETOUR À LA CASE DÉPART, {target} ! Éjecté par la puissance du Roi !",
			"Disparais de ma vue, {target} ! Mon Trou Noir fait le ménage !",
			"Adieu ton avance, {target} ! Reviens quand tu sauras marcher !",
		],
		"vert": [
			"Le vide t'appelle, {target}, héhé ! Quelle chute tragique et délicieuse !",
			"Mon Trou Noir a avalé tous les espoirs de {target}. Magnifique.",
			"Retour au tout début pour {target} ! Ne pleure pas, c'est juste de la physique.",
		],
		"jaune": [
			"ASPIRÉ ! Chomp chomp ! Coucou le point de départ, {target} !",
			"Oups, {target} a disparu dans le trou ! Bon ben bon retour, hihi !",
			"Zouuup ! T'étais presque arrivé en plus, {target} ! C'est trop drôle !",
		],
	},
	"turret_hit": {
		"bleu": [
			"Ma tourelle te passe le bonjour, {target} ! Zone VIP, accès refusé.",
			"Sécurité maximale ! Ma mitrailleuse ne laisse pas passer {target}.",
			"Rat-tat-tat ! Tu aurais dû lire le panneau « Danger » avant d'approcher, {target}.",
		],
		"rouge": [
			"FEU À VOLONTÉ sur {target} ! Goûte à l'artillerie royale !",
			"Ne t'approche plus de mon territoire, {target} ! Ma tourelle veille !",
			"Bim ! Ma mitrailleuse a remis {target} à sa place : loin derrière !",
		],
		"vert": [
			"Tir chirurgical sur {target}, héhé ! Ma sentinelle est une vraie merveille.",
			"Cible verrouillée, {target} repoussé ! Exactement comme prévu.",
			"Tu pensais passer discret devant ma tourelle, {target} ? Raté !",
		],
		"jaune": [
			"Rat-tat-tat ! Ma tourelle t'adore tellement qu'elle te renvoie en arrière, {target} !",
			"Bim bam boum ! Surprise ! Elle est chatouilleuse ma mitrailleuse, hein {target} ?",
			"Hihi ! {target} a pris une douche d'étincelles ! Regardez sa tête !",
		],
	},
	"dynamite_hit": {
		"bleu": [
			"Feu d'artifice tactique ! Un peu de ménage explosif autour de {target} !",
			"BOUM ! Désolé pour le brushing, {target}, j'avais besoin de place.",
			"Explosion propre, efficace, stylée. Tout le contraire de la trajectoire de {target}.",
		],
		"rouge": [
			"EXPLOSION ROYALE ! Je rase tout sur mon passage, {target} compris !",
			"KABOUM ! Personne ne résiste à la dynamite du Roi !",
			"Faites place ! {target} vient d'apprendre à voler grâce à moi !",
		],
		"vert": [
			"Démolition calculée au millimètre ! Adieu tes murs et ton équilibre, {target} !",
			"Un grand boum bien placé vaut mieux qu'un long discours, n'est-ce pas {target} ?",
			"Nettoyage express ! J'espère que {target} n'était pas attaché à cette case.",
		],
		"jaune": [
			"KABOUM !! Trop drôle ! {target} a fait un vol plané gratuit !",
			"J'adore la dynamite ! Ça fait des étincelles partout et {target} tourne en rond !",
			"BOUM ! Oups, j'ai peut-être mis un peu trop de poudre... hihi !",
		],
	},
	"trap_placed": {
		"bleu": [
			"Petit piège discret... je ne dirai pas où, mais bonne chance pour deviner !",
			"J'ai laissé un petit souvenir sur le plateau. Celui qui marche dessus va adorer.",
		],
		"rouge": [
			"Un piège digne d'un Roi ! Osez avancer pour voir qui saute en premier !",
			"J'ai miné le terrain ! Que les lâches tremblent !",
		],
		"vert": [
			"Piège armé... patience. Voyons quel naïf va tomber droit dedans, héhé.",
			"J'adore poser des surprises invisibles. Ne regardez surtout pas où je clique.",
		],
		"jaune": [
			"Chut, c'est un secret ! J'ai caché un truc super marrant par terre !",
			"Hihi, personne ne m'a vu poser ça ! (Enfin j'espère...)",
		],
	},
	"turret_placed": {
		"bleu": [
			"Tourelle en ligne ! Merci de respecter les distances de sécurité.",
			"Défense automatique activée. Qui veut tester son détecteur de mouvement ?",
		],
		"rouge": [
			"Ma mitrailleuse garde le trône ! Approchez si vous osez !",
			"Zone sous contrôle royal ! Le premier qui frôle cette case va voler !",
		],
		"vert": [
			"Sentinelle déployée, héhé ! Ce couloir est officiellement condamné.",
			"Un verrouillage parfait. Voyons qui aura le courage de passer par là...",
		],
		"jaune": [
			"Regardez mon nouveau jouet ! Elle fait rat-tat-tat sur tout le monde !",
			"Coucou la tourelle ! Attention, elle mord très fort si on s'approche !",
		],
	},
	"hammer_smash": {
		"bleu": [
			"Ton joli mur, {target} ? Pulvérisé. Passage VIP ouvert !",
			"Un mur devant moi ? Mon Marteau dit non, merci {target} !",
		],
		"rouge": [
			"RIEN NE M'ARRÊTE ! Ton mur est en miettes, {target} !",
			"CRAC ! Le Roi passe à travers les murs comme dans du beurre !",
		],
		"vert": [
			"Brèche ouverte ! Désolé pour ton chef-d'œuvre, {target}, il me gênait.",
			"Ton mur ne sert plus à grand-chose en poussière, hein {target} ?",
		],
		"jaune": [
			"CRAC BOUM ! Trop satisfaisant ! Désolé {target}, j'ai cassé ton mur !",
			"Marteau géant en action ! Plus de mur, plus de problème, youpi !",
		],
	},
	"gift_steal": {
		"bleu": [
			"Merci pour le bonus, {target} ! Premier arrivé, premier servi.",
			"Tu le voulais vraiment, {target} ? Trop lent, il est déjà dans ma poche !",
		],
		"rouge": [
			"Ce cadeau revient de droit au Roi ! Bas les pattes, {target} !",
			"Trop lent, {target} ! Ce bonus est à MOI !",
		],
		"vert": [
			"Pris juste sous le nez de {target}, héhé ! Exactement ce qu'il me fallait.",
			"Merci d'avoir chauffé la case cadeau pour moi, {target} !",
		],
		"jaune": [
			"Youpiii, un cadeau ! Désolé {target}, j'ai couru plus vite que toi !",
			"C'est mon anniversaire ! Et toi t'as rien, {target}, hihi !",
		],
	},
	"swap_used": {
		"bleu": [
			"Merci pour la place de VIP, {target} ! Tu gardes ma vieille case au fond ?",
			"Échange de génie ! Profite bien de la vue depuis là-bas, {target} !",
		],
		"rouge": [
			"Ta place m'appartient désormais, {target} ! Le Roi passe devant !",
			"Dégage de là, {target}, c'est MOI qui prends la tête !",
		],
		"vert": [
			"Petit échange tactique avec {target}... merci d'avoir fait tout le trajet pour moi !",
			"Tu gardes ma place, {target}, moi je prends ton avance. Équitable, non ?",
		],
		"jaune": [
			"Abracadabra ! On inverse, {target} ! Coucou, je suis devant maintenant !",
			"Hihi, merci pour le raccourci gratuit, {target} ! Bonne route depuis le fond !",
		],
	},
	"wall_recycle": {
		"bleu": ["Recyclage tactique ! Ce mur va servir à gâcher le tour de quelqu'un d'autre."],
		"rouge": ["Je reprends mon mur royal ! Quelqu'un va bientôt le recevoir sur le nez !"],
		"vert": ["Optimisation maximale ! Je récupère ce mur pour un meilleur coup bas."],
		"jaune": ["Hop, dans ma poche ! Je le repose bientôt, promis, hihi !"],
	},
	"jump_over": {
		"bleu": [
			"Pardon {target}, je passe au-dessus ! Fais attention à ta coiffure.",
			"Saut stylé par-dessus {target} ! Trop bas pour m'arrêter.",
		],
		"rouge": [
			"Baisse la tête, {target} ! Le Roi te saute par-dessus !",
			"Écarte-toi de mon chemin, {target}, tu me sers de tremplin !",
		],
		"vert": [
			"Hop, doublé par les airs ! Merci pour le coup de pouce, {target} !",
			"Trop lent pour me bloquer, {target} ! Je passe en mode kangourou.",
		],
		"jaune": [
			"Saute-mouton sur {target} ! Youpiii, coucou d'en haut !",
			"Boing ! Merci d'avoir fait le tabouret, {target}, hihi !",
		],
	},
	"ninja_used": {
		"bleu": ["Mode fantôme activé. Bonne chance pour me suivre, bande de curieux."],
		"rouge": ["Le Roi disparaît dans l'ombre ! Tremblez, vous ne saurez pas d'où je frappe !"],
		"vert": ["Fumigène ninja... héhé, faites comme si je n'étais pas là."],
		"jaune": ["Pfiou ! Je suis invisible ! Personne ne me voit... sauf peut-être mes pieds !"],
	},
	# --- NOUVELLES CATÉGORIES : DÉNONCIATION, ALLIANCES FOURBES & TRAHISONS ---
	"snitch_leader": {
		"bleu": [
			"ALERTE ! {target} n'est plus qu'à {dist} cases de la ligne, bloquez-le tout de suite !",
			"Hé la table, ouvrez les yeux ! {target} est à {dist} cases de gagner pendant que vous dormez !",
			"Je dénonce officiellement {target} : {dist} cases du bord ! Posez un mur devant lui !",
			"Psst, tout le monde ! Si personne n'arrête {target} ({dist} cases !), on a tous perdu !",
		],
		"rouge": [
			"SCANDALE ! {target} file vers la victoire à {dist} cases ! BLOQUEZ-LE IMMÉDIATEMENT !",
			"HÉ ! Regardez {target} ! Il est à {dist} cases de voler la couronne ! Tous sur lui !",
			"IMPOSSIBLE ! {target} est à {dist} cases de la ligne ! Mettez-lui tous vos murs dans la face !",
			"Réveillez-vous, bande de mous ! {target} va gagner dans {dist} cases si vous ne faites rien !",
		],
		"vert": [
			"Je dis ça, je dis rien... mais {target} est à {dist} cases de gagner. Juste pour info, héhé.",
			"Alerte rouge ! {target} essaie de passer en douce à {dist} cases du bord ! Fermez sa route !",
			"Petit rappel amical : {target} est à {dist} cases de la victoire. Visez-le, pas moi !",
			"Regardez bien {target} : encore {dist} cases et c'est fini ! Quelqu'un le stoppe ?",
		],
		"jaune": [
			"AU SECOURS ! {target} est à {dist} cases de la ligne ! Quelqu'un lui colle un mur sur le nez ?!",
			"OH OH ! Balance activée : {target} va gagner dans {dist} cases ! Arrêtez-le vite !",
			"HÉ TOUT LE MONDE ! {target} triche, il avance trop vite ! Il est à {dist} cases du bord !",
			"Vite vite vite ! {target} est à {dist} cases de gagner ! Moi j'ai rien dit mais bloquez-le !",
		],
	},
	"snitch_item": {
		"bleu": [
			"Méfiez-vous de {target}, il cache {item} dans sa poche ! Moi je préviens, c'est tout.",
			"Info sécurité : {target} vient de récupérer {item}. Ne lui tournez pas le dos !",
			"Regardez le sourire louche de {target}... il a {item} et il va s'en servir !",
		],
		"rouge": [
			"ALERTE ARME DANGEREUSE ! {target} a {item} ! Tout le monde le bloque !",
			"Hé ! {target} planque {item} ! Confisquez-lui ça avant qu'il ne vise le Roi !",
			"Méfiance totale ! {target} se balade avec {item} comme si de rien n'était !",
		],
		"vert": [
			"Dénonciation gratuite : {target} garde {item} en réserve. Très suspect, non ?",
			"Psst, la table ! {target} a {item}. Ce serait bête de le laisser approcher...",
			"Je balance sans aucune honte : {target} prépare un sale coup avec {item} !",
		],
		"jaune": [
			"HEEEY ! J'ai vu {target} cacher {item} ! J'ai pas balancé hein, ça dépassait de sa poche !",
			"Attention tout le monde, {target} a {item} ! Ne me regarde pas comme ça {target}, hihi !",
			"Ouh là là ! {target} a chopé {item} ! Protégez vos murs et vos fesses !",
		],
	},
	"alliance_propose": {
		"bleu": [
			"{ally}, on fait équipe contre {target} ? Promis je ne te bloque pas... juste après.",
			"Pacte temporaire, {ally} : on enferme {target}, et ensuite on règle nos comptes entre pros.",
			"Tous sur {target} ! {ally}, tu poses le mur, moi je... sécurise la victoire. Deal ?",
			"{ally}, alliance de 2 tours contre {target} ! Promis juré, zéro coup bas (ou presque).",
		],
		"rouge": [
			"{ally}, le Roi t'accorde l'honneur de bloquer {target} avec moi ! En échange, tu finis deuxième !",
			"Tous sur {target} ! {ally}, sacrifie tes murs contre lui pendant que je fonce !",
			"Alliance royale, {ally} ! On écrase {target} d'abord, je t'écraserai ensuite !",
			"{ally}, aide-moi à stopper {target} ! Si tu refuses, je te bloque aussi !",
		],
		"vert": [
			"{ally}, on s'allie contre {target} ! Toi tu le bloques, moi je... couvre tes arrières, héhé.",
			"Écoute {ally} : si on laisse {target} passer, on perd tous. Unissons nos coups bas !",
			"Tous sur {target} ! (Enfin surtout toi {ally}, moi j'ai un petit raccourci à prendre...)",
			"Pacte secret, {ally} : on muraille {target} jusqu'à demain, promis je ne te trahis pas !",
		],
		"jaune": [
			"Tous sur {target} ! (Enfin surtout toi {ally}, moi j'avance un tout petit peu, hihi !)",
			"{ally}, on fait une super équipe contre {target} ? Promis je te pose pas de banane... aujourd'hui !",
			"Hey {ally}, si tu bloques {target}, je deviens ton meilleur ami pour au moins 10 secondes !",
			"Alliance anti-{target}, {ally} ! Par contre si je gagne par accident, c'est pas de la triche !",
		],
	},
	"alliance_betrayal": {
		"bleu": [
			"HÉ ! C'est {leader} qui va gagner, pourquoi tu me bloques MOI, {actor} ?!",
			"Et notre alliance, {actor} ?! Traître un jour, traître toujours ! Je note ton nom.",
			"Sérieux {actor} ?! {leader} est à deux doigts du bord et c'est MOI que tu vises ?!",
		],
		"rouge": [
			"TRAHISON !! {actor} m'attaque dans le dos pendant que {leader} file vers la victoire !",
			"COMPLOT ! {actor} travaille en secret pour {leader} ! Vous allez tous le payer !",
			"QUOI ?! Tu me bloques MOI, {actor}, alors que {leader} est juste devant la ligne ?!",
		],
		"vert": [
			"Oh, la belle trahison de {actor} ! Pendant que {leader} rigole et avance tout seul...",
			"Bravo {actor}, magnifique coup de couteau dans le dos ! {leader} te dit merci !",
			"J'aurais dû me douter qu'une alliance avec {actor} durerait moins de 5 secondes...",
		],
		"jaune": [
			"HÉÉÉ ! On avait dit tous sur {leader}, pas sur moi, {actor} !! C'est pas du jeu !",
			"Aïe, trahi par {actor} ! En plus {leader} est en train de gagner là-bas !",
			"Traître ! Fourbe ! Vilain {actor} ! Je romps notre alliance de 3 secondes !",
		],
	},
	"near_win_call": {
		"bleu": [
			"ALERTE ! {target} est à deux doigts de gagner, posez TOUT devant lui !",
			"Urgence absolue ! Si personne ne bloque {target}, il franchit la ligne !",
		],
		"rouge": [
			"IMPOSSIBLE ! Bloquez {target} tout de suite, hors de question qu'il gagne !",
			"TOUT LE MONDE SUR {target} ! Sauvez l'honneur de l'arène !",
		],
		"vert": [
			"Alerte rouge ! Fermez la route de {target} ou c'est terminé pour nous tous !",
			"C'est maintenant ou jamais : murez {target} avant son prochain tour !",
		],
		"jaune": [
			"AU SECOURS ! {target} va gagner ! Vite, balancez des murs, des bananes, n'importe quoi !",
			"PANIQUE TOTALE ! {target} touche presque la ligne ! Arrêtez-le !",
		],
	},
	"tactical_alliance_wall": {
		"bleu": [
			"Psst {ally} ! Pose un mur devant {target} côté {goal_dir} ! Moi je bloque sa sortie au tour d'après.",
			"Plan génial {ally} : ferme le passage {goal_dir} de {target} avec ton mur ! Il ne passera jamais !",
			"{ally}, réveille-toi ! {target} file vers le {goal_dir} ({dist} cases !). Colle-lui un mur sous le nez !",
		],
		"rouge": [
			"ORDRE ROYAL, {ally} ! Plante un mur devant {target} vers le {goal_dir} pendant que je contourne !",
			"HÉ {ally} ! Ne gaspille pas ton tour : mure {target} côté {goal_dir}, il est à {dist} cases !",
			"{ally} ! Tu fermes la gauche de {target}, je ferme la droite ! On l'enferme pour de bon !",
		],
		"vert": [
			"Conseil stratégique {ally} : un mur bien placé devant {target} côté {goal_dir} et sa course est foutue, héhé !",
			"Psst {ally}... sacrifie un mur pour bloquer {target} vers le {goal_dir}. Je te jure que je ne t'enferme pas après !",
			"{ally}, alliance express ! Coupe l'accès {goal_dir} de {target} maintenant, on se battra après !",
		],
		"jaune": [
			"HÉ {ally} ! Pose un mur géant devant {target} vers le {goal_dir} ! Moi je fais le guet... en avançant, hihi !",
			"Vite {ally} ! {target} est à {dist} cases du {goal_dir} ! Claque un mur sur son chemin !",
			"Stratégie secrète {ally} : tu bloques {target} côté {goal_dir}, et on lui rigole au nez !",
		],
	},
	"tactical_alliance_item": {
		"bleu": [
			"{ally}, tu as {ally_item} ! Balance-le sur le chemin de {target} vers le {goal_dir}, c'est le moment !",
			"Hé {ally}, sors {ally_item} contre {target} ! Il est à {dist} cases de nous humilier tous !",
			"Astuce pro {ally} : vise {target} avec {ally_item} côté {goal_dir}, sinon il gagne au prochain tour !",
		],
		"rouge": [
			"{ally} ! Utilise {ally_item} sur {target} TOUT DE SUITE ! Le Roi exige son sabotage !",
			"Tu attends quoi {ally} ?! Claque {ally_item} sur {target} avant qu'il n'atteigne le {goal_dir} !",
			"HÉ {ally} ! Envoie {ally_item} dans les pieds de {target}, il file vers le {goal_dir} !",
		],
		"vert": [
			"Dis donc {ally}, {ally_item} serait PARFAIT contre {target} côté {goal_dir}... je dis ça, je dis rien, héhé.",
			"Psst {ally} ! Si tu gardes {ally_item}, {target} va gagner dans {dist} cases. Frappe-le maintenant !",
			"Alliance tactique {ally} : déchaîne {ally_item} sur {target}, je m'occupe de fermer derrière lui !",
		],
		"jaune": [
			"OUH ! {ally}, t'as {ally_item} !! Balance-le sur {target} vers le {goal_dir}, ça va être trop drôle !",
			"Vite {ally} ! Sors {ally_item} contre {target}, il est presque au {goal_dir} ! Boum !",
			"Hey {ally}, fais-lui goûter à {ally_item} ! {target} avance trop vite, c'est pas juste !",
		],
	},
	"tactical_sabotage_tip": {
		"bleu": [
			"Petit conseil malicieux, {ally} : arrête de me suivre et va plutôt piéger {leader} !",
			"Tu perds ton temps là-bas, {ally} ! C'est {leader} qui rigole en tête vers le {goal_dir} !",
		],
		"rouge": [
			"Ouvre les yeux {ally} ! {leader} se moque de nous tous ! Allez, bloque-le au lieu de dormir !",
			"Tu veux vraiment laisser {leader} gagner, {ally} ?! Pose un mur devant lui ou subis ma colère !",
		],
		"vert": [
			"Hé {ally}, entre nous... si tu bloques {leader} maintenant, tu auras peut-être une chance. Peut-être.",
			"Stratégie gratuite pour {ally} : oublie-moi et sabote la route de {leader} vers le {goal_dir} !",
		],
		"jaune": [
			"Hé {ally} ! Un petit oiseau m'a dit que {leader} allait gagner ! Colle-lui un mur sur le nez !",
			"Pssst {ally}, regarde {leader} qui fait le malin ! On lui gâche sa fête ensemble ?!",
		],
	},
}

const DIALOGUE_REPLIES: Dictionary = {
	"wall_block": {
		"bleu": [
			"Un mur ? Même pas peur, {actor}. Je contourne ça avec la classe.",
			"Bien tenté, {actor}, mais ton mur ne sauvera pas ta place.",
			"Oh, merci {actor}, j'avais justement envie de te rendre la pareille au prochain tour.",
		],
		"rouge": [
			"Sérieux, {actor} ?! Tu viens de signer ton arrêt de mort ludique !",
			"Ose encore bloquer le Roi, {actor} ! Je vais fracasser ce mur !",
			"GRRR ! Tout le monde a vu ce coup de lâche de {actor} !",
		],
		"vert": [
			"Intéressant, {actor}... dommage pour toi, j'ai déjà un plan B et un plan C.",
			"Tu ne fais que retarder ta propre défaite, {actor}. Je garde ton nom en tête.",
			"Bien joué, {actor}... j'espère que tu aimes les pièges surprises en retour.",
		],
		"jaune": [
			"Aïe mon nez ! C'est pas gentil, {actor} ! Je vais le dire à tout le monde !",
			"Oh non, un mur géant ! Pourquoi toujours moi, {actor} ?! Hihi... grrr !",
			"Tu vas voir, {actor}, dès que j'ai un Marteau, ton mur passe à la casserole !",
		],
	},
	"trap_hit_banana": {
		"bleu": [
			"Qui a laissé traîner cette banane ?! Ma coiffure est ruinée !",
			"Très drôle, {actor}... je rajoute deux murs spéciaux sur ta facture.",
			"J'ai glissé avec élégance, ok ?! Ne riez pas !",
		],
		"rouge": [
			"TRAHISON ! Une banane contre un Roi ?! {actor}, tu vas le payer cher !",
			"Je vais tous vous écraser ! Surtout toi, {actor}, rigolo de bas étage !",
			"C'est un complot fruitier ! Qui ose piéger le sol royal ?!",
		],
		"vert": [
			"Aïe ! Je ne l'avais pas vue venir celle-là... bien caché, {actor}.",
			"Quelle fourberie, {actor} ! J'applaudis, et je prépare ma vengeance.",
			"Trois cases en arrière pour une banane... mes statistiques pleurent.",
		],
		"jaune": [
			"WOUAAAAH ! J'ai glissé chef ! Hihi... ouille mes fesses !",
			"Hahaha... enfin non, C'EST PAS DRÔLE, {actor} ! C'était MA technique la banane !",
			"Youpi ? Non pas youpi ! Je suis reparti tout là-bas !",
		],
	},
	"trap_hit_blackhole": {
		"bleu": [
			"Non ! Tout ce chemin parfait aspiré ! {actor}, tu es officiellement mon ennemi n°1.",
			"Retour au départ ?! Quelle galère... je vais te faire payer ce Trou Noir, {actor} !",
		],
		"rouge": [
			"NOOON ! Mon avance royale ! {actor}, je déclare la guerre totale !",
			"INACCEPTABLE !! Un Trou Noir ?! C'est de la sorcellerie de lâche !",
		],
		"vert": [
			"Tous mes calculs à refaire... grrr ! Coup bas magistral, {actor}.",
			"Je reviens de loin, mais crois-moi {actor}, je n'oublierai pas ce vortex.",
		],
		"jaune": [
			"Où suis-je ?! Tout tourne ! Retour au début ?! NOOON !",
			"Mon cerveau fait des bulles ! {actor}, rends-moi mes cases tout de suite !",
		],
	},
	"turret_hit": {
		"bleu": [
			"Aïe ! Éteignez cette tourelle, ça pique sévère !",
			"Okay {actor}, belle mitrailleuse... mais je vais contourner ton joujou.",
		],
		"rouge": [
			"Comment cette ferraille ose-t-elle tirer sur le Roi ?! Détruisez-la !",
			"GRRR ! {actor}, ta mitrailleuse va finir en pièces détachées !",
		],
		"vert": [
			"Aïe ! Portée sous-estimée... bien placée, cette tourelle, {actor}.",
			"Touché, mais pas coulé ! Je garde mes distances désormais.",
		],
		"jaune": [
			"Aïe ouille ! Elle tire pour de vrai ! Je vois plein d'étoiles !",
			"Méchante machine ! Dis-lui d'arrêter, {actor} !",
		],
	},
	"dynamite_hit": {
		"bleu": [
			"Wouah ! Mes lunettes ont failli voler ! T'es un grand malade, {actor} !",
			"De la dynamite ?! Un peu de finesse, {actor}, voyons !",
		],
		"rouge": [
			"TU VAS ME LE PAYER, {actor} ! On ne dynamitera jamais la couronne !",
			"De la dynamite ?! Coup de lâche ! Reviens te battre à la loyale !",
		],
		"vert": [
			"Explosion imprévue... aïe ! Mon plan vient de partir en fumée.",
			"Brutal, mais efficace... tu viens de te faire un rival tenace, {actor}.",
		],
		"jaune": [
			"BOOM ! J'ai les oreilles qui sifflent ! Ça décoiffe ton truc, {actor} !",
			"Wouah, j'ai vu tout le stade depuis le plafond ! C'est quand même pas gentil !",
		],
	},
	"trap_placed": {
		"bleu": [
			"Je t'ai vu faire, {actor} ! Tout le monde, évitez ce coin-là !",
			"Pas très discret, {actor}... je parie que c'est une banane ou pire.",
		],
		"rouge": [
			"Un piège de lâche posé par {actor} ! Moi je ne tomberai jamais dedans !",
			"Regardez {actor} qui piège le terrain ! Quelle honte !",
		],
		"vert": [
			"Je mémorise exactement cette case, {actor}... merci pour l'indice.",
			"Hé la table, {actor} vient de miner ce couloir ! Ne passez pas là !",
		],
		"jaune": [
			"Oooh, c'est quoi que tu as caché là, {actor} ?! Je parie que ça fait BOUM !",
			"Alerte piège ! {actor} a posé un truc louche, faites gaffe !",
		],
	},
	"turret_placed": {
		"bleu": [
			"Okay, zone dangereuse repérée ! Tout le monde contourne le jouet de {actor}.",
			"Belle tourelle, {actor}... j'espère que quelqu'un a une Dynamite !",
		],
		"rouge": [
			"Pff, même pas peur de ta ferraille, {actor} ! Je passerai ailleurs !",
			"Une mitrailleuse ?! {actor} a tellement peur de moi qu'il sort l'artillerie !",
		],
		"vert": [
			"Intéressant placement, {actor}. Voyons qui sera assez naïf pour s'en approcher.",
			"Couloir verrouillé par {actor}... ça m'arrange si ça bloque les autres !",
		],
		"jaune": [
			"Alerte ! Tourelle méchante posée par {actor} ! Je reste très loin de là !",
			"Ouh là, elle bouge toute seule ! Moi je passe de l'autre côté !",
		],
	},
	"hammer_smash": {
		"bleu": [
			"Hé ! C'était mon meilleur mur, {actor} ! Vandale !",
			"Tout mon chef-d'œuvre architectural détruit en une seconde...",
		],
		"rouge": [
			"MON MUR ROYAL ! Comment oses-tu casser ça, {actor} ?!",
			"Tu vas me reconstruire ce mur de tes propres mains, {actor} !",
		],
		"vert": [
			"Mon mur stratégique en miettes... grrr, bien vu ce Marteau, {actor}.",
			"Je t'avais prévenu la table, {actor} avait un Marteau ! Personne ne m'écoute !",
		],
		"jaune": [
			"Oh non, mon joli mur ! Il l'a cassé en deux comme un biscuit !",
			"HÉ ! J'avais mis tout mon cœur dans ce mur, {actor} !",
		],
	},
	"gift_steal": {
		"bleu": [
			"Hé, j'allais le prendre ! Voleur de cadeaux, {actor} !",
			"Profite bien de ton bonus, {actor}, tout le monde va te surveiller maintenant.",
		],
		"rouge": [
			"C'était MON bonus ! Rends-moi ça tout de suite, {actor} !",
			"Honte à toi, {actor} ! Voler un cadeau sous le nez du Roi !",
		],
		"vert": [
			"À un tour près... profite bien, {actor}, ça ne te sauvera pas.",
			"Attention les autres, {actor} vient de se gaver de cadeaux !",
		],
		"jaune": [
			"Hé ! Moi aussi j'en veux un ! Partage un peu, {actor} !",
			"Bouuuh, {actor} pique tous les cadeaux ! Bloquez-le !",
		],
	},
	"swap_used": {
		"bleu": [
			"Hé ! Rends-moi ma case VIP, {actor} ! Coup de maître... grrr !",
			"Quoi ?! Je me retrouve tout au fond ?! {actor}, c'est personnel maintenant !",
		],
		"rouge": [
			"TRICHERIE ! Rends-moi ma place devant, {actor} !",
			"Un Échange sur le Roi ?! Haute trahison ! Je vais te rattraper !",
		],
		"vert": [
			"Quel retournement... je n'avais pas vu venir l'Échange de {actor} !",
			"Tout mon trajet offert à {actor}... je vais m'en souvenir très longtemps.",
		],
		"jaune": [
			"Attends, pourquoi je suis là-bas maintenant ?! C'est de la magie noire !",
			"HÉ ! {actor} m'a volé mes pieds ! Enfin ma case ! Rends-la !",
		],
	},
	"jump_over": {
		"bleu": ["Hé, fais attention à mes lunettes quand tu sautes, {actor} !"],
		"rouge": ["Ne saute JAMAIS par-dessus la couronne, {actor} ! Reviens ici !"],
		"vert": ["Profite de ton saut, {actor}... tu ne perds rien pour attendre."],
		"jaune": ["Wouah, quel saut ! Hé, attends-moi, {actor} !"],
	},
	"ninja_used": {
		"bleu": ["Ouh là, {actor} se croit invisible ! On voit quand même où tu marches, hein."],
		"rouge": ["Fumigène de lâche ! Montre-toi et affronte le Roi, {actor} !"],
		"vert": ["Intéressant... {actor} passe en furtif. Gardez l'œil sur lui, il prépare un coup !"],
		"jaune": ["Coucou {actor}, je te vois quand même en transparent ! Hihi, raté !"],
	},
	# --- RÉPLIQUES AUX DÉNONCIATIONS & ALLIANCES FOURBES ---
	"snitch_leader": {
		"bleu": [
			"C'est vrai ça ! Tous sur {target}, moi je... couvre le flanc opposé.",
			"D'accord, on bloque {target} ! Mais qui sacrifie son mur en premier ? Pas moi !",
			"Merci pour l'alerte ! {target}, ta petite balade s'arrête ici.",
		],
		"rouge": [
			"ENFIN quelqu'un de lucide ! Mettez tous vos murs devant {target} pendant que j'avance !",
			"C'est inadmissible ! Je m'occupe de {target}... enfin, faites-le d'abord !",
			"Bloquez {target} ! Hors de question qu'il gagne avant le Roi !",
		],
		"vert": [
			"Bien vu ! Si tout le monde bloque {target}, ça me laisse un boulevard libre, héhé...",
			"Je confirme, {target} est trop dangereux ! Posez vos murs devant lui, je vous regarde faire !",
			"Panique justifiée ! Bloquez son dernier couloir avant qu'il ne soit trop tard !",
		],
		"jaune": [
			"J'arrive avec mes murs ! Enfin si je ne glisse pas en route, hihi !",
			"OUAIS ! Tous contre {target} ! Et après on verra bien qui trahit qui !",
			"Vite vite, barrez la route à {target} ! Il a déjà le sourire du gagnant !",
		],
	},
	"snitch_item": {
		"bleu": [
			"Chut ! C'est juste un objet de décoration, rien à voir ici...",
			"Balance ! Moi qui voulais faire une belle surprise avec ça...",
			"Merci de prévenir toute l'arène, {actor}. Tu seras ma première cible.",
		],
		"rouge": [
			"De quoi tu te mêles, {actor} ?! Le Roi a le droit d'être armé !",
			"Arrête de cafter, {actor}, ou c'est TOI qui testes mon bonus en premier !",
			"C'est un outil royal tout à fait pacifique ! (Ou pas !)",
		],
		"vert": [
			"Oh, ce petit truc ? Ce n'est rien... sauf si tu continues de parler, {actor}.",
			"Quelle langue de vipère, {actor} ! Je garde ça spécialement pour toi maintenant.",
			"Tu balances mes secrets ? Très bien, je sais sur qui l'utiliser, héhé.",
		],
		"jaune": [
			"Hihi, je suis démasqué ! Mais vous ne saurez jamais sur qui je vais le lancer !",
			"Mais non, c'est juste un cadeau d'anniversaire ! Qui veut l'ouvrir en premier ?",
			"Bouuuh, {actor} est une balance ! C'est pas beau de cafarder !",
		],
	},
	"alliance_reply": {
		"bleu": [
			"Une alliance avec toi, {actor} ? D'accord, mais je garde un mur de secours rien que pour toi.",
			"Marché conclu contre {target} ! (Et dès qu'il est bloqué, je te double, {actor}.)",
			"Je t'aide contre {target}, {actor}, mais ne t'approche pas trop de mes cases.",
		],
		"rouge": [
			"Le Roi ne s'allie pas, il recrute des alliés temporaires ! Allez, bloque {target} !",
			"D'accord {actor}, on écrase {target} ensemble ! Mais c'est MOI le chef de l'alliance !",
			"Pacte accepté ! Si tu me trahis, {actor}, je te couvre de murs jusqu'à demain !",
		],
		"vert": [
			"Alliance validée, {actor} ! (Note mentale : le trahir dès qu'il tourne le dos, héhé...)",
			"Excellente idée, {actor} ! Toi tu prends les risques contre {target}, moi je profite.",
			"Pacte signé ! Enfin, au crayon à papier, pour pouvoir effacer vite fait...",
		],
		"jaune": [
			"OUI ! Super équipe anti-{target} ! Si je te bloque par erreur {actor}, c'est un accident, promis !",
			"D'accord {actor} ! On est meilleurs amis jusqu'au prochain virage, hihi !",
			"Top là {actor} ! On arrête {target} et après chacun pour soi !",
		],
	},
	"near_win_reply": {
		"bleu": [
			"Pose un mur devant {target}, vite ! On s'allie contre lui !",
			"Tous sur {target} ! On se disputera la victoire juste après !",
		],
		"rouge": [
			"Mettez TOUS vos murs devant {target} ! C'est un ordre royal !",
			"Bloquez {target} immédiatement, je prends le relais juste derrière !",
		],
		"vert": [
			"Bloquez le dernier couloir de {target} ! Si personne n'agit, c'est fini !",
			"Alliance d'urgence contre {target} ! (Je ne promets rien pour le tour suivant...)",
		],
		"jaune": [
			"J'arrive avec mes murs ! Vite vite, barrez la route à {target} !",
			"Tous sur {target} ! Quelqu'un a une banane ou un Trou Noir sous la main ?!",
		],
	},
	"near_win_leader": {
		"bleu": [
			"Faites vos petites alliances, vous n'arrivez même pas à vous mettre d'accord !",
			"Trop tard ! Pendant que vous complotez, la victoire est déjà à moi.",
			"Continuez de paniquer, j'adore cette ambiance avant de franchir la ligne !",
		],
		"rouge": [
			"Tremblez, complotistes ! Même à trois contre un, le Roi franchira la ligne !",
			"Inclinez-vous devant le vainqueur ! Vos petites alliances me font rire !",
			"Rien ne peut m'arrêter ! Préparez le tapis rouge !",
		],
		"vert": [
			"Oh, quelle touchante coalition... dommage que vous ayez deux tours de retard !",
			"Échec et mat imminent ! Continuez de vous accuser, ça m'arrange, héhé.",
			"Mon plan touche à sa fin, et vos alliances fourbes ne changeront rien !",
		],
		"jaune": [
			"Hihi, continuez de vous disputer, pendant ce temps j'avance tout droit !",
			"Youpiii, j'y suis presque ! Attrapez-moi si vous pouvez, bande de complotistes !",
			"Oups, j'ai failli entendre votre plan secret ! Trop tard, j'arrive au bord !",
		],
	},
	"tactical_alliance_reply": {
		"bleu": [
			"Reçu {actor} ! Je bloque {target} côté {goal_dir}, mais prépare un mur si ça déborde !",
			"Pas bête {actor} ! Je ralentis {target}, et dès qu'il recule... je te double, promis.",
			"Bien vu {actor} ! On verrouille le {goal_dir} de {target} ensemble, zéro pitié !",
		],
		"rouge": [
			"J'accepte ton plan {actor}, mais c'est MOI qui donne le coup de grâce à {target} !",
			"D'accord {actor}, je m'occupe de {target} ! Mais ne t'avise pas de bloquer le Roi ensuite !",
			"Bim ! On enferme {target} ensemble {actor}, et après je t'écrase en duel !",
		],
		"vert": [
			"Parfait {actor} ! Toi tu fais diversion, moi je verrouille la route de {target}, héhé...",
			"Excellente consigne {actor} ! Je piège le chemin de {target} (et peut-être le tien aussi).",
			"Compris {actor} ! On ruine la partie de {target} d'abord, on négociera après !",
		],
		"jaune": [
			"OUI CHEF {actor} ! Je file bloquer {target} ! (Enfin si je ne glisse pas en route, hihi !)",
			"Super plan {actor} !! On enferme {target} dans un labyrinthe géant !",
			"Reçu cinq sur cinq {actor} ! {target} ne verra rien venir !",
		],
	},
}

const LEAGUES: Array[Dictionary] = [
	{"name": "Bronze", "min": 0, "next": 250, "color": Color(0.84, 0.54, 0.28)},
	{"name": "Argent", "min": 250, "next": 550, "color": Color(0.78, 0.85, 0.94)},
	{"name": "Or", "min": 550, "next": 950, "color": Color(1.0, 0.84, 0.20)},
	{"name": "Diamant", "min": 950, "next": 1500, "color": Color(0.36, 0.92, 1.0)},
	{"name": "Maître", "min": 1500, "next": 99999, "color": Color(0.95, 0.36, 1.0)},
]

const GLOBAL_RIVAL_POOL: Array[Dictionary] = [
	{"name": "Kaito", "country": "JP", "skill": 0.86},
	{"name": "Léo_92", "country": "FR", "skill": 0.78},
	{"name": "SoraBlitz", "country": "KR", "skill": 0.92},
	{"name": "MinaCraft", "country": "CA", "skill": 0.80},
	{"name": "ThiagoBR", "country": "BR", "skill": 0.84},
	{"name": "NoraStar", "country": "DE", "skill": 0.82},
	{"name": "MateoRun", "country": "ES", "skill": 0.76},
	{"name": "ChloeWin", "country": "BE", "skill": 0.85},
	{"name": "AxelNova", "country": "CH", "skill": 0.88},
	{"name": "LucaFast", "country": "IT", "skill": 0.79},
	{"name": "ZoeSpark", "country": "UK", "skill": 0.83},
	{"name": "MaxTurbo", "country": "US", "skill": 0.81},
]

const ACCESSORIES: Array[Dictionary] = [
	{"id": "shades", "name": "Lunettes Pixel", "icon": "res://assets/ui/icon_shades.png"},
	{"id": "crown", "name": "Couronne Royale", "icon": "res://assets/ui/icon_crown.png"},
	{"id": "bandana", "name": "Bandeau Ninja", "icon": "res://assets/ui/icon_bandana.png"},
	{"id": "helmet", "name": "Casque Viking", "icon": "res://assets/ui/icon_helmet.png"},
]

const COSMETIC_SLOTS: Array[Dictionary] = [
	{"id": "hair", "label": "Coiffure"},
	{"id": "head", "label": "Chapeaux"},
	{"id": "eyes", "label": "Lunettes"},
	{"id": "audio", "label": "Audio"},
	{"id": "bandana", "label": "Bandanas"},
	{"id": "neck", "label": "Bijoux"},
	{"id": "wrists", "label": "Bracelets"},
	{"id": "back", "label": "Capes"},
	{"id": "aura", "label": "Effets"},
]

const COSMETIC_CATALOG: Array[Dictionary] = [
	# --- COIFFURES (hair) ---
	{
		"id": "pics_flamme",
		"slot": "hair",
		"name": "Pics Flamme",
		"desc": "Crinière en pics flamboyants sur le sommet.",
		"icon": "res://assets/ui/icon_profile.png",
		"unlock_level": 1,
		"color": Color(1.0, 0.48, 0.08),
		"color2": Color(1.0, 0.80, 0.16),
	},
	{
		"id": "pics_classique",
		"slot": "hair",
		"name": "Mèches Rebelles",
		"desc": "Trois mèches stylisées assorties à ta couleur.",
		"icon": "res://assets/ui/icon_profile.png",
		"unlock_level": 1,
		"color": Color(0.10, 0.56, 1.0),
		"color2": Color(0.44, 0.86, 1.0),
	},
	{
		"id": "ressort_malice",
		"slot": "hair",
		"name": "Ressort Malice",
		"desc": "Antenne spirale chromée rebondissante, signature de Vert.",
		"icon": "res://assets/ui/icon_profile.png",
		"unlock_level": 1,
		"color": Color(0.86, 0.92, 0.98),
		"color2": Color(0.24, 0.92, 0.24),
	},
	{
		"id": "meches_vagues",
		"slot": "hair",
		"name": "Mèches Ondulées",
		"desc": "Boucles soyeuses et cils compatibles avec les chapeaux.",
		"icon": "res://assets/ui/icon_profile.png",
		"unlock_level": 1,
		"color": Color(1.0, 0.44, 0.62),
		"color2": Color(1.0, 0.76, 0.84),
	},
	{
		"id": "boucle_rigolo",
		"slot": "hair",
		"name": "Mèche Bouclée",
		"desc": "Petite boucle rebondissante pleine d'énergie.",
		"icon": "res://assets/ui/icon_profile.png",
		"unlock_level": 1,
		"color": Color(1.0, 0.84, 0.18),
		"color2": Color(1.0, 0.95, 0.55),
	},
	{
		"id": "crete_volt",
		"slot": "hair",
		"name": "Crête Volt",
		"desc": "Cinq pointes électriques ultra dynamiques.",
		"icon": "res://assets/ui/icon_profile.png",
		"unlock_level": 1,
		"color": Color(0.62, 0.96, 0.14),
		"color2": Color(0.86, 1.0, 0.44),
	},
	{
		"id": "noeud_star",
		"slot": "hair",
		"name": "Nœud Star",
		"desc": "Grand nœud brillant et cils glamour.",
		"icon": "res://assets/ui/icon_profile.png",
		"unlock_level": 1,
		"color": Color(0.98, 0.22, 0.72),
		"color2": Color(1.0, 0.66, 0.88),
	},
	{
		"id": "moustache_baron",
		"slot": "hair",
		"name": "Moustache Baron",
		"desc": "Belle moustache sculptée façon stratège.",
		"icon": "res://assets/ui/icon_profile.png",
		"unlock_level": 1,
		"color": Color(0.36, 0.20, 0.10),
		"color2": Color(0.68, 0.42, 0.20),
	},

	# --- CHAPEAUX & CASQUETTES (head) ---
	{
		"id": "casquette_couronne_noire",
		"slot": "head",
		"name": "Casquette Couronne",
		"desc": "Casquette noire urbaine ornée d'une couronne d'or.",
		"icon": "res://assets/ui/icon_crown.png",
		"unlock_level": 1,
		"color": Color(0.12, 0.12, 0.16),
		"color2": Color(1.0, 0.82, 0.18),
	},
	{
		"id": "casquette_envers_blanche",
		"slot": "head",
		"name": "Casquette à l'Envers",
		"desc": "Casquette blanche portée à l'envers, style street.",
		"icon": "res://assets/ui/icon_helmet.png",
		"unlock_level": 1,
		"color": Color(0.96, 0.97, 1.0),
		"color2": Color(1.0, 0.56, 0.14),
	},
	{
		"id": "casquette_orange",
		"slot": "head",
		"name": "Casquette Solaire",
		"desc": "Casquette blanche à visière et emblème orange.",
		"icon": "res://assets/ui/icon_helmet.png",
		"unlock_level": 1,
		"color": Color(0.98, 0.98, 1.0),
		"color2": Color(1.0, 0.48, 0.08),
	},
	{
		"id": "bonnet_orange",
		"slot": "head",
		"name": "Bonnet Côtelé",
		"desc": "Bonnet en maille orange chaud et stylé.",
		"icon": "res://assets/ui/icon_helmet.png",
		"unlock_level": 1,
		"color": Color(1.0, 0.48, 0.08),
		"color2": Color(0.86, 0.34, 0.04),
	},
	{
		"id": "bob_noir",
		"slot": "head",
		"name": "Bob Noir",
		"desc": "Chapeau bob noir sobre et tendance.",
		"icon": "res://assets/ui/icon_helmet.png",
		"unlock_level": 1,
		"color": Color(0.14, 0.14, 0.19),
		"color2": Color(0.32, 0.34, 0.42),
	},
	{
		"id": "bob_blanc",
		"slot": "head",
		"name": "Bob Blanc",
		"desc": "Chapeau bob blanc éclatant pour briller dans l'arène.",
		"icon": "res://assets/ui/icon_helmet.png",
		"unlock_level": 1,
		"color": Color(0.96, 0.97, 1.0),
		"color2": Color(0.78, 0.82, 0.90),
	},
	{
		"id": "chapeau_fleuri",
		"slot": "head",
		"name": "Chapeau Fleuri",
		"desc": "Chapeau d'été rose saumon décoré d'une fleur.",
		"icon": "res://assets/ui/icon_crown.png",
		"unlock_level": 1,
		"color": Color(1.0, 0.36, 0.56),
		"color2": Color(1.0, 0.88, 0.58),
	},
	{
		"id": "couronne_royale",
		"slot": "head",
		"name": "Couronne Royale",
		"desc": "Couronne d'or sertie de gemmes sur le sommet.",
		"icon": "res://assets/ui/icon_crown.png",
		"unlock_level": 1,
		"color": Color(1.0, 0.82, 0.18),
		"color2": Color(1.0, 0.22, 0.30),
	},
	{
		"id": "chapeau_fedora",
		"slot": "head",
		"name": "Chapeau Fedora",
		"desc": "Fedora classique marron avec ruban sombre.",
		"icon": "res://assets/ui/icon_helmet.png",
		"unlock_level": 1,
		"color": Color(0.56, 0.30, 0.12),
		"color2": Color(0.18, 0.10, 0.06),
	},
	{
		"id": "casque_viking",
		"slot": "head",
		"name": "Casque Viking",
		"desc": "Calotte d'acier rivetée et cornes courbées.",
		"icon": "res://assets/ui/icon_helmet.png",
		"unlock_level": 1,
		"color": Color(0.76, 0.84, 0.96),
		"color2": Color(1.0, 0.82, 0.20),
	},
	{
		"id": "casque_chevalier",
		"slot": "head",
		"name": "Casque Chevalier",
		"desc": "Heaume d'acier avec cimier royal.",
		"icon": "res://assets/ui/icon_helmet.png",
		"unlock_level": 1,
		"color": Color(1.0, 0.44, 0.34),
		"color2": Color(0.84, 0.88, 0.96),
	},

	# --- LUNETTES (eyes) ---
	{
		"id": "lunettes_noires",
		"slot": "eyes",
		"name": "Solaires Noires",
		"desc": "Lunettes de soleil noires galbées ultra classe.",
		"icon": "res://assets/ui/icon_shades.png",
		"unlock_level": 1,
		"color": Color(0.12, 0.12, 0.16),
		"color2": Color(0.76, 0.82, 0.92),
	},
	{
		"id": "lunettes_orange",
		"slot": "eyes",
		"name": "Teintées Orange",
		"desc": "Monture noire et verres miroirs orange solaire.",
		"icon": "res://assets/ui/icon_shades.png",
		"unlock_level": 1,
		"color": Color(1.0, 0.48, 0.08),
		"color2": Color(0.12, 0.12, 0.16),
	},
	{
		"id": "lunettes_coeur",
		"slot": "eyes",
		"name": "Lunettes Cœur",
		"desc": "Monture blanche en forme de cœur, style star.",
		"icon": "res://assets/ui/icon_shades.png",
		"unlock_level": 1,
		"color": Color(0.98, 0.98, 1.0),
		"color2": Color(1.0, 0.36, 0.62),
	},
	{
		"id": "lunettes_pixel",
		"slot": "eyes",
		"name": "Lunettes Pixel",
		"desc": "Monture pixelisée culte avec reflets blancs.",
		"icon": "res://assets/ui/icon_shades.png",
		"unlock_level": 1,
		"color": Color(0.22, 0.76, 1.0),
		"color2": Color(0.98, 0.98, 1.0),
	},
	{
		"id": "lunettes_neon",
		"slot": "eyes",
		"name": "Monture Néon",
		"desc": "Monture néon orange vif aux verres fumés.",
		"icon": "res://assets/ui/icon_shades.png",
		"unlock_level": 1,
		"color": Color(1.0, 0.62, 0.12),
		"color2": Color(0.16, 0.12, 0.22),
	},
	{
		"id": "visiere_cyber",
		"slot": "eyes",
		"name": "Visière Cyber",
		"desc": "Masque néon futuriste à reflets cyan.",
		"icon": "res://assets/ui/icon_shades.png",
		"unlock_level": 1,
		"color": Color(0.14, 0.90, 1.0),
		"color2": Color(0.66, 0.22, 1.0),
	},
	{
		"id": "lunettes_volets",
		"slot": "eyes",
		"name": "Lunettes Volets",
		"desc": "Lunettes funky jaune électrique à lamelles.",
		"icon": "res://assets/ui/icon_shades.png",
		"unlock_level": 1,
		"color": Color(1.0, 0.86, 0.14),
		"color2": Color(1.0, 0.56, 0.12),
	},

	# --- AUDIO & ÉCOUTEURS (audio) ---
	{
		"id": "casque_noir_orange",
		"slot": "audio",
		"name": "Casque Noir & Orange",
		"desc": "Casque audio noir avec anneaux lumineux orange.",
		"icon": "res://assets/ui/icon_headphones.png",
		"unlock_level": 1,
		"color": Color(0.14, 0.14, 0.18),
		"color2": Color(1.0, 0.50, 0.10),
	},
	{
		"id": "casque_blanc_or",
		"slot": "audio",
		"name": "Casque Blanc & Or",
		"desc": "Casque studio blanc nacré aux finitions dorées.",
		"icon": "res://assets/ui/icon_headphones.png",
		"unlock_level": 1,
		"color": Color(0.96, 0.97, 1.0),
		"color2": Color(1.0, 0.80, 0.20),
	},
	{
		"id": "casque_orange_blanc",
		"slot": "audio",
		"name": "Casque Solaire",
		"desc": "Arceau orange vibrant et coussinets blancs.",
		"icon": "res://assets/ui/icon_headphones.png",
		"unlock_level": 1,
		"color": Color(1.0, 0.48, 0.08),
		"color2": Color(0.98, 0.98, 1.0),
	},
	{
		"id": "casque_dj_neon",
		"slot": "audio",
		"name": "Casque DJ Néon",
		"desc": "Casque acier sombre avec cercles LED cyan.",
		"icon": "res://assets/ui/icon_headphones.png",
		"unlock_level": 1,
		"color": Color(0.18, 0.90, 1.0),
		"color2": Color(0.24, 0.28, 0.38),
	},
	{
		"id": "ecouteurs_sans_fil",
		"slot": "audio",
		"name": "Écouteurs Sans Fil",
		"desc": "Écouteurs blancs discrets glissés aux oreilles.",
		"icon": "res://assets/ui/icon_headphones.png",
		"unlock_level": 1,
		"color": Color(0.96, 0.98, 1.0),
		"color2": Color(0.55, 0.88, 1.0),
	},

	# --- BANDANAS & FOULARDS (bandana) ---
	{
		"id": "bandana_orange",
		"slot": "bandana",
		"name": "Foulard Orange",
		"desc": "Bandana orange vif noué autour du cou.",
		"icon": "res://assets/ui/icon_bandana.png",
		"unlock_level": 1,
		"color": Color(1.0, 0.48, 0.08),
		"color2": Color(1.0, 0.78, 0.24),
	},
	{
		"id": "bandana_noir_couronne",
		"slot": "bandana",
		"name": "Foulard Couronne",
		"desc": "Bandana noir royal orné d'une couronne dorée.",
		"icon": "res://assets/ui/icon_bandana.png",
		"unlock_level": 1,
		"color": Color(0.12, 0.12, 0.16),
		"color2": Color(1.0, 0.82, 0.18),
	},
	{
		"id": "bandana_blanc_motif",
		"slot": "bandana",
		"name": "Foulard Blanc Doré",
		"desc": "Foulard blanc lumineux brodé de motifs dorés.",
		"icon": "res://assets/ui/icon_bandana.png",
		"unlock_level": 1,
		"color": Color(0.96, 0.97, 1.0),
		"color2": Color(1.0, 0.74, 0.20),
	},
	{
		"id": "bandana_damier",
		"slot": "bandana",
		"name": "Foulard Damier",
		"desc": "Bandana à damier orange et noir ultra dynamique.",
		"icon": "res://assets/ui/icon_bandana.png",
		"unlock_level": 1,
		"color": Color(1.0, 0.48, 0.08),
		"color2": Color(0.10, 0.10, 0.14),
	},
	{
		"id": "bandeau_tete_orange",
		"slot": "bandana",
		"name": "Bandeau de Tête",
		"desc": "Bandeau orange et noir noué sur le front.",
		"icon": "res://assets/ui/icon_bandana.png",
		"unlock_level": 1,
		"color": Color(1.0, 0.50, 0.10),
		"color2": Color(0.12, 0.12, 0.18),
	},
	{
		"id": "bandeau_ninja",
		"slot": "bandana",
		"name": "Bandeau Ninja",
		"desc": "Enroulé autour du front avec plaque métal.",
		"icon": "res://assets/ui/icon_bandana.png",
		"unlock_level": 1,
		"color": Color(0.24, 0.88, 0.36),
		"color2": Color(0.84, 0.88, 0.96),
	},

	# --- BIJOUX & CHAÎNES (neck) ---
	{
		"id": "chaine_or",
		"slot": "neck",
		"name": "Chaîne Or Royale",
		"desc": "Grosse chaîne en or avec pendentif Couronne.",
		"icon": "res://assets/ui/icon_necklace.png",
		"unlock_level": 1,
		"color": Color(1.0, 0.78, 0.14),
		"color2": Color(1.0, 0.92, 0.42),
	},
	{
		"id": "anneaux_or",
		"slot": "neck",
		"name": "Anneaux Dorés",
		"desc": "Grandes créoles dorées brillantes aux oreilles.",
		"icon": "res://assets/ui/icon_necklace.png",
		"unlock_level": 1,
		"color": Color(1.0, 0.82, 0.22),
		"color2": Color(1.0, 0.62, 0.12),
	},
	{
		"id": "chaine_et_anneaux",
		"slot": "neck",
		"name": "Parure Royale Or",
		"desc": "Chaîne couronne en or assortie aux créoles dorées.",
		"icon": "res://assets/ui/icon_necklace.png",
		"unlock_level": 1,
		"color": Color(1.0, 0.84, 0.18),
		"color2": Color(1.0, 0.36, 0.26),
	},
	{
		"id": "collier_etoile",
		"slot": "neck",
		"name": "Collier Étoile",
		"desc": "Chaîne dorée drapée avec médaillon saphir.",
		"icon": "res://assets/ui/icon_necklace.png",
		"unlock_level": 1,
		"color": Color(1.0, 0.86, 0.22),
		"color2": Color(0.20, 0.72, 1.0),
	},

	# --- BRACELETS & POIGNETS (wrists) ---
	{
		"id": "bracelets_or",
		"slot": "wrists",
		"name": "Bracelets Or",
		"desc": "Bracelets métalliques dorés de prestige aux deux poignets.",
		"icon": "res://assets/ui/icon_bracelet.png",
		"unlock_level": 1,
		"color": Color(1.0, 0.80, 0.14),
		"color2": Color(0.95, 0.96, 1.0),
	},
	{
		"id": "bracelets_perles_orange",
		"slot": "wrists",
		"name": "Perles Noir & Orange",
		"desc": "Bracelets de perles noires, blanches et orange.",
		"icon": "res://assets/ui/icon_bracelet.png",
		"unlock_level": 1,
		"color": Color(1.0, 0.50, 0.10),
		"color2": Color(0.12, 0.12, 0.16),
	},
	{
		"id": "bracelets_perles_blanc",
		"slot": "wrists",
		"name": "Perles Blanc & Or",
		"desc": "Bracelets de perles nacrées et dorées.",
		"icon": "res://assets/ui/icon_bracelet.png",
		"unlock_level": 1,
		"color": Color(0.96, 0.97, 1.0),
		"color2": Color(1.0, 0.80, 0.20),
	},
	{
		"id": "bracelets_led",
		"slot": "wrists",
		"name": "Bracelets LED",
		"desc": "Anneaux lumineux cyan ajustés aux deux poignets.",
		"icon": "res://assets/ui/icon_bracelet.png",
		"unlock_level": 1,
		"color": Color(0.18, 0.94, 1.0),
		"color2": Color(0.22, 0.26, 0.38),
	},
	{
		"id": "bracelets_cloutes",
		"slot": "wrists",
		"name": "Bracelets Cloutés",
		"desc": "Manchettes sombres à pointes métalliques.",
		"icon": "res://assets/ui/icon_bracelet.png",
		"unlock_level": 1,
		"color": Color(0.86, 0.42, 1.0),
		"color2": Color(0.14, 0.14, 0.20),
	},

	# --- CAPES (back) ---
	{
		"id": "cape_noir_orange",
		"slot": "back",
		"name": "Cape Noire & Orange",
		"desc": "Cape noire stylisée doublée d'orange flamboyant.",
		"icon": "res://assets/ui/icon_cape.png",
		"unlock_level": 1,
		"color": Color(0.12, 0.12, 0.16),
		"color2": Color(1.0, 0.48, 0.08),
	},
	{
		"id": "cape_blanc_orange",
		"slot": "back",
		"name": "Cape Blanche & Orange",
		"desc": "Cape blanche élégante bordée d'orange vif.",
		"icon": "res://assets/ui/icon_cape.png",
		"unlock_level": 1,
		"color": Color(0.96, 0.97, 1.0),
		"color2": Color(1.0, 0.50, 0.10),
	},
	{
		"id": "cape_noir_couronne",
		"slot": "back",
		"name": "Cape Couronne Noire",
		"desc": "Cape noire impériale frappée d'une couronne d'or.",
		"icon": "res://assets/ui/icon_cape.png",
		"unlock_level": 1,
		"color": Color(0.10, 0.10, 0.15),
		"color2": Color(1.0, 0.82, 0.18),
	},
	{
		"id": "cape_orange_noir",
		"slot": "back",
		"name": "Cape Flamme",
		"desc": "Cape orange solaire aux bordures sombres.",
		"icon": "res://assets/ui/icon_cape.png",
		"unlock_level": 1,
		"color": Color(1.0, 0.46, 0.08),
		"color2": Color(0.14, 0.12, 0.18),
	},
	{
		"id": "cape_blanc_couronne",
		"slot": "back",
		"name": "Cape Couronne Blanche",
		"desc": "Cape blanche de champion ornée d'une couronne d'or.",
		"icon": "res://assets/ui/icon_cape.png",
		"unlock_level": 1,
		"color": Color(0.98, 0.98, 1.0),
		"color2": Color(1.0, 0.80, 0.16),
	},
	{
		"id": "cape_royale",
		"slot": "back",
		"name": "Cape Royale",
		"desc": "Velours cramoisi, col hermine et fermoir d'or.",
		"icon": "res://assets/ui/icon_cape.png",
		"unlock_level": 1,
		"color": Color(0.94, 0.16, 0.24),
		"color2": Color(0.98, 0.98, 1.0),
	},
	{
		"id": "cape_heroique",
		"slot": "back",
		"name": "Cape Étoile",
		"desc": "Cape de champion assortie à ta couleur.",
		"icon": "res://assets/ui/icon_cape.png",
		"unlock_level": 1,
		"color": Color(0.24, 0.82, 1.0),
		"color2": Color(1.0, 0.84, 0.20),
	},

	# --- EFFETS SPÉCIAUX (aura) ---
	{
		"id": "aureole_neon",
		"slot": "aura",
		"name": "Auréole Néon",
		"desc": "Anneau lumineux flottant au-dessus du héros.",
		"icon": "res://assets/ui/icon_xp.png",
		"unlock_level": 1,
		"color": Color(0.38, 1.0, 0.48),
		"color2": Color(0.84, 1.0, 0.72),
	},
	{
		"id": "aura_flamme",
		"slot": "aura",
		"name": "Aura Flamme",
		"desc": "Flammes d'énergie néon autour du pion.",
		"icon": "res://assets/ui/icon_dynamite.png",
		"unlock_level": 1,
		"color": Color(1.0, 0.56, 0.14),
		"color2": Color(1.0, 0.84, 0.24),
	},
	{
		"id": "ailes_ange",
		"slot": "aura",
		"name": "Ailes Célestes",
		"desc": "Ailes lumineuses fixées dans le dos.",
		"icon": "res://assets/ui/icon_wings.png",
		"unlock_level": 1,
		"color": Color(0.32, 0.92, 1.0),
		"color2": Color(0.85, 0.98, 1.0),
	},
	{
		"id": "ailes_demon",
		"slot": "aura",
		"name": "Ailes de Démon",
		"desc": "Ailes pourpres acérées fixées dans le dos.",
		"icon": "res://assets/ui/icon_wings.png",
		"unlock_level": 1,
		"color": Color(1.0, 0.20, 0.32),
		"color2": Color(0.45, 0.08, 0.16),
	},
]

const COLLECTION_ITEMS: Array[Dictionary] = [
	# Trophées (6)
	{"id": "roi_mur", "tab": "trophees", "name": "Roi du Mur", "desc": "Pose 5 murs en partie", "icon": "res://assets/ui/icon_wall.png", "stat": "walls_placed", "goal": 0},
	{"id": "maitre_ninja", "tab": "trophees", "name": "Maître Ninja", "desc": "Utilise 1 Fumigène Ninja", "icon": "res://assets/ui/icon_ninja.png", "stat": "ninja_used", "goal": 1},
	{"id": "piegeur_fou", "tab": "trophees", "name": "Piégeur Fou", "desc": "Pose 3 pièges sur le plateau", "icon": "res://assets/ui/icon_dynamite.png", "stat": "traps_placed", "goal": 3},
	{"id": "roi_banane", "tab": "trophees", "name": "Roi de la Banane", "desc": "Fais glisser 1 rival", "icon": "res://assets/ui/icon_banana.png", "stat": "bananas_triggered", "goal": 1},
	{"id": "top_rival", "tab": "trophees", "name": "Top Rival", "desc": "Remporte 3 victoires", "icon": "res://assets/ui/icon_trophy.png", "stat": "wins", "goal": 3},
	{"id": "vortex_supreme", "tab": "trophees", "name": "Vortex Suprême", "desc": "Déploie 2 Trous Noirs", "icon": "res://assets/ui/icon_blackhole.png", "stat": "blackholes_used", "goal": 2},
	# Badges (6)
	{"id": "maitre_laby", "tab": "badges", "name": "Maître du Labyrinthe", "desc": "Badge fondateur de l'Arène", "icon": "res://assets/ui/icon_crown.png", "stat": "matches_played", "goal": 0},
	{"id": "briseur_murs", "tab": "badges", "name": "Briseur de Murs", "desc": "Fracasse 2 murs au Marteau", "icon": "res://assets/ui/icon_hammer.png", "stat": "walls_smashed", "goal": 2},
	{"id": "coup_maitre", "tab": "badges", "name": "Coup de Maître", "desc": "Gagne ta première partie", "icon": "res://assets/ui/icon_xp.png", "stat": "wins", "goal": 1},
	{"id": "mitrailleur", "tab": "badges", "name": "Défenseur Turbo", "desc": "Utilise 5 pouvoirs spéciaux", "icon": "res://assets/ui/icon_turret.png", "stat": "powers_used", "goal": 5},
	{"id": "stratege_or", "tab": "badges", "name": "Stratège d'Or", "desc": "Atteins 250 Trophées Classés", "icon": "res://assets/ui/icon_trophy.png", "stat": "trophies", "goal": 250},
	{"id": "legende_mawa", "tab": "badges", "name": "Légende Mawa", "desc": "Joue 10 parties complètes", "icon": "res://assets/ui/icon_play_sword.png", "stat": "matches_played", "goal": 10},
	# Cosmétiques phares
	{"id": "cos_shades", "tab": "cosmetiques", "cosmetic_id": "lunettes_pixel", "name": "Lunettes Pixel", "desc": "Disponible immédiatement", "icon": "res://assets/ui/icon_shades.png", "stat": "level", "goal": 1},
	{"id": "cos_cap", "tab": "cosmetiques", "cosmetic_id": "casquette_couronne_noire", "name": "Casquette Couronne", "desc": "Disponible immédiatement", "icon": "res://assets/ui/icon_crown.png", "stat": "level", "goal": 1},
	{"id": "cos_crown", "tab": "cosmetiques", "cosmetic_id": "couronne_royale", "name": "Couronne Royale", "desc": "Disponible immédiatement", "icon": "res://assets/ui/icon_crown.png", "stat": "level", "goal": 1},
	{"id": "cos_collier", "tab": "cosmetiques", "cosmetic_id": "chaine_or", "name": "Chaîne Or Royale", "desc": "Disponible immédiatement", "icon": "res://assets/ui/icon_necklace.png", "stat": "level", "goal": 1},
	{"id": "cos_audio", "tab": "cosmetiques", "cosmetic_id": "casque_noir_orange", "name": "Casque Noir & Orange", "desc": "Disponible immédiatement", "icon": "res://assets/ui/icon_headphones.png", "stat": "level", "goal": 1},
	{"id": "cos_cape", "tab": "cosmetiques", "cosmetic_id": "cape_noir_couronne", "name": "Cape Couronne Noire", "desc": "Disponible immédiatement", "icon": "res://assets/ui/icon_cape.png", "stat": "level", "goal": 1},
	{"id": "cos_viking", "tab": "cosmetiques", "cosmetic_id": "casque_viking", "name": "Casque Viking", "desc": "Atteins Niv. 3 (500 XP)", "icon": "res://assets/ui/icon_helmet.png", "stat": "level", "goal": 3},
	{"id": "cos_flamme", "tab": "cosmetiques", "cosmetic_id": "aura_flamme", "name": "Aura Flamme", "desc": "Atteins Niv. 4 (750 XP)", "icon": "res://assets/ui/icon_dynamite.png", "stat": "level", "goal": 4},
	{"id": "cos_ailes", "tab": "cosmetiques", "cosmetic_id": "ailes_ange", "name": "Ailes Célestes", "desc": "Atteins Niv. 5 (1000 XP)", "icon": "res://assets/ui/icon_wings.png", "stat": "level", "goal": 5},
]

const DEFAULT_RANKED_PROFILE: Dictionary = {
	"schemaVersion": 2,
	"trophies": 120,
	"wins": 0,
	"matches": 0,
	"win_streak": 0,
	"best_streak": 0,
	"loss_streak": 0,
	"league_index": 0,
	"season_races": 0,
	"season_points": 0,
	"season_number": 1,
	"legend_crowns": 0,
	"season_history": [],
}

const DEFAULT_EQUIPPED_COSMETICS: Dictionary = {
	"hair": "none",
	"head": "none",
	"eyes": "none",
	"audio": "none",
	"bandana": "none",
	"neck": "none",
	"wrists": "none",
	"back": "none",
	"aura": "none",
}

const DEFAULT_CHAR_OUTFITS: Dictionary = {
	"bleu": {"hair": "HAIR_TUFTS_001", "eyes": "EYE_PIXEL_001", "neck": "NECK_CHAIN_CROWN_001", "left_wrist": "WRIST_GOLD_CHAIN_G_001", "right_wrist": "WRIST_GOLD_CHAIN_D_001"},
	"rouge": {"head": "HEAD_CROWN_ROYAL_001", "cape": "CAPE_ROYAL_001", "neck": "NECK_ROYAL_SET_001", "left_wrist": "WRIST_GOLD_CHAIN_G_001", "right_wrist": "WRIST_GOLD_CHAIN_D_001"},
	"vert": {"hair": "HAIR_NINJA_EARS_001", "face": "FACE_NINJA_HEADBAND_001", "neck": "NECK_CHAIN_STAR_001"},
	"jaune": {"hair": "HAIR_FLAME_001", "audio": "AUDIO_DJ_NEON_001", "eyes": "EYE_SHADES_001", "left_wrist": "WRIST_GOLD_CHAIN_G_001", "right_wrist": "WRIST_GOLD_CHAIN_D_001"},
	"noir": {"head": "casquette_couronne_noire", "neck": "chaine_or", "wrists": "bracelets_perles_orange"},
	"blanc": {"head": "casquette_envers_blanche", "neck": "chaine_or", "wrists": "bracelets_perles_blanc"},
	"orange": {"hair": "pics_flamme", "eyes": "lunettes_noires", "wrists": "bracelets_perles_orange"},
	"violet": {"head": "bonnet_orange", "audio": "casque_dj_neon"},
	"cyan": {"eyes": "visiere_cyber", "wrists": "bracelets_led"},
	"magenta": {"hair": "noeud_star", "eyes": "lunettes_coeur"},
	"vert_lime": {"hair": "crete_volt", "bandana": "bandeau_ninja"},
	"rose_saumon": {"hair": "meches_vagues", "head": "chapeau_fleuri", "neck": "anneaux_or"},
	"marron_chocolat": {"hair": "moustache_baron", "head": "chapeau_fedora"},
	"gris_anthracite": {"audio": "casque_noir_orange", "bandana": "bandana_noir_couronne"},
	"indigo": {"hair": "meches_vagues", "neck": "anneaux_or", "eyes": "lunettes_orange"},
	"turquoise": {"head": "casquette_orange", "eyes": "lunettes_volets"},
}

const TEAM_META: Array[Dictionary] = [
	{"id": 0, "name": "Équipe AZUR", "short": "AZUR", "color": Color(0.06, 0.56, 1.0), "bg": Color(0.06, 0.24, 0.48)},
	{"id": 1, "name": "Équipe FLAMME", "short": "FLAMME", "color": Color(1.0, 0.22, 0.44), "bg": Color(0.46, 0.10, 0.20)},
]

const DEFAULT_PLAYER_PROFILE: Dictionary = {
	"schemaVersion": 7,
	"pseudo": "BlueMaster",
	"avatar_index": 0,
	"accessory": "shades",
	"mawa_coins": 1200,
	"owned_cosmetics": [],
	"equipped_cosmetics": {
		"hair": "HAIR_TUFTS_001",
		"head": "none",
		"eyes": "EYE_PIXEL_001",
		"face": "none",
		"audio": "none",
		"neck": "NECK_CHAIN_CROWN_001",
		"chest": "none",
		"left_hand": "none",
		"right_hand": "none",
		"left_wrist": "WRIST_GOLD_CHAIN_G_001",
		"right_wrist": "WRIST_GOLD_CHAIN_D_001",
		"cape": "none",
		"back_gear": "none",
		"legs": "none",
		"feet": "FEET_SNEAKER_CLASSIC_001",
		"feet_fx": "none",
		"body_skin": "SKIN_VELVET_CLASSIC_001",
		"aura": "none",
		"trail": "TRAIL_COMET_001",
		"spawn_fx": "SPAWN_BEAM_001",
		"impact_fx": "none",
		"victory_fx": "VICTORY_ROYAL_001",
		"signature": "none",
		"variants": {"feet": "match", "trail": "blue", "spawn_fx": "cyan"},
		"custom_color_enabled": false,
		"custom_color": "085cff",
		"custom_accent": "47e6ff",
	},
	"char_outfits": {},
	"saved_looks": [],
	"missions": [],
	"hero_mastery": {},
	"daily_spin_date": "",
	"tutorial_completed": false,
	"favorite_emote": 0,
	"title": "Maître du Labyrinthe",
	"xp": 250,
	"matches_played": 0,
	"wins": 0,
	"traps_placed": 0,
	"blackholes_used": 0,
	"walls_placed": 0,
	"walls_smashed": 0,
	"bananas_triggered": 0,
	"powers_used": 0,
	"ninja_used": 0,
	"camp_rotation_bag": [],
	"last_camp_rotation": 0,
	"camp_mirror_toggle": false,
	"arena_rotation_bag": [],
	"last_random_arena_id": "",
}

const DEFAULT_APP_SETTINGS: Dictionary = {
	"schemaVersion": 3,
	"sound_enabled": true,
	"master_volume": 0.88,
	"music_volume": 0.78,
	"sfx_volume": 0.82,
	"ambience_volume": 0.65,
	"voice_volume": 0.42,
	"vibrations": true,
	"language": "Français",
	"notif_invites": true,
	"notif_turn": true,
	"notif_rewards": true,
	"colorblind_mode": false,
	"large_text": false,
	"chatter_level": "equilibre",
	"character_voices": true,
	"fx_quality": "high_quality",
	"bot_difficulty": "auto_league",
}

signal dialogue_settings_changed
signal profile_loaded
signal settings_changed
signal missions_changed

var game_mode: String = "local" # "local", "ranked", or "salon"
var team_mode: String = "ffa" # "ffa", "2v2_cross" (4 camps), or "2v2_camp" (2 shared camps / 2 colors)
var team_mode_2v2: bool = false
var bot_difficulty: String = "auto_league"
var arena_modifiers_enabled: bool = true
var tutorial_match_active: bool = false
var player_count: int = 4
var slot_configs: Array[Dictionary] = []

# Custom Salon settings
var salon_room_code: String = "K7MA"
var salon_walls_override: int = 0 # 0 = auto, else 5 / 7 / 10
var salon_turn_duration: float = TURN_DURATION
var powers_enabled: bool = true
var selected_arena_id: String = ArenaCatalog.RANDOM_ID # "random" or one of the 6 arena IDs
var active_arena_id: String = ArenaCatalog.DEFAULT_ARENA_ID
var active_camp_rotation: int = 0
var active_camp_mirror: bool = false
var _camp_layout_prepared: bool = false

# Persistent profiles, settings, history & notifications
var ranked_profile: Dictionary = DEFAULT_RANKED_PROFILE.duplicate(true)
var player_profile: Dictionary = DEFAULT_PLAYER_PROFILE.duplicate(true)
var app_settings: Dictionary = DEFAULT_APP_SETTINGS.duplicate(true)
var match_history: Array[Dictionary] = []
var notifications: Array[Dictionary] = [
	{
		"id": "notif_daily_rewards",
		"title": "Bonus quotidien & Roue",
		"body": "Récupère ta récompense quotidienne sécurisée et lance ta Roue gratuite !",
		"time": "Aujourd'hui",
		"action": "open_rewards",
		"read": false,
	},
	{
		"id": "reward_welcome",
		"title": "Cosmétiques 3D prêts",
		"body": "Équipe tes Lunettes, Couronne, Collier et Bracelets dans le Studio 3D !",
		"time": "Aujourd'hui",
		"action": "open_studio",
		"read": false,
	},
	{
		"id": "league_tip",
		"title": "Multijoueur & Même Appareil",
		"body": "Crée un salon en ligne en 1 clic ou joue jusqu'à 4 sur cet appareil !",
		"time": "Aujourd'hui",
		"action": "open_local4",
		"read": false,
	},
]
var _profile_loaded: bool = false
var _profile_modified_locally: bool = false
var _unsub_auto_save: Callable

# Audio & dialogue settings (mirrored with app_settings for full backward compatibility)
var sound_enabled: bool = true
var master_volume: float = 0.88
var music_volume: float = 0.78
var sfx_volume: float = 0.82
var ambience_volume: float = 0.65
var voice_volume: float = 0.42
var chatter_level: String = "equilibre"
var character_voices_enabled: bool = true

# Match summary & Killcam data for VictoryScreen
var last_match_stats: Dictionary = {
	"winner_id": 0,
	"winner_name": "BlueMaster",
	"winner_char_id": "bleu",
	"winner_color": Color(0.14, 0.62, 1.0),
	"winner_avatar": "res://assets/ui/avatar_bleu.png",
	"winner_cosmetics": {},
	"human_won": true,
	"xp_gained": 350,
	"old_level": 2,
	"new_level": 3,
	"newly_unlocked_cosmetics": [],
	"turns_played": 0,
	"walls_placed": 0,
	"traps_triggered": 0,
	"powers_used": 0,
	"players": [],
	"game_mode": "local",
	"ranked_result": {},
	"key_moment": "Coup décisif sur la ligne d'arrivée !",
	"key_actor_char_id": "bleu",
	"key_actor_name": "BlueMaster",
	"match_events": [],
}

func _ready() -> void:
	reset_lobby_defaults()
	generate_room_code()
	_load_profiles()
	_unsub_auto_save = PillowfortStorage.on_auto_save(func(_reason: String) -> Dictionary:
		return {
			"ranked_profile": ranked_profile.duplicate(true),
			"player_profile": player_profile.duplicate(true),
			"app_settings": app_settings.duplicate(true),
			"match_history": match_history.duplicate(true),
		}
	, {"intervalMs": 15000})

func _exit_tree() -> void:
	if _unsub_auto_save.is_valid():
		_unsub_auto_save.call()

func _finite_int(val: Variant, fallback: int, min_v: int = 0) -> int:
	if val is int or val is float:
		var f := float(val)
		if not is_nan(f) and not is_inf(f):
			return maxi(min_v, int(roundf(f)))
	return fallback

func _load_profiles() -> void:
	var res: Dictionary = await PillowfortStorage.get_value("ranked_profile", null)
	var data: Dictionary = DEFAULT_RANKED_PROFILE.duplicate(true)
	if res.get("ok", false) and res.get("data") is Dictionary:
		var raw: Dictionary = res["data"]
		data["trophies"] = _finite_int(raw.get("trophies"), int(DEFAULT_RANKED_PROFILE["trophies"]), 0)
		data["wins"] = _finite_int(raw.get("wins"), 0, 0)
		data["matches"] = _finite_int(raw.get("matches"), 0, 0)
		data["win_streak"] = _finite_int(raw.get("win_streak"), 0, 0)
		data["best_streak"] = _finite_int(raw.get("best_streak"), 0, 0)
		data["loss_streak"] = _finite_int(raw.get("loss_streak"), 0, 0)
		if raw.has("league_index"):
			data["league_index"] = _finite_int(raw.get("league_index"), 0, 0)
		data["season_races"] = _finite_int(raw.get("season_races"), 0, 0)
		data["season_points"] = _finite_int(raw.get("season_points"), 0, 0)
		data["season_number"] = _finite_int(raw.get("season_number"), 1, 1)
		data["legend_crowns"] = _finite_int(raw.get("legend_crowns"), 0, 0)
		if raw.get("season_history") is Array:
			data["season_history"] = (raw["season_history"] as Array).duplicate(true)
	ranked_profile = LeagueSeasonSystem.ensure_season_fields(data)

	var pres: Dictionary = await PillowfortStorage.get_value("player_profile", null)
	var pdata: Dictionary = DEFAULT_PLAYER_PROFILE.duplicate(true)
	if pres.get("ok", false) and pres.get("data") is Dictionary:
		var praw: Dictionary = pres["data"]
		var ps := str(praw.get("pseudo", DEFAULT_PLAYER_PROFILE["pseudo"])).strip_edges()
		if not ps.is_empty():
			pdata["pseudo"] = ps.substr(0, 16)
		pdata["avatar_index"] = posmod(_finite_int(praw.get("avatar_index"), 0, 0), CHARACTERS.size())
		var acc := str(praw.get("accessory", "crown"))
		if acc in ["shades", "crown", "bandana", "helmet"]:
			pdata["accessory"] = acc
		pdata["favorite_emote"] = posmod(_finite_int(praw.get("favorite_emote"), 0, 0), EMOTES.size())
		var ttl := str(praw.get("title", DEFAULT_PLAYER_PROFILE["title"])).strip_edges()
		if not ttl.is_empty():
			pdata["title"] = ttl
		for stat_k in ["xp", "mawa_coins", "matches_played", "wins", "traps_placed", "blackholes_used", "walls_placed", "walls_smashed", "bananas_triggered", "powers_used", "ninja_used"]:
			pdata[stat_k] = _finite_int(praw.get(stat_k), int(DEFAULT_PLAYER_PROFILE[stat_k]), 0)
		var owned_arr: Array[String] = []
		if praw.get("owned_cosmetics") is Array:
			for oid in praw["owned_cosmetics"]:
				var rid := CustomizationCatalog.resolve_id(str(oid))
				if rid != "none" and not (rid in owned_arr):
					owned_arr.append(rid)
		pdata["owned_cosmetics"] = owned_arr

		var saved_ver: int = _finite_int(praw.get("schemaVersion"), 1, 1)
		var raw_eq: Dictionary = praw.get("equipped_cosmetics", {}) if praw.get("equipped_cosmetics") is Dictionary else {}
		var eq: Dictionary = CustomizationCatalog.normalize_loadout(raw_eq)
		var co: Dictionary = {}
		if praw.get("char_outfits") is Dictionary:
			for ck in praw["char_outfits"]:
				if praw["char_outfits"][ck] is Dictionary:
					co[ck] = CustomizationCatalog.serialize_loadout(CustomizationCatalog.normalize_loadout(praw["char_outfits"][ck]))
		var loaded_ch := get_character(int(pdata["avatar_index"]))
		var loaded_cid := str(loaded_ch["char_id"])
		if saved_ver < 5:
			eq = get_default_outfit_for_char(loaded_cid)
		pdata["equipped_cosmetics"] = CustomizationCatalog.serialize_loadout(eq)
		if not co.has(loaded_cid):
			co[loaded_cid] = pdata["equipped_cosmetics"].duplicate(true)
		pdata["char_outfits"] = co

		var slooks: Array[Dictionary] = []
		if praw.get("saved_looks") is Array and not (praw["saved_looks"] as Array).is_empty():
			for lk in praw["saved_looks"]:
				if lk is Dictionary:
					var lcopy: Dictionary = (lk as Dictionary).duplicate(true)
					lcopy["cosmetics"] = CustomizationCatalog.serialize_loadout(CustomizationCatalog.normalize_loadout(lcopy.get("cosmetics", {})))
					slooks.append(lcopy)
		if slooks.is_empty():
			slooks = CustomizationCatalog.get_default_saved_looks()
		pdata["saved_looks"] = slooks
		pdata["missions"] = MissionManager.normalize_missions(praw.get("missions", null))
		pdata["weekly_missions"] = MissionManager.normalize_weekly_missions(praw.get("weekly_missions", null))
		if praw.get("claimed_reward_keys") is Dictionary:
			pdata["claimed_reward_keys"] = (praw["claimed_reward_keys"] as Dictionary).duplicate(true)
		pdata["daily_streak_day"] = clampi(int(praw.get("daily_streak_day", 0)), 0, 7)
		pdata["daily_streak_last_date"] = str(praw.get("daily_streak_last_date", ""))
		pdata["last_seen_utc_day"] = str(praw.get("last_seen_utc_day", ""))
		pdata["security_ver"] = int(praw.get("security_ver", 0))
		pdata["security_sig"] = str(praw.get("security_sig", ""))
		pdata["tutorial_completed"] = bool(praw.get("tutorial_completed", false))
		var raw_bag: Variant = praw.get("camp_rotation_bag", [])
		var clean_bag: Array[int] = []
		if raw_bag is Array:
			for bv in (raw_bag as Array):
				var iv := posmod(int(bv), 4)
				if not clean_bag.has(iv):
					clean_bag.append(iv)
		pdata["camp_rotation_bag"] = clean_bag
		pdata["last_camp_rotation"] = posmod(_finite_int(praw.get("last_camp_rotation"), 0, 0), 4)
		pdata["camp_mirror_toggle"] = bool(praw.get("camp_mirror_toggle", false))
		var raw_abag: Variant = praw.get("arena_rotation_bag", [])
		var clean_abag: Array[String] = []
		if raw_abag is Array:
			for av in (raw_abag as Array):
				var aid_s := ArenaCatalog.normalize_arena_id(str(av))
				if ArenaCatalog.is_valid_arena_id(aid_s) and not clean_abag.has(aid_s):
					clean_abag.append(aid_s)
		pdata["arena_rotation_bag"] = clean_abag
		var last_a_raw := str(praw.get("last_random_arena_id", ""))
		pdata["last_random_arena_id"] = ArenaCatalog.normalize_arena_id(last_a_raw) if ArenaCatalog.is_valid_arena_id(last_a_raw) else ""
		pdata["schemaVersion"] = 10
	else:
		pdata["saved_looks"] = CustomizationCatalog.get_default_saved_looks()
		pdata["missions"] = MissionManager.get_default_active_missions()
		pdata["weekly_missions"] = MissionManager.get_default_weekly_missions()
		pdata["tutorial_completed"] = false
	if _profile_modified_locally:
		pdata["avatar_index"] = player_profile.get("avatar_index", pdata["avatar_index"])
		pdata["equipped_cosmetics"] = (player_profile.get("equipped_cosmetics", pdata["equipped_cosmetics"]) as Dictionary).duplicate(true)
		if player_profile.get("char_outfits") is Dictionary:
			pdata["char_outfits"] = (player_profile["char_outfits"] as Dictionary).duplicate(true)
		if player_profile.get("saved_looks") is Array:
			pdata["saved_looks"] = (player_profile["saved_looks"] as Array).duplicate(true)
		if player_profile.get("missions") is Array and not (player_profile["missions"] as Array).is_empty():
			pdata["missions"] = MissionManager.normalize_missions(player_profile["missions"])
		if player_profile.get("weekly_missions") is Array and not (player_profile["weekly_missions"] as Array).is_empty():
			pdata["weekly_missions"] = MissionManager.normalize_weekly_missions(player_profile["weekly_missions"])
		pdata["tutorial_completed"] = bool(player_profile.get("tutorial_completed", pdata.get("tutorial_completed", false)))
		pdata["mawa_coins"] = int(player_profile.get("mawa_coins", pdata.get("mawa_coins", 1200)))
		if player_profile.get("owned_cosmetics") is Array:
			pdata["owned_cosmetics"] = (player_profile["owned_cosmetics"] as Array).duplicate(true)
	player_profile = pdata
	ProgressionSecurity.verify_and_sanitize(player_profile, ranked_profile)

	var sres: Dictionary = await PillowfortStorage.get_value("app_settings", null)
	var sdata: Dictionary = DEFAULT_APP_SETTINGS.duplicate(true)
	if sres.get("ok", false) and sres.get("data") is Dictionary:
		var sraw: Dictionary = sres["data"]
		sdata["sound_enabled"] = bool(sraw.get("sound_enabled", true))
		var msv = sraw.get("master_volume", 0.88)
		sdata["master_volume"] = clampf(float(msv) if (msv is int or msv is float) and not is_nan(float(msv)) else 0.88, 0.0, 1.0)
		var mv = sraw.get("music_volume", 0.78)
		sdata["music_volume"] = clampf(float(mv) if (mv is int or mv is float) and not is_nan(float(mv)) else 0.78, 0.0, 1.0)
		var sv = sraw.get("sfx_volume", 0.82)
		sdata["sfx_volume"] = clampf(float(sv) if (sv is int or sv is float) and not is_nan(float(sv)) else 0.82, 0.0, 1.0)
		var av = sraw.get("ambience_volume", 0.65)
		sdata["ambience_volume"] = clampf(float(av) if (av is int or av is float) and not is_nan(float(av)) else 0.65, 0.0, 1.0)
		var vv = sraw.get("voice_volume", 0.42)
		sdata["voice_volume"] = clampf(float(vv) if (vv is int or vv is float) and not is_nan(float(vv)) else 0.42, 0.0, 1.0)
		sdata["vibrations"] = bool(sraw.get("vibrations", true))
		var lang := str(sraw.get("language", "Français"))
		if lang in ["Français", "English", "Español"]:
			sdata["language"] = lang
		sdata["notif_invites"] = bool(sraw.get("notif_invites", true))
		sdata["notif_turn"] = bool(sraw.get("notif_turn", true))
		sdata["notif_rewards"] = bool(sraw.get("notif_rewards", true))
		sdata["colorblind_mode"] = bool(sraw.get("colorblind_mode", false))
		sdata["large_text"] = bool(sraw.get("large_text", false))
		var cl := str(sraw.get("chatter_level", "equilibre"))
		if cl in ["discret", "equilibre", "tres_bavard"]:
			sdata["chatter_level"] = cl
		sdata["character_voices"] = bool(sraw.get("character_voices", true))
		var fxq := str(sraw.get("fx_quality", "")).strip_edges()
		if not fxq.is_empty():
			sdata["fx_quality"] = GraphicsQualityManager.normalize_quality(fxq)
		else:
			sdata["fx_quality"] = GraphicsQualityManager.detect_recommended_quality()
		sdata["bot_difficulty"] = "auto_league"
	else:
		# First launch: auto-select optimal quality for this device's GPU & CPU!
		sdata["fx_quality"] = GraphicsQualityManager.detect_recommended_quality()
		sdata["bot_difficulty"] = "auto_league"
	app_settings = sdata
	# Strictly lock progression AI to the player's charted League Road (zero manual league/difficulty bypass!)
	bot_difficulty = "auto_league"
	if get_viewport() != null:
		GraphicsQualityManager.apply_to_viewport(get_viewport(), str(app_settings.get("fx_quality", GraphicsQualityManager.PROFILE_HIGH_QUALITY)))
	_sync_audio_from_settings()

	var hres: Dictionary = await PillowfortStorage.get_value("match_history", null)
	match_history.clear()
	if hres.get("ok", false) and hres.get("data") is Array:
		for item in hres["data"]:
			if item is Dictionary:
				match_history.append(item.duplicate(true))
		if match_history.size() > 15:
			match_history = match_history.slice(0, 15)

	sync_profile_to_slot0()
	_profile_loaded = true
	profile_loaded.emit()

func _sync_audio_from_settings() -> void:
	sound_enabled = bool(app_settings.get("sound_enabled", true))
	master_volume = float(app_settings.get("master_volume", 0.88))
	music_volume = float(app_settings.get("music_volume", 0.78))
	sfx_volume = float(app_settings.get("sfx_volume", 0.82))
	ambience_volume = float(app_settings.get("ambience_volume", 0.65))
	voice_volume = float(app_settings.get("voice_volume", 0.42))
	chatter_level = str(app_settings.get("chatter_level", "equilibre"))
	if not (chatter_level in ["discret", "equilibre", "tres_bavard"]):
		chatter_level = "equilibre"
	character_voices_enabled = bool(app_settings.get("character_voices", true))
	if AudioManager != null:
		AudioManager.apply_audio_settings()
	dialogue_settings_changed.emit()

func save_app_settings() -> void:
	app_settings["sound_enabled"] = sound_enabled
	app_settings["master_volume"] = master_volume
	app_settings["music_volume"] = music_volume
	app_settings["sfx_volume"] = sfx_volume
	app_settings["ambience_volume"] = ambience_volume
	app_settings["voice_volume"] = voice_volume
	app_settings["chatter_level"] = chatter_level
	app_settings["character_voices"] = character_voices_enabled
	app_settings["bot_difficulty"] = bot_difficulty
	app_settings["fx_quality"] = GraphicsQualityManager.normalize_quality(str(app_settings.get("fx_quality", GraphicsQualityManager.PROFILE_HIGH_QUALITY)))
	PillowfortStorage.set_value("app_settings", app_settings.duplicate(true))
	if get_viewport() != null:
		GraphicsQualityManager.apply_to_viewport(get_viewport(), str(app_settings.get("fx_quality", GraphicsQualityManager.PROFILE_HIGH_QUALITY)))
	if AudioManager != null:
		AudioManager.apply_audio_settings()
	dialogue_settings_changed.emit()
	settings_changed.emit()

func get_bot_difficulty_profile() -> Dictionary:
	return LeagueSeasonSystem.roll_match_table_profile(ranked_profile, "auto_league")

func roll_match_table_profile() -> Dictionary:
	return LeagueSeasonSystem.roll_match_table_profile(ranked_profile, "auto_league")

func get_league_season_snapshot() -> Dictionary:
	return LeagueSeasonSystem.get_season_snapshot(ranked_profile)

func lock_promotion_early() -> Dictionary:
	var res := LeagueSeasonSystem.lock_promotion_early(ranked_profile, player_profile)
	if bool(res.get("ok", false)):
		push_notification(
			"🏆 MONTÉE VALIDÉE : %s !" % str(res.get("new_display", "")),
			"Montée sécurisée en avance ! +%d Coins & +%d XP !" % [int(res.get("coins_bonus", 0)), int(res.get("xp_bonus", 0))],
			"open_play"
		)
		var new_w: Array = res.get("newly_unlocked_worlds", [])
		for w_v in new_w:
			var wd: Dictionary = w_v
			push_notification(
				"🌍 NOUVEAU MONDE DÉCOUVERT : %s %s !" % [str(wd.get("badge", "🌍")), str(wd.get("name", ""))],
				"Monde #%d/40 débloqué sur ton parcours de Ligue !" % int(wd.get("world_num", 1)),
				"open_play"
			)
		save_ranked_profile()
		save_player_profile()
		profile_loaded.emit()
	return res

func update_player_match_habits(metrics: Dictionary) -> void:
	LeagueSeasonSystem.update_player_habits(ranked_profile, metrics)
	save_ranked_profile()

func record_season_grudge(bot_char_id: String, delta: float) -> void:
	LeagueSeasonSystem.record_season_grudge(ranked_profile, bot_char_id, delta)

func set_bot_difficulty(_diff_id: String) -> void:
	# Strictly governed by the charted League progression ladder
	bot_difficulty = "auto_league"
	app_settings["bot_difficulty"] = "auto_league"
	save_app_settings()

func is_colorblind_enabled() -> bool:
	return bool(app_settings.get("colorblind_mode", false))

func get_colorblind_symbol(player_id: int) -> String:
	return COLORBLIND_SYMBOLS[posmod(player_id, COLORBLIND_SYMBOLS.size())]

func trigger_haptic(duration_ms: int = 24) -> void:
	if not bool(app_settings.get("vibrations", true)):
		return
	if DisplayServer.get_name() == "headless":
		return
	if PlatformService != null:
		PlatformService.trigger_haptic("light", duration_ms)
		return
	Input.vibrate_handheld(clampi(duration_ms, 8, 120))

func get_active_missions() -> Array[Dictionary]:
	var dk := ProgressionSecurity.get_effective_utc_day(player_profile)
	var cur := MissionManager.normalize_missions(player_profile.get("missions", null), dk)
	player_profile["missions"] = cur
	return cur

func get_weekly_missions() -> Array[Dictionary]:
	var wk := ProgressionSecurity.get_utc_week_key()
	var cur := MissionManager.normalize_weekly_missions(player_profile.get("weekly_missions", null), wk)
	player_profile["weekly_missions"] = cur
	return cur

func record_mission_event(event_key: String, amount: int = 1) -> Array[Dictionary]:
	var missions := get_active_missions()
	var weekly := get_weekly_missions()
	var completed := MissionManager.record_event(missions, event_key, amount)
	var w_comp := MissionManager.record_event(weekly, event_key, amount)
	for wc in w_comp:
		completed.append(wc)
	player_profile["missions"] = missions
	player_profile["weekly_missions"] = weekly
	_profile_modified_locally = true
	save_player_profile()
	missions_changed.emit()
	return completed

func claim_mission(index: int) -> Dictionary:
	var missions := get_active_missions()
	var res := MissionManager.claim_mission_strict(missions, index, player_profile, "daily")
	if bool(res.get("ok", false)):
		player_profile["missions"] = missions
		_profile_modified_locally = true
		save_player_profile()
		missions_changed.emit()
	return res

func claim_weekly_mission(index: int) -> Dictionary:
	var weekly := get_weekly_missions()
	var res := MissionManager.claim_mission_strict(weekly, index, player_profile, "weekly")
	if bool(res.get("ok", false)):
		player_profile["weekly_missions"] = weekly
		_profile_modified_locally = true
		save_player_profile()
		missions_changed.emit()
	return res

func claim_career_milestone(milestone_id: String) -> Dictionary:
	var res := MissionManager.claim_career_milestone_strict(milestone_id, player_profile, ranked_profile)
	if bool(res.get("ok", false)):
		_profile_modified_locally = true
		save_player_profile()
		missions_changed.emit()
	return res

func claim_daily_login_bonus() -> Dictionary:
	var res := ProgressionSecurity.claim_daily_login_reward(player_profile)
	if bool(res.get("ok", false)):
		_profile_modified_locally = true
		save_player_profile()
		missions_changed.emit()
	return res

func get_claimable_missions_count() -> int:
	var total := MissionManager.get_claimable_count(get_active_missions())
	total += MissionManager.get_claimable_count(get_weekly_missions())
	total += MissionManager.get_claimable_career_count(player_profile, ranked_profile)
	var st := ProgressionSecurity.get_daily_streak_status(player_profile)
	if not bool(st["claimed_today"]):
		total += 1
	return total

func is_tutorial_completed() -> bool:
	return bool(player_profile.get("tutorial_completed", false))

func complete_tutorial(award_coins: bool = true) -> bool:
	var first_time := not is_tutorial_completed() and not ProgressionSecurity.has_claimed(player_profile, "tutorial:v1")
	player_profile["tutorial_completed"] = true
	if first_time and award_coins:
		ProgressionSecurity.record_claim(player_profile, "tutorial:v1", 100, 60)
	_profile_modified_locally = true
	save_player_profile()
	missions_changed.emit()
	return first_time

func prepare_tutorial_match() -> void:
	tutorial_match_active = true
	game_mode = "local"
	set_team_mode("ffa")
	player_count = 2
	powers_enabled = true
	arena_modifiers_enabled = false
	salon_walls_override = 5
	selected_arena_id = "ciel_eternel"
	active_arena_id = "ciel_eternel"
	clear_ranked_overrides()
	slot_configs[0]["is_bot"] = false
	slot_configs[1]["is_bot"] = true
	sync_profile_to_slot0()
	ensure_unique_slot_characters()

func get_unread_notification_count() -> int:
	var c := 0
	for n in notifications:
		if not bool(n.get("read", false)):
			c += 1
	return c

func mark_all_notifications_read() -> void:
	for n in notifications:
		n["read"] = true

func push_notification(title: String, body: String, action: String = "") -> void:
	notifications.push_front({
		"id": "notif_%d" % Time.get_ticks_msec(),
		"title": title,
		"body": body,
		"time": "À l'instant",
		"action": action,
		"read": false,
	})
	if notifications.size() > 12:
		notifications.resize(12)

func record_match_history(entry: Dictionary) -> void:
	match_history.push_front(entry.duplicate(true))
	if match_history.size() > 15:
		match_history.resize(15)
	PillowfortStorage.set_value("match_history", match_history.duplicate(true))

func sync_profile_to_slot0() -> void:
	if slot_configs.is_empty():
		return
	var target_char: int = posmod(int(player_profile.get("avatar_index", 0)), CHARACTERS.size())
	var current_char: int = int(slot_configs[0]["char_index"])
	if current_char != target_char:
		for i in range(1, slot_configs.size()):
			if int(slot_configs[i]["char_index"]) == target_char:
				slot_configs[i]["char_index"] = current_char
				var sw_ch := get_character(current_char)
				slot_configs[i]["cosmetics"] = get_default_outfit_for_char(str(sw_ch["char_id"]))
				break
		slot_configs[0]["char_index"] = target_char

func ensure_unique_slot_characters() -> void:
	if slot_configs.is_empty():
		return
	sync_profile_to_slot0()
	var used: Array[int] = [int(slot_configs[0]["char_index"])]
	for i in range(1, slot_configs.size()):
		var ci: int = posmod(int(slot_configs[i]["char_index"]), CHARACTERS.size())
		if ci in used:
			for cand in range(CHARACTERS.size()):
				if not (cand in used):
					ci = cand
					break
			slot_configs[i]["char_index"] = ci
			var ch := get_character(ci)
			slot_configs[i]["cosmetics"] = get_default_outfit_for_char(str(ch["char_id"]))
		used.append(ci)

func save_ranked_profile() -> void:
	ProgressionSecurity.sign_profile(player_profile, ranked_profile)
	PillowfortStorage.set_value("ranked_profile", ranked_profile.duplicate(true))

func save_player_profile() -> void:
	_profile_modified_locally = true
	sync_profile_to_slot0()
	ProgressionSecurity.sign_profile(player_profile, ranked_profile)
	PillowfortStorage.set_value("player_profile", player_profile.duplicate(true))

func sync_profile_to_cloud_now() -> Dictionary:
	var supa := get_node_or_null("/root/SupabaseClient")
	if supa == null or not supa.call("is_configured"):
		return {"ok": false, "error": "Serveur hors-ligne."}
	var payload := {
		"pseudo": get_player_pseudo(),
		"avatar_index": int(player_profile.get("avatar_index", 0)),
		"mawa_coins": get_mawa_coins(),
		"xp": int(player_profile.get("xp", 250)),
		"trophies": int(ranked_profile.get("trophies", 120)),
		"equipped_cosmetics": CustomizationCatalog.serialize_loadout(get_equipped_cosmetics()),
		"saved_looks": get_saved_looks(),
		"hero_mastery": player_profile.get("hero_mastery", {}),
		"daily_spin_date": str(player_profile.get("daily_spin_date", "")),
	}
	return await supa.call("sync_cloud_profile", payload)

func apply_cloud_profile(row: Dictionary) -> void:
	if row.is_empty():
		return
	var ps := str(row.get("pseudo", "")).strip_edges()
	if not ps.is_empty():
		player_profile["pseudo"] = ps
	if row.has("avatar_index"):
		player_profile["avatar_index"] = posmod(int(row["avatar_index"]), CHARACTERS.size())
	if row.has("mawa_coins"):
		player_profile["mawa_coins"] = maxi(0, int(row["mawa_coins"]))
	if row.has("xp"):
		player_profile["xp"] = maxi(0, int(row["xp"]))
	if row.has("trophies"):
		ranked_profile["trophies"] = maxi(0, int(row["trophies"]))
		save_ranked_profile()
	if row.get("equipped_cosmetics") is Dictionary and not (row["equipped_cosmetics"] as Dictionary).is_empty():
		player_profile["equipped_cosmetics"] = CustomizationCatalog.serialize_loadout(CustomizationCatalog.normalize_loadout(row["equipped_cosmetics"]))
	if row.get("saved_looks") is Array and not (row["saved_looks"] as Array).is_empty():
		player_profile["saved_looks"] = row["saved_looks"]
	if row.get("hero_mastery") is Dictionary:
		player_profile["hero_mastery"] = row["hero_mastery"]
	if row.has("daily_spin_date"):
		player_profile["daily_spin_date"] = str(row["daily_spin_date"])
	save_player_profile()
	profile_loaded.emit()

func get_player_pseudo() -> String:
	var ps := str(player_profile.get("pseudo", "BlueMaster")).strip_edges()
	return ps if not ps.is_empty() else "BlueMaster"

func get_player_level() -> int:
	var xp: int = int(player_profile.get("xp", 250))
	return 1 + int(xp / 250)

func get_xp_for_level(level: int) -> int:
	return maxi(0, (level - 1) * 250)

func get_level_xp_progress() -> Dictionary:
	var xp: int = int(player_profile.get("xp", 250))
	var lvl: int = 1 + int(xp / 250)
	return {
		"level": lvl,
		"current": xp % 250,
		"needed": 250,
		"total_xp": xp,
	}

func get_mawa_coins() -> int:
	return int(player_profile.get("mawa_coins", 1200))

func add_mawa_coins(amount: int) -> void:
	player_profile["mawa_coins"] = maxi(0, get_mawa_coins() + amount)
	save_player_profile()

func get_cosmetic_by_id(cosmetic_id: String) -> Dictionary:
	var item := CustomizationCatalog.get_item(cosmetic_id)
	if not item.is_empty():
		return item
	for old_it in COSMETIC_CATALOG:
		if str(old_it["id"]) == cosmetic_id:
			return old_it
	return {}

func get_cosmetics_for_slot(slot_id: String) -> Array[Dictionary]:
	return CustomizationCatalog.get_items_for_slot(slot_id)

func is_cosmetic_unlocked(cosmetic_id: String) -> bool:
	if cosmetic_id == "none" or cosmetic_id.is_empty():
		return true
	var item := CustomizationCatalog.get_item(cosmetic_id)
	if item.is_empty():
		return false
	var rid: String = str(item["id"])
	var owned: Array = player_profile.get("owned_cosmetics", []) if player_profile.get("owned_cosmetics") is Array else []
	if rid in owned:
		return true
	var utype: String = str(item.get("unlock_type", "free"))
	if utype == "free":
		return true
	if utype == "level":
		return get_player_level() >= int(item.get("unlock_level", 1))
	return false

func purchase_cosmetic(cosmetic_id: String) -> Dictionary:
	var item := CustomizationCatalog.get_item(cosmetic_id)
	if item.is_empty():
		return {"ok": false, "reason": "Objet introuvable."}
	if is_cosmetic_unlocked(str(item["id"])):
		return {"ok": true, "already_owned": true}
	var price: int = int(item.get("price", 0))
	var coins: int = get_mawa_coins()
	if coins < price:
		return {"ok": false, "reason": "Il te manque %d Mawa Coins !" % (price - coins)}
	player_profile["mawa_coins"] = coins - price
	if not (player_profile.get("owned_cosmetics") is Array):
		player_profile["owned_cosmetics"] = []
	var rid: String = str(item["id"])
	if not (rid in player_profile["owned_cosmetics"]):
		player_profile["owned_cosmetics"].append(rid)
	save_player_profile()
	return {"ok": true, "spent": price, "item": item}

func get_equipped_cosmetics() -> Dictionary:
	var raw: Dictionary = player_profile.get("equipped_cosmetics", {}) if player_profile.get("equipped_cosmetics") is Dictionary else {}
	return CustomizationCatalog.normalize_loadout(raw)

func _save_current_char_outfit() -> void:
	var ch := get_character(int(player_profile.get("avatar_index", 0)))
	var cid := str(ch["char_id"])
	if not (player_profile.get("char_outfits") is Dictionary):
		player_profile["char_outfits"] = {}
	player_profile["char_outfits"][cid] = CustomizationCatalog.serialize_loadout(get_equipped_cosmetics())

func _load_char_outfit_for_index(char_index: int) -> void:
	var ch := get_character(char_index)
	var cid := str(ch["char_id"])
	var outfits: Dictionary = player_profile.get("char_outfits", {}) if player_profile.get("char_outfits") is Dictionary else {}
	if outfits.has(cid) and outfits[cid] is Dictionary:
		player_profile["equipped_cosmetics"] = CustomizationCatalog.serialize_loadout(CustomizationCatalog.normalize_loadout(outfits[cid]))
	else:
		player_profile["equipped_cosmetics"] = CustomizationCatalog.serialize_loadout(get_default_outfit_for_char(cid))

func equip_cosmetic(slot_id: String, cosmetic_id: String, variant_id: String = "", mirror_pair: bool = false) -> Dictionary:
	if cosmetic_id != "none" and not is_cosmetic_unlocked(cosmetic_id):
		return {"ok": false, "message": "Accessoire verrouillé !"}
	var cur := get_equipped_cosmetics()
	var res := CustomizationCatalog.apply_item_with_rules(cur, slot_id, cosmetic_id, variant_id)
	var resolved: Dictionary = res["resolved"]
	if mirror_pair:
		var mslot := CustomizationCatalog.get_mirror_slot(slot_id)
		if not mslot.is_empty():
			var mid := CustomizationCatalog.get_mirror_item_id(cosmetic_id)
			if mid == "none" or is_cosmetic_unlocked(mid):
				var mres := CustomizationCatalog.apply_item_with_rules(resolved, mslot, mid, variant_id)
				resolved = mres["resolved"]
	player_profile["equipped_cosmetics"] = CustomizationCatalog.serialize_loadout(resolved)
	_save_current_char_outfit()
	save_player_profile()
	return {"ok": true, "message": str(res.get("message", "")), "removed_slots": res.get("removed_slots", [])}

func set_cosmetic_variant(slot_id: String, variant_id: String, mirror_pair: bool = false) -> void:
	var cur := get_equipped_cosmetics()
	if not (cur.get("variants") is Dictionary):
		cur["variants"] = {}
	cur["variants"][slot_id] = variant_id
	if mirror_pair:
		var mslot := CustomizationCatalog.get_mirror_slot(slot_id)
		if not mslot.is_empty():
			cur["variants"][mslot] = variant_id
	player_profile["equipped_cosmetics"] = CustomizationCatalog.serialize_loadout(cur)
	_save_current_char_outfit()
	save_player_profile()

func set_custom_body_color(enabled: bool, primary_col: Color, accent_col: Color) -> void:
	var cur := get_equipped_cosmetics()
	cur["custom_color_enabled"] = enabled
	cur["custom_color"] = primary_col
	cur["custom_accent"] = accent_col
	player_profile["equipped_cosmetics"] = CustomizationCatalog.serialize_loadout(cur)
	_save_current_char_outfit()
	save_player_profile()

func equip_collection_set(set_id: String) -> Dictionary:
	var col_set := CustomizationCatalog.get_collection_by_id(set_id)
	if col_set.is_empty():
		return {"ok": false, "equipped_count": 0, "locked_count": 0}
	var cur := CustomizationCatalog.get_empty_loadout()
	var pcs: Dictionary = col_set.get("pieces", {})
	var vars: Dictionary = col_set.get("variants", {})
	var eq_cnt := 0
	var lock_cnt := 0
	for sk in pcs:
		var pid: String = str(pcs[sk])
		var vid: String = str(vars.get(sk, ""))
		if is_cosmetic_unlocked(pid):
			var r := CustomizationCatalog.apply_item_with_rules(cur, sk, pid, vid)
			cur = r["resolved"]
			eq_cnt += 1
		else:
			lock_cnt += 1
	player_profile["equipped_cosmetics"] = CustomizationCatalog.serialize_loadout(cur)
	_save_current_char_outfit()
	save_player_profile()
	return {"ok": true, "equipped_count": eq_cnt, "locked_count": lock_cnt, "set_name": str(col_set.get("name", ""))}

func get_saved_looks() -> Array[Dictionary]:
	if not (player_profile.get("saved_looks") is Array) or (player_profile["saved_looks"] as Array).is_empty():
		player_profile["saved_looks"] = CustomizationCatalog.get_default_saved_looks()
	var out: Array[Dictionary] = []
	for lk in player_profile["saved_looks"]:
		if lk is Dictionary:
			out.append(lk)
	return out

func save_current_to_look(look_index: int, custom_name: String = "") -> void:
	var looks := get_saved_looks()
	if look_index < 0 or look_index >= looks.size():
		return
	var ch := get_character(int(player_profile.get("avatar_index", 0)))
	looks[look_index]["char_id"] = str(ch["char_id"])
	looks[look_index]["cosmetics"] = CustomizationCatalog.serialize_loadout(get_equipped_cosmetics())
	if not custom_name.strip_edges().is_empty():
		looks[look_index]["name"] = custom_name.strip_edges().substr(0, 18)
	player_profile["saved_looks"] = looks
	save_player_profile()

func rename_saved_look(look_index: int, new_name: String) -> void:
	var looks := get_saved_looks()
	if look_index < 0 or look_index >= looks.size():
		return
	var clean := new_name.strip_edges().substr(0, 18)
	if not clean.is_empty():
		looks[look_index]["name"] = clean
		player_profile["saved_looks"] = looks
		save_player_profile()

func apply_saved_look(look_index: int) -> Dictionary:
	var looks := get_saved_looks()
	if look_index < 0 or look_index >= looks.size():
		return {"ok": false}
	var lk: Dictionary = looks[look_index]
	var raw_cos: Dictionary = lk.get("cosmetics", {}) if lk.get("cosmetics") is Dictionary else {}
	var norm := CustomizationCatalog.normalize_loadout(raw_cos)
	# Only equip owned/unlocked items (never bypass unlock rules!)
	for sm in CustomizationCatalog.SLOTS:
		var sk: String = str(sm["id"])
		var cid: String = str(norm.get(sk, "none"))
		if cid != "none" and not is_cosmetic_unlocked(cid):
			norm[sk] = "none"
	player_profile["equipped_cosmetics"] = CustomizationCatalog.serialize_loadout(norm)
	_save_current_char_outfit()
	save_player_profile()
	return {"ok": true, "name": str(lk.get("name", "Tenue"))}

func get_unlocked_cosmetic_count() -> int:
	var c := 0
	for item in CustomizationCatalog.get_all_items():
		if is_cosmetic_unlocked(str(item["id"])):
			c += 1
	return c

func get_default_outfit_for_char(p_char_id: String) -> Dictionary:
	var raw: Dictionary = DEFAULT_CHAR_OUTFITS.get(p_char_id, {})
	var norm := CustomizationCatalog.normalize_loadout(raw)
	norm["feet"] = "FEET_SNEAKER_CLASSIC_001"
	norm["body_skin"] = "SKIN_VELVET_CLASSIC_001"
	if p_char_id == "bleu":
		norm["trail"] = "TRAIL_COMET_001"
		norm["variants"]["trail"] = "blue"
	elif p_char_id == "rouge":
		norm["trail"] = "TRAIL_COMET_001"
		norm["variants"]["trail"] = "fire"
	elif p_char_id == "vert":
		norm["trail"] = "TRAIL_COMET_001"
		norm["variants"]["trail"] = "green"
		norm["variants"]["face"] = "classic"
		norm["variants"]["neck"] = "emerald"
	elif p_char_id == "jaune":
		norm["trail"] = "TRAIL_COMET_001"
		norm["variants"]["trail"] = "violet"
		norm["variants"]["hair"] = "gold"
		norm["variants"]["audio"] = "cyan"
		norm["variants"]["neck"] = "gold"
	return norm

func set_team_mode(mode: String) -> void:
	if mode in ["ffa", "2v2_cross", "2v2_camp"]:
		team_mode = mode
	else:
		team_mode = "ffa"
	team_mode_2v2 = (team_mode != "ffa")
	if team_mode_2v2:
		player_count = 4

func get_slot_team_id(slot_index: int) -> int:
	if not team_mode_2v2 or player_count < 4:
		return -1
	return slot_index % 2

func get_team_info(team_id: int) -> Dictionary:
	if team_id >= 0 and team_id < TEAM_META.size():
		return TEAM_META[team_id]
	return TEAM_META[0]

func get_hero_mastery_xp(char_id: String = "") -> int:
	var cid := char_id
	if cid.is_empty():
		cid = str(get_character(int(player_profile.get("avatar_index", 0)))["char_id"])
	var hm: Dictionary = player_profile.get("hero_mastery", {}) if player_profile.get("hero_mastery") is Dictionary else {}
	return int(hm.get(cid, 0))

func get_hero_mastery_info(char_id: String = "") -> Dictionary:
	var cid := char_id
	if cid.is_empty():
		cid = str(get_character(int(player_profile.get("avatar_index", 0)))["char_id"])
	var xp := get_hero_mastery_xp(cid)
	var info := MasteryManager.get_tier_info(xp)
	info["char_id"] = cid
	info["title"] = MasteryManager.get_prestige_title(cid) if int(info["rank"]) >= 2 else str(get_character_by_id(cid).get("title", "Champion MAWA"))
	return info

func add_hero_mastery_xp(char_id: String, amount: int) -> Dictionary:
	if not (player_profile.get("hero_mastery") is Dictionary):
		player_profile["hero_mastery"] = {}
	var old_xp: int = int(player_profile["hero_mastery"].get(char_id, 0))
	var old_info := MasteryManager.get_tier_info(old_xp)
	var new_xp: int = old_xp + maxi(0, amount)
	player_profile["hero_mastery"][char_id] = new_xp
	var new_info := MasteryManager.get_tier_info(new_xp)
	var ranked_up := int(new_info["rank"]) > int(old_info["rank"])
	var coin_bonus := 0
	if ranked_up:
		for r in range(int(old_info["rank"]) + 1, int(new_info["rank"]) + 1):
			if r >= 0 and r < MasteryManager.MASTERY_TIERS.size():
				coin_bonus += int(MasteryManager.MASTERY_TIERS[r].get("coin_reward", 0))
		if coin_bonus > 0:
			player_profile["mawa_coins"] = get_mawa_coins() + coin_bonus
		push_notification(
			"Maîtrise %s : %s !" % [str(get_character_by_id(char_id).get("name", char_id)), str(new_info["name"])],
			"+%d Mawa Coins et titre « %s » !" % [coin_bonus, MasteryManager.get_prestige_title(char_id)],
			"open_profile"
		)
	save_player_profile()
	missions_changed.emit()
	return {
		"char_id": char_id,
		"gained": maxi(0, amount),
		"old_rank": int(old_info["rank"]),
		"new_rank": int(new_info["rank"]),
		"ranked_up": ranked_up,
		"tier_name": str(new_info["name"]),
		"tier_color": new_info["color"],
		"progress": float(new_info["progress"]),
		"coin_bonus": coin_bonus,
		"title": MasteryManager.get_prestige_title(char_id),
	}

func is_daily_spin_available() -> bool:
	if ProgressionSecurity.is_clock_rollback_detected(player_profile):
		return false
	var today := ProgressionSecurity.get_effective_utc_day(player_profile)
	return str(player_profile.get("daily_spin_date", "")) != today and not ProgressionSecurity.has_claimed(player_profile, "spin:" + today)

func claim_daily_spin_slice(slice_index: int) -> Dictionary:
	if not is_daily_spin_available():
		return {"ok": false, "slice": {}, "message": "Tour quotidien déjà utilisé ou horloge incohérente."}
	var idx := posmod(slice_index, MasteryManager.SPIN_SLICES.size())
	var sl: Dictionary = MasteryManager.SPIN_SLICES[idx]
	var today := ProgressionSecurity.get_effective_utc_day(player_profile)
	var stype := str(sl.get("type", "coins"))
	var amt := int(sl.get("amount", 150))
	var claim_coins := amt if stype == "coins" else 0
	if not ProgressionSecurity.record_claim(player_profile, "spin:" + today, claim_coins, 0):
		return {"ok": false, "slice": sl, "message": "Tour quotidien déjà enregistré."}
	player_profile["daily_spin_date"] = today
	var msg := ""
	if stype == "coins":
		msg = "+%d Mawa Coins ajoutés à ton coffre !" % amt
	elif stype == "mastery":
		var cid := str(get_character(int(player_profile.get("avatar_index", 0)))["char_id"])
		var mres := add_hero_mastery_xp(cid, amt)
		msg = "+%d Maîtrise pour %s (%s) !" % [amt, str(get_character_by_id(cid)["name"]), str(mres["tier_name"])]
	elif stype == "cosmetic":
		var locked_pool: Array[Dictionary] = []
		for it in CustomizationCatalog.get_all_items():
			if not is_cosmetic_unlocked(str(it["id"])):
				locked_pool.append(it)
		if not locked_pool.is_empty():
			var won: Dictionary = locked_pool[randi() % locked_pool.size()]
			if not (player_profile.get("owned_cosmetics") is Array):
				player_profile["owned_cosmetics"] = []
			player_profile["owned_cosmetics"].append(str(won["id"]))
			msg = "Style 3D débloqué : %s !" % str(won["name"])
		else:
			player_profile["mawa_coins"] = mini(ProgressionSecurity.MAX_COINS, get_mawa_coins() + amt)
			msg = "Collection complète ! Bonus +%d Mawa Coins !" % amt
	save_player_profile()
	missions_changed.emit()
	return {"ok": true, "slice": sl, "message": msg}

func get_bot_cosmetics_for_char(p_char_id: String) -> Dictionary:
	return get_default_outfit_for_char(p_char_id)

func generate_random_bot_cosmetics(p_char_id: String = "") -> Dictionary:
	return get_default_outfit_for_char(p_char_id)

func get_cosmetics_for_slot_index(slot_index: int) -> Dictionary:
	var online_node := get_node_or_null("/root/OnlineMultiplayer")
	var is_online := (online_node != null and bool(online_node.get("is_online_match")))
	if slot_index == 0 and not is_online:
		return get_equipped_cosmetics()
	if is_online and slot_index == int(online_node.get("local_slot_index")):
		return get_equipped_cosmetics()
	if slot_index >= 0 and slot_index < slot_configs.size():
		var cfg: Dictionary = slot_configs[slot_index]
		if cfg.get("cosmetics") is Dictionary and not (cfg["cosmetics"] as Dictionary).is_empty():
			return CustomizationCatalog.normalize_loadout(cfg["cosmetics"])
		var ch := get_character(int(cfg["char_index"]))
		var gen := get_default_outfit_for_char(str(ch["char_id"]))
		cfg["cosmetics"] = gen
		return gen.duplicate(true)
	return CustomizationCatalog.get_empty_loadout()

func randomize_player_cosmetics() -> void:
	var eq := CustomizationCatalog.get_empty_loadout()
	var slot_probs := {
		"hair": 0.65,
		"head": 0.72,
		"eyes": 0.70,
		"face": 0.25,
		"audio": 0.45,
		"neck": 0.60,
		"chest": 0.45,
		"left_hand": 0.40,
		"left_wrist": 0.50,
		"cape": 0.45,
		"back_gear": 0.45,
		"legs": 0.45,
		"feet": 0.90,
		"body_skin": 0.75,
		"aura": 0.55,
		"trail": 0.75,
	}
	for sk in slot_probs:
		if randf() <= float(slot_probs[sk]):
			var unlocked_items: Array[Dictionary] = []
			for it in get_cosmetics_for_slot(sk):
				if is_cosmetic_unlocked(str(it["id"])):
					unlocked_items.append(it)
			if not unlocked_items.is_empty():
				var pick: Dictionary = unlocked_items[randi() % unlocked_items.size()]
				var vars: Array = pick.get("variants", [])
				var vid: String = str(vars[randi() % vars.size()]["id"]) if not vars.is_empty() else "default"
				var res := CustomizationCatalog.apply_item_with_rules(eq, sk, str(pick["id"]), vid)
				eq = res["resolved"]
				var mslot := CustomizationCatalog.get_mirror_slot(sk)
				if not mslot.is_empty():
					var mid := CustomizationCatalog.get_mirror_item_id(str(pick["id"]))
					if is_cosmetic_unlocked(mid):
						eq = CustomizationCatalog.apply_item_with_rules(eq, mslot, mid, vid)["resolved"]
	player_profile["equipped_cosmetics"] = CustomizationCatalog.serialize_loadout(eq)
	_save_current_char_outfit()
	save_player_profile()

func reset_player_cosmetics() -> void:
	var ch := get_character(int(player_profile.get("avatar_index", 0)))
	player_profile["equipped_cosmetics"] = CustomizationCatalog.serialize_loadout(get_default_outfit_for_char(str(ch["char_id"])))
	_save_current_char_outfit()
	save_player_profile()

func get_accessory_icon(acc_id: String = "") -> String:
	var aid := acc_id if not acc_id.is_empty() else str(player_profile.get("accessory", "shades"))
	for a in ACCESSORIES:
		if a["id"] == aid:
			return a["icon"]
	return ACCESSORIES[0]["icon"]

func get_stat_value(stat_key: String) -> int:
	if stat_key == "trophies":
		return int(ranked_profile.get("trophies", 120))
	if stat_key == "level":
		return get_player_level()
	return int(player_profile.get(stat_key, 0))

func is_collection_item_unlocked(item: Dictionary) -> bool:
	var goal: int = int(item.get("goal", 0))
	if goal <= 0:
		return true
	return get_stat_value(str(item.get("stat", ""))) >= goal

func get_collection_unlock_count() -> int:
	var count := 0
	for item in COLLECTION_ITEMS:
		if is_collection_item_unlocked(item):
			count += 1
	return count

func record_stat(stat_key: String, amount: int = 1) -> void:
	if not player_profile.has(stat_key):
		return
	player_profile[stat_key] = int(player_profile[stat_key]) + amount

func compute_rank_xp(rank: int, total_players: int, walls_placed: int = 0, powers_used: int = 0) -> int:
	var n := clampi(total_players, 2, 4)
	var r := clampi(rank, 1, n)
	var base_xp := 100
	if n == 2:
		base_xp = 320 if r == 1 else 110
	elif n == 3:
		match r:
			1:
				base_xp = 360
			2:
				base_xp = 210
			_:
				base_xp = 90
	else:
		match r:
			1:
				base_xp = 400
			2:
				base_xp = 250
			3:
				base_xp = 150
			_:
				base_xp = 80
	var action_bonus := mini(120, maxi(0, walls_placed) * 8 + maxi(0, powers_used) * 15)
	return base_xp + action_bonus

func record_match_rewards_ranked(human_rank: int, total_players: int, bonus_xp: int = 0) -> Dictionary:
	var old_level := get_player_level()
	record_stat("matches_played", 1)
	var human_won := (human_rank == 1)
	var xp_gain := compute_rank_xp(human_rank, total_players, 0, 0) + maxi(0, bonus_xp)
	var coins_gain := 140 if human_won else (85 if human_rank == 2 else 50)
	if human_won:
		record_stat("wins", 1)
	record_stat("xp", xp_gain)
	player_profile["mawa_coins"] = get_mawa_coins() + coins_gain
	var new_level := get_player_level()
	var newly_unlocked: Array[Dictionary] = []
	if new_level > old_level:
		for item in CustomizationCatalog.get_all_items():
			var req_lvl: int = int(item.get("unlock_level", 1))
			if str(item.get("unlock_type", "free")) == "level" and req_lvl > old_level and req_lvl <= new_level:
				newly_unlocked.append(item)
		if not newly_unlocked.is_empty():
			var names: Array[String] = []
			for u in newly_unlocked:
				names.append(str(u["name"]))
			push_notification(
				"Niveau %d atteint !" % new_level,
				"Nouveaux cosmétiques débloqués : %s" % ", ".join(names),
				"open_collection"
			)
	save_player_profile()
	return {
		"xp_gained": xp_gain,
		"coins_gained": coins_gain,
		"old_level": old_level,
		"new_level": new_level,
		"newly_unlocked": newly_unlocked,
	}

func record_match_rewards(human_won: bool, bonus_xp: int = 0) -> Dictionary:
	return record_match_rewards_ranked(1 if human_won else 2, clampi(player_count, 2, 4), bonus_xp)

func record_match_completion(human_won: bool) -> int:
	var res := record_match_rewards(human_won, 0)
	return int(res["xp_gained"])

func generate_room_code() -> String:
	const CHARS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var out := ""
	for _i in range(4):
		out += CHARS[randi() % CHARS.length()]
	salon_room_code = out
	return out

func get_turn_duration() -> float:
	if game_mode == "salon":
		return clampf(salon_turn_duration, 6.0, 30.0)
	return TURN_DURATION

func get_league_info(trophies: int = -1) -> Dictionary:
	LeagueSeasonSystem.ensure_season_fields(ranked_profile)
	var out: Dictionary
	if trophies >= 0:
		var tier: Dictionary = LeagueSeasonSystem.LEAGUE_TIERS[0]
		for lg in LeagueSeasonSystem.LEAGUE_TIERS:
			if trophies >= int(lg["min_trophies"]):
				tier = lg
		out = tier.duplicate(true)
		out["display_name"] = str(tier["name"])
		out["division"] = 10
		out["ascension_star"] = 0
		out["global_step"] = int(tier["index"]) * LeagueSeasonSystem.DIVISIONS_PER_TIER
	else:
		var step := int(ranked_profile.get("global_step", 0))
		var info := LeagueSeasonSystem.describe_step(step)
		var tier: Dictionary = info["tier"]
		out = tier.duplicate(true)
		out["display_name"] = str(info["display_name"])
		out["short_name"] = str(info["short_name"])
		out["division"] = int(info["division"])
		out["ascension_star"] = int(info["ascension_star"])
		out["global_step"] = step
	out["min"] = int(out.get("min_trophies", 0))
	out["next"] = int(out.get("next_trophies", 99999))
	return out

func record_ranked_result(
	human_won: bool,
	human_rank: int,
	total_players: int = 4,
	abandoned: bool = false,
	broke_coalition: bool = false,
	defeated_boss: bool = false,
	nemesis_rank: int = -1
) -> Dictionary:
	var eff_rank := 1 if (human_won and not abandoned) else human_rank
	var res := LeagueSeasonSystem.apply_race_to_season(
		ranked_profile,
		player_profile,
		eff_rank,
		total_players,
		abandoned,
		broke_coalition,
		defeated_boss,
		nemesis_rank
	)
	var outcome := str(res.get("season_outcome", "in_progress"))
	var nlg: Dictionary = res.get("new_league", {})
	var ndisp := str(nlg.get("display_name", nlg.get("name", "Bronze")))
	if outcome == "blitz_promoted":
		push_notification(
			"⚡ BLITZ +%d DIVISIONS : %s !" % [int(res.get("steps_jumped", 3)), ndisp],
			"Tournée légendaire (%d pts) ! +%d Coins & +%d XP !" % [int(res["season_points_after_race"]), int(res["season_coins_bonus"]), int(res["season_xp_bonus"])],
			"open_play"
		)
	elif outcome == "super_promoted":
		push_notification(
			"⭐ SUPER-SAUT +%d DIVISIONS : %s !" % [int(res.get("steps_jumped", 2)), ndisp],
			"Domination sur 10 courses (%d pts) ! +%d Coins & +%d XP !" % [int(res["season_points_after_race"]), int(res["season_coins_bonus"]), int(res["season_xp_bonus"])],
			"open_play"
		)
	elif outcome == "promoted":
		push_notification(
			"🏆 PROMOTION : %s !" % ndisp,
			"Tournée 10/10 réussie (%d/%d pts) ! +%d Coins & +%d XP !" % [int(res["season_points_after_race"]), int(res["promote_pts"]), int(res["season_coins_bonus"]), int(res["season_xp_bonus"])],
			"open_play"
		)
	elif outcome == "crown_defended":
		push_notification(
			"✨ ASCENSION %s (Couronne #%d) !" % [ndisp, int(res["legend_crowns"])],
			"Nouveau sommet cosmique atteint ! +%d Coins & +%d XP !" % [int(res["season_coins_bonus"]), int(res["season_xp_bonus"])],
			"open_play"
		)
	elif outcome == "shield_saved":
		push_notification(
			"🛡 BOUCLIER D'ARRIVÉE ACTIVÉ (%s)" % ndisp,
			"Ton bouclier t'évite la relégation ! -%d XP et nouvelle tournée 0/10." % int(res["season_xp_penalty"]),
			"open_play"
		)
	elif outcome == "relegated":
		push_notification(
			"🔻 RELÉGATION : %s" % ndisp,
			"Seuil de maintien manqué (%d/%d pts). -%d XP et nouvelle tournée 0/10." % [int(res["season_points_after_race"]), int(res["stay_pts"]), int(res["season_xp_penalty"])],
			"open_play"
		)
	elif outcome == "failed_stay":
		push_notification(
			"⚠ Montée manquée — Nouvelle tournée 0/10",
			"Score final : %d/%d pts. -%d XP & -%d Trophées. Retente ta chance !" % [int(res["season_points_after_race"]), int(res["promote_pts"]), int(res["season_xp_penalty"]), absi(int(res["delta"]))],
			"open_play"
		)
	if bool(res.get("nemesis_bounty_won", false)):
		push_notification(
			"☠️ PRIME NÉMÉSIS REMPORTÉE !",
			"Tu as écrasé ton Rival Némésis sur la tournée ! +200 Coins, +150 XP & +3 pts bonus !",
			"open_play"
		)
	var new_worlds_arr: Array = res.get("newly_unlocked_worlds", [])
	for nw_v in new_worlds_arr:
		var nwd: Dictionary = nw_v
		push_notification(
			"🌍 NOUVEAU MONDE DÉCOUVERT : %s %s !" % [str(nwd.get("badge", "🌍")), str(nwd.get("name", ""))],
			"Monde #%d/40 débloqué grâce à ta progression en %s !" % [int(nwd.get("world_num", 1)), ndisp],
			"open_play"
		)
	if outcome in ["promoted", "super_promoted", "blitz_promoted", "crown_defended"]:
		TelemetryClient.track_event("league_promoted", "progression", {
			"outcome": outcome,
			"new_rank": ndisp,
			"steps_jumped": int(res.get("steps_jumped", 1)),
			"points": int(res.get("season_points_after_race", 0)),
		})
	elif outcome == "relegated":
		TelemetryClient.track_event("league_relegated", "progression", {
			"new_rank": ndisp,
			"points": int(res.get("season_points_after_race", 0)),
		})
	save_ranked_profile()
	save_player_profile()
	return res

func reset_lobby_defaults() -> void:
	slot_configs.clear()
	for i in range(4):
		var ch := get_character(i)
		slot_configs.append({
			"slot_index": i,
			"char_index": i,
			"is_bot": i > 0,
			"goal_label": SLOT_GOALS[i],
			"custom_name": "",
			"country": "",
			"trophies": 0,
			"ai_skill": 0.80,
			"cosmetics": generate_random_bot_cosmetics(str(ch["char_id"])) if i > 0 else {},
		})

func prepare_ranked_match(p_count: int = -1) -> Array[Dictionary]:
	game_mode = "ranked"
	set_team_mode("ffa")
	player_count = clampi(p_count if p_count >= 2 else player_count, 2, 4)
	powers_enabled = true
	salon_walls_override = 0
	sync_profile_to_slot0()
	var p0_char := int(slot_configs[0]["char_index"])
	var other_chars: Array[int] = []
	for c in range(CHARACTERS.size()):
		if c != p0_char:
			other_chars.append(c)
	other_chars.shuffle()

	var pool := GLOBAL_RIVAL_POOL.duplicate(true)
	pool.shuffle()
	var my_trophies := int(ranked_profile.get("trophies", 120))

	slot_configs[0]["is_bot"] = false
	slot_configs[0]["custom_name"] = get_player_pseudo()
	slot_configs[0]["country"] = "FR"
	slot_configs[0]["trophies"] = my_trophies
	slot_configs[0]["ai_skill"] = 1.0

	var matched_rivals: Array[Dictionary] = []
	for i in range(1, player_count):
		var rival: Dictionary = pool[i - 1]
		var r_trophies := maxi(20, my_trophies + randi_range(-65, 85))
		slot_configs[i]["char_index"] = other_chars[i - 1]
		slot_configs[i]["is_bot"] = true
		slot_configs[i]["custom_name"] = rival["name"]
		slot_configs[i]["country"] = rival["country"]
		slot_configs[i]["trophies"] = r_trophies
		slot_configs[i]["ai_skill"] = float(rival["skill"])
		var rch := get_character(other_chars[i - 1])
		slot_configs[i]["cosmetics"] = generate_random_bot_cosmetics(str(rch["char_id"]))
		matched_rivals.append(get_slot_resolved(i))
	return matched_rivals

func clear_ranked_overrides() -> void:
	for i in range(slot_configs.size()):
		slot_configs[i]["custom_name"] = ""
		slot_configs[i]["country"] = ""
		slot_configs[i]["trophies"] = 0
		slot_configs[i]["ai_skill"] = 0.80

func get_character(char_index: int) -> Dictionary:
	return CHARACTERS[posmod(char_index, CHARACTERS.size())]

func get_character_by_id(char_id: String) -> Dictionary:
	for ch in CHARACTERS:
		if ch["char_id"] == char_id:
			return ch
	return CHARACTERS[0]

var _texture_cache: Dictionary = {}

func get_cached_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _texture_cache.has(path):
		return _texture_cache[path]
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path)
		_texture_cache[path] = tex
		return tex
	_texture_cache[path] = null
	return null

func get_expression_path(char_id: String, expr: String) -> String:
	var valid_expr := expr
	if valid_expr == "pout":
		valid_expr = "angry"
	elif valid_expr == "cry":
		valid_expr = "dizzy"
	elif valid_expr not in ["idle", "happy", "angry", "surprised", "dizzy", "smug"]:
		valid_expr = "idle"
	var p := "res://assets/ui/expressions/%s_%s.png" % [char_id, valid_expr]
	if ResourceLoader.exists(p):
		return p
	var ch := get_character_by_id(char_id)
	return str(ch.get("avatar", "res://assets/ui/avatar_bleu.png"))

func randomize_bot_characters() -> void:
	if slot_configs.is_empty():
		return
	sync_profile_to_slot0()
	var used: Array[int] = [int(slot_configs[0]["char_index"])]
	var pool: Array[int] = []
	for c in range(CHARACTERS.size()):
		if not (c in used):
			pool.append(c)
	pool.shuffle()
	var pi := 0
	for i in range(1, slot_configs.size()):
		if bool(slot_configs[i].get("is_bot", true)) and pi < pool.size():
			slot_configs[i]["char_index"] = pool[pi]
			var bch := get_character(pool[pi])
			slot_configs[i]["cosmetics"] = generate_random_bot_cosmetics(str(bch["char_id"]))
			pi += 1

func cycle_slot_character(slot_index: int, step: int = 1) -> void:
	if slot_index < 0 or slot_index >= slot_configs.size():
		return
	var current_char: int = slot_configs[slot_index]["char_index"]
	var next_char: int = posmod(current_char + step, CHARACTERS.size())
	for i in range(slot_configs.size()):
		if i != slot_index and int(slot_configs[i]["char_index"]) == next_char:
			slot_configs[i]["char_index"] = current_char
			if i == 0:
				player_profile["avatar_index"] = current_char
				_profile_modified_locally = true
			else:
				var sw_ch := get_character(current_char)
				slot_configs[i]["cosmetics"] = get_default_outfit_for_char(str(sw_ch["char_id"]))
			break
	slot_configs[slot_index]["char_index"] = next_char
	if slot_index == 0:
		_save_current_char_outfit()
		player_profile["avatar_index"] = next_char
		_load_char_outfit_for_index(next_char)
		_profile_modified_locally = true
	else:
		var nch := get_character(next_char)
		slot_configs[slot_index]["cosmetics"] = get_default_outfit_for_char(str(nch["char_id"]))

func set_slot0_character(char_index: int) -> void:
	var target := posmod(char_index, CHARACTERS.size())
	var old_idx := posmod(int(player_profile.get("avatar_index", 0)), CHARACTERS.size())
	if target != old_idx:
		_save_current_char_outfit()
		player_profile["avatar_index"] = target
		_load_char_outfit_for_index(target)
	else:
		player_profile["avatar_index"] = target
	_profile_modified_locally = true
	sync_profile_to_slot0()

func get_slot_resolved(slot_index: int) -> Dictionary:
	var cfg := slot_configs[slot_index]
	var ch := get_character(int(cfg["char_index"]))
	var is_bot: bool = bool(cfg["is_bot"])
	var custom_name: String = str(cfg.get("custom_name", ""))
	var country: String = str(cfg.get("country", ""))
	var trophies: int = int(cfg.get("trophies", 0))

	var short_name: String = ch["name"]
	var display_name: String = ch["title"] if is_bot else ("J%d (%s)" % [slot_index + 1, ch["name"]])
	if custom_name != "":
		if game_mode == "ranked" and country != "" and is_bot:
			short_name = custom_name
			display_name = "[%s] %s" % [country, custom_name]
		else:
			short_name = custom_name
			display_name = custom_name
	elif not is_bot and slot_index == 0:
		short_name = get_player_pseudo()
		display_name = short_name

	return {
		"id": slot_index,
		"char_id": ch["char_id"],
		"char_index": int(cfg["char_index"]),
		"name": short_name,
		"title": ch["title"],
		"style_label": ch["style_label"],
		"display_name": display_name,
		"color": ch["color"],
		"accent": ch["accent"],
		"avatar": ch["avatar"],
		"is_bot": is_bot,
		"goal_label": cfg["goal_label"],
		"country": country,
		"trophies": trophies,
		"ai_skill": float(cfg.get("ai_skill", 0.80)),
		"think_min": float(ch["think_min"]),
		"think_max": float(ch["think_max"]),
		"reply_min": float(ch["reply_min"]),
		"reply_max": float(ch["reply_max"]),
		"anim_tempo": float(ch["anim_tempo"]),
		"wall_aggression": float(ch["wall_aggression"]),
		"trap_chance": float(ch["trap_chance"]),
		"cosmetics": get_cosmetics_for_slot_index(slot_index),
	}

var _last_dialogue_pick: Dictionary = {}

func _format_dialogue(raw: String, vars: Dictionary) -> String:
	var out := raw
	for k in vars:
		out = out.replace("{%s}" % str(k), str(vars[k]))
	# Fallback cleanup in case a placeholder wasn't passed
	out = out.replace("{target}", "ce rival")
	out = out.replace("{ally}", "l'ami")
	out = out.replace("{leader}", "le premier")
	out = out.replace("{actor}", "toi")
	out = out.replace("{dist}", "2")
	out = out.replace("{item}", "un bonus")
	out = out.replace("{ally_item}", "ton bonus")
	out = out.replace("{goal_dir}", "bord adverse")
	return out

func _pick_non_repeating(pool_key: String, lines: Array) -> String:
	if lines.is_empty():
		return "Haha !"
	if lines.size() == 1:
		return str(lines[0])
	var last_idx: int = int(_last_dialogue_pick.get(pool_key, -1))
	var idx := randi() % lines.size()
	if idx == last_idx:
		idx = (idx + 1 + (randi() % (lines.size() - 1))) % lines.size()
	_last_dialogue_pick[pool_key] = idx
	return str(lines[idx])

func pick_dialogue_call(event_key: String, char_id: String, vars: Dictionary = {}) -> String:
	var by_char: Dictionary = DIALOGUE_CALLS.get(event_key, {})
	var lines: Array = by_char.get(char_id, by_char.get("bleu", ["Haha !"]))
	var chosen := _pick_non_repeating("call_%s_%s" % [event_key, char_id], lines)
	return _format_dialogue(chosen, vars)

func pick_dialogue_reply(event_key: String, char_id: String, vars: Dictionary = {}) -> String:
	var by_char: Dictionary = DIALOGUE_REPLIES.get(event_key, {})
	var lines: Array = by_char.get(char_id, by_char.get("bleu", ["Bien joué !"]))
	var chosen := _pick_non_repeating("reply_%s_%s" % [event_key, char_id], lines)
	return _format_dialogue(chosen, vars)

func get_power_snitch_label(power_id: String) -> String:
	match power_id:
		"hammer":
			return "un Marteau"
		"dynamite":
			return "de la Dynamite"
		"turret":
			return "une Mitrailleuse"
		"blackhole":
			return "un Trou Noir"
		"swap":
			return "un Échange"
		"banana":
			return "une Peau de Banane"
		"ninja":
			return "un Fumigène Ninja"
		_:
			return "un bonus louche"


func get_starting_walls_per_player() -> int:
	if game_mode == "salon" and salon_walls_override > 0:
		return salon_walls_override
	if player_count <= 2:
		return 10
	elif player_count == 3:
		return 7
	return 5

func get_active_slots() -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	for i in range(clampi(player_count, 2, 4)):
		res.append(get_slot_resolved(i))
	return res

func is_spectator_match() -> bool:
	var active := get_active_slots()
	if active.is_empty():
		return false
	for s in active:
		if not bool(s.get("is_bot", false)):
			return false
	return true

func set_all_bots_mode(all_bots: bool) -> void:
	if slot_configs.is_empty():
		return
	slot_configs[0]["is_bot"] = all_bots
	if all_bots:
		for i in range(1, slot_configs.size()):
			slot_configs[i]["is_bot"] = true

func get_power_info(power_id: String) -> Dictionary:
	return POWERS.get(power_id, {})

func get_random_power_id() -> String:
	return POWER_KEYS[randi() % POWER_KEYS.size()]

func get_current_charted_arena_id() -> String:
	var stage_w := LeagueSeasonSystem.get_current_stage_world(ranked_profile)
	return str(stage_w.get("arena_id", ArenaCatalog.DEFAULT_ARENA_ID))

func get_current_charted_arena() -> Dictionary:
	return ArenaCatalog.get_arena(get_current_charted_arena_id())

func set_selected_arena(arena_id: String) -> void:
	# Manual arena picking stays disabled (AAA flow); only authoritative online room sync locks a concrete arena ID
	if game_mode == "salon" and ArenaCatalog.is_valid_arena_id(arena_id) and arena_id != ArenaCatalog.RANDOM_ID:
		selected_arena_id = arena_id
		active_arena_id = arena_id
		return
	selected_arena_id = ArenaCatalog.RANDOM_ID

func roll_next_random_arena_id() -> String:
	# Fair 40-Arena Random Bag:
	# - Visits ALL 40 canonical worlds randomly before reshuffling so the game NEVER feels repetitive
	# - Strictly guarantees two consecutive races NEVER play on the same arena (even across restarts!)
	var all_arenas := ArenaCatalog.get_all_arenas()
	var valid_ids: Array[String] = []
	for a in all_arenas:
		var aid := str(a.get("id", ""))
		if not aid.is_empty() and not valid_ids.has(aid):
			valid_ids.append(aid)
	if valid_ids.is_empty():
		return ArenaCatalog.DEFAULT_ARENA_ID

	var raw_bag: Variant = player_profile.get("arena_rotation_bag", [])
	var clean_bag: Array[String] = []
	if raw_bag is Array:
		for av in (raw_bag as Array):
			var s := ArenaCatalog.normalize_arena_id(str(av))
			if valid_ids.has(s) and not clean_bag.has(s):
				clean_bag.append(s)

	var last_id := str(player_profile.get("last_random_arena_id", ""))
	if last_id.is_empty() and ArenaCatalog.is_valid_arena_id(active_arena_id):
		last_id = active_arena_id

	if clean_bag.is_empty():
		clean_bag = valid_ids.duplicate()
		clean_bag.shuffle()
		if clean_bag.size() >= 2 and (clean_bag[0] == last_id or clean_bag[0] == active_arena_id):
			var swap_idx := randi_range(1, clean_bag.size() - 1)
			var tmp := clean_bag[0]
			clean_bag[0] = clean_bag[swap_idx]
			clean_bag[swap_idx] = tmp

	var chosen: String = clean_bag.pop_front()
	if (chosen == last_id or chosen == active_arena_id) and not clean_bag.is_empty():
		clean_bag.append(chosen)
		chosen = clean_bag.pop_front()

	player_profile["arena_rotation_bag"] = clean_bag
	player_profile["last_random_arena_id"] = chosen
	save_player_profile()
	return chosen

func resolve_active_arena() -> Dictionary:
	if tutorial_match_active:
		active_arena_id = ArenaCatalog.DEFAULT_ARENA_ID
		selected_arena_id = active_arena_id
		return ArenaCatalog.get_arena(active_arena_id)
	# In an active online friend salon, honor the host's synced random arena so all peers play on the exact same board!
	var online_salon_active := (game_mode == "salon" and OnlineMultiplayer != null and (OnlineMultiplayer.is_online_match or OnlineMultiplayer.is_in_room))
	if online_salon_active and ArenaCatalog.is_valid_arena_id(selected_arena_id) and selected_arena_id != ArenaCatalog.RANDOM_ID:
		active_arena_id = selected_arena_id
		return ArenaCatalog.get_arena(active_arena_id)
	var rolled_id := roll_next_random_arena_id()
	selected_arena_id = ArenaCatalog.RANDOM_ID
	active_arena_id = rolled_id
	return ArenaCatalog.get_arena(active_arena_id)

func get_active_arena() -> Dictionary:
	if not ArenaCatalog.is_valid_arena_id(active_arena_id):
		active_arena_id = roll_next_random_arena_id()
	return ArenaCatalog.get_arena(active_arena_id)

func get_selected_arena_label() -> String:
	return "🎲 Aléatoire (40 Mondes)"

func sync_slot_goal_labels_for_camp_layout(rot: int, mirror: bool = false) -> void:
	if slot_configs.is_empty():
		return
	var eff_tm := team_mode if player_count >= 4 else "ffa"
	var starts := BoardLogic.compute_camp_starts(slot_configs.size(), eff_tm, rot, mirror)
	for i in range(mini(slot_configs.size(), starts.size())):
		var st: Dictionary = starts[i]
		slot_configs[i]["goal_label"] = BoardLogic.format_goal_edge_label(str(st["goal_axis"]), int(st["goal_val"]))

func prepare_next_match_camp_layout(is_online: bool = false, online_rot: int = 0, online_mirror: bool = false) -> Dictionary:
	if tutorial_match_active:
		active_camp_rotation = 0
		active_camp_mirror = false
		_camp_layout_prepared = true
		sync_slot_goal_labels_for_camp_layout(0, false)
		return {"rotation": 0, "mirror": false}

	if is_online:
		active_camp_rotation = posmod(online_rot, 4)
		active_camp_mirror = online_mirror
		_camp_layout_prepared = true
		sync_slot_goal_labels_for_camp_layout(active_camp_rotation, active_camp_mirror)
		return {"rotation": active_camp_rotation, "mirror": active_camp_mirror}

	# Fair 4-Camp Bag Rotation:
	# - Visits ALL 4 cardinal sides (Nord, Est, Sud, Ouest) once per 4-match cycle
	# - Strictly guarantees NEVER starting on the same side twice in a row (even across restarts!)
	# - Alternates lateral mirror across cycles so neighboring camp colors also vary regularly!
	var raw_bag: Variant = player_profile.get("camp_rotation_bag", [])
	var clean_bag: Array[int] = []
	if raw_bag is Array:
		for bv in (raw_bag as Array):
			var iv := posmod(int(bv), 4)
			if not clean_bag.has(iv):
				clean_bag.append(iv)
	var last_rot := posmod(int(player_profile.get("last_camp_rotation", 0)), 4)
	var mirror_now := bool(player_profile.get("camp_mirror_toggle", false))
	if clean_bag.is_empty():
		clean_bag = [0, 1, 2, 3]
		clean_bag.shuffle()
		if clean_bag[0] == last_rot:
			var swap_i := randi_range(1, 3)
			var tmp := clean_bag[0]
			clean_bag[0] = clean_bag[swap_i]
			clean_bag[swap_i] = tmp
		mirror_now = not mirror_now
		player_profile["camp_mirror_toggle"] = mirror_now
	var chosen: int = clean_bag.pop_front()
	if chosen == last_rot and not clean_bag.is_empty():
		clean_bag.append(chosen)
		chosen = clean_bag.pop_front()
	player_profile["camp_rotation_bag"] = clean_bag
	player_profile["last_camp_rotation"] = chosen
	save_player_profile()

	active_camp_rotation = chosen
	active_camp_mirror = mirror_now
	_camp_layout_prepared = true
	sync_slot_goal_labels_for_camp_layout(active_camp_rotation, active_camp_mirror)
	return {"rotation": active_camp_rotation, "mirror": active_camp_mirror}

func consume_match_camp_layout(is_online: bool = false, online_rot: int = 0, online_mirror: bool = false) -> Dictionary:
	if tutorial_match_active:
		_camp_layout_prepared = false
		active_camp_rotation = 0
		active_camp_mirror = false
		sync_slot_goal_labels_for_camp_layout(0, false)
		return {"rotation": 0, "mirror": false}
	if is_online:
		_camp_layout_prepared = false
		active_camp_rotation = posmod(online_rot, 4)
		active_camp_mirror = online_mirror
		sync_slot_goal_labels_for_camp_layout(active_camp_rotation, active_camp_mirror)
		return {"rotation": active_camp_rotation, "mirror": active_camp_mirror}
	if _camp_layout_prepared:
		_camp_layout_prepared = false
		sync_slot_goal_labels_for_camp_layout(active_camp_rotation, active_camp_mirror)
		return {"rotation": active_camp_rotation, "mirror": active_camp_mirror}
	var rolled := prepare_next_match_camp_layout(false)
	_camp_layout_prepared = false
	return rolled

