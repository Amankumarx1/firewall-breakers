class_name WaveDirector
extends Node

const ALL_ROUTES: Array[String] = ["north", "east", "south", "west"]

var rng_seed: int = 0
var randomize_waves_mode: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _last_combo_signature: String = ""
var _prepared_waves: Dictionary = {} # wave_num -> { "routes": Array[String], "groups": Array[Dictionary], "threat_level": String, "report_enemy": String, "social": bool }


func prepare_campaign(total_waves: int, level_data: LevelData) -> void:
	_prepared_waves.clear()
	_last_combo_signature = ""
	if rng_seed > 0:
		_rng.seed = rng_seed
	else:
		_rng.randomize()
	for w: int in range(1, total_waves + 1):
		var routes: Array[String] = _select_routes_for_wave(w, total_waves)
		var groups: Array[Dictionary] = []
		var report_enemy: String = ""
		var social: bool = false

		if not randomize_waves_mode and level_data != null and w - 1 < level_data.waves.size():
			var wd: WaveData = level_data.waves[w - 1]
			report_enemy = wd.threat_report_enemy_id
			social = wd.trigger_social_event
			for gi: int in range(wd.groups.size()):
				var grp: WaveGroup = wd.groups[gi]
				groups.append({
					"enemy_id": grp.enemy_id,
					"count": grp.count,
					"interval": grp.spawn_interval,
					"delay": grp.start_delay,
					"group_idx": gi,
				})
		else:
			groups = _generate_fallback_groups(w)
			if w % 3 == 0:
				social = true
			report_enemy = str(groups[0]["enemy_id"]) if not groups.is_empty() else "phishing_bait"

		var threat_lvl: String = "LOW"
		if routes.size() >= 4 or w >= total_waves:
			threat_lvl = "CRITICAL"
		elif routes.size() == 3 or w >= 6:
			threat_lvl = "HIGH"
		elif routes.size() == 2:
			threat_lvl = "MODERATE"

		_prepared_waves[w] = {
			"wave_number": w,
			"routes": routes,
			"groups": groups,
			"threat_level": threat_lvl,
			"report_enemy": report_enemy,
			"social": social,
		}


func _select_routes_for_wave(wave_num: int, total_waves: int) -> Array[String]:
	# Section 11 exact route schedule for 10-wave campaign (+ scaling for 12/15 waves)
	if wave_num == 1:
		return _commit(["north"])
	if wave_num == 2:
		return _commit(["west"])
	if wave_num == 3:
		return _commit(["north", "east"])
	if wave_num == 4:
		return _commit(["south", "west"])
	if wave_num == 5:
		return _pick_unique_random_routes(2)
	if wave_num == 6:
		return _pick_unique_random_routes(3)
	if wave_num == 7:
		return _commit(["north", "east", "south", "west"])
	if wave_num == 8:
		return _pick_unique_random_routes(2 if _rng.randf() < 0.45 else 3)
	if wave_num == 9:
		return _commit(["north", "east", "south", "west"])
	if wave_num >= total_waves:
		return _commit(["north", "east", "south", "west"])
	return _pick_unique_random_routes(3 if wave_num % 2 == 0 else 4)


func _commit(arr: Array) -> Array[String]:
	var typed: Array[String] = []
	for x: Variant in arr:
		typed.append(str(x))
	_last_combo_signature = ",".join(typed)
	return typed


func _pick_unique_random_routes(count: int) -> Array[String]:
	for _attempt: int in range(6):
		var pool: Array[String] = ALL_ROUTES.duplicate()
		for i: int in range(pool.size() - 1, 0, -1):
			var j: int = _rng.randi_range(0, i)
			var tmp: String = pool[i]
			pool[i] = pool[j]
			pool[j] = tmp
		var picked: Array[String] = pool.slice(0, clampi(count, 1, 4))
		var sorted_check: Array[String] = picked.duplicate()
		sorted_check.sort()
		var sig: String = ",".join(sorted_check)
		if sig != _last_combo_signature:
			_last_combo_signature = sig
			return picked
	var fallback: Array[String] = ALL_ROUTES.slice(0, count)
	_last_combo_signature = ",".join(fallback)
	return fallback


func _generate_fallback_groups(w: int) -> Array[Dictionary]:
	var pool: Array[String] = [
		"phishing_bait", "ddos_swarm", "sql_injection", "credential_thief",
		"dns_impersonator", "worm", "trojan", "insider_threat",
		"supply_chain_intruder", "data_exfiltrator", "zero_day_phantom",
	]
	var max_idx: int = mini(pool.size() - 1, 3 + w)
	var e1: String = pool[_rng.randi_range(0, max_idx)]
	var e2: String = pool[_rng.randi_range(0, max_idx)]
	var out: Array[Dictionary] = [
		{"enemy_id": e1, "count": 5 + w, "interval": 0.65, "delay": 0.0, "group_idx": 0},
		{"enemy_id": e2, "count": 3 + int(w * 0.6), "interval": 0.85, "delay": 1.6, "group_idx": 1},
	]
	if w >= 5 and w % 5 == 0:
		out.append({"enemy_id": "ransomware", "count": 1 + int(w / 10), "interval": 3.0, "delay": 3.5, "group_idx": 2})
	return out


func get_wave_plan(wave_num: int) -> Dictionary:
	return _prepared_waves.get(wave_num, {}) as Dictionary


func get_forecast_for_wave(wave_num: int) -> Dictionary:
	var plan: Dictionary = get_wave_plan(wave_num)
	if plan.is_empty():
		return {}
	var enemy_ids: Array[String] = []
	var enemy_counts: Dictionary = {}
	var total_count: int = 0
	for g: Variant in plan["groups"]:
		var gd: Dictionary = g as Dictionary
		var eid: String = str(gd["enemy_id"])
		var cnt: int = int(gd.get("count", 1))
		total_count += cnt
		enemy_counts[eid] = int(enemy_counts.get(eid, 0)) + cnt
		if not enemy_ids.has(eid):
			enemy_ids.append(eid)
	return {
		"wave_number": wave_num,
		"routes": plan["routes"],
		"enemy_ids": enemy_ids,
		"enemy_counts": enemy_counts,
		"total_enemies": total_count,
		"threat_level": plan["threat_level"],
		"strategy_tip": _build_strategy_tip(enemy_ids),
	}


func _build_strategy_tip(enemy_ids: Array[String]) -> String:
	var tips: Array[String] = []
	if enemy_ids.has("ransomware"):
		tips.append("Place Backup Vault to halve Ransomware core impact and focus burst DPS!")
	if enemy_ids.has("trojan"):
		tips.append("Place IDS/IPS near junctions to reveal disguised Trojans.")
	if enemy_ids.has("sql_injection"):
		tips.append("Use Web Application Firewall (WAF) against SQL Injection HTTP payloads.")
	if enemy_ids.has("ddos_swarm"):
		tips.append("Deploy Rate Limiter to slow DDoS floods.")
	if enemy_ids.has("worm") or enemy_ids.has("zero_day") or enemy_ids.has("zero_day_phantom"):
		tips.append("Press ALL (B) to add EDR Sentinel, Antivirus, Patch Server or Segmentation!")
	if enemy_ids.has("credential_thief") or enemy_ids.has("insider_threat"):
		tips.append("Deploy MFA Gateway & EDR Sentinel against Credential Thieves & Insider Threats.")
	if enemy_ids.has("data_exfiltrator") or enemy_ids.has("dns_impersonator"):
		tips.append("Place Encryption Gateway to stop Data Exfiltrators & DNS Impersonators.")
	if enemy_ids.has("supply_chain_intruder"):
		tips.append("Patch Server strips Supply Chain Intruder CVE armor!")
	if tips.is_empty():
		return "Layer Packet Filter Firewalls along highlighted active gateway intersections."
	return " ".join(tips)
