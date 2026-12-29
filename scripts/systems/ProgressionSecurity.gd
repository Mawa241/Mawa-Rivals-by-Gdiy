extends RefCounted
class_name ProgressionSecurity

# ==============================================================================
# MAWA RIVALS — COLD, RIGOROUS PROGRESSION INTEGRITY & REWARD LEDGER ENGINE
# - Deterministic UTC day & ISO-week keys (zero timezone ambiguity)
# - Monotonic UTC watermark (blocks local clock rollback exploits)
# - Atomic idempotent claim ledger (zero double-claim on missions/spin/streak/match)
# - SHA-256 signed profile seal + strict economy bounds clamping
# ==============================================================================

const SEAL_VERSION: int = 3
const SEAL_SALT: String = "MAWA_RIVALS_LEDGER_SEAL_V12_2026"
const MAX_COINS: int = 999999
const MAX_XP: int = 999999
const MAX_TROPHIES: int = 999999
const MAX_LEDGER_KEYS: int = 256
const MAX_GLOBAL_STEP: int = 99999
const MAX_SEASON_RACES: int = 10
const MAX_SEASON_POINTS: int = 135

# Cold, structured 7-day consecutive login ladder (1 claim per UTC day)
const DAILY_STREAK_REWARDS: Array[Dictionary] = [
	{"day": 1, "coins": 100, "xp": 50, "label": "Jour 1"},
	{"day": 2, "coins": 140, "xp": 75, "label": "Jour 2"},
	{"day": 3, "coins": 180, "xp": 100, "label": "Jour 3"},
	{"day": 4, "coins": 220, "xp": 120, "label": "Jour 4"},
	{"day": 5, "coins": 280, "xp": 150, "label": "Jour 5"},
	{"day": 6, "coins": 340, "xp": 180, "label": "Jour 6"},
	{"day": 7, "coins": 500, "xp": 300, "label": "Jour 7 • Jackpot"},
]

static func get_utc_day_key(unix_override: int = -1) -> String:
	var u := int(Time.get_unix_time_from_system()) if unix_override < 0 else unix_override
	var d := Time.get_datetime_dict_from_unix_time(u)
	return "%04d-%02d-%02d" % [int(d["year"]), int(d["month"]), int(d["day"])]

static func get_utc_yesterday_key(unix_override: int = -1) -> String:
	var u := (int(Time.get_unix_time_from_system()) if unix_override < 0 else unix_override) - 86400
	return get_utc_day_key(u)

static func get_utc_week_key(unix_override: int = -1) -> String:
	var u := int(Time.get_unix_time_from_system()) if unix_override < 0 else unix_override
	# Stable UTC week bucket anchored on Monday 00:00 UTC (1970-01-05 was Monday)
	var week_num := int(floor(float(u - 4 * 86400) / float(7 * 86400)))
	var monday_u := week_num * 7 * 86400 + 4 * 86400
	var md := Time.get_datetime_dict_from_unix_time(monday_u)
	var yr := int(md["year"])
	var jan1_u := Time.get_unix_time_from_datetime_dict({"year": yr, "month": 1, "day": 1, "hour": 0, "minute": 0, "second": 0})
	var w_in_yr := 1 + maxi(0, int(floor(float(monday_u - jan1_u) / float(7 * 86400))))
	return "%04d-W%02d" % [yr, w_in_yr]

static func format_utc_daily_countdown() -> String:
	var now_u := int(Time.get_unix_time_from_system())
	var rem := 86400 - (now_u % 86400)
	var h := int(rem / 3600)
	var m := int((rem % 3600) / 60)
	return "%02dh %02dm" % [h, m]

static func format_utc_weekly_countdown() -> String:
	var now_u := int(Time.get_unix_time_from_system())
	var week_sec := 7 * 86400
	var rem := week_sec - ((now_u - 4 * 86400) % week_sec)
	if rem <= 60:
		rem = week_sec
	var d := int(rem / 86400)
	var h := int((rem % 86400) / 3600)
	return "%dj %02dh" % [d, h]

static func ensure_security_state(profile: Dictionary) -> void:
	if not (profile.get("claimed_reward_keys") is Dictionary):
		profile["claimed_reward_keys"] = {}
	if not (profile.get("career_claimed") is Dictionary):
		profile["career_claimed"] = {}
	if not (profile.get("daily_streak_day") is int):
		profile["daily_streak_day"] = clampi(int(profile.get("daily_streak_day", 0)), 0, 7)
	if not (profile.get("daily_streak_last_date") is String):
		profile["daily_streak_last_date"] = ""
	var today := get_utc_day_key()
	var last_seen := str(profile.get("last_seen_utc_day", ""))
	if last_seen.is_empty() or today > last_seen:
		profile["last_seen_utc_day"] = today
	profile["mawa_coins"] = clampi(int(profile.get("mawa_coins", 350)), 0, MAX_COINS)
	profile["xp"] = clampi(int(profile.get("xp", 250)), 0, MAX_XP)

static func get_effective_utc_day(profile: Dictionary) -> String:
	# Monotonic watermark: if PC clock was wound backward, stay locked on highest observed UTC day!
	var today := get_utc_day_key()
	var watermark := str(profile.get("last_seen_utc_day", ""))
	if not watermark.is_empty() and today < watermark:
		return watermark
	if today > watermark:
		profile["last_seen_utc_day"] = today
	return today

static func is_clock_rollback_detected(profile: Dictionary) -> bool:
	var today := get_utc_day_key()
	var watermark := str(profile.get("last_seen_utc_day", ""))
	return not watermark.is_empty() and today < watermark

static func has_claimed(profile: Dictionary, claim_key: String) -> bool:
	ensure_security_state(profile)
	var ledger: Dictionary = profile["claimed_reward_keys"]
	return ledger.has(claim_key)

static func record_claim(profile: Dictionary, claim_key: String, coins: int, xp: int) -> bool:
	ensure_security_state(profile)
	var ledger: Dictionary = profile["claimed_reward_keys"]
	if ledger.has(claim_key):
		return false
	# Prune oldest non-career keys if ledger exceeds cap
	if ledger.size() >= MAX_LEDGER_KEYS:
		var keys: Array = ledger.keys()
		keys.sort()
		for k in keys:
			if ledger.size() < MAX_LEDGER_KEYS - 24:
				break
			var ks := str(k)
			if not ks.begins_with("career:") and not ks.begins_with("tutorial:"):
				ledger.erase(k)
	ledger[claim_key] = {
		"ts": int(Time.get_unix_time_from_system()),
		"coins": clampi(coins, 0, 5000),
		"xp": clampi(xp, 0, 5000),
	}
	profile["mawa_coins"] = clampi(int(profile.get("mawa_coins", 0)) + clampi(coins, 0, 5000), 0, MAX_COINS)
	profile["xp"] = clampi(int(profile.get("xp", 0)) + clampi(xp, 0, 5000), 0, MAX_XP)
	return true

static func get_daily_streak_status(profile: Dictionary) -> Dictionary:
	ensure_security_state(profile)
	var today := get_effective_utc_day(profile)
	var last_d := str(profile.get("daily_streak_last_date", ""))
	var cur_day := clampi(int(profile.get("daily_streak_day", 0)), 0, 7)
	var clock_tampered := is_clock_rollback_detected(profile)
	var already_claimed := (last_d == today) or has_claimed(profile, "login:" + today) or clock_tampered
	var next_day := 1
	if already_claimed:
		next_day = maxi(1, cur_day)
	else:
		var yest := get_utc_yesterday_key()
		if last_d == yest and cur_day > 0 and cur_day < 7:
			next_day = cur_day + 1
		else:
			next_day = 1
	return {
		"today": today,
		"claimed_today": already_claimed,
		"clock_tampered": clock_tampered,
		"current_day": cur_day,
		"next_day": next_day,
		"reward": DAILY_STREAK_REWARDS[clampi(next_day - 1, 0, DAILY_STREAK_REWARDS.size() - 1)],
	}

static func claim_daily_login_reward(profile: Dictionary) -> Dictionary:
	var st := get_daily_streak_status(profile)
	if bool(st["clock_tampered"]):
		return {"ok": false, "error": "Horloge système incohérente détectée — réclamation bloquée."}
	if bool(st["claimed_today"]):
		return {"ok": false, "error": "Bonus quotidien déjà réclamé aujourd'hui."}
	var today := str(st["today"])
	var next_day := int(st["next_day"])
	var rew: Dictionary = st["reward"]
	var coins := int(rew["coins"])
	var xp := int(rew["xp"])
	if not record_claim(profile, "login:" + today, coins, xp):
		return {"ok": false, "error": "Bonus déjà enregistré dans le registre."}
	profile["daily_streak_day"] = next_day
	profile["daily_streak_last_date"] = today
	return {"ok": true, "day": next_day, "coins": coins, "xp": xp, "label": str(rew["label"])}

static func compute_seal(profile: Dictionary, ranked: Dictionary) -> String:
	var owned_arr: Array = profile.get("owned_cosmetics", []) if profile.get("owned_cosmetics") is Array else []
	var owned_sorted: Array[String] = []
	for it in owned_arr:
		owned_sorted.append(str(it))
	owned_sorted.sort()
	var ledger: Dictionary = profile.get("claimed_reward_keys", {}) if profile.get("claimed_reward_keys") is Dictionary else {}
	var payload := "%d|%s|%d|%d|%d|%d|%s|%d|%s|%s|%d|%d|%d|%d|%d|%d|%s" % [
		SEAL_VERSION,
		SEAL_SALT,
		int(profile.get("mawa_coins", 0)),
		int(profile.get("xp", 0)),
		int(ranked.get("trophies", 120)),
		int(ranked.get("wins", 0)),
		str(profile.get("daily_spin_date", "")),
		int(profile.get("daily_streak_day", 0)),
		str(profile.get("daily_streak_last_date", "")),
		str(profile.get("last_seen_utc_day", "")),
		ledger.size(),
		int(ranked.get("global_step", 0)),
		int(ranked.get("league_index", 0)),
		int(ranked.get("season_races", 0)),
		int(ranked.get("season_points", 0)),
		int(ranked.get("legend_crowns", 0)),
		",".join(owned_sorted),
	]
	return payload.sha256_text()

static func _clamp_league_fields(ranked: Dictionary) -> void:
	ranked["trophies"] = clampi(int(ranked.get("trophies", 120)), 0, MAX_TROPHIES)
	ranked["wins"] = maxi(0, int(ranked.get("wins", 0)))
	if ranked.has("global_step"):
		ranked["global_step"] = clampi(int(ranked.get("global_step", 0)), 0, MAX_GLOBAL_STEP)
	if ranked.has("league_index"):
		ranked["league_index"] = clampi(int(ranked.get("league_index", 0)), 0, MAX_GLOBAL_STEP)
	if ranked.has("season_races"):
		ranked["season_races"] = clampi(int(ranked.get("season_races", 0)), 0, MAX_SEASON_RACES)
	if ranked.has("season_points"):
		ranked["season_points"] = clampi(int(ranked.get("season_points", 0)), 0, MAX_SEASON_POINTS)
	if ranked.has("legend_crowns"):
		ranked["legend_crowns"] = clampi(int(ranked.get("legend_crowns", 0)), 0, 9999)

static func sign_profile(profile: Dictionary, ranked: Dictionary) -> void:
	ensure_security_state(profile)
	_clamp_league_fields(ranked)
	profile["security_ver"] = SEAL_VERSION
	profile["security_sig"] = compute_seal(profile, ranked)

static func verify_and_sanitize(profile: Dictionary, ranked: Dictionary) -> Dictionary:
	ensure_security_state(profile)
	_clamp_league_fields(ranked)
	var stored_sig := str(profile.get("security_sig", ""))
	var stored_ver := int(profile.get("security_ver", 0))
	if stored_sig.is_empty() or stored_ver < SEAL_VERSION:
		# Clean migration to current signed seal version without penalizing legitimate saves
		sign_profile(profile, ranked)
		return {"ok": true, "migrated": true, "tampered": false}
	var expected := compute_seal(profile, ranked)
	if stored_sig != expected:
		# Tampered local file detected! Clamp aggressive anomalies strictly & re-seal cleanly.
		var matches_n := maxi(0, maxi(int(ranked.get("matches", 0)), int(ranked.get("matches_played", 0))))
		var max_legit_coins := 5000 + matches_n * 800
		var max_legit_xp := 3500 + matches_n * 600
		if int(profile.get("mawa_coins", 0)) > max_legit_coins:
			profile["mawa_coins"] = max_legit_coins
		if int(profile.get("xp", 0)) > max_legit_xp:
			profile["xp"] = max_legit_xp
		var races_n := clampi(int(ranked.get("season_races", 0)), 0, MAX_SEASON_RACES)
		var max_legit_pts := races_n * 15
		if int(ranked.get("season_points", 0)) > max_legit_pts:
			ranked["season_points"] = max_legit_pts
		# Block forged global_step jumps exceeding mathematical Blitz (+3 per 6+ matches)
		var max_legit_step := 3 + int(matches_n / 2)
		if int(ranked.get("global_step", 0)) > max_legit_step:
			ranked["global_step"] = max_legit_step
		sign_profile(profile, ranked)
		return {"ok": false, "migrated": false, "tampered": true}
	return {"ok": true, "migrated": false, "tampered": false}
