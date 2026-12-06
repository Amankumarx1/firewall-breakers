extends Node

## Manages Firewall Breakers mission economy (Budget, Exploit Points, +$50 per 10% Objective),
## ability cooldowns & execution (SCAN, SPOOF, PIVOT, OBFUSCATE, EXFIL), wave loadout queues,
## and Defender's Playbook debrief statistics.

const DEFAULT_BUDGET: int = 500
const DEFAULT_EP: int = 6
const MAX_OBJECTIVE: float = 100.0
const MILESTONE_STEP: int = 10
const MILESTONE_BONUS: int = 50
const SCAN_RADIUS_TILES: float = 6.0 # In 32px control-tile units -> 192px tactical scan circle

var is_active: bool = false
var selected_mission_path: String = "res://data/missions/mission_01.tres"
var selected_difficulty_override: String = "" # "" = mission default, or "standard"/"hardened"
var active_challenge: Dictionary = {} # {} = campaign/normal, else seeded challenge rules
var sandbox_range_mode: bool = false
var active_mission: MissionData = null

var budget: int = DEFAULT_BUDGET
var exploit_points: int = DEFAULT_EP
var objective_progress: float = 0.0
var waves_launched: int = 0
var mission_finished: bool = false
var mission_won_flag: bool = false

var selected_ability_id: String = ""
var selected_unit_id: String = "phishing_bait"
var selected_route_id: String = "north"

var _cooldowns: Dictionary = {} # ability_id -> float remaining
var _queued_entries: Array[Dictionary] = [] # [{"unit_id": String, "route_id": String, "deploy_cost": int}]
var _last_milestone: int = 0
var _unit_stats: Dictionary = {} # unit_id -> {"launched": int, "reached": int, "destroyed": int, "killed_by": Dictionary}


func _ready() -> void:
	Events.unit_launched.connect(_on_unit_launched)
	Events.unit_destroyed.connect(_on_unit_destroyed)
	Events.unit_reached_target.connect(_on_unit_reached_target)


func _exit_tree() -> void:
	if Events.unit_launched.is_connected(_on_unit_launched):
		Events.unit_launched.disconnect(_on_unit_launched)
	if Events.unit_destroyed.is_connected(_on_unit_destroyed):
		Events.unit_destroyed.disconnect(_on_unit_destroyed)
	if Events.unit_reached_target.is_connected(_on_unit_reached_target):
		Events.unit_reached_target.disconnect(_on_unit_reached_target)


func reset_mission(p_mission: MissionData, p_active: bool = true) -> void:
	active_mission = p_mission
	is_active = p_active
	if sandbox_range_mode:
		budget = 99999
		exploit_points = 99
	elif not active_challenge.is_empty():
		budget = int(active_challenge.get("starting_budget", p_mission.starting_budget if p_mission != null else DEFAULT_BUDGET))
		exploit_points = int(active_challenge.get("starting_ep", p_mission.starting_ep if p_mission != null else DEFAULT_EP))
	else:
		budget = p_mission.starting_budget if p_mission != null else DEFAULT_BUDGET
		exploit_points = p_mission.starting_ep if p_mission != null else DEFAULT_EP
	objective_progress = 0.0
	waves_launched = 0
	mission_finished = false
	mission_won_flag = false
	selected_ability_id = ""
	_last_milestone = 0
	_cooldowns.clear()
	_queued_entries.clear()
	_unit_stats.clear()
	Events.exploit_points_changed.emit(exploit_points, 0)
	Events.objective_changed.emit(0.0, MAX_OBJECTIVE)
	Events.budget_changed.emit(budget, 0)


func _process(delta: float) -> void:
	if not is_active or mission_finished or delta <= 0.0:
		return
	for aid: Variant in _cooldowns.keys():
		var rem: float = float(_cooldowns[aid])
		if rem > 0.0:
			_cooldowns[aid] = maxf(0.0, rem - delta)


func get_cooldown_remaining(ability_id: String) -> float:
	return float(_cooldowns.get(ability_id, 0.0))


func can_use_ability(ability_id: String) -> Dictionary:
	if not is_active or mission_finished:
		return {"ok": false, "msg": "Mission inactive."}
	if not active_challenge.is_empty():
		var banned: Array = active_challenge.get("banned_abilities", []) as Array
		if banned.has(ability_id):
			return {"ok": false, "msg": "%s disabled in this Challenge." % ability_id.to_upper()}
	var ab: AbilityData = GameState.get_ability_data(ability_id)
	if ab == null:
		return {"ok": false, "msg": "Unknown ability."}
	var cd: float = get_cooldown_remaining(ability_id)
	if cd > 0.0 and not sandbox_range_mode:
		return {"ok": false, "msg": "%s cooling down (%.1fs)." % [ab.display_name, cd]}
	if exploit_points < ab.ep_cost and not sandbox_range_mode:
		return {"ok": false, "msg": "Need %d EP for %s." % [ab.ep_cost, ab.display_name]}
	return {"ok": true, "ability": ab}


func spend_ep(amount: int) -> bool:
	if sandbox_range_mode:
		return true
	if exploit_points < amount:
		return false
	exploit_points -= amount
	Events.exploit_points_changed.emit(exploit_points, -amount)
	return true


func add_budget(amount: int, reason: String = "") -> void:
	if amount == 0:
		return
	budget += amount
	Events.budget_changed.emit(budget, amount)
	if amount > 0 and not reason.is_empty():
		Events.soc_log_emitted.emit("BUDGET", "+$%d (%s)" % [amount, reason], "good")


func queue_unit_for_wave(unit_id: String, route_id: String) -> Dictionary:
	if not is_active or mission_finished:
		return {"ok": false, "msg": "Mission not active."}
	var ud: AttackUnitData = GameState.get_attack_unit_data(unit_id)
	if ud == null or ud.deploy_cost <= 0:
		return {"ok": false, "msg": "Invalid attack unit."}
	var target_route: String = route_id
	if not ud.required_gateway.is_empty() and target_route != ud.required_gateway:
		target_route = ud.required_gateway
	if not active_challenge.is_empty():
		var forced_gw: String = str(active_challenge.get("single_gateway", ""))
		if not forced_gw.is_empty() and target_route != forced_gw:
			return {"ok": false, "msg": "Challenge locks gateway to %s only." % forced_gw.to_upper()}
	if ud.max_per_mission > 0 and not sandbox_range_mode:
		var prev_launched: int = int((_unit_stats.get(unit_id, {}) as Dictionary).get("launched", 0))
		var queued_cnt: int = 0
		for qe: Dictionary in _queued_entries:
			if str(qe.get("unit_id", "")) == unit_id:
				queued_cnt += 1
		if prev_launched + queued_cnt >= ud.max_per_mission:
			return {"ok": false, "msg": "%s limited to %d per mission." % [ud.display_name, ud.max_per_mission]}
	if budget < ud.deploy_cost and not sandbox_range_mode:
		return {"ok": false, "msg": "Need $%d for %s." % [ud.deploy_cost, ud.display_name]}
	if not sandbox_range_mode:
		budget -= ud.deploy_cost
		Events.budget_changed.emit(budget, -ud.deploy_cost)
	_queued_entries.append({
		"unit_id": unit_id,
		"route_id": target_route,
		"deploy_cost": 0 if sandbox_range_mode else ud.deploy_cost,
	})
	return {"ok": true, "queue_size": _queued_entries.size(), "budget": budget, "route_id": target_route}


func remove_last_queued_unit() -> Dictionary:
	if _queued_entries.is_empty():
		return {"ok": false, "msg": "Queue empty."}
	var last: Dictionary = _queued_entries.pop_back()
	var refund: int = int(last.get("deploy_cost", 0))
	if refund > 0:
		budget += refund
		Events.budget_changed.emit(budget, refund)
	return {"ok": true, "refund": refund, "queue_size": _queued_entries.size()}


func clear_and_refund_queue() -> void:
	for entry: Dictionary in _queued_entries:
		var r: int = int(entry.get("deploy_cost", 0))
		if r > 0:
			budget += r
	_queued_entries.clear()
	Events.budget_changed.emit(budget, 0)


func consume_wave_queue() -> Array[Dictionary]:
	var out: Array[Dictionary] = _queued_entries.duplicate()
	_queued_entries.clear()
	return out


func get_queued_entries() -> Array[Dictionary]:
	return _queued_entries.duplicate()


func get_queued_cost() -> int:
	var total: int = 0
	for e: Dictionary in _queued_entries:
		total += int(e.get("deploy_cost", 0))
	return total


func can_ever_send_any_unit() -> bool:
	if not _queued_entries.is_empty():
		return true
	var min_cost: int = 999999
	for ud: AttackUnitData in GameState.get_attack_unit_catalog():
		if ud.deploy_cost > 0 and ud.deploy_cost < min_cost:
			min_cost = ud.deploy_cost
	return budget >= min_cost


func add_objective_progress(amount: float, reason: String = "") -> void:
	if not is_active or mission_finished or amount <= 0.0:
		return
	var prev: float = objective_progress
	objective_progress = clampf(objective_progress + amount, 0.0, MAX_OBJECTIVE)
	if not is_zero_approx(objective_progress - prev):
		var new_milestone: int = int(floor(objective_progress / float(MILESTONE_STEP)))
		while _last_milestone < new_milestone:
			_last_milestone += 1
			add_budget(MILESTONE_BONUS, "%d%% Objective Milestone" % (_last_milestone * MILESTONE_STEP))
		Events.objective_changed.emit(objective_progress, MAX_OBJECTIVE)
		if not reason.is_empty():
			Events.soc_log_emitted.emit("OBJECTIVE", "%.0f%% (+%.0f%% %s)" % [objective_progress, objective_progress - prev, reason], "good")


func is_database_zone(seg_id: String, seg_name: String = "") -> bool:
	var lid: String = seg_id.to_lower()
	var lname: String = seg_name.to_upper()
	return lid in ["database", "vault", "citadel"] or lname.contains("DB") or lname.contains("DATABASE")


# --- Active Abilities (Section 7) ---

func execute_scan(world_pos: Vector2, tree: SceneTree) -> Dictionary:
	var chk: Dictionary = can_use_ability("scan")
	if not bool(chk.get("ok", false)):
		return chk
	var ab: AbilityData = chk["ability"] as AbilityData
	spend_ep(ab.ep_cost)
	_cooldowns["scan"] = ab.cooldown
	var r_px: float = (ab.radius_tiles if ab.radius_tiles > 0.0 else SCAN_RADIUS_TILES) * TowerBase.TILE_SIZE
	var dur: float = ab.duration if ab.duration > 0.0 else 15.0
	var revealed_count: int = 0
	if tree != null:
		for node: Node in tree.get_nodes_in_group("towers"):
			if node is TowerBase and is_instance_valid(node):
				var tb: TowerBase = node as TowerBase
				if tb.global_position.distance_to(world_pos) <= r_px:
					if not tb.is_revealed_to_attacker:
						revealed_count += 1
					tb.set_revealed_to_attacker(true, dur)
	Events.ability_used.emit("scan", null)
	Events.impact_spark_requested.emit(world_pos, UITokens.NEON_CYAN)
	Events.floating_text_requested.emit("SCAN (%d)" % revealed_count, world_pos + Vector2(-24, -18), UITokens.NEON_CYAN)
	return {"ok": true, "revealed_count": revealed_count}


func execute_spoof(unit: AttackUnitBase) -> Dictionary:
	var chk: Dictionary = can_use_ability("spoof")
	if not bool(chk.get("ok", false)):
		return chk
	if unit == null or not is_instance_valid(unit) or not unit.is_alive():
		return {"ok": false, "msg": "Select a living attack unit for SPOOF."}
	var ab: AbilityData = chk["ability"] as AbilityData
	spend_ep(ab.ep_cost)
	_cooldowns["spoof"] = ab.cooldown
	var dur: float = ab.duration if ab.duration > 0.0 else 4.0
	unit.apply_spoof(dur)
	Events.ability_used.emit("spoof", unit)
	Events.floating_text_requested.emit("SPOOFED", unit.global_position + Vector2(-20, -18), UITokens.THREAT_RED)
	return {"ok": true, "unit": unit}


func execute_pivot(unit: AttackUnitBase, route_mgr: RouteManager, tree: SceneTree) -> Dictionary:
	var chk: Dictionary = can_use_ability("pivot")
	if not bool(chk.get("ok", false)):
		return chk
	if unit == null or not is_instance_valid(unit) or not unit.is_alive():
		return {"ok": false, "msg": "Select a living attack unit for PIVOT."}
	if route_mgr == null:
		return {"ok": false, "msg": "RouteManager unavailable."}

	if _is_blocked_by_segmentation(unit.global_position, tree):
		Events.floating_text_requested.emit("SEGMENT BLOCKED", unit.global_position + Vector2(-34, -20), UITokens.WARNING_ORANGE)
		Events.soc_log_emitted.emit("SEGMENTATION", "PIVOT blocked by active Network Segmentation!", "warn")
		return {"ok": false, "blocked": true, "msg": "PIVOT blocked by Network Segmentation!"}

	var hop: Dictionary = route_mgr.get_next_zone_progress(unit.route_id, unit.progress)
	if not bool(hop.get("found", false)):
		return {"ok": false, "msg": "No further zone entrance ahead on this route."}

	var ab: AbilityData = chk["ability"] as AbilityData
	spend_ep(ab.ep_cost)
	_cooldowns["pivot"] = ab.cooldown
	unit.progress = float(hop["progress"])
	Events.ability_used.emit("pivot", unit)
	Events.floating_text_requested.emit("PIVOT -> %s" % str(hop.get("zone_name", "NEXT")), unit.global_position + Vector2(-30, -20), UITokens.NEON_CYAN)
	return {"ok": true, "zone_id": str(hop.get("zone_id", "")), "progress": unit.progress}


func execute_obfuscate(tree: SceneTree) -> Dictionary:
	var chk: Dictionary = can_use_ability("obfuscate")
	if not bool(chk.get("ok", false)):
		return chk
	var ab: AbilityData = chk["ability"] as AbilityData
	spend_ep(ab.ep_cost)
	_cooldowns["obfuscate"] = ab.cooldown
	DetectionManager.activate_obfuscation(ab.duration if ab.duration > 0.0 else 10.0)
	var affected: int = 0
	if tree != null:
		for node: Node in tree.get_nodes_in_group("attack_units"):
			if node is AttackUnitBase:
				var u: AttackUnitBase = node as AttackUnitBase
				if u.is_alive():
					u.apply_obfuscate(5.0)
					affected += 1
	Events.ability_used.emit("obfuscate", null)
	return {"ok": true, "affected": affected}


func execute_exfil(unit: AttackUnitBase, route_mgr: RouteManager) -> Dictionary:
	var chk: Dictionary = can_use_ability("exfil")
	if not bool(chk.get("ok", false)):
		return chk
	if unit == null or not is_instance_valid(unit) or not unit.is_alive() or unit.data == null:
		return {"ok": false, "msg": "Select a living Data Exfiltrator."}
	if unit.data.id != "data_exfiltrator":
		return {"ok": false, "msg": "EXFIL requires a Data Exfiltrator unit."}
	if route_mgr == null:
		return {"ok": false, "msg": "RouteManager unavailable."}
	var local_pos: Vector2 = route_mgr.to_local(unit.global_position)
	var seg: Dictionary = route_mgr.get_segment_at_pos(local_pos)
	var seg_id: String = str(seg.get("id", ""))
	var seg_name: String = str(seg.get("name", ""))
	if not is_database_zone(seg_id, seg_name):
		return {"ok": false, "msg": "Move Data Exfiltrator inside DATABASE NET first (currently %s)." % seg_name}
	var ab: AbilityData = chk["ability"] as AbilityData
	var dur: float = ab.duration if ab.duration > 0.0 else 8.0
	if not unit.start_exfil("database", dur):
		return {"ok": false, "msg": "EXFIL already used or unit busy."}
	spend_ep(ab.ep_cost)
	Events.ability_used.emit("exfil", unit)
	Events.floating_text_requested.emit("EXFIL CHANNELING!", unit.global_position + Vector2(-34, -22), UITokens.SUCCESS_GREEN)
	return {"ok": true, "unit": unit, "zone_name": seg_name}


func _is_blocked_by_segmentation(world_pos: Vector2, tree: SceneTree) -> bool:
	if tree == null:
		return false
	for node: Node in tree.get_nodes_in_group("towers"):
		if node is TowerBase and is_instance_valid(node):
			var tb: TowerBase = node as TowerBase
			if not tb.is_disabled and tb.data != null and tb.data.id == "network_segmentation":
				var r_px: float = tb.get_effective_range_tiles() * TowerBase.TILE_SIZE
				if tb.global_position.distance_to(world_pos) <= r_px:
					return true
	return false


func is_encryption_cutting_yield(unit_pos: Vector2, tree: SceneTree) -> bool:
	if tree == null:
		return false
	for node: Node in tree.get_nodes_in_group("towers"):
		if node is TowerBase and is_instance_valid(node):
			var tb: TowerBase = node as TowerBase
			if not tb.is_disabled and tb.data != null and tb.data.id == "encryption_gateway":
				var r_px: float = tb.get_effective_range_tiles() * TowerBase.TILE_SIZE
				if tb.global_position.distance_to(unit_pos) <= r_px:
					return true
	return false


# --- Telemetry & Defender's Playbook ---

func get_playbook_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for uid_var: Variant in _unit_stats.keys():
		var uid: String = str(uid_var)
		var st: Dictionary = _unit_stats[uid]
		var ud: AttackUnitData = GameState.get_attack_unit_data(uid)
		var killed_by: Dictionary = st.get("killed_by", {}) as Dictionary
		var top_stopper: String = "None (Bypassed)"
		var top_cnt: int = 0
		for tid_v: Variant in killed_by.keys():
			var cnt: int = int(killed_by[tid_v])
			if cnt > top_cnt:
				top_cnt = cnt
				var td: TowerData = GameState.get_tower_data(str(tid_v))
				top_stopper = td.display_name if td != null else str(tid_v)
		rows.append({
			"unit_id": uid,
			"display_name": ud.display_name if ud != null else uid,
			"launched": int(st.get("launched", 0)),
			"reached": int(st.get("reached", 0)),
			"destroyed": int(st.get("destroyed", 0)),
			"stopped_by": top_stopper,
			"defender_tip": ud.defender_counter_tip if ud != null else "",
			"concept_tip": ud.concept_tip if ud != null else "",
		})
	return rows


func _ensure_unit_stat(unit_id: String) -> Dictionary:
	if not _unit_stats.has(unit_id):
		_unit_stats[unit_id] = {"launched": 0, "reached": 0, "destroyed": 0, "killed_by": {}}
	return _unit_stats[unit_id] as Dictionary


func _on_unit_launched(_unit: Node2D, unit_id: String, _route_id: String) -> void:
	if not is_active:
		return
	var st: Dictionary = _ensure_unit_stat(unit_id)
	st["launched"] = int(st["launched"]) + 1


func _on_unit_destroyed(_unit: Node2D, unit_id: String, killer_tower_id: String) -> void:
	if not is_active:
		return
	var st: Dictionary = _ensure_unit_stat(unit_id)
	st["destroyed"] = int(st["destroyed"]) + 1
	if not killer_tower_id.is_empty():
		var kb: Dictionary = st["killed_by"] as Dictionary
		kb[killer_tower_id] = int(kb.get(killer_tower_id, 0)) + 1


func _on_unit_reached_target(unit: Node2D, unit_id: String, target_zone: String) -> void:
	if not is_active or mission_finished:
		return
	var st: Dictionary = _ensure_unit_stat(unit_id)
	st["reached"] = int(st["reached"]) + 1
	var ud: AttackUnitData = GameState.get_attack_unit_data(unit_id)
	var val: float = ud.objective_value if ud != null else 15.0
	if unit_id == "data_exfiltrator":
		if target_zone == "database":
			var cut: bool = unit != null and is_encryption_cutting_yield(unit.global_position, get_tree())
			add_objective_progress(val * (0.5 if cut else 1.0), "Data Exfiltrated (Encrypted)" if cut else "Data Exfiltrated")
		else:
			# Reaching core without EXFIL still disrupts half value
			add_objective_progress(val * 0.5, "Core Extraction")
	else:
		var mult: float = 1.0 if (active_mission == null or active_mission.objective_type == "breach") else 0.35
		add_objective_progress(val * mult, "%s Breach" % (ud.display_name if ud != null else unit_id))
