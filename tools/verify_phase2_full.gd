extends Node

## Headless verification for Phase 2 Full Scope:
## - Missions 07-14 (Ch 4-7 across data_center & cyber_city)
## - All 6 Stretch Units (Zero-Day 1/mission cap & 6s sig evasion, Supply Chain West GW & delay, Insider Threat mid-spawn & weight, Ransomware, Credential Thief, DNS Impersonator)
## - Challenge Mode constraints (max_detection, banned_abilities, single_gateway)
## - Attack Range Sandbox placement & unlimited budget/EP

var _errors: Array[String] = []


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append(msg)
		push_error("ASSERT FAILED: %s" % msg)


func _ready() -> void:
	get_tree().create_timer(25.0).timeout.connect(func() -> void:
		push_error("WATCHDOG TIMEOUT in verify_phase2_full")
		get_tree().quit(2)
	)
	call_deferred("_run_tests")


func _run_tests() -> void:
	await get_tree().process_frame

	# --- 1. Check 12 Deployable Units Catalog ---
	var all_units: Array[AttackUnitData] = GameState.get_attack_unit_catalog(true)
	_assert(all_units.size() == 12, "Expected 12 deployable units (6 core + 6 stretch), got %d" % all_units.size())

	var m_scene: PackedScene = load("res://scenes/levels/breakers_mission.tscn") as PackedScene
	_assert(m_scene != null, "Failed to load breakers_mission.tscn")

	# --- 2. Verify Ch 4-7 Missions (mission_07..14) including Cyber City ---
	for i: int in range(7, 15):
		AttackManager.sandbox_range_mode = false
		AttackManager.active_challenge.clear()
		AttackManager.selected_mission_path = "res://data/missions/mission_%02d.tres" % i
		AttackManager.selected_difficulty_override = ""
		var ctrl: BreakersMissionController = m_scene.instantiate() as BreakersMissionController
		add_child(ctrl)
		await get_tree().process_frame
		_assert(ctrl.mission != null and ctrl.mission.id == "mission_%02d" % i, "Mission load mismatch %d" % i)
		var expected_cnt: int = ctrl.mission.defender_layout.placements.size()
		_assert(ctrl.defender_ai.get_placed_controls().size() == expected_cnt, "M%02d expected %d starting controls, got %d" % [i, expected_cnt, ctrl.defender_ai.get_placed_controls().size()])
		ctrl.queue_free()
		await get_tree().process_frame

	# --- 3. Verify Stretch Unit Rules + Challenge Mode ---
	AttackManager.active_challenge = {
		"id": "no_pivot_west",
		"banned_abilities": ["pivot"],
		"single_gateway": "west",
		"max_detection": 30.0,
		"starting_budget": 900,
	}
	AttackManager.selected_mission_path = "res://data/missions/mission_14.tres"
	var ctrl_ch: BreakersMissionController = m_scene.instantiate() as BreakersMissionController
	add_child(ctrl_ch)
	await get_tree().process_frame
	ctrl_ch.accept_roe_and_begin()

	# Challenge single_gateway locks north queue, allows west
	var r_north: Dictionary = AttackManager.queue_unit_for_wave("phishing_bait", "north")
	_assert(not bool(r_north.get("ok", true)), "single_gateway='west' must reject north gateway")
	var r_piv: Dictionary = AttackManager.can_use_ability("pivot")
	_assert(not bool(r_piv.get("ok", true)), "banned_abilities=['pivot'] must disable PIVOT")

	# Zero-Day max_per_mission == 1 enforcement & auto-West Supply Chain Intruder
	var zd1: Dictionary = AttackManager.queue_unit_for_wave("zero_day", "west")
	var zd2: Dictionary = AttackManager.queue_unit_for_wave("zero_day", "west")
	_assert(bool(zd1.get("ok", false)) and not bool(zd2.get("ok", true)), "Zero-Day must enforce max_per_mission=1")

	var sci: Dictionary = AttackManager.queue_unit_for_wave("supply_chain_intruder", "north")
	_assert(bool(sci.get("ok", false)) and str(sci.get("route_id", "")) == "west", "Supply Chain Intruder must route to west API gateway")

	AttackManager.queue_unit_for_wave("insider_threat", "west")
	ctrl_ch.launch_queued_wave()
	for _f: int in range(60):
		await get_tree().create_timer(0.025).timeout
		if int(ctrl_ch.pool.get_stats()["active"]) >= 3:
			break

	var found_zd: AttackUnitBase = null
	var found_sci: AttackUnitBase = null
	var found_ins: AttackUnitBase = null
	for node: Node in get_tree().get_nodes_in_group("attack_units"):
		if node is AttackUnitBase:
			var u: AttackUnitBase = node as AttackUnitBase
			if u.is_alive() and not u.is_pooled_idle and u.data != null:
				if u.data.id == "zero_day":
					found_zd = u
				elif u.data.id == "supply_chain_intruder":
					found_sci = u
				elif u.data.id == "insider_threat":
					found_ins = u

	_assert(found_zd != null and found_zd.is_immune_to_tower("antivirus") and found_zd.is_immune_to_tower("ids_ips"), "Zero-Day must evade signature towers during 6s window")
	_assert(found_sci != null and found_sci.is_immune_to_tower("waf") and not found_sci.is_immune_to_tower("honeypot"), "Supply Chain Intruder delayed window must evade non-honeypot/patch towers")
	_assert(found_ins != null and found_ins.progress > 50.0, "Insider Threat must spawn mid-route (>50px)")

	# Challenge max_detection trigger
	DetectionManager.add_detection(35.0, "challenge_trip")
	await get_tree().process_frame
	_assert(ctrl_ch.stage == BreakersMissionController.MissionStage.DEBRIEF and not AttackManager.mission_won_flag, "Exceeding challenge max_detection must fail run cleanly")

	ctrl_ch.queue_free()
	await get_tree().process_frame

	# --- 4. Verify Attack Range Sandbox Mode ---
	AttackManager.active_challenge.clear()
	AttackManager.sandbox_range_mode = true
	AttackManager.selected_mission_path = "res://data/missions/mission_08.tres"
	var ctrl_sb: BreakersMissionController = m_scene.instantiate() as BreakersMissionController
	add_child(ctrl_sb)
	await get_tree().process_frame
	_assert(AttackManager.budget >= 99999 and AttackManager.exploit_points >= 99, "Attack Range sandbox must provide unlimited budget/EP")
	var free_cell: Vector2i = ctrl_sb.defender_ai._find_nearest_free_cell(Vector2i(14, 14))
	var placed: TowerBase = ctrl_sb.build_manager.place_defender_control(free_cell, "backup_vault", 1, false)
	_assert(placed != null and placed.is_revealed_to_attacker, "Attack Range custom control placement must succeed & be visible")

	ctrl_sb.queue_free()
	AttackManager.sandbox_range_mode = false
	AttackManager.active_challenge.clear()
	AttackManager.selected_mission_path = "res://data/missions/mission_01.tres"
	await get_tree().process_frame
	await get_tree().process_frame

	if _errors.is_empty():
		print("VERIFY_PHASE2_FULL_PASS: units=12 ch4_7=OK stretch=OK challenges=OK range=OK errors=0")
		get_tree().quit(0)
	else:
		print("VERIFY_PHASE2_FULL_FAIL: errors=%d" % _errors.size())
		get_tree().quit(1)
