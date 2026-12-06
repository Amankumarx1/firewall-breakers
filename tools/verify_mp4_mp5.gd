extends Node

## Headless verification test for Week 2 (MP-4 DetectionManager & MP-5 DefenderAI).

var _errors: Array[String] = []


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append(msg)
		push_error("ASSERT FAILED: %s" % msg)


func _approx(a: float, b: float, eps: float = 0.05) -> bool:
	return absf(a - b) <= eps


func _ready() -> void:
	get_tree().create_timer(20.0).timeout.connect(func() -> void:
		push_error("WATCHDOG TIMEOUT in verify_mp4_mp5")
		get_tree().quit(2)
	)
	call_deferred("_run_tests")


func _run_tests() -> void:
	await get_tree().process_frame

	# --- 1. DetectionManager Tests (MP-4) ---
	DetectionManager.reset_mission(false, true)
	_assert(_approx(DetectionManager.detection, 0.0), "Start detection must be 0")
	_assert(DetectionManager.get_alert_state() == "stealth", "Start alert state must be stealth")

	var threshold_hits: Array[Array] = []
	Events.detection_threshold_crossed.connect(func(pct: int, st_name: String) -> void:
		threshold_hits.append([pct, st_name])
	)

	# Ability noise: scan (+3) + spoof (+2) + pivot (+4) = 9
	Events.ability_used.emit("scan", null)
	Events.ability_used.emit("spoof", null)
	Events.ability_used.emit("pivot", null)
	_assert(_approx(DetectionManager.detection, 9.0), "Expected 9.0%% after scan+spoof+pivot, got %.2f" % DetectionManager.detection)

	# Obfuscate halves incoming gain (+0% cost, then honeypot +10 -> +5, unit_destroyed +1 -> +0.5)
	Events.ability_used.emit("obfuscate", null)
	_assert(DetectionManager.is_obfuscated_global(), "OBFUSCATE should activate global detection dampening")
	var dummy_u: Node2D = Node2D.new()
	add_child(dummy_u)
	Events.unit_spotted.emit(dummy_u, "honeypot")
	Events.unit_destroyed.emit(dummy_u, "worm", "waf")
	_assert(_approx(DetectionManager.detection, 14.5), "Expected 14.5%% under OBFUSCATE (9 + 5 + 0.5), got %.2f" % DetectionManager.detection)
	dummy_u.queue_free()

	# Sensor cap: 7 distinct spotted units simultaneously must cap at +5%/sec (so over 0.2s * 2 steps -> <= +1.05%/0.2s * 2)
	DetectionManager.reset_mission(false, true)
	var spot_nodes: Array[Node2D] = []
	for _i: int in range(7):
		var sn: Node2D = Node2D.new()
		add_child(sn)
		spot_nodes.append(sn)
		Events.unit_spotted.emit(sn, "ids_ips")
	DetectionManager._process(0.1)
	# Refresh spot TTL mid-tick just like 0.12s tower sweep
	for sn: Node2D in spot_nodes:
		Events.unit_spotted.emit(sn, "ids_ips")
	DetectionManager._process(0.1)
	_assert(_approx(DetectionManager.detection, 1.0, 0.08), "7 spotted units over 0.2s must cap at 5%%/s -> ~1.0%%, got %.2f" % DetectionManager.detection)
	for sn: Node2D in spot_nodes:
		sn.queue_free()

	# Quiet decay after 5.0s silence: expire spot window first, wait 5.0s quiet, then 1.0s decay -> -1%
	DetectionManager.reset_mission(false, true)
	DetectionManager.add_detection(20.0, "test_seed")
	DetectionManager._process(5.0)
	_assert(_approx(DetectionManager.detection, 20.0), "Should not decay during first 5.0s silence")
	DetectionManager._process(1.0)
	_assert(_approx(DetectionManager.detection, 19.0), "Should decay -1%%/s after 5.0s silence, got %.2f" % DetectionManager.detection)

	# Hardened +25% gain
	DetectionManager.reset_mission(true, true)
	Events.ability_used.emit("scan", null)
	_assert(_approx(DetectionManager.detection, 3.75), "Hardened scan must add 3.75%%, got %.2f" % DetectionManager.detection)

	# Threshold progression (40%, 70%, 100%)
	DetectionManager.reset_mission(false, true)
	threshold_hits.clear()
	DetectionManager.add_detection(42.0, "push40")
	_assert(DetectionManager.get_alert_state() == "alerted", "42%% should be alerted")
	DetectionManager.add_detection(30.0, "push70")
	_assert(DetectionManager.get_alert_state() == "incident_declared", "72%% should be incident_declared")
	DetectionManager.add_detection(35.0, "push100")
	_assert(DetectionManager.get_alert_state() == "lockdown", "100%% should be lockdown")
	_assert(threshold_hits.size() == 3, "Expected 3 threshold signals, got %d" % threshold_hits.size())

	# --- 2. DefenderAI Deterministic & Rule Tests (MP-5) ---
	GameState.sandbox_mode = true
	var m01: MissionData = ResourceLoader.load("res://data/missions/mission_01.tres") as MissionData
	_assert(m01 != null, "mission_01.tres failed to load")

	var lvl_scene: PackedScene = load("res://scenes/levels/level_01.tscn") as PackedScene
	var level_a: Node = lvl_scene.instantiate()
	add_child(level_a)
	await get_tree().process_frame
	get_tree().paused = false

	var bm_a: BuildManager = level_a.get_node("MapRoot/BuildManager") as BuildManager
	var rm_a: RouteManager = level_a.get_node("MapRoot/RouteManager") as RouteManager
	DetectionManager.reset_mission(false, true)

	var ai_a: DefenderAI = DefenderAI.new()
	level_a.add_child(ai_a)
	ai_a.setup(m01, bm_a, rm_a)
	_assert(ai_a.get_placed_controls().size() == 4, "Standard mission_01 should deploy 4 starting controls, got %d" % ai_a.get_placed_controls().size())
	_assert(ai_a.wave_reinforce_cap == 3, "Standard wave reinforce cap should be 3")

	# Counter-pick wave 1: >50% phishing_bait on east -> email_filter on east
	for _p: int in range(6):
		ai_a.record_wave_launch("phishing_bait", "east")
	for _d: int in range(2):
		ai_a.record_wave_launch("ddos_swarm", "north")
	var w1_res: Dictionary = ai_a.on_wave_ended()
	_assert(bool(w1_res.get("placed", false)), "Wave 1 reinforcement should place")
	_assert(str(w1_res.get("tower_id", "")) == "email_filter", "Expected email_filter counter vs phishing_bait, got %s" % str(w1_res))
	_assert(str(w1_res.get("route_id", "")) == "east", "Expected east most-used route, got %s" % str(w1_res))

	# Wave 2: >50% sql_injection on south -> waf on south
	for _s: int in range(5):
		ai_a.record_wave_launch("sql_injection", "south")
	var w2_res: Dictionary = ai_a.on_wave_ended()
	_assert(str(w2_res.get("tower_id", "")) == "waf" and str(w2_res.get("route_id", "")) == "south", "Expected waf on south, got %s" % str(w2_res))

	# Wave 3: >50% worm on west -> patch_server on west
	for _w: int in range(4):
		ai_a.record_wave_launch("worm", "west")
	var w3_res: Dictionary = ai_a.on_wave_ended()
	_assert(str(w3_res.get("tower_id", "")) == "patch_server" and str(w3_res.get("route_id", "")) == "west", "Expected patch_server on west, got %s" % str(w3_res))

	# Wave 4: capped at 3 on Standard
	ai_a.record_wave_launch("trojan", "north")
	var w4_res: Dictionary = ai_a.on_wave_ended()
	_assert(not bool(w4_res.get("placed", true)) and str(w4_res.get("reason", "")) == "cap_reached", "4th wave reinforcement must hit cap 3")

	# Escalation at 40% & 70%: adds alerted control + incident controls + ISOLATE/FILTER
	DetectionManager.add_detection(42.0, "test_alert")
	var hist_40: Array[Dictionary] = ai_a.get_action_history()
	_assert(hist_40.any(func(e: Dictionary) -> bool: return e.get("event") == "alerted_40"), "Expected alerted_40 AI escalation")

	DetectionManager.add_detection(32.0, "test_incident")
	_assert(ai_a.emergency_unlocked, "70%% should unlock Defender emergency responses")
	var em_1: Dictionary = ai_a.get_active_emergency_state()
	# First emergency was ISOLATE or FILTER; trigger second right away to test both ISOLATE & FILTER!
	var em_second: Dictionary = ai_a.trigger_emergency_response()
	_assert(rm_a.get_route("north").is_isolated or rm_a.get_route("east").is_isolated or rm_a.get_route("south").is_isolated or rm_a.get_route("west").is_isolated, "ISOLATE should isolate a gateway")
	_assert(not str(em_1.get("filtered_unit_id", "")).is_empty() or em_second.get("kind") == "filter", "FILTER emergency must execute cleanly")

	# Determinism check with identical seed on fresh Level01
	var pos_list_a: Array[Vector2i] = []
	for t: TowerBase in ai_a.get_placed_controls():
		pos_list_a.append(t.grid_pos)

	level_a.queue_free()
	await get_tree().process_frame

	var level_b: Node = lvl_scene.instantiate()
	add_child(level_b)
	await get_tree().process_frame
	get_tree().paused = false
	var bm_b: BuildManager = level_b.get_node("MapRoot/BuildManager") as BuildManager
	var rm_b: RouteManager = level_b.get_node("MapRoot/RouteManager") as RouteManager
	DetectionManager.reset_mission(false, true)
	var ai_b: DefenderAI = DefenderAI.new()
	level_b.add_child(ai_b)
	ai_b.setup(m01, bm_b, rm_b)
	for _p: int in range(6):
		ai_b.record_wave_launch("phishing_bait", "east")
	for _d: int in range(2):
		ai_b.record_wave_launch("ddos_swarm", "north")
	ai_b.on_wave_ended()
	for _s: int in range(5):
		ai_b.record_wave_launch("sql_injection", "south")
	ai_b.on_wave_ended()
	for _w: int in range(4):
		ai_b.record_wave_launch("worm", "west")
	ai_b.on_wave_ended()
	ai_b.record_wave_launch("trojan", "north")
	ai_b.on_wave_ended()
	DetectionManager.add_detection(42.0, "test_alert")
	DetectionManager.add_detection(32.0, "test_incident")
	var pos_list_b: Array[Vector2i] = []
	for t2: TowerBase in ai_b.get_placed_controls():
		pos_list_b.append(t2.grid_pos)
	_assert(pos_list_a == pos_list_b, "Seeded DefenderAI must be 100%% deterministic (%s vs %s)" % [str(pos_list_a), str(pos_list_b)])

	# Hardened check (+2 starting controls = 6, cap = 5, cd = 24s)
	level_b.queue_free()
	await get_tree().process_frame
	var m_hard: MissionData = m01.duplicate() as MissionData
	m_hard.difficulty = "hardened"
	var level_h: Node = lvl_scene.instantiate()
	add_child(level_h)
	await get_tree().process_frame
	get_tree().paused = false
	var bm_h: BuildManager = level_h.get_node("MapRoot/BuildManager") as BuildManager
	var rm_h: RouteManager = level_h.get_node("MapRoot/RouteManager") as RouteManager
	var ai_h: DefenderAI = DefenderAI.new()
	level_h.add_child(ai_h)
	ai_h.setup(m_hard, bm_h, rm_h)
	_assert(ai_h.get_placed_controls().size() == 6, "Hardened mission_01 should deploy 4+2=6 starting controls, got %d" % ai_h.get_placed_controls().size())
	_assert(ai_h.wave_reinforce_cap == 5, "Hardened wave reinforce cap should be 5")
	_assert(_approx(ai_h.emergency_cooldown_duration, 24.0), "Hardened cooldown should be 24s (20%% faster)")

	# Cleanup
	DetectionManager.reset_mission(false, false)
	GameState.sandbox_mode = false
	level_h.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	if _errors.is_empty():
		print("VERIFY_MP4_MP5_PASS: detection_checks=OK deterministic_ai=OK hardened_extras=6 errors=0")
		get_tree().quit(0)
	else:
		print("VERIFY_MP4_MP5_FAIL: errors=%d" % _errors.size())
		get_tree().quit(1)
