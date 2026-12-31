extends Node
class_name MawaDialogueEngine

## Dialogue selector + lightweight scheduler for Godot 4.x.
## Backed by res://data/dialogues/mawa_rivals_dialogues_2250.json (45 situations x 50 fr-GA lines = 2,250 lines).
## Connect dialogue_ready(speaker_id, dialogue) OR call pick_expression(situation_id, speaker_id) synchronously.

signal dialogue_ready(speaker_id: String, dialogue: Dictionary)

@export_file("*.json") var database_path: String = "res://data/dialogues/mawa_rivals_dialogues_2250.json"
@export_range(0.0, 10.0, 0.1) var global_min_gap: float = 1.25
@export_range(0.0, 30.0, 0.1) var speaker_cooldown: float = 4.0
@export_range(1, 100, 1) var speaker_history_size: int = 12
@export_range(1, 300, 1) var global_history_size: int = 40
@export_range(0.1, 15.0, 0.1) var default_event_ttl: float = 3.0

var _rng := RandomNumberGenerator.new()
var _rng_ready: bool = false
var _loaded: bool = false
var _pools: Dictionary = {}
var _situation_meta: Dictionary = {}
var _speaker_history: Dictionary = {}
var _global_history: Array[String] = []
var _speaker_last_spoke: Dictionary = {}
var _last_global_spoke: float = -1000.0
var _queue: Array[Dictionary] = []
var _queued_event_keys: Dictionary = {}
var _clock: float = 0.0

func _ready() -> void:
	ensure_loaded()

func _process(delta: float) -> void:
	_clock += delta
	_expire_queue()
	_try_dispatch()

func ensure_loaded() -> bool:
	if not _rng_ready:
		_rng.randomize()
		_rng_ready = true
	if _loaded and not _pools.is_empty():
		return true
	_load_database()
	return _loaded

func _load_database() -> void:
	if not FileAccess.file_exists(database_path):
		push_error("MawaDialogueEngine: dialogue database not found: %s" % database_path)
		return
	var file := FileAccess.open(database_path, FileAccess.READ)
	if file == null:
		push_error("MawaDialogueEngine: cannot open dialogue database: %s" % database_path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("situations"):
		push_error("MawaDialogueEngine: invalid dialogue JSON structure")
		return
	_pools.clear()
	_situation_meta.clear()
	for situation in parsed["situations"]:
		if typeof(situation) != TYPE_DICTIONARY:
			continue
		var situation_id := str(situation.get("id", ""))
		var expressions: Array = situation.get("expressions", [])
		if situation_id.is_empty() or expressions.is_empty():
			continue
		_pools[situation_id] = expressions
		_situation_meta[situation_id] = {
			"label": str(situation.get("label", situation_id)),
			"mechanic": str(situation.get("mechanic", "")),
			"trigger": str(situation.get("trigger", situation_id)),
		}
	_loaded = not _pools.is_empty()

## Synchronous anti-repeat selector for DialogueDirector / UI systems that manage their own bubble queue.
func pick_expression(situation_id: String, speaker_id: String, context: Dictionary = {}) -> Dictionary:
	if not ensure_loaded():
		return {}
	if not _pools.has(situation_id):
		return {}
	var spk := speaker_id if not speaker_id.is_empty() else "speaker"
	var chosen := _choose_expression(situation_id, spk)
	if chosen.is_empty():
		return {}
	chosen["situation_id"] = situation_id
	if not context.is_empty():
		chosen["context"] = context.duplicate(true)
	return chosen

func has_situation(situation_id: String) -> bool:
	ensure_loaded()
	return _pools.has(situation_id)

func get_situation_count() -> int:
	ensure_loaded()
	return _pools.size()

func get_total_expression_count() -> int:
	ensure_loaded()
	var total := 0
	for key in _pools:
		var arr: Variant = _pools[key]
		if arr is Array:
			total += (arr as Array).size()
	return total

func get_situation_meta(situation_id: String) -> Dictionary:
	ensure_loaded()
	return _situation_meta.get(situation_id, {})

## Add a contextual dialogue intention. Higher priority values are dispatched first.
## context can include attacker_id, victim_id, target_id, item_id, turn, standings, etc.
func enqueue_event(
	situation_id: String,
	speaker_id: String,
	priority: int = 50,
	context: Dictionary = {},
	event_key: String = "",
	ttl: float = -1.0
) -> void:
	ensure_loaded()
	if not _pools.has(situation_id):
		push_warning("MawaDialogueEngine: unknown situation_id: %s" % situation_id)
		return
	if speaker_id.is_empty():
		return
	var key := event_key
	if key.is_empty():
		key = "%s|%s|%d" % [situation_id, speaker_id, Engine.get_process_frames()]
	if _queued_event_keys.has(key):
		return
	var life := default_event_ttl if ttl < 0.0 else ttl
	_queued_event_keys[key] = true
	_queue.append({
		"situation_id": situation_id,
		"speaker_id": speaker_id,
		"priority": priority,
		"context": context.duplicate(true),
		"key": key,
		"expires_at": _clock + maxf(life, 0.1),
		"sequence": Engine.get_process_frames()
	})
	_queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["priority"]) == int(b["priority"]):
			return int(a["sequence"]) < int(b["sequence"])
		return int(a["priority"]) > int(b["priority"])
	)

func _expire_queue() -> void:
	for i in range(_queue.size() - 1, -1, -1):
		var item: Dictionary = _queue[i]
		if _clock >= float(item["expires_at"]):
			_queued_event_keys.erase(str(item["key"]))
			_queue.remove_at(i)

func _try_dispatch() -> void:
	if _queue.is_empty() or (_clock - _last_global_spoke) < global_min_gap:
		return
	# Search the queue for the highest-priority event whose speaker is ready.
	for i in range(_queue.size()):
		var item: Dictionary = _queue[i]
		var speaker_id := str(item["speaker_id"])
		var last_spoke := float(_speaker_last_spoke.get(speaker_id, -1000.0))
		if (_clock - last_spoke) < speaker_cooldown:
			continue
		var chosen := _choose_expression(str(item["situation_id"]), speaker_id)
		_queued_event_keys.erase(str(item["key"]))
		_queue.remove_at(i)
		if chosen.is_empty():
			return
		_speaker_last_spoke[speaker_id] = _clock
		_last_global_spoke = _clock
		chosen["context"] = item["context"]
		dialogue_ready.emit(speaker_id, chosen)
		return

func _choose_expression(situation_id: String, speaker_id: String) -> Dictionary:
	var pool: Array = _pools.get(situation_id, [])
	if pool.is_empty():
		return {}
	var recent_for_speaker: Array = _speaker_history.get(speaker_id, [])
	var candidates: Array[Dictionary] = []
	var fallback: Array[Dictionary] = []
	for entry in pool:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var expression_id := str(entry.get("id", ""))
		if expression_id.is_empty():
			continue
		var candidate: Dictionary = entry.duplicate(true)
		fallback.append(candidate)
		if not recent_for_speaker.has(expression_id) and not _global_history.has(expression_id):
			candidates.append(candidate)
	if candidates.is_empty():
		# Relax global history first, then speaker history. Never return an empty pool
		# just because all 50 lines have been used during a long match.
		for entry in pool:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var expression_id := str(entry.get("id", ""))
			if not expression_id.is_empty() and not recent_for_speaker.has(expression_id):
				candidates.append(entry.duplicate(true))
	if candidates.is_empty():
		candidates = fallback
	if candidates.is_empty():
		return {}
	var selected: Dictionary = candidates[_rng.randi_range(0, candidates.size() - 1)]
	_remember(speaker_id, str(selected.get("id", "")))
	return selected

func _remember(speaker_id: String, expression_id: String) -> void:
	if expression_id.is_empty():
		return
	var history: Array = _speaker_history.get(speaker_id, [])
	history.append(expression_id)
	while history.size() > speaker_history_size:
		history.pop_front()
	_speaker_history[speaker_id] = history
	_global_history.append(expression_id)
	while _global_history.size() > global_history_size:
		_global_history.pop_front()

## Clear cooldowns and anti-repeat history when a new match starts.
func reset_match() -> void:
	_speaker_history.clear()
	_global_history.clear()
	_speaker_last_spoke.clear()
	_last_global_spoke = -1000.0
	_queue.clear()
	_queued_event_keys.clear()
	_clock = 0.0

## Helper for tests and developer console.
func get_situation_ids() -> PackedStringArray:
	ensure_loaded()
	var ids := PackedStringArray()
	for key in _pools.keys():
		ids.append(str(key))
	ids.sort()
	return ids
