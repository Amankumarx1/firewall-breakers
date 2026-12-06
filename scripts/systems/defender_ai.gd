class_name DefenderAI
extends Node

## Deterministic, seeded rule-based Defender AI for Firewall Breakers.
## Loads starting DefenderLayoutData, reacts to wave composition (>50% counter-pick),
## escalates at Detection thresholds (40% Alerted, 70% Incident Declared), and runs ISOLATE / FILTER.

const COUNTER_CONTROL_MAP: Dictionary = {
	"phishing_bait": "email_filter",
	"sql_injection": "waf",
	"ddos_swarm": "rate_limiter",
	"worm": "patch_server",
	"trojan": "ids_ips",
	"data_exfiltrator": "encryption_gateway",
}

const BALANCED_POOL: Array[String] = [
	"packet_filter",
	"ids_ips",
	"waf",
	"rate_limiter",
	"edr_sentinel",
	"email_filter",
]

const HARDENED_EXTRA_POOL: Array[String] = [
	"ids_ips",
	"waf",
	"rate_limiter",
	"edr_sentinel",
]

var mission: MissionData = null
var build_manager: BuildManager = null
var route_manager: RouteManager = null

var is_hardened: bool = false
var wave_reinforce_cap: int = 3
var wave_reinforcements_placed: int = 0
var incident_reinforcements_placed: int = 0
var emergency_unlocked: bool = false
var emergency_cooldown_duration: float = 30.0
var emergency_cooldown: float = 0.0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _wave_unit_counts: Dictionary = {} # unit_id -> int
var _wave_route_counts: Dictionary = {} # route_id -> int
var _last_wave_unit_counts: Dictionary = {}
var _last_wave_route_counts: Dictionary = {}
var _alert_response_done: bool = false
var _incident_response_done: bool = false
var _next_emergency_is_isolate: bool = true
var _filtered_unit_id: String = ""
var _filter_timer: float = 0.0
var _placed_controls: Array[TowerBase] = []
var _action_history: Array[Dictionary] = []


func _ready() -> void:
	add_to_group("defender_ai_group")
	Events.unit_launched.connect(_on_unit_launched)
	Events.detection_threshold_crossed.connect(_on_detection_threshold_crossed)


func _exit_tree() -> void:
	if Events.unit_launched.is_connected(_on_unit_launched):
		Events.unit_launched.disconnect(_on_unit_launched)
	if Events.detection_threshold_crossed.is_connected(_on_detection_threshold_crossed):
		Events.detection_threshold_crossed.disconnect(_on_detection_threshold_crossed)


func setup(p_mission: MissionData, p_build_mgr: BuildManager, p_route_mgr: RouteManager) -> void:
	mission = p_mission
	build_manager = p_build_mgr
	route_manager = p_route_mgr

	var seed_val: int = p_mission.seed if p_mission != null else 10101
	_rng.seed = seed_val

	is_hardened = (p_mission != null and p_mission.difficulty == "hardened") or GameState.hardened_mode
	wave_reinforce_cap = 5 if is_hardened else 3
	emergency_cooldown_duration = 24.0 if is_hardened else 30.0
	emergency_cooldown = 0.0
	wave_reinforcements_placed = 0
	incident_reinforcements_placed = 0
	emergency_unlocked = false
	_alert_response_done = false
	_incident_response_done = false
	_next_emergency_is_isolate = true
	_filtered_unit_id = ""
	_filter_timer = 0.0
	_wave_unit_counts.clear()
	_wave_route_counts.clear()
	_last_wave_unit_counts.clear()
	_last_wave_route_counts.clear()
	_placed_controls.clear()
	_action_history.clear()

	_deploy_initial_layout()
	if is_hardened:
		_deploy_hardened_extras()


func record_wave_launch(unit_id: String, route_id: String) -> void:
	if not unit_id.is_empty():
		_wave_unit_counts[unit_id] = int(_wave_unit_counts.get(unit_id, 0)) + 1
	if not route_id.is_empty():
		_wave_route_counts[route_id] = int(_wave_route_counts.get(route_id, 0)) + 1


func get_dominant_counter_pick(unit_counts: Dictionary) -> String:
	var total: int = 0
	var top_unit: String = ""
	var top_count: int = 0
	for uid: Variant in unit_counts.keys():
		var c: int = int(unit_counts[uid])
		total += c
		if c > top_count:
			top_count = c
			top_unit = str(uid)
	if total > 0 and float(top_count) > float(total) * 0.5 and COUNTER_CONTROL_MAP.has(top_unit):
		return str(COUNTER_CONTROL_MAP[top_unit])
	return ""


func get_most_used_route(route_counts: Dictionary) -> String:
	var keys: Array = route_counts.keys()
	keys.sort()
	var best_rid: String = ""
	var best_cnt: int = -1
	for rid: Variant in keys:
		var c: int = int(route_counts[rid])
		if c > best_cnt:
			best_cnt = c
			best_rid = str(rid)
	if not best_rid.is_empty():
		return best_rid
	var routes: Array[String] = _get_available_routes()
	if routes.is_empty():
		return "north"
	return routes[_rng.randi_range(0, routes.size() - 1)]


func on_wave_ended() -> Dictionary:
	var snapshot_units: Dictionary = _wave_unit_counts.duplicate()
	var snapshot_routes: Dictionary = _wave_route_counts.duplicate()
	_last_wave_unit_counts = snapshot_units
	_last_wave_route_counts = snapshot_routes
	_wave_unit_counts.clear()
	_wave_route_counts.clear()

	if wave_reinforcements_placed >= wave_reinforce_cap:
		return {"placed": false, "reason": "cap_reached"}

	var target_route: String = get_most_used_route(snapshot_routes)
	var counter_id: String = get_dominant_counter_pick(snapshot_units)
	var was_counter: bool = not counter_id.is_empty()
	var chosen_id: String = counter_id if was_counter else BALANCED_POOL[_rng.randi_range(0, BALANCED_POOL.size() - 1)]

	var tower: TowerBase = _place_near_route(chosen_id, target_route, 1, true)
	if tower == null:
		return {"placed": false, "reason": "no_valid_cell"}

	wave_reinforcements_placed += 1
	Events.defender_reinforced.emit(chosen_id, target_route)
	Events.soc_log_emitted.emit(
		"DEFENDER AI",
		"Added %s near %s Gateway (%s)." % [chosen_id.to_upper(), target_route.to_upper(), "counter-pick" if was_counter else "reinforcement"],
		"warn"
	)
	_action_history.append({
		"event": "wave_reinforce",
		"tower_id": chosen_id,
		"route_id": target_route,
		"counter_pick": was_counter,
	})
	return {"placed": true, "tower_id": chosen_id, "route_id": target_route, "counter_pick": was_counter}


func is_unit_filtered(unit_id: String) -> bool:
	return _filter_timer > 0.0 and not _filtered_unit_id.is_empty() and _filtered_unit_id == unit_id


func get_active_emergency_state() -> Dictionary:
	return {
		"unlocked": emergency_unlocked,
		"cooldown": emergency_cooldown,
		"filtered_unit_id": _filtered_unit_id if _filter_timer > 0.0 else "",
		"filter_timer": _filter_timer,
	}


func get_placed_controls() -> Array[TowerBase]:
	return _placed_controls.duplicate()


func get_action_history() -> Array[Dictionary]:
	return _action_history.duplicate()


func _process(delta: float) -> void:
	if _filter_timer > 0.0:
		_filter_timer = maxf(0.0, _filter_timer - delta)
		if _filter_timer <= 0.0:
			_filtered_unit_id = ""
	if not emergency_unlocked or delta <= 0.0:
		return
	if emergency_cooldown > 0.0:
		emergency_cooldown = maxf(0.0, emergency_cooldown - delta)
	elif DetectionManager.is_active and DetectionManager.detection >= float(DetectionManager.INCIDENT_THRESHOLD):
		trigger_emergency_response()


func trigger_emergency_response() -> Dictionary:
	var use_isolate: bool = _next_emergency_is_isolate
	_next_emergency_is_isolate = not _next_emergency_is_isolate
	emergency_cooldown = emergency_cooldown_duration

	if use_isolate:
		var target_rid: String = get_most_used_route(_wave_route_counts if not _wave_route_counts.is_empty() else _last_wave_route_counts)
		var iso_dur: float = 8.0
		if route_manager != null:
			route_manager.isolate_route(target_rid, iso_dur)
		var affected: int = 0
		if get_tree() != null:
			for node: Node in get_tree().get_nodes_in_group("attack_units"):
				if node is AttackUnitBase:
					var u: AttackUnitBase = node as AttackUnitBase
					if u.is_alive() and u.route_id == target_rid:
						u.apply_slow(0.55, iso_dur)
						affected += 1
		Events.soc_log_emitted.emit("DEFENDER IR", "ISOLATE triggered on %s Gateway (%.0fs throttle, %d unit(s))." % [target_rid.to_upper(), iso_dur, affected], "warn")
		_action_history.append({"event": "emergency_isolate", "route_id": target_rid, "affected": affected})
		return {"kind": "isolate", "route_id": target_rid, "affected": affected}
	else:
		var target_uid: String = _pick_priority_unit_id()
		var fil_dur: float = 10.0
		_filtered_unit_id = target_uid
		_filter_timer = fil_dur
		var affected_u: int = 0
		if get_tree() != null:
			for node: Node in get_tree().get_nodes_in_group("attack_units"):
				if node is AttackUnitBase:
					var u2: AttackUnitBase = node as AttackUnitBase
					if u2.is_alive() and u2.data != null and u2.data.id == target_uid:
						u2.apply_unit_disable(fil_dur)
						affected_u += 1
		Events.soc_log_emitted.emit("DEFENDER IR", "FILTER blocked %s for %.0fs (%d unit(s) halted)." % [target_uid.to_upper(), fil_dur, affected_u], "warn")
		_action_history.append({"event": "emergency_filter", "unit_id": target_uid, "affected": affected_u})
		return {"kind": "filter", "unit_id": target_uid, "affected": affected_u}


func _on_unit_launched(_unit: Node2D, unit_id: String, route_id: String) -> void:
	record_wave_launch(unit_id, route_id)


func _on_detection_threshold_crossed(threshold_pct: int, _state_name: String) -> void:
	if threshold_pct == DetectionManager.ALERT_THRESHOLD and not _alert_response_done:
		_alert_response_done = true
		var learned_counts: Dictionary = _wave_unit_counts if not _wave_unit_counts.is_empty() else _last_wave_unit_counts
		var learned_route: String = get_most_used_route(_wave_route_counts if not _wave_route_counts.is_empty() else _last_wave_route_counts)
		var counter_id: String = get_dominant_counter_pick(learned_counts)
		if counter_id.is_empty():
			var fallback_uid: String = _pick_priority_unit_id()
			counter_id = str(COUNTER_CONTROL_MAP.get(fallback_uid, "ids_ips"))
		var tower: TowerBase = _place_near_route(counter_id, learned_route, 1, true)
		if tower != null:
			Events.defender_reinforced.emit(counter_id, learned_route)
			Events.soc_log_emitted.emit("ALERTED 40%", "Defender AI learned pattern and placed %s on %s!" % [counter_id.to_upper(), learned_route.to_upper()], "warn")
			_action_history.append({"event": "alerted_40", "tower_id": counter_id, "route_id": learned_route})

	elif threshold_pct == DetectionManager.INCIDENT_THRESHOLD and not _incident_response_done:
		_incident_response_done = true
		emergency_unlocked = true
		var routes: Array[String] = _get_available_routes()
		var added: int = 0
		for _i: int in range(2):
			if incident_reinforcements_placed >= 2 or routes.is_empty():
				break
			var rid: String = routes[_rng.randi_range(0, routes.size() - 1)]
			var tid: String = HARDENED_EXTRA_POOL[_rng.randi_range(0, HARDENED_EXTRA_POOL.size() - 1)]
			var tower2: TowerBase = _place_near_route(tid, rid, 1, true)
			if tower2 != null:
				incident_reinforcements_placed += 1
				added += 1
				Events.defender_reinforced.emit(tid, rid)
		trigger_emergency_response()
		Events.soc_log_emitted.emit("INCIDENT 70%", "Incident declared! Emergency responses unlocked (+%d control(s))." % added, "bad")
		_action_history.append({"event": "incident_70", "added_controls": added})


func _deploy_initial_layout() -> void:
	if mission == null or mission.defender_layout == null or build_manager == null:
		return
	for p: Dictionary in mission.defender_layout.placements:
		var tid: String = str(p.get("tower_id", ""))
		var grid: Vector2i = p.get("grid", Vector2i(-1, -1)) as Vector2i
		var lvl: int = maxi(1, int(p.get("level", 1)))
		var hidden: bool = bool(p.get("starts_hidden", true))
		if tid.is_empty() or grid.x < 0:
			continue
		var t: TowerBase = build_manager.place_defender_control(grid, tid, lvl, hidden)
		if t == null:
			var fallback_grid: Vector2i = _find_nearest_free_cell(grid)
			if fallback_grid.x >= 0:
				t = build_manager.place_defender_control(fallback_grid, tid, lvl, hidden)
		if t != null:
			_placed_controls.append(t)


func _deploy_hardened_extras() -> void:
	var routes: Array[String] = _get_available_routes()
	if routes.is_empty():
		return
	for _i: int in range(2):
		var rid: String = routes[_rng.randi_range(0, routes.size() - 1)]
		var tid: String = HARDENED_EXTRA_POOL[_rng.randi_range(0, HARDENED_EXTRA_POOL.size() - 1)]
		var t: TowerBase = _place_near_route(tid, rid, 1, true)
		if t != null:
			Events.defender_reinforced.emit(tid, rid)


func _place_near_route(tower_id: String, route_id: String, level: int, starts_hidden: bool) -> TowerBase:
	if build_manager == null:
		return null
	var cell: Vector2i = _find_placement_near_route(route_id)
	if cell.x < 0:
		return null
	var t: TowerBase = build_manager.place_defender_control(cell, tower_id, level, starts_hidden)
	if t != null:
		_placed_controls.append(t)
	return t


func _find_placement_near_route(route_id: String) -> Vector2i:
	if build_manager == null:
		return Vector2i(-1, -1)
	var samples: Array[Vector2] = []
	if route_manager != null:
		var info: RouteManager.RouteInfo = route_manager.get_route(route_id)
		if info != null and info.baked_points.size() >= 2:
			var step: int = maxi(1, info.baked_points.size() / 8)
			for idx: int in range(1, info.baked_points.size() - 1, step):
				samples.append(info.baked_points[idx])

	var candidates: Array[Vector2i] = []
	for pt: Vector2 in samples:
		var gx_base: int = int(round(pt.x / float(BuildManager.TILE_SIZE)))
		var gy_base: int = int(round(pt.y / float(BuildManager.TILE_SIZE)))
		for dx: int in range(-4, 5):
			for dy: int in range(-4, 5):
				if abs(dx) + abs(dy) < 2:
					continue
				var cand := Vector2i(gx_base + dx, gy_base + dy)
				if build_manager.is_cell_free_for_ai(cand) and not candidates.has(cand):
					candidates.append(cand)

	if not candidates.is_empty():
		return candidates[_rng.randi_range(0, candidates.size() - 1)]

	# Fallback to any free buildable anchor deterministically
	var all_free: Array[Vector2i] = []
	for cell: Variant in build_manager.buildable_tiles.keys():
		var c: Vector2i = cell as Vector2i
		if build_manager.is_cell_free_for_ai(c):
			all_free.append(c)
	all_free.sort()
	if not all_free.is_empty():
		return all_free[_rng.randi_range(0, all_free.size() - 1)]
	return Vector2i(-1, -1)


func _find_nearest_free_cell(origin: Vector2i) -> Vector2i:
	if build_manager == null:
		return Vector2i(-1, -1)
	for radius: int in range(1, 8):
		for dx: int in range(-radius, radius + 1):
			for dy: int in range(-radius, radius + 1):
				var cand: Vector2i = origin + Vector2i(dx, dy)
				if build_manager.is_cell_free_for_ai(cand):
					return cand
	return Vector2i(-1, -1)


func _get_available_routes() -> Array[String]:
	if route_manager == null:
		return ["north", "east", "south", "west"]
	var active: Array[String] = route_manager.get_active_route_ids()
	if not active.is_empty():
		return active
	return route_manager.get_all_route_ids()


func _pick_priority_unit_id() -> String:
	var counts: Dictionary = _wave_unit_counts if not _wave_unit_counts.is_empty() else _last_wave_unit_counts
	var best_uid: String = ""
	var best_cnt: int = -1
	for uid: Variant in counts.keys():
		var c: int = int(counts[uid])
		if c > best_cnt:
			best_cnt = c
			best_uid = str(uid)
	if not best_uid.is_empty():
		return best_uid
	var fallback: Array[String] = ["phishing_bait", "ddos_swarm", "sql_injection", "worm", "trojan", "data_exfiltrator"]
	return fallback[_rng.randi_range(0, fallback.size() - 1)]
