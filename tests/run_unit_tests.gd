extends Node

# ==============================================================================
# MAWA RIVALS — HEADLESS 9x9 BOARD LOGIC, BFS PATHFINDING & CROSS-DEVICE TESTS
# Executed in CI & locally via:
#   godot --headless --path . res://tests/UnitTests.tscn
# Exits with code 0 on 100% pass, or code 1 on any failed assertion.
# ==============================================================================

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	call_deferred("_run_all")

func _run_all() -> void:
	print("======================================================================")
	print("  MAWA RIVALS — UNIT TEST SUITE (9x9 BOARD, BFS, POWERS & SECURITY)")
	print("======================================================================")

	_test_autoloads_and_platform_service()
	_test_basic_moves_and_wall_edges()
	_test_straight_and_diagonal_jumps()
	_test_wall_overlaps_crossings_and_bounds()
	_test_bfs_pathfinding_anti_block_2p_and_4p()
	_test_2v2_same_camp_and_allies()
	_test_v28_powers_and_zero_deadlock()
	_test_stealth_masking_and_secret_key_guard()
	_test_responsive_16_9_cross_device_framing()
	_test_https_universal_invite_links_and_qr()
	_test_league_season_10_races_and_grandmaster_diplomacy()
	await _test_true_pause_freezes_timers_and_audio()

	print("----------------------------------------------------------------------")
	print("  RESULTS: %d passed, %d failed" % [_passed, _failed])
	print("======================================================================")
	PlatformService._cleanup_static_gpu_caches()
	get_tree().quit(0 if _failed == 0 else 1)

func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", label)
	else:
		_failed += 1
		printerr("  [FAIL] ", label)

func _make_slots(count: int) -> Array[Dictionary]:
	var colors := [Color.DODGER_BLUE, Color.CRIMSON, Color.LIME_GREEN, Color.GOLD]
	var ids := ["bleu", "rouge", "vert", "jaune"]
	var out: Array[Dictionary] = []
	for i in range(count):
		out.append({
			"char_id": ids[i % ids.size()],
			"name": "Player_%d" % i,
			"display_name": "Player_%d" % i,
			"color": colors[i % colors.size()],
			"accent": Color.WHITE,
			"is_bot": false,
		})
	return out

func _test_autoloads_and_platform_service() -> void:
	_assert(PlatformService != null, "PlatformService autoload initialized")
	_assert(PlatformService.get_platform_tag() in ["web", "ios", "android", "desktop"], "PlatformService tag is canonical")
	_assert(GpuDiagnostics != null, "GpuDiagnostics autoload initialized")
	_assert(OnlineMultiplayer != null and OnlineMultiplayer.PROTOCOL_VERSION == 2, "OnlineMultiplayer enforces PROTOCOL_VERSION == 2")

func _test_basic_moves_and_wall_edges() -> void:
	var b := BoardLogic.new()
	b.setup_game(_make_slots(2), 10, false, "ciel_eternel", false, 4242)

	_assert(b.players.size() == 2, "2P setup creates 2 players")
	_assert(b.players[0]["pos"] == Vector2i(4, 0), "P0 starts at North center (4,0)")
	_assert(b.players[1]["pos"] == Vector2i(4, 8), "P1 starts at South center (4,8)")
	_assert(b.shortest_distance_to_goal(0) == 8, "Initial shortest distance on empty 9x9 board is 8")

	var m0 := b.get_valid_moves(0)
	_assert(m0.size() == 3 and m0.has(Vector2i(4, 1)) and m0.has(Vector2i(3, 0)) and m0.has(Vector2i(5, 0)), "North edge start has exact 3 orthogonal moves")

	var placed := b.place_wall(4, 0, true, 1)
	_assert(placed, "Valid horizontal wall at (4,0) succeeds")
	_assert(b.is_blocked_between(Vector2i(4, 0), Vector2i(4, 1)), "Horizontal wall at (4,0) blocks (4,0)->(4,1)")
	_assert(b.is_blocked_between(Vector2i(5, 0), Vector2i(5, 1)), "Horizontal wall at (4,0) spans 2 tiles and blocks (5,0)->(5,1)")
	_assert(not b.is_blocked_between(Vector2i(3, 0), Vector2i(3, 1)), "Horizontal wall at (4,0) does not block (3,0)->(3,1)")

func _test_straight_and_diagonal_jumps() -> void:
	var b := BoardLogic.new()
	b.setup_game(_make_slots(2), 10, false, "ciel_eternel", false, 1337)
	b.players[0]["pos"] = Vector2i(4, 3)
	b.players[1]["pos"] = Vector2i(4, 4)

	var moves_straight := b.get_valid_moves(0)
	_assert(moves_straight.has(Vector2i(4, 5)), "Straight jump over adjacent rival to (4,5) is allowed")
	_assert(not moves_straight.has(Vector2i(3, 4)) and not moves_straight.has(Vector2i(5, 4)), "Diagonal jump is disallowed when straight jump is open")

	_assert(b.place_wall(4, 4, true, 1), "Place blocking wall behind rival at (4,4)")
	var moves_diag := b.get_valid_moves(0)
	_assert(not moves_diag.has(Vector2i(4, 5)), "Straight jump blocked by wall behind rival")
	_assert(moves_diag.has(Vector2i(3, 4)) and moves_diag.has(Vector2i(5, 4)), "Diagonal side-step jumps (3,4) and (5,4) enabled when back is blocked")

func _test_wall_overlaps_crossings_and_bounds() -> void:
	var b := BoardLogic.new()
	b.setup_game(_make_slots(2), 1, false, "ciel_eternel", false, 99)

	_assert(not bool(b.can_place_wall(-1, 0, true, 0)["ok"]), "Reject negative wall X")
	_assert(not bool(b.can_place_wall(8, 0, true, 0)["ok"]), "Reject wall X >= 8")
	_assert(not bool(b.can_place_wall(0, 8, false, 0)["ok"]), "Reject wall Y >= 8")

	_assert(b.place_wall(3, 3, true, 0), "First classic wall at (3,3) H succeeds")
	_assert(int(b.players[0]["walls_left"]) == 0, "Wall stock decremented to 0")
	_assert(not bool(b.can_place_wall(0, 0, true, 0, false)["ok"]), "Cannot place classic wall with 0 walls_left")
	_assert(bool(b.can_place_wall(0, 0, true, 0, true)["ok"]), "Laser wall power still allowed with 0 classic walls_left")

	_assert(not bool(b.can_place_wall(3, 3, true, 1)["ok"]), "Reject exact duplicate horizontal wall (3,3)")
	_assert(not bool(b.can_place_wall(2, 3, true, 1)["ok"]), "Reject left-overlapping horizontal wall (2,3)")
	_assert(not bool(b.can_place_wall(4, 3, true, 1)["ok"]), "Reject right-overlapping horizontal wall (4,3)")
	_assert(not bool(b.can_place_wall(3, 3, false, 1)["ok"]), "Reject perpendicular '+' crossing vertical wall (3,3)")
	_assert(bool(b.can_place_wall(5, 3, true, 1)["ok"]), "Non-overlapping adjacent horizontal wall (5,3) is valid")

func _test_bfs_pathfinding_anti_block_2p_and_4p() -> void:
	var b := BoardLogic.new()
	b.setup_game(_make_slots(4), 10, false, "ciel_eternel", false, 777)

	_assert(b.place_wall(3, 0, false, 1), "Left cage wall v(3,0) leaves South open")
	_assert(b.place_wall(4, 0, false, 1), "Right cage wall v(4,0) leaves South open")
	var seal_check := b.can_place_wall(4, 1, true, 1)
	_assert(not bool(seal_check["ok"]) and str(seal_check["reason"]).contains("Chemin bloqué"), "BFS rejects wall h(4,1) that traps North player P0")

	_assert(b.place_wall(0, 3, true, 1), "Top cage wall h(0,3) around P2")
	_assert(b.place_wall(0, 4, true, 1), "Bottom cage wall h(0,4) around P2")
	var seal_p2 := b.can_place_wall(1, 4, false, 1)
	_assert(not bool(seal_p2["ok"]) and str(seal_p2["reason"]).contains("Chemin bloqué"), "BFS rejects wall v(1,4) that traps West->East player P2")

	var b2 := BoardLogic.new()
	b2.setup_game(_make_slots(2), 10, false, "ciel_eternel", false, 888)
	_assert(b2.place_wall(0, 2, true, 0), "Corridor segment h(0,2)")
	_assert(b2.place_wall(2, 2, true, 0), "Corridor segment h(2,2)")
	_assert(b2.place_wall(4, 2, true, 0), "Corridor segment h(4,2)")
	_assert(b2.place_wall(6, 2, true, 0), "Corridor segment h(6,2) leaves x=8 open -> valid!")
	_assert(b2.shortest_distance_to_goal(0) > 8, "BFS finds longer detour through open x=8 gap")

func _test_2v2_same_camp_and_allies() -> void:
	var b := BoardLogic.new()
	b.setup_game(_make_slots(4), 5, false, "ciel_eternel", false, 5150, true, "2v2_camp")

	_assert(b.team_mode == "2v2_camp" and b.team_mode_2v2, "2v2_camp mode activated")
	_assert(b.are_allies(0, 2) and b.are_allies(1, 3), "Seats (0,2) and (1,3) are allies")
	_assert(not b.are_allies(0, 1), "Opposing seats (0,1) are not allies")
	_assert(b.players[0]["pos"] == Vector2i(2, 0) and b.players[2]["pos"] == Vector2i(6, 0), "Team 0 teammates start on same North camp")
	_assert(int(b.players[0]["goal_val"]) == 8 and int(b.players[2]["goal_val"]) == 8, "Team 0 teammates share South goal y=8")
	_assert(not bool(b.can_target_rival_weapon(0, 2)["ok"]), "Friendly-fire weapon targeting ally is rejected")

func _test_v28_powers_and_zero_deadlock() -> void:
	var b := BoardLogic.new()
	b.setup_game(_make_slots(4), 5, true, "ciel_eternel", false, 2026)

	b.players[0]["pos"] = Vector2i(4, 6)
	var hole_dest := b.compute_blackhole_target(0)
	_assert(hole_dest == Vector2i(4, 0), "Hole / Blackhole strictly returns player to exact start_pos (4,0)")

	var push_dest := b.compute_pushback_tiles(0, 3)
	_assert(push_dest == Vector2i(4, 3), "Explosion / Pistol strictly knocks player back 3 tiles from (4,6) to (4,3)")

	b.players[0]["pos"] = Vector2i(4, 4)
	b.place_wall(4, 4, true, 1)
	var tp := b.get_valid_teleport_tiles(0, 3)
	_assert(tp.has(Vector2i(4, 7)) and tp.has(Vector2i(1, 4)) and not tp.has(Vector2i(4, 8)), "Teleport reaches up to 3 cardinal tiles across walls")

	b.players[0]["pos"] = Vector2i(0, 0)
	b.players[1]["pos"] = Vector2i(1, 0)
	b.players[2]["pos"] = Vector2i(0, 1)
	b.players[3]["pos"] = Vector2i(1, 1)
	var corner_moves := b.get_valid_moves(0)
	_assert(not corner_moves.is_empty(), "Zero-deadlock guarantee returns non-empty escape moves in 4-pawn corner cluster")

func _test_stealth_masking_and_secret_key_guard() -> void:
	var raw_stealth := {
		"type": "stealth_move",
		"actor_slot": 2,
		"target": [5, 6],
		"pos": [5, 6],
		"x": 5,
		"y": 6,
		"from_pos": [5, 5],
		"remaining_turns": 2,
	}
	var clean: Dictionary = OnlineMultiplayer.sanitize_action_for_network(raw_stealth)
	_assert(not clean.has("target") and not clean.has("pos") and not clean.has("x") and not clean.has("y") and not clean.has("from_pos"), "Stealth move strips all secret coordinates from broadcast")
	_assert(int(clean.get("remaining_turns", 0)) == 2, "Stealth move preserves remaining_turns metadata")

	_assert(SupabaseClient.is_key_forbidden("sb_secret_123456789"), "Blocks sb_secret_ key on client")
	var fake_service_jwt := "eyJhbGciOiJIUzI1NiJ9." + Marshalls.raw_to_base64('{"role":"service_role"}'.to_utf8_buffer()) + ".sig"
	_assert(SupabaseClient.is_key_forbidden(fake_service_jwt), "Blocks legacy service_role JWT on client")
	_assert(not SupabaseClient.is_key_forbidden("sb_publishable_abcdef12345"), "Allows sb_publishable_ key on client")

func _test_responsive_16_9_cross_device_framing() -> void:
	var f_16_9 := ArenaInputController.compute_16_9_arena_framing(Vector2(1280, 720))
	_assert(is_equal_approx(float(f_16_9["fov"]), 38.0), "16:9 viewport keeps canonical 38 deg vertical FOV")
	_assert((f_16_9["aspect_uv_scale"] as Vector2).is_equal_approx(Vector2.ONE), "16:9 viewport uses 1:1 backdrop UV scale")

	var f_20_9 := ArenaInputController.compute_16_9_arena_framing(Vector2(1600, 720))
	_assert(is_equal_approx(float(f_20_9["fov"]), 38.0), "20:9 mobile keeps 38 deg vertical FOV so 3D board height matches pedestal")
	_assert((f_20_9["aspect_uv_scale"] as Vector2).x > 1.24, "20:9 mobile locks central 16:9 pedestal horizontally")

	var f_4_3 := ArenaInputController.compute_16_9_arena_framing(Vector2(1024, 768))
	_assert(float(f_4_3["fov"]) > 48.0, "4:3 tablet expands vertical FOV so East/West borders never clip")
	_assert((f_4_3["aspect_uv_scale"] as Vector2).y > 1.30, "4:3 tablet scales backdrop UV.y in lockstep with expanded FOV")

func _test_https_universal_invite_links_and_qr() -> void:
	var web_uri := QRCodeGenerator.build_invite_uri("k7ma")
	_assert(web_uri.begins_with("https://"), "Invite URI uses standard browser-native https:// scheme (%s)" % web_uri)
	_assert(not ("mawarivals://" in web_uri), "Invite URI never uses custom mawarivals:// scheme")
	_assert("?room=K7MA" in web_uri, "Invite URI carries standard ?room=CODE query param")

	# Full ISO QR encode -> image -> decode -> parse round-trip with real HTTPS URL!
	var qr_img := QRCodeGenerator.make_qr_image(web_uri, 320, 4)
	var dec := QRCodeGenerator.decode_qr_image(qr_img)
	_assert(bool(dec.get("ok", false)) and str(dec.get("payload", "")) == web_uri, "HTTPS invite URL round-trips cleanly through ISO QR encode/decode")
	var parsed := QRCodeGenerator.parse_invite_payload(str(dec.get("payload", "")))
	_assert(bool(parsed.get("ok", false)) and str(parsed.get("mode", "")) == "supabase" and str(parsed.get("code", "")) == "K7MA", "HTTPS invite URL parses into online room K7MA")

	# LAN fallback URL also uses browser-safe https:// with &lan=IP:PORT
	var lan_uri := QRCodeGenerator.build_invite_uri("ab12", "192.168.1.42", 24565)
	_assert(lan_uri.begins_with("https://") and "?room=AB12&lan=192.168.1.42:24565" in lan_uri, "LAN invite URL uses browser-safe https:// format")
	var parsed_lan := QRCodeGenerator.parse_invite_payload(lan_uri)
	_assert(bool(parsed_lan.get("ok", false)) and str(parsed_lan.get("mode", "")) == "lan" and str(parsed_lan.get("code", "")) == "AB12" and int(parsed_lan.get("lan_port", 0)) == 24565, "HTTPS LAN invite URL parses host, port and room code cleanly")

func _test_league_season_10_races_and_grandmaster_diplomacy() -> void:
	# 1. 10-race promotion in Bronze (promote_pts = 42): 5 wins (50 pts) + 5 4th places -> PROMOTED to Argent!
	var rp: Dictionary = {"league_index": 0, "season_races": 0, "season_points": 0, "trophies": 120, "season_number": 1}
	var pp: Dictionary = {"xp": 500, "mawa_coins": 200}
	var last_r: Dictionary = {}
	for i in range(10):
		last_r = LeagueSeasonSystem.apply_race_to_season(rp, pp, 1 if i < 5 else 4, 4, false, false)
	_assert(bool(last_r.get("season_completed", false)) and str(last_r.get("season_outcome", "")) == "promoted", "10-race Bronze tour with 50/42 pts triggers PROMOTION to Argent")
	_assert(int(rp["league_index"]) == 1 and int(rp["season_races"]) == 0 and int(rp["season_points"]) == 0, "Promotion advances league_index to 1 and resets 0/10 counter")
	_assert(int(pp["mawa_coins"]) > 200 and int(pp["xp"]) > 500, "Promotion awards bonus Coins and XP")

	# 2. Failed promotion (stay_pts = 24, promote_pts = 50 in Argent): 30 pts -> stays in Argent, resets 0/10, loses XP!
	var xp_before_fail := int(pp["xp"])
	for i in range(10):
		last_r = LeagueSeasonSystem.apply_race_to_season(rp, pp, 3, 4, false, false) # 10 * 3 = 30 pts
	_assert(str(last_r.get("season_outcome", "")) == "failed_stay" and int(rp["league_index"]) == 1, "Argent tour with 30/50 pts fails promotion cleanly without relegation")
	_assert(int(rp["season_races"]) == 0 and int(rp["season_points"]) == 0 and int(pp["xp"]) < xp_before_fail, "Failed tour resets 0/10 counter and deducts XP penalty")

	# 3. Relegation (< 24 pts in Argent): 10 4th places (0 pts) -> RELEGATED back to Bronze & heavy XP loss!
	var xp_before_rel := int(pp["xp"])
	for i in range(10):
		last_r = LeagueSeasonSystem.apply_race_to_season(rp, pp, 4, 4, false, false)
	_assert(str(last_r.get("season_outcome", "")) == "relegated" and int(rp["league_index"]) == 0, "Argent tour below 24 pts triggers RELEGATION back to Bronze")
	_assert(int(pp["xp"]) < xp_before_rel, "Relegation applies XP penalty")

	# 4. Grandmaster Diplomacy: Archetypes, Coalitions, Friendly-Fire Disputes & Depth-3 BotAI!
	var logic := BoardLogic.new()
	var slots := _make_slots(4)
	slots[0]["is_bot"] = false
	for si in range(1, 4):
		slots[si]["is_bot"] = true
	logic.setup_game(slots, 5, true, "ciel_eternel", false, 777, false)
	var dip := BotDiplomacyDirector.new()
	var tp := LeagueSeasonSystem.roll_match_table_profile({"league_index": 5, "trophies": 1900, "win_streak": 3}, "auto_league")
	tp["coalition_chance"] = 1.0
	dip.setup_match(logic.players, tp, false)
	_assert(dip.bot_profiles.size() == 3, "BotDiplomacyDirector assigns distinct archetype profiles to all 3 bots")
	# Move human close to finish -> triggers live Coalition against human!
	logic.players[0]["pos"] = Vector2i(4, 5)
	dip.coalition_cooldown_turns = 0
	dip.on_turn_tick(logic, 1)
	_assert(dip.coalition_active and dip.coalition_target == 0 and dip.coalition_members.size() == 2, "Bots dynamically form a 2-bot Coalition against the leading human")
	var drama1 := dip.pop_drama_events()
	_assert(not drama1.is_empty() and str(drama1[0]["kind"]) == "coalition_formed", "Coalition emits contextual formation banter")
	# Friendly fire inside coalition triggers live dispute & breakup!
	var m0 := dip.coalition_members[0]
	var m1 := dip.coalition_members[1]
	dip.add_grudge(m0, m1, 2.5, logic.players)
	_assert(not dip.coalition_active, "Friendly fire inside a coalition breaks the pact immediately")
	var drama2 := dip.pop_drama_events()
	_assert(not drama2.is_empty() and str(drama2[0]["kind"]) == "coalition_dispute", "Broken coalition emits hilarious dispute dialogue between bots")
	# Grandmaster Depth-3 BotAI chooses a valid action with diplomacy active & stays fast for 60 FPS
	var t0_us := Time.get_ticks_usec()
	var act: Dictionary = {}
	for turn_i in range(12):
		var bid := 1 + (turn_i % 3)
		act = BotAI.choose_action(logic, bid, "", dip)
	var avg_ms := float(Time.get_ticks_usec() - t0_us) / 12000.0
	_assert(str(act.get("type", "")) in ["move", "wall", "power", "retrieve_wall"], "Grandmaster Depth-3 BotAI returns valid action under diplomacy (avg=%.2f ms/turn)" % avg_ms)
	_assert(avg_ms < 25.0, "Grandmaster Depth-3 BotAI turn latency stays well within 60 FPS budget (%.2f ms < 25 ms)" % avg_ms)

	# 5. ProgressionSecurity V2 League anti-tamper seal catches forged season_points!
	var sec_p: Dictionary = {"mawa_coins": 500, "xp": 300}
	var sec_r: Dictionary = {"trophies": 400, "wins": 5, "matches": 8, "league_index": 2, "season_races": 2, "season_points": 20, "legend_crowns": 0}
	ProgressionSecurity.sign_profile(sec_p, sec_r)
	sec_r["season_points"] = 999
	var ver := ProgressionSecurity.verify_and_sanitize(sec_p, sec_r)
	_assert(bool(ver.get("tampered", false)) and int(sec_r["season_points"]) <= 24, "ProgressionSecurity V2 detects forged season_points and clamps strictly to max legal 24")

func _test_true_pause_freezes_timers_and_audio() -> void:
	# 1. Static regression guard: GameArena.gd must NEVER call raw get_tree().create_timer() outside _gameplay_timer()
	var src := FileAccess.get_file_as_string("res://scripts/GameArena.gd")
	var raw_count := 0
	var lines := src.split("\n")
	for ln in lines:
		if "get_tree().create_timer(" in ln and not "create_timer(duration_sec, false," in ln:
			raw_count += 1
	_assert(raw_count == 0, "GameArena.gd uses pausable _gameplay_timer() exclusively (raw count=%d)" % raw_count)

	# 2. Live SceneTree pause verification: a pausable timer (process_always=false) MUST freeze while tree is paused
	var fired := {"val": false}
	get_tree().paused = true
	var t_pausable := get_tree().create_timer(0.05, false)
	t_pausable.timeout.connect(func(): fired["val"] = true)
	await get_tree().create_timer(0.14, true).timeout
	_assert(not bool(fired["val"]) and t_pausable.time_left > 0.01, "Pausable gameplay timer stays frozen while get_tree().paused == true")

	get_tree().paused = false
	await get_tree().create_timer(0.12, true).timeout
	_assert(bool(fired["val"]), "Pausable gameplay timer resumes and completes cleanly after unpausing")
	t_pausable = null

	# 3. AudioManager true pause state toggles cleanly
	AudioManager.set_game_paused(true)
	_assert(AudioManager.is_game_paused(), "AudioManager enters paused state cleanly")
	AudioManager.set_game_paused(false)
	_assert(not AudioManager.is_game_paused(), "AudioManager exits paused state cleanly")
