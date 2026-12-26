extends Node

var _bgm_players: Array[AudioStreamPlayer] = []
var _active_bgm_idx: int = 0
var _current_bgm_key: String = "menu"
var _bgm_streams: Dictionary = {} # key -> AudioStream
var _bgm_started: bool = false
var _crossfade_tween: Tween
var _dynamic_intensity: float = 0.0 # 0.0 = normal, 1.0 = final-turns / climax excitement
var _target_intensity: float = 0.0

var _sfx_players: Array[AudioStreamPlayer] = []
var _voice_players: Array[AudioStreamPlayer] = []
var _voice_rr: int = 0
var _sfx_cache: Dictionary = {}
var _gibberish_cache: Dictionary = {} # char_id -> Array[AudioStream]

const MENU_BGM_PATH: String = "res://assets/audio/bgm_arena.ogg"

const ARENA_BGM_PATHS: Dictionary = {
	"menu": "res://assets/audio/bgm_arena.ogg",
	"ciel_eternel": "res://assets/audio/bgm_ciel_eternel.ogg",
	"mont_volcanique": "res://assets/audio/bgm_mont_volcanique.ogg",
	"neo_metropolis": "res://assets/audio/bgm_neo_metropolis.ogg",
	"royaume_glace": "res://assets/audio/bgm_royaume_glace.ogg",
	"jungle_royale": "res://assets/audio/bgm_jungle_royale.ogg",
	"arene_galactique": "res://assets/audio/bgm_arene_galactique.ogg",
	"la_concorde": "res://assets/audio/bgm_ciel_eternel.ogg",
	"sanctuaire_sakura": "res://assets/audio/bgm_jungle_royale.ogg",
	"machu_picchu": "res://assets/audio/bgm_jungle_royale.ogg",
	"pyramides_gizeh": "res://assets/audio/bgm_ciel_eternel.ogg",
	"grande_muraille": "res://assets/audio/bgm_ciel_eternel.ogg",
	"taj_mahal": "res://assets/audio/bgm_ciel_eternel.ogg",
	"paris_eiffel": "res://assets/audio/bgm_ciel_eternel.ogg",
	"colisee_rome": "res://assets/audio/bgm_ciel_eternel.ogg",
	"canyon_petra": "res://assets/audio/bgm_jungle_royale.ogg",
	"cite_steampunk": "res://assets/audio/bgm_neo_metropolis.ogg",
	"observatoire_celeste": "res://assets/audio/bgm_arene_galactique.ogg",
}

const SFX_PATHS: Dictionary = {
	"move": "res://assets/audio/sfx_move.wav",
	"wall": "res://assets/audio/sfx_wall.wav",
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

	var menu_stream := _get_or_load_bgm("menu")
	if menu_stream != null:
		_bgm_players[0].stream = menu_stream

	for i in range(10):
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
		if ResourceLoader.exists(SFX_PATHS[key]):
			var stream := load(SFX_PATHS[key])
			if stream:
				_sfx_cache[key] = stream

	for cid in ["bleu", "rouge", "vert", "jaune"]:
		var clips: Array = []
		for idx in range(3):
			var p := "res://assets/audio/gib_%s_%d.wav" % [cid, idx]
			if ResourceLoader.exists(p):
				var st := load(p)
				if st:
					clips.append(st)
		_gibberish_cache[cid] = clips

	apply_audio_settings()
	_start_bgm_deferred()

func _get_or_load_bgm(track_key: String) -> AudioStream:
	if _bgm_streams.has(track_key):
		return _bgm_streams[track_key]
	var path: String = str(ARENA_BGM_PATHS.get(track_key, MENU_BGM_PATH))
	if not ResourceLoader.exists(path):
		path = MENU_BGM_PATH
	if not ResourceLoader.exists(path):
		return null
	var st: AudioStream = load(path)
	if st is AudioStreamOggVorbis:
		st.loop = true
	if st != null:
		_bgm_streams[track_key] = st
	return st

func _get_active_bgm_player() -> AudioStreamPlayer:
	if _bgm_players.is_empty():
		return null
	return _bgm_players[_active_bgm_idx]

func _get_target_bgm_db() -> float:
	if not GameState.sound_enabled or GameState.music_volume <= 0.01:
		return -80.0
	var boost := 1.0 + _dynamic_intensity * 0.14
	return linear_to_db(clampf(GameState.music_volume * 0.46 * boost, 0.0001, 1.0))

func _start_bgm_deferred() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_try_play_bgm()

func _process(delta: float) -> void:
	# Smoothly interpolate dynamic musical intensity (tempo/pitch + energy lift near match climax)
	if absf(_dynamic_intensity - _target_intensity) > 0.002:
		_dynamic_intensity = lerpf(_dynamic_intensity, _target_intensity, clampf(delta * 2.2, 0.0, 1.0))
		var ap := _get_active_bgm_player()
		if ap != null and ap.playing:
			ap.pitch_scale = 1.0 + _dynamic_intensity * 0.085
			if _crossfade_tween == null or not _crossfade_tween.is_valid():
				ap.volume_db = _get_target_bgm_db()

func _input(event: InputEvent) -> void:
	var ap := _get_active_bgm_player()
	if ap == null:
		return
	if not _bgm_started or (GameState.sound_enabled and GameState.music_volume > 0.01 and not ap.playing):
		if event is InputEventMouseButton or event is InputEventKey or event is InputEventScreenTouch:
			if event.is_pressed():
				_try_play_bgm()

func _try_play_bgm() -> void:
	var ap := _get_active_bgm_player()
	if ap == null:
		return
	if ap.stream == null:
		ap.stream = _get_or_load_bgm(_current_bgm_key)
	if ap.stream == null:
		return
	if not GameState.sound_enabled or GameState.music_volume <= 0.01:
		return
	if not ap.playing:
		ap.volume_db = _get_target_bgm_db()
		ap.pitch_scale = 1.0 + _dynamic_intensity * 0.055
		ap.play()
		_bgm_started = true

func play_menu_bgm() -> void:
	set_dynamic_intensity(0.0)
	_switch_bgm_track("menu")

func play_arena_bgm(arena_id: String) -> void:
	set_dynamic_intensity(0.0)
	var norm_id := ArenaCatalog.normalize_arena_id(arena_id)
	if not ARENA_BGM_PATHS.has(norm_id):
		norm_id = "ciel_eternel"
	_switch_bgm_track(norm_id)

func set_dynamic_intensity(intensity: float) -> void:
	_target_intensity = clampf(intensity, 0.0, 1.0)

func get_dynamic_intensity() -> float:
	return _target_intensity

func _switch_bgm_track(track_key: String) -> void:
	if _bgm_players.size() < 2:
		return
	var next_stream := _get_or_load_bgm(track_key)
	if next_stream == null:
		return
	if _current_bgm_key == track_key and _get_active_bgm_player().stream == next_stream:
		if GameState.sound_enabled and GameState.music_volume > 0.01 and not _get_active_bgm_player().playing:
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
	new_player.pitch_scale = 1.0 + _dynamic_intensity * 0.055

	if not GameState.sound_enabled or GameState.music_volume <= 0.01:
		old_player.stop()
		new_player.volume_db = -80.0
		return

	var target_db := _get_target_bgm_db()
	new_player.volume_db = -36.0
	new_player.play()
	_bgm_started = true

	_crossfade_tween = create_tween()
	_crossfade_tween.set_parallel(true)
	_crossfade_tween.tween_property(new_player, "volume_db", target_db, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if old_player.playing:
		_crossfade_tween.tween_property(old_player, "volume_db", -42.0, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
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
	if not GameState.sound_enabled or GameState.music_volume <= 0.01:
		ap.volume_db = -80.0
		if ap.playing:
			ap.stop()
	else:
		ap.volume_db = _get_target_bgm_db()
		ap.pitch_scale = 1.0 + _dynamic_intensity * 0.055
		if not ap.playing and _bgm_started:
			ap.play()

func play_sfx(sfx_name: String, pitch_jitter: float = 0.06, volume_mult: float = 0.85) -> void:
	var p := 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	play_sfx_pitched(sfx_name, p, volume_mult)

func play_sfx_pitched(sfx_name: String, pitch_scale_val: float, volume_mult: float = 0.85) -> void:
	if not GameState.sound_enabled or GameState.sfx_volume <= 0.01:
		return
	var stream: AudioStream = _sfx_cache.get(sfx_name, null)
	if stream == null:
		return
	for sp in _sfx_players:
		if not sp.playing:
			sp.stream = stream
			sp.volume_db = linear_to_db(GameState.sfx_volume * volume_mult)
			sp.pitch_scale = clampf(pitch_scale_val, 0.5, 2.2)
			sp.play()
			return
	var first := _sfx_players[0]
	first.stream = stream
	first.volume_db = linear_to_db(GameState.sfx_volume * volume_mult)
	first.pitch_scale = clampf(pitch_scale_val, 0.5, 2.2)
	first.play()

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
	if not GameState.sound_enabled or not GameState.character_voices_enabled or GameState.sfx_volume <= 0.01:
		return
	var prof: Dictionary = CHAR_VOICE_PROFILE.get(char_id, {"bank": "bleu", "pitch": 1.0})
	var bank: String = str(prof.get("bank", "bleu"))
	var base_pitch: float = float(prof.get("pitch", 1.0))
	var clips: Array = _gibberish_cache.get(bank, _gibberish_cache.get("bleu", []))
	if clips.is_empty():
		play_sfx("emote", 0.12)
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
	vp.volume_db = linear_to_db(GameState.sfx_volume * 0.92)
	vp.pitch_scale = clampf(pitch, 0.72, 1.48)
	vp.play()
