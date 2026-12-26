extends Node

# ==============================================================================
# MAWA RIVALS — AAA MULTI-TRACK MUSIC, WORLD AMBIENCE & FOLEY AUDIO ENGINE (V27)
# - 48 bespoke arena music tracks (3 distinct moods per arena across 16 arenas:
#   Calme & Émotion, Fun & Joie, Action & Épique) with smooth crossfading,
#   natural rotation, dynamic climax escalation, and player track cycling!
# - 16 tailored biome ambience beds + reactive nocturnal atmosphere layer
#   synced live to TimeOfDaySystem!
# - Surface-aware footsteps, material-aware wall slams, jump whoosh, tile click,
#   smoke bomb hiss, spring boing, team tactical pings & crowd reactions!
# - Studio-balanced 5-channel mix: Master / Music / SFX / Ambience / Voices
#   (character voices cleanly attenuated by default so they NEVER drown music!)
# ==============================================================================

signal track_changed(track_title: String, mood_id: String)

var _bgm_players: Array[AudioStreamPlayer] = []
var _active_bgm_idx: int = 0
var _current_bgm_key: String = "menu"
var _current_arena_id: String = ""
var _current_mood_idx: int = 1
var _bgm_streams: Dictionary = {} # path -> AudioStream
var _bgm_started: bool = false
var _crossfade_tween: Tween
var _dynamic_intensity: float = 0.0
var _target_intensity: float = 0.0
var _track_rotate_timer: float = 0.0
var _climax_shifted: bool = false

# World atmosphere / biome ambience + Day/Night reactive nocturnal bed
var _amb_players: Array[AudioStreamPlayer] = []
var _active_amb_idx: int = 0
var _night_amb_player: AudioStreamPlayer
var _current_amb_arena: String = ""
var _amb_streams: Dictionary = {} # path -> AudioStream
var _amb_tween: Tween
var _night_blend: float = 0.0

var _sfx_players: Array[AudioStreamPlayer] = []
var _voice_players: Array[AudioStreamPlayer] = []
var _voice_rr: int = 0
var _sfx_cache: Dictionary = {}
var _gibberish_cache: Dictionary = {} # char_id -> Array[AudioStream]

const MENU_BGM_PATH: String = "res://assets/audio/bgm_arena.ogg"
const NIGHT_AMB_PATH: String = "res://assets/audio/ambience/amb_night_world.ogg"
const MOOD_IDS: Array[String] = ["calm", "fun", "action"]
const MOOD_LABELS: Dictionary = {
	"calm": "Calme & Émotion",
	"fun": "Fun & Joie",
	"action": "Action & Épique",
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
	"ciel_eternel": "stone",
	"mont_volcanique": "stone",
	"neo_metropolis": "metal",
	"royaume_glace": "ice",
	"jungle_royale": "wood",
	"arene_galactique": "metal",
	"sanctuaire_sakura": "wood",
	"machu_picchu": "stone",
	"pyramides_gizeh": "sand",
	"grande_muraille": "stone",
	"taj_mahal": "stone",
	"paris_eiffel": "stone",
	"colisee_rome": "sand",
	"canyon_petra": "sand",
	"cite_steampunk": "metal",
	"observatoire_celeste": "ice",
}

const ARENA_WALL_MAT_MAP: Dictionary = {
	"ciel_eternel": "stone",
	"mont_volcanique": "stone",
	"neo_metropolis": "metal",
	"royaume_glace": "crystal",
	"jungle_royale": "stone",
	"arene_galactique": "crystal",
	"sanctuaire_sakura": "stone",
	"machu_picchu": "stone",
	"pyramides_gizeh": "stone",
	"grande_muraille": "stone",
	"taj_mahal": "crystal",
	"paris_eiffel": "metal",
	"colisee_rome": "stone",
	"canyon_petra": "stone",
	"cite_steampunk": "metal",
	"observatoire_celeste": "crystal",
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
	for i in range(2):
		var bp := AudioStreamPlayer.new()
		bp.name = "BGMPlayer_%d" % i
		bp.autoplay = false
		bp.volume_db = -80.0
		add_child(bp)
		_bgm_players.append(bp)

	for i in range(2):
		var ap := AudioStreamPlayer.new()
		ap.name = "AmbPlayer_%d" % i
		ap.autoplay = false
		ap.volume_db = -80.0
		add_child(ap)
		_amb_players.append(ap)

	_night_amb_player = AudioStreamPlayer.new()
	_night_amb_player.name = "NightAmbPlayer"
	_night_amb_player.autoplay = false
	_night_amb_player.volume_db = -80.0
	add_child(_night_amb_player)

	var menu_stream := _load_looping_stream(MENU_BGM_PATH)
	if menu_stream != null:
		_bgm_players[0].stream = menu_stream

	for i in range(14):
		var sp := AudioStreamPlayer.new()
		sp.name = "SFXPlayer_%d" % i
		sp.autoplay = false
		add_child(sp)
		_sfx_players.append(sp)

	for i in range(2):
		var vp := AudioStreamPlayer.new()
		vp.name = "VoicePlayer_%d" % i
		vp.autoplay = false
		add_child(vp)
		_voice_players.append(vp)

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

func _get_arena_bgm_path(arena_id: String, mood_idx: int) -> String:
	var norm_id := ArenaCatalog.normalize_arena_id(arena_id)
	var m_name: String = MOOD_IDS[clampi(mood_idx, 0, MOOD_IDS.size() - 1)]
	var path := "res://assets/audio/music/bgm_%s_%s.ogg" % [norm_id, m_name]
	if ResourceLoader.exists(path):
		return path
	var legacy := "res://assets/audio/bgm_%s.ogg" % norm_id
	if ResourceLoader.exists(legacy):
		return legacy
	return MENU_BGM_PATH

func _get_active_bgm_player() -> AudioStreamPlayer:
	if _bgm_players.is_empty():
		return null
	return _bgm_players[_active_bgm_idx]

func _get_active_amb_player() -> AudioStreamPlayer:
	if _amb_players.is_empty():
		return null
	return _amb_players[_active_amb_idx]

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

func _process(delta: float) -> void:
	# 1. Dynamic musical intensity & climax shift to the arena's Action track!
	if absf(_dynamic_intensity - _target_intensity) > 0.002:
		_dynamic_intensity = lerpf(_dynamic_intensity, _target_intensity, clampf(delta * 2.2, 0.0, 1.0))
		var ap := _get_active_bgm_player()
		if ap != null and ap.playing:
			ap.pitch_scale = 1.0 + _dynamic_intensity * 0.045
			if _crossfade_tween == null or not _crossfade_tween.is_valid():
				ap.volume_db = _get_target_bgm_db()

	# 2. Automatic multi-track variety inside matches (smoothly rotates among the 3 arena tracks!)
	if not _current_arena_id.is_empty() and _bgm_started and _get_master_mul() > 0.01 and GameState.music_volume > 0.01:
		if _target_intensity >= 0.72 and not _climax_shifted and _current_mood_idx != 2:
			_climax_shifted = true
			_track_rotate_timer = 0.0
			play_arena_bgm(_current_arena_id, 2)
		else:
			_track_rotate_timer += delta
			if _track_rotate_timer >= 52.0:
				_track_rotate_timer = 0.0
				var next_m := (_current_mood_idx + 1) % 3
				play_arena_bgm(_current_arena_id, next_m)

	# 3. Reactive Day/Night atmospheric soundscape modulation!
	if not _current_amb_arena.is_empty() and _night_amb_player != null and TimeOfDaySystem != null:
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
		else:
			if _night_amb_player.playing:
				_night_amb_player.stop()

func _input(event: InputEvent) -> void:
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
	if ap.stream == null:
		return
	if _get_master_mul() <= 0.01 or GameState.music_volume <= 0.01:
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
		play_arena_ambience(norm_id)
	_current_arena_id = norm_id
	if mood_idx < 0:
		# Fresh varied starting mood across matches (Fun or Calm, with occasional Action!)
		var pool: Array[int] = [0, 1, 1, 2]
		_current_mood_idx = pool[randi() % pool.size()]
	else:
		_current_mood_idx = clampi(mood_idx, 0, 2)
	var path := _get_arena_bgm_path(norm_id, _current_mood_idx)
	var key := "%s_%s" % [norm_id, MOOD_IDS[_current_mood_idx]]
	_switch_bgm_stream(key, path)
	track_changed.emit(get_current_track_label(), MOOD_IDS[_current_mood_idx])

func cycle_arena_music() -> String:
	if _current_arena_id.is_empty():
		return ""
	_track_rotate_timer = 0.0
	var next_m := (_current_mood_idx + 1) % 3
	play_arena_bgm(_current_arena_id, next_m)
	return get_current_track_label()

func get_current_track_label() -> String:
	if _current_arena_id.is_empty():
		return "MAWA RIVALS — Thème Principal"
	var titles: Array = ARENA_TRACK_TITLES.get(_current_arena_id, ["Ambiance Calme", "Rythme Joyeux", "Action Épique"])
	var idx := clampi(_current_mood_idx, 0, titles.size() - 1)
	var m_id: String = MOOD_IDS[idx]
	return "%s (%s)" % [str(titles[idx]), str(MOOD_LABELS.get(m_id, "Musique"))]

func play_arena_ambience(arena_id: String) -> void:
	var norm_id := ArenaCatalog.normalize_arena_id(arena_id)
	_current_amb_arena = norm_id
	if _amb_players.size() < 2:
		return
	var amb_path := "res://assets/audio/ambience/amb_%s.ogg" % norm_id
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
	if _get_master_mul() <= 0.01 or GameState.ambience_volume <= 0.01:
		old_ap.stop()
		new_ap.volume_db = -80.0
		return

	var target_db := _get_target_amb_db()
	new_ap.volume_db = -36.0
	new_ap.play()
	_amb_tween = create_tween()
	_amb_tween.set_parallel(true)
	_amb_tween.tween_property(new_ap, "volume_db", target_db, 1.15).set_trans(Tween.TRANS_SINE)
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

	var target_db := _get_target_bgm_db()
	new_player.volume_db = -36.0
	new_player.play()
	_bgm_started = true

	_crossfade_tween = create_tween()
	_crossfade_tween.set_parallel(true)
	_crossfade_tween.tween_property(new_player, "volume_db", target_db, 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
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
		if ap.playing:
			ap.stop()
	else:
		ap.volume_db = _get_target_bgm_db()
		ap.pitch_scale = 1.0 + _dynamic_intensity * 0.045
		if not ap.playing and _bgm_started:
			ap.play()

	# Sync world ambience channel immediately
	var amb := _get_active_amb_player()
	if amb != null:
		if m <= 0.01 or GameState.ambience_volume <= 0.01 or _current_amb_arena.is_empty():
			amb.volume_db = -80.0
			if amb.playing:
				amb.stop()
		else:
			amb.volume_db = _get_target_amb_db()
			if not amb.playing and amb.stream != null:
				amb.play()
	if _night_amb_player != null:
		if m <= 0.01 or GameState.ambience_volume <= 0.01 or _current_amb_arena.is_empty() or _night_blend <= 0.03:
			_night_amb_player.volume_db = -80.0
			if _night_amb_player.playing:
				_night_amb_player.stop()
		else:
			_night_amb_player.volume_db = _get_target_night_amb_db()

# ==============================================================================
# AAA LAYERED FOLEY & SFX HELPERS
# ==============================================================================

func play_sfx(sfx_name: String, pitch_jitter: float = 0.06, volume_mult: float = 0.85) -> void:
	var p := 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	play_sfx_pitched(sfx_name, p, volume_mult)

func play_sfx_pitched(sfx_name: String, pitch_scale_val: float, volume_mult: float = 0.85) -> void:
	var m := _get_master_mul()
	if m <= 0.01 or GameState.sfx_volume <= 0.01:
		return
	var stream: AudioStream = _sfx_cache.get(sfx_name, null) as AudioStream
	if stream == null:
		return
	var gain := clampf(m * GameState.sfx_volume * volume_mult * 0.86, 0.0001, 1.0)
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

func play_footstep(arena_id: String = "") -> void:
	var norm_id := ArenaCatalog.normalize_arena_id(arena_id if not arena_id.is_empty() else _current_arena_id)
	var surf: String = str(ARENA_SURFACE_MAP.get(norm_id, "stone"))
	play_sfx("step_" + surf, 0.11, randf_range(0.66, 0.84))
	play_sfx("tile_press", 0.09, randf_range(0.42, 0.58))

func play_jump_whoosh() -> void:
	play_sfx("jump_whoosh", 0.10, 0.62)

func play_wall_build(arena_id: String = "") -> void:
	var norm_id := ArenaCatalog.normalize_arena_id(arena_id if not arena_id.is_empty() else _current_arena_id)
	var wmat: String = str(ARENA_WALL_MAT_MAP.get(norm_id, "stone"))
	if _sfx_cache.has("wall_" + wmat):
		play_sfx("wall_" + wmat, 0.08, 0.86)
	else:
		play_sfx("wall", 0.08, 0.85)

func play_smoke_poof() -> void:
	if _sfx_cache.has("smoke_poof"):
		play_sfx("smoke_poof", 0.08, 0.86)
	else:
		play_sfx("ninja", 0.08, 0.85)

func play_spring_boing() -> void:
	if _sfx_cache.has("spring_boing"):
		play_sfx("spring_boing", 0.09, 0.84)
	else:
		play_sfx("move", 0.12, 0.90)

func play_team_order() -> void:
	if _sfx_cache.has("team_order"):
		play_sfx("team_order", 0.04, 0.78)
	else:
		play_sfx("emote", 0.05, 0.72)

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

func play_gibberish(char_id: String, expr: String = "idle") -> void:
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
	if _voice_players.is_empty():
		return
	var vp: AudioStreamPlayer = null
	for candidate in _voice_players:
		if not candidate.playing:
			vp = candidate
			break
	if vp == null:
		vp = _voice_players[_voice_rr % _voice_players.size()]
		_voice_rr += 1
	vp.stream = clips[clip_idx]
	# Balanced studio headroom (0.42 multiplier * voice_volume) so voices NEVER overpower music or SFX!
	var voice_gain := clampf(m * GameState.voice_volume * 0.42, 0.0001, 1.0)
	vp.volume_db = linear_to_db(voice_gain)
	vp.pitch_scale = clampf(pitch, 0.72, 1.48)
	vp.play()
