extends Node

## Headless verification test for Firewall Breakers Week 1 (MP-2 Data Layer & MP-3 Attack Units / 200 Pool / Targeting Hooks).

var _errors: Array[String] = []


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append(msg)
		push_error("ASSERT FAILED: %s" % msg)


func _ready() -> void:
	# Watchdog so test never hangs if a signal/loop stalls
	get_tree().create_timer(15.0).timeout.connect(func() -> void:
		push_error("WATCHDOG TIMEOUT in verify_mp2_mp3")
		get_tree().quit(2)
	)
	call_deferred("_run_tests")


func _run_tests() -> void:
	await get_tree().process_frame

	# --- 1. MP-2 Catalogs & Mission/Layout Resources ---
	var unit_cat: Array[AttackUnitData] = GameState.get_attack_unit_catalog()
	var expected_units: Array[String] = [
		"phishing_bait", "ddos_swarm", "sql_injection", "worm", "mini_worm", "trojan", "data_exfiltrator"
	]
	for uid: String in expected_units:
		var ud: AttackUnitData = GameState.get_attack_unit_data(uid)
		_assert(ud != null, "Missing AttackUnitData for '%s' (catalog count=%d)" % [uid, unit_cat.size()])
		if ud != null:
			if uid == "mini_worm":
				_assert(ud.deploy_cost == 0, "mini_worm deploy_cost should be 0, got %d" % ud.deploy_cost)
			else:
				_assert(ud.deploy_cost > 0, "%s deploy_cost should be > 0, got %d" % [uid, ud.deploy_cost])
			_assert(not ud.defender_counter_tip.is_empty(), "%s missing defender_counter_tip" % uid)

	var ability_cat: Array[AbilityData] = GameState.get_ability_catalog()
	for aid: String in ["scan", "spoof", "pivot", "obfuscate", "exfil"]:
		var ab: AbilityData = GameState.get_ability_data(aid)
		_assert(ab != null, "Missing AbilityData for '%s' (count=%d)" % [aid, ability_cat.size()])
		if ab != null:
			_assert(ab.ep_cost > 0, "%s ep_cost should be > 0" % aid)
			_assert(not ab.defender_note.is_empty(), "%s missing defender_note" % aid)

	for mpath: String in ["res://data/missions/mission_01.tres", "res://data/missions/mission_02.tres"]:
		var m: MissionData = ResourceLoader.load(mpath) as MissionData
		_assert(m != null, "Failed to load MissionData: %s" % mpath)
		if m != null:
			_assert(m.defender_layout != null, "%s defender_layout is null" % mpath)
			_assert(not m.defender_layout.placements.is_empty(), "%s defender_layout placements empty" % mpath)

	# --- 2. Load Level01 & verify RouteManager.get_next_zone_progress ---
	GameState.sandbox_mode = true
	var lvl_scene: PackedScene = load("res://scenes/levels/level_01.tscn") as PackedScene
	_assert(lvl_scene != null, "Failed to load level_01.tscn")
	var level: Node = lvl_scene.instantiate()
	add_child(level)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().paused = false

	var rm: RouteManager = level.get_node_or_null("MapRoot/RouteManager") as RouteManager
	_assert(rm != null, "MapRoot/RouteManager not found in level_01.tscn")
	var north_info: RouteManager.RouteInfo = rm.get_route("north") if rm != null else null
	_assert(north_info != null and north_info.path_2d != null, "Route 'north' Path2D missing")

	var hop1: Dictionary = rm.get_next_zone_progress("north", 10.0)
	_assert(bool(hop1.get("found", false)), "Expected next zone along 'north' from progress 10.0")
	_assert(float(hop1.get("progress", 0.0)) > 10.0, "Next zone progress should exceed 10.0")

	# --- 3. MP-3 AttackUnitPool (prewarm, 200 cap, release, Worm split) ---
	var pool: AttackUnitPool = AttackUnitPool.new()
	pool.prewarm(40)
	var st_pre: Dictionary = pool.get_stats()
	_assert(int(st_pre["idle"]) == 40 and int(st_pre["active"]) == 0, "Prewarm stats mismatch: %s" % str(st_pre))

	var swarm_data: AttackUnitData = GameState.get_attack_unit_data("ddos_swarm")
	for i: int in range(200):
		var u: AttackUnitBase = pool.spawn_unit(north_info.path_2d, swarm_data, 5.0 + float(i) * 0.5, "north")
		_assert(u != null, "Pool returned null at unit index %d" % i)
	var st_200: Dictionary = pool.get_stats()
	_assert(int(st_200["active"]) == 200 and int(st_200["total"]) == 200, "Expected 200 active units: %s" % str(st_200))

	var overflow_u: AttackUnitBase = pool.spawn_unit(north_info.path_2d, swarm_data, 1.0, "north")
	_assert(overflow_u == null, "Expected null when spawning 201st unit past pool cap 200")

	pool.release_all()
	var st_rel: Dictionary = pool.get_stats()
	_assert(int(st_rel["active"]) == 0 and int(st_rel["idle"]) == 200, "Release stats mismatch: %s" % str(st_rel))

	# Test Worm death -> spawns 2 mini_worm from pool
	var worm_data: AttackUnitData = GameState.get_attack_unit_data("worm")
	var mini_data: AttackUnitData = GameState.get_attack_unit_data("mini_worm")
	var worm_u: AttackUnitBase = pool.spawn_unit(north_info.path_2d, worm_data, 25.0, "north")
	_assert(worm_u != null, "Failed to spawn worm")
	var mini_spawned: Array[AttackUnitBase] = []
	worm_u.died.connect(func(dead_u: AttackUnitBase) -> void:
		if dead_u.can_split_on_death():
			for s_i: int in range(dead_u.data.split_count):
				var mw: AttackUnitBase = pool.spawn_unit(north_info.path_2d, mini_data, maxf(0.0, dead_u.progress - float(s_i) * 14.0), dead_u.route_id)
				if mw != null:
					mini_spawned.append(mw)
	)
	worm_u.take_damage(999.0, "waf", true)
	_assert(mini_spawned.size() == 2, "Expected 2 mini_worm children on Worm death, got %d" % mini_spawned.size())
	pool.release_all()

	# --- 4. SPOOF, OBFUSCATE, TowerReveal, EXFIL ---
	var revealed_events: Array = []
	Events.control_revealed.connect(func(t: Node, tid: String) -> void:
		revealed_events.append([t, tid])
	)
	var spotted_events: Array = []
	Events.unit_spotted.connect(func(u_node: Node, tid: String) -> void:
		spotted_events.append([u_node, tid])
	)
	var target_events: Array = []
	Events.unit_reached_target.connect(func(u_node: Node, uid_s: String, dest: String) -> void:
		target_events.append([u_node, uid_s, dest])
	)

	var email_data: TowerData = GameState.get_tower_data("email_filter")
	_assert(email_data != null, "Missing email_filter TowerData")
	var tower_scene: PackedScene = load("res://scenes/towers/tower_base.tscn") as PackedScene
	var tower: TowerBase = tower_scene.instantiate() as TowerBase
	var towers_node: Node = level.get_node("MapRoot/Towers")
	towers_node.add_child(tower)
	tower.setup(email_data, Vector2i(10, 10))
	var test_pos: Vector2 = north_info.path_2d.to_global(north_info.path_2d.curve.sample_baked(40.0))
	tower.global_position = test_pos + Vector2(8.0, 8.0)

	tower.set_revealed_to_attacker(false)
	_assert(tower.sprite.visible == false, "Hidden tower sprite should be invisible")
	tower.set_revealed_to_attacker(true, 1.0)
	_assert(tower.sprite.visible == true, "Revealed tower sprite should be visible")
	_assert(revealed_events.size() == 1, "Expected 1 control_revealed event, got %d" % revealed_events.size())

	var phish_data: AttackUnitData = GameState.get_attack_unit_data("phishing_bait")
	var phish_u: AttackUnitBase = pool.spawn_unit(north_info.path_2d, phish_data, 40.0, "north")
	await get_tree().process_frame
	_assert(tower._pick_target() == phish_u, "Email Filter should target un-spoofed Phishing Bait in range")
	phish_u.apply_spoof(4.0)
	_assert(phish_u.is_immune_to_tower("email_filter"), "Spoofed unit should be immune to email_filter")
	_assert(phish_u.is_immune_to_tower("packet_filter"), "Spoofed unit should be immune to packet_filter")
	_assert(tower._pick_target() == null, "Email Filter should ignore SPOOFED unit in _pick_target()")

	var trojan_data: AttackUnitData = GameState.get_attack_unit_data("trojan")
	var trojan_u: AttackUnitBase = pool.spawn_unit(north_info.path_2d, trojan_data, 45.0, "north")
	trojan_u.apply_obfuscate(5.0)
	_assert(not trojan_u.is_targetable_by(true), "Obfuscated unit should resist reveals_hidden targeting")
	trojan_u.notify_spotted_by("ids_ips")
	_assert(spotted_events.is_empty(), "Obfuscated unit should not emit unit_spotted")

	var exfil_data: AttackUnitData = GameState.get_attack_unit_data("data_exfiltrator")
	var south_info: RouteManager.RouteInfo = rm.get_route("south")
	var exfil_u: AttackUnitBase = pool.spawn_unit(south_info.path_2d, exfil_data, 50.0, "south", "database")
	var exfil_done := [false]
	exfil_u.exfil_completed.connect(func(_u: AttackUnitBase) -> void:
		exfil_done[0] = true
	)
	_assert(not exfil_u.start_exfil("perimeter", 0.15), "EXFIL must fail outside database zone")
	_assert(exfil_u.start_exfil("database", 0.04), "EXFIL must succeed inside database zone")
	await get_tree().create_timer(0.12).timeout
	_assert(exfil_done[0], "EXFIL channel should emit exfil_completed after duration")
	_assert(target_events.size() >= 1, "EXFIL completion should emit Events.unit_reached_target")

	# --- Cleanup ---
	GameState.sandbox_mode = false
	pool.release_all()
	pool.dispose_all()
	level.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	if _errors.is_empty():
		print("VERIFY_MP2_MP3_PASS: units=%d abilities=%d pool_peak=200 errors=0" % [unit_cat.size(), ability_cat.size()])
		get_tree().quit(0)
	else:
		print("VERIFY_MP2_MP3_FAIL: errors=%d" % _errors.size())
		get_tree().quit(1)
