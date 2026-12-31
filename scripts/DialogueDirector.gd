extends Node
class_name DialogueDirector

# ==============================================================================
# MAWA RIVALS — 100% CONTEXTUAL DIALOGUE & SILENT REACTION DIRECTOR
# - ZERO random timers or off-topic spontaneous banter
# - Characters ONLY speak in direct response to a real gameplay event
# - If nobody has a relevant reaction (or cooldown/focus blocks speech),
#   NO text bubble is shown
# - Expressive SILENT reactions (pout, cry, laugh, panic, angry_steam, taunt)
#   frequently trigger WITHOUT text so characters feel alive without chatter spam
# ==============================================================================

enum Priority {
	P1_CRITICAL = 1,
	P2_IMPORTANT = 2,
	P3_FUN = 3,
	P4_MINOR = 4,
}

enum DirectorMode {
	ANIMATION,
	CONCENTRATION,
	MAJOR_EVENT,
}

signal bubble_requested(entry: Dictionary)
signal bubble_ended()
signal silent_reaction_requested(player_id: int, expr: String, anim_action: String, anim_target_world: Vector3)

@export_group("Frequency")
@export var global_cooldown := 3.5
@export var character_cooldown := 8.5
@export var ideal_character_cooldown := 16.0

@export_group("Bubble")
@export var min_display_time := 1.5
@export var max_display_time := 2.9

@export_group("Conversation")
@export var max_simultaneous_bubbles := 1
@export var max_exchange_replies := 1
@export var exceptional_conversation_cooldown := 24.0

@export_group("Focus")
@export var focus_mode_enabled := true
@export var suppress_minor_dialogues := true

@export_group("Queue")
@export var queue_expiration_time := 2.4

var focus_mode := false
var major_event_active := false
var chatter_level: String = "equilibre" # "discret", "equilibre", "tres_bavard"
var voices_enabled: bool = true

var _dialogue_system: DialogueSystem = DialogueSystem.new()
var _mawa_engine: MawaDialogueEngine = MawaDialogueEngine.new()
var _match_time: float = 0.0
var _current_turn_id: int = 0
var _last_global_speak_time: float = -999.0
var _last_char_speak_time: Dictionary = {}
var _last_char_silent_time: Dictionary = {}
var _last_exceptional_conv_time: float = -999.0
var _last_team_coord_time: float = -999.0
var _recent_global_lines: Array[String] = []

var _active_bubble: Dictionary = {}
var _active_time_left: float = 0.0
var _active_duration: float = 2.0
var _active_elapsed: float = 0.0
var _pending_queue: Array[Dictionary] = []
var _between_lines_delay: float = 0.0

# Hilarious 2-3 line contextual rival comedy exchanges (with mockery, punchlines & betrayal!)
const EXCEPTIONAL_EXCHANGES: Dictionary = {
	"banana_slip": [
		[
			{"role": "victim", "text": "WHOAAA ! La banane !", "expr": "dizzy", "tag": "Glissade", "color": Color(1.0, 0.38, 0.22), "anim": ""},
			{"role": "actor", "text": "C'est montéééééé...!!!", "expr": "smug", "tag": "Moquerie", "color": Color(0.92, 0.42, 1.0), "anim": "laugh"},
			{"role": "observer", "text": "Tu avances ou tu recules ?", "expr": "happy", "tag": "Rire", "color": Color(1.0, 0.84, 0.18), "anim": "laugh"},
		],
	],
	"black_hole": [
		[
			{"role": "victim", "text": "Retour au départ ?!", "expr": "surprised", "tag": "Trou !", "color": Color(0.78, 0.28, 1.0), "anim": "panic"},
			{"role": "actor", "text": "Tu avances ou tu recules ?", "expr": "smug", "tag": "Moquerie", "color": Color(0.92, 0.42, 1.0), "anim": "laugh"},
			{"role": "observer", "text": "C'est montéééééé...!!!", "expr": "happy", "tag": "Rire", "color": Color(1.0, 0.84, 0.18), "anim": "laugh"},
		],
	],
	"wall_block": [
		[
			{"role": "victim", "text": "Laissez-moi gagner !", "expr": "angry", "tag": "Contestation", "color": Color(1.0, 0.46, 0.24), "anim": "angry_steam"},
			{"role": "actor", "text": "Jamais ! C'est montéééééé...!!!", "expr": "smug", "tag": "Moquerie", "color": Color(1.0, 0.72, 0.22), "anim": "taunt"},
		],
	],
	"near_victory": [
		[
			{"role": "actor", "text": "C'est montéééééé...!!!", "expr": "smug", "tag": "Frime", "color": Color(0.24, 0.88, 1.0), "anim": "taunt"},
			{"role": "observer", "text": "Arrêtez-le !!", "expr": "angry", "tag": "Panique", "color": Color(1.0, 0.44, 0.16), "anim": "panic"},
			{"role": "observer", "text": "Arrête-le toi-même !", "expr": "smug", "tag": "Moquerie", "color": Color(0.94, 0.42, 1.0), "anim": "laugh"},
		],
	],
	"teleport_used": [
		[
			{"role": "actor", "text": "C'est montéééééé...!!!", "expr": "smug", "tag": "Téléport", "color": Color(0.26, 0.96, 0.86), "anim": "taunt"},
			{"role": "observer", "text": "Arrêtez-le vite !", "expr": "surprised", "tag": "Alerte", "color": Color(1.0, 0.52, 0.18), "anim": "panic"},
			{"role": "observer", "text": "Arrête-le toi-même !", "expr": "smug", "tag": "Moquerie", "color": Color(0.92, 0.42, 1.0), "anim": "laugh"},
		],
	],
	"pistol_hit": [
		[
			{"role": "victim", "text": "-3 cases ?! Pas juste !", "expr": "dizzy", "tag": "Pistolet", "color": Color(1.0, 0.36, 0.22), "anim": "angry_steam"},
			{"role": "actor", "text": "Tu avances ou tu recules ?", "expr": "smug", "tag": "Moquerie", "color": Color(1.0, 0.68, 0.20), "anim": "laugh"},
		],
	],
	"snowball_hit": [
		[
			{"role": "victim", "text": "Brrr ! Laissez-moi gagner !", "expr": "surprised", "tag": "Gelé", "color": Color(0.42, 0.90, 1.0), "anim": "panic"},
			{"role": "actor", "text": "Glaçon express ! C'est montéééééé...!!!", "expr": "happy", "tag": "Moquerie", "color": Color(0.32, 0.92, 1.0), "anim": "laugh"},
		],
	],
	"alliance_betrayal": [
		[
			{"role": "actor", "text": "L'alliance est finie, salut !", "expr": "smug", "tag": "Trahison", "color": Color(0.96, 0.32, 0.84), "anim": "laugh"},
			{"role": "victim", "text": "TRAÎTRE ! On avait un deal !", "expr": "angry", "tag": "Rage", "color": Color(1.0, 0.26, 0.26), "anim": "angry_steam"},
		],
	],
}

# Canonical UI styling & priority metadata for all 45 situations in mawa_rivals_dialogues_2250.json
const SITUATION_UI_META: Dictionary = {
	"fumigene_activation": {"expr": "surprised", "tag": "Fumigène", "color": Color(0.74, 0.50, 1.0), "prio": Priority.P2_IMPORTANT, "anim": ""},
	"fumigene_invisible": {"expr": "surprised", "tag": "Fantôme", "color": Color(0.66, 0.48, 1.0), "prio": Priority.P3_FUN, "anim": ""},
	"fumigene_return": {"expr": "surprised", "tag": "Retour", "color": Color(0.78, 0.56, 1.0), "prio": Priority.P2_IMPORTANT, "anim": ""},
	"banana_place": {"expr": "smug", "tag": "Piège Banane", "color": Color(1.0, 0.86, 0.16), "prio": Priority.P3_FUN, "anim": "taunt"},
	"banana_trigger": {"expr": "happy", "tag": "Glissade", "color": Color(1.0, 0.78, 0.16), "prio": Priority.P1_CRITICAL, "anim": "laugh"},
	"turret_deploy": {"expr": "smug", "tag": "Mitrailleuse", "color": Color(0.18, 0.92, 0.86), "prio": Priority.P3_FUN, "anim": "taunt"},
	"turret_target": {"expr": "smug", "tag": "Cible", "color": Color(1.0, 0.42, 0.24), "prio": Priority.P1_CRITICAL, "anim": "taunt"},
	"turret_recoil": {"expr": "happy", "tag": "Tourelle", "color": Color(1.0, 0.50, 0.18), "prio": Priority.P1_CRITICAL, "anim": "laugh"},
	"hammer_use": {"expr": "angry", "tag": "Marteau", "color": Color(1.0, 0.52, 0.16), "prio": Priority.P2_IMPORTANT, "anim": ""},
	"hammer_break": {"expr": "surprised", "tag": "Démolition", "color": Color(1.0, 0.48, 0.16), "prio": Priority.P2_IMPORTANT, "anim": ""},
	"laser_deploy": {"expr": "smug", "tag": "Mur Laser", "color": Color(0.14, 0.94, 1.0), "prio": Priority.P3_FUN, "anim": "taunt"},
	"laser_block": {"expr": "smug", "tag": "Mur Laser", "color": Color(0.14, 0.94, 1.0), "prio": Priority.P2_IMPORTANT, "anim": "taunt"},
	"laser_expire": {"expr": "happy", "tag": "Laser Fin", "color": Color(0.32, 0.90, 1.0), "prio": Priority.P3_FUN, "anim": ""},
	"pistol_aim": {"expr": "smug", "tag": "Pistolet", "color": Color(1.0, 0.42, 0.20), "prio": Priority.P1_CRITICAL, "anim": "taunt"},
	"pistol_hit": {"expr": "smug", "tag": "Touché !", "color": Color(1.0, 0.36, 0.22), "prio": Priority.P1_CRITICAL, "anim": "laugh"},
	"pistol_recoil": {"expr": "happy", "tag": "Recul -3", "color": Color(1.0, 0.56, 0.20), "prio": Priority.P1_CRITICAL, "anim": "laugh"},
	"hole_place": {"expr": "smug", "tag": "Piège Trou", "color": Color(0.76, 0.30, 1.0), "prio": Priority.P3_FUN, "anim": "taunt"},
	"hole_fall": {"expr": "happy", "tag": "Trou !", "color": Color(0.78, 0.28, 1.0), "prio": Priority.P1_CRITICAL, "anim": "laugh"},
	"hole_start": {"expr": "smug", "tag": "Case Départ", "color": Color(0.92, 0.38, 1.0), "prio": Priority.P1_CRITICAL, "anim": "laugh"},
	"gift_spawn": {"expr": "surprised", "tag": "Cadeau", "color": Color(1.0, 0.86, 0.22), "prio": Priority.P3_FUN, "anim": ""},
	"gift_approach": {"expr": "surprised", "tag": "Cadeau", "color": Color(1.0, 0.84, 0.24), "prio": Priority.P3_FUN, "anim": ""},
	"gift_pickup": {"expr": "surprised", "tag": "Bonus", "color": Color(1.0, 0.84, 0.22), "prio": Priority.P2_IMPORTANT, "anim": ""},
	"gift_reveal": {"expr": "happy", "tag": "Cadeau !", "color": Color(1.0, 0.88, 0.26), "prio": Priority.P2_IMPORTANT, "anim": ""},
	"ice_throw": {"expr": "smug", "tag": "Glaçon", "color": Color(0.42, 0.90, 1.0), "prio": Priority.P1_CRITICAL, "anim": "taunt"},
	"ice_frozen": {"expr": "happy", "tag": "Gelé !", "color": Color(0.32, 0.92, 1.0), "prio": Priority.P1_CRITICAL, "anim": "laugh"},
	"ice_others_advance": {"expr": "smug", "tag": "En Avance", "color": Color(0.46, 0.94, 1.0), "prio": Priority.P2_IMPORTANT, "anim": "laugh"},
	"walls_blocked": {"expr": "smug", "tag": "Blocage", "color": Color(1.0, 0.72, 0.22), "prio": Priority.P2_IMPORTANT, "anim": "taunt"},
	"walls_detour": {"expr": "smug", "tag": "Détour", "color": Color(1.0, 0.64, 0.20), "prio": Priority.P2_IMPORTANT, "anim": "laugh"},
	"walls_pass": {"expr": "surprised", "tag": "Passage", "color": Color(0.34, 0.92, 0.72), "prio": Priority.P3_FUN, "anim": ""},
	"victory_win": {"expr": "happy", "tag": "VICTOIRE", "color": Color(1.0, 0.88, 0.22), "prio": Priority.P1_CRITICAL, "anim": "laugh"},
	"victory_encourage": {"expr": "happy", "tag": "Gradins", "color": Color(0.26, 0.94, 0.44), "prio": Priority.P3_FUN, "anim": ""},
	"victory_mock": {"expr": "smug", "tag": "Gradins", "color": Color(1.0, 0.62, 0.18), "prio": Priority.P3_FUN, "anim": "laugh"},
	"victory_spectacular": {"expr": "happy", "tag": "Spectacle", "color": Color(1.0, 0.84, 0.28), "prio": Priority.P3_FUN, "anim": ""},
	"victory_misdirect": {"expr": "smug", "tag": "Piège Verbal", "color": Color(0.92, 0.48, 1.0), "prio": Priority.P3_FUN, "anim": "taunt"},
	"victory_final_rank": {"expr": "smug", "tag": "Podium", "color": Color(1.0, 0.82, 0.26), "prio": Priority.P2_IMPORTANT, "anim": ""},
	"alliance_form": {"expr": "smug", "tag": "Pacte", "color": Color(0.94, 0.36, 0.96), "prio": Priority.P1_CRITICAL, "anim": "taunt"},
	"alliance_coordinate": {"expr": "happy", "tag": "Allié", "color": Color(0.24, 0.90, 1.0), "prio": Priority.P2_IMPORTANT, "anim": ""},
	"alliance_focus_target": {"expr": "angry", "tag": "Cible Pacte", "color": Color(1.0, 0.26, 0.42), "prio": Priority.P1_CRITICAL, "anim": "taunt"},
	"alliance_observed": {"expr": "surprised", "tag": "Complot !", "color": Color(1.0, 0.56, 0.20), "prio": Priority.P1_CRITICAL, "anim": "panic"},
	"alliance_success": {"expr": "smug", "tag": "Pacte Réussi", "color": Color(0.32, 0.96, 0.62), "prio": Priority.P2_IMPORTANT, "anim": "laugh"},
	"betrayal_action": {"expr": "smug", "tag": "Trahison", "color": Color(0.96, 0.28, 0.84), "prio": Priority.P1_CRITICAL, "anim": "laugh"},
	"betrayal_victim": {"expr": "angry", "tag": "Trahi !", "color": Color(1.0, 0.24, 0.24), "prio": Priority.P1_CRITICAL, "anim": "angry_steam"},
	"betrayal_observers": {"expr": "happy", "tag": "Drame", "color": Color(1.0, 0.78, 0.22), "prio": Priority.P2_IMPORTANT, "anim": "laugh"},
	"betrayal_justify": {"expr": "smug", "tag": "Excuse", "color": Color(1.0, 0.54, 0.18), "prio": Priority.P2_IMPORTANT, "anim": "taunt"},
	"betrayal_switch": {"expr": "smug", "tag": "Volte-Face", "color": Color(0.86, 0.36, 1.0), "prio": Priority.P2_IMPORTANT, "anim": ""},
}

func _ready() -> void:
	if _mawa_engine.get_parent() == null:
		_mawa_engine.name = "MawaDialogueEngine"
		add_child(_mawa_engine)
	_mawa_engine.ensure_loaded()
	apply_settings_from_gamestate()
	if GameState != null and GameState.has_signal("dialogue_settings_changed"):
		if not GameState.dialogue_settings_changed.is_connected(apply_settings_from_gamestate):
			GameState.dialogue_settings_changed.connect(apply_settings_from_gamestate)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if is_instance_valid(_mawa_engine) and _mawa_engine.get_parent() == null:
			_mawa_engine.free()

func get_mawa_engine() -> MawaDialogueEngine:
	_mawa_engine.ensure_loaded()
	return _mawa_engine

func pick_mawa_line(situation_id: String, speaker_pid: int, players: Array, context: Dictionary = {}) -> String:
	_mawa_engine.ensure_loaded()
	if not _mawa_engine.has_situation(situation_id):
		return ""
	var spk_key := "p%d" % speaker_pid
	if speaker_pid >= 0 and speaker_pid < players.size():
		spk_key = str(players[speaker_pid].get("char_id", spk_key))
	var chosen := _mawa_engine.pick_expression(situation_id, spk_key, context)
	return str(chosen.get("text", "")).strip_edges()

func _pick_observer_pid(players: Array, exclude_pids: Array[int] = [], prefer_unfinished: bool = true) -> int:
	var pool: Array[int] = []
	var fallback: Array[int] = []
	for pl in players:
		var pid: int = int(pl.get("id", -1))
		if pid < 0 or (pid in exclude_pids):
			continue
		fallback.append(pid)
		if prefer_unfinished and bool(pl.get("finished", false)):
			continue
		pool.append(pid)
	var use_pool := pool if not pool.is_empty() else fallback
	if use_pool.is_empty():
		return -1
	return use_pool[randi() % use_pool.size()]

func propose_situation(
	situation_id: String,
	speaker_pid: int,
	players: Array,
	opts: Dictionary = {}
) -> bool:
	if players.is_empty() or speaker_pid < 0 or speaker_pid >= players.size():
		return false
	var line := pick_mawa_line(situation_id, speaker_pid, players, opts.get("context", {}))
	if line.is_empty():
		return false
	var meta: Dictionary = SITUATION_UI_META.get(situation_id, {})
	var prio: int = int(opts.get("priority", meta.get("prio", Priority.P2_IMPORTANT)))
	var expr: String = str(opts.get("expr", meta.get("expr", "smug")))
	var tag: String = str(opts.get("tag", meta.get("tag", "Réaction")))
	var col: Color = opts.get("color", meta.get("color", Color(0.84, 0.78, 1.0)))
	var anim: String = str(opts.get("anim", meta.get("anim", "")))
	var target_w: Vector3 = opts.get("anim_target_world", Vector3.ZERO)
	var interrupt: bool = bool(opts.get("interrupt", prio == Priority.P1_CRITICAL))
	var force_speak: bool = bool(opts.get("force_speak", false))
	var entry := _make_director_entry(speaker_pid, line, expr, tag, col, prio, anim, target_w, false)
	if force_speak or prio == Priority.P1_CRITICAL or interrupt:
		major_event_active = (prio == Priority.P1_CRITICAL)
		_display_bubble_immediately(entry, prio == Priority.P1_CRITICAL or interrupt)
		return true
	if _is_speech_allowed(speaker_pid, prio):
		if _active_bubble.is_empty():
			_display_bubble_immediately(entry, false)
		else:
			_enqueue_entry(entry)
		return true
	if bool(opts.get("allow_silent_fallback", true)):
		_try_emit_silent_reaction(speaker_pid, expr, anim, target_w)
	return false

func propose_situation_exchange(
	beats: Array[Dictionary],
	players: Array,
	is_critical: bool = false,
	respect_cooldown: bool = false
) -> bool:
	if beats.is_empty() or players.is_empty():
		return false
	if respect_cooldown and not is_critical:
		if (_match_time - _last_global_speak_time) < _eff_global_cooldown():
			return false
	var entries: Array[Dictionary] = []
	for i in range(beats.size()):
		var b: Dictionary = beats[i]
		var sid := str(b.get("situation_id", ""))
		var pid := int(b.get("speaker_pid", -1))
		if sid.is_empty() or pid < 0 or pid >= players.size():
			continue
		var line := pick_mawa_line(sid, pid, players, b.get("context", {}))
		if line.is_empty():
			continue
		var meta: Dictionary = SITUATION_UI_META.get(sid, {})
		var prio: int = int(b.get("priority", meta.get("prio", Priority.P1_CRITICAL if is_critical else Priority.P2_IMPORTANT)))
		var entry := _make_director_entry(
			pid,
			line,
			str(b.get("expr", meta.get("expr", "smug"))),
			str(b.get("tag", meta.get("tag", "Réaction"))),
			b.get("color", meta.get("color", Color(0.84, 0.78, 1.0))),
			prio,
			str(b.get("anim", meta.get("anim", ""))),
			b.get("anim_target_world", Vector3.ZERO),
			i > 0
		)
		entry["expires_at"] = _match_time + queue_expiration_time + float(i) * max_display_time
		entries.append(entry)
	if entries.is_empty():
		return false
	_schedule_exchange(entries, is_critical)
	return true

func apply_settings_from_gamestate() -> void:
	if GameState == null:
		return
	chatter_level = str(GameState.app_settings.get("chatter_level", "equilibre"))
	if not (chatter_level in ["discret", "equilibre", "tres_bavard"]):
		chatter_level = "equilibre"
	voices_enabled = bool(GameState.app_settings.get("character_voices", true))
	if chatter_level == "discret":
		_prune_queue_by_max_priority(Priority.P2_IMPORTANT)

func reset_match() -> void:
	_dialogue_system.reset_match_memory()
	_mawa_engine.ensure_loaded()
	_mawa_engine.reset_match()
	_match_time = 0.0
	_current_turn_id = 0
	_last_global_speak_time = -999.0
	_last_char_speak_time.clear()
	_last_char_silent_time.clear()
	_last_exceptional_conv_time = -exceptional_conversation_cooldown + 30.0
	_last_team_coord_time = -999.0
	_recent_global_lines.clear()
	_active_bubble.clear()
	_active_time_left = 0.0
	_active_elapsed = 0.0
	_pending_queue.clear()
	_between_lines_delay = 0.0
	focus_mode = false
	major_event_active = false
	apply_settings_from_gamestate()

func get_active_mode() -> int:
	if major_event_active:
		return DirectorMode.MAJOR_EVENT
	if focus_mode_enabled and focus_mode:
		return DirectorMode.CONCENTRATION
	return DirectorMode.ANIMATION

func set_focus_mode(active: bool) -> void:
	if focus_mode == active:
		return
	focus_mode = active
	if focus_mode and focus_mode_enabled:
		_prune_queue_by_max_priority(Priority.P2_IMPORTANT)

func on_turn_changed(turn_id: int) -> void:
	_current_turn_id = turn_id
	var kept: Array[Dictionary] = []
	for item in _pending_queue:
		var prio: int = int(item.get("priority", Priority.P4_MINOR))
		var item_turn: int = int(item.get("turn_id", -1))
		var is_reply: bool = bool(item.get("is_exchange_reply", false))
		if prio == Priority.P1_CRITICAL or is_reply or item_turn >= _current_turn_id - 1:
			kept.append(item)
	_pending_queue = kept

func has_active_bubble() -> bool:
	return not _active_bubble.is_empty()

func get_active_bubble() -> Dictionary:
	return _active_bubble

func get_active_progress() -> float:
	if _active_bubble.is_empty():
		return 0.0
	return clampf(_active_time_left / maxf(0.1, _active_duration), 0.0, 1.0)

func get_pending_count() -> int:
	return _pending_queue.size()

func _get_cooldown_multiplier() -> float:
	match chatter_level:
		"discret":
			return 1.9
		"tres_bavard":
			return 0.68
		_:
			return 1.0

func _eff_global_cooldown() -> float:
	return global_cooldown * _get_cooldown_multiplier()

func _eff_char_cooldown() -> float:
	return character_cooldown * _get_cooldown_multiplier()

func _eff_ideal_char_cooldown() -> float:
	return ideal_character_cooldown * _get_cooldown_multiplier()

func _eff_exceptional_cooldown() -> float:
	match chatter_level:
		"discret":
			return 99999.0
		"tres_bavard":
			return maxf(45.0, exceptional_conversation_cooldown * 0.5)
		_:
			return exceptional_conversation_cooldown

func classify_event_priority(event_key: String) -> int:
	var nk := _dialogue_system.normalize_event_key(event_key)
	match nk:
		"victory", "banana_slip", "black_hole", "turret_hit", "dynamite", "near_victory", "snowball_hit", "pistol_hit", "teleport_used":
			return Priority.P1_CRITICAL
		"alliance_betrayal", "revenge_hit", "wall_block", "laser_wall_block", "wall_broken", "swap_used", "gift_opened", "turn_timeout", "player_emote", "arena_special_broke", "wall_eroded", "lead_overtake", "night_falling":
			return Priority.P2_IMPORTANT
		"wall_placed", "last_wall", "trap_placed", "turret_placed", "ninja_used", "jump_over", "wall_recycle", "stunned", "arena_special_boost", "arena_special_hazard":
			return Priority.P3_FUN
		_:
			return Priority.P4_MINOR

# Chance that a real event uses a text bubble vs. a PURE SILENT expressive reaction!
func _speech_probability_for_event(norm_key: String, prio: int) -> float:
	if norm_key == "victory":
		return 1.0
	var base := 0.0
	if prio == Priority.P1_CRITICAL:
		base = 0.72
	elif prio == Priority.P2_IMPORTANT:
		base = 0.52
	elif prio == Priority.P3_FUN:
		base = 0.34
	else:
		return 0.0

	match chatter_level:
		"discret":
			return base * 0.45 if prio <= Priority.P2_IMPORTANT else 0.0
		"tres_bavard":
			return minf(0.92, base * 1.35)
		_:
			return base

# ==============================================================================
# MAIN TICK LOOP (STRICTLY NO RANDOM / SPONTANEOUS TIMERS!)
# ==============================================================================

func tick(delta: float, _players: Array = [], _banter_context: Dictionary = {}, _allow_spontaneous: bool = false) -> void:
	_match_time += delta
	_expire_pending_queue()

	if _between_lines_delay > 0.0:
		_between_lines_delay = maxf(0.0, _between_lines_delay - delta)

	if not _active_bubble.is_empty():
		_active_time_left -= delta
		_active_elapsed += delta
		var has_critical_next := (
			not _pending_queue.is_empty()
			and int(_pending_queue[0].get("priority", Priority.P4_MINOR)) == Priority.P1_CRITICAL
			and _active_elapsed >= min_display_time * 0.85
		)
		if _active_time_left <= 0.0 or has_critical_next:
			_finish_active_bubble()
			if not _pending_queue.is_empty():
				var next_is_reply := bool(_pending_queue[0].get("is_exchange_reply", false))
				_between_lines_delay = 0.22 if next_is_reply else 0.12
		return

	if _between_lines_delay <= 0.0 and not _pending_queue.is_empty():
		_try_dispatch_next_from_queue()

# ==============================================================================
# PUBLIC EVENT ENTRY POINTS (100% CONTEXTUAL)
# ==============================================================================

func propose_event(
	event_key: String,
	actor_id: int,
	target_id: int,
	players: Array,
	context: Dictionary = {},
	anim_target_world: Vector3 = Vector3.ZERO
) -> void:
	if players.is_empty():
		return

	var norm_key := _dialogue_system.normalize_event_key(event_key)
	var prio := classify_event_priority(norm_key)

	# Ignore non-events / ordinary moves: if there is nothing real to say, stay silent!
	if prio == Priority.P4_MINOR:
		return

	# Decide whether this event should be expressed purely SILENTLY (animations/expressions, NO text bubble)
	var speech_prob := _speech_probability_for_event(norm_key, prio)
	if randf() > speech_prob:
		_emit_contextual_silent_reactions(norm_key, actor_id, target_id, players, anim_target_world)
		return

	# Priority route: draw directly from the 2,250-expression MawaDialogueEngine when this gameplay event
	# maps cleanly to canonical fr-GA situation IDs (zero repetition, crisp 1-line punchlines!)
	if _try_dispatch_mawa_event(norm_key, prio, actor_id, target_id, players, context, anim_target_world):
		return

	# Check if this real event qualifies for a rare contextual 2-3 line mini-exchange
	if _can_trigger_exceptional_exchange(norm_key, prio, players):
		var ex_entries := _build_exceptional_exchange(norm_key, actor_id, target_id, players, anim_target_world)
		if ex_entries.size() >= 2:
			_last_exceptional_conv_time = _match_time
			_schedule_exchange(ex_entries, prio == Priority.P1_CRITICAL)
			return

	# Build strictly contextual candidates for this exact event
	var raw_candidates: Array[Dictionary] = _dialogue_system.build_event_scene(norm_key, actor_id, target_id, players, context)
	if raw_candidates.is_empty():
		# Nobody has anything relevant to say -> stay silent!
		return

	for i in range(raw_candidates.size()):
		raw_candidates[i]["priority"] = prio
		raw_candidates[i]["role_weight"] = 1.6 - float(i) * 0.25
		if int(raw_candidates[i].get("player_id", -1)) == actor_id and anim_target_world != Vector3.ZERO:
			raw_candidates[i]["anim_target_world"] = anim_target_world

	_arbitrate_candidates(raw_candidates, prio, players, norm_key, actor_id, target_id, anim_target_world)

func _try_dispatch_mawa_event(
	norm_key: String,
	prio: int,
	actor_id: int,
	target_id: int,
	players: Array,
	context: Dictionary,
	anim_target_world: Vector3
) -> bool:
	_mawa_engine.ensure_loaded()
	if _mawa_engine.get_situation_count() == 0:
		return false
	var mode := get_active_mode()
	if (chatter_level == "discret" or mode == DirectorMode.CONCENTRATION) and prio >= Priority.P3_FUN:
		_emit_contextual_silent_reactions(norm_key, actor_id, target_id, players, anim_target_world)
		return true
	var since_global := _match_time - _last_global_speak_time
	if prio != Priority.P1_CRITICAL and since_global < _eff_global_cooldown():
		_emit_contextual_silent_reactions(norm_key, actor_id, target_id, players, anim_target_world)
		return true

	var obs_pid := _pick_observer_pid(players, [actor_id, target_id], true)
	var obs_or_actor := obs_pid if obs_pid >= 0 else actor_id
	var allow_reply := (chatter_level != "discret" and mode != DirectorMode.CONCENTRATION and max_exchange_replies >= 1)
	var beats: Array[Dictionary] = []

	match norm_key:
		"ninja_used":
			if obs_or_actor >= 0:
				beats.append({"situation_id": "fumigene_activation", "speaker_pid": obs_or_actor})
		"banana_slip":
			var spk := actor_id if (actor_id >= 0 and actor_id != target_id) else obs_or_actor
			if spk >= 0:
				beats.append({"situation_id": "banana_trigger", "speaker_pid": spk, "anim_target_world": anim_target_world})
		"turret_placed":
			if actor_id >= 0:
				beats.append({"situation_id": "turret_deploy", "speaker_pid": actor_id})
		"turret_hit":
			var spk := actor_id if (actor_id >= 0 and actor_id != target_id) else obs_or_actor
			if spk >= 0:
				if allow_reply and obs_pid >= 0 and obs_pid != spk and randf() < 0.45:
					beats.append({"situation_id": "turret_target", "speaker_pid": spk})
					beats.append({"situation_id": "turret_recoil", "speaker_pid": obs_pid})
				else:
					beats.append({"situation_id": "turret_recoil" if randf() < 0.65 else "turret_target", "speaker_pid": spk})
		"wall_broken":
			if actor_id >= 0:
				if allow_reply and obs_pid >= 0 and randf() < 0.48:
					beats.append({"situation_id": "hammer_use", "speaker_pid": actor_id})
					beats.append({"situation_id": "hammer_break", "speaker_pid": obs_pid})
				else:
					var is_hammer_use := randf() < 0.50
					beats.append({"situation_id": "hammer_use" if is_hammer_use else "hammer_break", "speaker_pid": actor_id if is_hammer_use else obs_or_actor})
		"laser_wall_block":
			var spk := actor_id if actor_id >= 0 else obs_or_actor
			if spk >= 0:
				beats.append({"situation_id": "laser_block", "speaker_pid": spk, "anim_target_world": anim_target_world})
		"pistol_hit":
			if actor_id >= 0:
				if allow_reply and obs_pid >= 0 and randf() < 0.55:
					beats.append({"situation_id": "pistol_aim" if randf() < 0.45 else "pistol_hit", "speaker_pid": actor_id})
					beats.append({"situation_id": "pistol_recoil", "speaker_pid": obs_pid})
				else:
					var sid_p := "pistol_recoil" if randf() < 0.45 else ("pistol_hit" if randf() < 0.65 else "pistol_aim")
					beats.append({"situation_id": sid_p, "speaker_pid": actor_id})
		"black_hole":
			var spk := actor_id if (actor_id >= 0 and actor_id != target_id) else obs_or_actor
			if spk >= 0:
				if allow_reply and obs_pid >= 0 and obs_pid != spk and randf() < 0.55:
					beats.append({"situation_id": "hole_fall", "speaker_pid": spk})
					beats.append({"situation_id": "hole_start", "speaker_pid": obs_pid})
				else:
					beats.append({"situation_id": "hole_start" if randf() < 0.55 else "hole_fall", "speaker_pid": spk})
		"gift_opened":
			if actor_id >= 0:
				if obs_pid >= 0 and randf() < 0.50:
					beats.append({"situation_id": "gift_pickup", "speaker_pid": obs_pid})
				else:
					beats.append({"situation_id": "gift_reveal", "speaker_pid": actor_id})
		"snowball_hit":
			if actor_id >= 0:
				if allow_reply and obs_pid >= 0 and randf() < 0.55:
					beats.append({"situation_id": "ice_throw", "speaker_pid": actor_id})
					beats.append({"situation_id": "ice_frozen", "speaker_pid": obs_pid})
				else:
					beats.append({"situation_id": "ice_frozen" if randf() < 0.55 else "ice_throw", "speaker_pid": actor_id})
		"wall_block":
			var detour := int(context.get("detour", 1))
			var spk := actor_id if actor_id >= 0 else obs_or_actor
			if spk >= 0:
				var sid_w := "walls_detour" if (detour >= 2 and randf() < 0.65) else "walls_blocked"
				beats.append({"situation_id": sid_w, "speaker_pid": spk, "anim_target_world": anim_target_world})
		"jump_over":
			if obs_or_actor >= 0:
				beats.append({"situation_id": "walls_pass", "speaker_pid": obs_or_actor})
		"alliance_betrayal":
			if actor_id >= 0:
				beats.append({"situation_id": "betrayal_action" if randf() < 0.65 else "betrayal_justify", "speaker_pid": actor_id})
			if allow_reply and target_id >= 0 and target_id != actor_id:
				beats.append({"situation_id": "betrayal_victim", "speaker_pid": target_id})
			elif allow_reply and obs_pid >= 0:
				beats.append({"situation_id": "betrayal_observers", "speaker_pid": obs_pid})
		"victory":
			if actor_id >= 0:
				beats.append({"situation_id": "victory_win", "speaker_pid": actor_id})
		_:
			return false

	if beats.is_empty():
		return false

	var ok := propose_situation_exchange(beats, players, prio == Priority.P1_CRITICAL, false)
	if ok:
		var spoken_pids: Array[int] = []
		for b in beats:
			spoken_pids.append(int(b.get("speaker_pid", -1)))
		_emit_contextual_silent_reactions(norm_key, actor_id, target_id, players, anim_target_world, spoken_pids)
	return ok

func propose_direct_line(
	player_id: int,
	text: String,
	expr: String,
	tag: String,
	tag_color: Color,
	priority: int,
	players: Array,
	interrupt: bool = false,
	anim_action: String = "",
	anim_target_world: Vector3 = Vector3.ZERO
) -> void:
	if player_id < 0 or player_id >= players.size() or text.strip_edges().is_empty():
		return
	var entry := _make_director_entry(
		player_id, text, expr, tag, tag_color, priority, anim_action, anim_target_world, false
	)
	if priority == Priority.P1_CRITICAL or interrupt:
		major_event_active = (priority == Priority.P1_CRITICAL)
		_display_bubble_immediately(entry, priority == Priority.P1_CRITICAL)
	elif _is_speech_allowed(player_id, priority):
		_enqueue_entry(entry)
	else:
		_try_emit_silent_reaction(player_id, expr, anim_action, anim_target_world)

func propose_team_exchange(
	sender_id: int,
	ally_id: int,
	sender_line: String,
	ally_reply: String,
	sender_expr: String,
	ally_expr: String,
	players: Array,
	tag_txt: String = "Équipe",
	force_immediate: bool = false
) -> bool:
	if sender_id < 0 or sender_id >= players.size() or sender_line.strip_edges().is_empty():
		return false
	if not force_immediate:
		var cd := 7.5 if chatter_level == "tres_bavard" else (16.0 if chatter_level == "discret" else 11.0)
		if (_match_time - _last_team_coord_time) < cd:
			return false
	_last_team_coord_time = _match_time
	var team_col := Color(0.24, 0.90, 1.0)
	var e1 := _make_director_entry(
		sender_id, sender_line, sender_expr, tag_txt, team_col,
		Priority.P2_IMPORTANT, "taunt" if sender_expr == "smug" else "", Vector3.ZERO, false
	)
	var entries: Array[Dictionary] = [e1]
	if ally_id >= 0 and ally_id < players.size() and ally_id != sender_id and not ally_reply.strip_edges().is_empty():
		var e2 := _make_director_entry(
			ally_id, ally_reply, ally_expr, "Allié", Color(0.38, 1.0, 0.62),
			Priority.P2_IMPORTANT, "laugh" if ally_expr == "happy" else "", Vector3.ZERO, true
		)
		e2["expires_at"] = _match_time + queue_expiration_time + max_display_time
		entries.append(e2)
	_schedule_exchange(entries, false)
	return true

func propose_player_emote(
	speaker_id: int,
	em_text: String,
	expr: String,
	players: Array
) -> void:
	if speaker_id < 0 or speaker_id >= players.size():
		return
	var emote_entry := _make_director_entry(
		speaker_id, em_text, expr, "Émote", Color(1.0, 0.84, 0.28),
		Priority.P2_IMPORTANT, "", Vector3.ZERO, false
	)
	_display_bubble_immediately(emote_entry, false)

	if chatter_level == "discret" or get_active_mode() == DirectorMode.CONCENTRATION:
		return
	if randf() > (0.55 if chatter_level == "tres_bavard" else 0.35):
		return

	var reply_raw := _dialogue_system.build_emote_reply(speaker_id, expr, players)
	if not reply_raw.is_empty():
		var rid: int = int(reply_raw.get("player_id", -1))
		if _is_speech_allowed(rid, Priority.P3_FUN):
			_enqueue_entry(_convert_raw_to_entry(reply_raw, Priority.P3_FUN, true))

# ==============================================================================
# ARBITRATION & SILENT EXPRESSIVE REACTIONS
# ==============================================================================

func _arbitrate_candidates(
	candidates: Array[Dictionary],
	priority: int,
	players: Array,
	norm_key: String,
	actor_id: int,
	target_id: int,
	anim_target_world: Vector3
) -> void:
	if candidates.is_empty():
		return

	var mode := get_active_mode()
	if (chatter_level == "discret" or mode == DirectorMode.CONCENTRATION) and priority >= Priority.P3_FUN:
		_emit_contextual_silent_reactions(norm_key, actor_id, target_id, players, anim_target_world)
		return

	var since_global := _match_time - _last_global_speak_time
	if priority != Priority.P1_CRITICAL and since_global < _eff_global_cooldown():
		_emit_contextual_silent_reactions(norm_key, actor_id, target_id, players, anim_target_world)
		return

	var chosen := _pick_best_candidate(candidates, priority, players, [])
	if chosen.is_empty():
		_emit_contextual_silent_reactions(norm_key, actor_id, target_id, players, anim_target_world)
		return

	var chosen_pid: int = int(chosen["player_id"])
	var main_entry := _convert_raw_to_entry(chosen, priority, false)

	if priority == Priority.P1_CRITICAL:
		major_event_active = true
		_display_bubble_immediately(main_entry, true)
	elif _active_bubble.is_empty():
		_display_bubble_immediately(main_entry, false)
	else:
		_enqueue_entry(main_entry)

	var replied_pid := -1
	var allow_reply := (
		max_exchange_replies >= 1
		and candidates.size() >= 2
		and mode != DirectorMode.CONCENTRATION
		and chatter_level != "discret"
	)
	if allow_reply:
		var reply_prob := 0.45 if priority == Priority.P1_CRITICAL else (0.25 if priority == Priority.P2_IMPORTANT else 0.12)
		if chatter_level == "tres_bavard":
			reply_prob += 0.20
		if randf() < reply_prob:
			var reply_cand := _pick_best_candidate(candidates, priority, players, [chosen_pid])
			if not reply_cand.is_empty():
				replied_pid = int(reply_cand["player_id"])
				_enqueue_entry(_convert_raw_to_entry(reply_cand, priority, true))

	# Other involved characters react SILENTLY (pout, cry, laugh, panic, angry_steam) without text!
	_emit_contextual_silent_reactions(norm_key, actor_id, target_id, players, anim_target_world, [chosen_pid, replied_pid])

func _emit_contextual_silent_reactions(
	norm_key: String,
	actor_id: int,
	target_id: int,
	players: Array,
	anim_target_world: Vector3,
	exclude_pids: Array[int] = []
) -> void:
	var emitted := 0
	# 1. Victim reacts silently first (cry, pout, angry_steam, panic)
	if target_id >= 0 and target_id < players.size() and not (target_id in exclude_pids):
		var t_cid := str(players[target_id].get("char_id", "bleu"))
		var sr := _dialogue_system.get_silent_reaction_for_event(norm_key, "victim", t_cid)
		if not str(sr.get("expr", "")).is_empty():
			if _try_emit_silent_reaction(target_id, str(sr["expr"]), str(sr["anim"]), Vector3.ZERO):
				emitted += 1
	# 2. Actor reacts silently (laugh, taunt, pout on timeout)
	if actor_id >= 0 and actor_id < players.size() and not (actor_id in exclude_pids):
		var a_cid := str(players[actor_id].get("char_id", "bleu"))
		var sr := _dialogue_system.get_silent_reaction_for_event(norm_key, "actor", a_cid)
		if not str(sr.get("expr", "")).is_empty():
			if _try_emit_silent_reaction(actor_id, str(sr["expr"]), str(sr["anim"]), anim_target_world):
				emitted += 1
	# 3. Up to 1 bystander reacts silently (laugh on banana/blackhole, panic on near_victory, pout on gift)
	if emitted < 2:
		for pl in players:
			var pid: int = int(pl.get("id", -1))
			if pid < 0 or pid == actor_id or pid == target_id or (pid in exclude_pids):
				continue
			var o_cid := str(pl.get("char_id", "bleu"))
			var sr := _dialogue_system.get_silent_reaction_for_event(norm_key, "observer", o_cid)
			if not str(sr.get("expr", "")).is_empty():
				if _try_emit_silent_reaction(pid, str(sr["expr"]), str(sr["anim"]), Vector3.ZERO):
					break

func _pick_best_candidate(
	candidates: Array[Dictionary],
	priority: int,
	players: Array,
	exclude_pids: Array[int]
) -> Dictionary:
	var best: Dictionary = {}
	var best_score := -99999.0
	var min_cd := _eff_char_cooldown()
	var ideal_cd := _eff_ideal_char_cooldown()

	for cand in candidates:
		var pid: int = int(cand.get("player_id", -1))
		if pid < 0 or pid >= players.size() or (pid in exclude_pids):
			continue
		var text := str(cand.get("text", "")).strip_edges()
		if text.is_empty():
			continue

		var elapsed_char := _match_time - float(_last_char_speak_time.get(pid, -999.0))
		if priority == Priority.P1_CRITICAL:
			if elapsed_char < 2.2:
				continue
		else:
			if elapsed_char < min_cd:
				continue

		var cid := str(players[pid].get("char_id", "bleu"))
		var cat := str(cand.get("category", DialogueSystem.CAT_REACTION))
		var score := float(cand.get("role_weight", 1.0)) + randf_range(0.0, 1.2)

		var pers: Dictionary = DialogueSystem.PERSONALITIES.get(cid, {})
		var favs: Array = pers.get("fav_categories", [])
		if cat in favs:
			score += 1.2

		if elapsed_char >= ideal_cd:
			score += 1.3
		else:
			var t := clampf((elapsed_char - min_cd) / maxf(0.5, ideal_cd - min_cd), 0.0, 1.0)
			score += t * 0.8

		if text in _recent_global_lines:
			score -= 18.0 # Strict global anti-repeat penalty so consecutive bubbles never echo!

		if score > best_score:
			best_score = score
			best = cand

	return best

func _is_speech_allowed(player_id: int, priority: int) -> bool:
	var mode := get_active_mode()
	if (chatter_level == "discret" or mode == DirectorMode.CONCENTRATION) and priority >= Priority.P3_FUN:
		return false
	if priority == Priority.P1_CRITICAL:
		return true
	if (_match_time - _last_global_speak_time) < _eff_global_cooldown():
		return false
	var elapsed_char := _match_time - float(_last_char_speak_time.get(player_id, -999.0))
	return elapsed_char >= _eff_char_cooldown()

func _can_trigger_exceptional_exchange(norm_key: String, priority: int, players: Array) -> bool:
	if players.size() < 2 or chatter_level == "discret" or max_exchange_replies <= 0:
		return false
	if get_active_mode() == DirectorMode.CONCENTRATION and priority != Priority.P1_CRITICAL:
		return false
	if not EXCEPTIONAL_EXCHANGES.has(norm_key):
		return false
	if (_match_time - _last_exceptional_conv_time) < _eff_exceptional_cooldown():
		return false
	return randf() < (0.72 if chatter_level == "tres_bavard" else 0.55)

func _build_exceptional_exchange(
	norm_key: String,
	actor_id: int,
	target_id: int,
	players: Array,
	anim_target_world: Vector3
) -> Array[Dictionary]:
	var scripts: Array = EXCEPTIONAL_EXCHANGES.get(norm_key, [])
	if scripts.is_empty():
		return []
	var chosen_script: Array = scripts[randi() % scripts.size()]
	var prio := classify_event_priority(norm_key)

	var has_actor := actor_id >= 0 and actor_id < players.size()
	var has_target := target_id >= 0 and target_id < players.size() and target_id != actor_id
	var used_observers: Array[int] = []
	var result: Array[Dictionary] = []

	for i in range(chosen_script.size()):
		var beat: Dictionary = chosen_script[i]
		var role := str(beat.get("role", "actor"))
		var pid := -1
		if role == "actor":
			pid = actor_id if has_actor else -1
		elif role == "victim":
			pid = target_id if has_target else -1
		elif role == "observer":
			var pool: Array[int] = []
			for pl in players:
				var cid_i: int = int(pl["id"])
				if cid_i != actor_id and cid_i != target_id and not (cid_i in used_observers):
					pool.append(cid_i)
			if not pool.is_empty():
				pid = pool[randi() % pool.size()]
				used_observers.append(pid)
		if pid < 0 or pid >= players.size():
			continue

		var entry := _make_director_entry(
			pid,
			str(beat.get("text", "")),
			str(beat.get("expr", "smug")),
			str(beat.get("tag", "Échange")),
			beat.get("color", Color(0.84, 0.78, 1.0)),
			prio,
			str(beat.get("anim", "")),
			anim_target_world if pid == actor_id else Vector3.ZERO,
			i > 0
		)
		entry["expires_at"] = _match_time + queue_expiration_time + float(i) * max_display_time
		result.append(entry)

	return result

func _schedule_exchange(entries: Array[Dictionary], is_critical: bool) -> void:
	if entries.is_empty():
		return
	major_event_active = is_critical
	_pending_queue.clear()
	_display_bubble_immediately(entries[0], is_critical)
	for i in range(1, entries.size()):
		_pending_queue.append(entries[i])

func _try_emit_silent_reaction(
	player_id: int,
	expr: String,
	anim_action: String,
	anim_target_world: Vector3
) -> bool:
	if player_id < 0:
		return false
	var last_s := float(_last_char_silent_time.get(player_id, -999.0))
	if (_match_time - last_s) < 3.0:
		return false
	_last_char_silent_time[player_id] = _match_time
	silent_reaction_requested.emit(player_id, expr, anim_action, anim_target_world)
	return true

func _make_director_entry(
	player_id: int,
	text: String,
	expr: String,
	tag: String,
	tag_color: Color,
	priority: int,
	anim_action: String,
	anim_target_world: Vector3,
	is_exchange_reply: bool
) -> Dictionary:
	var read_dur := clampf(
		min_display_time + float(text.length()) * 0.045,
		min_display_time,
		max_display_time
	)
	return {
		"player_id": player_id,
		"text": text,
		"expr": expr,
		"tag": tag,
		"tag_color": tag_color,
		"priority": priority,
		"duration": read_dur,
		"anim_action": anim_action,
		"anim_target_world": anim_target_world,
		"is_exchange_reply": is_exchange_reply,
		"created_at": _match_time,
		"expires_at": _match_time + queue_expiration_time,
		"turn_id": _current_turn_id,
		"play_voice": voices_enabled,
	}

func _convert_raw_to_entry(raw: Dictionary, priority: int, is_exchange_reply: bool) -> Dictionary:
	return _make_director_entry(
		int(raw.get("player_id", -1)),
		str(raw.get("text", "")),
		str(raw.get("expr", "happy")),
		str(raw.get("tag", "Réaction")),
		raw.get("tag_color", Color(0.84, 0.78, 1.0)),
		priority,
		str(raw.get("anim_action", "")),
		raw.get("anim_target_world", Vector3.ZERO),
		is_exchange_reply
	)

func _enqueue_entry(entry: Dictionary) -> void:
	var txt := str(entry.get("text", ""))
	if not _active_bubble.is_empty() and str(_active_bubble.get("text", "")) == txt:
		return
	for q in _pending_queue:
		if str(q.get("text", "")) == txt:
			return
	var max_q := maxi(1, max_exchange_replies + 1)
	if _pending_queue.size() >= max_q:
		return
	_pending_queue.append(entry)
	if _active_bubble.is_empty() and _between_lines_delay <= 0.0:
		_try_dispatch_next_from_queue()

func _try_dispatch_next_from_queue() -> void:
	_expire_pending_queue()
	while not _pending_queue.is_empty():
		var next_entry: Dictionary = _pending_queue.pop_front()
		var prio: int = int(next_entry.get("priority", Priority.P4_MINOR))
		var is_reply: bool = bool(next_entry.get("is_exchange_reply", false))
		if get_active_mode() == DirectorMode.CONCENTRATION and prio >= Priority.P3_FUN and not is_reply:
			continue
		if chatter_level == "discret" and prio >= Priority.P3_FUN:
			continue
		next_entry["play_voice"] = voices_enabled
		_display_bubble_immediately(next_entry, false)
		return

func _display_bubble_immediately(entry: Dictionary, clear_queue: bool) -> void:
	if clear_queue:
		_pending_queue.clear()

	var pid: int = int(entry.get("player_id", -1))
	var txt: String = str(entry.get("text", ""))
	var prio: int = int(entry.get("priority", Priority.P3_FUN))
	var base_dur := clampf(float(entry.get("duration", min_display_time)), min_display_time, max_display_time)
	_active_duration = clampf(base_dur * 0.90, min_display_time, max_display_time) if not _pending_queue.is_empty() else base_dur
	_active_time_left = _active_duration
	_active_elapsed = 0.0
	entry["play_voice"] = voices_enabled
	_active_bubble = entry

	_last_global_speak_time = _match_time
	_last_char_speak_time[pid] = _match_time
	_dialogue_system.record_speaker(pid)
	_record_line_history(txt)

	if prio == Priority.P1_CRITICAL:
		major_event_active = true

	bubble_requested.emit(entry)

func _finish_active_bubble() -> void:
	_active_bubble.clear()
	_active_time_left = 0.0
	_active_elapsed = 0.0
	if _pending_queue.is_empty():
		major_event_active = false
		bubble_ended.emit()
	else:
		if int(_pending_queue[0].get("priority", Priority.P4_MINOR)) != Priority.P1_CRITICAL:
			major_event_active = false

func _expire_pending_queue() -> void:
	if _pending_queue.is_empty():
		return
	var valid: Array[Dictionary] = []
	for item in _pending_queue:
		if _match_time <= float(item.get("expires_at", 0.0)):
			valid.append(item)
	_pending_queue = valid

func _prune_queue_by_max_priority(max_allowed_priority: int) -> void:
	if _pending_queue.is_empty():
		return
	var kept: Array[Dictionary] = []
	for item in _pending_queue:
		if int(item.get("priority", Priority.P4_MINOR)) <= max_allowed_priority:
			kept.append(item)
	_pending_queue = kept

func _record_line_history(text: String) -> void:
	if text.is_empty():
		return
	_recent_global_lines.append(text)
	if _recent_global_lines.size() > 18:
		_recent_global_lines.pop_front()
