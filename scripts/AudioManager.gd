extends Node

# ==============================================================================
# MAWA RIVALS — AAA 3D/4D SPATIAL AUDIO, 48 TRACKS & 40-WORLD BIOME ENGINE (V28)
# - Real Godot 4 3D Spatial Audio (AudioStreamPlayer3D pool + AudioListener3D on
#   Camera3D): as you zoom in or pan across the board, footsteps, explosions,
#   pistol shots, snowballs, wall slams & voices pan & attenuate in real 3D/4D!
# - Dynamic Bus Reverb (ArenaSpaceFX) matched to each world's real acoustics
#   (cathedral/cave echo, underwater warmth, starship metallic hall, open sky)!
# - 4D Moving Environmental Stereo Soundscapes for ALL 40 worlds (ZERO particle
#   chimes — pure desert wind, Parisian boulevard/river, underwater currents,
#   cavern drips, spaceship hum, tropical surf, savanna breeze + Night layer)!
# - 48 bespoke arena music tracks (3 moods per family) + 5-channel balanced mix!
# ==============================================================================

signal track_changed(track_title: String, mood_id: String)

var _bgm_players: Array[AudioStreamPlayer] = []
var _active_bgm_idx: int = 0
var _current_bgm_key: String = "menu"
var _current_arena_id: String = ""
var _current_mood_idx: int = 1
var _bgm_streams: Dictionary = {}
var _bgm_started: bool = false
var _crossfade_tween: Tween
var _dynamic_intensity: float = 0.0
var _target_intensity: float = 0.0
var _track_rotate_timer: float = 0.0
var _climax_shifted: bool = false

# World atmosphere / biome ambience + 4D moving spatial surround + Night layer
var _amb_players: Array[AudioStreamPlayer] = []
var _active_amb_idx: int = 0
var _night_amb_player: AudioStreamPlayer
var _amb_4d_orbit_player: AudioStreamPlayer3D
var _amb_4d_angle: float = 0.0
var _current_amb_arena: String = ""
var _amb_tween: Tween
var _night_blend: float = 0.0

# 2D UI SFX pool + 3D/4D Spatial World SFX & Spatial Voice Pools
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_3d_pool: Array[AudioStreamPlayer3D] = []
var _sfx_3d_rr: int = 0
var _voice_players: Array[AudioStreamPlayer] = []
var _voice_3d_pool: Array[AudioStreamPlayer3D] = []
var _voice_rr: int = 0
var _sfx_cache: Dictionary = {}
var _gibberish_cache: Dictionary = {}
var _spatial_bus_name: String = "Master"
var _reverb_effect: AudioEffectReverb = null
var _game_paused: bool = false
var _music_duck_db: float = 0.0
var _music_duck_target_db: float = 0.0
var _music_duck_hold: float = 0.0

const DUCK_TRIGGER_SFX: Dictionary = {
	"victory": -5.6,
	"dynamite": -5.0,
	"pistol_shot": -4.4,
	"turret_hit": -4.2,
	"blackhole": -4.8,
	"hole_fall": -4.6,
	"ice_freeze": -4.2,
	"hammer": -4.4,
}

const MENU_BGM_PATH: String = "res://assets/audio/bgm_arena.ogg"
const NIGHT_AMB_PATH: String = "res://assets/audio/ambience/amb_night_world.ogg"
const MOOD_IDS: Array[String] = ["calm", "fun", "action"]
const MOOD_LABELS: Dictionary = {
	"calm": "Calme & Émotion",
	"fun": "Fun & Joie",
	"action": "Action & Épique",
}

# Maps all 40 worlds -> 16 bespoke 3-mood music families (48 studio tracks!)
const ARENA_MUSIC_FAMILY: Dictionary = {
	"ciel_eternel": "ciel_eternel",
	"olympe_soleil": "ciel_eternel",
	"chateau_royal": "ciel_eternel",
	"mont_volcanique": "mont_volcanique",
	"grotte_magma": "mont_volcanique",
	"neo_metropolis": "neo_metropolis",
	"station_supernova": "neo_metropolis",
	"royaume_glace": "royaume_glace",
	"fjord_boreal": "royaume_glace",
	"atlantis_abysses": "royaume_glace",
	"jungle_royale": "jungle_royale",
	"savane_soleil": "jungle_royale",
	"lagon_pirates": "jungle_royale",
	"cite_emeraude": "jungle_royale",
	"arene_galactique": "arene_galactique",
	"base_lunaire": "arene_galactique",
	"vaisseau_amiral": "arene_galactique",
	"colonie_mars": "arene_galactique",
	"sanctuaire_sakura": "sanctuaire_sakura",
	"sanctuaire_automne": "sanctuaire_sakura",
	"machu_picchu": "machu_picchu",
	"temple_maya": "machu_picchu",
	"pyramides_gizeh": "pyramides_gizeh",
	"grande_muraille": "grande_muraille",
	"taj_mahal": "taj_mahal",
	"atoll_corail": "taj_mahal",
	"paris_eiffel": "paris_eiffel",
	"table_festin": "paris_eiffel",
	"patisserie_royale": "paris_eiffel",
	"colisee_rome": "colisee_rome",
	"venise_canaux": "colisee_rome",
	"venise_carnaval": "colisee_rome",
	"canyon_petra": "canyon_petra",
	"canyon_rubis": "canyon_petra",
	"cite_steampunk": "cite_steampunk",
	"laboratoire_alchimie": "cite_steampunk",
	"observatoire_celeste": "observatoire_celeste",
	"grotte_cristal": "observatoire_celeste",
	"bibliotheque_magique": "observatoire_celeste",
	"archive_astrale": "observatoire_celeste",
}

# Authentic environmental world soundscape mapping for ALL 40 worlds (ZERO particle chimes!)
const ARENA_AMBIENCE_FILE: Dictionary = {
	"ciel_eternel": "ciel_eternel",
	"olympe_soleil": "ciel_eternel",
	"mont_volcanique": "mont_volcanique",
	"grotte_magma": "mont_volcanique",
	"neo_metropolis": "neo_metropolis",
	"royaume_glace": "royaume_glace",
	"fjord_boreal": "royaume_glace",
	"jungle_royale": "jungle_royale",
	"temple_maya": "jungle_royale",
	"arene_galactique": "arene_galactique",
	"station_supernova": "starship",
	"vaisseau_amiral": "starship",
	"base_lunaire": "lunar_space",
	"colonie_mars": "pyramides_gizeh",
	"sanctuaire_sakura": "sanctuaire_sakura",
	"sanctuaire_automne": "sanctuaire_sakura",
	"machu_picchu": "machu_picchu",
	"pyramides_gizeh": "pyramides_gizeh",
	"grande_muraille": "grande_muraille",
	"taj_mahal": "taj_mahal",
	"paris_eiffel": "paris_eiffel",
	"colisee_rome": "colisee_rome",
	"venise_canaux": "coastal_lagoon",
	"venise_carnaval": "festival_city",
	"canyon_petra": "canyon_petra",
	"canyon_rubis": "canyon_petra",
	"cite_steampunk": "cite_steampunk",
	"laboratoire_alchimie": "cite_steampunk",
	"observatoire_celeste": "observatoire_celeste",
	"atlantis_abysses": "underwater",
	"cite_emeraude": "underwater",
	"grotte_cristal": "crystal_cave",
	"table_festin": "cozy_indoor",
	"patisserie_royale": "cozy_indoor",
	"bibliotheque_magique": "cozy_indoor",
	"archive_astrale": "cozy_indoor",
	"chateau_royal": "grande_muraille",
	"savane_soleil": "savanna_wind",
	"lagon_pirates": "coastal_lagoon",
	"atoll_corail": "coastal_lagoon",
}

# Per-world 3D room acoustics (room_size, damping, wet) for spatial SFX & voices!
const ARENA_ACOUSTICS: Dictionary = {
	"grotte_cristal":       {"room": 0.82, "damp": 0.30, "wet": 0.34},
	"grotte_magma":         {"room": 0.78, "damp": 0.36, "wet": 0.30},
	"atlantis_abysses":     {"room": 0.74, "damp": 0.65, "wet": 0.32},
	"cite_emeraude":        {"room": 0.72, "damp": 0.62, "wet": 0.30},
	"bibliotheque_magique": {"room": 0.64, "damp": 0.48, "wet": 0.24},
	"archive_astrale":      {"room": 0.68, "damp": 0.44, "wet": 0.26},
	"vaisseau_amiral":      {"room": 0.56, "damp": 0.34, "wet": 0.22},
	"station_supernova":    {"room": 0.58, "damp": 0.32, "wet": 0.24},
	"colisee_rome":         {"room": 0.66, "damp": 0.42, "wet": 0.22},
	"table_festin":         {"room": 0.34, "damp": 0.56, "wet": 0.14},
	"patisserie_royale":    {"room": 0.34, "damp": 0.56, "wet": 0.14},
	"laboratoire_alchimie": {"room": 0.48, "damp": 0.40, "wet": 0.20},
}

const ARENA_TRACK_TITLES: Dictionary = {
	"ciel_eternel":         ["Brise Céleste", "Envol Joyeux", "Assaut des Cieux"],
	"mont_volcanique":      ["Braises Calmes", "Danse du Magma", "Fureur Volcanique"],
	"neo_metropolis":       ["Pluie Néon", "Funk Cybernétique", "Poursuite Turbo"],
	"royaume_glace":        ["Aurore Polaire", "Valse des Flocons", "Tempête Boréale"],
	"jungle_royale":        ["Canopée Paisible", "Groove Tropical", "Tambours Royaux"],
	"arene_galactique":     ["Nébuleuse Douce", "Disco Stellaire", "Choc Galactique"],
	"sanctuaire_sakura":    ["Pétales au Vent", "Festival Sakura", "Duel du Samouraï"],
	"machu_picchu":         ["Brume des Andes", "Fête du Soleil", "Sommet des Incas"],
	"pyramides_gizeh":      ["Mirage Doré", "Caravane Joyeuse", "Colère du Pharaon"],
	"grande_muraille":      ["Jardin de Jade", "Lanternes en Fête", "Marche du Dragon"],
	"taj_mahal":            ["Reflets de Marbre", "Célébration Royale", "Éclair du Palais"],
	"paris_eiffel":         ["Soirée sur la Seine", "Bal Musette", "Sprint Parisien"],
	"colisee_rome":         ["Crépuscule Romain", "Fête du Forum", "Marche des Gladiateurs"],
	"canyon_petra":         ["Échos du Canyon", "Oasis Rythmée", "Course du Désert"],
	"cite_steampunk":       ["Horlogerie Douce", "Swing Mécanique", "Vapeur Maximale"],
	"observatoire_celeste": ["Étoiles Filantes", "Harmonie Astrale", "Éclipse Épique"],
}

const ARENA_SURFACE_MAP: Dictionary = {
	"neo_metropolis": "metal", "arene_galactique": "metal", "cite_steampunk": "metal",
	"base_lunaire": "metal", "vaisseau_amiral": "metal", "station_supernova": "metal",
	"royaume_glace": "ice", "fjord_boreal": "ice", "observatoire_celeste": "ice", "grotte_cristal": "ice",
	"jungle_royale": "wood", "sanctuaire_sakura": "wood", "sanctuaire_automne": "wood",
	"table_festin": "wood", "patisserie_royale": "wood", "bibliotheque_magique": "wood",
	"archive_astrale": "wood", "lagon_pirates": "wood", "atoll_corail": "wood",
	"pyramides_gizeh": "sand", "colisee_rome": "sand", "canyon_petra": "sand",
	"canyon_rubis": "sand", "savane_soleil": "sand", "colonie_mars": "sand",
}

const ARENA_WALL_MAT_MAP: Dictionary = {
	"neo_metropolis": "metal", "paris_eiffel": "metal", "cite_steampunk": "metal",
	"base_lunaire": "metal", "vaisseau_amiral": "metal", "station_supernova": "metal",
	"laboratoire_alchimie": "metal",
	"royaume_glace": "crystal", "fjord_boreal": "crystal", "arene_galactique": "crystal",
	"taj_mahal": "crystal", "observatoire_celeste": "crystal", "grotte_cristal": "crystal",
	"atlantis_abysses": "crystal", "cite_emeraude": "crystal", "archive_astrale": "crystal",
}

const SFX_PATHS: Dictionary = {
	"move": "res://assets/audio/sfx_move.wav",
	"wall": "res://assets/audio/sfx_wall.wav",
	"wall_stone": "res://assets/audio/sfx_wall_stone.wav",
	"wall_metal": "res://assets/audio/sfx_wall_metal.wav",
	"wall_crystal": "res://assets/audio/sfx_wall_crystal.wav",
	"step_stone": "res://assets/audio/sfx_step_stone.wav",
	"step_wood": "res://assets/audio/sfx_step_wood.wav",
	"step_ice": "res://assets/audio/sfx_step_ice.wav",
	"step_sand": "res://assets/audio/sfx_step_sand.wav",
	"step_metal": "res://assets/audio/sfx_step_metal.wav",
	"jump_whoosh": "res://assets/audio/sfx_jump_whoosh.wav",
	"tile_press": "res://assets/audio/sfx_tile_press.wav",
	"smoke_poof": "res://assets/audio/sfx_smoke_poof.wav",
	"spring_boing": "res://assets/audio/sfx_spring_boing.wav",
	"team_order": "res://assets/audio/sfx_team_order.wav",
	"crowd_cheer": "res://assets/audio/sfx_crowd_cheer.wav",
	"crowd_gasp": "res://assets/audio/sfx_crowd_gasp.wav",
	"snowball_throw": "res://assets/audio/sfx_snowball_throw.wav",
	"ice_freeze": "res://assets/audio/sfx_ice_freeze.wav",
	"ice_shatter": "res://assets/audio/sfx_ice_shatter.wav",
	"pistol_shot": "res://assets/audio/sfx_pistol_shot.wav",
	"teleport_warp": "res://assets/audio/sfx_teleport_warp.wav",
	"hole_fall": "res://assets/audio/sfx_hole_fall.wav",
	"gift": "res://assets/audio/sfx_gift.wav",
	"banana": "res://assets/audio/sfx_banana.wav",
	"blackhole": "res://assets/audio/sfx_blackhole.wav",
	"dynamite": "res://assets/audio/sfx_dynamite.wav",
	"hammer": "res://assets/audio/sfx_hammer.wav",
	"swap": "res://assets/audio/sfx_swap.wav",
	"ninja": "res://assets/audio/sfx_ninja.wav",
	"tick": "res://assets/audio/sfx_tick.wav",
	"tick_urgent": "res://assets/audio/sfx_tick_urgent.wav",
	"emote": "res://assets/audio/sfx_emote.wav",
	"click": "res://assets/audio/sfx_click.wav",
	"victory": "res://assets/audio/sfx_victory.wav",
	"turret_place": "res://assets/audio/sfx_turret_place.wav",
	"turret_fire": "res://assets/audio/sfx_turret_fire.wav",
	"turret_hit": "res://assets/audio/sfx_turret_hit.wav",
	"panic": "res://assets/audio/sfx_panic.wav",
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_core_audio_buses()
	_setup_spatial_reverb_bus()

	for i in range(2):
		var bp := AudioStreamPlayer.new()
		bp.name = "BGMPlayer_%d" % i
		bp.bus = &"Music"
		bp.autoplay = false
		bp.volume_db = -80.0
		add_child(bp)
		_bgm_players.append(bp)

	for i in range(2):
		var ap := AudioStreamPlayer.new()
		ap.name = "AmbPlayer_%d" % i
		ap.bus = &"Ambience"
		ap.autoplay = false
		ap.volume_db = -80.0
		add_child(ap)
		_amb_players.append(ap)

	_night_amb_player = AudioStreamPlayer.new()
	_night_amb_player.name = "NightAmbPlayer"
	_night_amb_player.bus = &"Ambience"
	_night_amb_player.autoplay = false
	_night_amb_player.volume_db = -80.0
	add_child(_night_amb_player)

	# 4D Orbiting Spatial Ambience Emitter (subtle left->right sweeping wind/ocean/city motion!)
	_amb_4d_orbit_player = AudioStreamPlayer3D.new()
	_amb_4d_orbit_player.name = "Amb4DOrbit"
	_amb_4d_orbit_player.bus = &"Ambience"
	_amb_4d_orbit_player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_amb_4d_orbit_player.unit_size = 16.0
	_amb_4d_orbit_player.max_distance = 60.0
	_amb_4d_orbit_player.panning_strength = 1.75
	_amb_4d_orbit_player.volume_db = -80.0
	add_child(_amb_4d_orbit_player)

	var menu_stream := _load_looping_stream(MENU_BGM_PATH)
	if menu_stream != null:
		_bgm_players[0].stream = menu_stream

	for i in range(12):
		var sp := AudioStreamPlayer.new()
		sp.name = "SFXPlayer_%d" % i
		sp.bus = &"SFX"
		sp.autoplay = false
		add_child(sp)
		_sfx_players.append(sp)

	# 12 real 3D Spatial SFX Players (full left/right/front/back & zoom distance positioning!)
	for i in range(12):
		var sp3 := AudioStreamPlayer3D.new()
		sp3.name = "SFX3D_%d" % i
		sp3.bus = _spatial_bus_name
		sp3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		sp3.unit_size = 11.5
		sp3.max_distance = 48.0
		sp3.panning_strength = 1.65
		sp3.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP
		add_child(sp3)
		_sfx_3d_pool.append(sp3)

	for i in range(2):
		var vp := AudioStreamPlayer.new()
		vp.name = "VoicePlayer_%d" % i
		vp.bus = &"Voice"
		vp.autoplay = false
		add_child(vp)
		_voice_players.append(vp)

	for i in range(2):
		var vp3 := AudioStreamPlayer3D.new()
		vp3.name = "Voice3D_%d" % i
		vp3.bus = &"Voice"
		vp3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		vp3.unit_size = 13.0
		vp3.max_distance = 48.0
		vp3.panning_strength = 1.55
		add_child(vp3)
		_voice_3d_pool.append(vp3)

	for key in SFX_PATHS:
		var p: String = str(SFX_PATHS[key])
		if ResourceLoader.exists(p):
			var stream: Resource = load(p)
			if stream is AudioStream:
				_sfx_cache[key] = stream

	for cid in ["bleu", "rouge", "vert", "jaune"]:
		var clips: Array = []
		for idx in range(3):
			var p := "res://assets/audio/gib_%s_%d.wav" % [cid, idx]
			if ResourceLoader.exists(p):
				var st: Resource = load(p)
				if st is AudioStream:
					clips.append(st)
		_gibberish_cache[cid] = clips

	apply_audio_settings()
	_start_bgm_deferred()

func _ensure_core_audio_buses() -> void:
	for bname in ["Music", "SFX", "Ambience", "Voice"]:
		var bidx := AudioServer.get_bus_index(bname)
		if bidx < 0:
			bidx = AudioServer.bus_count
			AudioServer.add_bus(bidx)
			AudioServer.set_bus_name(bidx, bname)
			AudioServer.set_bus_send(bidx, "Master")
			AudioServer.set_bus_volume_db(bidx, 0.0)
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		var has_limiter := false
		for ei in range(AudioServer.get_bus_effect_count(master_idx)):
			if AudioServer.get_bus_effect(master_idx, ei) is AudioEffectLimiter:
				has_limiter = true
				break
		if not has_limiter:
			var lim := AudioEffectLimiter.new()
			lim.ceiling_db = -1.0
			lim.threshold_db = -1.5
			lim.soft_clip_db = 1.5
			AudioServer.add_bus_effect(master_idx, lim)

func _setup_spatial_reverb_bus() -> void:
	var bus_idx := AudioServer.get_bus_index("ArenaSpaceFX")
	if bus_idx < 0:
		bus_idx = AudioServer.bus_count
		AudioServer.add_bus(bus_idx)
		AudioServer.set_bus_name(bus_idx, "ArenaSpaceFX")
	var sfx_send := "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	AudioServer.set_bus_send(bus_idx, sfx_send)
	_spatial_bus_name = "ArenaSpaceFX"
	var rev := AudioEffectReverb.new()
	rev.room_size = 0.42
	rev.damping = 0.52
	rev.spread = 0.90
	rev.wet = 0.16
	rev.dry = 0.92
	AudioServer.add_bus_effect(bus_idx, rev)
	_reverb_effect = rev

func duck_music(amount_db: float = -4.8, hold_sec: float = 0.26) -> void:
	var clamped_db := clampf(amount_db, -8.0, -1.5)
	_music_duck_target_db = minf(_music_duck_target_db, clamped_db)
	_music_duck_hold = maxf(_music_duck_hold, clampf(hold_sec, 0.08, 1.2))

func get_music_duck_db() -> float:
	return _music_duck_db

func _apply_arena_acoustics(arena_id: String) -> void:
	if _reverb_effect == null:
		return
	var ac: Dictionary = ARENA_ACOUSTICS.get(arena_id, {"room": 0.42, "damp": 0.54, "wet": 0.15})
	_reverb_effect.room_size = float(ac.get("room", 0.42))
	_reverb_effect.damping = float(ac.get("damp", 0.54))
	_reverb_effect.wet = float(ac.get("wet", 0.15))

func _load_looping_stream(path: String) -> AudioStream:
	if _bgm_streams.has(path):
		return _bgm_streams[path] as AudioStream
	if not ResourceLoader.exists(path):
		return null
	var st: Resource = load(path)
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	if st is AudioStream:
		_bgm_streams[path] = st
		return st as AudioStream
	return null

func _get_music_family(arena_id: String) -> String:
	var norm_id := ArenaCatalog.normalize_arena_id(arena_id)
	return str(ARENA_MUSIC_FAMILY.get(norm_id, "ciel_eternel"))

func _get_arena_bgm_path(arena_id: String, mood_idx: int) -> String:
	var fam := _get_music_family(arena_id)
	var m_name: String = MOOD_IDS[clampi(mood_idx, 0, MOOD_IDS.size() - 1)]
	var path := "res://assets/audio/music/bgm_%s_%s.ogg" % [fam, m_name]
	if ResourceLoader.exists(path):
		return path
	return MENU_BGM_PATH

func _get_active_bgm_player() -> AudioStreamPlayer:
	return _bgm_players[_active_bgm_idx] if not _bgm_players.is_empty() else null

func _get_active_amb_player() -> AudioStreamPlayer:
	return _amb_players[_active_amb_idx] if not _amb_players.is_empty() else null

func _get_master_mul() -> float:
	if GameState == null or not GameState.sound_enabled:
		return 0.0
	return clampf(GameState.master_volume, 0.0, 1.0)

func _get_target_bgm_db() -> float:
	var m := _get_master_mul()
	if m <= 0.005 or GameState.music_volume <= 0.01:
		return -80.0
	var boost := 1.0 + _dynamic_intensity * 0.12
	return linear_to_db(clampf(m * GameState.music_volume * 0.72 * boost, 0.0001, 1.0))

func _get_target_amb_db() -> float:
	var m := _get_master_mul()
	if m <= 0.005 or GameState.ambience_volume <= 0.01:
		return -80.0
	return linear_to_db(clampf(m * GameState.ambience_volume * 0.44, 0.0001, 1.0))

func _get_target_4d_amb_db() -> float:
	var m := _get_master_mul()
	if m <= 0.005 or GameState.ambience_volume <= 0.01:
		return -80.0
	return linear_to_db(clampf(m * GameState.ambience_volume * 0.34, 0.0001, 1.0))

func _get_target_night_amb_db() -> float:
	var m := _get_master_mul()
	if m <= 0.005 or GameState.ambience_volume <= 0.01 or _night_blend <= 0.02:
		return -80.0
	return linear_to_db(clampf(m * GameState.ambience_volume * 0.34 * _night_blend, 0.0001, 1.0))

func _start_bgm_deferred() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_try_play_bgm()

func set_game_paused(paused: bool) -> void:
	if _game_paused == paused:
		return
	_game_paused = paused
	if _crossfade_tween != null and _crossfade_tween.is_valid():
		if paused:
			_crossfade_tween.pause()
		else:
			_crossfade_tween.play()
	if _amb_tween != null and _amb_tween.is_valid():
		if paused:
			_amb_tween.pause()
		else:
			_amb_tween.play()
	for bp in _bgm_players:
		if bp != null and (bp.playing or bp.stream_paused):
			bp.stream_paused = paused
	for ap in _amb_players:
		if ap != null and (ap.playing or ap.stream_paused):
			ap.stream_paused = paused
	if _night_amb_player != null and (_night_amb_player.playing or _night_amb_player.stream_paused):
		_night_amb_player.stream_paused = paused
	if _amb_4d_orbit_player != null and (_amb_4d_orbit_player.playing or _amb_4d_orbit_player.stream_paused):
		_amb_4d_orbit_player.stream_paused = paused
	for sp3 in _sfx_3d_pool:
		if sp3 != null and (sp3.playing or sp3.stream_paused):
			sp3.stream_paused = paused
	for vp in _voice_players:
		if vp != null and (vp.playing or vp.stream_paused):
			vp.stream_paused = paused
	for vp3 in _voice_3d_pool:
		if vp3 != null and (vp3.playing or vp3.stream_paused):
			vp3.stream_paused = paused
	if not paused:
		apply_audio_settings()

func is_game_paused() -> bool:
	return _game_paused

func _process(delta: float) -> void:
	if _game_paused:
		return
	# 0. Smooth Dynamic Music Ducking (-4..-6 dB fast attack, ~380 ms musical release on Music bus!)
	if _music_duck_hold > 0.0:
		_music_duck_hold = maxf(0.0, _music_duck_hold - delta)
	else:
		_music_duck_target_db = 0.0
	if absf(_music_duck_db - _music_duck_target_db) > 0.01:
		var duck_rate := 22.0 if _music_duck_target_db < _music_duck_db else 4.2
		_music_duck_db = lerpf(_music_duck_db, _music_duck_target_db, 1.0 - exp(-duck_rate * delta))
		if absf(_music_duck_db) < 0.02 and _music_duck_target_db == 0.0:
			_music_duck_db = 0.0
		var m_bus := AudioServer.get_bus_index("Music")
		if m_bus >= 0:
			AudioServer.set_bus_volume_db(m_bus, _music_duck_db)

	# 1. Dynamic musical intensity & climax shift
	if absf(_dynamic_intensity - _target_intensity) > 0.002:
		_dynamic_intensity = lerpf(_dynamic_intensity, _target_intensity, clampf(delta * 2.2, 0.0, 1.0))
		var ap := _get_active_bgm_player()
		if ap != null and ap.playing:
			ap.pitch_scale = 1.0 + _dynamic_intensity * 0.045
			if _crossfade_tween == null or not _crossfade_tween.is_valid():
				ap.volume_db = _get_target_bgm_db()

	# 2. Automatic 3-track rotation inside matches
	if not _current_arena_id.is_empty() and _bgm_started and _get_master_mul() > 0.01 and GameState.music_volume > 0.01:
		if _target_intensity >= 0.72 and not _climax_shifted and _current_mood_idx != 2:
			_climax_shifted = true
			_track_rotate_timer = 0.0
			play_arena_bgm(_current_arena_id, 2)
		else:
			_track_rotate_timer += delta
			if _track_rotate_timer >= 52.0:
				_track_rotate_timer = 0.0
				play_arena_bgm(_current_arena_id, (_current_mood_idx + 1) % 3)

	# 3. 4D Sweeping Environmental Ambience Orbit + Reactive Day/Night Nocturnal Layer
	if not _current_amb_arena.is_empty():
		_amb_4d_angle += delta * 0.24
		if _amb_4d_orbit_player != null:
			_amb_4d_orbit_player.global_position = Vector3(cos(_amb_4d_angle) * 11.5, 3.2 + sin(_amb_4d_angle * 1.7) * 1.4, sin(_amb_4d_angle) * 9.5)
		if _night_amb_player != null and TimeOfDaySystem != null:
			var tw: Dictionary = TimeOfDaySystem.get_phase_weights()
			var target_n := clampf(float(tw.get("night", 0.0)) + float(tw.get("sunset", 0.0)) * 0.35, 0.0, 1.0)
			_night_blend = lerpf(_night_blend, target_n, clampf(delta * 1.4, 0.0, 1.0))
			if _get_master_mul() > 0.01 and GameState.ambience_volume > 0.01 and _night_blend > 0.03:
				if _night_amb_player.stream == null:
					_night_amb_player.stream = _load_looping_stream(NIGHT_AMB_PATH)
				if _night_amb_player.stream != null:
					_night_amb_player.volume_db = _get_target_night_amb_db()
					if not _night_amb_player.playing:
						_night_amb_player.play()
			elif _night_amb_player.playing:
				_night_amb_player.stop()

func _input(event: InputEvent) -> void:
	if _game_paused:
		return
	var ap := _get_active_bgm_player()
	if ap == null:
		return
	if not _bgm_started or (_get_master_mul() > 0.01 and GameState.music_volume > 0.01 and not ap.playing):
		if event is InputEventMouseButton or event is InputEventKey or event is InputEventScreenTouch:
			if event.is_pressed():
				_try_play_bgm()

func _try_play_bgm() -> void:
	var ap := _get_active_bgm_player()
	if ap == null:
		return
	if ap.stream == null:
		ap.stream = _load_looping_stream(MENU_BGM_PATH)
	if ap.stream == null or _get_master_mul() <= 0.01 or GameState.music_volume <= 0.01:
		return
	if not ap.playing:
		ap.volume_db = _get_target_bgm_db()
		ap.pitch_scale = 1.0 + _dynamic_intensity * 0.045
		ap.play()
		_bgm_started = true

func play_menu_bgm() -> void:
	_current_arena_id = ""
	_climax_shifted = false
	_track_rotate_timer = 0.0
	set_dynamic_intensity(0.0)
	stop_ambience()
	_switch_bgm_stream("menu", MENU_BGM_PATH)

func play_arena_bgm(arena_id: String, mood_idx: int = -1) -> void:
	var norm_id := ArenaCatalog.normalize_arena_id(arena_id)
	var entering_new := (_current_arena_id != norm_id)
	if entering_new:
		_climax_shifted = false
		_track_rotate_timer = 0.0
		set_dynamic_intensity(0.0)
		_apply_arena_acoustics(norm_id)
		play_arena_ambience(norm_id)
	_current_arena_id = norm_id
	if mood_idx < 0:
		var pool: Array[int] = [0, 1, 1, 2]
		_current_mood_idx = pool[randi() % pool.size()]
	else:
		_current_mood_idx = clampi(mood_idx, 0, 2)
	var path := _get_arena_bgm_path(norm_id, _current_mood_idx)
	var key := "%s_%s" % [_get_music_family(norm_id), MOOD_IDS[_current_mood_idx]]
	_switch_bgm_stream(key, path)
	track_changed.emit(get_current_track_label(), MOOD_IDS[_current_mood_idx])

func cycle_arena_music() -> String:
	if _current_arena_id.is_empty():
		return ""
	_track_rotate_timer = 0.0
	play_arena_bgm(_current_arena_id, (_current_mood_idx + 1) % 3)
	return get_current_track_label()

func get_current_track_label() -> String:
	if _current_arena_id.is_empty():
		return "MAWA RIVALS — Thème Principal"
	var fam := _get_music_family(_current_arena_id)
	var titles: Array = ARENA_TRACK_TITLES.get(fam, ["Ambiance Calme", "Rythme Joyeux", "Action Épique"])
	var idx := clampi(_current_mood_idx, 0, titles.size() - 1)
	return "%s (%s)" % [str(titles[idx]), str(MOOD_LABELS.get(MOOD_IDS[idx], "Musique"))]

func play_arena_ambience(arena_id: String) -> void:
	var norm_id := ArenaCatalog.normalize_arena_id(arena_id)
	_current_amb_arena = norm_id
	if _amb_players.size() < 2:
		return
	var amb_key: String = str(ARENA_AMBIENCE_FILE.get(norm_id, "ciel_eternel"))
	var amb_path := "res://assets/audio/ambience/amb_%s.ogg" % amb_key
	var st := _load_looping_stream(amb_path)
	if st == null:
		return
	var old_ap := _amb_players[_active_amb_idx]
	var next_idx := 1 - _active_amb_idx
	var new_ap := _amb_players[next_idx]
	_active_amb_idx = next_idx

	if _amb_tween != null and _amb_tween.is_valid():
		_amb_tween.kill()

	new_ap.stream = st
	if _amb_4d_orbit_player != null:
		_amb_4d_orbit_player.stream = st
		_amb_4d_orbit_player.pitch_scale = 0.96
	if _get_master_mul() <= 0.01 or GameState.ambience_volume <= 0.01:
		old_ap.stop()
		new_ap.volume_db = -80.0
		if _amb_4d_orbit_player != null:
			_amb_4d_orbit_player.stop()
		return

	new_ap.volume_db = -36.0
	new_ap.play()
	if _amb_4d_orbit_player != null:
		_amb_4d_orbit_player.volume_db = _get_target_4d_amb_db()
		_amb_4d_orbit_player.play(4.2)

	_amb_tween = create_tween()
	_amb_tween.set_parallel(true)
	_amb_tween.tween_property(new_ap, "volume_db", _get_target_amb_db(), 1.15).set_trans(Tween.TRANS_SINE)
	if old_ap.playing:
		_amb_tween.tween_property(old_ap, "volume_db", -46.0, 0.90)
		_amb_tween.chain().tween_callback(func():
			if old_ap != _get_active_amb_player():
				old_ap.stop()
		)

func stop_ambience() -> void:
	_current_amb_arena = ""
	if _amb_tween != null and _amb_tween.is_valid():
		_amb_tween.kill()
	for ap in _amb_players:
		if ap.playing:
			ap.stop()
	if _amb_4d_orbit_player != null and _amb_4d_orbit_player.playing:
		_amb_4d_orbit_player.stop()
	if _night_amb_player != null and _night_amb_player.playing:
		_night_amb_player.stop()

func set_dynamic_intensity(intensity: float) -> void:
	_target_intensity = clampf(intensity, 0.0, 1.0)

func get_dynamic_intensity() -> float:
	return _target_intensity

func _switch_bgm_stream(track_key: String, path: String) -> void:
	if _bgm_players.size() < 2:
		return
	var next_stream := _load_looping_stream(path)
	if next_stream == null:
		return
	if _current_bgm_key == track_key and _get_active_bgm_player().stream == next_stream:
		if _get_master_mul() > 0.01 and GameState.music_volume > 0.01 and not _get_active_bgm_player().playing:
			_try_play_bgm()
		return

	_current_bgm_key = track_key
	var old_player := _bgm_players[_active_bgm_idx]
	var next_idx := 1 - _active_bgm_idx
	var new_player := _bgm_players[next_idx]
	_active_bgm_idx = next_idx

	if _crossfade_tween != null and _crossfade_tween.is_valid():
		_crossfade_tween.kill()

	new_player.stream = next_stream
	new_player.pitch_scale = 1.0 + _dynamic_intensity * 0.045

	if _get_master_mul() <= 0.01 or GameState.music_volume <= 0.01:
		old_player.stop()
		new_player.volume_db = -80.0
		return

	new_player.volume_db = -36.0
	new_player.play()
	_bgm_started = true

	_crossfade_tween = create_tween()
	_crossfade_tween.set_parallel(true)
	_crossfade_tween.tween_property(new_player, "volume_db", _get_target_bgm_db(), 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if old_player.playing:
		_crossfade_tween.tween_property(old_player, "volume_db", -44.0, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_crossfade_tween.chain().tween_callback(func():
			if old_player != _get_active_bgm_player():
				old_player.stop()
		)

func apply_audio_settings() -> void:
	if _bgm_players.is_empty():
		return
	if _crossfade_tween != null and _crossfade_tween.is_valid():
		_crossfade_tween.kill()
	var ap := _get_active_bgm_player()
	var other := _bgm_players[1 - _active_bgm_idx] if _bgm_players.size() > 1 else null
	if other != null and other.playing:
		other.stop()
	var m := _get_master_mul()
	if m <= 0.01 or GameState.music_volume <= 0.01:
		ap.volume_db = -80.0
		if ap.playing or ap.stream_paused:
			ap.stop()
	else:
		ap.volume_db = _get_target_bgm_db()
		ap.pitch_scale = 1.0 + _dynamic_intensity * 0.045
		if not _game_paused and not ap.playing and _bgm_started:
			ap.play()

	var amb := _get_active_amb_player()
	if amb != null:
		if m <= 0.01 or GameState.ambience_volume <= 0.01 or _current_amb_arena.is_empty():
			amb.volume_db = -80.0
			if amb.playing or amb.stream_paused:
				amb.stop()
			if _amb_4d_orbit_player != null and (_amb_4d_orbit_player.playing or _amb_4d_orbit_player.stream_paused):
				_amb_4d_orbit_player.stop()
		else:
			amb.volume_db = _get_target_amb_db()
			if not _game_paused and not amb.playing and amb.stream != null:
				amb.play()
			if _amb_4d_orbit_player != null and _amb_4d_orbit_player.stream != null:
				_amb_4d_orbit_player.volume_db = _get_target_4d_amb_db()
				if not _game_paused and not _amb_4d_orbit_player.playing:
					_amb_4d_orbit_player.play()
	if _night_amb_player != null:
		if m <= 0.01 or GameState.ambience_volume <= 0.01 or _current_amb_arena.is_empty() or _night_blend <= 0.03:
			_night_amb_player.volume_db = -80.0
			if _night_amb_player.playing or _night_amb_player.stream_paused:
				_night_amb_player.stop()
		else:
			_night_amb_player.volume_db = _get_target_night_amb_db()

# ==============================================================================
# 2D UI SFX + TRUE 3D/4D SPATIAL ARENA SFX & VOICES
# ==============================================================================

func play_sfx(sfx_name: String, pitch_jitter: float = 0.07, volume_mult: float = 0.85) -> void:
	var eff_jitter := pitch_jitter if sfx_name == "victory" else maxf(pitch_jitter, 0.05)
	play_sfx_pitched(sfx_name, 1.0 + randf_range(-eff_jitter, eff_jitter), volume_mult)

func play_sfx_pitched(sfx_name: String, pitch_scale_val: float, volume_mult: float = 0.85) -> void:
	var m := _get_master_mul()
	if m <= 0.01 or GameState.sfx_volume <= 0.01:
		return
	var stream: AudioStream = _sfx_cache.get(sfx_name, null) as AudioStream
	if stream == null:
		return
	if DUCK_TRIGGER_SFX.has(sfx_name):
		duck_music(float(DUCK_TRIGGER_SFX[sfx_name]), 0.34 if sfx_name == "victory" else 0.24)
	var vol_jitter := 1.0 if sfx_name == "victory" else randf_range(0.90, 1.07)
	var gain := clampf(m * GameState.sfx_volume * volume_mult * 0.86 * vol_jitter, 0.0001, 1.0)
	for sp in _sfx_players:
		if not sp.playing:
			sp.stream = stream
			sp.volume_db = linear_to_db(gain)
			sp.pitch_scale = clampf(pitch_scale_val, 0.5, 2.2)
			sp.play()
			return
	var first := _sfx_players[0]
	first.stream = stream
	first.volume_db = linear_to_db(gain)
	first.pitch_scale = clampf(pitch_scale_val, 0.5, 2.2)
	first.play()

func play_sfx_3d(sfx_name: String, world_pos: Vector3, pitch_jitter: float = 0.07, volume_mult: float = 0.92) -> void:
	if _game_paused:
		return
	var m := _get_master_mul()
	if m <= 0.01 or GameState.sfx_volume <= 0.01 or _sfx_3d_pool.is_empty():
		return
	var stream: AudioStream = _sfx_cache.get(sfx_name, null) as AudioStream
	if stream == null:
		return
	if DUCK_TRIGGER_SFX.has(sfx_name):
		duck_music(float(DUCK_TRIGGER_SFX[sfx_name]), 0.26)
	var sp3: AudioStreamPlayer3D = null
	for cand in _sfx_3d_pool:
		if not cand.playing:
			sp3 = cand
			break
	if sp3 == null:
		sp3 = _sfx_3d_pool[_sfx_3d_rr % _sfx_3d_pool.size()]
		_sfx_3d_rr += 1
	var eff_jitter := maxf(pitch_jitter, 0.05)
	var vol_jitter := randf_range(0.90, 1.07)
	sp3.global_position = world_pos
	sp3.stream = stream
	sp3.volume_db = linear_to_db(clampf(m * GameState.sfx_volume * volume_mult * 1.12 * vol_jitter, 0.0001, 1.8))
	sp3.pitch_scale = clampf(1.0 + randf_range(-eff_jitter, eff_jitter), 0.5, 2.2)
	sp3.play()

func play_footstep(arena_id: String = "", world_pos: Vector3 = Vector3.INF) -> void:
	var norm_id := ArenaCatalog.normalize_arena_id(arena_id if not arena_id.is_empty() else _current_arena_id)
	var surf: String = str(ARENA_SURFACE_MAP.get(norm_id, "stone"))
	if world_pos != Vector3.INF:
		play_sfx_3d("step_" + surf, world_pos, 0.11, randf_range(0.76, 0.92))
		play_sfx_3d("tile_press", world_pos, 0.09, randf_range(0.48, 0.64))
	else:
		play_sfx("step_" + surf, 0.11, randf_range(0.66, 0.84))
		play_sfx("tile_press", 0.09, randf_range(0.42, 0.58))

func play_jump_whoosh(world_pos: Vector3 = Vector3.INF) -> void:
	if world_pos != Vector3.INF:
		play_sfx_3d("jump_whoosh", world_pos, 0.10, 0.72)
	else:
		play_sfx("jump_whoosh", 0.10, 0.62)

func play_wall_build(arena_id: String = "", world_pos: Vector3 = Vector3.INF) -> void:
	var norm_id := ArenaCatalog.normalize_arena_id(arena_id if not arena_id.is_empty() else _current_arena_id)
	var wmat: String = str(ARENA_WALL_MAT_MAP.get(norm_id, "stone"))
	var key := ("wall_" + wmat) if _sfx_cache.has("wall_" + wmat) else "wall"
	if world_pos != Vector3.INF:
		play_sfx_3d(key, world_pos, 0.08, 0.96)
	else:
		play_sfx(key, 0.08, 0.86)

func play_smoke_poof(world_pos: Vector3 = Vector3.INF) -> void:
	var k := "smoke_poof" if _sfx_cache.has("smoke_poof") else "ninja"
	if world_pos != Vector3.INF:
		play_sfx_3d(k, world_pos, 0.08, 0.94)
	else:
		play_sfx(k, 0.08, 0.86)

func play_spring_boing(world_pos: Vector3 = Vector3.INF) -> void:
	var k := "spring_boing" if _sfx_cache.has("spring_boing") else "move"
	if world_pos != Vector3.INF:
		play_sfx_3d(k, world_pos, 0.09, 0.94)
	else:
		play_sfx(k, 0.09, 0.84)

func play_team_order() -> void:
	play_sfx("team_order" if _sfx_cache.has("team_order") else "emote", 0.04, 0.78)

func play_crowd_cheer() -> void:
	if _sfx_cache.has("crowd_cheer"):
		play_sfx("crowd_cheer", 0.05, 0.58)

func play_crowd_gasp() -> void:
	if _sfx_cache.has("crowd_gasp"):
		play_sfx("crowd_gasp", 0.06, 0.52)

const CHAR_VOICE_PROFILE: Dictionary = {
	"bleu": {"bank": "bleu", "pitch": 1.00},
	"rouge": {"bank": "rouge", "pitch": 0.94},
	"vert": {"bank": "vert", "pitch": 1.04},
	"jaune": {"bank": "jaune", "pitch": 1.10},
	"noir": {"bank": "bleu", "pitch": 0.84},
	"blanc": {"bank": "bleu", "pitch": 1.06},
	"orange": {"bank": "rouge", "pitch": 1.08},
	"violet": {"bank": "vert", "pitch": 0.88},
	"cyan": {"bank": "bleu", "pitch": 1.14},
	"magenta": {"bank": "jaune", "pitch": 1.24},
	"vert_lime": {"bank": "rouge", "pitch": 1.12},
	"rose_saumon": {"bank": "jaune", "pitch": 1.20},
	"marron_chocolat": {"bank": "rouge", "pitch": 0.80},
	"gris_anthracite": {"bank": "rouge", "pitch": 0.82},
	"indigo": {"bank": "jaune", "pitch": 1.16},
	"turquoise": {"bank": "vert", "pitch": 1.12},
}

func play_gibberish(char_id: String, expr: String = "idle", world_pos: Vector3 = Vector3.INF) -> void:
	var m := _get_master_mul()
	if m <= 0.01 or not GameState.character_voices_enabled or GameState.voice_volume <= 0.01:
		return
	var prof: Dictionary = CHAR_VOICE_PROFILE.get(char_id, {"bank": "bleu", "pitch": 1.0})
	var bank: String = str(prof.get("bank", "bleu"))
	var base_pitch: float = float(prof.get("pitch", 1.0))
	var clips: Array = _gibberish_cache.get(bank, _gibberish_cache.get("bleu", []))
	if clips.is_empty():
		play_sfx("emote", 0.12, 0.45)
		return
	var clip_idx := 0
	var pitch := base_pitch + randf_range(-0.06, 0.06)
	if expr == "smug" or expr == "happy":
		clip_idx = mini(1, clips.size() - 1)
		pitch += 0.05
	elif expr in ["surprised", "angry", "dizzy", "pout", "cry"]:
		clip_idx = mini(2, clips.size() - 1)
		pitch += 0.08 if expr == "surprised" else -0.06
	else:
		clip_idx = randi() % clips.size()

	var voice_gain := clampf(m * GameState.voice_volume * 0.42, 0.0001, 1.0)
	if world_pos != Vector3.INF and not _voice_3d_pool.is_empty():
		if _game_paused:
			return
		var vp3: AudioStreamPlayer3D = _voice_3d_pool[_voice_rr % _voice_3d_pool.size()]
		_voice_rr += 1
		vp3.stream_paused = false
		vp3.global_position = world_pos
		vp3.stream = clips[clip_idx]
		vp3.volume_db = linear_to_db(clampf(voice_gain * 1.25, 0.0001, 1.2))
		vp3.pitch_scale = clampf(pitch, 0.72, 1.48)
		vp3.play()
		return

	if _voice_players.is_empty():
		return
	var vp: AudioStreamPlayer = _voice_players[_voice_rr % _voice_players.size()]
	_voice_rr += 1
	vp.stream_paused = false
	vp.stream = clips[clip_idx]
	vp.volume_db = linear_to_db(voice_gain)
	vp.pitch_scale = clampf(pitch, 0.72, 1.48)
	vp.play()
