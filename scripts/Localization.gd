extends RefCounted
class_name Localization

# ==============================================================================
# MAWA RIVALS — REAL MULTI-LANGUAGE LOCALIZATION ENGINE (FR / EN / ES)
# Zero-placeholder runtime i18n wired directly to GameState.app_settings["language"].
# ==============================================================================

const STRINGS: Dictionary = {
	# --- HOME & NAVIGATION ---
	"home_play": {"Français": "  JOUER", "English": "  PLAY", "Español": "  JUGAR"},
	"home_join": {"Français": " REJOINDRE\n SALON", "English": " JOIN\n ROOM", "Español": " UNIRSE\n SALA"},
	"home_style_cta": {"Français": "✨ COMPOSE TON STYLE", "English": "✨ BUILD YOUR STYLE", "Español": "✨ CREA TU ESTILO"},
	"tab_style": {"Français": "STYLE 3D", "English": "3D STUDIO", "Español": "ESTILO 3D"},
	"tab_collection": {"Français": "COLLECTION", "English": "COLLECTION", "Español": "COLECCIÓN"},
	"tab_rules": {"Français": "RÈGLES", "English": "RULES", "Español": "REGLAS"},
	"btn_back": {"Français": "RETOUR", "English": "BACK", "Español": "VOLVER"},
	"btn_close": {"Français": "FERMER", "English": "CLOSE", "Español": "CERRAR"},
	"btn_cancel": {"Français": "ANNULER", "English": "CANCEL", "Español": "CANCELAR"},
	"btn_save": {"Français": "SAUVEGARDER", "English": "SAVE", "Español": "GUARDAR"},
	"btn_understood": {"Français": "C'EST COMPRIS !", "English": "GOT IT!", "Español": "¡ENTENDIDO!"},
	"btn_tutorial": {"Français": "🎓 TUTORIEL INTERACTIF (45s)", "English": "🎓 INTERACTIVE TUTORIAL (45s)", "Español": "🎓 TUTORIAL INTERACTIVO (45s)"},
	"lvl_short": {"Français": "Niv. %d", "English": "Lv. %d", "Español": "Niv. %d"},

	# --- PLAY MODE MODAL ---
	"play_title_a": {"Français": "CHOISIS", "English": "CHOOSE", "Español": "ELIGE"},
	"play_title_b": {"Français": "TON ARÈNE & MODE", "English": "ARENA & MODE", "Español": "ARENA Y MODO"},
	"play_players": {"Français": "JOUEURS :", "English": "PLAYERS:", "Español": "JUGADORES:"},
	"play_players_btn": {"Français": "%d JOUEURS", "English": "%d PLAYERS", "Español": "%d JUGADORES"},
	"play_ai_level": {"Français": "NIVEAU IA :", "English": "AI LEVEL:", "Español": "NIVEL IA:"},
	"play_living_arena": {"Français": "ARÈNE VIVANTE :", "English": "LIVING ARENA:", "Español": "ARENA VIVA:"},
	"play_living_on": {"Français": "⚡ ACTIF (Mécanique d'arène)", "English": "⚡ ON (Arena Mechanic)", "Español": "⚡ ACTIVO (Mecánica de arena)"},
	"play_living_off": {"Français": "♟ CLASSIQUE PUR", "English": "♟ PURE CLASSIC", "Español": "♟ CLÁSICO PURO"},
	"play_quick": {"Français": "PARTIE RAPIDE\n(Locale • %dJ)", "English": "QUICK MATCH\n(Local • %dP)", "Español": "PARTIDA RÁPIDA\n(Local • %dJ)"},
	"play_ranked": {"Français": "MODE CLASSÉ\n(Arène • %dJ)", "English": "RANKED MODE\n(Arena • %dP)", "Español": "MODO CLASIFICATORIO\n(Arena • %dJ)"},
	"play_salon": {"Français": "CRÉER UN SALON\n(Règles perso)", "English": "CREATE ROOM\n(Custom rules)", "Español": "CREAR SALA\n(Reglas perso)"},
	"play_bots": {"Français": "COMBAT DE BOTS  •  Regarder %d Bots s'affronter seuls", "English": "BOT BATTLE  •  Watch %d Bots clash live", "Español": "BATALLA DE BOTS  •  Ver %d Bots luchar"},
	"play_random_arena": {"Français": "🎲 Auto (40)", "English": "🎲 Auto (40)", "Español": "🎲 Auto (40)"},

	# --- AI DIFFICULTY ---
	"diff_detente": {"Français": "Détente", "English": "Chill", "Español": "Relajado"},
	"diff_rival": {"Français": "Rival", "English": "Rival", "Español": "Rival"},
	"diff_stratege": {"Français": "Stratège", "English": "Tactician", "Español": "Estratega"},
	"diff_legende": {"Français": "Légende", "English": "Legend", "Español": "Leyenda"},

	# --- MISSIONS ---
	"missions_btn": {"Français": "🎯 Missions", "English": "🎯 Quests", "Español": "🎯 Misiones"},
	"missions_title_a": {"Français": "MISSIONS &", "English": "DAILY", "Español": "MISIONES Y"},
	"missions_title_b": {"Français": "DÉFIS DE MATCH", "English": "QUESTS & CHALLENGES", "Español": "DESAFÍOS"},
	"missions_claim": {"Français": "🎁 RÉCLAMER", "English": "🎁 CLAIM", "Español": "🎁 RECLAMAR"},
	"missions_progress": {"Français": "En cours", "English": "In progress", "Español": "En curso"},
	"missions_claimed_toast": {"Français": "🎉 Mission validée ! +%d Coins • +%d XP !", "English": "🎉 Quest complete! +%d Coins • +%d XP!", "Español": "🎉 ¡Misión completada! +%d Coins • +%d XP!"},
	"missions_sub": {"Français": "Accomplis des objectifs en match pour gagner des Mawa Coins et de l'XP !", "English": "Complete match goals to earn Mawa Coins and XP!", "Español": "¡Completa objetivos en partida para ganar Mawa Coins y XP!"},

	# --- SETTINGS MODAL ---
	"set_title_a": {"Français": "PARAMÈTRES", "English": "GENERAL", "Español": "AJUSTES"},
	"set_title_b": {"Français": "GÉNÉRAUX", "English": "SETTINGS", "Español": "GENERALES"},
	"set_audio": {"Français": "AUDIO & CONTRÔLES", "English": "AUDIO & CONTROLS", "Español": "AUDIO Y CONTROLES"},
	"set_sound": {"Français": "Son général", "English": "Master Sound", "Español": "Sonido general"},
	"set_music": {"Français": "Musique", "English": "Music", "Español": "Música"},
	"set_sfx": {"Français": "Effets sonores", "English": "Sound FX", "Español": "Efectos SFX"},
	"set_vib": {"Français": "Vibrations", "English": "Haptics", "Español": "Vibración"},
	"set_lang": {"Français": "Langue", "English": "Language", "Español": "Idioma"},
	"set_notifs": {"Français": "NOTIFICATIONS", "English": "NOTIFICATIONS", "Español": "NOTIFICACIONES"},
	"set_acc": {"Français": "ACCESSIBILITÉ & GPU", "English": "ACCESSIBILITY & GPU", "Español": "ACCESIBILIDAD Y GPU"},
	"set_cb": {"Français": "Mode daltonien", "English": "Colorblind Mode", "Español": "Modo daltónico"},
	"set_large": {"Français": "Texte agrandi", "English": "Large Text", "Español": "Texto grande"},
	"set_gfx": {"Français": "Graphismes & VFX", "English": "Graphics & VFX", "Español": "Gráficos y VFX"},
	"set_voices_hdr": {"Français": "PERSONNALITÉ SONORE DE LA PARTIE", "English": "MATCH VOICE PERSONALITY", "Español": "PERSONALIDAD DE VOCES"},
	"set_voices": {"Français": "Voix des personnages", "English": "Character Voices", "Español": "Voces de personajes"},

	# --- ARENA HUD ---
	"hud_turn": {"Français": "Tour de %s", "English": "%s's Turn", "Español": "Turno de %s"},
	"hud_move": {"Français": "Bouger", "English": "Move", "Español": "Mover"},
	"hud_wall": {"Français": "Mur (%d)", "English": "Wall (%d)", "Español": "Muro (%d)"},
	"hud_wall_retrieve": {"Français": "Retirer mur", "English": "Recall wall", "Español": "Recoger muro"},
	"hud_rotate": {"Français": "Pivoter (%s)", "English": "Rotate (%s)", "Español": "Girar (%s)"},
	"hud_place": {"Français": "✓ Poser", "English": "✓ Place", "Español": "✓ Colocar"},
	"hud_place_laser": {"Français": "⚡ Poser Laser", "English": "⚡ Place Laser", "Español": "⚡ Poner Láser"},
	"hud_emotes": {"Français": "Emotes", "English": "Emotes", "Español": "Gestos"},
	"hud_bonus_hint": {"Français": "Bonus : marche sur un cadeau (?)", "English": "Bonus: step on a gift (?)", "Español": "Bonus: pisa un regalo (?)"},
	"hud_pause_title": {"Français": "PARTIE EN PAUSE", "English": "GAME PAUSED", "Español": "PARTIDA EN PAUSA"},
	"hud_resume": {"Français": "REPRENDRE", "English": "RESUME", "Español": "REANUDAR"},
	"hud_restart": {"Français": "RECOMMENCER", "English": "RESTART", "Español": "REINICIAR"},
	"hud_quit": {"Français": "QUITTER L'ARÈNE", "English": "LEAVE ARENA", "Español": "SALIR DE LA ARENA"},

	# --- TUTORIAL ---
	"tut_badge": {"Français": "🎓 TUTORIEL • ÉTAPE %d / 3", "English": "🎓 TUTORIAL • STEP %d / 3", "Español": "🎓 TUTORIAL • PASO %d / 3"},
	"tut_skip": {"Français": "Passer", "English": "Skip", "Español": "Saltar"},
	"tut_s1_title": {"Français": "1. Avance vers le bord opposé !", "English": "1. Move toward the opposite edge!", "Español": "1. ¡Avanza hacia el borde opuesto!"},
	"tut_s1_body": {"Français": "Touche une case lumineuse (ou glisse/flèches) pour avancer et ramasser le cadeau mystère (?).", "English": "Tap a glowing tile (or swipe/arrows) to move forward and grab the mystery gift (?).", "Español": "Toca una casilla brillante (o desliza/flechas) para avanzar y recoger el regalo misterioso (?)."},
	"tut_s2_title": {"Français": "2. Bloque ton rival avec un Mur !", "English": "2. Block your rival with a Wall!", "Español": "2. ¡Bloquea a tu rival con un Muro!"},
	"tut_s2_body": {"Français": "Clique sur « Mur », pivote si besoin, et pose-le sur le plateau (la pilule indique le détour infligé !).", "English": "Tap 'Wall', rotate if needed, and place it on the board (the pill shows the detour added!).", "Español": "Pulsa 'Muro', gira si hace falta y colócalo en el tablero (¡el aviso muestra el desvío!)."},
	"tut_s3_title": {"Français": "3. Déclenche ton Pouvoir Mystère !", "English": "3. Unleash your Mystery Power!", "Español": "3. ¡Activa tu Poder Misterioso!"},
	"tut_s3_body": {"Français": "Active ton pouvoir dans la barre du bas (Mur Laser ou Fumigène Ninja) pour renverser le match !", "English": "Activate your power in the bottom bar (Laser Wall or Ninja Smoke) to turn the tide!", "Español": "¡Activa tu poder en la barra inferior (Muro Láser o Humo Ninja) para cambiar el partido!"},
	"tut_done_title": {"Français": "🏆 TUTORIEL TERMINÉ !", "English": "🏆 TUTORIAL COMPLETE!", "Español": "🏆 ¡TUTORIAL COMPLETADO!"},
	"tut_done_body": {"Français": "+100 Mawa Coins offerts ! Tu maîtrises MAWA RIVALS — fonce vers la victoire !", "English": "+100 Mawa Coins awarded! You mastered MAWA RIVALS — race to victory!", "Español": "¡+100 Mawa Coins de regalo! Ya dominas MAWA RIVALS — ¡corre a la victoria!"},

	# --- ARENA MODIFIERS ---
	"mod_ciel_eternel": {"Français": "💨 Dalles Vent : +1 bond bonus vers ton but !", "English": "💨 Wind Tiles: +1 bonus dash toward goal!", "Español": "💨 Casillas Viento: ¡+1 salto extra a tu meta!"},
	"mod_mont_volcanique": {"Français": "🌋 Geysers Magma : éruption tous les 2 tours !", "English": "🌋 Magma Geysers: erupt every 2 turns!", "Español": "🌋 Géiseres Magma: ¡erupción cada 2 turnos!"},
	"mod_neo_metropolis": {"Français": "⚡ Surcharge Cyber : +1 Mur bonus gratuit !", "English": "⚡ Cyber Overcharge: +1 free bonus Wall!", "Español": "⚡ Sobrecarga Cyber: ¡+1 Muro extra gratis!"},
	"mod_royaume_glace": {"Français": "❄ Glace Miroir : glissade +1 case en avant !", "English": "❄ Mirror Ice: slide +1 extra tile forward!", "Español": "❄ Hielo Espejo: ¡desliza +1 casilla extra!"},
	"mod_jungle_royale": {"Français": "🌿 Lianes Ressort : bond bonus + cadeau !", "English": "🌿 Spring Vines: bonus bounce + gift!", "Español": "🌿 Lianas Resorte: ¡salto extra + regalo!"},
	"mod_arene_galactique": {"Français": "🪐 Portails Liés : téléportation instantanée !", "English": "🪐 Linked Portals: instant warp across board!", "Español": "🪐 Portales Enlazados: ¡teletransporte instantáneo!"},
	"mod_sanctuaire_sakura": {"Français": "🌸 Souffle Sakura : bond pétales + cadeau mystère !", "English": "🌸 Sakura Breeze: petal dash + mystery gift!", "Español": "🌸 Brisa Sakura: ¡salto de pétalos + regalo!"},
	"mod_machu_picchu": {"Français": "⛰ Élan des Andes : +1 bond vers ton camp !", "English": "⛰ Andean Surge: +1 dash toward goal!", "Español": "⛰ Impulso Andino: ¡+1 salto hacia tu meta!"},
	"mod_pyramides_gizeh": {"Français": "🏜 Sceau du Pharaon : +1 Mur doré & avancée !", "English": "🏜 Pharaoh's Seal: +1 gold Wall & dash!", "Español": "🏜 Sello del Faraón: ¡+1 Muro dorado y avance!"},
	"mod_grande_muraille": {"Français": "🏯 Bastion du Dragon : +1 Mur fortifié gratuit !", "English": "🏯 Dragon Bastion: +1 free fortress Wall!", "Español": "🏯 Bastión del Dragón: ¡+1 Muro gratis!"},
	"mod_taj_mahal": {"Français": "🕌 Bassin du Taj : glissade royale + cadeau !", "English": "🕌 Taj Pool: royal glide + mystery gift!", "Español": "🕌 Estanque del Taj: ¡deslizamiento + regalo!"},
	"mod_paris_eiffel": {"Français": "🗼 Éclat de Paris : +1 bond lumineux !", "English": "🗼 Paris Spark: +1 radiant dash!", "Español": "🗼 Destello de París: ¡+1 salto luminoso!"},
	"mod_colisee_rome": {"Français": "🏟 Charge du Colisée : +1 bond & +1 Mur !", "English": "🏟 Colosseum Charge: +1 dash & +1 Wall!", "Español": "🏟 Carga del Coliseo: ¡+1 salto y +1 Muro!"},
	"mod_canyon_petra": {"Français": "🏺 Source de Pétra : rebond oasis + cadeau !", "English": "🏺 Petra Oasis: spring bounce + gift!", "Español": "🏺 Oasis de Petra: ¡salto + regalo!"},
	"mod_cite_steampunk": {"Français": "⚙ Poussée Vapeur : propulsion +1 case !", "English": "⚙ Steam Boost: +1 tile steam dash!", "Español": "⚙ Impulso Vapor: ¡propulsión +1 casilla!"},
	"mod_observatoire_celeste": {"Français": "🔭 Portails Astraux : téléportation céleste !", "English": "🔭 Astral Portals: celestial warp!", "Español": "🔭 Portales Astrales: ¡teletransporte celeste!"},
	"mod_atlantis_abysses": {"Français": "🔱 Courant d'Atlantis : propulsion + cadeau marin !", "English": "🔱 Atlantis Surge: ocean boost + gift!", "Español": "🔱 Corriente de Atlantis: ¡impulso + regalo!"},
	"mod_base_lunaire": {"Français": "🌙 Gravité Lunaire : +1 bond spatial vers ton but !", "English": "🌙 Lunar Gravity: +1 low-G dash!", "Español": "🌙 Gravedad Lunar: ¡+1 salto espacial!"},
	"mod_vaisseau_amiral": {"Français": "🚀 Portails Hyperespace : téléportation instantanée !", "English": "🚀 Hyperspace Portals: instant warp!", "Español": "🚀 Portales Hiperespacio: ¡teletransporte!"},
	"mod_grotte_cristal": {"Français": "💎 Charge Cristalline : +1 Mur bonus gratuit !", "English": "💎 Crystal Charge: +1 free bonus Wall!", "Español": "💎 Carga Cristalina: ¡+1 Muro gratis!"},
	"mod_table_festin": {"Français": "🍽️ Élan du Banquet : bond royal + cadeau !", "English": "🍽️ Banquet Dash: royal bounce + gift!", "Español": "🍽️ Impulso del Banquete: ¡salto + regalo!"},
	"mod_venise_canaux": {"Français": "🚣 Courant du Canal : +1 bond doré !", "English": "🚣 Canal Current: +1 golden dash!", "Español": "🚣 Corriente del Canal: ¡+1 salto dorado!"},
	"mod_chateau_royal": {"Français": "🏰 Charge Royale : +1 bond & +1 Mur !", "English": "🏰 Royal Charge: +1 dash & +1 Wall!", "Español": "🏰 Carga Real: ¡+1 salto y +1 Muro!"},
	"mod_savane_soleil": {"Français": "🦁 Ruée de la Savane : +1 bond & +1 Mur !", "English": "🦁 Savanna Rush: +1 dash & +1 Wall!", "Español": "🦁 Carrera de Sabana: ¡+1 salto y +1 Muro!"},
	"mod_bibliotheque_magique": {"Français": "📚 Grimoire Secret : +1 Mur enchanté gratuit !", "English": "📚 Secret Grimoire: +1 free enchanted Wall!", "Español": "📚 Grimorio Secreto: ¡+1 Muro gratis!"},
	"mod_lagon_pirates": {"Français": "🏴‍☠️ Vague Pirate : rebond + trésor mystère !", "English": "🏴‍☠️ Pirate Surge: bounce + mystery chest!", "Español": "🏴‍☠️ Ola Pirata: ¡salto + tesoro!"},
	"mod_laboratoire_alchimie": {"Français": "⚗️ Élixir d'Or : +1 Mur alchimique gratuit !", "English": "⚗️ Golden Elixir: +1 free alchemy Wall!", "Español": "⚗️ Elixir de Oro: ¡+1 Muro gratis!"},
	"mod_temple_maya": {"Français": "🐆 Liane du Temple : bond jade + cadeau !", "English": "🐆 Temple Vine: jade bounce + gift!", "Español": "🐆 Liana Maya: ¡salto jade + regalo!"},
	"mod_sanctuaire_automne": {"Français": "🍁 Brise d'Automne : bond d'érables + cadeau !", "English": "🍁 Autumn Breeze: maple dash + gift!", "Español": "🍁 Brisa de Otoño: ¡salto + regalo!"},
	"mod_fjord_boreal": {"Français": "🌌 Glace Boréale : glissade +1 case en avant !", "English": "🌌 Boreal Ice: slide +1 extra tile!", "Español": "🌌 Hielo Boreal: ¡desliza +1 casilla!"},
	"mod_colonie_mars": {"Français": "🔴 Jet Martien : +1 bond propulsé vers ton camp !", "English": "🔴 Mars Thruster: +1 propelled dash!", "Español": "🔴 Impulsor Marciano: ¡+1 salto propulsado!"},
	"mod_station_supernova": {"Français": "🌠 Portails Supernova : téléportation cosmique !", "English": "🌠 Supernova Portals: cosmic warp!", "Español": "🌠 Portales Supernova: ¡teletransporte!"},
	"mod_grotte_magma": {"Français": "🌋 Geysers de Rubis : explosion -3 cases tous les 2 tours !", "English": "🌋 Ruby Geysers: -3 tile blast every 2 turns!", "Español": "🌋 Géiseres Rubí: ¡explosión -3 casillas!"},
	"mod_cite_emeraude": {"Français": "✳ Remous d'Émeraude : propulsion + cadeau !", "English": "✳ Emerald Surge: boost + gift!", "Español": "✳ Corriente Esmeralda: ¡impulso + regalo!"},
	"mod_patisserie_royale": {"Français": "🍰 Sucre Royal : bond gourmand + cadeau !", "English": "🍰 Royal Sugar: sweet bounce + gift!", "Español": "🍰 Azúcar Real: ¡salto + regalo!"},
	"mod_venise_carnaval": {"Français": "🎭 Éclat du Carnaval : +1 bond festif !", "English": "🎭 Carnival Spark: +1 festive dash!", "Español": "🎭 Destello Carnaval: ¡+1 salto festivo!"},
	"mod_canyon_rubis": {"Français": "♦ Charge du Canyon : +1 bond & +1 Mur !", "English": "♦ Canyon Charge: +1 dash & +1 Wall!", "Español": "♦ Carga del Cañón: ¡+1 salto y +1 Muro!"},
	"mod_olympe_soleil": {"Français": "⚡ Foudre d'Olympe : +1 bond lumineux !", "English": "⚡ Olympus Bolt: +1 radiant dash!", "Español": "⚡ Rayo del Olimpo: ¡+1 salto luminoso!"},
	"mod_atoll_corail": {"Français": "🏝 Vague Corail : rebond turquoise + cadeau !", "English": "🏝 Coral Wave: lagoon bounce + gift!", "Español": "🏝 Ola Coral: ¡salto + regalo!"},
	"mod_archive_astrale": {"Français": "✨ Portails Étoilés : téléportation astrale !", "English": "✨ Star Portals: astral warp!", "Español": "✨ Portales Estelares: ¡teletransporte!"},
}

static func get_lang() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		var gs := tree.root.get_node_or_null("GameState")
		if gs != null and gs.app_settings is Dictionary:
			var l := str(gs.app_settings.get("language", "Français"))
			if l in ["Français", "English", "Español"]:
				return l
	return "Français"

static func t(key: String, fallback: String = "") -> String:
	var lang := get_lang()
	if STRINGS.has(key):
		var entry: Dictionary = STRINGS[key]
		if entry.has(lang):
			return str(entry[lang])
		if entry.has("Français"):
			return str(entry["Français"])
	return fallback if not fallback.is_empty() else key

static func tf(key: String, args: Array, fallback: String = "") -> String:
	var tmpl := t(key, fallback)
	if args.size() == 1:
		return tmpl % args[0]
	return tmpl % args
