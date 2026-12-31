extends Node

# ==============================================================================
# MAWA RIVALS — UNIFIED ONLINE MULTIPLAYER MANAGER (SUPABASE CLOUD + DIRECT LAN)
# Handles:
# - Hosted online rooms (Supabase Postgres + Realtime Broadcast/Presence)
# - Hosted LAN/Wi-Fi/Multi-Window rooms (pure Godot WebSocket relay)
# - Real-time synced roster (pseudos, characters, 3D cosmetics, ready state)
# - Live lobby chat & in-match emotes
# - Deterministic shared RNG seed + authoritative turn action sync
# - Anti-cheat Fumigène Ninja stealth masking (zero live coordinates leaked!)
# - 20s disconnect grace window + Host BotAI takeover failover + action replay
# - Global Online Ranked Matchmaking (Supabase matchmaking_queue)
# ==============================================================================

enum ConnState {
	OFFLINE,
	CONNECTING,
	CONNECTED,
	RECONNECTING,
	ERROR,
}

signal connection_state_changed(state: int, status_label: String)
signal room_joined(code: String, is_host_player: bool)
signal room_updated
signal room_left(reason: String)
signal chat_received(sender: String, text: String, slot_index: int, is_system: bool)
signal match_started(settings: Dictionary, roster_snapshot: Array)
signal remote_action_received(action: Dictionary)
signal remote_emote_received(slot_index: int, text: String, expr: String)
signal slot_connection_changed(slot_index: int, connected: bool, grace_sec: int)
signal slot_bot_takeover(slot_index: int, pseudo: String)
signal matchmaking_status_changed(active: bool, status_text: String, found_count: int, target_count: int)
signal authoritative_state_resynced(board_state: Dictionary, current_turn: int)
signal error_occurred(message: String)

const PROTOCOL_VERSION: int = 2
const DISCONNECT_GRACE_SEC: float = 20.0
const MATCHMAKING_POLL_SEC: float = 2.0
const LOBBY_DB_SYNC_SEC: float = 1.25
const MATCH_DB_SYNC_SEC: float = 0.85

var conn_state: ConnState = ConnState.OFFLINE
var conn_label: String = "Hors-ligne"
var transport_mode: String = "none" # "none" | "supabase" | "lan"

var is_in_room: bool = false
var is_online_match: bool = false
var is_host: bool = false
var room_code: String = ""
var active_match_id: String = ""
var authoritative_mode: bool = false
var authoritative_board_state: Dictionary = {}
var last_authoritative_move_number: int = 0
var local_user_id: String = ""
var local_slot_index: int = 0
var lan_host_ip: String = ""
var lan_port: int = 0

var room_settings: Dictionary = {
	"player_count": 4,
	"arena_id": "ciel_eternel",
	"walls_override": 0,
	"turn_duration": 12.0,
	"powers_enabled": true,
	"arena_modifiers_enabled": true,
	"rng_seed": 0,
	"game_mode": "salon",
}

# Synced roster: up to 4 entries {slot_index, user_id, pseudo, char_index, cosmetics, is_ready, is_bot, connected, peer_id}
var roster: Array[Dictionary] = []
var action_seq: int = 0
var action_log: Array[Dictionary] = []
var pending_replay_actions: Array[Dictionary] = []
var _seen_action_seqs: Dictionary = {} # seq -> true (guarantees exact-once delivery across WS + Postgres!)
var _db_sync_timer: float = 0.0
var _db_sync_busy: bool = false
var _last_db_action_seq: int = 0

var _lan: LanRelayTransport = null
var _pending_lan_join_code: String = ""
var _lan_join_wait_timer: float = 0.0
var _lan_join_waiting: bool = false
var _lan_join_result: Dictionary = {}

# Disconnect grace countdowns (slot_index -> seconds remaining)
var _disconnect_timers: Dictionary = {}
var _disconnect_last_sec: Dictionary = {}

# Ranked Matchmaking state
var matchmaking_active: bool = false
var _mm_target_count: int = 4
var _mm_poll_timer: float = 0.0
var _mm_elapsed: float = 0.0
var _mm_busy: bool = false

# Pending deep-link invite parsed from OS command line args
var pending_startup_invite: String = ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_lan = LanRelayTransport.new()
	_lan.name = "LanRelayTransport"
	add_child(_lan)
	_lan.connected_to_host.connect(_on_lan_connected_to_host)
	_lan.disconnected_from_host.connect(_on_lan_disconnected_from_host)
	_lan.peer_connected.connect(_on_lan_peer_connected)
	_lan.peer_disconnected.connect(_on_lan_peer_disconnected)
	_lan.event_received.connect(_on_lan_event_received)

	if SupabaseClient != null:
		SupabaseClient.realtime_connected.connect(_on_supa_rt_connected)
		SupabaseClient.realtime_disconnected.connect(_on_supa_rt_disconnected)
		SupabaseClient.channel_joined.connect(_on_supa_channel_joined)
		SupabaseClient.channel_error.connect(_on_supa_channel_error)
		SupabaseClient.broadcast_received.connect(_on_supa_broadcast)
		SupabaseClient.presence_updated.connect(_on_supa_presence)

	var ps := get_node_or_null("/root/PlatformService")
	if ps != null and ps.has_signal("app_resumed"):
		ps.connect("app_resumed", _on_mobile_app_resumed)

	_generate_fallback_local_id()
	_parse_startup_cmdline_invite()

func _on_mobile_app_resumed(_paused_duration_sec: float) -> void:
	if transport_mode != "supabase" or not is_in_room:
		return
	request_immediate_resync()

func request_immediate_resync() -> void:
	if transport_mode != "supabase" or not is_in_room:
		return
	_db_sync_timer = 0.0
	if is_online_match:
		if authoritative_mode and not active_match_id.is_empty():
			_resync_authoritative_match_now(true)
		else:
			_poll_supabase_match_actions()
	else:
		_poll_supabase_lobby_state()

func _exit_tree() -> void:
	if is_in_room:
		leave_room("Fermeture du jeu", false)

func _process(delta: float) -> void:
	# Handle disconnect grace timers during active online matches
	if is_online_match and not _disconnect_timers.is_empty():
		var expired_slots: Array[int] = []
		for slot_k in _disconnect_timers.keys():
			var sidx: int = int(slot_k)
			var rem: float = float(_disconnect_timers[sidx]) - delta
			_disconnect_timers[sidx] = rem
			var sec := maxi(0, int(ceilf(rem)))
			if sec != int(_disconnect_last_sec.get(sidx, -1)):
				_disconnect_last_sec[sidx] = sec
				slot_connection_changed.emit(sidx, false, sec)
			if rem <= 0.0:
				expired_slots.append(sidx)
		for sidx in expired_slots:
			_disconnect_timers.erase(sidx)
			_disconnect_last_sec.erase(sidx)
			_trigger_slot_bot_takeover(sidx)

	# Ranked Matchmaking polling loop
	if matchmaking_active:
		_mm_elapsed += delta
		_mm_poll_timer += delta
		if _mm_poll_timer >= MATCHMAKING_POLL_SEC and not _mm_busy:
			_mm_poll_timer = 0.0
			_poll_ranked_matchmaking()

	# Hybrid Reliable Postgres Sync Engine (guarantees 100% lobby + match_start + turn action delivery
	# even if a WebSocket broadcast packet is dropped by NAT/firewall/4G!)
	if transport_mode == "supabase" and is_in_room and not room_code.is_empty() and not _db_sync_busy:
		_db_sync_timer += delta
		var interval := MATCH_DB_SYNC_SEC if is_online_match else LOBBY_DB_SYNC_SEC
		if _db_sync_timer >= interval:
			_db_sync_timer = 0.0
			if is_online_match:
				_poll_supabase_match_actions()
			else:
				_poll_supabase_lobby_state()

func _generate_fallback_local_id() -> void:
	if not local_user_id.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	local_user_id = "pc_%08x%08x" % [rng.randi(), rng.randi()]

func _parse_startup_cmdline_invite() -> void:
	var all_args: PackedStringArray = OS.get_cmdline_user_args()
	all_args.append_array(OS.get_cmdline_args())
	for arg in all_args:
		var a := str(arg).strip_edges().trim_prefix("\"").trim_suffix("\"")
		var low := a.to_lower()
		if low.begins_with("https://") or low.begins_with("http://") or low.begins_with("mawarivals://"):
			if "room=" in low or "code=" in low or "join=" in low:
				pending_startup_invite = a
				return
		if a.begins_with("--join="):
			pending_startup_invite = a.substr(7).strip_edges().trim_prefix("\"").trim_suffix("\"")
			return

func consume_startup_invite() -> String:
	var inv := pending_startup_invite
	pending_startup_invite = ""
	return inv

func _set_conn_state(st: ConnState, lbl: String) -> void:
	conn_state = st
	conn_label = lbl
	connection_state_changed.emit(int(st), lbl)

func get_room_channel_name(code: String = "") -> String:
	var c := code if not code.is_empty() else room_code
	return "mawa_room_%s" % c.to_upper()

func get_invite_uri() -> String:
	if transport_mode == "lan":
		return QRCodeGenerator.build_invite_uri(room_code, lan_host_ip, lan_port)
	return QRCodeGenerator.build_invite_uri(room_code)

func get_compact_share_code() -> String:
	if transport_mode == "lan":
		return "%s@%s:%d" % [room_code, lan_host_ip, lan_port]
	return room_code

func get_share_message() -> String:
	var tm := str(room_settings.get("team_mode", "ffa"))
	var pc := clampi(int(room_settings.get("player_count", 4)), 2, 4)
	var mode_lbl := "2v2 Meme Camp" if tm == "2v2_camp" else ("2v2 Croise" if tm == "2v2_cross" else ("Solo %dJ" % pc))
	return QRCodeGenerator.build_share_message(room_code, GameState.get_player_pseudo(), mode_lbl, get_invite_uri())

func get_connection_badge_text() -> String:
	match conn_state:
		ConnState.CONNECTED:
			if transport_mode == "lan":
				return "📡 LAN (%s:%d)" % [lan_host_ip, lan_port]
			return "✓ En ligne"
		ConnState.CONNECTING:
			return "⟳ Connexion..."
		ConnState.RECONNECTING:
			return "⟳ Reconnexion..."
		ConnState.ERROR:
			return "⚠ Erreur réseau"
		_:
			return "Hors-ligne"

func quick_create_online_salon(preferred_settings: Dictionary = {}) -> Dictionary:
	# Assisted 1-click salon host: prefers live Supabase Online (works across Internet),
	# with automatic LAN fallback only if offline!
	var s := {
		"player_count": clampi(int(preferred_settings.get("player_count", GameState.player_count)), 2, 4),
		"team_mode": str(preferred_settings.get("team_mode", GameState.team_mode)),
		"arena_id": str(preferred_settings.get("arena_id", GameState.selected_arena_id)),
		"walls_override": int(preferred_settings.get("walls_override", GameState.salon_walls_override)),
		"turn_duration": float(preferred_settings.get("turn_duration", GameState.salon_turn_duration)),
		"powers_enabled": bool(preferred_settings.get("powers_enabled", GameState.powers_enabled)),
		"arena_modifiers_enabled": bool(preferred_settings.get("arena_modifiers_enabled", GameState.arena_modifiers_enabled)),
		"game_mode": "salon",
	}
	if SupabaseClient != null and SupabaseClient.is_configured():
		var res := await create_supabase_room(s)
		if bool(res.get("ok", false)):
			return res
	return create_lan_room(s)

# ==============================================================================
# CREATE ROOM: SUPABASE CLOUD OR DIRECT LAN
# ==============================================================================

func create_supabase_room(settings: Dictionary) -> Dictionary:
	if not SupabaseClient.is_configured():
		return {"ok": false, "error": "Les serveurs en ligne MAWA RIVALS sont temporairement indisponibles. Utilise le mode Wi-Fi / LAN ou Local !"}
	leave_room("", false)
	_set_conn_state(ConnState.CONNECTING, "Authentification Supabase...")

	var auth := await SupabaseClient.ensure_authenticated()
	if not bool(auth.get("ok", false)):
		var err := str(auth.get("error", "Authentification impossible."))
		_set_conn_state(ConnState.ERROR, err)
		return {"ok": false, "error": err}

	local_user_id = str(auth["user_id"])
	var code := _generate_code()
	var pc := clampi(int(settings.get("player_count", GameState.player_count)), 2, 4)
	var tm_str := str(settings.get("team_mode", GameState.team_mode)) if pc >= 4 else "ffa"
	var mode_v2 := tm_str if tm_str in ["2v2_cross", "2v2_camp"] else ("2p" if pc == 2 else "4p")
	var powers_on := bool(settings.get("powers_enabled", GameState.powers_enabled))
	var rules_preset := str(settings.get("rules_preset", "mawa_full" if powers_on else "classic_pure"))
	var host_entry := _make_local_player_entry(0)
	host_entry["is_ready"] = true

	var row := {
		"code": code,
		"host_id": local_user_id,
		"status": "waiting",
		"player_count": pc,
		"arena_id": str(settings.get("arena_id", GameState.selected_arena_id)),
		"walls_override": int(settings.get("walls_override", GameState.salon_walls_override)),
		"turn_duration": float(settings.get("turn_duration", GameState.salon_turn_duration)),
		"powers_enabled": powers_on,
		"arena_modifiers_enabled": bool(settings.get("arena_modifiers_enabled", GameState.arena_modifiers_enabled)),
		"team_mode": tm_str,
		"rng_seed": 0,
	}

	# 1. Primary path: Server-Authoritative v2 RPC (`public.create_authoritative_match`)
	var rpc_res := await SupabaseClient.rest_rpc("create_authoritative_match", {
		"p_room_code": code,
		"p_protocol_version": PROTOCOL_VERSION,
		"p_mode": mode_v2,
		"p_rules_preset": rules_preset,
		"p_theme_id": str(row["arena_id"]),
		"p_player_count": pc,
		"p_walls_override": int(row["walls_override"]),
		"p_turn_duration": float(row["turn_duration"]),
		"p_powers_enabled": powers_on,
		"p_arena_modifiers_enabled": bool(row["arena_modifiers_enabled"]),
		"p_is_private": bool(settings.get("is_private", false)),
		"p_host_pseudo": str(host_entry["pseudo"]),
		"p_host_char_index": int(host_entry["char_index"]),
		"p_host_cosmetics": host_entry["cosmetics"],
	})

	if bool(rpc_res.get("ok", false)) and rpc_res.get("data") is Dictionary:
		var rd: Dictionary = rpc_res["data"]
		if not bool(rd.get("ok", false)):
			var r_err := str(rd.get("error", "Création du salon refusée par le serveur."))
			_set_conn_state(ConnState.ERROR, r_err)
			return {"ok": false, "code": str(rd.get("code", "")), "error": r_err}
		active_match_id = str(rd.get("match_id", ""))
		authoritative_mode = not active_match_id.is_empty()
		last_authoritative_move_number = 0
		authoritative_board_state.clear()
	elif int(rpc_res.get("status", 0)) == 404:
		# Legacy schema fallback only if Migration 20261228 has not been executed on the DB yet
		authoritative_mode = false
		active_match_id = ""
		var ins := await SupabaseClient.rest_insert("rooms", row)
		if not bool(ins.get("ok", false)):
			var err2 := str(ins.get("error", "Impossible de créer le salon sur Supabase."))
			_set_conn_state(ConnState.ERROR, err2)
			return {"ok": false, "error": err2}
		var p_ins := await SupabaseClient.rest_upsert("room_players", _roster_entry_to_db(code, host_entry), "room_code,slot_index")
		if not bool(p_ins.get("ok", false)):
			await SupabaseClient.rest_delete("rooms", "code=eq.%s" % code)
			var err3 := str(p_ins.get("error", "Impossible d'inscrire l'hôte dans le salon."))
			_set_conn_state(ConnState.ERROR, err3)
			return {"ok": false, "error": err3}
	else:
		var err_rpc := str(rpc_res.get("error", "Impossible de créer le salon autoritaire sur Supabase."))
		_set_conn_state(ConnState.ERROR, err_rpc)
		return {"ok": false, "error": err_rpc}

	transport_mode = "supabase"
	is_in_room = true
	is_online_match = false
	is_host = true
	room_code = code
	local_slot_index = 0
	action_seq = 0
	_last_db_action_seq = 0
	_db_sync_timer = 0.0
	_db_sync_busy = false
	_seen_action_seqs.clear()
	action_log.clear()
	pending_replay_actions.clear()
	_disconnect_timers.clear()
	room_settings = row.duplicate(true)
	room_settings["game_mode"] = str(settings.get("game_mode", "salon"))
	room_settings["team_mode"] = str(row["team_mode"])
	room_settings["team_mode_2v2"] = (str(row["team_mode"]) != "ffa") and pc >= 4

	_init_host_roster(pc, host_entry)
	GameState.salon_room_code = code

	SupabaseClient.join_channel(get_room_channel_name(code), local_user_id, {
		"user_id": local_user_id,
		"slot_index": 0,
		"pseudo": host_entry["pseudo"],
	})
	_set_conn_state(ConnState.CONNECTED, "Salon en ligne %s ouvert" % code)
	room_joined.emit(code, true)
	room_updated.emit()
	return {"ok": true, "code": code, "uri": get_invite_uri()}

func create_lan_room(settings: Dictionary, preferred_port: int = LanRelayTransport.DEFAULT_PORT) -> Dictionary:
	leave_room("", false)
	_set_conn_state(ConnState.CONNECTING, "Ouverture du salon LAN...")

	var res := _lan.start_host(preferred_port)
	if not bool(res.get("ok", false)):
		var err := str(res.get("error", "Erreur LAN"))
		_set_conn_state(ConnState.ERROR, err)
		return {"ok": false, "error": err}

	_generate_fallback_local_id()
	var code := _generate_code()
	var pc := clampi(int(settings.get("player_count", GameState.player_count)), 2, 4)

	transport_mode = "lan"
	is_in_room = true
	is_online_match = false
	is_host = true
	room_code = code
	local_slot_index = 0
	lan_host_ip = str(res["ip"])
	lan_port = int(res["port"])
	action_seq = 0
	_last_db_action_seq = 0
	_db_sync_timer = 0.0
	_db_sync_busy = false
	_seen_action_seqs.clear()
	action_log.clear()
	pending_replay_actions.clear()
	_disconnect_timers.clear()

	room_settings = {
		"player_count": pc,
		"arena_id": str(settings.get("arena_id", GameState.selected_arena_id)),
		"walls_override": int(settings.get("walls_override", GameState.salon_walls_override)),
		"turn_duration": float(settings.get("turn_duration", GameState.salon_turn_duration)),
		"powers_enabled": bool(settings.get("powers_enabled", GameState.powers_enabled)),
		"arena_modifiers_enabled": bool(settings.get("arena_modifiers_enabled", GameState.arena_modifiers_enabled)),
		"rng_seed": 0,
		"game_mode": str(settings.get("game_mode", "salon")),
		"team_mode": str(settings.get("team_mode", GameState.team_mode)) if pc >= 4 else "ffa",
		"team_mode_2v2": (str(settings.get("team_mode", GameState.team_mode)) != "ffa") and pc >= 4,
	}
	var host_entry := _make_local_player_entry(0)
	host_entry["is_ready"] = true
	_init_host_roster(pc, host_entry)
	GameState.salon_room_code = code

	_set_conn_state(ConnState.CONNECTED, "Salon LAN %s (%s:%d)" % [code, lan_host_ip, lan_port])
	room_joined.emit(code, true)
	room_updated.emit()
	return {"ok": true, "code": code, "ip": lan_host_ip, "port": lan_port, "uri": get_invite_uri()}

# ==============================================================================
# JOIN ROOM (UNIFIED: CODE, INVITE LINK, QR IMAGE, OR LAN ADDRESS)
# ==============================================================================

func join_room_from_invite(raw_input: String) -> Dictionary:
	var parsed := QRCodeGenerator.parse_invite_payload(raw_input)
	if not bool(parsed.get("ok", false)):
		return parsed
	if str(parsed.get("mode", "")) == "lan":
		return await join_lan_room(
			str(parsed["code"]),
			str(parsed["lan_host"]),
			int(parsed["lan_port"])
		)
	return await join_supabase_room(str(parsed["code"]))

func join_supabase_room(raw_code: String) -> Dictionary:
	var code := raw_code.strip_edges().to_upper()
	if code.length() < 4:
		return {"ok": false, "error": "Code de salon trop court (minimum 4 caractères)."}
	if not SupabaseClient.is_configured():
		return {"ok": false, "error": "Les serveurs en ligne MAWA RIVALS sont temporairement indisponibles. Utilise un code LAN (CODE@IP:PORT) !"}

	leave_room("", false)
	_set_conn_state(ConnState.CONNECTING, "Recherche du salon %s..." % code)

	var auth := await SupabaseClient.ensure_authenticated()
	if not bool(auth.get("ok", false)):
		var err := str(auth.get("error", "Authentification échouée."))
		_set_conn_state(ConnState.ERROR, err)
		return {"ok": false, "error": err}
	local_user_id = str(auth["user_id"])

	var me_probe := _make_local_player_entry(0)
	var j_rpc := await SupabaseClient.rest_rpc("join_authoritative_match", {
		"p_room_code": code,
		"p_protocol_version": PROTOCOL_VERSION,
		"p_pseudo": str(me_probe["pseudo"]),
		"p_char_index": int(me_probe["char_index"]),
		"p_cosmetics": me_probe["cosmetics"],
	})

	if bool(j_rpc.get("ok", false)) and j_rpc.get("data") is Dictionary:
		var jd: Dictionary = j_rpc["data"]
		if not bool(jd.get("ok", false)):
			var j_err := str(jd.get("error", "Jonction refusée par le serveur."))
			_set_conn_state(ConnState.OFFLINE, j_err)
			return {"ok": false, "code": str(jd.get("code", "")), "error": j_err}

		var m_row: Dictionary = jd.get("match", {}) if jd.get("match") is Dictionary else {}
		var assigned_v2 := int(jd.get("seat_index", 0))
		var pc_v2 := clampi(int(m_row.get("player_count", 4)), 2, 4)
		var mode_str := str(m_row.get("mode", "4p"))
		var tm_v2 := mode_str if mode_str in ["2v2_cross", "2v2_camp"] else "ffa"
		var st_v2 := str(m_row.get("status", "waiting"))

		active_match_id = str(m_row.get("id", ""))
		authoritative_mode = not active_match_id.is_empty()
		authoritative_board_state = (m_row.get("board_state", {}) as Dictionary).duplicate(true) if m_row.get("board_state") is Dictionary else {}
		last_authoritative_move_number = int(m_row.get("move_count", 0))

		transport_mode = "supabase"
		is_in_room = true
		is_online_match = (st_v2 == "playing")
		is_host = (str(m_row.get("host_id", "")) == local_user_id)
		room_code = code
		local_slot_index = assigned_v2
		room_settings = {
			"player_count": pc_v2,
			"arena_id": str(m_row.get("theme_id", "ciel_eternel")),
			"walls_override": int(m_row.get("walls_per_player", 0)),
			"turn_duration": float(m_row.get("turn_duration", 12.0)),
			"powers_enabled": bool(m_row.get("powers_enabled", true)),
			"arena_modifiers_enabled": bool(m_row.get("arena_modifiers_enabled", true)),
			"rules_preset": str(m_row.get("rules_preset", "mawa_full")),
			"protocol_version": int(m_row.get("protocol_version", PROTOCOL_VERSION)),
			"team_mode": tm_v2,
			"team_mode_2v2": tm_v2 != "ffa",
			"rng_seed": int(m_row.get("rng_seed", 0)),
			"game_mode": "salon",
		}
		GameState.salon_room_code = code

		var my_v2 := _make_local_player_entry(assigned_v2)
		my_v2["is_ready"] = true
		var p_rows_raw: Array = jd.get("players", []) if jd.get("players") is Array else []
		var norm_p_rows: Array = []
		for pr_item in p_rows_raw:
			if pr_item is Dictionary:
				var pd := (pr_item as Dictionary).duplicate(true)
				pd["slot_index"] = int(pd.get("seat_index", pd.get("slot_index", 0)))
				norm_p_rows.append(pd)
		_rebuild_roster_from_db(norm_p_rows, pc_v2, my_v2)

		pending_replay_actions.clear()
		action_seq = 0
		_seen_action_seqs.clear()
		if st_v2 == "playing" and jd.get("moves") is Array:
			for mv_v in (jd["moves"] as Array):
				if mv_v is Dictionary:
					var mv: Dictionary = mv_v
					var mnum := int(mv.get("move_number", 0))
					var pl_d: Dictionary = (mv.get("payload", {}) as Dictionary).duplicate(true) if mv.get("payload") is Dictionary else {}
					pl_d["seq"] = mnum
					pl_d["actor_slot"] = int(mv.get("seat_index", pl_d.get("actor_slot", 0)))
					pl_d["type"] = str(mv.get("move_type", pl_d.get("type", "")))
					pending_replay_actions.append(pl_d)
					_seen_action_seqs[mnum] = true
					action_seq = maxi(action_seq, mnum + 1)
					last_authoritative_move_number = maxi(last_authoritative_move_number, mnum)

		SupabaseClient.join_channel(get_room_channel_name(code), local_user_id, {
			"user_id": local_user_id,
			"slot_index": assigned_v2,
			"pseudo": my_v2["pseudo"],
		})
		_set_conn_state(ConnState.CONNECTED, "Salon %s rejoint" % code)
		room_joined.emit(code, is_host)
		room_updated.emit()
		return {"ok": true, "code": code, "reconnected": (st_v2 == "playing"), "slot_index": assigned_v2}
	elif int(j_rpc.get("status", 0)) != 404:
		var fatal_err := str(j_rpc.get("error", "Impossible de rejoindre le salon."))
		_set_conn_state(ConnState.ERROR, fatal_err)
		return {"ok": false, "error": fatal_err}

	authoritative_mode = false
	active_match_id = ""
	var r_res := await SupabaseClient.rest_select("rooms", "code=eq.%s&select=*" % code.uri_encode())
	if not bool(r_res.get("ok", false)):
		_set_conn_state(ConnState.ERROR, str(r_res.get("error", "Erreur serveur.")))
		return {"ok": false, "error": str(r_res.get("error", "Impossible de joindre le serveur."))}

	var rows: Variant = r_res.get("data", [])
	if not (rows is Array) or (rows as Array).is_empty():
		_set_conn_state(ConnState.OFFLINE, "Salon introuvable")
		return {"ok": false, "error": "Salon « %s » introuvable ou expiré." % code}

	var room_row: Dictionary = (rows as Array)[0]
	var status := str(room_row.get("status", "waiting"))
	if status == "finished":
		_set_conn_state(ConnState.OFFLINE, "Partie terminée")
		return {"ok": false, "error": "Ce salon est déjà terminé."}

	var rp_res := await SupabaseClient.rest_select("room_players", "room_code=eq.%s&order=slot_index.asc&select=*" % code.uri_encode())
	if not bool(rp_res.get("ok", false)):
		_set_conn_state(ConnState.ERROR, "Erreur lecture des joueurs.")
		return {"ok": false, "error": "Impossible de charger les joueurs du salon."}

	var existing_rows: Array = rp_res.get("data", []) if rp_res.get("data") is Array else []
	var pc := clampi(int(room_row.get("player_count", 4)), 2, 4)

	# Check if we are reconnecting to a slot we already own!
	var assigned_slot := -1
	var occupied_slots: Dictionary = {}
	for er in existing_rows:
		if not (er is Dictionary):
			continue
		var sidx := int(er.get("slot_index", -1))
		var uid := str(er.get("user_id", ""))
		if uid == local_user_id and sidx >= 0 and sidx < pc:
			assigned_slot = sidx
		if not bool(er.get("is_bot", false)) and not uid.is_empty():
			occupied_slots[sidx] = true

	if status == "playing" and assigned_slot < 0:
		_set_conn_state(ConnState.OFFLINE, "Partie déjà en cours")
		return {"ok": false, "error": "La partie du salon %s a déjà commencé !" % code}

	if assigned_slot < 0:
		for cand in range(pc):
			if not occupied_slots.has(cand):
				assigned_slot = cand
				break
	if assigned_slot < 0:
		_set_conn_state(ConnState.OFFLINE, "Salon complet")
		return {"ok": false, "error": "Le salon %s est complet (%d/%d joueurs)." % [code, pc, pc]}

	var my_entry := _make_local_player_entry(assigned_slot)
	my_entry["is_ready"] = true
	var up_res := await SupabaseClient.rest_upsert("room_players", _roster_entry_to_db(code, my_entry), "room_code,slot_index")
	if not bool(up_res.get("ok", false)):
		_set_conn_state(ConnState.ERROR, str(up_res.get("error", "Erreur d'inscription.")))
		return {"ok": false, "error": "Impossible de rejoindre le salon : %s" % str(up_res.get("error", ""))}

	transport_mode = "supabase"
	is_in_room = true
	is_online_match = (status == "playing")
	is_host = (str(room_row.get("host_id", "")) == local_user_id)
	room_code = code
	local_slot_index = assigned_slot
	room_settings = {
		"player_count": pc,
		"arena_id": str(room_row.get("arena_id", "ciel_eternel")),
		"walls_override": int(room_row.get("walls_override", 0)),
		"turn_duration": float(room_row.get("turn_duration", 12.0)),
		"powers_enabled": bool(room_row.get("powers_enabled", true)),
		"arena_modifiers_enabled": bool(room_row.get("arena_modifiers_enabled", true)),
		"team_mode": str(room_row.get("team_mode", "ffa")),
		"team_mode_2v2": str(room_row.get("team_mode", "ffa")) != "ffa",
		"rng_seed": int(room_row.get("rng_seed", 0)),
		"game_mode": "salon",
	}
	GameState.salon_room_code = code
	_rebuild_roster_from_db(existing_rows, pc, my_entry)

	# If reconnecting mid-match, pull action history so GameArena can replay to exact state!
	pending_replay_actions.clear()
	if status == "playing":
		var act_res := await SupabaseClient.rest_select("match_actions", "room_code=eq.%s&order=seq.asc&select=*" % code.uri_encode())
		if bool(act_res.get("ok", false)) and act_res.get("data") is Array:
			for ar in (act_res["data"] as Array):
				if ar is Dictionary:
					var pl_d: Dictionary = ar.get("payload", {}) if ar.get("payload") is Dictionary else {}
					pl_d["seq"] = int(ar.get("seq", 0))
					pl_d["actor_slot"] = int(ar.get("actor_slot", 0))
					pl_d["type"] = str(ar.get("action_type", ""))
					pending_replay_actions.append(pl_d)
					action_seq = maxi(action_seq, int(ar.get("seq", 0)) + 1)

	SupabaseClient.join_channel(get_room_channel_name(code), local_user_id, {
		"user_id": local_user_id,
		"slot_index": assigned_slot,
		"pseudo": my_entry["pseudo"],
	})
	_set_conn_state(ConnState.CONNECTED, "Salon %s rejoint" % code)
	room_joined.emit(code, is_host)
	room_updated.emit()
	return {"ok": true, "code": code, "reconnected": (status == "playing"), "slot_index": assigned_slot}

func join_lan_room(code: String, host_ip: String, port: int) -> Dictionary:
	leave_room("", false)
	_generate_fallback_local_id()
	_set_conn_state(ConnState.CONNECTING, "Connexion LAN vers %s:%d..." % [host_ip, port])

	_pending_lan_join_code = code.strip_edges().to_upper()
	_lan_join_waiting = true
	_lan_join_result = {}

	var conn := _lan.connect_client(host_ip, port)
	if not bool(conn.get("ok", false)):
		_lan_join_waiting = false
		_set_conn_state(ConnState.ERROR, str(conn.get("error", "Erreur LAN")))
		return conn

	# Wait up to 6.0s for WebSocket handshake + lan_join_ack
	var deadline := Time.get_ticks_msec() + 6000
	while _lan_join_waiting and Time.get_ticks_msec() < deadline:
		await get_tree().create_timer(0.05).timeout
		if not is_inside_tree():
			return {"ok": false, "error": "Interruption."}

	if _lan_join_waiting:
		_lan_join_waiting = false
		_lan.stop()
		_set_conn_state(ConnState.ERROR, "Délai dépassé")
		return {"ok": false, "error": "Aucun salon LAN trouvé sur %s:%d (vérifie le Wi-Fi et le pare-feu Windows)." % [host_ip, port]}

	if not bool(_lan_join_result.get("ok", false)):
		_lan.stop()
		_set_conn_state(ConnState.OFFLINE, str(_lan_join_result.get("error", "Refusé")))
		return _lan_join_result

	lan_host_ip = host_ip
	lan_port = port
	return _lan_join_result

func leave_room(reason: String = "", emit_signal_flag: bool = true) -> void:
	var was_in := is_in_room
	var prev_mode := transport_mode
	var prev_code := room_code
	var prev_host := is_host
	var prev_uid := local_user_id
	var prev_auth_mode := authoritative_mode
	var prev_match_id := active_match_id

	cancel_ranked_matchmaking()
	_disconnect_timers.clear()
	_disconnect_last_sec.clear()
	_lan_join_waiting = false

	if prev_mode == "supabase" and not prev_code.is_empty():
		_broadcast_event("player_left", {"slot_index": local_slot_index, "user_id": prev_uid})
		SupabaseClient.leave_channel(get_room_channel_name(prev_code))
		if SupabaseClient.is_configured() and SupabaseClient.has_valid_session():
			if prev_auth_mode and not prev_match_id.is_empty():
				SupabaseClient.rest_rpc("update_lobby_seat_or_settings", {
					"p_match_id": prev_match_id,
					"p_action": "leave",
					"p_payload": {},
				})
			elif prev_host and not is_online_match:
				SupabaseClient.rest_delete("rooms", "code=eq.%s" % prev_code.uri_encode())
			else:
				SupabaseClient.rest_delete("room_players", "room_code=eq.%s&user_id=eq.%s" % [prev_code.uri_encode(), prev_uid.uri_encode()])
	elif prev_mode == "lan":
		if not prev_host:
			_lan.send_event("player_left", {"slot_index": local_slot_index, "user_id": prev_uid})
		_lan.stop()

	transport_mode = "none"
	is_in_room = false
	is_online_match = false
	is_host = false
	room_code = ""
	active_match_id = ""
	authoritative_mode = false
	authoritative_board_state.clear()
	last_authoritative_move_number = 0
	local_slot_index = 0
	lan_host_ip = ""
	lan_port = 0
	roster.clear()
	action_seq = 0
	_last_db_action_seq = 0
	_db_sync_timer = 0.0
	_db_sync_busy = false
	_seen_action_seqs.clear()
	action_log.clear()
	pending_replay_actions.clear()
	_set_conn_state(ConnState.OFFLINE, "Hors-ligne")
	if was_in and emit_signal_flag:
		room_left.emit(reason)

# ==============================================================================
# LOBBY INTERACTIONS (READY, CHARACTER/COSMETICS, CHAT, SETTINGS, START)
# ==============================================================================

func toggle_local_ready() -> void:
	if not is_in_room or local_slot_index < 0 or local_slot_index >= roster.size():
		return
	var entry: Dictionary = roster[local_slot_index]
	entry["is_ready"] = not bool(entry.get("is_ready", false))
	_sync_local_slot_update(entry)

func update_local_identity() -> void:
	if not is_in_room or local_slot_index < 0 or local_slot_index >= roster.size():
		return
	var entry: Dictionary = roster[local_slot_index]
	entry["pseudo"] = GameState.get_player_pseudo()
	entry["char_index"] = int(GameState.player_profile.get("avatar_index", 0))
	entry["cosmetics"] = CustomizationCatalog.serialize_loadout(GameState.get_equipped_cosmetics())
	_sync_local_slot_update(entry)

func _sync_local_slot_update(entry: Dictionary) -> void:
	if transport_mode == "supabase":
		if authoritative_mode and not active_match_id.is_empty():
			SupabaseClient.rest_rpc("update_lobby_seat_or_settings", {
				"p_match_id": active_match_id,
				"p_action": "update_seat",
				"p_payload": {
					"pseudo": entry["pseudo"],
					"char_index": int(entry["char_index"]),
					"cosmetics": entry.get("cosmetics", {}),
					"is_ready": bool(entry.get("is_ready", true)),
				},
			})
		else:
			SupabaseClient.rest_upsert("room_players", _roster_entry_to_db(room_code, entry), "room_code,slot_index")
	_broadcast_event("slot_update", {"slot": _strip_internal_slot_fields(entry)})
	room_updated.emit()

func host_update_room_settings(new_settings: Dictionary) -> void:
	if not is_in_room or not is_host:
		return
	var pc := clampi(int(new_settings.get("player_count", room_settings.get("player_count", 4))), 2, 4)
	room_settings["player_count"] = pc
	if new_settings.has("arena_id"):
		room_settings["arena_id"] = str(new_settings["arena_id"])
	if new_settings.has("walls_override"):
		room_settings["walls_override"] = int(new_settings["walls_override"])
	if new_settings.has("turn_duration"):
		room_settings["turn_duration"] = float(new_settings["turn_duration"])
	if new_settings.has("powers_enabled"):
		room_settings["powers_enabled"] = bool(new_settings["powers_enabled"])
	if new_settings.has("arena_modifiers_enabled"):
		room_settings["arena_modifiers_enabled"] = bool(new_settings["arena_modifiers_enabled"])
	if new_settings.has("team_mode"):
		var tm := str(new_settings["team_mode"])
		if tm == "2v2_cross" or tm == "2v2_camp":
			pc = 4
			room_settings["player_count"] = 4
		room_settings["team_mode"] = tm if pc >= 4 else "ffa"
		room_settings["team_mode_2v2"] = (str(room_settings["team_mode"]) != "ffa")
	elif pc < 4:
		room_settings["team_mode"] = "ffa"
		room_settings["team_mode_2v2"] = false

	_resize_host_roster(pc)
	if transport_mode == "supabase":
		if authoritative_mode and not active_match_id.is_empty():
			var tm_now := str(room_settings.get("team_mode", "ffa"))
			var mode_now := tm_now if tm_now in ["2v2_cross", "2v2_camp"] else ("2p" if pc == 2 else "4p")
			SupabaseClient.rest_rpc("update_lobby_seat_or_settings", {
				"p_match_id": active_match_id,
				"p_action": "update_settings",
				"p_payload": {
					"player_count": pc,
					"mode": mode_now,
					"theme_id": room_settings["arena_id"],
					"walls_override": room_settings["walls_override"],
					"turn_duration": room_settings["turn_duration"],
					"powers_enabled": room_settings["powers_enabled"],
					"arena_modifiers_enabled": room_settings["arena_modifiers_enabled"],
				},
			})
		else:
			SupabaseClient.rest_update("rooms", "code=eq.%s" % room_code.uri_encode(), {
				"player_count": pc,
				"arena_id": room_settings["arena_id"],
				"walls_override": room_settings["walls_override"],
				"turn_duration": room_settings["turn_duration"],
				"powers_enabled": room_settings["powers_enabled"],
				"arena_modifiers_enabled": room_settings["arena_modifiers_enabled"],
				"team_mode": str(room_settings.get("team_mode", "ffa")),
			})
	_broadcast_roster_snapshot()
	room_updated.emit()

func host_toggle_empty_slot_bot(slot_idx: int) -> void:
	if not is_in_room or not is_host or slot_idx <= 0 or slot_idx >= roster.size():
		return
	var entry: Dictionary = roster[slot_idx]
	if not str(entry.get("user_id", "")).is_empty():
		return # Occupied by a real remote human!
	var now_bot := not bool(entry.get("is_bot", false))
	entry["is_bot"] = now_bot
	entry["is_ready"] = now_bot
	entry["pseudo"] = _default_bot_name(slot_idx) if now_bot else "Place libre..."
	_broadcast_roster_snapshot()
	room_updated.emit()

func send_lobby_chat(text: String) -> void:
	var clean := text.strip_edges().left(160)
	if clean.is_empty() or not is_in_room:
		return
	var pseudo := GameState.get_player_pseudo()
	chat_received.emit(pseudo, clean, local_slot_index, false)
	_broadcast_event("chat", {
		"sender": pseudo,
		"text": clean,
		"slot_index": local_slot_index,
	})

func are_all_humans_ready() -> bool:
	if roster.is_empty():
		return false
	for r in roster:
		if not bool(r.get("is_bot", false)) and not str(r.get("user_id", "")).is_empty():
			if not bool(r.get("is_ready", false)):
				return false
	return true

func get_connected_human_count() -> int:
	var n := 0
	for r in roster:
		if not bool(r.get("is_bot", false)) and not str(r.get("user_id", "")).is_empty():
			n += 1
	return n

func host_start_match() -> Dictionary:
	if not is_in_room or not is_host:
		return {"ok": false, "error": "Seul l'hôte peut démarrer la partie."}

	# Final authoritative DB sync BEFORE locking roster so a freshly-joined human
	# player in room_players is NEVER overwritten by a Bot!
	if transport_mode == "supabase":
		await _sync_host_roster_from_db_now()

	# Resolve Random arena into a concrete arena ID so ALL players load the exact same 3D world!
	var desired_arena := str(room_settings.get("arena_id", GameState.selected_arena_id))
	var resolved_arena := desired_arena
	if desired_arena == ArenaCatalog.RANDOM_ID or not ArenaCatalog.is_valid_arena_id(desired_arena):
		resolved_arena = str(ArenaCatalog.pick_random_arena(GameState.active_arena_id)["id"])
	room_settings["arena_id"] = resolved_arena

	# Deterministic shared RNG seed across all clients!
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var seed_val: int = absi(rng.randi()) + 1000
	room_settings["rng_seed"] = seed_val
	room_settings["camp_rotation"] = absi(seed_val) % 4
	room_settings["camp_mirror"] = false

	# Convert any unoccupied slots into Bots so match has exact player_count participants
	var pc := clampi(int(room_settings.get("player_count", 4)), 2, 4)
	_resize_host_roster(pc)
	var used_chars: Dictionary = {}
	for i in range(pc):
		var r: Dictionary = roster[i]
		if str(r.get("user_id", "")).is_empty():
			r["is_bot"] = true
			r["is_ready"] = true
			r["pseudo"] = _default_bot_name(i)
		var ci := posmod(int(r.get("char_index", i)), GameState.CHARACTERS.size())
		if used_chars.has(ci):
			for alt in range(GameState.CHARACTERS.size()):
				if not used_chars.has(alt):
					ci = alt
					break
		r["char_index"] = ci
		used_chars[ci] = true
		if bool(r.get("is_bot", false)):
			var ch := GameState.get_character(ci)
			r["cosmetics"] = CustomizationCatalog.serialize_loadout(GameState.get_default_outfit_for_char(str(ch["char_id"])))

	action_seq = 0
	_last_db_action_seq = 0
	_seen_action_seqs.clear()
	action_log.clear()
	pending_replay_actions.clear()
	is_online_match = true

	var clean_roster: Array[Dictionary] = []
	for i in range(pc):
		clean_roster.append(_strip_internal_slot_fields(roster[i]))

	if transport_mode == "supabase":
		if authoritative_mode and not active_match_id.is_empty():
			var st_rpc := await SupabaseClient.rest_rpc("start_authoritative_match", {
				"p_match_id": active_match_id,
				"p_theme_id": resolved_arena,
				"p_rng_seed": seed_val,
				"p_roster": clean_roster,
			})
			if bool(st_rpc.get("ok", false)) and st_rpc.get("data") is Dictionary:
				var sd: Dictionary = st_rpc["data"]
				if not bool(sd.get("ok", false)):
					is_online_match = false
					return {"ok": false, "error": str(sd.get("error", "Démarrage refusé par le serveur."))}
				if sd.get("board_state") is Dictionary:
					authoritative_board_state = (sd["board_state"] as Dictionary).duplicate(true)
			last_authoritative_move_number = 0
		else:
			for i in range(pc):
				await SupabaseClient.rest_upsert("room_players", _roster_entry_to_db(room_code, roster[i]), "room_code,slot_index")
			await SupabaseClient.rest_update("rooms", "code=eq.%s" % room_code.uri_encode(), {
				"status": "playing",
				"arena_id": resolved_arena,
				"rng_seed": seed_val,
				"player_count": pc,
				"team_mode": str(room_settings.get("team_mode", "ffa")),
			})

	apply_roster_to_gamestate(clean_roster, room_settings)
	_broadcast_event("match_start", {
		"settings": room_settings.duplicate(true),
		"roster": clean_roster,
	})
	match_started.emit(room_settings.duplicate(true), clean_roster)
	return {"ok": true, "rng_seed": seed_val, "arena_id": resolved_arena}

func apply_roster_to_gamestate(roster_arr: Array, settings: Dictionary) -> void:
	var pc := clampi(int(settings.get("player_count", roster_arr.size())), 2, 4)
	GameState.player_count = pc
	GameState.game_mode = str(settings.get("game_mode", "salon"))
	var synced_tm := str(settings.get("team_mode", ""))
	if synced_tm.is_empty():
		synced_tm = "2v2_cross" if bool(settings.get("team_mode_2v2", false)) else "ffa"
	GameState.set_team_mode(synced_tm if pc >= 4 else "ffa")
	GameState.salon_room_code = room_code
	GameState.salon_walls_override = int(settings.get("walls_override", 0))
	GameState.salon_turn_duration = float(settings.get("turn_duration", 12.0))
	GameState.powers_enabled = bool(settings.get("powers_enabled", true))
	GameState.arena_modifiers_enabled = bool(settings.get("arena_modifiers_enabled", true))
	GameState.tutorial_match_active = false
	var aid := str(settings.get("arena_id", "ciel_eternel"))
	if ArenaCatalog.is_valid_arena_id(aid):
		GameState.selected_arena_id = aid
		GameState.active_arena_id = aid

	for i in range(mini(pc, GameState.slot_configs.size())):
		if i >= roster_arr.size():
			break
		var r: Dictionary = roster_arr[i]
		var cfg: Dictionary = GameState.slot_configs[i]
		cfg["char_index"] = posmod(int(r.get("char_index", i)), GameState.CHARACTERS.size())
		cfg["is_bot"] = bool(r.get("is_bot", false))
		cfg["custom_name"] = str(r.get("pseudo", "Joueur %d" % (i + 1)))
		cfg["country"] = ""
		cfg["trophies"] = 0
		var r_cos: Variant = r.get("cosmetics", {})
		if r_cos is Dictionary and not (r_cos as Dictionary).is_empty():
			cfg["cosmetics"] = CustomizationCatalog.normalize_loadout(r_cos)
		else:
			var ch := GameState.get_character(int(cfg["char_index"]))
			cfg["cosmetics"] = GameState.get_default_outfit_for_char(str(ch["char_id"]))

# ==============================================================================
# AUTHORITATIVE TURN ACTION SYNC + ANTI-CHEAT FUMIGÈNE NINJA MASKING
# ==============================================================================

static func sanitize_action_for_network(action: Dictionary) -> Dictionary:
	var out := action.duplicate(true)
	# ANTI-CHEAT FUMIGÈNE NINJA:
	# Never transmit secret (x, y) tile coordinates on stealth_move so remote
	# clients & packet sniffers CANNOT locate an invisible stealthed rival!
	if str(out.get("type", "")) == "stealth_move":
		out.erase("target")
		out.erase("pos")
		out.erase("x")
		out.erase("y")
		out.erase("from_pos")
	return out

func submit_match_action(raw_action: Dictionary) -> void:
	if not is_online_match:
		return
	var act := sanitize_action_for_network(raw_action)
	if not act.has("actor_slot"):
		act["actor_slot"] = local_slot_index

	if transport_mode == "supabase" and authoritative_mode and not active_match_id.is_empty():
		var next_move_num := last_authoritative_move_number + 1
		last_authoritative_move_number = next_move_num
		act["seq"] = next_move_num
		_seen_action_seqs[next_move_num] = true
		action_seq = maxi(action_seq, next_move_num + 1)
		_last_db_action_seq = maxi(_last_db_action_seq, action_seq)
		action_log.append(act)
		_broadcast_event("match_action", act)
		_submit_authoritative_move_async(next_move_num, int(act["actor_slot"]), str(raw_action.get("type", "move")), raw_action.duplicate(true))
		return

	act["seq"] = action_seq
	_seen_action_seqs[action_seq] = true
	action_seq += 1
	_last_db_action_seq = maxi(_last_db_action_seq, action_seq)
	action_log.append(act)

	_broadcast_event("match_action", act)

	if transport_mode == "supabase" and SupabaseClient.has_valid_session():
		SupabaseClient.rest_insert("match_actions", {
			"room_code": room_code,
			"seq": int(act["seq"]),
			"actor_slot": int(act["actor_slot"]),
			"actor_user_id": local_user_id,
			"action_type": str(act.get("type", "move")),
			"payload": act,
		}, "return=minimal")

func _submit_authoritative_move_async(expected_move_num: int, actor_slot: int, move_type: String, full_payload: Dictionary) -> void:
	if SupabaseClient == null or not SupabaseClient.has_valid_session() or active_match_id.is_empty():
		return
	var mid := active_match_id
	var res := await SupabaseClient.rest_rpc("submit_authoritative_move", {
		"p_match_id": mid,
		"p_expected_move_number": expected_move_num,
		"p_actor_seat": actor_slot,
		"p_move_type": move_type,
		"p_payload": full_payload,
	})
	if not is_inside_tree() or not is_online_match or active_match_id != mid:
		return
	if not bool(res.get("ok", false)) or not (res.get("data") is Dictionary):
		# Network drop mid-flight (e.g. Wi-Fi <-> 4G switch): trigger immediate server resync!
		_resync_authoritative_match_now(true)
		return
	var d: Dictionary = res["data"]
	if not bool(d.get("ok", false)):
		var err_msg := str(d.get("error", "Coup rejeté par le serveur autoritaire."))
		error_occurred.emit(err_msg)
		_resync_authoritative_match_now(true)
		return
	if d.get("board_state") is Dictionary:
		authoritative_board_state = (d["board_state"] as Dictionary).duplicate(true)
	last_authoritative_move_number = maxi(last_authoritative_move_number, int(d.get("move_number", expected_move_num)))

func submit_emote(em_text: String, expr: String) -> void:
	if not is_online_match:
		return
	_broadcast_event("emote", {
		"slot_index": local_slot_index,
		"text": em_text.left(64),
		"expr": expr,
	})

func mark_online_match_finished() -> void:
	if is_online_match and transport_mode == "supabase" and is_host and not room_code.is_empty():
		if not authoritative_mode:
			SupabaseClient.rest_update("rooms", "code=eq.%s" % room_code.uri_encode(), {"status": "finished"})
	sync_profile_to_cloud()
	is_online_match = false

func is_slot_local_human(slot_idx: int) -> bool:
	if not is_online_match:
		return true
	return slot_idx == local_slot_index

func is_slot_remote_human(slot_idx: int) -> bool:
	if not is_online_match:
		return false
	if slot_idx == local_slot_index:
		return false
	if slot_idx < 0 or slot_idx >= roster.size():
		return false
	return not bool(roster[slot_idx].get("is_bot", false))

func should_local_run_bot(slot_idx: int) -> bool:
	if not is_online_match:
		return true
	if slot_idx < 0 or slot_idx >= roster.size():
		return false
	return is_host and bool(roster[slot_idx].get("is_bot", false))

func get_match_rng_seed() -> int:
	if not is_online_match:
		return 0
	return int(room_settings.get("rng_seed", 0))

func get_match_camp_rotation() -> int:
	if not is_online_match:
		return 0
	if authoritative_mode and not authoritative_board_state.is_empty():
		if authoritative_board_state.has("camp_rotation"):
			return posmod(int(authoritative_board_state["camp_rotation"]), 4)
		var auth_players: Variant = authoritative_board_state.get("players", [])
		if auth_players is Array and not (auth_players as Array).is_empty():
			var p0: Dictionary = (auth_players as Array)[0]
			var sp := Vector2i(int(p0.get("start_x", 4)), int(p0.get("start_y", 0)))
			return BoardLogic.infer_camp_rotation_from_start(sp, str(p0.get("goal_axis", "y")), int(p0.get("goal_val", 8)))
	if room_settings.has("camp_rotation"):
		return posmod(int(room_settings["camp_rotation"]), 4)
	return absi(get_match_rng_seed()) % 4

func get_match_camp_mirror() -> bool:
	if not is_online_match:
		return false
	if authoritative_mode:
		return false
	return bool(room_settings.get("camp_mirror", false))

# ==============================================================================
# CLOUD PROFILE SYNC (SUPABASE PUBLIC.PROFILES)
# ==============================================================================

func sync_profile_to_cloud() -> void:
	if not SupabaseClient.is_configured() or not SupabaseClient.has_valid_session():
		return
	SupabaseClient.sync_cloud_profile({
		"pseudo": GameState.get_player_pseudo().left(24),
		"avatar_index": int(GameState.player_profile.get("avatar_index", 0)),
		"mawa_coins": GameState.get_mawa_coins(),
		"xp": int(GameState.player_profile.get("xp", 0)),
		"trophies": int(GameState.ranked_profile.get("trophies", 120)),
		"equipped_cosmetics": CustomizationCatalog.serialize_loadout(GameState.get_equipped_cosmetics()),
		"saved_looks": GameState.get_saved_looks(),
	})

# ==============================================================================
# GLOBAL ONLINE RANKED MATCHMAKING (SUPABASE PUBLIC.MATCHMAKING_QUEUE)
# ==============================================================================

func start_ranked_matchmaking(target_players: int) -> Dictionary:
	if not SupabaseClient.is_configured():
		return {"ok": false, "needs_config": true, "error": "Configure Supabase pour le Matchmaking Classé En Ligne (ou lance en local vs Bots)."}
	leave_room("", false)
	var auth := await SupabaseClient.ensure_authenticated()
	if not bool(auth.get("ok", false)):
		return auth

	local_user_id = str(auth["user_id"])
	_mm_target_count = clampi(target_players, 2, 4)
	_mm_elapsed = 0.0
	_mm_poll_timer = 0.0
	matchmaking_active = true

	var row := {
		"user_id": local_user_id,
		"pseudo": GameState.get_player_pseudo().left(24),
		"trophies": int(GameState.ranked_profile.get("trophies", 120)),
		"player_count": _mm_target_count,
		"char_index": int(GameState.player_profile.get("avatar_index", 0)),
		"cosmetics": CustomizationCatalog.serialize_loadout(GameState.get_equipped_cosmetics()),
		"assigned_room_code": null,
	}
	var up := await SupabaseClient.rest_upsert("matchmaking_queue", row, "user_id")
	if not bool(up.get("ok", false)):
		matchmaking_active = false
		return {"ok": false, "error": str(up.get("error", "Erreur file matchmaking."))}

	matchmaking_status_changed.emit(true, "Recherche de %d joueurs en ligne..." % _mm_target_count, 1, _mm_target_count)
	return {"ok": true}

func cancel_ranked_matchmaking() -> void:
	if not matchmaking_active:
		return
	matchmaking_active = false
	_mm_busy = false
	if SupabaseClient.is_configured() and SupabaseClient.has_valid_session():
		SupabaseClient.rest_delete("matchmaking_queue", "user_id=eq.%s" % local_user_id.uri_encode())
	matchmaking_status_changed.emit(false, "", 0, _mm_target_count)

func _poll_ranked_matchmaking() -> void:
	if not matchmaking_active:
		return
	_mm_busy = true
	var res := await SupabaseClient.rest_select(
		"matchmaking_queue",
		"player_count=eq.%d&order=joined_at.asc&select=*" % _mm_target_count
	)
	if not matchmaking_active:
		_mm_busy = false
		return
	if not bool(res.get("ok", false)) or not (res.get("data") is Array):
		_mm_busy = false
		return

	var rows: Array = res["data"]
	var waiting: Array[Dictionary] = []
	for item in rows:
		if not (item is Dictionary):
			continue
		var uid := str(item.get("user_id", ""))
		var assigned := str(item.get("assigned_room_code", ""))
		if uid == local_user_id and not assigned.is_empty() and assigned != "null":
			# Another peer created our match room — join it immediately!
			cancel_ranked_matchmaking()
			_mm_busy = false
			var jres := await join_supabase_room(assigned)
			if not bool(jres.get("ok", false)):
				error_occurred.emit(str(jres.get("error", "Erreur jonction match classé.")))
			return
		if assigned.is_empty() or assigned == "null":
			waiting.append(item)

	matchmaking_status_changed.emit(
		true,
		"Matchmaking Classé (%d/%d joueurs trouvés • %ds)" % [mini(waiting.size(), _mm_target_count), _mm_target_count, int(_mm_elapsed)],
		waiting.size(),
		_mm_target_count
	)

	if waiting.size() >= _mm_target_count:
		var group := waiting.slice(0, _mm_target_count)
		# Deterministic host election: lowest user_id in group
		var leader_uid := str(group[0]["user_id"])
		for g in group:
			if str(g["user_id"]) < leader_uid:
				leader_uid = str(g["user_id"])
		if leader_uid == local_user_id:
			matchmaking_active = false
			var cres := await create_supabase_room({
				"player_count": _mm_target_count,
				"arena_id": ArenaCatalog.RANDOM_ID,
				"walls_override": 0,
				"turn_duration": GameState.TURN_DURATION,
				"powers_enabled": true,
				"arena_modifiers_enabled": GameState.arena_modifiers_enabled,
				"game_mode": "ranked",
			})
			if bool(cres.get("ok", false)):
				var new_code := str(cres["code"])
				for g in group:
					var guid := str(g["user_id"])
					if guid != local_user_id:
						await SupabaseClient.rest_update("matchmaking_queue", "user_id=eq.%s" % guid.uri_encode(), {"assigned_room_code": new_code})
				await SupabaseClient.rest_delete("matchmaking_queue", "user_id=eq.%s" % local_user_id.uri_encode())
				matchmaking_status_changed.emit(false, "Match Classé prêt !", _mm_target_count, _mm_target_count)
	_mm_busy = false

# ==============================================================================
# HYBRID RELIABLE POSTGRES SYNC ENGINE (ZERO-DROP FAILOVER FOR LOBBY & MATCH!)
# ==============================================================================

func _sync_host_roster_from_db_now() -> void:
	if transport_mode != "supabase" or not is_in_room or room_code.is_empty():
		return
	if SupabaseClient == null or not SupabaseClient.has_valid_session():
		return
	var poll_code := room_code
	var pc := clampi(int(room_settings.get("player_count", 4)), 2, 4)
	var rp_res: Dictionary
	if authoritative_mode and not active_match_id.is_empty():
		rp_res = await SupabaseClient.rest_select("match_players", "match_id=eq.%s&order=seat_index.asc&select=*" % active_match_id.uri_encode())
	else:
		rp_res = await SupabaseClient.rest_select("room_players", "room_code=eq.%s&order=slot_index.asc&select=*" % poll_code.uri_encode())
	if not is_inside_tree() or not is_in_room or room_code != poll_code:
		return
	if not bool(rp_res.get("ok", false)) or not (rp_res.get("data") is Array):
		return
	var rows_norm: Array = []
	for item in (rp_res["data"] as Array):
		if item is Dictionary:
			var d := (item as Dictionary).duplicate(true)
			d["slot_index"] = int(d.get("seat_index", d.get("slot_index", 0)))
			rows_norm.append(d)
	_reconcile_roster_from_db_rows(rows_norm, pc)

func _reconcile_roster_from_db_rows(db_rows: Array, pc: int) -> bool:
	var changed := false
	if roster.size() != pc:
		_resize_host_roster(pc)
		changed = true

	var db_by_slot: Dictionary = {}
	for row in db_rows:
		if row is Dictionary:
			var sidx := int((row as Dictionary).get("slot_index", -1))
			if sidx >= 0 and sidx < pc:
				db_by_slot[sidx] = row

	for i in range(pc):
		if i == local_slot_index:
			continue
		if db_by_slot.has(i):
			var d: Dictionary = db_by_slot[i]
			var new_uid := str(d.get("user_id", "")) if d.get("user_id") != null else ""
			var old_uid := str(roster[i].get("user_id", ""))
			var new_pseudo := str(d.get("pseudo", "Joueur %d" % (i + 1)))
			var new_ready := bool(d.get("is_ready", true))
			var new_bot := bool(d.get("is_bot", false))
			var new_ci := posmod(int(d.get("char_index", i)), GameState.CHARACTERS.size())
			if old_uid != new_uid or str(roster[i].get("pseudo", "")) != new_pseudo or bool(roster[i].get("is_ready", false)) != new_ready or bool(roster[i].get("is_bot", false)) != new_bot or int(roster[i].get("char_index", -1)) != new_ci:
				if old_uid.is_empty() and not new_uid.is_empty() and not new_bot:
					chat_received.emit("Système", "%s a rejoint le salon !" % new_pseudo, -1, true)
				roster[i] = {
					"slot_index": i,
					"user_id": new_uid,
					"pseudo": new_pseudo,
					"char_index": new_ci,
					"cosmetics": d.get("cosmetics", {}) if d.get("cosmetics") is Dictionary else {},
					"is_ready": new_ready,
					"is_bot": new_bot,
					"connected": bool(d.get("connected", true)),
					"peer_id": 0,
				}
				changed = true
		elif not str(roster[i].get("user_id", "")).is_empty():
			var gone := str(roster[i].get("pseudo", "Joueur"))
			roster[i] = _make_empty_slot(i)
			chat_received.emit("Système", "%s a quitté le salon." % gone, -1, true)
			changed = true
	return changed

func _poll_supabase_lobby_state() -> void:
	if _db_sync_busy or transport_mode != "supabase" or not is_in_room or is_online_match:
		return
	if SupabaseClient == null or not SupabaseClient.has_valid_session():
		return
	_db_sync_busy = true
	var poll_code := room_code
	var status := "waiting"
	var pc := clampi(int(room_settings.get("player_count", 4)), 2, 4)
	var changed := false

	# Guests read `rooms` for settings changes & match_start catch-up;
	# Host already owns `rooms` so skip redundant roundtrip for 2x faster guest detection!
	if not is_host:
		if authoritative_mode and not active_match_id.is_empty():
			var m_res := await SupabaseClient.rest_select("matches", "id=eq.%s&select=*" % active_match_id.uri_encode())
			if not is_inside_tree() or not is_in_room or room_code != poll_code or is_online_match:
				_db_sync_busy = false
				return
			if not bool(m_res.get("ok", false)) or not (m_res.get("data") is Array):
				_db_sync_busy = false
				return
			var m_arr: Array = m_res["data"]
			if m_arr.is_empty():
				_db_sync_busy = false
				leave_room("L'hôte a fermé le salon.", true)
				return
			var m_row: Dictionary = m_arr[0]
			status = str(m_row.get("status", "waiting"))
			pc = clampi(int(m_row.get("player_count", 4)), 2, 4)
			var mode_s := str(m_row.get("mode", "4p"))
			var new_tm_v2 := mode_s if mode_s in ["2v2_cross", "2v2_camp"] else "ffa"
			if int(room_settings.get("player_count", 4)) != pc or str(room_settings.get("team_mode", "ffa")) != new_tm_v2 or str(room_settings.get("arena_id", "")) != str(m_row.get("theme_id", "")):
				changed = true
			room_settings["player_count"] = pc
			room_settings["arena_id"] = str(m_row.get("theme_id", room_settings.get("arena_id", "ciel_eternel")))
			room_settings["walls_override"] = int(m_row.get("walls_per_player", 0))
			room_settings["turn_duration"] = float(m_row.get("turn_duration", 12.0))
			room_settings["powers_enabled"] = bool(m_row.get("powers_enabled", true))
			room_settings["arena_modifiers_enabled"] = bool(m_row.get("arena_modifiers_enabled", true))
			room_settings["team_mode"] = new_tm_v2
			room_settings["team_mode_2v2"] = (new_tm_v2 != "ffa") and pc >= 4
			room_settings["rng_seed"] = int(m_row.get("rng_seed", 0))
			if m_row.get("board_state") is Dictionary:
				authoritative_board_state = (m_row["board_state"] as Dictionary).duplicate(true)
		else:
			var r_res := await SupabaseClient.rest_select("rooms", "code=eq.%s&select=*" % poll_code.uri_encode())
			if not is_inside_tree() or not is_in_room or room_code != poll_code or is_online_match:
				_db_sync_busy = false
				return
			if not bool(r_res.get("ok", false)) or not (r_res.get("data") is Array):
				_db_sync_busy = false
				return
			var r_arr: Array = r_res["data"]
			if r_arr.is_empty():
				_db_sync_busy = false
				leave_room("L'hôte a fermé le salon.", true)
				return
			var room_row: Dictionary = r_arr[0]
			status = str(room_row.get("status", "waiting"))
			pc = clampi(int(room_row.get("player_count", 4)), 2, 4)
			var new_tm := str(room_row.get("team_mode", "ffa"))
			if int(room_settings.get("player_count", 4)) != pc or str(room_settings.get("team_mode", "ffa")) != new_tm or str(room_settings.get("arena_id", "")) != str(room_row.get("arena_id", "")):
				changed = true
			room_settings["player_count"] = pc
			room_settings["arena_id"] = str(room_row.get("arena_id", room_settings.get("arena_id", "ciel_eternel")))
			room_settings["walls_override"] = int(room_row.get("walls_override", 0))
			room_settings["turn_duration"] = float(room_row.get("turn_duration", 12.0))
			room_settings["powers_enabled"] = bool(room_row.get("powers_enabled", true))
			room_settings["arena_modifiers_enabled"] = bool(room_row.get("arena_modifiers_enabled", true))
			room_settings["team_mode"] = new_tm
			room_settings["team_mode_2v2"] = (new_tm != "ffa") and pc >= 4
			room_settings["rng_seed"] = int(room_row.get("rng_seed", 0))

	var rp_res: Dictionary
	if authoritative_mode and not active_match_id.is_empty():
		rp_res = await SupabaseClient.rest_select("match_players", "match_id=eq.%s&order=seat_index.asc&select=*" % active_match_id.uri_encode())
	else:
		rp_res = await SupabaseClient.rest_select("room_players", "room_code=eq.%s&order=slot_index.asc&select=*" % poll_code.uri_encode())
	if not is_inside_tree() or not is_in_room or room_code != poll_code or is_online_match:
		_db_sync_busy = false
		return
	var raw_db_rows: Array = rp_res.get("data", []) if (bool(rp_res.get("ok", false)) and rp_res.get("data") is Array) else []
	var db_rows: Array = []
	for r_item in raw_db_rows:
		if r_item is Dictionary:
			var rd_copy := (r_item as Dictionary).duplicate(true)
			rd_copy["slot_index"] = int(rd_copy.get("seat_index", rd_copy.get("slot_index", 0)))
			db_rows.append(rd_copy)

	if _reconcile_roster_from_db_rows(db_rows, pc):
		changed = true

	if changed:
		room_updated.emit()

	# Guaranteed Match Start Catch-Up for Guests (even if WS match_start frame was dropped!)
	if not is_host and status == "playing" and not is_online_match:
		action_seq = 0
		_last_db_action_seq = 0
		_seen_action_seqs.clear()
		action_log.clear()
		pending_replay_actions.clear()
		is_online_match = true
		apply_roster_to_gamestate(roster, room_settings)
		match_started.emit(room_settings.duplicate(true), roster.duplicate(true))
	elif not is_host and status == "finished":
		leave_room("Ce salon est terminé.", true)

	_db_sync_busy = false

func _poll_supabase_match_actions() -> void:
	if _db_sync_busy or transport_mode != "supabase" or not is_in_room or not is_online_match:
		return
	if SupabaseClient == null or not SupabaseClient.has_valid_session():
		return
	if authoritative_mode and not active_match_id.is_empty():
		await _resync_authoritative_match_now(false)
		return
	_db_sync_busy = true
	var poll_code := room_code
	var res := await SupabaseClient.rest_select(
		"match_actions",
		"room_code=eq.%s&seq=gte.%d&order=seq.asc&select=seq,actor_slot,actor_user_id,action_type,payload" % [poll_code.uri_encode(), _last_db_action_seq]
	)
	if not is_inside_tree() or not is_online_match or room_code != poll_code:
		_db_sync_busy = false
		return
	if bool(res.get("ok", false)) and res.get("data") is Array:
		for ar in (res["data"] as Array):
			if not (ar is Dictionary):
				continue
			var row: Dictionary = ar
			var seq := int(row.get("seq", -1))
			if seq < 0:
				continue
			_last_db_action_seq = maxi(_last_db_action_seq, seq + 1)
			action_seq = maxi(action_seq, seq + 1)
			if _seen_action_seqs.has(seq):
				continue
			_seen_action_seqs[seq] = true
			if str(row.get("actor_user_id", "")) == local_user_id:
				continue
			var act: Dictionary = (row.get("payload", {}) as Dictionary).duplicate(true) if row.get("payload") is Dictionary else {}
			act["seq"] = seq
			act["actor_slot"] = int(row.get("actor_slot", act.get("actor_slot", 0)))
			act["type"] = str(row.get("action_type", act.get("type", "")))
			action_log.append(act)
			remote_action_received.emit(act)
	_db_sync_busy = false

func _resync_authoritative_match_now(force_snapshot_emit: bool = false) -> void:
	if _db_sync_busy or transport_mode != "supabase" or not is_online_match or active_match_id.is_empty():
		return
	if SupabaseClient == null or not SupabaseClient.has_valid_session():
		return
	_db_sync_busy = true
	var mid := active_match_id
	var res := await SupabaseClient.rest_rpc("get_authoritative_match_resync", {
		"p_match_id": mid,
		"p_since_move_number": last_authoritative_move_number,
	})
	if not is_inside_tree() or not is_online_match or active_match_id != mid:
		_db_sync_busy = false
		return
	if bool(res.get("ok", false)) and res.get("data") is Dictionary:
		var d: Dictionary = res["data"]
		if bool(d.get("ok", false)):
			var delta_arr: Array = d.get("delta_moves", []) if d.get("delta_moves") is Array else []
			var delivered_any := false
			for mv_v in delta_arr:
				if not (mv_v is Dictionary):
					continue
				var mv: Dictionary = mv_v
				var mnum := int(mv.get("move_number", -1))
				if mnum <= 0:
					continue
				last_authoritative_move_number = maxi(last_authoritative_move_number, mnum)
				action_seq = maxi(action_seq, mnum + 1)
				if _seen_action_seqs.has(mnum):
					continue
				_seen_action_seqs[mnum] = true
				var act: Dictionary = (mv.get("payload", {}) as Dictionary).duplicate(true) if mv.get("payload") is Dictionary else {}
				act["seq"] = mnum
				act["actor_slot"] = int(mv.get("seat_index", act.get("actor_slot", 0)))
				act["type"] = str(mv.get("move_type", act.get("type", "")))
				action_log.append(act)
				delivered_any = true
				remote_action_received.emit(act)
			if d.get("board_state") is Dictionary:
				authoritative_board_state = (d["board_state"] as Dictionary).duplicate(true)
				if force_snapshot_emit and not delivered_any:
					authoritative_state_resynced.emit(authoritative_board_state, int(d.get("current_turn", 0)))
	_db_sync_busy = false

# ==============================================================================
# INTERNAL TRANSPORT DISPATCH & EVENT HANDLING
# ==============================================================================

func _broadcast_event(event_name: String, payload: Dictionary) -> void:
	if transport_mode == "supabase":
		SupabaseClient.send_broadcast(get_room_channel_name(), event_name, payload)
	elif transport_mode == "lan":
		_lan.send_event(event_name, payload)

func _broadcast_roster_snapshot() -> void:
	var clean: Array[Dictionary] = []
	for r in roster:
		clean.append(_strip_internal_slot_fields(r))
	_broadcast_event("roster_snapshot", {
		"settings": room_settings.duplicate(true),
		"roster": clean,
	})

func _on_supa_rt_connected() -> void:
	if transport_mode == "supabase" and is_in_room:
		_set_conn_state(ConnState.CONNECTED, "En ligne (%s)" % room_code)
		request_immediate_resync()

func _on_supa_rt_disconnected(_reason: String) -> void:
	if transport_mode == "supabase" and is_in_room:
		_set_conn_state(ConnState.RECONNECTING, "Reconnexion au serveur...")

func _on_supa_channel_joined(_topic: String) -> void:
	if transport_mode != "supabase" or not is_in_room:
		return
	_set_conn_state(ConnState.CONNECTED, "Salon %s connecté" % room_code)
	if not is_host and local_slot_index >= 0 and local_slot_index < roster.size():
		_broadcast_event("player_joined", {
			"slot": _strip_internal_slot_fields(roster[local_slot_index]),
		})

func _on_supa_channel_error(_topic: String, reason: String) -> void:
	if transport_mode == "supabase" and is_in_room:
		error_occurred.emit("Canal temps réel : %s" % reason)

func _on_supa_presence(_topic: String, online_keys: Array[String], _state_map: Dictionary) -> void:
	if transport_mode != "supabase" or not is_in_room:
		return
	var changed := false
	for i in range(roster.size()):
		var r: Dictionary = roster[i]
		var uid := str(r.get("user_id", ""))
		if uid.is_empty() or bool(r.get("is_bot", false)) or uid == local_user_id:
			continue
		var now_online := online_keys.has(uid)
		var was_online := bool(r.get("connected", true))
		if now_online != was_online:
			r["connected"] = now_online
			changed = true
			if now_online:
				_disconnect_timers.erase(i)
				_disconnect_last_sec.erase(i)
				slot_connection_changed.emit(i, true, 0)
			elif is_online_match:
				_disconnect_timers[i] = DISCONNECT_GRACE_SEC
				_disconnect_last_sec[i] = int(DISCONNECT_GRACE_SEC)
				slot_connection_changed.emit(i, false, int(DISCONNECT_GRACE_SEC))
	if changed:
		room_updated.emit()

func _on_supa_broadcast(_topic: String, event_name: String, payload: Dictionary) -> void:
	if transport_mode != "supabase" or not is_in_room:
		return
	_handle_room_event(event_name, payload, -1)

# --- LAN TRANSPORT CALLBACKS ---

func _on_lan_connected_to_host() -> void:
	if not _lan_join_waiting:
		return
	var me := _make_local_player_entry(-1)
	_lan.send_event("lan_join_req", {
		"code": _pending_lan_join_code,
		"user_id": local_user_id,
		"pseudo": me["pseudo"],
		"char_index": me["char_index"],
		"cosmetics": me["cosmetics"],
	})

func _on_lan_disconnected_from_host(reason: String) -> void:
	if _lan_join_waiting:
		_lan_join_result = {"ok": false, "error": "Connexion LAN fermée : %s" % reason}
		_lan_join_waiting = false
		return
	if transport_mode == "lan" and is_in_room:
		leave_room("L'hôte LAN a fermé le salon (%s)." % reason, true)

func _on_lan_peer_connected(_peer_id: int) -> void:
	pass

func _on_lan_peer_disconnected(peer_id: int) -> void:
	if transport_mode != "lan" or not is_host or not is_in_room:
		return
	for i in range(roster.size()):
		var r: Dictionary = roster[i]
		if int(r.get("peer_id", -1)) == peer_id:
			var lost_pseudo := str(r.get("pseudo", "Joueur"))
			if is_online_match:
				r["connected"] = false
				_disconnect_timers[i] = DISCONNECT_GRACE_SEC
				_disconnect_last_sec[i] = int(DISCONNECT_GRACE_SEC)
				slot_connection_changed.emit(i, false, int(DISCONNECT_GRACE_SEC))
				_broadcast_event("slot_disconnected", {"slot_index": i, "pseudo": lost_pseudo})
			else:
				roster[i] = _make_empty_slot(i)
				chat_received.emit("Système", "%s a quitté le salon." % lost_pseudo, -1, true)
				_broadcast_roster_snapshot()
			room_updated.emit()
			break

func _on_lan_event_received(event_name: String, payload: Dictionary, sender_peer_id: int) -> void:
	# 1. Host handling LAN join handshake
	if event_name == "lan_join_req" and is_host and transport_mode == "lan":
		var req_code := str(payload.get("code", "")).to_upper()
		if req_code != "LAN" and req_code != room_code:
			_lan.send_event("lan_join_ack", {"ok": false, "error": "Code salon incorrect (attendu : %s)." % room_code}, sender_peer_id)
			return
		if is_online_match:
			_lan.send_event("lan_join_ack", {"ok": false, "error": "La partie LAN est déjà lancée !"}, sender_peer_id)
			return
		var pc := clampi(int(room_settings.get("player_count", 4)), 2, 4)
		var free_slot := -1
		for i in range(1, pc):
			if str(roster[i].get("user_id", "")).is_empty():
				free_slot = i
				break
		if free_slot < 0:
			_lan.send_event("lan_join_ack", {"ok": false, "error": "Salon LAN complet (%d/%d)." % [pc, pc]}, sender_peer_id)
			return
		var new_entry := {
			"slot_index": free_slot,
			"user_id": str(payload.get("user_id", "lan_%d" % sender_peer_id)),
			"pseudo": str(payload.get("pseudo", "Joueur %d" % (free_slot + 1))).left(24),
			"char_index": posmod(int(payload.get("char_index", free_slot)), GameState.CHARACTERS.size()),
			"cosmetics": payload.get("cosmetics", {}) if payload.get("cosmetics") is Dictionary else {},
			"is_ready": true,
			"is_bot": false,
			"connected": true,
			"peer_id": sender_peer_id,
		}
		roster[free_slot] = new_entry
		var clean: Array[Dictionary] = []
		for r in roster:
			clean.append(_strip_internal_slot_fields(r))
		_lan.send_event("lan_join_ack", {
			"ok": true,
			"room_code": room_code,
			"slot_index": free_slot,
			"settings": room_settings.duplicate(true),
			"roster": clean,
		}, sender_peer_id)
		_broadcast_roster_snapshot()
		chat_received.emit("Système", "%s a rejoint le salon LAN !" % new_entry["pseudo"], -1, true)
		_broadcast_event("chat", {"sender": "Système", "text": "%s a rejoint le salon LAN !" % new_entry["pseudo"], "slot_index": -1, "is_system": true})
		room_updated.emit()
		return

	# 2. Guest receiving LAN join response
	if event_name == "lan_join_ack" and _lan_join_waiting:
		if not bool(payload.get("ok", false)):
			_lan_join_result = {"ok": false, "error": str(payload.get("error", "Rejeté par l'hôte."))}
			_lan_join_waiting = false
			return
		transport_mode = "lan"
		is_in_room = true
		is_online_match = false
		is_host = false
		room_code = str(payload.get("room_code", _pending_lan_join_code))
		local_slot_index = int(payload.get("slot_index", 1))
		room_settings = (payload.get("settings", {}) as Dictionary).duplicate(true)
		roster.clear()
		var raw_r: Array = payload.get("roster", [])
		for item in raw_r:
			if item is Dictionary:
				roster.append((item as Dictionary).duplicate(true))
		GameState.salon_room_code = room_code
		_set_conn_state(ConnState.CONNECTED, "Salon LAN %s rejoint" % room_code)
		_lan_join_result = {"ok": true, "code": room_code, "slot_index": local_slot_index}
		_lan_join_waiting = false
		room_joined.emit(room_code, false)
		room_updated.emit()
		return

	_handle_room_event(event_name, payload, sender_peer_id)

# --- UNIFIED PROTOCOL EVENT HANDLER (SUPABASE + LAN) ---

func _handle_room_event(event_name: String, payload: Dictionary, _sender_peer_id: int) -> void:
	match event_name:
		"player_joined":
			var s: Variant = payload.get("slot", {})
			if s is Dictionary:
				var sd: Dictionary = s
				var sidx := int(sd.get("slot_index", -1))
				if sidx >= 0 and sidx < roster.size():
					roster[sidx] = sd.duplicate(true)
					roster[sidx]["connected"] = true
					chat_received.emit("Système", "%s a rejoint le salon !" % str(sd.get("pseudo", "Joueur")), -1, true)
					if is_host:
						_broadcast_roster_snapshot()
					room_updated.emit()
		"slot_update":
			var s: Variant = payload.get("slot", {})
			if s is Dictionary:
				var sd: Dictionary = s
				var sidx := int(sd.get("slot_index", -1))
				if sidx >= 0 and sidx < roster.size():
					var keep_pid := int(roster[sidx].get("peer_id", -1))
					roster[sidx] = sd.duplicate(true)
					if keep_pid >= 0:
						roster[sidx]["peer_id"] = keep_pid
					if is_host and transport_mode == "lan":
						_broadcast_roster_snapshot()
					room_updated.emit()
		"player_left":
			var sidx := int(payload.get("slot_index", -1))
			if sidx >= 0 and sidx < roster.size():
				var gone_name := str(roster[sidx].get("pseudo", "Joueur"))
				if is_online_match:
					roster[sidx]["connected"] = false
					_trigger_slot_bot_takeover(sidx)
				else:
					roster[sidx] = _make_empty_slot(sidx)
					chat_received.emit("Système", "%s a quitté le salon." % gone_name, -1, true)
					if is_host:
						_broadcast_roster_snapshot()
				room_updated.emit()
		"roster_snapshot":
			if not is_host:
				if payload.get("settings") is Dictionary:
					room_settings = (payload["settings"] as Dictionary).duplicate(true)
				if payload.get("roster") is Array:
					roster.clear()
					for item in (payload["roster"] as Array):
						if item is Dictionary:
							roster.append((item as Dictionary).duplicate(true))
				room_updated.emit()
		"chat":
			chat_received.emit(
				str(payload.get("sender", "Joueur")),
				str(payload.get("text", "")),
				int(payload.get("slot_index", -1)),
				bool(payload.get("is_system", false))
			)
		"match_start":
			if not is_host and not is_online_match:
				if payload.get("settings") is Dictionary:
					room_settings = (payload["settings"] as Dictionary).duplicate(true)
				var r_arr: Array = payload.get("roster", []) if payload.get("roster") is Array else []
				roster.clear()
				for item in r_arr:
					if item is Dictionary:
						roster.append((item as Dictionary).duplicate(true))
				action_seq = 0
				_last_db_action_seq = 0
				_seen_action_seqs.clear()
				action_log.clear()
				pending_replay_actions.clear()
				is_online_match = true
				apply_roster_to_gamestate(roster, room_settings)
				match_started.emit(room_settings.duplicate(true), roster.duplicate(true))
		"match_action":
			var seq := int(payload.get("seq", action_seq))
			if _seen_action_seqs.has(seq):
				return
			_seen_action_seqs[seq] = true
			action_seq = maxi(action_seq, seq + 1)
			_last_db_action_seq = maxi(_last_db_action_seq, seq + 1)
			action_log.append(payload.duplicate(true))
			remote_action_received.emit(payload.duplicate(true))
		"emote":
			remote_emote_received.emit(
				int(payload.get("slot_index", 0)),
				str(payload.get("text", "")),
				str(payload.get("expr", "happy"))
			)
		"slot_disconnected":
			var ds := int(payload.get("slot_index", -1))
			if ds >= 0 and ds < roster.size():
				roster[ds]["connected"] = false
				slot_connection_changed.emit(ds, false, int(DISCONNECT_GRACE_SEC))
		"slot_bot_takeover":
			var ts := int(payload.get("slot_index", -1))
			if ts >= 0 and ts < roster.size():
				roster[ts]["is_bot"] = true
				roster[ts]["connected"] = false
				slot_bot_takeover.emit(ts, str(roster[ts].get("pseudo", "Joueur")))

func _trigger_slot_bot_takeover(slot_idx: int) -> void:
	if slot_idx < 0 or slot_idx >= roster.size():
		return
	if bool(roster[slot_idx].get("is_bot", false)):
		return
	roster[slot_idx]["is_bot"] = true
	roster[slot_idx]["connected"] = false
	var pseudo := str(roster[slot_idx].get("pseudo", "Joueur"))
	if is_host:
		_broadcast_event("slot_bot_takeover", {"slot_index": slot_idx, "pseudo": pseudo})
	slot_bot_takeover.emit(slot_idx, pseudo)

# ==============================================================================
# ROSTER & DATA HELPERS
# ==============================================================================

func _make_local_player_entry(slot_idx: int) -> Dictionary:
	return {
		"slot_index": slot_idx,
		"user_id": local_user_id,
		"pseudo": GameState.get_player_pseudo().left(24),
		"char_index": int(GameState.player_profile.get("avatar_index", 0)),
		"cosmetics": CustomizationCatalog.serialize_loadout(GameState.get_equipped_cosmetics()),
		"is_ready": true,
		"is_bot": false,
		"connected": true,
		"peer_id": 0,
	}

func _make_empty_slot(slot_idx: int) -> Dictionary:
	var ci := posmod(slot_idx, GameState.CHARACTERS.size())
	var ch := GameState.get_character(ci)
	return {
		"slot_index": slot_idx,
		"user_id": "",
		"pseudo": "Place libre...",
		"char_index": ci,
		"cosmetics": CustomizationCatalog.serialize_loadout(GameState.get_default_outfit_for_char(str(ch["char_id"]))),
		"is_ready": false,
		"is_bot": false,
		"connected": false,
		"peer_id": -1,
	}

func _init_host_roster(pc: int, host_entry: Dictionary) -> void:
	roster.clear()
	roster.append(host_entry)
	for i in range(1, pc):
		roster.append(_make_empty_slot(i))

func _resize_host_roster(pc: int) -> void:
	while roster.size() < pc:
		roster.append(_make_empty_slot(roster.size()))
	while roster.size() > pc:
		roster.pop_back()

func _rebuild_roster_from_db(db_rows: Array, pc: int, local_entry: Dictionary) -> void:
	roster.clear()
	for i in range(pc):
		roster.append(_make_empty_slot(i))
	for row in db_rows:
		if not (row is Dictionary):
			continue
		var sidx := int(row.get("slot_index", -1))
		if sidx >= 0 and sidx < pc:
			roster[sidx] = {
				"slot_index": sidx,
				"user_id": str(row.get("user_id", "")),
				"pseudo": str(row.get("pseudo", "Joueur %d" % (sidx + 1))),
				"char_index": posmod(int(row.get("char_index", sidx)), GameState.CHARACTERS.size()),
				"cosmetics": row.get("cosmetics", {}) if row.get("cosmetics") is Dictionary else {},
				"is_ready": bool(row.get("is_ready", false)),
				"is_bot": bool(row.get("is_bot", false)),
				"connected": bool(row.get("connected", true)),
				"peer_id": -1,
			}
	var lidx := int(local_entry["slot_index"])
	if lidx >= 0 and lidx < pc:
		roster[lidx] = local_entry

func _roster_entry_to_db(code: String, entry: Dictionary) -> Dictionary:
	return {
		"room_code": code,
		"slot_index": int(entry["slot_index"]),
		"user_id": entry["user_id"] if not str(entry.get("user_id", "")).is_empty() else null,
		"pseudo": str(entry.get("pseudo", "Joueur")).left(24),
		"char_index": int(entry.get("char_index", 0)),
		"cosmetics": entry.get("cosmetics", {}),
		"is_ready": bool(entry.get("is_ready", false)),
		"is_bot": bool(entry.get("is_bot", false)),
		"connected": true,
	}

func _strip_internal_slot_fields(entry: Dictionary) -> Dictionary:
	var d := entry.duplicate(true)
	d.erase("peer_id")
	return d

func _default_bot_name(slot_idx: int) -> String:
	var names := ["NinjaAlex", "GameMaster", "BananaQueen"]
	return names[posmod(slot_idx - 1, names.size())]

func _generate_code() -> String:
	const CHARS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var out := ""
	for _i in range(6):
		out += CHARS[rng.randi() % CHARS.length()]
	return out
