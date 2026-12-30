extends Node

# ==============================================================================
# MAWA RIVALS — NATIVE GODOT 4.5.2 SUPABASE CLIENT (AUTH + REST + REALTIME WS)
# - Zero hardcoded secrets or service_role keys!
# - Admin-provisioned config ONLY: loads URL + Publishable Key from
#   res://config/supabase_config.json (generated via ADMIN_CONFIGURER_CLES.bat),
#   local admin .env (public keys only), or OS ENV (MAWA_SUPABASE_URL / KEY).
# - Supports real Player Accounts (Email + Password) AND Guest Device JWTs for
#   strict RLS across rooms, profiles & Phoenix Realtime WebSocket channels.
# ==============================================================================

signal config_changed
signal auth_state_changed
signal realtime_connected
signal realtime_disconnected(reason: String)
signal channel_joined(topic: String)
signal channel_error(topic: String, reason: String)
signal broadcast_received(topic: String, event_name: String, payload: Dictionary)
signal presence_updated(topic: String, online_keys: Array[String], state_map: Dictionary)

const CONFIG_RES_PATH := "res://config/supabase_config.json"
const ADMIN_ENV_PATH := "res://.env"
const SESSION_USER_PATH := "user://supabase_session.json"

const HEARTBEAT_INTERVAL_SEC := 25.0
const RECONNECT_BASE_SEC := 1.2
const RECONNECT_MAX_SEC := 16.0

var project_url: String = ""
var publishable_key: String = ""

# Authenticated session (Player Account or Auto-Confirmed Guest Device JWT)
var access_token: String = ""
var refresh_token: String = ""
var user_id: String = ""
var token_expires_at: int = 0
var account_email: String = ""
var is_registered_account: bool = false
var _guest_email: String = ""
var _guest_password: String = ""
var _auth_in_progress: bool = false

# Phoenix Realtime WebSocket state
var _ws: WebSocketPeer = null
var _ws_connected: bool = false
var _ws_connecting: bool = false
var _ws_wanted: bool = false
var _heartbeat_timer: float = 0.0
var _reconnect_timer: float = 0.0
var _reconnect_attempt: int = 0
var _ref_counter: int = 0
var _joined_channels: Dictionary = {} # topic -> {join_ref, presence_key, presence_meta, joined, presence_state}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_config()
	_load_session()
	var ps := get_node_or_null("/root/PlatformService")
	if ps != null:
		if ps.has_signal("app_resumed"):
			ps.connect("app_resumed", _on_platform_app_resumed)
		if ps.has_signal("network_online_changed"):
			ps.connect("network_online_changed", _on_platform_network_changed)

func _on_platform_app_resumed(_paused_duration_sec: float) -> void:
	if not is_configured():
		return
	if _ws_wanted:
		force_reconnect_realtime_now()

func _on_platform_network_changed(online: bool) -> void:
	if online and is_configured() and _ws_wanted:
		force_reconnect_realtime_now()

func force_reconnect_realtime_now() -> void:
	if not is_configured() or not _ws_wanted:
		return
	_reconnect_attempt = 0
	_reconnect_timer = 0.0
	if _ws != null:
		var st := _ws.get_ready_state()
		if st != WebSocketPeer.STATE_OPEN:
			_ws.close(1000, "mobile_resume_reconnect")
			_ws = null
			_ws_connected = false
			_ws_connecting = false
	if not _ws_connected and not _ws_connecting:
		connect_realtime()

func _exit_tree() -> void:
	disconnect_realtime()

func _process(delta: float) -> void:
	if _ws != null:
		_ws.poll()
		var st := _ws.get_ready_state()
		if st == WebSocketPeer.STATE_OPEN:
			if not _ws_connected:
				_ws_connected = true
				_ws_connecting = false
				_reconnect_attempt = 0
				_heartbeat_timer = 0.0
				realtime_connected.emit()
				_rejoin_all_channels()
			while _ws.get_available_packet_count() > 0:
				var pkt := _ws.get_packet()
				var txt := pkt.get_string_from_utf8()
				if not txt.is_empty():
					_handle_ws_frame(txt)
			_heartbeat_timer += delta
			if _heartbeat_timer >= HEARTBEAT_INTERVAL_SEC:
				_heartbeat_timer = 0.0
				_send_ws_json({
					"topic": "phoenix",
					"event": "heartbeat",
					"payload": {},
					"ref": _next_ref(),
				})
		elif st == WebSocketPeer.STATE_CLOSED:
			var close_code := _ws.get_close_code()
			var close_reason := _ws.get_close_reason()
			var was_conn := _ws_connected or _ws_connecting
			_ws = null
			_ws_connected = false
			_ws_connecting = false
			for topic in _joined_channels:
				_joined_channels[topic]["joined"] = false
			if was_conn:
				realtime_disconnected.emit("code %d %s" % [close_code, close_reason])
			if _ws_wanted:
				_schedule_reconnect()
	elif _ws_wanted and _reconnect_timer > 0.0:
		_reconnect_timer -= delta
		if _reconnect_timer <= 0.0:
			connect_realtime()

# ==============================================================================
# ADMIN-PROVISIONED CONFIGURATION (ZERO PLAYER SERVER CONFIG / ZERO SECRETS)
# ==============================================================================

func _read_admin_dotenv_public_keys() -> Dictionary:
	# Local PC dev convenience: reads ONLY the 2 public client keys from .env,
	# strictly ignoring service_role / db_password / all other admin secrets!
	if not FileAccess.file_exists(ADMIN_ENV_PATH):
		return {}
	var f := FileAccess.open(ADMIN_ENV_PATH, FileAccess.READ)
	if f == null:
		return {}
	var out := {}
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line.is_empty() or line.begins_with("#") or not ("=" in line):
			continue
		var eq := line.find("=")
		var k := line.left(eq).strip_edges()
		var v := line.substr(eq + 1).strip_edges().trim_prefix("\"").trim_suffix("\"").trim_prefix("'").trim_suffix("'")
		if k == "MAWA_SUPABASE_URL":
			out["url"] = _normalize_url(v)
		elif k == "MAWA_SUPABASE_PUBLISHABLE_KEY":
			out["publishable_key"] = v
	f.close()
	return out

func load_config() -> void:
	project_url = ""
	publishable_key = ""
	# 1. Admin-generated build config (res://config/supabase_config.json, gitignored)
	if FileAccess.file_exists(CONFIG_RES_PATH):
		var parsed := _read_json_file(CONFIG_RES_PATH)
		if not parsed.is_empty():
			project_url = _normalize_url(str(parsed.get("url", "")))
			publishable_key = str(parsed.get("publishable_key", parsed.get("anon_key", ""))).strip_edges()
	# 2. Local admin .env (ONLY reads MAWA_SUPABASE_URL & MAWA_SUPABASE_PUBLISHABLE_KEY)
	if project_url.is_empty() or publishable_key.is_empty():
		var env_d := _read_admin_dotenv_public_keys()
		if project_url.is_empty():
			project_url = str(env_d.get("url", ""))
		if publishable_key.is_empty():
			publishable_key = str(env_d.get("publishable_key", ""))
	# 3. OS Environment variables (CI / production builds)
	if project_url.is_empty():
		project_url = _normalize_url(OS.get_environment("MAWA_SUPABASE_URL"))
	if publishable_key.is_empty():
		publishable_key = OS.get_environment("MAWA_SUPABASE_PUBLISHABLE_KEY").strip_edges()
	# Hard security guard: NEVER allow a secret/service_role key in the game client!
	if is_key_forbidden(publishable_key):
		push_error("SECURITY BLOCK: Refusing secret/service_role key in client build!")
		publishable_key = ""

func is_configured() -> bool:
	return not project_url.is_empty() and not publishable_key.is_empty() and project_url.begins_with("https://") and not is_key_forbidden(publishable_key)

func is_key_forbidden(raw_key: String) -> bool:
	var trimmed := raw_key.strip_edges()
	var low := trimmed.to_lower()
	if low.begins_with("sb_secret_") or ("service_role" in low):
		return true
	# Also inspect legacy JWT payload (header.payload.signature) to reject service_role JWTs!
	var parts := trimmed.split(".")
	if parts.size() == 3 and parts[0].begins_with("eyJ"):
		var b64 := parts[1].replace("-", "+").replace("_", "/")
		while b64.length() % 4 != 0:
			b64 += "="
		var raw_bytes := Marshalls.base64_to_raw(b64)
		var decoded := raw_bytes.get_string_from_utf8().to_lower()
		if "service_role" in decoded:
			return true
	return false

func _normalize_url(raw: String) -> String:
	var u := raw.strip_edges()
	while u.ends_with("/"):
		u = u.left(u.length() - 1)
	return u

func _read_json_file(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	return parsed if parsed is Dictionary else {}

# ==============================================================================
# ANONYMOUS AUTHENTICATION (REAL auth.uid() JWT FOR STRICT RLS)
# ==============================================================================

func has_valid_session() -> bool:
	if access_token.is_empty() or user_id.is_empty():
		return false
	var now_unix := int(Time.get_unix_time_from_system())
	return token_expires_at > (now_unix + 45)

func _get_session_path() -> String:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	args.append_array(OS.get_cmdline_args())
	for raw_arg in args:
		var a := str(raw_arg).strip_edges()
		if a.begins_with("--session-slot="):
			var raw_tag := a.substr(15).strip_edges().to_lower()
			var clean := ""
			for i in range(raw_tag.length()):
				var ch := raw_tag.substr(i, 1)
				if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_":
					clean += ch
			if not clean.is_empty():
				return "user://supabase_session_%s.json" % clean
	return SESSION_USER_PATH

func clear_session() -> void:
	access_token = ""
	refresh_token = ""
	user_id = ""
	token_expires_at = 0
	account_email = ""
	is_registered_account = false
	var sp := _get_session_path()
	if FileAccess.file_exists(sp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(sp))

func _load_session() -> void:
	var sp := _get_session_path()
	if not FileAccess.file_exists(sp):
		return
	var d := _read_json_file(sp)
	if str(d.get("project_url", "")) != project_url:
		return
	access_token = str(d.get("access_token", ""))
	refresh_token = str(d.get("refresh_token", ""))
	user_id = str(d.get("user_id", ""))
	token_expires_at = int(d.get("expires_at", 0))
	account_email = str(d.get("account_email", ""))
	is_registered_account = bool(d.get("is_registered_account", false))
	_guest_email = str(d.get("guest_email", ""))
	_guest_password = str(d.get("guest_password", ""))

func _save_session() -> void:
	var f := FileAccess.open(_get_session_path(), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({
			"project_url": project_url,
			"access_token": access_token,
			"refresh_token": refresh_token,
			"user_id": user_id,
			"expires_at": token_expires_at,
			"account_email": account_email,
			"is_registered_account": is_registered_account,
			"guest_email": _guest_email,
			"guest_password": _guest_password,
		}))
		f.close()

func register_account(email: String, password: String, pseudo: String) -> Dictionary:
	if not is_configured():
		return {"ok": false, "error": "Serveurs en ligne temporairement indisponibles."}
	var res := await _http_json(
		HTTPClient.METHOD_POST,
		project_url + "/auth/v1/signup",
		{"email": email.strip_edges().to_lower(), "password": password, "data": {"pseudo": pseudo.strip_edges().left(24)}},
		false
	)
	if not bool(res.get("ok", false)):
		var err := str(res.get("error", "Impossible de créer le compte."))
		if "already registered" in err.to_lower():
			err = "Un compte existe déjà avec cet e-mail. Utilise « Se connecter » !"
		return {"ok": false, "error": err}
	if not _apply_auth_response(res.get("data", {})):
		return {"ok": false, "error": "Compte créé ! Vérifie ta boîte e-mail puis connecte-toi."}
	account_email = email.strip_edges().to_lower()
	is_registered_account = true
	_save_session()
	_push_updated_token_to_channels()
	auth_state_changed.emit()
	return {"ok": true, "user_id": user_id, "email": account_email}

func sign_in_account(email: String, password: String) -> Dictionary:
	if not is_configured():
		return {"ok": false, "error": "Serveurs en ligne temporairement indisponibles."}
	var res := await _http_json(
		HTTPClient.METHOD_POST,
		project_url + "/auth/v1/token?grant_type=password",
		{"email": email.strip_edges().to_lower(), "password": password},
		false
	)
	if not bool(res.get("ok", false)) or not _apply_auth_response(res.get("data", {})):
		return {"ok": false, "error": "E-mail ou mot de passe incorrect."}
	account_email = email.strip_edges().to_lower()
	is_registered_account = true
	_save_session()
	_push_updated_token_to_channels()
	auth_state_changed.emit()
	return {"ok": true, "user_id": user_id, "email": account_email}

func sign_out_account() -> void:
	clear_session()
	disconnect_realtime()
	auth_state_changed.emit()

func fetch_cloud_profile() -> Dictionary:
	if not is_configured() or user_id.is_empty():
		return {"ok": false, "profile": {}}
	var res := await rest_select("mawa_profiles", "id=eq.%s&limit=1" % user_id.uri_encode())
	if not bool(res.get("ok", false)) or not (res.get("data") is Array):
		return {"ok": false, "profile": {}}
	var arr: Array = res["data"]
	return {"ok": true, "profile": arr[0] if (not arr.is_empty() and arr[0] is Dictionary) else {}}

func _ensure_guest_credentials() -> void:
	if not _guest_email.is_empty() and not _guest_password.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var hex_id := "%08x%08x" % [rng.randi(), rng.randi()]
	var hex_pw := "%08x%08x%08x" % [rng.randi(), rng.randi(), rng.randi()]
	_guest_email = "mawa_%s@mawarivals.app" % hex_id
	_guest_password = "Mw!" + hex_pw

func ensure_authenticated() -> Dictionary:
	if not is_configured():
		push_warning("[MAWA Admin] Configuration backend absente (lance ADMIN_CONFIGURER_CLES.bat).")
		return {"ok": false, "error": "Serveurs en ligne MAWA RIVALS temporairement indisponibles."}
	if has_valid_session():
		return {"ok": true, "user_id": user_id}
	if _auth_in_progress:
		await get_tree().create_timer(0.35).timeout
		if has_valid_session():
			return {"ok": true, "user_id": user_id}

	_auth_in_progress = true
	# 1. Try refreshing existing session token if present
	if not refresh_token.is_empty():
		var ref_res := await _http_json(
			HTTPClient.METHOD_POST,
			project_url + "/auth/v1/token?grant_type=refresh_token",
			{"refresh_token": refresh_token},
			false
		)
		if bool(ref_res.get("ok", false)) and _apply_auth_response(ref_res.get("data", {})):
			_auth_in_progress = false
			_push_updated_token_to_channels()
			return {"ok": true, "user_id": user_id}
		elif is_registered_account:
			is_registered_account = false
			account_email = ""
			auth_state_changed.emit()

	# 2. If this device already has a persisted guest account, sign back in directly
	if not _guest_email.is_empty() and not _guest_password.is_empty():
		var login_res := await _http_json(
			HTTPClient.METHOD_POST,
			project_url + "/auth/v1/token?grant_type=password",
			{"email": _guest_email, "password": _guest_password},
			false
		)
		if bool(login_res.get("ok", false)) and _apply_auth_response(login_res.get("data", {})):
			_auth_in_progress = false
			_push_updated_token_to_channels()
			return {"ok": true, "user_id": user_id}

	# 3. Try native Anonymous Sign-In first (POST /auth/v1/signup {})
	var anon_res := await _http_json(
		HTTPClient.METHOD_POST,
		project_url + "/auth/v1/signup",
		{},
		false
	)
	if bool(anon_res.get("ok", false)) and _apply_auth_response(anon_res.get("data", {})):
		_auth_in_progress = false
		_push_updated_token_to_channels()
		return {"ok": true, "user_id": user_id}

	# 4. Seamless Auto-Confirmed Guest Device Account fallback (works when Anonymous Sign-Ins is OFF & Auto-Confirm is ON!)
	_ensure_guest_credentials()
	var guest_res := await _http_json(
		HTTPClient.METHOD_POST,
		project_url + "/auth/v1/signup",
		{"email": _guest_email, "password": _guest_password},
		false
	)
	if bool(guest_res.get("ok", false)) and _apply_auth_response(guest_res.get("data", {})):
		_auth_in_progress = false
		_push_updated_token_to_channels()
		return {"ok": true, "user_id": user_id}

	_auth_in_progress = false
	var raw_err := str(guest_res.get("error", anon_res.get("error", "Auth failure")))
	push_warning("[MAWA Admin] Echec auth en ligne: %s" % raw_err)
	return {"ok": false, "error": "Connexion au service en ligne impossible. Réessaie dans un instant.", "status": int(guest_res.get("status", 0))}

func sync_cloud_profile(profile_data: Dictionary) -> Dictionary:
	if not is_configured():
		return {"ok": false, "error": "Serveurs en ligne temporairement indisponibles."}
	var auth := await ensure_authenticated()
	if not bool(auth.get("ok", false)):
		return auth
	var pseudo_clean := str(profile_data.get("pseudo", "Joueur")).strip_edges().left(24)
	if pseudo_clean.is_empty():
		pseudo_clean = "Joueur"
	var av_idx := clampi(int(profile_data.get("avatar_index", 0)), 0, 15)
	var colors := ["bleu", "rouge", "vert", "jaune", "noir", "blanc", "orange", "rose"]
	var gs_node := get_node_or_null("/root/GameState")
	var g_step := 0
	var l_lbl := "Bronze 10"
	var s_races := 0
	var s_pts := 0
	var l_crowns := 0
	if gs_node != null and gs_node.has_method("get_league_season_snapshot"):
		var snap: Dictionary = gs_node.get_league_season_snapshot()
		g_step = int(snap.get("global_step", 0))
		l_lbl = str(snap.get("display_name", "Bronze 10"))
		s_races = int(snap.get("races_played", 0))
		s_pts = int(snap.get("points", 0))
		l_crowns = int(snap.get("legend_crowns", 0))
	var row_v2 := {
		"id": user_id,
		"username": pseudo_clean,
		"pseudo": pseudo_clean,
		"avatar": colors[av_idx % colors.size()],
		"avatar_index": av_idx,
		"mawa_coins": maxi(0, int(profile_data.get("mawa_coins", 0))),
		"xp": maxi(0, int(profile_data.get("xp", 0))),
		"trophies": maxi(0, int(profile_data.get("trophies", 120))),
		"global_step": g_step,
		"league_label": l_lbl,
		"season_races": s_races,
		"season_points": s_pts,
		"legend_crowns": l_crowns,
		"equipped_cosmetics": profile_data.get("equipped_cosmetics", {}),
		"saved_looks": profile_data.get("saved_looks", []),
		"hero_mastery": profile_data.get("hero_mastery", {}),
		"daily_spin_date": str(profile_data.get("daily_spin_date", "")),
	}
	var res_v2 := await rest_upsert("mawa_profiles", row_v2, "id")
	if bool(res_v2.get("ok", false)):
		return res_v2
	var row := {
		"id": user_id,
		"pseudo": pseudo_clean,
		"avatar_index": av_idx,
		"mawa_coins": maxi(0, int(profile_data.get("mawa_coins", 0))),
		"xp": maxi(0, int(profile_data.get("xp", 0))),
		"trophies": maxi(0, int(profile_data.get("trophies", 120))),
		"equipped_cosmetics": profile_data.get("equipped_cosmetics", {}),
		"saved_looks": profile_data.get("saved_looks", []),
		"hero_mastery": profile_data.get("hero_mastery", {}),
		"daily_spin_date": str(profile_data.get("daily_spin_date", "")),
	}
	return await rest_upsert("mawa_profiles", row, "id")

func _apply_auth_response(data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	var d: Dictionary = data
	var at := str(d.get("access_token", ""))
	var usr: Variant = d.get("user", {})
	var uid := str((usr as Dictionary).get("id", "")) if usr is Dictionary else ""
	if at.is_empty() or uid.is_empty():
		return false
	access_token = at
	refresh_token = str(d.get("refresh_token", refresh_token))
	user_id = uid
	var exp_at := int(d.get("expires_at", 0))
	if exp_at <= 0:
		exp_at = int(Time.get_unix_time_from_system()) + int(d.get("expires_in", 3600))
	token_expires_at = exp_at
	_save_session()
	return true

func test_connection() -> Dictionary:
	var auth_res := await ensure_authenticated()
	if not bool(auth_res.get("ok", false)):
		return auth_res
	# Check authoritative v2 `matches` table first, then legacy `rooms`
	var m_res := await rest_select("matches", "select=id&limit=1")
	if bool(m_res.get("ok", false)):
		return {"ok": true, "authoritative": true, "user_id": user_id, "message": "Connecté à Supabase ! Moteur Cross-Play Autoritaire v2 actif."}
	var q_res := await rest_select("rooms", "select=code&limit=1")
	if not bool(q_res.get("ok", false)):
		var st := int(q_res.get("status", 0))
		var err := str(q_res.get("error", ""))
		if st == 404 or "relation" in err.to_lower() or "schema cache" in err.to_lower():
			return {
				"ok": false,
				"error": "Auth OK, mais les tables multijoueur sont absentes ! Exécute les migrations SQL dans Supabase SQL Editor.",
			}
		return {"ok": false, "error": "Connexion DB refusée (%d) : %s" % [st, err]}
	return {"ok": true, "authoritative": false, "user_id": user_id, "message": "Connecté à Supabase ! (Astuce : exécute la migration 20261228 pour activer l'autorité serveur v2)."}

# ==============================================================================
# POSTGREST DATA API HELPERS (apikey = publishable_key, Authorization = User JWT)
# ==============================================================================

func rest_select(table: String, query_string: String = "") -> Dictionary:
	var auth := await ensure_authenticated()
	if not bool(auth.get("ok", false)):
		return auth
	var url := "%s/rest/v1/%s" % [project_url, table]
	if not query_string.is_empty():
		url += "?" + query_string
	return await _http_json(HTTPClient.METHOD_GET, url, null, true)

func rest_insert(table: String, body: Variant, extra_prefer: String = "return=representation") -> Dictionary:
	var auth := await ensure_authenticated()
	if not bool(auth.get("ok", false)):
		return auth
	var url := "%s/rest/v1/%s" % [project_url, table]
	return await _http_json(HTTPClient.METHOD_POST, url, body, true, ["Prefer: " + extra_prefer])

func rest_upsert(table: String, body: Variant, on_conflict: String = "") -> Dictionary:
	var auth := await ensure_authenticated()
	if not bool(auth.get("ok", false)):
		return auth
	var url := "%s/rest/v1/%s" % [project_url, table]
	if not on_conflict.is_empty():
		url += "?on_conflict=" + on_conflict.uri_encode()
	return await _http_json(HTTPClient.METHOD_POST, url, body, true, ["Prefer: resolution=merge-duplicates,return=representation"])

func rest_update(table: String, query_string: String, body: Dictionary) -> Dictionary:
	var auth := await ensure_authenticated()
	if not bool(auth.get("ok", false)):
		return auth
	var url := "%s/rest/v1/%s?%s" % [project_url, table, query_string]
	return await _http_json(HTTPClient.METHOD_PATCH, url, body, true, ["Prefer: return=representation"])

func rest_delete(table: String, query_string: String) -> Dictionary:
	var auth := await ensure_authenticated()
	if not bool(auth.get("ok", false)):
		return auth
	var url := "%s/rest/v1/%s?%s" % [project_url, table, query_string]
	return await _http_json(HTTPClient.METHOD_DELETE, url, null, true, ["Prefer: return=representation"])

func rest_rpc(fn_name: String, params: Dictionary = {}) -> Dictionary:
	var auth := await ensure_authenticated()
	if not bool(auth.get("ok", false)):
		return auth
	var url := "%s/rest/v1/rpc/%s" % [project_url, fn_name.uri_encode()]
	return await _http_json(HTTPClient.METHOD_POST, url, params, true)

func invoke_edge_function(fn_name: String, body: Dictionary = {}) -> Dictionary:
	var auth := await ensure_authenticated()
	if not bool(auth.get("ok", false)):
		return auth
	var url := "%s/functions/v1/%s" % [project_url, fn_name.uri_encode()]
	return await _http_json(HTTPClient.METHOD_POST, url, body, true)

func _http_json(
	method: int,
	url: String,
	body: Variant = null,
	use_user_jwt: bool = true,
	extra_headers: PackedStringArray = PackedStringArray()
) -> Dictionary:
	if not is_inside_tree():
		return {"ok": false, "status": 0, "error": "Client hors scène."}
	var req := HTTPRequest.new()
	req.timeout = 12.0
	add_child(req)

	var headers := PackedStringArray([
		"apikey: " + publishable_key,
		"Content-Type: application/json",
		"Accept: application/json",
	])
	# CRITICAL SUPABASE SECURITY RULE:
	# Only send Authorization: Bearer <USER_JWT> (NEVER put sb_publishable_ in Authorization!)
	if use_user_jwt and not access_token.is_empty():
		headers.append("Authorization: Bearer " + access_token)
	for h in extra_headers:
		headers.append(h)

	var body_str := ""
	if body != null:
		body_str = JSON.stringify(body)

	var err := req.request(url, headers, method, body_str)
	if err != OK:
		req.queue_free()
		return {"ok": false, "status": 0, "error": "Erreur réseau locale (code %d)." % err}

	var completed: Array = await req.request_completed
	req.queue_free()
	var result_code: int = int(completed[0])
	var http_status: int = int(completed[1])
	var raw_bytes: PackedByteArray = completed[3]
	var raw_text := raw_bytes.get_string_from_utf8()

	if result_code != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "status": http_status, "error": "Serveur injoignable (code %d)." % result_code}

	var parsed: Variant = null
	if not raw_text.is_empty():
		parsed = JSON.parse_string(raw_text)

	if http_status >= 200 and http_status < 300:
		return {"ok": true, "status": http_status, "data": parsed}

	var msg := "Erreur HTTP %d" % http_status
	if parsed is Dictionary:
		var pd: Dictionary = parsed
		msg = str(pd.get("message", pd.get("error_description", pd.get("msg", pd.get("error", msg)))))
		if pd.has("hint") and not str(pd["hint"]).is_empty():
			msg += " (%s)" % str(pd["hint"])
	return {"ok": false, "status": http_status, "data": parsed, "error": msg}

# ==============================================================================
# PHOENIX CHANNELS v1.0.0 REALTIME WEBSOCKET (BROADCAST + PRESENCE)
# ==============================================================================

func build_realtime_ws_url() -> String:
	var ws_base := project_url.replace("https://", "wss://").replace("http://", "ws://")
	return "%s/realtime/v1/websocket?apikey=%s&vsn=1.0.0" % [ws_base, publishable_key.uri_encode()]

func is_realtime_connected() -> bool:
	return _ws_connected

func connect_realtime() -> void:
	if not is_configured():
		return
	_ws_wanted = true
	if _ws_connected or _ws_connecting:
		return
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 262144
	_ws.outbound_buffer_size = 262144
	var ws_url := build_realtime_ws_url()
	var err := _ws.connect_to_url(ws_url)
	if err != OK:
		_ws = null
		_ws_connecting = false
		_schedule_reconnect()
		return
	_ws_connecting = true

func disconnect_realtime() -> void:
	_ws_wanted = false
	_reconnect_timer = 0.0
	_reconnect_attempt = 0
	for topic in _joined_channels.keys():
		if _ws_connected and _ws != null:
			_send_ws_json({
				"topic": topic,
				"event": "phx_leave",
				"payload": {},
				"ref": _next_ref(),
				"join_ref": str(_joined_channels[topic].get("join_ref", "")),
			})
	_joined_channels.clear()
	if _ws != null:
		_ws.close(1000, "client_leave")
		_ws = null
	_ws_connected = false
	_ws_connecting = false

func join_channel(topic: String, presence_key: String = "", presence_meta: Dictionary = {}) -> void:
	var full_topic := topic if topic.begins_with("realtime:") else ("realtime:" + topic)
	var jref := _next_ref()
	_joined_channels[full_topic] = {
		"join_ref": jref,
		"presence_key": presence_key,
		"presence_meta": presence_meta.duplicate(true),
		"joined": false,
		"presence_state": {},
	}
	if _ws_connected:
		_send_phx_join(full_topic)
	else:
		connect_realtime()

func leave_channel(topic: String) -> void:
	var full_topic := topic if topic.begins_with("realtime:") else ("realtime:" + topic)
	if not _joined_channels.has(full_topic):
		return
	if _ws_connected:
		_send_ws_json({
			"topic": full_topic,
			"event": "phx_leave",
			"payload": {},
			"ref": _next_ref(),
			"join_ref": str(_joined_channels[full_topic].get("join_ref", "")),
		})
	_joined_channels.erase(full_topic)

func send_broadcast(topic: String, event_name: String, data: Dictionary) -> bool:
	var full_topic := topic if topic.begins_with("realtime:") else ("realtime:" + topic)
	if not _ws_connected or not _joined_channels.has(full_topic):
		return false
	return _send_ws_json({
		"topic": full_topic,
		"event": "broadcast",
		"payload": {
			"type": "broadcast",
			"event": event_name,
			"payload": data,
		},
		"ref": _next_ref(),
		"join_ref": str(_joined_channels[full_topic].get("join_ref", "")),
	})

func build_phx_join_frame(full_topic: String, join_ref: String, presence_key: String, jwt_token: String) -> Dictionary:
	var payload := {
		"config": {
			"broadcast": {"ack": false, "self": false},
			"presence": {"key": presence_key},
			"postgres_changes": [],
		}
	}
	if not jwt_token.is_empty():
		payload["access_token"] = jwt_token
	return {
		"topic": full_topic,
		"event": "phx_join",
		"payload": payload,
		"ref": join_ref,
		"join_ref": join_ref,
	}

func _send_phx_join(full_topic: String) -> void:
	var ch: Dictionary = _joined_channels[full_topic]
	var jref := _next_ref()
	ch["join_ref"] = jref
	ch["joined"] = false
	var frame := build_phx_join_frame(full_topic, jref, str(ch.get("presence_key", "")), access_token)
	_send_ws_json(frame)

func _rejoin_all_channels() -> void:
	for full_topic in _joined_channels:
		_send_phx_join(full_topic)

func _push_updated_token_to_channels() -> void:
	if not _ws_connected or access_token.is_empty():
		return
	for full_topic in _joined_channels:
		_send_ws_json({
			"topic": full_topic,
			"event": "access_token",
			"payload": {"access_token": access_token},
			"ref": _next_ref(),
			"join_ref": str(_joined_channels[full_topic].get("join_ref", "")),
		})

func _send_presence_track(full_topic: String) -> void:
	if not _ws_connected or not _joined_channels.has(full_topic):
		return
	var ch: Dictionary = _joined_channels[full_topic]
	var meta: Dictionary = ch.get("presence_meta", {})
	if meta.is_empty():
		return
	_send_ws_json({
		"topic": full_topic,
		"event": "presence",
		"payload": {
			"type": "presence",
			"event": "track",
			"payload": meta,
		},
		"ref": _next_ref(),
		"join_ref": str(ch.get("join_ref", "")),
	})

func _handle_ws_frame(raw_json: String) -> void:
	var parsed: Variant = JSON.parse_string(raw_json)
	if not (parsed is Dictionary):
		return
	var msg: Dictionary = parsed
	var topic := str(msg.get("topic", ""))
	var ev := str(msg.get("event", ""))
	var payload: Variant = msg.get("payload", {})
	var pdict: Dictionary = payload if payload is Dictionary else {}

	match ev:
		"phx_reply":
			if topic == "phoenix":
				return
			var status := str(pdict.get("status", ""))
			if _joined_channels.has(topic):
				var ch: Dictionary = _joined_channels[topic]
				if status == "ok" and not bool(ch.get("joined", false)) and str(msg.get("ref", "")) == str(ch.get("join_ref", "")):
					ch["joined"] = true
					channel_joined.emit(topic)
					_send_presence_track(topic)
				elif status == "error":
					channel_error.emit(topic, str(pdict.get("response", "Erreur de canal")))
		"broadcast":
			var b_event := str(pdict.get("event", ""))
			var b_payload: Variant = pdict.get("payload", {})
			var bp: Dictionary = b_payload if b_payload is Dictionary else {}
			if not b_event.is_empty():
				broadcast_received.emit(topic, b_event, bp)
		"presence_state":
			if _joined_channels.has(topic):
				_joined_channels[topic]["presence_state"] = pdict.duplicate(true)
				_emit_presence_update(topic)
		"presence_diff":
			if _joined_channels.has(topic):
				var st: Dictionary = _joined_channels[topic]["presence_state"]
				var joins: Variant = pdict.get("joins", {})
				if joins is Dictionary:
					for k in joins:
						st[k] = joins[k]
				var leaves: Variant = pdict.get("leaves", {})
				if leaves is Dictionary:
					for k in leaves:
						st.erase(k)
				_emit_presence_update(topic)
		"phx_error", "phx_close":
			if _joined_channels.has(topic):
				_joined_channels[topic]["joined"] = false
				channel_error.emit(topic, "Canal fermé (%s)" % ev)

func _emit_presence_update(full_topic: String) -> void:
	var st: Dictionary = _joined_channels[full_topic].get("presence_state", {})
	var keys: Array[String] = []
	for k in st.keys():
		keys.append(str(k))
	presence_updated.emit(full_topic, keys, st)

func _send_ws_json(frame: Dictionary) -> bool:
	if _ws == null or not _ws_connected:
		return false
	var err := _ws.send_text(JSON.stringify(frame))
	return err == OK

func _next_ref() -> String:
	_ref_counter += 1
	return str(_ref_counter)

func _schedule_reconnect() -> void:
	_reconnect_attempt += 1
	_reconnect_timer = minf(RECONNECT_MAX_SEC, RECONNECT_BASE_SEC * pow(1.8, float(_reconnect_attempt - 1)))
