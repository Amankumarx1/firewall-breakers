extends Node

const STARTING_BUDGET: int = 600
const STARTING_PATCH_POINTS: int = 6
const MAX_INTEGRITY: int = 100
const SETTINGS_PATH: String = "user://settings.cfg"
const CODEX_PATH: String = "user://codex_save.json"
const PROGRESS_PATH: String = "user://progress.json"

enum AnimationMode { FULL = 0, REDUCED = 1, OFF = 2 }
enum Phase {
	MAIN_MENU,
	MAP_SELECTION,
	PREPARATION,
	PLACING_TOWER,
	WAVE_RUNNING,
	WAVE_COMPLETED,
	THREAT_REPORT,
	PAUSED,
	VICTORY,
	GAME_OVER,
}

var current_phase: Phase = Phase.MAIN_MENU
var budget: int = STARTING_BUDGET
var patch_points: int = STARTING_PATCH_POINTS
var integrity: int = MAX_INTEGRITY
var current_wave: int = 0
var total_waves: int = 10
var wave_active: bool = false
var speed_multiplier: float = 1.0
var enemies_remaining: int = 0

# Run & selection state
var selected_level_path: String = "res://data/waves/level_01.tres"
var selected_level_id: String = "server_room"
var hardened_mode: bool = false
var sandbox_mode: bool = false
var total_kills: int = 0
var total_earned: int = 0
var level_finished: bool = false

# Phase 8 Challenge & Session Telemetry
var active_challenge: Dictionary = {}
var challenge_upgrades_disabled: bool = false
var challenge_perfect_network: bool = false
var challenge_endless: bool = false
var challenge_seed: int = 0
var run_elapsed_sec: float = 0.0
var wave_honeypot_rp_awarded: bool = false

# Security learning telemetry
var wave_l4_bypasses: int = 0
var wave_zero_day_evasions: int = 0
var wave_ddos_congestions: int = 0
var wave_creds_stolen: int = 0
var total_threats_encountered: int = 0
var total_threats_detected: int = 0
var total_threats_missed: int = 0
var towers_deployed_names: Array[String] = []
var integrity_loss_by_enemy: Dictionary = {}
var last_wave_debrief: String = ""
var wave_routes_active: Array[String] = []
var wave_enemies_spawned: int = 0
var wave_enemies_killed: int = 0
var wave_enemies_leaked: int = 0
var wave_integrity_damage: int = 0
var wave_upgrades_count: int = 0

# Settings
var master_volume: float = 1.0
var music_volume: float = 0.75
var sfx_volume: float = 0.85
var fullscreen_enabled: bool = false
var resolution_index: int = 1
var ui_scale: float = 1.0
var animation_mode: int = AnimationMode.FULL
var show_tooltips: bool = true
var show_damage_indicators: bool = true
var show_learning_explanations: bool = true

# Codex & progression
var unlocked_codex: Dictionary = {}
var codex_data: Dictionary = {}
var events_data: Array = []
var best_stars: Dictionary = {}
var best_integrity: Dictionary = {}
var has_saved_run: bool = false

var _tower_catalog: Array[TowerData] = []
var _enemy_catalog: Dictionary = {}
var _attack_unit_catalog: Dictionary = {}
var _ability_catalog: Dictionary = {}


func _ready() -> void:
	load_settings()
	load_codex_file()
	load_events_file()
	load_codex_unlocks()
	load_progress()
	_load_catalogs()


func _load_catalogs() -> void:
	var tower_paths: Array[String] = [
		"res://data/towers/packet_filter.tres",
		"res://data/towers/waf.tres",
		"res://data/towers/ids_ips.tres",
		"res://data/towers/rate_limiter.tres",
		"res://data/towers/backup_vault.tres",
		"res://data/towers/antivirus.tres",
		"res://data/towers/honeypot.tres",
		"res://data/towers/network_segmentation.tres",
		"res://data/towers/patch_server.tres",
		"res://data/towers/mfa_gateway.tres",
		"res://data/towers/email_filter.tres",
		"res://data/towers/edr_sentinel.tres",
		"res://data/towers/encryption_gateway.tres",
	]
	_tower_catalog.clear()
	for p: String in tower_paths:
		if ResourceLoader.exists(p):
			var td: TowerData = load(p) as TowerData
			if td != null:
				_tower_catalog.append(td)

	var enemy_paths: Array[String] = [
		"res://data/enemies/phishing_bait.tres",
		"res://data/enemies/ddos_swarm.tres",
		"res://data/enemies/sql_injection.tres",
		"res://data/enemies/worm.tres",
		"res://data/enemies/mini_worm.tres",
		"res://data/enemies/trojan.tres",
		"res://data/enemies/ransomware.tres",
		"res://data/enemies/zero_day.tres",
		"res://data/enemies/credential_thief.tres",
		"res://data/enemies/dns_impersonator.tres",
		"res://data/enemies/insider_threat.tres",
		"res://data/enemies/supply_chain_intruder.tres",
		"res://data/enemies/data_exfiltrator.tres",
		"res://data/enemies/zero_day_phantom.tres",
	]
	_enemy_catalog.clear()
	for p: String in enemy_paths:
		if ResourceLoader.exists(p):
			var ed: EnemyData = load(p) as EnemyData
			if ed != null:
				_enemy_catalog[ed.id] = ed

	_attack_unit_catalog.clear()
	for p: String in [
		"res://data/attack_units/phishing_bait.tres",
		"res://data/attack_units/ddos_swarm.tres",
		"res://data/attack_units/sql_injection.tres",
		"res://data/attack_units/worm.tres",
		"res://data/attack_units/mini_worm.tres",
		"res://data/attack_units/trojan.tres",
		"res://data/attack_units/data_exfiltrator.tres",
		"res://data/attack_units/credential_thief.tres",
		"res://data/attack_units/zero_day.tres",
		"res://data/attack_units/ransomware.tres",
		"res://data/attack_units/insider_threat.tres",
		"res://data/attack_units/dns_impersonator.tres",
		"res://data/attack_units/supply_chain_intruder.tres",
	]:
		if ResourceLoader.exists(p):
			var aud: AttackUnitData = load(p) as AttackUnitData
			if aud != null:
				_attack_unit_catalog[aud.id] = aud

	_ability_catalog.clear()
	for p: String in [
		"res://data/abilities/scan.tres",
		"res://data/abilities/spoof.tres",
		"res://data/abilities/pivot.tres",
		"res://data/abilities/obfuscate.tres",
		"res://data/abilities/exfil.tres",
	]:
		if ResourceLoader.exists(p):
			var abd: AbilityData = load(p) as AbilityData
			if abd != null:
				_ability_catalog[abd.id] = abd


func get_tower_catalog() -> Array[TowerData]:
	return _tower_catalog


func get_tower_data(id: String) -> TowerData:
	for td: TowerData in _tower_catalog:
		if td.id == id:
			return td
	return null


func get_enemy_data(id: String) -> EnemyData:
	return _enemy_catalog.get(id, null) as EnemyData


func get_attack_unit_data(id: String) -> AttackUnitData:
	return _attack_unit_catalog.get(id, null) as AttackUnitData


func get_attack_unit_catalog(include_stretch: bool = true) -> Array[AttackUnitData]:
	var out: Array[AttackUnitData] = []
	var keys: Array[String] = ["phishing_bait", "ddos_swarm", "sql_injection", "worm", "trojan", "data_exfiltrator"]
	if include_stretch:
		keys.append_array(["credential_thief", "zero_day", "ransomware", "insider_threat", "dns_impersonator", "supply_chain_intruder"])
	for key: String in keys:
		var aud: AttackUnitData = get_attack_unit_data(key)
		if aud != null:
			out.append(aud)
	return out


func get_ability_data(id: String) -> AbilityData:
	return _ability_catalog.get(id, null) as AbilityData


func get_ability_catalog() -> Array[AbilityData]:
	var out: Array[AbilityData] = []
	for key: String in ["scan", "spoof", "pivot", "obfuscate", "exfil"]:
		var abd: AbilityData = get_ability_data(key)
		if abd != null:
			out.append(abd)
	return out


func get_main_enemies() -> Array[EnemyData]:
	var list: Array[EnemyData] = []
	for key: String in [
		"phishing_bait", "ddos_swarm", "sql_injection", "worm", "trojan", "zero_day", "ransomware",
		"credential_thief", "dns_impersonator", "insider_threat", "supply_chain_intruder", "data_exfiltrator", "zero_day_phantom",
	]:
		var ed: EnemyData = get_enemy_data(key)
		if ed != null:
			list.append(ed)
	return list


func set_phase(new_phase: Phase) -> void:
	if current_phase == new_phase:
		return
	current_phase = new_phase
	Events.phase_changed.emit(int(current_phase))


func reset_level(waves_count: int = 10, start_budget: int = STARTING_BUDGET) -> void:
	if sandbox_mode:
		budget = 9999
		patch_points = 99
	else:
		budget = int(round(start_budget * 0.90)) if hardened_mode else start_budget
		patch_points = STARTING_PATCH_POINTS
	integrity = MAX_INTEGRITY
	current_wave = 0
	total_waves = waves_count
	wave_active = false
	enemies_remaining = 0
	total_kills = 0
	total_earned = 0
	total_threats_encountered = 0
	total_threats_detected = 0
	total_threats_missed = 0
	towers_deployed_names.clear()
	level_finished = false
	run_elapsed_sec = 0.0
	wave_honeypot_rp_awarded = false
	integrity_loss_by_enemy.clear()
	last_wave_debrief = ""
	reset_wave_telemetry()
	set_speed(1.0)
	set_phase(Phase.PREPARATION)
	Events.budget_changed.emit(budget, 0)
	Events.patch_points_changed.emit(patch_points, 0)
	Events.integrity_changed.emit(integrity, MAX_INTEGRITY)
	Events.enemies_remaining_changed.emit(0)


func reset_wave_telemetry() -> void:
	wave_l4_bypasses = 0
	wave_zero_day_evasions = 0
	wave_ddos_congestions = 0
	wave_creds_stolen = 0
	wave_routes_active.clear()
	wave_enemies_spawned = 0
	wave_enemies_killed = 0
	wave_enemies_leaked = 0
	wave_integrity_damage = 0
	wave_upgrades_count = 0
	wave_honeypot_rp_awarded = false


func get_wave_telemetry_snapshot() -> Dictionary:
	return {
		"routes": wave_routes_active.duplicate(),
		"spawned": wave_enemies_spawned,
		"killed": wave_enemies_killed,
		"leaked": wave_enemies_leaked,
		"integrity_damage": wave_integrity_damage,
		"upgrades": wave_upgrades_count,
		"towers": towers_deployed_names.duplicate(),
		"debrief": last_wave_debrief if not last_wave_debrief.is_empty() else build_wave_debrief(),
	}


func build_wave_debrief() -> String:
	var notes: Array[String] = []
	if wave_zero_day_evasions > 0:
		notes.append("Zero-Day evaded %d signature shots — deploy Patch Server, Antivirus, or Lv3 IDS/IPS!" % wave_zero_day_evasions)
	if wave_l4_bypasses > 0:
		notes.append("SQLi bypassed %d L3/L4 Packet Filter hits — layer a WAF (L7 HTTP)!" % wave_l4_bypasses)
	if wave_ddos_congestions > 0:
		notes.append("DDoS congested %d firewall(s) — add a Rate Limiter to scrub floods!" % wave_ddos_congestions)
	if wave_creds_stolen > 0:
		notes.append("Phishing stole $%d in credentials — Email Filter neutralizes lures!" % wave_creds_stolen)
	if notes.is_empty():
		last_wave_debrief = "Clean Defense: Threats countered at the proper OSI layer!"
	else:
		last_wave_debrief = notes[0]
	return last_wave_debrief


func get_top_vulnerability_takeaway() -> String:
	if integrity_loss_by_enemy.is_empty():
		return "ZERO BREACHES — Full defense-in-depth across every OSI layer!"
	var worst_id: String = ""
	var worst_dmg: int = -1
	for k: Variant in integrity_loss_by_enemy.keys():
		var d: int = int(integrity_loss_by_enemy[k])
		if d > worst_dmg:
			worst_dmg = d
			worst_id = str(k)
	var ed: EnemyData = get_enemy_data(worst_id)
	var ename: String = ed.display_name if ed != null else worst_id
	var tip: String = ed.stopped_by_summary if (ed != null and not ed.stopped_by_summary.is_empty()) else "Layered defenses"
	return "Top Threat: %s (%d%% loss) — Counter with %s" % [ename, worst_dmg, tip]


func can_afford_patch(points: int) -> bool:
	return patch_points >= points


func spend_patch_points(points: int) -> bool:
	if patch_points < points:
		Events.purchase_failed.emit("Not enough Patch Points!")
		Events.toast_requested.emit("Insufficient Patch Points (%d needed)" % points, true)
		return false
	patch_points -= points
	Events.patch_points_changed.emit(patch_points, -points)
	return true


func add_patch_points(points: int) -> void:
	if points == 0:
		return
	patch_points += points
	Events.patch_points_changed.emit(patch_points, points)


func can_afford(amount: int) -> bool:
	return budget >= amount


func spend_budget(amount: int) -> bool:
	if amount < 0:
		return false
	if budget < amount:
		Events.purchase_failed.emit("Not enough budget!")
		Events.toast_requested.emit("Insufficient Budget ($%d needed)" % amount, true)
		return false
	budget -= amount
	Events.budget_changed.emit(budget, -amount)
	return true


func add_budget(amount: int, count_toward_earned: bool = true) -> void:
	budget += amount
	if count_toward_earned and amount > 0:
		total_earned += amount
	Events.budget_changed.emit(budget, amount)


func restore_integrity(amount: int) -> void:
	if level_finished or amount <= 0:
		return
	integrity = mini(MAX_INTEGRITY, integrity + amount)
	Events.integrity_changed.emit(integrity, MAX_INTEGRITY)


func apply_integrity_damage(amount: int, attacker_id: String = "") -> void:
	if level_finished:
		return
	var mitigated: int = amount
	if attacker_id == "data_exfiltrator":
		for node_eg: Node in get_tree().get_nodes_in_group("towers"):
			if node_eg is TowerBase and is_instance_valid(node_eg) and not node_eg.is_queued_for_deletion():
				var teg: TowerBase = node_eg as TowerBase
				if teg.data != null and teg.data.id == "encryption_gateway" and not teg.is_disabled:
					mitigated = maxi(1, int(ceil(float(mitigated) * 0.55)))
					Events.soc_log_emitted.emit("CRYPTO", "Encryption Gateway cut Data Exfiltrator siphon loss!", "good")
					break
	if attacker_id in ["credential_thief", "insider_threat"] and ResearchCatalog.has_research("id_auth_resilience"):
		mitigated = maxi(1, int(ceil(float(mitigated) * 0.75)))
	if mitigated >= 10:
		for node: Node in get_tree().get_nodes_in_group("towers"):
			if node is TowerBase and is_instance_valid(node) and not node.is_queued_for_deletion():
				var tb: TowerBase = node as TowerBase
				if tb.data != null and tb.data.restores_disabled and not tb.is_disabled:
					mitigated = maxi(1, int(ceil(float(mitigated) * 0.65)))
					break
	integrity = maxi(0, integrity - mitigated)
	Events.integrity_changed.emit(integrity, MAX_INTEGRITY)
	Events.screen_shake_requested.emit(6.0, 0.22)
	var perfect_fail: bool = challenge_perfect_network and integrity < MAX_INTEGRITY
	if integrity <= 0 or perfect_fail:
		level_finished = true
		set_speed(1.0)
		set_phase(Phase.GAME_OVER)
		var stats: Dictionary = {
			"waves_survived": maxi(0, current_wave - 1),
			"total_waves": total_waves,
			"total_kills": total_kills,
			"total_earned": total_earned,
			"integrity": integrity,
			"perfect_failed": perfect_fail,
		}
		Events.level_lost.emit(stats["waves_survived"], stats)


func calculate_stars() -> int:
	if integrity >= 80:
		return 3
	if integrity >= 50:
		return 2
	return 1


func complete_level(level_id: String = "server_room") -> void:
	if level_finished:
		return
	level_finished = true
	set_speed(1.0)
	set_phase(Phase.VICTORY)
	var stars: int = calculate_stars()
	var prev_stars: int = int(best_stars.get(level_id, 0))
	if stars > prev_stars:
		best_stars[level_id] = stars
	var prev_integ: int = int(best_integrity.get(level_id, 0))
	if integrity > prev_integ:
		best_integrity[level_id] = integrity
	has_saved_run = false
	save_progress()
	ProgressManager.mark_mission_completed("def_" + level_id, "defence", 160 + stars * 40)
	var stats: Dictionary = {
		"waves_survived": total_waves,
		"total_waves": total_waves,
		"total_kills": total_kills,
		"total_earned": total_earned,
		"integrity": integrity,
	}
	Events.level_won.emit(stars, stats)


func set_speed(mult: float) -> void:
	speed_multiplier = clampf(mult, 1.0, 2.0)
	Engine.time_scale = speed_multiplier
	Events.speed_changed.emit(speed_multiplier)


func toggle_speed() -> void:
	if is_equal_approx(speed_multiplier, 1.0):
		set_speed(2.0)
	else:
		set_speed(1.0)


func get_wave_clear_bonus(wave_num: int) -> int:
	return 25 + 5 * wave_num


func is_web() -> bool:
	return OS.has_feature("web")


func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")


func animations_enabled() -> bool:
	return animation_mode != AnimationMode.OFF


func full_animations_enabled() -> bool:
	return animation_mode == AnimationMode.FULL


func unlock_codex_entry(entry_id: String, display_name: String = "") -> void:
	if unlocked_codex.get(entry_id, false):
		return
	unlocked_codex[entry_id] = true
	save_codex_unlocks()
	var label_name: String = display_name if not display_name.is_empty() else entry_id.capitalize()
	Events.codex_entry_unlocked.emit(entry_id, label_name)
	Events.toast_requested.emit("Codex Updated: %s" % label_name, false)


func is_codex_unlocked(entry_id: String) -> bool:
	return bool(unlocked_codex.get(entry_id, false))


func load_codex_file() -> void:
	if not FileAccess.file_exists("res://data/codex.json"):
		return
	var file: FileAccess = FileAccess.open("res://data/codex.json", FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		codex_data = parsed as Dictionary


func load_events_file() -> void:
	if not FileAccess.file_exists("res://data/events.json"):
		return
	var file: FileAccess = FileAccess.open("res://data/events.json", FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_ARRAY:
		events_data = parsed as Array


func save_codex_unlocks() -> void:
	var file: FileAccess = FileAccess.open(CODEX_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(unlocked_codex, "\t"))


func load_codex_unlocks() -> void:
	if not FileAccess.file_exists(CODEX_PATH):
		return
	var file: FileAccess = FileAccess.open(CODEX_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		unlocked_codex = parsed as Dictionary


func save_progress() -> void:
	var data: Dictionary = {
		"best_stars": best_stars,
		"best_integrity": best_integrity,
		"has_saved_run": has_saved_run,
	}
	SaveManager.save_json_dict(PROGRESS_PATH, data)


func load_progress() -> void:
	var d: Dictionary = SaveManager.load_json_dict(PROGRESS_PATH, {
		"best_stars": {},
		"best_integrity": {},
		"has_saved_run": false,
	})
	best_stars = (d.get("best_stars", {}) as Dictionary).duplicate(true) if typeof(d.get("best_stars")) == TYPE_DICTIONARY else {}
	best_integrity = (d.get("best_integrity", {}) as Dictionary).duplicate(true) if typeof(d.get("best_integrity")) == TYPE_DICTIONARY else {}
	has_saved_run = bool(d.get("has_saved_run", false))


func save_settings() -> void:
	SaveManager.save_settings_dict({
		"master_volume": master_volume,
		"music_volume": music_volume,
		"sfx_volume": sfx_volume,
		"fullscreen": fullscreen_enabled,
		"resolution_index": resolution_index,
		"ui_scale": ui_scale,
		"animation_mode": animation_mode,
		"show_tooltips": show_tooltips,
		"show_damage_indicators": show_damage_indicators,
		"show_learning_explanations": show_learning_explanations,
	})
	apply_settings()
	Events.settings_changed.emit()


func load_settings() -> void:
	var s: Dictionary = SaveManager.load_settings_dict()
	master_volume = float(s.get("master_volume", 1.0))
	music_volume = float(s.get("music_volume", 0.75))
	sfx_volume = float(s.get("sfx_volume", 0.85))
	fullscreen_enabled = bool(s.get("fullscreen", false))
	resolution_index = int(s.get("resolution_index", 1))
	ui_scale = float(s.get("ui_scale", 1.0))
	animation_mode = int(s.get("animation_mode", AnimationMode.FULL))
	show_tooltips = bool(s.get("show_tooltips", true))
	show_damage_indicators = bool(s.get("show_damage_indicators", true))
	show_learning_explanations = bool(s.get("show_learning_explanations", true))
	apply_settings()


func reset_settings_to_defaults() -> void:
	master_volume = 1.0
	music_volume = 0.75
	sfx_volume = 0.85
	fullscreen_enabled = false
	resolution_index = 1
	ui_scale = 1.0
	animation_mode = AnimationMode.FULL
	show_tooltips = true
	show_damage_indicators = true
	show_learning_explanations = true
	save_settings()


func apply_settings() -> void:
	if not is_web() and not is_mobile():
		if fullscreen_enabled:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var resolutions: Array[Vector2i] = [
				Vector2i(1280, 720),
				Vector2i(1600, 900),
				Vector2i(1920, 1080),
			]
			var idx: int = clampi(resolution_index, 0, resolutions.size() - 1)
			var target_sz: Vector2i = resolutions[idx]
			var usable: Rect2i = DisplayServer.screen_get_usable_rect()
			if usable.size.x > 320 and usable.size.y > 240:
				target_sz.x = mini(target_sz.x, usable.size.x)
				target_sz.y = mini(target_sz.y, usable.size.y)
			DisplayServer.window_set_size(target_sz)
	var rmgr: Node = get_node_or_null("/root/ResponsiveManager")
	if rmgr != null:
		rmgr.call("recompute_layout")
	elif get_tree() != null and get_tree().root != null:
		get_tree().root.content_scale_factor = clampf(ui_scale, 0.85, 1.25)
	AudioManager.apply_volumes(music_volume, sfx_volume, master_volume)
