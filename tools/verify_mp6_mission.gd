extends Node

## Headless E2E verification for Week 3: AttackManager, 5 active abilities,
## BreakersMissionController 5-stage loop (ROE -> Recon -> Loadout -> Execution -> Debrief), Win/Loss & Playbook.

var _errors: Array[String] = []


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append(msg)
		push_error("ASSERT FAILED: %s" % msg)


func _approx(a: float, b: float, eps: float = 0.1) -> bool:
	return absf(a - b) <= eps


func _ready() -> void:
	get_tree().create_timer(20.0).timeout.connect(func() -> void:
		push_error("WATCHDOG TIMEOUT in verify_mp6_mission")
		get_tree().quit(2)
	)
	call_deferred("_run_tests")


func _run_tests() -> void:
	await get_tree().process_frame

	var won_events: Array[Dictionary] = []
	var failed_events: Array[Dictionary] = []
	Events.mission_won.connect(func(stars: int, st: Dictionary) -> void:
		won_events.append({"stars": stars, "stats": st})
	)
	Events.mission_failed.connect(func(reason: String, st: Dictionary) -> void:
		failed_events.append({"reason": reason, "stats": st})
	)

	# --- 1. Boot BreakersMission (mission_01) ---
	AttackManager.selected_mission_path = "res://data/missions/mission_01.tres"
	var m_scene: PackedScene = load("res://scenes/levels/breakers_mission.tscn") as PackedScene
	_assert(m_scene != null, "Failed to load breakers_mission.tscn")
	var ctrl: BreakersMissionController = m_scene.instantiate() as BreakersMissionController
	add_child(ctrl)
	await get_tree().process_frame
	await get_tree().process_frame

	_assert(ctrl.stage == BreakersMissionController.MissionStage.ROE, "Mission must start in ROE stage")
	_assert(AttackManager.budget == 500 and AttackManager.exploit_points == 6, "Start resources must be $500 and 6 EP")
	_assert(ctrl.defender_ai.get_placed_controls().size() == 4, "Mission 01 must have 4 defender controls")

	ctrl.accept_roe_and_begin()
	_assert(ctrl.stage == BreakersMissionController.MissionStage.RECON_LOADOUT, "Should enter RECON_LOADOUT after ROE")

	# --- 2. Loadout Queue + Undo ---
	var q1: Dictionary = AttackManager.queue_unit_for_wave("phishing_bait", "north")
	var q2: Dictionary = AttackManager.queue_unit_for_wave("worm", "east")
	_assert(bool(q1.get("ok", false)) and bool(q2.get("ok", false)), "Queueing phishing_bait + worm failed")
	_assert(AttackManager.budget == 380, "Expected budget $380 after $40+$80, got %d" % AttackManager.budget)
	var undo_res: Dictionary = AttackManager.remove_last_queued_unit()
	_assert(bool(undo_res.get("ok", false)) and AttackManager.budget == 460, "Undo should refund $80 to $460")
	AttackManager.queue_unit_for_wave("worm", "east")

	# --- 3. SCAN ability reveals hidden control ---
	var hidden_tower: TowerBase = null
	for tb: TowerBase in ctrl.defender_ai.get_placed_controls():
		if not tb.is_revealed_to_attacker:
			hidden_tower = tb
			break
	_assert(hidden_tower != null, "Expected at least one hidden tower in mission_01")
	var scan_res: Dictionary = AttackManager.execute_scan(hidden_tower.global_position, get_tree())
	_assert(bool(scan_res.get("ok", false)) and int(scan_res.get("revealed_count", 0)) >= 1, "SCAN should reveal hidden tower")
	_assert(hidden_tower.is_revealed_to_attacker, "Target tower should now be revealed to attacker")
	_assert(AttackManager.exploit_points == 5, "SCAN should cost 1 EP (5 left)")
	_assert(_approx(DetectionManager.detection, 3.0), "SCAN should add +3%% detection")

	# --- 4. Launch Wave -> spawns 3 Phishing Bait + 1 Worm -> test SPOOF, OBFUSCATE, PIVOT ---
	var launch_res: Dictionary = ctrl.launch_queued_wave()
	_assert(bool(launch_res.get("ok", false)), "launch_queued_wave failed")
	_assert(ctrl.stage == BreakersMissionController.MissionStage.EXECUTING, "Stage must be EXECUTING")
	for _f: int in range(60):
		await get_tree().create_timer(0.025).timeout
		if int(ctrl.pool.get_stats()["active"]) >= 4:
			break
	var active_u: Array[Node] = get_tree().get_nodes_in_group("attack_units").filter(func(n: Node) -> bool:
		return n is AttackUnitBase and (n as AttackUnitBase).is_alive() and not (n as AttackUnitBase).is_pooled_idle
	)
	_assert(active_u.size() >= 2, "Expected spawned attack units in wave, got %d" % active_u.size())

	var test_u: AttackUnitBase = active_u[0] as AttackUnitBase
	var spoof_res: Dictionary = AttackManager.execute_spoof(test_u)
	_assert(bool(spoof_res.get("ok", false)) and test_u.is_spoofed(), "SPOOF should activate on live unit")

	var obf_res: Dictionary = ctrl.select_ability_mode("obfuscate")
	_assert(bool(obf_res.get("ok", false)) and DetectionManager.is_obfuscated_global(), "OBFUSCATE should enable global dampening")
	_assert(test_u.is_obfuscated(), "OBFUSCATE should cloak active attack unit")

	# Test PIVOT blocked by network_segmentation vs unblocked PIVOT
	var pivot_before_prog: float = test_u.progress
	var piv_res: Dictionary = AttackManager.execute_pivot(test_u, ctrl.route_manager, get_tree())
	_assert(bool(piv_res.get("ok", false)) and test_u.progress > pivot_before_prog, "PIVOT should jump unit forward: %s" % str(piv_res))

	# Test network_segmentation blocking PIVOT cleanly (clear cooldown and ensure enough EP to reach segmentation check)
	AttackManager._cooldowns["pivot"] = 0.0
	AttackManager.exploit_points = 4
	var seg_cell: Vector2i = ctrl.defender_ai._find_nearest_free_cell(Vector2i(12, 12))
	var seg_tower: TowerBase = ctrl.build_manager.place_defender_control(seg_cell, "network_segmentation", 1, false)
	_assert(seg_tower != null, "Failed to place network_segmentation for test")
	if seg_tower != null:
		seg_tower.global_position = test_u.global_position
		var blk_res: Dictionary = AttackManager.execute_pivot(test_u, ctrl.route_manager, get_tree())
		_assert(not bool(blk_res.get("ok", true)) and bool(blk_res.get("blocked", false)), "PIVOT near active Network Segmentation must be blocked: %s" % str(blk_res))

	# --- 5. +$50 Budget Milestone & Win Debrief ---
	var budget_before_obj: int = AttackManager.budget
	AttackManager.add_objective_progress(25.0, "test_breach")
	_assert(AttackManager.budget == budget_before_obj + 100, "25%% objective should award 2x+$50=$100 milestone budget (before=%d, after=%d)" % [budget_before_obj, AttackManager.budget])
	AttackManager.add_objective_progress(80.0, "core_breach")
	await get_tree().process_frame
	_assert(ctrl.stage == BreakersMissionController.MissionStage.DEBRIEF, "Reaching 100%% objective must transition to DEBRIEF")
	_assert(AttackManager.mission_won_flag, "Mission should be won")
	_assert(won_events.size() == 1, "Expected 1 mission_won signal")
	var playbook: Array = won_events[0]["stats"]["playbook"] as Array
	_assert(not playbook.is_empty(), "Defender's Playbook should contain rows for launched units")

	ctrl.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- 6. Test Mission 04 (Op Deep Vault, Data Center) + Lockdown Loss ---
	AttackManager.selected_mission_path = "res://data/missions/mission_04.tres"
	var ctrl2: BreakersMissionController = m_scene.instantiate() as BreakersMissionController
	add_child(ctrl2)
	await get_tree().process_frame
	_assert(ctrl2.mission.map_id == "data_center", "Mission 04 must load data_center map")
	ctrl2.accept_roe_and_begin()
	DetectionManager.add_detection(105.0, "test_lockdown")
	await get_tree().process_frame
	_assert(ctrl2.stage == BreakersMissionController.MissionStage.DEBRIEF, "100%% Detection lockdown must trigger DEBRIEF")
	_assert(not AttackManager.mission_won_flag, "Lockdown must record loss")
	_assert(failed_events.size() == 1 and str(failed_events[0]["reason"]) == "lockdown", "Expected lockdown fail signal")

	ctrl2.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	if _errors.is_empty():
		print("VERIFY_MP6_MISSION_PASS: won_playbook=%d lock_fail=OK errors=0" % playbook.size())
		get_tree().quit(0)
	else:
		print("VERIFY_MP6_MISSION_FAIL: errors=%d" % _errors.size())
		get_tree().quit(1)
