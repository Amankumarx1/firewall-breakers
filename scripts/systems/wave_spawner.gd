class_name WaveSpawner
extends Node

@export var level_data: LevelData
@export var enemy_scene: PackedScene

var route_manager: RouteManager
var wave_director: WaveDirector

var _wave_running: bool = false
var _spawning_done: bool = false
var _active_enemies: Array[EnemyBase] = []
var _spawn_queue: Array[Dictionary] = []
var _wave_elapsed: float = 0.0
var _current_plan: Dictionary = {}
var _wave_start_budget: int = 600
var _wave_start_integrity: int = 100
var _wave_start_patch_points: int = 6
var _rewarded_waves: Dictionary = {}
var _wave_backup_uses: int = 0


func _ready() -> void:
	add_to_group("wave_spawner_group")
	if enemy_scene == null:
		enemy_scene = load("res://scenes/enemies/enemy_base.tscn") as PackedScene
	wave_director = WaveDirector.new()
	wave_director.name = "WaveDirector"
	add_child(wave_director)

	Events.request_start_wave.connect(start_next_wave)
	Events.request_restart_wave.connect(restart_current_wave)
	Events.sandbox_spawn_requested.connect(_on_sandbox_spawn)
	Events.emergency_patch_requested.connect(_on_emergency_patch)
	Events.isolate_gateway_requested.connect(_on_isolate_gateway)


func _exit_tree() -> void:
	if Events.request_start_wave.is_connected(start_next_wave):
		Events.request_start_wave.disconnect(start_next_wave)
	if Events.request_restart_wave.is_connected(restart_current_wave):
		Events.request_restart_wave.disconnect(restart_current_wave)
	if Events.sandbox_spawn_requested.is_connected(_on_sandbox_spawn):
		Events.sandbox_spawn_requested.disconnect(_on_sandbox_spawn)
	if Events.emergency_patch_requested.is_connected(_on_emergency_patch):
		Events.emergency_patch_requested.disconnect(_on_emergency_patch)
	if Events.isolate_gateway_requested.is_connected(_on_isolate_gateway):
		Events.isolate_gateway_requested.disconnect(_on_isolate_gateway)


func initialize_campaign(p_route_manager: RouteManager, p_level_data: LevelData) -> void:
	route_manager = p_route_manager
	level_data = p_level_data
	_rewarded_waves.clear()
	if GameState.challenge_seed > 0:
		wave_director.rng_seed = GameState.challenge_seed
	wave_director.randomize_waves_mode = bool(GameState.active_challenge.get("randomize_waves", false))
	wave_director.prepare_campaign(get_total_waves(), level_data)
	_preview_upcoming_routes(1)


func get_total_waves() -> int:
	if not GameState.active_challenge.is_empty():
		return GameState.total_waves
	return level_data.waves.size() if level_data != null else 10


func _preview_upcoming_routes(next_wave: int) -> void:
	if route_manager == null or next_wave > get_total_waves():
		return
	var plan: Dictionary = wave_director.get_wave_plan(next_wave)
	if not plan.is_empty():
		route_manager.set_active_routes(plan["routes"])


func request_forecast_for_next_wave() -> void:
	var next_w: int = GameState.current_wave + 1
	if next_w > get_total_waves() or GameState.level_finished:
		return
	var fc: Dictionary = wave_director.get_forecast_for_wave(next_w)
	if not fc.is_empty():
		fc["intel_level"] = get_route_intel_level()
		var future_plan: Dictionary = wave_director.get_wave_plan(next_w + 1)
		if not future_plan.is_empty():
			fc["next_wave_routes_count"] = (future_plan.get("routes", []) as Array).size()
		_preview_upcoming_routes(next_w)
		Events.threat_forecast_requested.emit(fc)


func get_route_intel_level() -> int:
	var best_lv: int = 0
	for n: Node in get_tree().get_nodes_in_group("towers"):
		if n is TowerBase and is_instance_valid(n) and not n.is_queued_for_deletion():
			var tb: TowerBase = n as TowerBase
			if tb.data != null and tb.data.reveals_hidden and not tb.is_disabled:
				best_lv = maxi(best_lv, tb.level)
	return best_lv


func get_current_wave_hint() -> String:
	var next_idx: int = GameState.current_wave
	if level_data != null and next_idx < level_data.waves.size():
		return level_data.waves[next_idx].hint_text
	return ""


func get_next_wave_preview() -> String:
	var next_w: int = GameState.current_wave + 1
	if next_w > get_total_waves():
		return ""
	var fc: Dictionary = wave_director.get_forecast_for_wave(next_w)
	if fc.is_empty():
		return ""
	var r_names: Array[String] = []
	for r: Variant in fc["routes"]:
		r_names.append(str(r).to_upper())
	var e_names: Array[String] = []
	for eid: Variant in fc["enemy_ids"]:
		var ed: EnemyData = GameState.get_enemy_data(str(eid))
		e_names.append(ed.display_name if ed != null else str(eid))
	return "W%02d [%s]: %s" % [next_w, "/".join(r_names), ", ".join(e_names)]


func start_next_wave(from_net: bool = false) -> void:
	if _wave_running or GameState.level_finished:
		return
	if GameState.current_wave >= get_total_waves():
		return

	GameState.current_wave += 1
	GameState.reset_wave_telemetry()
	_wave_start_budget = GameState.budget
	_wave_start_integrity = GameState.integrity
	_wave_start_patch_points = GameState.patch_points
	_current_plan = wave_director.get_wave_plan(GameState.current_wave)
	_begin_wave(_current_plan)
	if not from_net:
		var nm: Node = get_node_or_null("/root/NetworkManager")
		if nm != null and bool(nm.call("is_coop")):
			nm.call("send_action", "start_wave", {"wave": GameState.current_wave})


func start_wave_from_net(target_wave: int) -> void:
	if target_wave <= GameState.current_wave or GameState.level_finished:
		return
	start_next_wave(true)


func spawn_duel_threat(enemy_id: String, route_id: String) -> void:
	if GameState.level_finished or route_manager == null:
		return
	var rinfo: RouteManager.RouteInfo = route_manager.get_route(route_id)
	if rinfo == null:
		route_id = "east"
	else:
		rinfo.is_active = true
	var e: EnemyBase = _spawn_enemy(enemy_id, 0.0, route_id)
	if e != null:
		_wave_running = true
		_spawning_done = true
		GameState.wave_active = true
		GameState.enemies_remaining = _active_enemies.size()
		Events.enemies_remaining_changed.emit(GameState.enemies_remaining)
		var ed: EnemyData = GameState.get_enemy_data(enemy_id)
		var ename: String = ed.display_name if ed != null else enemy_id
		Events.soc_log_emitted.emit("RIVAL", "Opponent injected %s into %s GW!" % [ename, route_id.to_upper()], "alert")
		Events.toast_requested.emit("INCOMING RIVAL THREAT: %s (%s)!" % [ename, route_id.to_upper()], true)


func send_duel_threat_to_opponent(enemy_id: String, cost: int, route_id: String) -> Dictionary:
	var nm: Node = get_node_or_null("/root/NetworkManager")
	if nm == null or not bool(nm.call("is_duel")):
		return {"ok": false, "msg": "Only available in 1v1 Breach Duel."}
	if not GameState.spend_budget(cost):
		return {"ok": false, "msg": "Need $%d!" % cost}
	nm.call("send_action", "duel_threat", {"enemy_id": enemy_id, "route_id": route_id})
	var ed: EnemyData = GameState.get_enemy_data(enemy_id)
	var ename: String = ed.display_name if ed != null else enemy_id
	Events.soc_log_emitted.emit("BREACH", "Dispatched %s (-$%d) to rival %s GW!" % [ename, cost, route_id.to_upper()], "good")
	return {"ok": true, "msg": "Dispatched %s!" % ename}


func restart_current_wave() -> void:
	_clear_active_enemies()
	_spawn_queue.clear()
	_wave_running = false
	GameState.wave_active = false
	GameState.level_finished = false
	GameState.budget = _wave_start_budget
	GameState.integrity = _wave_start_integrity
	GameState.patch_points = _wave_start_patch_points
	Events.budget_changed.emit(GameState.budget, 0)
	Events.patch_points_changed.emit(GameState.patch_points, 0)
	Events.integrity_changed.emit(GameState.integrity, GameState.MAX_INTEGRITY)
	for t_node: Node in get_tree().get_nodes_in_group("towers"):
		if t_node.has_method("clear_wave_debuffs"):
			t_node.call("clear_wave_debuffs")
	if GameState.current_wave > 0 and GameState.current_wave <= get_total_waves():
		_current_plan = wave_director.get_wave_plan(GameState.current_wave)
		_begin_wave(_current_plan)


func _clear_active_enemies() -> void:
	for e: EnemyBase in _active_enemies:
		if is_instance_valid(e):
			e.queue_free()
	_active_enemies.clear()
	if route_manager != null:
		route_manager.reset_route_counts()
	GameState.enemies_remaining = 0
	Events.enemies_remaining_changed.emit(0)


func _begin_wave(plan: Dictionary) -> void:
	if plan.is_empty():
		return
	_wave_running = true
	_spawning_done = false
	_wave_elapsed = 0.0
	_wave_backup_uses = 0
	_spawn_queue.clear()
	GameState.wave_active = true
	GameState.set_phase(GameState.Phase.WAVE_RUNNING)

	var active_routes: Array[String] = []
	for r: Variant in plan.get("routes", ["north"]):
		active_routes.append(str(r))
	GameState.wave_routes_active = active_routes.duplicate()
	if route_manager != null:
		route_manager.reset_route_counts()
		route_manager.set_active_routes(active_routes)

	# Attack type and route are independent variables: any attack type may arrive on any active route.
	var route_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	if GameState.challenge_seed > 0:
		route_rng.seed = GameState.challenge_seed + GameState.current_wave * 97
	else:
		route_rng.randomize()

	var scheduled_count: int = 0
	var groups: Array = plan.get("groups", [])
	for grp: Variant in groups:
		var g: Dictionary = grp as Dictionary
		var cnt: int = int(g["count"])
		var interval: float = float(g["interval"])
		var delay: float = float(g["delay"])
		var eid: String = str(g["enemy_id"])
		for i: int in range(cnt):
			var t: float = delay + float(i) * interval
			var chosen_route: String = active_routes[route_rng.randi() % active_routes.size()]
			_spawn_queue.append({
				"time": t,
				"enemy_id": eid,
				"route_id": chosen_route,
			})
			scheduled_count += 1

	_spawn_queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["time"]) < float(b["time"])
	)

	GameState.enemies_remaining = scheduled_count
	Events.enemies_remaining_changed.emit(GameState.enemies_remaining)
	Events.wave_started.emit(GameState.current_wave, get_total_waves())


func _process(delta: float) -> void:
	if not _wave_running or GameState.level_finished:
		return

	_wave_elapsed += delta
	while not _spawn_queue.is_empty() and float(_spawn_queue[0]["time"]) <= _wave_elapsed:
		var item: Dictionary = _spawn_queue.pop_front()
		_spawn_enemy(str(item["enemy_id"]), 0.0, str(item["route_id"]))

	if _spawn_queue.is_empty():
		_spawning_done = true

	_check_wave_complete()


func _spawn_enemy(enemy_id: String, start_progress: float, route_id: String) -> EnemyBase:
	if route_manager == null or enemy_scene == null:
		return null
	var ed: EnemyData = GameState.get_enemy_data(enemy_id)
	if ed == null:
		return null
	var rinfo: RouteManager.RouteInfo = route_manager.get_route(route_id)
	if rinfo == null or rinfo.path_2d == null:
		return null

	var enemy: EnemyBase = enemy_scene.instantiate() as EnemyBase
	rinfo.path_2d.add_child(enemy)
	enemy.setup(ed, start_progress, route_id)
	GameState.total_threats_encountered += 1
	GameState.wave_enemies_spawned += 1
	_active_enemies.append(enemy)
	route_manager.update_route_enemy_count(route_id, 1)

	enemy.died.connect(_on_enemy_removed.bind(true))
	enemy.reached_server.connect(_on_enemy_removed.bind(false))

	if ed.is_boss:
		Events.boss_spawned.emit(ed.display_name)
		Events.screen_shake_requested.emit(7.0, 0.35)

	Events.enemy_spawned.emit(enemy)
	return enemy


func _on_enemy_removed(enemy: EnemyBase, was_killed: bool) -> void:
	_active_enemies.erase(enemy)
	var rid: String = enemy.route_id
	if route_manager != null:
		route_manager.update_route_enemy_count(rid, -1)

	if was_killed and enemy.data != null and enemy.data.is_boss:
		GameState.add_patch_points(2)

	if was_killed and enemy.can_split_on_death():
		var actual_splits: int = 0
		for i: int in range(enemy.data.split_count):
			var offset_prog: float = maxf(0.0, enemy.progress - float(i) * 14.0)
			var child_e: EnemyBase = _spawn_enemy(enemy.data.splits_into, offset_prog, rid)
			if child_e != null:
				GameState.enemies_remaining += 1
				actual_splits += 1
		if actual_splits > 0:
			Events.worm_split_occurred.emit(enemy, actual_splits)

	GameState.enemies_remaining = maxi(0, _spawn_queue.size() + _active_enemies.size())
	Events.enemies_remaining_changed.emit(GameState.enemies_remaining)
	_check_wave_complete()


func _check_wave_complete() -> void:
	if not _wave_running or not _spawning_done:
		return
	if not _active_enemies.is_empty():
		return

	if GameState.sandbox_mode:
		_wave_running = false
		GameState.wave_active = false
		return

	_wave_running = false
	GameState.wave_active = false
	GameState.set_phase(GameState.Phase.WAVE_COMPLETED)

	GameState.build_wave_debrief()
	var w_num: int = GameState.current_wave
	var bonus: int = 0
	if not _rewarded_waves.has(w_num):
		_rewarded_waves[w_num] = true
		bonus = GameState.get_wave_clear_bonus(w_num)
		GameState.add_budget(bonus, true)
		GameState.add_patch_points(2)
		var lvl_id: String = level_data.level_id if level_data != null else GameState.selected_level_id
		ProgressManager.award_objective_xp("def:%s:w%d" % [lvl_id, w_num], 20)
	Events.wave_cleared.emit(w_num, bonus)

	var explicit_report_eid: String = str(_current_plan.get("report_enemy", ""))
	var trigger_social: bool = bool(_current_plan.get("social", false))
	if not explicit_report_eid.is_empty():
		var ed: EnemyData = GameState.get_enemy_data(explicit_report_eid)
		var dname: String = ed.display_name if ed != null else explicit_report_eid
		GameState.unlock_codex_entry(explicit_report_eid, dname)

	var report_eid: String = explicit_report_eid
	if report_eid.is_empty() and GameState.show_learning_explanations and w_num < get_total_waves() and not trigger_social:
		var grps: Array = _current_plan.get("groups", [])
		if not grps.is_empty():
			report_eid = str((grps[0] as Dictionary).get("enemy_id", "phishing_bait"))

	if GameState.challenge_endless and w_num >= wave_director._prepared_waves.size():
		wave_director.prepare_campaign(mini(99, w_num + 5), level_data)

	if not report_eid.is_empty():
		GameState.set_phase(GameState.Phase.THREAT_REPORT)
		Events.threat_report_requested.emit(report_eid, w_num, get_total_waves())

	if GameState.challenge_endless and w_num % 5 == 0:
		ProgressManager.award_research_points(1, "Endless Wave %d" % w_num)

	if w_num >= get_total_waves() and not GameState.challenge_endless and not GameState.level_finished:
		GameState.complete_level(level_data.level_id if level_data != null else "server_room")
	elif not GameState.level_finished:
		GameState.set_phase(GameState.Phase.PREPARATION)
		_preview_upcoming_routes(w_num + 1)
		if report_eid.is_empty():
			if trigger_social:
				Events.social_event_requested.emit()
			else:
				request_forecast_for_next_wave()


func _on_sandbox_spawn(enemy_id: String, route_id: String) -> void:
	if not GameState.sandbox_mode:
		return
	if route_manager != null:
		route_manager.set_active_routes(["north", "east", "south", "west"])
	GameState.wave_active = true
	_wave_running = true
	_spawning_done = true
	var e: EnemyBase = _spawn_enemy(enemy_id, 0.0, route_id)
	if e != null:
		GameState.enemies_remaining = _active_enemies.size()
		Events.enemies_remaining_changed.emit(GameState.enemies_remaining)


func _on_emergency_patch(from_net: bool = false) -> void:
	if not from_net and not GameState.spend_patch_points(3):
		return
	AudioManager.play_sfx("upgrade")
	for e: EnemyBase in _active_enemies:
		if is_instance_valid(e) and e.is_alive():
			e.strip_armor(7.0)
			if not e.is_revealed:
				e.reveal()
	Events.soc_log_emitted.emit("IR", "Emergency CVE Patch applied across all active threats!", "good")
	if not from_net:
		Events.toast_requested.emit("Emergency Patch Deployed! (-3 PP)", false)
		var nm: Node = get_node_or_null("/root/NetworkManager")
		if nm != null and bool(nm.call("is_coop")):
			nm.call("send_action", "emergency", {"kind": "emrg_patch", "route_id": ""})


func _on_isolate_gateway() -> void:
	if route_manager == null or not GameState.spend_patch_points(4):
		return
	var target_rid: String = _pick_target_gateway_id()
	isolate_specific_gateway(target_rid, true)


func _pick_target_gateway_id() -> String:
	if route_manager != null:
		var sel_rid: String = route_manager.get_selected_route_id()
		if not sel_rid.is_empty():
			return sel_rid
		var target_rid: String = "north"
		var best_cnt: int = -1
		for rid: String in route_manager.get_all_route_ids():
			var info: RouteManager.RouteInfo = route_manager.get_route(rid)
			if info != null and info.is_active and info.active_enemy_count > best_cnt:
				best_cnt = info.active_enemy_count
				target_rid = rid
		return target_rid
	return "north"


func isolate_specific_gateway(target_rid: String, show_pp_cost: bool = false, from_net: bool = false) -> Dictionary:
	if route_manager == null or target_rid.is_empty():
		return {"ok": false, "msg": "No route active."}
	var dur: float = 6.0 if show_pp_cost else 4.5
	var slow_amt: float = 0.60 if show_pp_cost else 0.55
	route_manager.isolate_route(target_rid, dur)
	var affected: int = 0
	for e: EnemyBase in _active_enemies:
		if is_instance_valid(e) and e.is_alive() and e.route_id == target_rid:
			e.apply_slow(slow_amt, dur)
			affected += 1
	AudioManager.play_sfx("isolate_gate" if AudioManager.has_sfx("isolate_gate") else "wave_start")
	var cost_suffix: String = " (-4 PP)" if (show_pp_cost and not from_net) else ""
	Events.soc_log_emitted.emit("IR", "Isolated %s Gateway (%.0f%% throttle, %d target(s))." % [target_rid.to_upper(), slow_amt * 100.0, affected], "good")
	Events.toast_requested.emit("Gateway %s Isolated!%s" % [target_rid.to_upper(), cost_suffix], false)
	if not from_net:
		var nm: Node = get_node_or_null("/root/NetworkManager")
		if nm != null and bool(nm.call("is_coop")):
			nm.call("send_action", "emergency", {"kind": "isolate_pp" if show_pp_cost else "isolate", "route_id": target_rid})
	return {"ok": true, "msg": "Isolated %s Gateway (%.1fs)" % [target_rid.to_upper(), dur]}


func filter_specific_gateway(target_rid: String, from_net: bool = false) -> Dictionary:
	if route_manager == null or target_rid.is_empty():
		return {"ok": false, "msg": "No gateway selected."}
	if not from_net and not GameState.spend_patch_points(2):
		return {"ok": false, "msg": "Need 2 Patch Points!"}
	var hits: int = 0
	for e: EnemyBase in _active_enemies:
		if is_instance_valid(e) and e.is_alive() and e.route_id == target_rid:
			e.apply_slow(0.45, 4.0)
			e.take_damage(10.0, "rate_limiter", false)
			hits += 1
	AudioManager.play_sfx("waf_shot")
	Events.soc_log_emitted.emit("FILTER", "Scoped Ingress Filter scrubbed %d threat(s) on %s Gateway." % [hits, target_rid.to_upper()], "good")
	if not from_net:
		var nm: Node = get_node_or_null("/root/NetworkManager")
		if nm != null and bool(nm.call("is_coop")):
			nm.call("send_action", "emergency", {"kind": "filter_gw", "route_id": target_rid})
	return {"ok": true, "msg": "Scoped Filter on %s (%d hits)" % [target_rid.to_upper(), hits]}


func trigger_emergency_action(action_id: String, from_net: bool = false) -> Dictionary:
	match action_id:
		"isolate":
			return isolate_specific_gateway(_pick_target_gateway_id(), false, from_net)
		"traffic_filter":
			var hits: int = 0
			for t_node: Node in get_tree().get_nodes_in_group("towers"):
				if t_node is TowerBase and is_instance_valid(t_node):
					(t_node as TowerBase).notify_rate_limiter_scrub()
			for e: EnemyBase in _active_enemies:
				if is_instance_valid(e) and e.is_alive() and e.data != null and e.data.id in ["ddos_swarm", "dns_impersonator", "phishing_bait"]:
					e.apply_slow(0.55, 3.0)
					e.take_damage(12.0, "rate_limiter", false)
					hits += 1
			AudioManager.play_sfx("waf_shot")
			Events.soc_log_emitted.emit("ACTION", "Traffic Filtering scrubbed firewall saturation & slowed %d network threat(s)." % hits, "good")
			if not from_net:
				var nm: Node = get_node_or_null("/root/NetworkManager")
				if nm != null and bool(nm.call("is_coop")):
					nm.call("send_action", "emergency", {"kind": "traffic_filter", "route_id": ""})
			return {"ok": true, "msg": "Traffic Scrub cleared saturation (%d hits)" % hits}
		"rapid_patch":
			if not from_net and not GameState.spend_patch_points(1):
				return {"ok": false, "msg": "Need 1 Patch Point!"}
			for e: EnemyBase in _active_enemies:
				if is_instance_valid(e) and e.is_alive():
					e.strip_armor(6.0)
			AudioManager.play_sfx("upgrade")
			Events.soc_log_emitted.emit("ACTION", "Rapid Patch stripped vulnerability armor!", "good")
			if not from_net:
				var nm: Node = get_node_or_null("/root/NetworkManager")
				if nm != null and bool(nm.call("is_coop")):
					nm.call("send_action", "emergency", {"kind": "rapid_patch", "route_id": ""})
			return {"ok": true, "msg": "Rapid Patch deployed"}
		"backup_recovery":
			if _wave_backup_uses >= 2:
				return {"ok": false, "msg": "Max 2 Emergency Recoveries per wave! Deploy Backup Vault."}
			_wave_backup_uses += 1
			GameState.restore_integrity(8)
			for t_node: Node in get_tree().get_nodes_in_group("towers"):
				if t_node.has_method("clear_wave_debuffs"):
					t_node.call("clear_wave_debuffs")
			AudioManager.play_sfx("upgrade")
			Events.soc_log_emitted.emit("ACTION", "Emergency Backup Recovery (+8%% Core Integrity, %d/2 wave uses)!" % _wave_backup_uses, "good")
			if not from_net:
				var nm: Node = get_node_or_null("/root/NetworkManager")
				if nm != null and bool(nm.call("is_coop")):
					nm.call("send_action", "emergency", {"kind": "backup_recovery", "route_id": ""})
			return {"ok": true, "msg": "Backup Recovery +8%% (%d/2)" % _wave_backup_uses}
		"security_scan":
			var found: int = 0
			for e: EnemyBase in _active_enemies:
				if is_instance_valid(e) and e.is_alive():
					if e.reveal_temporary(6.5):
						found += 1
					e.take_damage(4.0, "edr_sentinel", false)
			AudioManager.play_sfx("scan_ping" if AudioManager.has_sfx("scan_ping") else "wave_clear")
			Events.soc_log_emitted.emit("ACTION", "Security Sweep flagged %d cloaked threat(s) for 6.5s!" % found, "good")
			if not from_net:
				var nm: Node = get_node_or_null("/root/NetworkManager")
				if nm != null and bool(nm.call("is_coop")):
					nm.call("send_action", "emergency", {"kind": "security_scan", "route_id": ""})
			return {"ok": true, "msg": "Temp Sweep exposed %d (6.5s)" % found}
	return {"ok": false, "msg": "Unknown action"}


func apply_remote_emergency(kind: String, route_id: String) -> void:
	match kind:
		"emrg_patch":
			_on_emergency_patch(true)
		"isolate_pp":
			isolate_specific_gateway(route_id, true, true)
		"isolate":
			isolate_specific_gateway(route_id, false, true)
		"filter_gw":
			filter_specific_gateway(route_id, true)
		_:
			trigger_emergency_action(kind, true)
