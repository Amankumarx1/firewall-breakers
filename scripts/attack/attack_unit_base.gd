class_name AttackUnitBase
extends EnemyBase

## Pooled attacker unit extending EnemyBase so TowerBase & Projectile targeting work directly.
## Adds SPOOF, OBFUSCATE, EXFIL channel, temporary unit disable, and object pool recycling.

signal exfil_completed(unit: AttackUnitBase)
signal pool_recycled(unit: AttackUnitBase)

var unit_data: AttackUnitData = null
var target_zone: String = ""
var is_pooled_idle: bool = false
var pool_managed: bool = false

var _spoof_timer: float = 0.0
var _obfuscate_timer: float = 0.0
var _unit_disabled_timer: float = 0.0
var _exfil_timer: float = 0.0
var _exfil_used: bool = false
var _exfil_channel_registered: bool = false
var _sig_evasion_timer: float = 0.0
var _delayed_activation_timer: float = 0.0
var _creds_harvested: bool = false
var _in_db_ready: bool = false
var is_selected_unit: bool = false
var _last_attacker_id: String = ""


func _ready() -> void:
	super._ready()
	add_to_group("attack_units")


func activate_from_pool(p_data: AttackUnitData, start_progress: float, p_route_id: String, p_target_zone: String = "") -> void:
	is_pooled_idle = false
	unit_data = p_data
	target_zone = p_target_zone if not p_target_zone.is_empty() else (p_data.target_zone if p_data != null else "")
	_spoof_timer = 0.0
	_obfuscate_timer = 0.0
	_unit_disabled_timer = 0.0
	_exfil_timer = 0.0
	_exfil_used = false
	_exfil_channel_registered = false
	_sig_evasion_timer = p_data.signature_evasion_sec if p_data != null else 0.0
	_delayed_activation_timer = p_data.delayed_activation_sec if p_data != null else 0.0
	_creds_harvested = false
	_in_db_ready = false
	is_selected_unit = false
	_last_attacker_id = ""
	visible = true
	set_process(true)
	if body_area != null:
		body_area.set_deferred("monitorable", true)
	setup(p_data, start_progress, p_route_id)
	Events.unit_launched.emit(self, p_data.id if p_data != null else "", p_route_id)


func reset_for_pool() -> void:
	_is_dead = true
	is_pooled_idle = true
	_spoof_timer = 0.0
	_obfuscate_timer = 0.0
	_unit_disabled_timer = 0.0
	_exfil_timer = 0.0
	_clear_exfil_channel()
	_sig_evasion_timer = 0.0
	_delayed_activation_timer = 0.0
	_creds_harvested = false
	_in_db_ready = false
	is_selected_unit = false
	_slow_amount = 0.0
	_slow_timer = 0.0
	for sig: Signal in [died, reached_server, exfil_completed]:
		for conn: Dictionary in sig.get_connections():
			sig.disconnect(conn["callable"] as Callable)
	visible = false
	set_process(false)
	if body_area != null:
		body_area.set_deferred("monitorable", false)
	if get_parent() != null:
		get_parent().remove_child(self)


func is_spoofed() -> bool:
	return _spoof_timer > 0.0


func is_obfuscated() -> bool:
	return _obfuscate_timer > 0.0


func apply_spoof(duration: float) -> void:
	_spoof_timer = maxf(_spoof_timer, duration)
	queue_redraw()


func apply_obfuscate(duration: float) -> void:
	_obfuscate_timer = maxf(_obfuscate_timer, duration)
	if data != null and data.is_hidden:
		is_revealed = false
	_update_visuals()


func apply_unit_disable(duration: float) -> void:
	_unit_disabled_timer = maxf(_unit_disabled_timer, duration)
	queue_redraw()


func start_exfil(current_zone_id: String, duration: float = 8.0) -> bool:
	if _exfil_used or is_pooled_idle or _is_dead or data == null:
		return false
	if data.id != "data_exfiltrator" or current_zone_id != "database":
		return false
	_exfil_used = true
	_exfil_timer = duration
	if not _exfil_channel_registered:
		_exfil_channel_registered = true
		DetectionManager.register_exfil_channel(1)
	queue_redraw()
	return true


func _clear_exfil_channel() -> void:
	if _exfil_channel_registered:
		_exfil_channel_registered = false
		DetectionManager.register_exfil_channel(-1)


func is_immune_to_tower(tower_id: String) -> bool:
	if _sig_evasion_timer > 0.0 and tower_id in ["antivirus", "ids_ips", "packet_filter", "email_filter"]:
		return true
	if _delayed_activation_timer > 0.0 and not (tower_id in ["honeypot", "patch_server"]):
		return true
	if is_spoofed() and tower_id in ["packet_filter", "email_filter"]:
		return true
	if is_obfuscated() and tower_id == "ids_ips":
		return true
	return super.is_immune_to_tower(tower_id)


func is_targetable_by(reveals_hidden: bool) -> bool:
	if is_pooled_idle or _is_dead:
		return false
	if is_obfuscated() and reveals_hidden:
		return false
	return super.is_targetable_by(reveals_hidden)


func take_damage(amount: float, source_tower_id: String, pierces_armor: bool = false) -> void:
	if is_pooled_idle or _is_dead or data == null:
		return
	_last_attacker_id = source_tower_id
	super.take_damage(amount, source_tower_id, pierces_armor)


func notify_spotted_by(detector_tower_id: String) -> void:
	if is_pooled_idle or _is_dead or is_obfuscated():
		return
	if not is_revealed:
		reveal()
	Events.unit_spotted.emit(self, detector_tower_id)


func _process(delta: float) -> void:
	if is_pooled_idle or _is_dead or data == null:
		return

	if _spoof_timer > 0.0:
		_spoof_timer = maxf(0.0, _spoof_timer - delta)
		if _spoof_timer <= 0.0:
			queue_redraw()
	if _sig_evasion_timer > 0.0:
		_sig_evasion_timer = maxf(0.0, _sig_evasion_timer - delta)
	if _delayed_activation_timer > 0.0:
		_delayed_activation_timer = maxf(0.0, _delayed_activation_timer - delta)

	if AttackManager.is_active and not AttackManager.mission_finished:
		var rm: RouteManager = get_tree().get_first_node_in_group("route_manager_group") as RouteManager if get_tree() != null else null
		if rm != null:
			var seg: Dictionary = rm.get_segment_at_pos(rm.to_local(global_position))
			var sid: String = str(seg.get("id", "")).to_lower()
			var sname: String = str(seg.get("name", ""))
			if data.id == "phishing_bait" and not _creds_harvested and not is_credential_blocked and sid in ["employee", "identity", "subway"]:
				_creds_harvested = true
				AttackManager.add_budget(20, "Phishing Cred Harvest")
				Events.floating_text_requested.emit("CREDS +$20", global_position + Vector2(-24, -18), UITokens.REWARD_GOLD)
			elif data.id == "data_exfiltrator" and not _exfil_used:
				var now_db: bool = AttackManager.is_database_zone(sid, sname)
				if now_db != _in_db_ready:
					_in_db_ready = now_db
					if _in_db_ready:
						Events.floating_text_requested.emit("EXFIL READY!", global_position + Vector2(-26, -20), UITokens.SUCCESS_GREEN)
					queue_redraw()
	if _obfuscate_timer > 0.0:
		_obfuscate_timer = maxf(0.0, _obfuscate_timer - delta)
		if _obfuscate_timer <= 0.0:
			_update_visuals()
	if _exfil_timer > 0.0:
		_exfil_timer = maxf(0.0, _exfil_timer - delta)
		if _exfil_timer <= 0.0:
			_clear_exfil_channel()
			exfil_completed.emit(self)
			Events.unit_reached_target.emit(self, data.id, "database")
			_recycle_or_free()
		return
	if _unit_disabled_timer > 0.0:
		_unit_disabled_timer = maxf(0.0, _unit_disabled_timer - delta)
		return

	super._process(delta)


func _draw() -> void:
	if is_pooled_idle:
		return
	super._draw()
	if _spoof_timer > 0.0:
		draw_arc(Vector2.ZERO, 15.0, 0.0, TAU, 16, Color("#FF426D"), 1.5)
	if _obfuscate_timer > 0.0:
		draw_arc(Vector2.ZERO, 17.0, 0.0, TAU, 16, Color("#B56AFF"), 1.5)
	if _exfil_timer > 0.0:
		draw_arc(Vector2.ZERO, 19.0, 0.0, TAU, 20, Color("#4ADE80"), 2.0)
	elif _in_db_ready:
		draw_arc(Vector2.ZERO, 18.0, 0.0, TAU, 16, Color(0.29, 0.87, 0.50, 0.7), 1.5)
	if is_selected_unit:
		draw_arc(Vector2.ZERO, 21.0, 0.0, TAU, 24, UITokens.NEON_CYAN, 2.0)


func _die() -> void:
	if _is_dead or is_pooled_idle:
		return
	_is_dead = true
	var uid_s: String = data.id if data != null else ""
	Events.unit_destroyed.emit(self, uid_s, _last_attacker_id)
	died.emit(self)
	_recycle_or_free()


func _reach_server() -> void:
	if _is_dead or is_pooled_idle:
		return
	_is_dead = true
	var uid_s: String = data.id if data != null else ""
	var dest: String = target_zone if not target_zone.is_empty() else "core"
	Events.unit_reached_target.emit(self, uid_s, dest)
	reached_server.emit(self)
	_recycle_or_free()


func _recycle_or_free() -> void:
	if pool_managed:
		reset_for_pool()
		pool_recycled.emit(self)
	else:
		queue_free()
