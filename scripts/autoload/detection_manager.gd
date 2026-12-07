extends Node

## Manages the Red-Team Detection meter (0-100%), stealth decay, OBFUSCATE dampening,
## sensor sightings, honeypot trips, ability noise, and threshold escalations (40/70/100%).

const MAX_DETECTION: float = 100.0
const ALERT_THRESHOLD: int = 40
const INCIDENT_THRESHOLD: int = 70
const LOCKDOWN_THRESHOLD: int = 100

const QUIET_DECAY_DELAY: float = 5.0
const QUIET_DECAY_PER_SEC: float = 1.0
const DETECTOR_RATE_PER_UNIT: float = 1.0
const DETECTOR_RATE_CAP: float = 5.0
const SPOT_WINDOW_SEC: float = 0.25
const HONEYPOT_SPIKE: float = 10.0
const UNIT_DESTROYED_SPIKE: float = 1.0
const DEFAULT_EXFIL_PER_SEC: float = 2.0
const HARDENED_GAIN_MULT: float = 1.25

var is_active: bool = false
var detection: float = 0.0
var hardened_mode: bool = false
var obfuscation_timer: float = 0.0
var active_exfil_count: int = 0

var _quiet_timer: float = 0.0
var _threshold_40_hit: bool = false
var _threshold_70_hit: bool = false
var _threshold_100_hit: bool = false
var _spotted_units: Dictionary = {} # instance_id:int -> float remaining ttl
var _honeypot_touched_units: Dictionary = {} # instance_id:int -> bool (cleared per spawn/reset)
var _recent_reasons: Array[Dictionary] = []


func _ready() -> void:
	Events.unit_spotted.connect(_on_unit_spotted)
	Events.unit_destroyed.connect(_on_unit_destroyed)
	Events.unit_launched.connect(_on_unit_lifecycle)
	Events.unit_reached_target.connect(_on_unit_lifecycle)
	Events.ability_used.connect(_on_ability_used)


func _exit_tree() -> void:
	if Events.unit_spotted.is_connected(_on_unit_spotted):
		Events.unit_spotted.disconnect(_on_unit_spotted)
	if Events.unit_destroyed.is_connected(_on_unit_destroyed):
		Events.unit_destroyed.disconnect(_on_unit_destroyed)
	if Events.unit_launched.is_connected(_on_unit_lifecycle):
		Events.unit_launched.disconnect(_on_unit_lifecycle)
	if Events.unit_reached_target.is_connected(_on_unit_lifecycle):
		Events.unit_reached_target.disconnect(_on_unit_lifecycle)
	if Events.ability_used.is_connected(_on_ability_used):
		Events.ability_used.disconnect(_on_ability_used)


func reset_mission(p_hardened: bool = false, p_active: bool = true) -> void:
	is_active = p_active
	hardened_mode = p_hardened
	detection = 0.0
	obfuscation_timer = 0.0
	active_exfil_count = 0
	_quiet_timer = 0.0
	_threshold_40_hit = false
	_threshold_70_hit = false
	_threshold_100_hit = false
	_spotted_units.clear()
	_honeypot_touched_units.clear()
	_recent_reasons.clear()
	Events.detection_changed.emit(0.0, MAX_DETECTION, 0.0)


func set_active(enabled: bool) -> void:
	is_active = enabled


func get_detection() -> float:
	return detection


func get_alert_state() -> String:
	if _threshold_100_hit or detection >= float(LOCKDOWN_THRESHOLD):
		return "lockdown"
	if _threshold_70_hit or detection >= float(INCIDENT_THRESHOLD):
		return "incident_declared"
	if _threshold_40_hit or detection >= float(ALERT_THRESHOLD):
		return "alerted"
	return "stealth"


func is_obfuscated_global() -> bool:
	return obfuscation_timer > 0.0


func activate_obfuscation(duration: float = 10.0) -> void:
	obfuscation_timer = maxf(obfuscation_timer, duration)


func register_exfil_channel(delta_count: int) -> void:
	active_exfil_count = maxi(0, active_exfil_count + delta_count)


func set_active_exfil_count(count: int) -> void:
	active_exfil_count = maxi(0, count)


func get_recent_reasons() -> Array[Dictionary]:
	return _recent_reasons.duplicate()


func add_detection(raw_delta: float, reason: String = "") -> void:
	if not is_active or _threshold_100_hit or raw_delta == 0.0:
		return

	var eff_delta: float = raw_delta
	if eff_delta > 0.0:
		_quiet_timer = 0.0
		if obfuscation_timer > 0.0:
			eff_delta *= 0.5
		if hardened_mode:
			eff_delta *= HARDENED_GAIN_MULT

	var prev: float = detection
	detection = clampf(detection + eff_delta, 0.0, MAX_DETECTION)
	var actual_delta: float = detection - prev
	if not is_zero_approx(actual_delta):
		if not reason.is_empty():
			_recent_reasons.append({"reason": reason, "delta": actual_delta, "total": detection})
			if _recent_reasons.size() > 24:
				_recent_reasons.pop_front()
		Events.detection_changed.emit(detection, MAX_DETECTION, actual_delta)
		_check_thresholds()


func record_ability_noise(ability_id: String, _extra_note: String = "") -> void:
	if not is_active or _threshold_100_hit:
		return
	if ability_id == "obfuscate":
		var ab_obf: AbilityData = GameState.get_ability_data("obfuscate")
		activate_obfuscation(ab_obf.duration if ab_obf != null and ab_obf.duration > 0.0 else 10.0)
	var ab: AbilityData = GameState.get_ability_data(ability_id)
	var cost: float = ab.detection_cost if ab != null else _fallback_ability_noise(ability_id)
	if cost > 0.0:
		add_detection(cost, "ability:%s" % ability_id)


func _fallback_ability_noise(ability_id: String) -> float:
	match ability_id:
		"scan":
			return 3.0
		"spoof":
			return 2.0
		"pivot":
			return 4.0
		_:
			return 0.0


func _check_thresholds() -> void:
	if not _threshold_40_hit and detection >= float(ALERT_THRESHOLD):
		_threshold_40_hit = true
		Events.detection_threshold_crossed.emit(ALERT_THRESHOLD, "alerted")
	if not _threshold_70_hit and detection >= float(INCIDENT_THRESHOLD):
		_threshold_70_hit = true
		Events.detection_threshold_crossed.emit(INCIDENT_THRESHOLD, "incident_declared")
	if not _threshold_100_hit and detection >= float(LOCKDOWN_THRESHOLD):
		_threshold_100_hit = true
		Events.detection_threshold_crossed.emit(LOCKDOWN_THRESHOLD, "lockdown")


func _on_unit_spotted(unit: Node2D, detector_tower_id: String) -> void:
	if not is_active or _threshold_100_hit:
		return
	if detector_tower_id == "honeypot":
		var u_key: int = unit.get_instance_id() if unit != null and is_instance_valid(unit) else 0
		if u_key != 0:
			if _honeypot_touched_units.has(u_key):
				return
			_honeypot_touched_units[u_key] = true
		add_detection(HONEYPOT_SPIKE, "honeypot_triggered")
		return
	if detector_tower_id in ["ids_ips", "edr_sentinel"] and unit != null and is_instance_valid(unit):
		var w: float = 1.0
		if unit is AttackUnitBase and (unit as AttackUnitBase).unit_data != null:
			w = clampf((unit as AttackUnitBase).unit_data.detection_weight, 0.25, 2.0)
			if detector_tower_id == "edr_sentinel" and (unit as AttackUnitBase).unit_data.id == "insider_threat":
				w = 1.25
		_spotted_units[unit.get_instance_id()] = {"ttl": SPOT_WINDOW_SEC, "weight": w}
		_quiet_timer = 0.0


func _on_unit_lifecycle(unit: Node2D, _arg2: Variant = null, _arg3: Variant = null) -> void:
	if unit != null and is_instance_valid(unit):
		_honeypot_touched_units.erase(unit.get_instance_id())


func _on_unit_destroyed(unit: Node2D, unit_id: String, killer_tower_id: String) -> void:
	if unit != null and is_instance_valid(unit):
		_honeypot_touched_units.erase(unit.get_instance_id())
	if not is_active or _threshold_100_hit:
		return
	add_detection(UNIT_DESTROYED_SPIKE, "destroyed:%s_by_%s" % [unit_id, killer_tower_id])


func _on_ability_used(ability_id: String, _target_node: Node) -> void:
	record_ability_noise(ability_id)


func _process(delta: float) -> void:
	if not is_active or _threshold_100_hit or delta <= 0.0:
		return

	if obfuscation_timer > 0.0:
		obfuscation_timer = maxf(0.0, obfuscation_timer - delta)

	var expired: Array = []
	var weighted_sum: float = 0.0
	for uid_key: Variant in _spotted_units.keys():
		var entry: Dictionary = _spotted_units[uid_key] as Dictionary
		var rem: float = float(entry.get("ttl", 0.0)) - delta
		if rem <= 0.0:
			expired.append(uid_key)
		else:
			entry["ttl"] = rem
			weighted_sum += float(entry.get("weight", 1.0))
	for k: Variant in expired:
		_spotted_units.erase(k)

	var continuous_gain: float = 0.0
	if weighted_sum > 0.0:
		var spot_rate: float = minf(DETECTOR_RATE_CAP, weighted_sum * DETECTOR_RATE_PER_UNIT)
		continuous_gain += spot_rate * delta

	if active_exfil_count > 0:
		var ab_exfil: AbilityData = GameState.get_ability_data("exfil")
		var exfil_rate: float = ab_exfil.detection_per_sec if ab_exfil != null and ab_exfil.detection_per_sec > 0.0 else DEFAULT_EXFIL_PER_SEC
		continuous_gain += exfil_rate * float(active_exfil_count) * delta

	if continuous_gain > 0.0:
		add_detection(continuous_gain)
	else:
		var prev_quiet: float = _quiet_timer
		_quiet_timer += delta
		if _quiet_timer > QUIET_DECAY_DELAY and detection > 0.0:
			var decay_dt: float = minf(delta, _quiet_timer - QUIET_DECAY_DELAY) if prev_quiet < QUIET_DECAY_DELAY else delta
			if decay_dt > 0.0:
				add_detection(-QUIET_DECAY_PER_SEC * decay_dt, "quiet_decay")
