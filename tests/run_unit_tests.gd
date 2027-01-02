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
	_test_telemetry_client_sdk()
	_test_rendering_core_dual_profiles_and_optimization()
	_test_neck_chain_teleport_targeting_and_charted_world_road()
	_test_alternating_camp_sides_and_border_rotation()
	_test_random_40_arena_rotation_and_mawa_dialogue_engine()
	_test_studio_audio_buses_ducking_impact_flash_and_ui_juice()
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
	# 1. Infinite Procedural Ladder: 12 Tiers x 10 Divisions (10 -> 1) + Procedural Ascension ★1..★∞!
	var d0 := LeagueSeasonSystem.describe_step(0)
	var d9 := LeagueSeasonSystem.describe_step(9)
	var d10 := LeagueSeasonSystem.describe_step(10)
	var d119 := LeagueSeasonSystem.describe_step(119)
	var d120 := LeagueSeasonSystem.describe_step(120)
	var d250 := LeagueSeasonSystem.describe_step(250)
	_assert(str(d0["display_name"]) == "Bronze 10" and int(d0["division"]) == 10, "Step 0 maps to Bronze 10")
	_assert(str(d9["display_name"]) == "Bronze 1" and bool(d9["is_boss_gate"]), "Step 9 maps to Bronze 1 (Boss Gate)")
	_assert(str(d10["display_name"]) == "Argent 10" and int(d10["division"]) == 10, "Step 10 maps to Argent 10")
	_assert(str(d119["display_name"]) == "GOD 1" and bool(d119["is_boss_gate"]), "Step 119 maps to GOD 1 (Final Pre-Infinite Boss Gate)")
	_assert(bool(d120["is_infinite"]) and int(d120["ascension_star"]) == 1, "Step 120 enters Infinite Procedural Ascension ★1")
	_assert(bool(d250["is_infinite"]) and int(d250["ascension_star"]) == 131 and int(d250["promote_pts"]) <= 84, "Procedural Ascension ★131 scales smoothly with achievable threshold")

	# 2. 10-race promotion (+1), Super-Saut (+2) & Blitz (+3) + Arrival Shield!
	var rp: Dictionary = {"global_step": 0, "season_races": 0, "season_points": 0, "trophies": 120, "season_number": 1}
	var pp: Dictionary = {"xp": 500, "mawa_coins": 200}
	var last_r: Dictionary = {}
	for i in range(10):
		last_r = LeagueSeasonSystem.apply_race_to_season(rp, pp, 1 if i < 5 else 4, 4, false, false) # 50 pts >= 40 promote
	_assert(bool(last_r.get("season_completed", false)) and str(last_r.get("season_outcome", "")) == "promoted", "10-race Bronze 10 tour with 50/40 pts triggers PROMOTION (+1 -> Bronze 9)")
	_assert(int(rp["global_step"]) == 1 and int(rp["division"]) == 9 and int(rp["season_races"]) == 0, "Promotion advances global_step to 1 (Bronze 9) and resets 0/10 counter")
	_assert(int(pp["mawa_coins"]) > 200 and int(pp["xp"]) > 500, "Promotion awards bonus Coins and XP")

	# Super-Saut (+2) & Blitz (+3): 10 straight wins (100 pts) jumps +3 divisions!
	for i in range(10):
		last_r = LeagueSeasonSystem.apply_race_to_season(rp, pp, 1, 4, false, false)
	_assert(str(last_r.get("season_outcome", "")) == "blitz_promoted" and int(last_r.get("steps_jumped", 0)) == 3 and int(rp["global_step"]) == 4, "10-win Blitz tour jumps +3 divisions cleanly (Bronze 9 -> Bronze 6)")

	# Early Lock-In ("Valider la Montée (+1) maintenant" after 6 wins = 60/42 pts)
	for i in range(6):
		LeagueSeasonSystem.apply_race_to_season(rp, pp, 1, 4, false, false)
	_assert(LeagueSeasonSystem.can_lock_promotion_early(rp), "Player who hits promote threshold at Race 6/10 can lock in promotion early")
	var lock_res := LeagueSeasonSystem.lock_promotion_early(rp, pp)
	_assert(bool(lock_res.get("ok", false)) and int(rp["global_step"]) == 5 and int(rp["season_races"]) == 0, "Early lock-in promotes +1 division and resets 0/10 tour cleanly")

	# 3. Arrival Shield absorbs first relegation in Argent 10 (step 10), then second fail relegates to Bronze 1 (step 9)!
	rp = {"global_step": 10, "arrival_shield": true, "season_races": 0, "season_points": 0, "trophies": 400, "season_number": 4}
	var xp_before_sh := int(pp["xp"])
	for i in range(10):
		last_r = LeagueSeasonSystem.apply_race_to_season(rp, pp, 4, 4, false, false)
	_assert(str(last_r.get("season_outcome", "")) == "shield_saved" and int(rp["global_step"]) == 10 and not bool(rp["arrival_shield"]), "Arrival Shield absorbs first relegation in Argent 10 and consumes shield")
	_assert(int(pp["xp"]) < xp_before_sh, "Shielded failed tour still deducts XP penalty")
	var xp_before_rel := int(pp["xp"])
	for i in range(10):
		last_r = LeagueSeasonSystem.apply_race_to_season(rp, pp, 4, 4, false, false)
	_assert(str(last_r.get("season_outcome", "")) == "relegated" and int(rp["global_step"]) == 9, "Second failed tour below stay_pts relegates Argent 10 -> Bronze 1")
	_assert(int(pp["xp"]) < xp_before_rel, "Relegation applies heavy XP penalty")

	# 4. Procedural Mutators & Turn-10 Midgame Cataclysm!
	var mut_bronze := MatchMutatorDirector.roll_mutators_for_match(0, 0, 1, 1, "auto_league")
	var mut_or := MatchMutatorDirector.roll_mutators_for_match(2, 20, 1, 1, "auto_league")
	var mut_myth := MatchMutatorDirector.roll_mutators_for_match(10, 100, 1, 1, "auto_league")
	var mut_asc := MatchMutatorDirector.roll_mutators_for_match(14, 122, 2, 3, "auto_league")
	_assert(mut_bronze.is_empty() and mut_or.size() == 1 and mut_myth.size() == 2 and mut_asc.size() == 3, "Mutators scale cleanly from 0 (Bronze) -> 1 (Or) -> 2 (Mythique) -> 3 (Ascension ★3)")
	var conflict_found := MatchMutatorDirector.has_mutator(mut_asc, "wall_scarcity") and MatchMutatorDirector.has_mutator(mut_asc, "fortress_walls")
	_assert(not conflict_found, "Conflicting mutators (wall_scarcity + fortress_walls) never co-exist")

	# 5. Rival Némésis Bounty & Boss Guardian Gate + Grandmaster Diplomacy & Adaptive Player Habit Profiling!
	var logic := BoardLogic.new()
	var slots := _make_slots(4)
	slots[0]["is_bot"] = false
	for si in range(1, 4):
		slots[si]["is_bot"] = true
	logic.setup_game(slots, 5, true, "ciel_eternel", false, 777, false)
	logic.apply_mutators(mut_myth)
	logic.turn_counter = 10
	var cata := logic.trigger_midgame_cataclysm()
	_assert(bool(cata.get("triggered", false)), "Turn-10 Midgame Cataclysm fires symmetrically in Mythique+")

	var dip := BotDiplomacyDirector.new()
	var high_rp: Dictionary = {"global_step": 109, "season_races": 9, "season_points": 70, "trophies": 5500, "win_streak": 3, "season_grudges": {"rouge": 4.5}}
	LeagueSeasonSystem.update_player_habits(high_rp, {"center_rush": 0.9, "gift_greed": 0.9, "early_wall": 0.2, "weapon_aggr": 0.8, "right_flank_bias": 0.8})
	var tp := LeagueSeasonSystem.roll_match_table_profile(high_rp, "auto_league")
	_assert(bool(tp.get("is_boss_match", false)) and not (tp.get("boss_guardian", {}) as Dictionary).is_empty(), "Division 1 Race 10 triggers League Boss Guardian match")
	tp["coalition_chance"] = 1.0
	dip.setup_match(logic.players, tp, false)
	_assert(dip.bot_profiles.size() == 3 and dip.boss_slot_id == 1, "BotDiplomacyDirector designates Boss Guardian + Hybrid Archetypes in Mythique")
	# Move human close to finish -> triggers live Coalition / 3v1 Royal Hunt against human!
	logic.players[0]["pos"] = Vector2i(4, 6)
	dip.coalition_cooldown_turns = 0
	dip.on_turn_tick(logic, 1)
	_assert(dip.coalition_active and dip.coalition_target == 0 and dip.coalition_members.size() >= 2, "Bots dynamically form a 2v1 Coalition or 3v1 Chasse Royale against leading human")
	var drama1 := dip.pop_drama_events()
	_assert(not drama1.is_empty(), "Boss/Coalition/Royal Hunt emits contextual drama banter")
	# Friendly fire inside coalition triggers live dispute & breakup!
	var m0 := dip.coalition_members[0]
	var m1 := dip.coalition_members[1]
	dip.add_grudge(m0, m1, 2.5, logic.players)
	_assert(not dip.coalition_active, "Friendly fire inside a coalition breaks the pact immediately")
	var drama2 := dip.pop_drama_events()
	_assert(not drama2.is_empty() and str(drama2[0]["kind"]) == "coalition_dispute", "Broken coalition emits hilarious dispute dialogue between bots")
	# Adaptive Depth-3 Grandmaster BotAI stays blazing fast (< 25 ms/turn) even with Habits + Power Anticipation + Hybrids!
	var t0_us := Time.get_ticks_usec()
	var act: Dictionary = {}
	for turn_i in range(12):
		var bid := 1 + (turn_i % 3)
		act = BotAI.choose_action(logic, bid, "", dip)
	var avg_ms := float(Time.get_ticks_usec() - t0_us) / 12000.0
	_assert(str(act.get("type", "")) in ["move", "wall", "power", "retrieve_wall"], "Adaptive Depth-3 BotAI returns valid action (avg=%.2f ms/turn)" % avg_ms)
	_assert(avg_ms < 25.0, "Adaptive Depth-3 BotAI turn latency stays well within 60 FPS budget (%.2f ms < 25 ms)" % avg_ms)

	# 6. ProgressionSecurity V3 anti-tamper seal catches forged global_step & season_points!
	var sec_p: Dictionary = {"mawa_coins": 500, "xp": 300}
	var sec_r: Dictionary = {"trophies": 400, "wins": 5, "matches": 8, "global_step": 4, "league_index": 0, "season_races": 2, "season_points": 20, "legend_crowns": 0}
	ProgressionSecurity.sign_profile(sec_p, sec_r)
	sec_r["season_points"] = 999
	sec_r["global_step"] = 119
	var ver := ProgressionSecurity.verify_and_sanitize(sec_p, sec_r)
	_assert(bool(ver.get("tampered", false)) and int(sec_r["season_points"]) <= 30 and int(sec_r["global_step"]) <= 7, "ProgressionSecurity V3 detects forged global_step & season_points and clamps strictly")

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

func _test_telemetry_client_sdk() -> void:
	_assert(TelemetryClient != null, "TelemetryClient autoload initialized")
	_assert(TelemetryClient.session_id.length() == 36, "TelemetryClient generates valid UUID v4 session_id")
	TelemetryClient.set_screen_context("GameArena", "ciel_eternel", "ranked")
	TelemetryClient.record_ai_turn_ms(3.2)
	for i in range(20):
		TelemetryClient.add_breadcrumb("test", "crumb_%d" % i)
	_assert(TelemetryClient._breadcrumbs.size() == TelemetryClient.MAX_BREADCRUMBS, "TelemetryClient enforces bounded 15-item breadcrumb ring buffer")
	var snap := TelemetryClient.build_session_snapshot(true)
	_assert(str(snap.get("current_screen", "")) == "GameArena" and str(snap.get("current_arena", "")) == "ciel_eternel", "TelemetryClient session snapshot reflects active screen & arena")
	_assert(float(snap.get("ai_turn_ms", 0.0)) > 0.0 and str(snap.get("session_id", "")) == TelemetryClient.session_id, "TelemetryClient snapshot captures AI latency and session UUID cleanly")

func _test_rendering_core_dual_profiles_and_optimization() -> void:
	# 1. RenderingManager autoload & dual canonical profile normalization (High Quality / Performance)
	_assert(RenderingManager != null, "RenderingManager autoload initialized")
	_assert(GraphicsQualityManager.normalize_quality("high") == "high_quality" and GraphicsQualityManager.normalize_quality("high_quality") == "high_quality", "Legacy 'high' normalizes cleanly to canonical 'high_quality'")
	_assert(GraphicsQualityManager.normalize_quality("low") == "performance" and GraphicsQualityManager.normalize_quality("medium") == "performance" and GraphicsQualityManager.normalize_quality("performance") == "performance", "Legacy 'low'/'medium' normalize cleanly to canonical 'performance'")
	_assert(GraphicsQualityManager.toggle_quality("high_quality") == "performance" and GraphicsQualityManager.toggle_quality("performance") == "high_quality", "Dual graphic profiles toggle cleanly between High Quality and Performance")

	# 2. Global shader tier & backend capabilities synchronization
	var caps := RenderingManager.get_backend_capabilities()
	_assert(str(caps.get("backend_method", "")) != "" and bool(caps.get("supports_multimesh_instancing", false)), "RenderingManager detects Godot rendering backend capabilities cleanly")

	RenderingManager.apply_profile("performance", false)
	var raw_perf_gp: Variant = RenderingServer.global_shader_parameter_get(&"mawa_shader_tier")
	var perf_tier: int = int(raw_perf_gp) if raw_perf_gp != null else RenderingManager.active_shader_tier
	_assert(RenderingManager.is_performance() and perf_tier <= 1, "Performance profile sets mawa_shader_tier <= 1 globally (tier=%d)" % perf_tier)
	_assert(ArenaAssetLoader.get_max_cached_textures() == 4, "Performance profile bounds Texture Streaming VRAM LRU cap to 4 vistas")

	RenderingManager.apply_profile("high_quality", false)
	var raw_hq_gp: Variant = RenderingServer.global_shader_parameter_get(&"mawa_shader_tier")
	var hq_tier: int = int(raw_hq_gp) if raw_hq_gp != null else RenderingManager.active_shader_tier
	_assert(RenderingManager.is_high_quality() and hq_tier >= perf_tier, "High Quality profile restores elevated mawa_shader_tier (tier=%d)" % hq_tier)

	# 3. Premium Visual Identity Preservation across BOTH profiles (Environment, Lighting, PostProcessing)
	var dummy_arena_root := Node3D.new()
	add_child(dummy_arena_root)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	dummy_arena_root.add_child(we)
	var dl := DirectionalLight3D.new()
	dummy_arena_root.add_child(dl)
	var cam := Camera3D.new()
	dummy_arena_root.add_child(cam)
	var bd_mat := ShaderMaterial.new()
	bd_mat.shader = load("res://shaders/arena_world_blur.gdshader") as Shader
	var arena_cfg := ArenaCatalog.get_arena("ciel_eternel")

	RenderingManager.apply_profile("high_quality", false)
	var hq_bundle := RenderingManager.apply_arena_pipeline(dummy_arena_root, we, dl, cam, bd_mat, [], [], arena_cfg)
	var env_hq := hq_bundle["environment"] as Environment
	var hq_shadow_op := dl.shadow_opacity

	RenderingManager.apply_profile("performance", false)
	var perf_bundle := RenderingManager.apply_arena_pipeline(dummy_arena_root, we, dl, cam, bd_mat, [], [], arena_cfg)
	var env_perf := perf_bundle["environment"] as Environment
	var perf_shadow_op := dl.shadow_opacity

	_assert(env_hq.tonemap_mode == Environment.TONE_MAPPER_AGX and env_perf.tonemap_mode == Environment.TONE_MAPPER_AGX, "Both High Quality and Performance preserve identical AgX Filmic tone mapping")
	_assert(is_equal_approx(env_hq.adjustment_contrast, env_perf.adjustment_contrast) and is_equal_approx(env_hq.adjustment_saturation, env_perf.adjustment_saturation), "Both profiles preserve identical contrast & saturation grading")
	_assert(dl.shadow_enabled and hq_shadow_op >= 0.80 and perf_shadow_op >= 0.80, "Both profiles keep rich readable real-time directional shadows (hq=%.2f, perf=%.2f)" % [hq_shadow_op, perf_shadow_op])
	_assert(not env_hq.ssil_enabled and not env_hq.ssr_enabled and not env_perf.ssil_enabled and not env_perf.ssr_enabled, "PostProcessingManager strictly disables shimmer-inducing SSIL/SSR on both profiles")
	_assert(dummy_arena_root.get_node_or_null("ArenaReflectionProbe") == null and env_perf.reflected_light_source == Environment.REFLECTION_SOURCE_SKY, "Performance profile swaps ReflectionProbe for zero-cost analytical Sky IBL reflections")

	# 4. Procedural & GPU MultiMesh Instancing + LOD/Culling Optimization Layer
	var inst_root := Node3D.new()
	dummy_arena_root.add_child(inst_root)
	var shared_box := BoxMesh.new()
	shared_box.size = Vector3(0.22, 0.22, 0.22)
	var shared_mat := StandardMaterial3D.new()
	var protected_mi: MeshInstance3D = null
	for i in range(5):
		var mi := MeshInstance3D.new()
		mi.mesh = shared_box
		mi.material_override = shared_mat
		mi.position = Vector3(float(i), 0.0, 0.0)
		inst_root.add_child(mi)
		if i == 4:
			protected_mi = mi

	var opt_rep := RenderingManager.optimize_arena_geometry(inst_root, arena_cfg, [protected_mi])
	var inst_stats: Dictionary = opt_rep.get("instancing", {})
	_assert(int(inst_stats.get("batches_created", 0)) == 1 and int(inst_stats.get("instances_merged", 0)) == 4, "ProceduralInstancer3D fuses 4 static identical meshes into 1 GPU MultiMesh batch while sparing protected node")
	_assert(is_instance_valid(protected_mi) and protected_mi.visible, "Protected interactive MeshInstance3D remains intact after static MultiMesh compaction")

	# 5. Atmospheric FX GPU MultiMesh swarms (ArenaWeather3D) & live Profiler snapshot
	var weather := ArenaWeather3D.new()
	dummy_arena_root.add_child(weather)
	RenderingManager.apply_profile("high_quality", false)
	weather.setup("sanctuaire_sakura")
	var hq_swarms := weather.get_multimesh_swarm_count()
	var hq_particles := weather.get_total_particle_instances()
	RenderingManager.apply_profile("performance", false)
	var perf_particles := weather.get_total_particle_instances()
	_assert(hq_swarms >= 2 and hq_particles > perf_particles and perf_particles >= 8, "ArenaWeather3D batches swarms via MultiMeshInstance3D and scales live on profile switch (HQ=%d -> Perf=%d)" % [hq_particles, perf_particles])

	var metrics := RenderingManager.get_live_metrics()
	_assert(metrics.has("fps") and metrics.has("draw_calls") and metrics.has("vram_mb") and metrics.has("optimization"), "RenderingManager profiler exposes live FPS, draw calls, VRAM, and optimization metrics")

	dummy_arena_root.free()
	RenderingManager.apply_profile(GraphicsQualityManager.detect_recommended_quality(), false)

func _test_neck_chain_teleport_targeting_and_charted_world_road() -> void:
	# 1. Gold Chain 3D geometry strictly sits ABOVE the arm shoulders (world Y > 0.99 on flanks, never under armpits!)
	var chain_ps := load("res://assets/characters/accessories/chain_gold.glb") as PackedScene
	_assert(chain_ps != null, "chain_gold.glb PackedScene loads cleanly")
	if chain_ps != null:
		var chain_inst := chain_ps.instantiate()
		var chain_mi: MeshInstance3D = null
		for ch in chain_inst.get_children():
			if ch is MeshInstance3D:
				chain_mi = ch as MeshInstance3D
				break
		if chain_mi == null and chain_inst is MeshInstance3D:
			chain_mi = chain_inst as MeshInstance3D
		_assert(chain_mi != null and chain_mi.mesh != null, "chain_gold.glb contains valid 3D mesh")
		if chain_mi != null and chain_mi.mesh != null:
			var arr := chain_mi.mesh.surface_get_arrays(0)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var min_flank_world_y := 99.0
			var max_flank_world_y := -99.0
			var sum_flank_world_y := 0.0
			var flank_count := 0
			var min_front_world_y := 99.0
			for v: Vector3 in verts:
				var world_y := 0.86 + v.y # NECK socket rests at world Y = 0.86
				if absf(v.x) > 0.34 and absf(v.z) < 0.08:
					flank_count += 1
					sum_flank_world_y += world_y
					min_flank_world_y = minf(min_flank_world_y, world_y)
					max_flank_world_y = maxf(max_flank_world_y, world_y)
				if absf(v.x) < 0.08 and v.z > 0.34:
					min_front_world_y = minf(min_front_world_y, world_y)
			var avg_flank_world_y := (sum_flank_world_y / float(flank_count)) if flank_count > 0 else 0.0
			# Arm shoulder slope sits below Y=0.90 at |x|>0.34 (crease Y=0.952); eyewear temple arms sit at Y=1.033
			_assert(
				flank_count > 0 and avg_flank_world_y > 0.955 and min_flank_world_y > 0.900 and max_flank_world_y < 1.032,
				"Gold chain lateral flanks rest strictly ABOVE arm shoulders and BELOW eyewear temples (avg Y=%.3f, min Y=%.3f, max Y=%.3f)" % [avg_flank_world_y, min_flank_world_y, max_flank_world_y]
			)
			_assert(min_front_world_y < 0.78 and min_front_world_y > 0.68, "Gold chain drapes naturally on front upper chest below mouth (min front Y=%.3f)" % min_front_world_y)
		chain_inst.free()

	# 2. Teleportation power has target == 'tile' so clicking the bonus enters POWER_TILE targeting mode with clickable portals!
	var tp_info := GameState.get_power_info("teleport")
	_assert(str(tp_info.get("target", "")) == "tile", "Teleport power specifies target='tile' so interactive board destinations activate on click")

	# 3. AAA Charted 40-World Progression Road & Locked League AI
	_assert(LeagueSeasonSystem.WORLD_PROGRESSION_ROAD.size() == 40, "Charted World Road maps all 40 canonical worlds")
	var seen_aids: Dictionary = {}
	var prev_step := -1
	var all_valid_road := true
	for entry: Dictionary in LeagueSeasonSystem.WORLD_PROGRESSION_ROAD:
		var aid := str(entry.get("arena_id", ""))
		var u_step := int(entry.get("unlock_step", -1))
		if not ArenaCatalog.is_valid_arena_id(aid) or seen_aids.has(aid) or u_step < prev_step:
			all_valid_road = false
			break
		seen_aids[aid] = true
		prev_step = u_step
	_assert(all_valid_road and seen_aids.size() == 40, "All 40 worlds in WORLD_PROGRESSION_ROAD are unique, valid, and monotonically ordered")

	var test_rp: Dictionary = {"global_step": 0, "highest_step": 0, "season_races": 0, "season_points": 0}
	var test_pp: Dictionary = {"xp": 200, "mawa_coins": 300}
	LeagueSeasonSystem.ensure_season_fields(test_rp)
	_assert(LeagueSeasonSystem.get_unlocked_worlds(test_rp).size() == 1 and LeagueSeasonSystem.resolve_charted_arena_id(test_rp) == "ciel_eternel", "Starter Bronze 10 player begins strictly in World #1 (ciel_eternel)")
	var nxt_w := LeagueSeasonSystem.get_next_locked_world(test_rp)
	_assert(str(nxt_w.get("arena_id", "")) == "sanctuaire_sakura" and int(nxt_w.get("unlock_step", -1)) == 1, "Next locked world at Bronze 10 is Sanctuaire Sakura (unlocked at Bronze 9)")

	# Winning a 10-race Bronze 10 tour promotes to Bronze 9 (step 1) and unlocks World #2 (Sanctuaire Sakura)!
	var promo_res: Dictionary = {}
	for _r in range(10):
		promo_res = LeagueSeasonSystem.apply_race_to_season(test_rp, test_pp, 2, 4) # 10 * 6 = 60 pts -> Super-Saut +2 (step 2: unlocks Sakura & Jungle Royale!)
	var newly_disc: Array = promo_res.get("newly_unlocked_worlds", [])
	_assert(newly_disc.size() == 2 and str((newly_disc[0] as Dictionary).get("arena_id", "")) == "sanctuaire_sakura", "Promotion automatically unlocks new worlds along the charted path (%d worlds discovered)" % newly_disc.size())
	_assert(LeagueSeasonSystem.resolve_charted_arena_id(test_rp) == "jungle_royale", "Advancing to step 2 automatically moves the player's charted stage arena to World #3 (jungle_royale)")

	# Manual AI difficulty & manual arena override remain strictly locked (arenas rotate randomly across all 40 worlds!)
	var saved_mode := GameState.game_mode
	var saved_rp := GameState.ranked_profile.duplicate(true)
	var saved_abag: Array = (GameState.player_profile.get("arena_rotation_bag", []) as Array).duplicate(true)
	var saved_last_a := str(GameState.player_profile.get("last_random_arena_id", ""))
	var saved_act_a := GameState.active_arena_id
	var saved_sel_a := GameState.selected_arena_id
	GameState.game_mode = "ranked"
	GameState.ranked_profile["global_step"] = 0
	GameState.ranked_profile["highest_step"] = 0
	GameState.set_bot_difficulty("detente")
	_assert(GameState.bot_difficulty == "auto_league", "Manual AI difficulty selection is locked strictly to 'auto_league'")
	GameState.set_selected_arena("arene_galactique")
	_assert(GameState.selected_arena_id == ArenaCatalog.RANDOM_ID, "Manual arena picking stays locked to automatic random rotation")
	var resolved_a := GameState.resolve_active_arena()
	_assert(ArenaCatalog.is_valid_arena_id(str(resolved_a.get("id", ""))), "Automatic random arena resolver returns a valid canonical world from the 40-world catalog")
	GameState.ranked_profile = saved_rp
	GameState.game_mode = saved_mode
	GameState.player_profile["arena_rotation_bag"] = saved_abag
	GameState.player_profile["last_random_arena_id"] = saved_last_a
	GameState.active_arena_id = saved_act_a
	GameState.selected_arena_id = saved_sel_a
	GameState.save_player_profile()

func _test_alternating_camp_sides_and_border_rotation() -> void:
	# 1. All 4 cardinal rotations in 4P place Seat 0 on N/E/S/W with opposite goal borders & distinct rival camps
	var expected_p0_pos := [Vector2i(4, 0), Vector2i(8, 4), Vector2i(4, 8), Vector2i(0, 4)]
	var expected_p0_axis := ["y", "x", "y", "x"]
	var expected_p0_goal := [8, 0, 0, 8]
	var all_4p_ok := true
	for rot in range(4):
		var b := BoardLogic.new()
		b.setup_game(_make_slots(4), 5, false, "ciel_eternel", false, 100 + rot, false, "ffa", rot, false)
		var p0 := b.players[0]
		if p0["pos"] != expected_p0_pos[rot] or str(p0["goal_axis"]) != expected_p0_axis[rot] or int(p0["goal_val"]) != expected_p0_goal[rot]:
			all_4p_ok = false
		if b.shortest_distance_to_goal(0) != 8:
			all_4p_ok = false
		var goals_seen: Dictionary = {}
		for pl in b.players:
			goals_seen["%s_%d" % [str(pl["goal_axis"]), int(pl["goal_val"])]] = true
		if goals_seen.size() != 4:
			all_4p_ok = false
	_assert(all_4p_ok, "All 4 camp rotations (0..3) cleanly assign N/E/S/W start & opposite goal borders to all 4 seats")

	# 2. Mirror option in 4P FFA swaps perpendicular rival sides while keeping P0 & P1 strictly opposite
	var b_norm := BoardLogic.new()
	b_norm.setup_game(_make_slots(4), 5, false, "ciel_eternel", false, 200, false, "ffa", 2, false)
	var b_mir := BoardLogic.new()
	b_mir.setup_game(_make_slots(4), 5, false, "ciel_eternel", false, 200, false, "ffa", 2, true)
	_assert(
		b_norm.players[0]["pos"] == b_mir.players[0]["pos"]
		and b_norm.players[1]["pos"] == b_mir.players[1]["pos"]
		and b_norm.players[2]["pos"] == b_mir.players[3]["pos"]
		and b_norm.players[3]["pos"] == b_mir.players[2]["pos"],
		"FFA lateral mirror swaps neighboring rival colors while preserving P0/P1 opposite camps"
	)

	# 3. 2P matches stay strictly opposite across ALL 4 rotations (N<->S and E<->W)
	var all_2p_ok := true
	for rot in range(4):
		var b2 := BoardLogic.new()
		b2.setup_game(_make_slots(2), 10, false, "ciel_eternel", false, 300 + rot, false, "ffa", rot, false)
		var p0 := b2.players[0]
		var p1 := b2.players[1]
		if str(p0["goal_axis"]) != str(p1["goal_axis"]) or int(p0["goal_val"]) == int(p1["goal_val"]):
			all_2p_ok = false
	_assert(all_2p_ok, "2P matches preserve strictly opposite starting & goal sides across all 4 camp rotations")

	# 4. 2v2 Même Camp rotates both teams cleanly across all 4 edges (including East <-> West)
	var b2c := BoardLogic.new()
	b2c.setup_game(_make_slots(4), 5, false, "ciel_eternel", false, 400, true, "2v2_camp", 1, false)
	_assert(
		b2c.players[0]["pos"] == Vector2i(8, 2) and b2c.players[2]["pos"] == Vector2i(8, 6)
		and str(b2c.players[0]["goal_axis"]) == "x" and int(b2c.players[0]["goal_val"]) == 0
		and b2c.players[1]["pos"] == Vector2i(0, 2) and b2c.players[3]["pos"] == Vector2i(0, 6)
		and str(b2c.players[1]["goal_axis"]) == "x" and int(b2c.players[1]["goal_val"]) == 8,
		"2v2_camp rotation 1 places Team 0 on East -> West (x=0) and Team 1 on West -> East (x=8)"
	)

	# 5. GameState Fair 4-Camp Bag: never repeats same side back-to-back & covers all 4 camps per 4 matches!
	var saved_bag: Array = (GameState.player_profile.get("camp_rotation_bag", []) as Array).duplicate(true)
	var saved_last := int(GameState.player_profile.get("last_camp_rotation", 0))
	var saved_mir := bool(GameState.player_profile.get("camp_mirror_toggle", false))
	var saved_tut := GameState.tutorial_match_active
	GameState.tutorial_match_active = false
	GameState.player_profile["camp_rotation_bag"] = []
	GameState.player_profile["last_camp_rotation"] = 0
	GameState._camp_layout_prepared = false

	var seq: Array[int] = []
	var no_back_to_back := true
	var prev_r := 0
	for _m in range(8):
		var lay := GameState.consume_match_camp_layout(false)
		var r := int(lay["rotation"])
		if r == prev_r:
			no_back_to_back = false
		prev_r = r
		seq.append(r)
	var first_cycle: Dictionary = {}
	var second_cycle: Dictionary = {}
	for i in range(4):
		first_cycle[seq[i]] = true
		second_cycle[seq[i + 4]] = true
	_assert(seq[0] != 0, "First match after North-only legacy state immediately rotates away from North (got rot=%d)" % seq[0])
	_assert(no_back_to_back, "Fair 4-camp bag NEVER repeats the same starting side two matches in a row")
	_assert(first_cycle.size() == 4 and second_cycle.size() == 4, "Every 4-match cycle visits all 4 cardinal camps (N/E/S/W) evenly")

	# 6. Prepare -> Consume handoff (MainMenu Loading -> GameArena) uses exact same rotation & updates slot goal_label
	var prep := GameState.prepare_next_match_camp_layout(false)
	var expected_lbl := BoardLogic.format_goal_edge_label(
		str(BoardLogic.compute_camp_starts(4, "ffa", int(prep["rotation"]), bool(prep["mirror"]))[0]["goal_axis"]),
		int(BoardLogic.compute_camp_starts(4, "ffa", int(prep["rotation"]), bool(prep["mirror"]))[0]["goal_val"])
	)
	var cons := GameState.consume_match_camp_layout(false)
	_assert(
		int(prep["rotation"]) == int(cons["rotation"])
		and bool(prep["mirror"]) == bool(cons["mirror"])
		and str(GameState.slot_configs[0]["goal_label"]) == expected_lbl,
		"MainMenu loading preview & GameArena consume the exact same camp layout and synced goal_label"
	)

	# 7. Tutorial strictly stays on canonical North -> South (rot=0)
	GameState.tutorial_match_active = true
	var tut_lay := GameState.consume_match_camp_layout(false)
	_assert(int(tut_lay["rotation"]) == 0 and not bool(tut_lay["mirror"]), "Tutorial match strictly locks canonical North -> South camp (rot=0)")

	# Restore persisted state cleanly
	GameState.tutorial_match_active = saved_tut
	GameState.player_profile["camp_rotation_bag"] = saved_bag
	GameState.player_profile["last_camp_rotation"] = saved_last
	GameState.player_profile["camp_mirror_toggle"] = saved_mir
	GameState._camp_layout_prepared = false
	GameState.save_player_profile()

func _test_random_40_arena_rotation_and_mawa_dialogue_engine() -> void:
	# 1. Fair 40-Arena Random Bag: covers all 40 unique worlds per 40-match cycle with ZERO back-to-back repeats!
	var saved_abag: Array = (GameState.player_profile.get("arena_rotation_bag", []) as Array).duplicate(true)
	var saved_last_a := str(GameState.player_profile.get("last_random_arena_id", ""))
	var saved_act_a := GameState.active_arena_id
	var saved_sel_a := GameState.selected_arena_id
	var saved_mode := GameState.game_mode
	var saved_tut := GameState.tutorial_match_active

	GameState.tutorial_match_active = false
	GameState.game_mode = "ranked"
	GameState.player_profile["arena_rotation_bag"] = []
	GameState.player_profile["last_random_arena_id"] = "ciel_eternel"
	GameState.active_arena_id = "ciel_eternel"

	var cycle1: Dictionary = {}
	var cycle2: Dictionary = {}
	var prev_aid := "ciel_eternel"
	var no_repeat_80 := true
	var first_diff_from_start := false
	for i in range(80):
		var a := GameState.resolve_active_arena()
		var aid := str(a.get("id", ""))
		if i == 0 and aid != "ciel_eternel":
			first_diff_from_start = true
		if aid == prev_aid or not ArenaCatalog.is_valid_arena_id(aid):
			no_repeat_80 = false
		prev_aid = aid
		if i < 40:
			cycle1[aid] = true
		else:
			cycle2[aid] = true

	_assert(first_diff_from_start, "First random arena roll immediately varies away from the previous world")
	_assert(no_repeat_80, "Fair 40-arena bag NEVER repeats the same world twice in a row across 80 consecutive matches")
	_assert(cycle1.size() == 40 and cycle2.size() == 40, "Every 40-match cycle visits all 40 unique worlds evenly (%d / %d)" % [cycle1.size(), cycle2.size()])

	# Tutorial strictly remains on ciel_eternel
	GameState.tutorial_match_active = true
	var tut_a := GameState.resolve_active_arena()
	_assert(str(tut_a.get("id", "")) == ArenaCatalog.DEFAULT_ARENA_ID, "Tutorial match strictly keeps Ciel Éternel")

	# Restore persisted arena state cleanly
	GameState.tutorial_match_active = saved_tut
	GameState.game_mode = saved_mode
	GameState.player_profile["arena_rotation_bag"] = saved_abag
	GameState.player_profile["last_random_arena_id"] = saved_last_a
	GameState.active_arena_id = saved_act_a
	GameState.selected_arena_id = saved_sel_a
	GameState.save_player_profile()

	# 2. MawaDialogueEngine + 2,250-Line fr-GA JSON Database Integrity
	var eng := MawaDialogueEngine.new()
	_assert(eng.ensure_loaded(), "MawaDialogueEngine cleanly loads res://data/dialogues/mawa_rivals_dialogues_2250.json")
	var sids := eng.get_situation_ids()
	_assert(sids.size() == 45, "MawaDialogueEngine exposes all 45 contextual situations (got %d)" % sids.size())
	_assert(eng.get_total_expression_count() == 2250, "MawaDialogueEngine exposes exact 2,250 expressions (got %d)" % eng.get_total_expression_count())

	# Every single one of the 45 situations is mapped in DialogueDirector.SITUATION_UI_META
	var all_45_mapped := true
	for sid in sids:
		if not DialogueDirector.SITUATION_UI_META.has(sid):
			all_45_mapped = false
			break
	_assert(all_45_mapped, "All 45 MawaDialogueEngine situations have UI styling metadata in DialogueDirector")

	# Strict anti-repeat check: 12 consecutive picks for the same speaker on the same situation NEVER repeat!
	eng.reset_match()
	var seen_eids: Dictionary = {}
	var max_line_len := 0
	for _k in range(12):
		var pick := eng.pick_expression("banana_trigger", "bleu")
		var eid := str(pick.get("id", ""))
		var txt := str(pick.get("text", ""))
		if not eid.is_empty():
			seen_eids[eid] = true
		max_line_len = maxi(max_line_len, txt.length())
	_assert(seen_eids.size() == 12, "MawaDialogueEngine anti-repeat guarantees 12/12 distinct expressions per speaker (%d)" % seen_eids.size())
	_assert(max_line_len > 0 and max_line_len <= 64, "MawaDialogueEngine expressions stay crisp 1-line bubbles (max=%d chars)" % max_line_len)

	# Async priority queue + cooldown dispatch test on MawaDialogueEngine
	eng.reset_match()
	var captured_async: Array[Dictionary] = []
	eng.dialogue_ready.connect(func(spk: String, dlg: Dictionary) -> void:
		captured_async.append({"speaker": spk, "text": str(dlg.get("text", ""))})
	)
	eng.enqueue_event("walls_blocked", "rouge", 40, {}, "ev_low")
	eng.enqueue_event("victory_win", "bleu", 95, {}, "ev_high")
	eng._process(0.05)
	_assert(captured_async.size() == 1 and str(captured_async[0]["speaker"]) == "bleu", "MawaDialogueEngine dispatches highest-priority queued event first via dialogue_ready")
	eng._process(0.50) # Still within global_min_gap (1.25s) -> must NOT fire second yet!
	_assert(captured_async.size() == 1, "MawaDialogueEngine enforces global_min_gap cooldown before dispatching next event")
	eng._process(1.00) # Total 1.55s > 1.25s -> second event dispatches!
	_assert(captured_async.size() == 2 and str(captured_async[1]["speaker"]) == "rouge", "MawaDialogueEngine dispatches second queued speaker cleanly after global_min_gap")
	eng.free()

	# 3. DialogueDirector live integration with MawaDialogueEngine (propose_situation + propose_event)
	var dd := DialogueDirector.new()
	dd.reset_match()
	var test_players := _make_slots(4)
	var emitted_bubbles: Array[Dictionary] = []
	dd.bubble_requested.connect(func(entry: Dictionary) -> void:
		emitted_bubbles.append(entry)
	)
	var ok_sit := dd.propose_situation("pistol_recoil", 0, test_players, {"force_speak": true})
	_assert(ok_sit and emitted_bubbles.size() == 1 and not str(emitted_bubbles[0].get("text", "")).is_empty(), "DialogueDirector.propose_situation emits a live fr-GA line from MawaDialogueEngine")
	dd.propose_situation_exchange([
		{"situation_id": "betrayal_action", "speaker_pid": 1},
		{"situation_id": "betrayal_victim", "speaker_pid": 2},
	], test_players, true)
	_assert(emitted_bubbles.size() == 2 and dd.get_pending_count() == 1, "DialogueDirector.propose_situation_exchange schedules 2-beat betrayal exchange cleanly")
	dd.free()

func _test_studio_audio_buses_ducking_impact_flash_and_ui_juice() -> void:
	# 1. Studio 5-Bus Layout + Master Limiter (-1 dB) + Dynamic Music Ducking
	var all_buses_present := true
	for bname in ["Master", "Music", "SFX", "Ambience", "Voice"]:
		if AudioServer.get_bus_index(bname) < 0:
			all_buses_present = false
			break
	_assert(all_buses_present, "AudioServer exposes all 5 canonical Studio buses (Master, Music, SFX, Ambience, Voice)")

	var master_idx := AudioServer.get_bus_index("Master")
	var has_limiter := false
	var ceiling_ok := false
	for ei in range(AudioServer.get_bus_effect_count(master_idx)):
		var fx := AudioServer.get_bus_effect(master_idx, ei)
		if fx is AudioEffectLimiter:
			has_limiter = true
			ceiling_ok = (fx as AudioEffectLimiter).ceiling_db <= -0.95
			break
	_assert(has_limiter and ceiling_ok, "Master bus enforces AudioEffectLimiter at -1.0 dB anti-clipping ceiling")

	AudioManager.duck_music(-4.8, 0.25)
	AudioManager._process(0.06)
	var ducked_db := AudioManager.get_music_duck_db()
	_assert(ducked_db < -2.0, "AudioManager.duck_music smoothly attenuates Music bus on high-impact events (%.2f dB)" % ducked_db)
	AudioManager._process(0.30)
	for _step in range(18):
		AudioManager._process(0.08)
	_assert(absf(AudioManager.get_music_duck_db()) < 0.15, "AudioManager Music bus smoothly recovers back to 0 dB after ducking")

	# 2. Studio Canonical Theme Resource & Button Spring Micro-Interactions
	_assert(ResourceLoader.exists("res://assets/ui/mawa_theme.tres"), "Canonical Studio Theme resource exists at res://assets/ui/mawa_theme.tres")
	var loaded_theme := load("res://assets/ui/mawa_theme.tres")
	_assert(loaded_theme is Theme, "res://assets/ui/mawa_theme.tres loads cleanly as a valid Godot 4 Theme")
	var test_btn := Button.new()
	UITheme.style_gold_button(test_btn, 20, 20)
	_assert(test_btn.has_meta("mawa_juice_bound"), "UITheme automatically binds Hover/Pressed spring micro-interactions to styled buttons")
	test_btn.free()

	# 4. Coalition diplomacy target access & alliance_success dialogue check
	var dip_test := BotDiplomacyDirector.new()
	var tp_coal := {"skill": 0.78, "league_index": 2, "depth": 2}
	var b_coal := BoardLogic.new()
	b_coal.setup_game(_make_slots(4), 5, true, "ciel_eternel", false, 777)
	dip_test.setup_match(b_coal.players, tp_coal, false)
	dip_test.coalition_active = true
	dip_test.coalition_members = [1, 2]
	dip_test.coalition_target = 0
	dip_test.record_target_blocked_by_coalition(1, dip_test.coalition_target, 2)
	_assert(dip_test.is_in_coalition(1) and dip_test.coalition_target == 0, "BotDiplomacyDirector exposes coalition_target cleanly on coalition wall blocks")

	# 3. Studio 75ms HDR Impact Flash on MawaCharacter
	var mc_scene: PackedScene = load("res://characters/core/MawaCharacter.tscn") as PackedScene
	var mc := mc_scene.instantiate() as MawaCharacter
	add_child(mc)
	mc.flash_hit(Color(1.0, 0.96, 0.88), 0.08)
	_assert(float(mc._skin_mat.get_shader_parameter("hit_flash_amount")) >= 0.99, "MawaCharacter.flash_hit triggers immediate HDR emissive impact flash on skin shader")
	remove_child(mc)
	mc.free()
