extends Node

## Deep gameplay soak test verifying fixes & UX improvements:
## 1) FloatingText rendering inside BreakersMissionController
## 2) Honeypot not polluting Defender Research Points during Breakers ops
## 3) Phishing Bait credential harvest (+$20) upon entering EMPLOYEE NET
## 4) Live DDoS x10 + Ransomware boss disable + Backup Vault restore
## 5) BreakersHub Chapter Filter + BreakersHUD 2-row Core/Specialist deck slot queuing

var _errors: Array[String] = []


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append(msg)
		push_error("ASSERT FAILED: %s" % msg)


func _ready() -> void:
	get_tree().create_timer(25.0).timeout.connect(func() -> void:
		push_error("WATCHDOG TIMEOUT in verify_soak_gameplay")
		get_tree().quit(2)
	)
	call_deferred("_run_soak")


func _run_soak() -> void:
	await get_tree().process_frame

	# --- 1. Test BreakersHub Chapter Filtering ---
	var hub_scn: PackedScene = load("res://scenes/ui/screens/breakers_hub.tscn") as PackedScene
	var hub: BreakersHubScreen = hub_scn.instantiate() as BreakersHubScreen
	add_child(hub)
	await get_tree().process_frame
	_assert(hub._mission_list_box.get_child_count() == 21, "Expected 21 missions in ALL filter")
	hub._chapter_filter = 4
	hub._refresh_missions()
	_assert(hub._mission_list_box.get_child_count() == 3, "Expected 3 missions in Chapter 4 filter, got %d" % hub._mission_list_box.get_child_count())
	hub.queue_free()
	await get_tree().process_frame

	# --- 2. Test Live Combat, Honeypot RP Guard, FloatingText, Phish Harvest, Ransomware + Backup Vault ---
	AttackManager.sandbox_range_mode = false
	AttackManager.active_challenge.clear()
	AttackManager.selected_mission_path = "res://data/missions/mission_01.tres"
	var m_scene: PackedScene = load("res://scenes/levels/breakers_mission.tscn") as PackedScene
	var ctrl: BreakersMissionController = m_scene.instantiate() as BreakersMissionController
	add_child(ctrl)
	await get_tree().process_frame
	ctrl.accept_roe_and_begin()

	# Test FloatingText spawns cleanly inside effects_container
	var prev_ft_cnt: int = ctrl.effects_container.get_child_count()
	Events.floating_text_requested.emit("TEST POPUP", Vector2(240, 200), UITokens.NEON_CYAN)
	_assert(ctrl.effects_container.get_child_count() == prev_ft_cnt + 1, "FloatingText must attach to effects_container")

	# Test HUD deck slots (Core & Specialist)
	var hud: BreakersHUD = ctrl.hud as BreakersHUD
	_assert(hud != null, "BreakersHUD missing")
	hud._specialist_page = false
	hud.refresh_view()
	hud.queue_deck_slot(0) # phishing_bait ($40)
	_assert(AttackManager.get_queued_entries().size() == 1 and str(AttackManager.get_queued_entries()[0]["unit_id"]) == "phishing_bait", "Core slot 0 must queue phishing_bait")
	hud._specialist_page = true
	hud.refresh_view()
	hud.queue_deck_slot(0) # credential_thief ($110)
	_assert(AttackManager.get_queued_entries().size() == 2 and str(AttackManager.get_queued_entries()[1]["unit_id"]) == "credential_thief", "Specialist slot 0 must queue credential_thief")
	AttackManager.remove_last_queued_unit()
	AttackManager.remove_last_queued_unit()

	# Test Phishing Bait credential harvest in EMPLOYEE NET (west route traverses EMPLOYEE NET at (21, 22))
	var west_info: RouteManager.RouteInfo = ctrl.route_manager.get_route("west")
	var emp_prog: float = west_info.baked_length * 0.55
	for frac: float in [0.25, 0.35, 0.45, 0.55, 0.65, 0.75]:
		var cand_p: Vector2 = west_info.path_2d.curve.sample_baked(west_info.baked_length * frac)
		var cseg: Dictionary = ctrl.route_manager.get_segment_at_pos(cand_p)
		if str(cseg.get("id", "")).to_lower() == "employee":
			emp_prog = west_info.baked_length * frac
			break
	var phish_ud: AttackUnitData = GameState.get_attack_unit_data("phishing_bait")
	var phish_u: AttackUnitBase = ctrl.pool.spawn_unit(west_info.path_2d, phish_ud, emp_prog, "west")
	_assert(phish_u != null, "Failed to spawn phishing_bait for EMPLOYEE NET test")
	var bud_before_harvest: int = AttackManager.budget
	await get_tree().process_frame
	phish_u._process(0.05)
	_assert(AttackManager.budget >= bud_before_harvest + 20, "Phishing Bait inside EMPLOYEE NET should harvest +$20 creds (before=%d after=%d)" % [bud_before_harvest, AttackManager.budget])

	# Test Honeypot does NOT award Defender Research Points during Breakers mission AND deduplicates +10% per unit touch
	var rp_before: int = ProgressManager.research_points
	var det_before_hp: float = DetectionManager.detection
	var hp_cell: Vector2i = ctrl.defender_ai._find_nearest_free_cell(Vector2i(20, 12))
	var hp_tower: TowerBase = ctrl.build_manager.place_defender_control(hp_cell, "honeypot", 1, false)
	_assert(hp_tower != null, "Failed to place honeypot for test")
	hp_tower.global_position = phish_u.global_position
	hp_tower._pulse_rate_limiter()
	hp_tower._pulse_rate_limiter()
	_assert(ProgressManager.research_points == rp_before, "Honeypot during Breakers ops must NOT award Defender Research Points")
	_assert(absf((DetectionManager.detection - det_before_hp) - DetectionManager.HONEYPOT_SPIKE) <= 0.1, "Honeypot must trigger +10%% once per unit touch, got +%.1f%%" % (DetectionManager.detection - det_before_hp))
	ctrl.pool.release_all()
	DetectionManager.reset_mission(false, true)

	# Test DDoS x10 + Ransomware boss disable pulse + Backup Vault restore
	AttackManager.budget = 2000
	AttackManager.queue_unit_for_wave("ddos_swarm", "east") # spawns 10 units
	AttackManager.queue_unit_for_wave("ransomware", "east")
	ctrl.launch_queued_wave()
	ctrl.set_speed_multiplier(2.0)
	for _f: int in range(80):
		await get_tree().create_timer(0.05).timeout
		if ctrl._spawn_queue.is_empty():
			break
	_assert(ctrl._spawn_queue.is_empty() and ctrl._last_wave_launched_total >= 11, "Expected 11 wave spawns (10 DDoS + 1 Ransomware), spawned=%d queue=%d fin=%s det=%.1f filter=%s stage=%d" % [ctrl._last_wave_launched_total, ctrl._spawn_queue.size(), str(AttackManager.mission_finished), DetectionManager.detection, str(ctrl.defender_ai.get_active_emergency_state()), int(ctrl.stage)])
	ctrl.set_speed_multiplier(1.0)

	var rw_u: AttackUnitBase = null
	for n: Node in get_tree().get_nodes_in_group("attack_units"):
		if n is AttackUnitBase and is_instance_valid(n):
			var au: AttackUnitBase = n as AttackUnitBase
			if not au.is_pooled_idle and au.data != null and au.data.id == "ransomware":
				rw_u = au
				break
	_assert(rw_u != null, "Ransomware unit missing")

	var test_tower: TowerBase = ctrl.defender_ai.get_placed_controls()[0]
	if rw_u != null:
		test_tower.global_position = rw_u.global_position + Vector2(16, 0)
		rw_u._trigger_ransomware_pulse()
		_assert(test_tower.is_disabled, "Ransomware pulse must disable nearby control")

		var bv_cell: Vector2i = ctrl.defender_ai._find_nearest_free_cell(Vector2i(14, 14))
		var bv_tower: TowerBase = ctrl.build_manager.place_defender_control(bv_cell, "backup_vault", 1, false)
		_assert(bv_tower != null, "Failed to place Backup Vault")
		if bv_tower != null:
			bv_tower.global_position = test_tower.global_position + Vector2(24, 0)
			bv_tower._check_and_restore_towers(2.5)
			_assert(not test_tower.is_disabled, "Backup Vault must restore disabled control within ~2s")

	# Test banned ability UI lock & single-gateway route lock during challenges
	AttackManager.active_challenge = {"id": "no_pivot", "title": "No Pivot", "banned_abilities": ["pivot"], "single_gateway": "north"}
	hud.refresh_view()
	var piv_btn: Button = hud._ability_btns.get("pivot") as Button
	_assert(piv_btn != null and piv_btn.disabled and piv_btn.text.contains("LOCKED"), "Banned PIVOT button must show LOCKED and disabled")
	var east_btn: Button = hud._route_btns.get("east") as Button
	var north_btn: Button = hud._route_btns.get("north") as Button
	_assert(east_btn != null and east_btn.disabled and north_btn != null and not north_btn.disabled, "Single Gateway challenge must lock non-selected gateway buttons")
	var arm_res: Dictionary = ctrl.select_ability_mode("pivot")
	_assert(not bool(arm_res.get("ok", true)) and AttackManager.selected_ability_id.is_empty(), "Banned PIVOT ability must refuse arming")
	AttackManager.active_challenge.clear()

	ctrl.queue_free()
	AttackManager.selected_mission_path = "res://data/missions/mission_01.tres"
	await get_tree().process_frame
	await get_tree().process_frame

	if _errors.is_empty():
		print("VERIFY_SOAK_GAMEPLAY_PASS: floating_text=OK phish_creds=OK rp_guard=OK ddos10_rw_backup=OK hub_filter=OK no_pivot_lock=OK errors=0")
		get_tree().quit(0)
	else:
		print("VERIFY_SOAK_GAMEPLAY_FAIL: errors=%d" % _errors.size())
		get_tree().quit(1)
