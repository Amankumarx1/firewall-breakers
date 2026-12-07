class_name BreakersMissionController
extends Node2D

## Orchestrates the 5-stage Firewall Breakers mission loop:
## 1. ROE Briefing -> 2/3. Recon & Loadout -> 4. Wave Execution (pooled units + real-time abilities) -> 5. Debrief.

enum MissionStage {
	ROE,
	RECON_LOADOUT,
	EXECUTING,
	DEBRIEF,
}

@onready var map_root: Node2D = $MapRoot
@onready var tile_layer: TileMapLayer = $MapRoot/TileMapLayer
@onready var route_manager: RouteManager = $MapRoot/RouteManager
@onready var towers_container: Node2D = $MapRoot/Towers
@onready var effects_container: Node2D = $MapRoot/Effects
@onready var server_sprite: Sprite2D = $MapRoot/ServerCore
@onready var build_manager: BuildManager = $MapRoot/BuildManager
@onready var defender_ai: DefenderAI = $DefenderAI
@onready var camera: Camera2D = $Camera2D
@onready var hud: Node = $UILayer/BreakersHUD

var mission: MissionData = null
var pool: AttackUnitPool = AttackUnitPool.new()
var stage: MissionStage = MissionStage.ROE
var selected_unit: AttackUnitBase = null

var _spawn_queue: Array[Dictionary] = [] # [{"unit_id": String, "route_id": String, "delay": float}]
var _spawn_timer: float = 0.0
var _active_units_count: int = 0
var _last_wave_launched_total: int = 0
var _speed_mult: float = 1.0
var _sparks: Array[Dictionary] = []
var _spark_drawer: Node2D = null
var _scan_circle_pos: Vector2 = Vector2.ZERO
var _scan_circle_timer: float = 0.0
var sandbox_place_tower_id: String = ""
var _challenge_elapsed: float = 0.0
var _shake_intensity: float = 0.0
var _shake_timer: float = 0.0
var _base_camera_pos: Vector2 = Vector2.ZERO
var _server_anim_timer: float = 0.0
var _server_frame: int = 0


func _ready() -> void:
	var mpath: String = AttackManager.selected_mission_path
	if mpath.is_empty() or not ResourceLoader.exists(mpath):
		mpath = "res://data/missions/mission_01.tres"
	mission = ResourceLoader.load(mpath) as MissionData
	if mission == null:
		mission = MissionData.new()
		mission.id = "mission_01"
		mission.title = "Op Perimeter Recon"
	if not AttackManager.selected_difficulty_override.is_empty():
		mission = mission.duplicate() as MissionData
		mission.difficulty = AttackManager.selected_difficulty_override

	GameState.sandbox_mode = AttackManager.sandbox_range_mode
	GameState.hardened_mode = (mission.difficulty == "hardened") or bool(AttackManager.active_challenge.get("hardened", false))
	GameState.level_finished = false
	GameState.current_wave = 0
	GameState.wave_active = false
	GameState.set_phase(GameState.Phase.PREPARATION)

	LevelController.setup_battlefield_nodes(mission.map_id, map_root, tile_layer, route_manager, build_manager, server_sprite)
	var forced_gw: String = str(AttackManager.active_challenge.get("single_gateway", ""))
	if not forced_gw.is_empty():
		route_manager.set_active_routes([forced_gw])
		AttackManager.selected_route_id = forced_gw
	else:
		route_manager.set_active_routes(["north", "east", "south", "west"])

	AttackManager.reset_mission(mission, true)
	DetectionManager.reset_mission(GameState.hardened_mode, true)
	defender_ai.setup(mission, build_manager, route_manager)
	if AttackManager.sandbox_range_mode:
		for t: TowerBase in defender_ai.get_placed_controls():
			t.set_revealed_to_attacker(true, 0.0)
	pool.prewarm(40)

	if effects_container != null:
		_spark_drawer = Node2D.new()
		_spark_drawer.draw.connect(_on_spark_draw)
		effects_container.add_child(_spark_drawer)

	_connect_signals()
	_fit_battlefield()
	AudioManager.play_music("build_loop")
	Events.mission_started.emit(mission.id)

	if hud != null and hud.has_method("bind_mission"):
		hud.call("bind_mission", self, mission)
	_enter_stage(MissionStage.ROE)


func _exit_tree() -> void:
	_disconnect_signals()
	pool.release_all()
	pool.dispose_all()
	AttackManager.is_active = false
	DetectionManager.reset_mission(false, false)
	Engine.time_scale = 1.0


func _connect_signals() -> void:
	Events.objective_changed.connect(_on_objective_changed)
	Events.detection_changed.connect(_on_detection_changed)
	Events.detection_threshold_crossed.connect(_on_detection_threshold_crossed)
	Events.impact_spark_requested.connect(_on_impact_spark)
	Events.floating_text_requested.connect(_spawn_floating_text)
	Events.screen_shake_requested.connect(_on_screen_shake)
	if ResponsiveManager != null and not ResponsiveManager.layout_changed.is_connected(_on_layout_changed):
		ResponsiveManager.layout_changed.connect(_on_layout_changed)


func _disconnect_signals() -> void:
	if Events.objective_changed.is_connected(_on_objective_changed):
		Events.objective_changed.disconnect(_on_objective_changed)
	if Events.detection_changed.is_connected(_on_detection_changed):
		Events.detection_changed.disconnect(_on_detection_changed)
	if Events.detection_threshold_crossed.is_connected(_on_detection_threshold_crossed):
		Events.detection_threshold_crossed.disconnect(_on_detection_threshold_crossed)
	if Events.impact_spark_requested.is_connected(_on_impact_spark):
		Events.impact_spark_requested.disconnect(_on_impact_spark)
	if Events.floating_text_requested.is_connected(_spawn_floating_text):
		Events.floating_text_requested.disconnect(_spawn_floating_text)
	if Events.screen_shake_requested.is_connected(_on_screen_shake):
		Events.screen_shake_requested.disconnect(_on_screen_shake)
	if ResponsiveManager != null and ResponsiveManager.layout_changed.is_connected(_on_layout_changed):
		ResponsiveManager.layout_changed.disconnect(_on_layout_changed)


func _on_layout_changed(_p: int, _m: Dictionary) -> void:
	_fit_battlefield()


func _fit_battlefield() -> void:
	if camera == null:
		return
	var vp_sz: Vector2 = ResponsiveManager.logical_size if ResponsiveManager != null else get_viewport_rect().size
	var avail_w: float = maxf(320.0, vp_sz.x - 40.0)
	var avail_h: float = maxf(240.0, vp_sz.y - 252.0)
	var world_w: float = float(LevelController.MAP_COLS * LevelController.TILE_SIZE)
	var world_h: float = float(LevelController.MAP_ROWS * LevelController.TILE_SIZE)
	var z: float = clampf(minf(avail_w / world_w, avail_h / world_h), 0.45, 2.0)
	camera.zoom = Vector2(z, z)
	_base_camera_pos = Vector2(world_w * 0.5, 56.0 + world_h * 0.5 + 58.0 / z)
	camera.position = _base_camera_pos


func accept_roe_and_begin() -> void:
	if stage == MissionStage.ROE:
		_enter_stage(MissionStage.RECON_LOADOUT)


func set_speed_multiplier(mult: float) -> void:
	_speed_mult = mult
	Engine.time_scale = mult


func toggle_speed() -> float:
	set_speed_multiplier(2.0 if _speed_mult < 1.5 else 1.0)
	return _speed_mult


func select_ability_mode(ability_id: String) -> Dictionary:
	var chk: Dictionary = AttackManager.can_use_ability(ability_id)
	if not bool(chk.get("ok", false)):
		AttackManager.selected_ability_id = ""
		_refresh_hud()
		return chk
	if ability_id == "obfuscate":
		var res_obf: Dictionary = AttackManager.execute_obfuscate(get_tree())
		AttackManager.selected_ability_id = ""
		_refresh_hud()
		return res_obf
	if ability_id in ["spoof", "pivot", "exfil"] and selected_unit != null and is_instance_valid(selected_unit) and selected_unit.is_alive():
		var direct_res: Dictionary = _trigger_unit_ability(ability_id, selected_unit)
		AttackManager.selected_ability_id = ""
		_refresh_hud()
		return direct_res
	AttackManager.selected_ability_id = "" if AttackManager.selected_ability_id == ability_id else ability_id
	_refresh_hud()
	return {"ok": true, "armed": AttackManager.selected_ability_id}


func _trigger_unit_ability(ability_id: String, unit: AttackUnitBase) -> Dictionary:
	match ability_id:
		"spoof":
			return AttackManager.execute_spoof(unit)
		"pivot":
			return AttackManager.execute_pivot(unit, route_manager, get_tree())
		"exfil":
			return AttackManager.execute_exfil(unit, route_manager)
		_:
			return {"ok": false, "msg": "Unsupported unit ability."}


func _unhandled_input(event: InputEvent) -> void:
	if AttackManager.mission_finished or stage == MissionStage.ROE or stage == MissionStage.DEBRIEF:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc: int = (event as InputEventKey).keycode
		match kc:
			KEY_Q:
				select_ability_mode("scan")
			KEY_W:
				select_ability_mode("spoof")
			KEY_E:
				select_ability_mode("pivot")
			KEY_R:
				select_ability_mode("obfuscate")
			KEY_T:
				select_ability_mode("exfil")
			KEY_SPACE:
				if stage == MissionStage.RECON_LOADOUT and not AttackManager.get_queued_entries().is_empty():
					launch_queued_wave()
				elif stage == MissionStage.EXECUTING:
					toggle_speed()
					_refresh_hud()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
				if stage == MissionStage.RECON_LOADOUT and hud != null and hud.has_method("queue_deck_slot"):
					hud.call("queue_deck_slot", kc - KEY_1)
			KEY_ESCAPE:
				if not AttackManager.selected_ability_id.is_empty():
					AttackManager.selected_ability_id = ""
					_refresh_hud()
					get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if not mb.pressed:
			return
		var world_pos: Vector2 = get_global_mouse_position()
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			AttackManager.selected_ability_id = ""
			sandbox_place_tower_id = ""
			_refresh_hud()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_handle_battlefield_click(world_pos)
			get_viewport().set_input_as_handled()


func _handle_battlefield_click(world_pos: Vector2) -> void:
	var ab_id: String = AttackManager.selected_ability_id
	if ab_id == "scan":
		var res: Dictionary = AttackManager.execute_scan(world_pos, get_tree())
		if bool(res.get("ok", false)):
			_scan_circle_pos = effects_container.to_local(world_pos) if effects_container != null else world_pos
			_scan_circle_timer = 0.65
			AudioManager.play_sfx("scan_ping" if AudioManager.has_sfx("scan_ping") else "ui_click")
			AttackManager.selected_ability_id = ""
		else:
			Events.toast_requested.emit(str(res.get("msg", "SCAN unavailable")), true)
		_refresh_hud()
		return

	if not sandbox_place_tower_id.is_empty() and AttackManager.sandbox_range_mode and build_manager != null:
		var local_bm: Vector2 = build_manager.to_local(world_pos)
		var gx: int = clampi(int(round(local_bm.x / float(BuildManager.TILE_SIZE))) - 1, 0, BuildManager.MAP_COLS - 2)
		var gy: int = clampi(int(round(local_bm.y / float(BuildManager.TILE_SIZE))) - 1, 0, BuildManager.MAP_ROWS - 2)
		var cell := Vector2i(gx, gy)
		var placed: TowerBase = build_manager.place_defender_control(cell, sandbox_place_tower_id, 1, false)
		if placed != null:
			AudioManager.play_sfx("tower_placed" if AudioManager.has_sfx("tower_placed") else "ui_click")
			Events.soc_log_emitted.emit("RANGE", "Placed %s at (%d,%d)" % [sandbox_place_tower_id.to_upper(), gx, gy], "good")
		else:
			Events.toast_requested.emit("Cannot place control on blocked/path tile", true)
		_refresh_hud()
		return

	var near_u: AttackUnitBase = _find_nearest_attack_unit(world_pos, 26.0)
	if near_u != null:
		if selected_unit != null and is_instance_valid(selected_unit):
			selected_unit.is_selected_unit = false
			selected_unit.queue_redraw()
		selected_unit = near_u
		selected_unit.is_selected_unit = true
		selected_unit.queue_redraw()
		if ab_id in ["spoof", "pivot", "exfil"]:
			var ures: Dictionary = _trigger_unit_ability(ab_id, near_u)
			if not bool(ures.get("ok", false)):
				Events.toast_requested.emit(str(ures.get("msg", "Ability blocked")), true)
			AttackManager.selected_ability_id = ""
		_refresh_hud()
		return

	# Check gateway click during Loadout
	if route_manager != null:
		var rid: String = route_manager.get_route_at_pos(route_manager.to_local(world_pos))
		if not rid.is_empty():
			AttackManager.selected_route_id = rid
			route_manager.set_selected_route(rid)
			AudioManager.play_sfx("ui_click")
			_refresh_hud()


func _find_nearest_attack_unit(world_pos: Vector2, max_dist: float) -> AttackUnitBase:
	var best: AttackUnitBase = null
	var best_d_sq: float = max_dist * max_dist
	for node: Node in get_tree().get_nodes_in_group("attack_units"):
		if node is AttackUnitBase and is_instance_valid(node):
			var u: AttackUnitBase = node as AttackUnitBase
			if u.is_alive() and not u.is_pooled_idle:
				var d_sq: float = u.global_position.distance_squared_to(world_pos)
				if d_sq <= best_d_sq:
					best_d_sq = d_sq
					best = u
	return best


func launch_queued_wave() -> Dictionary:
	if stage != MissionStage.RECON_LOADOUT or AttackManager.mission_finished:
		return {"ok": false, "msg": "Can only launch wave from Recon/Loadout phase."}
	var entries: Array[Dictionary] = AttackManager.consume_wave_queue()
	if entries.is_empty():
		return {"ok": false, "msg": "Queue at least one attack unit first."}

	AttackManager.waves_launched += 1
	GameState.current_wave = AttackManager.waves_launched
	GameState.wave_active = true
	GameState.set_phase(GameState.Phase.WAVE_RUNNING)

	_spawn_queue.clear()
	_last_wave_launched_total = 0
	for item: Dictionary in entries:
		var uid: String = str(item.get("unit_id", ""))
		var rid: String = str(item.get("route_id", "north"))
		var ud: AttackUnitData = GameState.get_attack_unit_data(uid)
		if ud == null:
			continue
		var count: int = maxi(1, ud.group_size)
		for g_idx: int in range(count):
			_spawn_queue.append({
				"unit_id": uid,
				"route_id": rid,
				"delay": ud.spawn_interval if g_idx > 0 else 0.35,
			})

	_spawn_timer = 0.05
	_enter_stage(MissionStage.EXECUTING)
	AudioManager.play_sfx("wave_start")
	AudioManager.play_music("wave_loop")
	return {"ok": true, "wave": AttackManager.waves_launched, "queued_spawns": _spawn_queue.size()}


func _process(delta: float) -> void:
	if server_sprite != null and GameState.animations_enabled():
		_server_anim_timer += delta
		if _server_anim_timer >= 0.25:
			_server_anim_timer = 0.0
			_server_frame = (_server_frame + 1) % 4
			server_sprite.frame = _server_frame
	if _shake_timer > 0.0 and camera != null:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		camera.position = _base_camera_pos + Vector2(randf_range(-_shake_intensity, _shake_intensity), randf_range(-_shake_intensity, _shake_intensity))
		if _shake_timer <= 0.0:
			camera.position = _base_camera_pos
	if _scan_circle_timer > 0.0:
		_scan_circle_timer = maxf(0.0, _scan_circle_timer - delta)
		if _spark_drawer != null:
			_spark_drawer.queue_redraw()
	if not _sparks.is_empty():
		for i: int in range(_sparks.size() - 1, -1, -1):
			_sparks[i]["t"] = float(_sparks[i]["t"]) - delta
			if float(_sparks[i]["t"]) <= 0.0:
				_sparks.remove_at(i)
		if _spark_drawer != null:
			_spark_drawer.queue_redraw()

	if stage != MissionStage.EXECUTING or AttackManager.mission_finished:
		return

	if not AttackManager.active_challenge.is_empty():
		var max_det: float = float(AttackManager.active_challenge.get("max_detection", 0.0))
		if max_det > 0.0 and DetectionManager.detection > max_det:
			_trigger_mission_end(false, "challenge_detection_exceeded")
			return
		var t_limit: float = float(AttackManager.active_challenge.get("time_limit_sec", 0.0))
		if t_limit > 0.0:
			_challenge_elapsed += delta
			if _challenge_elapsed > t_limit:
				_trigger_mission_end(false, "challenge_time_expired")
				return

	if not _spawn_queue.is_empty():
		_spawn_timer -= delta
		while _spawn_timer <= 0.0 and not _spawn_queue.is_empty():
			var next_item: Dictionary = _spawn_queue.pop_front()
			_spawn_attack_unit(str(next_item["unit_id"]), str(next_item["route_id"]))
			if not _spawn_queue.is_empty():
				_spawn_timer += float(_spawn_queue[0].get("delay", 0.30))

	if _spawn_queue.is_empty() and int(pool.get_stats()["active"]) == 0:
		_finish_current_wave()


func _spawn_attack_unit(unit_id: String, route_id: String, custom_progress: float = 0.0) -> AttackUnitBase:
	if defender_ai != null and defender_ai.is_unit_filtered(unit_id):
		Events.soc_log_emitted.emit("FILTERED", "Defender FILTER blocked incoming %s!" % unit_id.to_upper(), "bad")
		return null
	var ud: AttackUnitData = GameState.get_attack_unit_data(unit_id)
	var rinfo: RouteManager.RouteInfo = route_manager.get_route(route_id)
	if ud == null or rinfo == null or rinfo.path_2d == null:
		return null
	var start_prog: float = custom_progress
	if start_prog <= 0.0 and ud.start_mid_route:
		start_prog = rinfo.baked_length * 0.42
	var u: AttackUnitBase = pool.spawn_unit(rinfo.path_2d, ud, start_prog, route_id, mission.target_zone if mission != null else "")
	if u == null:
		return null
	_last_wave_launched_total += 1
	route_manager.update_route_enemy_count(route_id, 1)
	u.died.connect(_on_unit_finished.bind(route_id, true))
	u.reached_server.connect(_on_unit_finished.bind(route_id, false))
	u.exfil_completed.connect(_on_unit_finished.bind(route_id, false))
	return u


func _on_unit_finished(unit: AttackUnitBase, route_id: String, was_killed: bool) -> void:
	if route_manager != null:
		route_manager.update_route_enemy_count(route_id, -1)
	if selected_unit == unit:
		selected_unit = null
	if was_killed and is_instance_valid(unit) and unit.can_split_on_death():
		var child_id: String = unit.data.splits_into
		var child_count: int = unit.data.split_count
		var base_prog: float = unit.progress
		for s_i: int in range(child_count):
			_spawn_attack_unit(child_id, route_id, maxf(0.0, base_prog - float(s_i) * 14.0))


func _finish_current_wave() -> void:
	GameState.wave_active = false
	for node: Node in get_tree().get_nodes_in_group("towers"):
		if node is TowerBase and is_instance_valid(node):
			(node as TowerBase).clear_wave_debuffs()

	if AttackManager.objective_progress >= 100.0:
		_trigger_mission_end(true, "objective_complete")
		return

	if defender_ai != null:
		defender_ai.on_wave_ended()

	if not AttackManager.sandbox_range_mode and mission != null and AttackManager.waves_launched >= mission.wave_limit:
		_trigger_mission_end(false, "wave_limit_reached")
		return

	if not AttackManager.sandbox_range_mode and not AttackManager.can_ever_send_any_unit():
		_trigger_mission_end(false, "out_of_budget")
		return

	AudioManager.play_music("build_loop")
	_enter_stage(MissionStage.RECON_LOADOUT)


func _on_objective_changed(new_progress: float, max_progress: float) -> void:
	if stage == MissionStage.DEBRIEF or AttackManager.mission_finished:
		return
	if new_progress >= max_progress:
		_trigger_mission_end(true, "objective_complete")


func _on_detection_changed(new_value: float, _max_value: float, _delta: float) -> void:
	if stage == MissionStage.DEBRIEF or AttackManager.mission_finished or AttackManager.active_challenge.is_empty():
		return
	var max_det: float = float(AttackManager.active_challenge.get("max_detection", 0.0))
	if max_det > 0.0 and new_value > max_det:
		_trigger_mission_end(false, "challenge_detection_exceeded")


func _on_detection_threshold_crossed(threshold_pct: int, _state_name: String) -> void:
	if stage == MissionStage.DEBRIEF or AttackManager.mission_finished:
		return
	if threshold_pct >= DetectionManager.LOCKDOWN_THRESHOLD:
		_trigger_mission_end(false, "lockdown")


func _trigger_mission_end(won: bool, reason: String) -> void:
	if AttackManager.mission_finished:
		return
	AttackManager.mission_finished = true
	AttackManager.mission_won_flag = won
	Engine.time_scale = 1.0
	_spawn_queue.clear()
	pool.release_all()
	GameState.wave_active = false
	GameState.level_finished = true

	var stars: int = 0
	var xp_earned: int = 25
	if won:
		stars = 1
		if DetectionManager.detection <= 70.0:
			stars = 2
		if mission != null and DetectionManager.detection <= mission.par_detection and AttackManager.waves_launched <= mission.par_waves:
			stars = 3
		xp_earned = 90 + stars * 30
		AudioManager.play_sfx("win_jingle")
	else:
		AudioManager.play_sfx("lose_jingle")

	if ProgressManager != null:
		ProgressManager.award_xp(xp_earned, "attack")
		if won and mission != null:
			var key: String = "breakers_%s" % mission.id
			var prev_stars: int = int((ProgressManager.completed_missions.get(key, {}) as Dictionary).get("stars", 0))
			if stars >= prev_stars:
				ProgressManager.completed_missions[key] = {
					"stars": stars,
					"best_detection": DetectionManager.detection,
					"waves_used": AttackManager.waves_launched,
				}
			if not AttackManager.active_challenge.is_empty():
				var cid: String = str(AttackManager.active_challenge.get("id", ""))
				if not cid.is_empty():
					ProgressManager.challenge_records["breakers_%s" % cid] = true
			ProgressManager.save_profile()

	var stats: Dictionary = {
		"mission_id": mission.id if mission != null else "mission_01",
		"title": mission.title if mission != null else "Mission",
		"won": won,
		"reason": reason,
		"stars": stars,
		"xp": xp_earned,
		"detection": DetectionManager.detection,
		"objective": AttackManager.objective_progress,
		"waves_used": AttackManager.waves_launched,
		"playbook": AttackManager.get_playbook_rows(),
		"defender_lesson": mission.defender_lesson if mission != null else "",
	}
	if won:
		Events.mission_won.emit(stars, stats)
	else:
		Events.mission_failed.emit(reason, stats)

	_enter_stage(MissionStage.DEBRIEF, stats)


func _enter_stage(new_stage: MissionStage, extra: Dictionary = {}) -> void:
	stage = new_stage
	if hud != null and hud.has_method("on_stage_changed"):
		hud.call("on_stage_changed", int(stage), extra)
	_refresh_hud()


func _refresh_hud() -> void:
	if hud != null and hud.has_method("refresh_view"):
		hud.call("refresh_view")


func _spawn_floating_text(p_text: String, world_pos: Vector2, p_color: Color) -> void:
	if effects_container == null or not GameState.show_damage_indicators:
		return
	var ft: FloatingText = FloatingText.new()
	effects_container.add_child(ft)
	ft.setup(p_text, world_pos, p_color)


func _on_screen_shake(intensity: float, duration: float) -> void:
	if not GameState.full_animations_enabled():
		return
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_timer = maxf(_shake_timer, duration)


func _on_impact_spark(world_pos: Vector2, color: Color) -> void:
	if _spark_drawer == null:
		return
	_sparks.append({"pos": _spark_drawer.to_local(world_pos), "color": color, "t": 0.25})
	_spark_drawer.queue_redraw()


func _on_spark_draw() -> void:
	if _spark_drawer == null:
		return
	if _scan_circle_timer > 0.0:
		var a: float = clampf(_scan_circle_timer / 0.65, 0.0, 1.0)
		var r_px: float = AttackManager.SCAN_RADIUS_TILES * TowerBase.TILE_SIZE
		_spark_drawer.draw_circle(_scan_circle_pos, r_px, Color(0.0, 0.85, 1.0, 0.12 * a))
		_spark_drawer.draw_arc(_scan_circle_pos, r_px, 0.0, TAU, 40, Color(0.0, 0.85, 1.0, 0.85 * a), 2.0)
	for sp: Dictionary in _sparks:
		var alpha: float = clampf(float(sp["t"]) / 0.25, 0.0, 1.0)
		var col: Color = sp["color"] as Color
		_spark_drawer.draw_circle(sp["pos"] as Vector2, 8.0 * (1.2 - alpha * 0.5), Color(col.r, col.g, col.b, alpha))
