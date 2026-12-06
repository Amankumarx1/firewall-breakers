class_name EnemyBase
extends PathFollow2D

const TILE_SIZE: float = 32.0

signal died(enemy: EnemyBase)
signal reached_server(enemy: EnemyBase)

static var _next_uid: int = 1

var enemy_uid: int = 0
var data: EnemyData = null
var route_id: String = "north"
var current_hp: float = 20.0
var max_hp: float = 20.0
var is_revealed: bool = true
var is_patched: bool = false
var is_quarantined: bool = false
var is_credential_blocked: bool = false
var _is_dead: bool = false

var _slow_amount: float = 0.0
var _slow_timer: float = 0.0
var _patch_timer: float = 0.0
var _lateral_scan_timer: float = 4.5
var _lateral_boost_timer: float = 0.0
var _dns_mask_timer: float = 0.0
var _feedback_cd: float = 0.0
var _temp_reveal_timer: float = 0.0
var _anim_timer: float = 0.0
var _anim_frame: int = 0
var _boss_disable_timer: float = 0.0
var _boss_pulse_alpha: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var hp_bg: ColorRect = $HpBarBg
@onready var hp_fill: ColorRect = $HpBarBg/HpBarFill
@onready var body_area: Area2D = $HitBox


func setup(enemy_data: EnemyData, start_progress: float = 0.0, p_route_id: String = "north") -> void:
	enemy_uid = _next_uid
	_next_uid += 1
	data = enemy_data
	route_id = p_route_id
	var hp_mult: float = 1.30 if GameState.hardened_mode else 1.0
	max_hp = data.max_hp * hp_mult
	current_hp = max_hp
	is_revealed = not data.is_hidden
	_temp_reveal_timer = 0.0
	_is_dead = false
	_slow_amount = 0.0
	_slow_timer = 0.0
	_dns_mask_timer = 0.0
	_feedback_cd = 0.0
	_boss_pulse_alpha = 0.0
	is_patched = false
	is_quarantined = false
	is_credential_blocked = false
	_patch_timer = 0.0
	_lateral_scan_timer = 4.5
	_lateral_boost_timer = 0.0
	progress = start_progress
	_boss_disable_timer = data.disable_cooldown * 0.45 if data.is_boss else 0.0

	if sprite != null:
		sprite.texture = data.sprite_sheet
		sprite.hframes = 4
		sprite.frame = 0
		if data.is_boss:
			hp_bg.position = Vector2(-24.0, -36.0)
			hp_bg.size = Vector2(48.0, 5.0)
			hp_fill.color = UITokens.NEON_PURPLE
		else:
			hp_bg.position = Vector2(-14.0, -20.0)
			hp_bg.size = Vector2(28.0, 4.0)
			hp_fill.color = UITokens.THREAT_RED
	_update_visuals()


func _ready() -> void:
	add_to_group("enemies")
	loop = false
	rotates = false
	if data != null:
		setup(data, progress)


func _process(delta: float) -> void:
	if _is_dead or data == null:
		return

	_anim_timer += delta
	if _anim_timer >= 0.15:
		_anim_timer = 0.0
		_anim_frame = (_anim_frame + 1) % 4
		if sprite != null:
			sprite.frame = _anim_frame

	if _feedback_cd > 0.0:
		_feedback_cd -= delta

	if _temp_reveal_timer > 0.0:
		_temp_reveal_timer -= delta
		if _temp_reveal_timer <= 0.0 and data.is_hidden:
			is_revealed = false
			_update_visuals()
			Events.soc_log_emitted.emit("STEALTH", "%s re-cloaked! Deploy IDS/IPS or EDR for continuous visibility." % data.display_name, "warn")

	if _slow_timer > 0.0:
		_slow_timer -= delta
		if _slow_timer <= 0.0:
			_slow_amount = 0.0
			_update_visuals()

	if _patch_timer > 0.0:
		_patch_timer -= delta
		if _patch_timer <= 0.0:
			is_patched = false
			_update_visuals()

	# Worm lateral propagation scan when unpatched and unquarantined
	if not data.splits_into.is_empty() and not is_patched and not is_quarantined:
		_lateral_scan_timer -= delta
		if _lateral_scan_timer <= 0.0:
			_lateral_scan_timer = 5.0
			_lateral_boost_timer = 1.2
			Events.floating_text_requested.emit("SCAN", global_position + Vector2(-12, -16), UITokens.NEON_PURPLE)
			Events.soc_log_emitted.emit("WORM", "Unpatched worm scanning for lateral hosts!", "warn")

	if _lateral_boost_timer > 0.0:
		_lateral_boost_timer -= delta

	# DNS Impersonator spoof aura accelerates adjacent threats periodically until slowed
	if data.id == "dns_impersonator" and _slow_amount <= 0.0:
		_dns_mask_timer -= delta
		if _dns_mask_timer <= 0.0:
			_dns_mask_timer = 4.2
			for e_node: Node in get_tree().get_nodes_in_group("enemies"):
				if e_node is EnemyBase and e_node != self:
					var peer: EnemyBase = e_node as EnemyBase
					if peer.is_alive() and global_position.distance_squared_to(peer.global_position) <= 6400.0:
						peer._lateral_boost_timer = maxf(peer._lateral_boost_timer, 1.0)
			Events.floating_text_requested.emit("DNS SPOOF", global_position + Vector2(-20, -16), UITokens.NEON_CYAN)

	var spd_mult: float = 1.15 if GameState.hardened_mode else 1.0
	if _lateral_boost_timer > 0.0:
		spd_mult *= 1.25
	var speed_px: float = data.speed_tiles_per_sec * spd_mult * TILE_SIZE * (1.0 - _slow_amount)
	progress += speed_px * delta

	if data.is_boss and data.disable_cooldown > 0.0:
		_boss_disable_timer -= delta
		if _boss_disable_timer <= 0.0:
			_boss_disable_timer = data.disable_cooldown
			_trigger_ransomware_pulse()

	if _boss_pulse_alpha > 0.0:
		_boss_pulse_alpha = maxf(0.0, _boss_pulse_alpha - delta * 2.2)
		queue_redraw()

	if progress_ratio >= 0.999:
		_reach_server()


func _draw() -> void:
	if _boss_pulse_alpha > 0.0 and data != null:
		var radius_px: float = data.disable_radius_tiles * TILE_SIZE
		draw_arc(Vector2.ZERO, radius_px, 0.0, TAU, 36, Color(UITokens.NEON_PURPLE.r, UITokens.NEON_PURPLE.g, UITokens.NEON_PURPLE.b, _boss_pulse_alpha), 2.5)
		draw_circle(Vector2.ZERO, radius_px, Color(UITokens.NEON_PURPLE.r, UITokens.NEON_PURPLE.g, UITokens.NEON_PURPLE.b, _boss_pulse_alpha * 0.15))
	if _is_dead or data == null:
		return
	var pip_x: float = -12.0
	var pip_y: float = -39.0 if data.is_boss else -23.0
	if not is_patched and not data.immune_to_tower_ids.is_empty():
		draw_rect(Rect2(pip_x, pip_y, 5.0, 3.0), UITokens.NEON_PURPLE)
		pip_x += 7.0
	elif not is_patched and data.armor_vs_non_counter > 0.0:
		draw_rect(Rect2(pip_x, pip_y, 5.0, 3.0), UITokens.WARNING_ORANGE)
		pip_x += 7.0
	if is_patched:
		draw_rect(Rect2(pip_x, pip_y, 5.0, 3.0), UITokens.REWARD_GOLD)
		pip_x += 7.0
	if _slow_amount > 0.0:
		draw_rect(Rect2(pip_x, pip_y, 5.0, 3.0), UITokens.NEON_CYAN)
		pip_x += 7.0
	if data.is_hidden and is_revealed:
		draw_arc(Vector2.ZERO, 13.0, 0.0, TAU, 16, Color(0.0, 0.90, 1.0, 0.55), 1.5)


func _trigger_ransomware_pulse() -> void:
	_boss_pulse_alpha = 1.0
	queue_redraw()
	var radius_px: float = data.disable_radius_tiles * TILE_SIZE
	var hit_count: int = 0
	for tower_node: Node in get_tree().get_nodes_in_group("towers"):
		if tower_node is Node2D and tower_node.has_method("disable_tower"):
			var dist: float = global_position.distance_to((tower_node as Node2D).global_position)
			if dist <= radius_px:
				tower_node.call("disable_tower", data.disable_duration, "ENCRYPTED")
				hit_count += 1
	if hit_count > 0:
		Events.soc_log_emitted.emit("RANSOM", "Ransomware encrypted %d defense node(s)!" % hit_count, "alert")
	Events.screen_shake_requested.emit(4.0, 0.18)


func is_alive() -> bool:
	return not _is_dead


func is_targetable_by(reveals_hidden: bool) -> bool:
	return is_revealed or reveals_hidden


func is_immune_to_tower(tower_id: String) -> bool:
	if data == null or is_patched:
		return false
	return data.immune_to_tower_ids.has(tower_id)


func can_split_on_death() -> bool:
	if data == null or data.splits_into.is_empty() or data.split_count <= 0:
		return false
	return not is_patched and not is_quarantined


func reveal() -> void:
	_temp_reveal_timer = 0.0
	if not is_revealed:
		is_revealed = true
		GameState.total_threats_detected += 1
		_update_visuals()
		Events.floating_text_requested.emit("FLAGGED!", global_position + Vector2(-20, -18), UITokens.NEON_CYAN)
		Events.soc_log_emitted.emit("IDS", "Behavioral sensor flagged disguised %s!" % (data.display_name if data != null else "threat"), "good")


func reveal_temporary(duration: float) -> bool:
	if is_revealed:
		if _temp_reveal_timer > 0.0:
			_temp_reveal_timer = maxf(_temp_reveal_timer, duration)
		return false
	is_revealed = true
	_temp_reveal_timer = duration
	GameState.total_threats_detected += 1
	_update_visuals()
	Events.floating_text_requested.emit("SWEEP %.0fs" % duration, global_position + Vector2(-22, -18), UITokens.WARNING_ORANGE)
	return true


func mark_quarantined() -> void:
	if not is_quarantined:
		is_quarantined = true
		if data != null and not data.splits_into.is_empty():
			Events.floating_text_requested.emit("CONTAINED", global_position + Vector2(-22, -18), UITokens.SUCCESS_GREEN)
			Events.soc_log_emitted.emit("AV", "Antivirus quarantined worm — lateral split blocked!", "good")


func strip_armor(duration: float) -> void:
	var newly_patched: bool = not is_patched
	is_patched = true
	_patch_timer = maxf(_patch_timer, duration)
	_update_visuals()
	if newly_patched and data != null:
		if not data.immune_to_tower_ids.is_empty():
			Events.floating_text_requested.emit("CVE PATCHED", global_position + Vector2(-26, -18), UITokens.REWARD_GOLD)
			Events.soc_log_emitted.emit("PATCH", "Hotfix deployed — Zero-Day exploit signature patched!", "good")
		elif data.armor_vs_non_counter > 0.0:
			Events.floating_text_requested.emit("PATCHED", global_position + Vector2(-18, -18), UITokens.REWARD_GOLD)
		elif not data.splits_into.is_empty():
			Events.floating_text_requested.emit("CONTAINED", global_position + Vector2(-22, -18), UITokens.REWARD_GOLD)
			Events.soc_log_emitted.emit("PATCH", "Patched host — Worm self-replication blocked!", "good")


func apply_slow(amount: float, duration: float) -> void:
	var capped: float = clampf(amount, 0.0, 0.65)
	if capped >= _slow_amount:
		_slow_amount = capped
		_slow_timer = maxf(_slow_timer, duration)
	else:
		_slow_timer = maxf(_slow_timer, duration * 0.5)
	_update_visuals()


func take_damage(amount: float, source_tower_id: String, pierces_armor: bool = false) -> void:
	if _is_dead or data == null:
		return
	if is_immune_to_tower(source_tower_id):
		GameState.wave_zero_day_evasions += 1
		Events.impact_spark_requested.emit(global_position, UITokens.NEON_PURPLE)
		if _feedback_cd <= 0.0:
			_feedback_cd = 1.2
			Events.floating_text_requested.emit("NO SIG", global_position + Vector2(-18, -18), UITokens.NEON_PURPLE)
			Events.soc_log_emitted.emit("NO SIG", "Zero-Day bypassed signature rule — use Patch Server or AV!", "warn")
		return

	if source_tower_id == "antivirus":
		mark_quarantined()
	elif (source_tower_id == "email_filter" or source_tower_id == "mfa_gateway") and data.id in ["phishing_bait", "credential_thief"]:
		if not is_credential_blocked:
			is_credential_blocked = true
			if _feedback_cd <= 0.0:
				_feedback_cd = 1.6
				Events.soc_log_emitted.emit("AUTH", "Gateway neutralized credential theft attempt!", "good")

	var effective: float = amount
	if not is_patched and data.armor_vs_non_counter > 0.0 and not pierces_armor and not data.counter_tower_ids.has(source_tower_id):
		effective *= (1.0 - data.armor_vs_non_counter)
		if source_tower_id == "packet_filter":
			GameState.wave_l4_bypasses += 1
			Events.impact_spark_requested.emit(global_position, UITokens.WARNING_ORANGE)
		if _feedback_cd <= 0.0 and source_tower_id == "packet_filter":
			_feedback_cd = 1.5
			Events.floating_text_requested.emit("L4 BYPASS", global_position + Vector2(-22, -18), UITokens.WARNING_ORANGE)
			Events.soc_log_emitted.emit("L7", "L3/L4 rule bypassed by L7 payload — layer specialized controls!", "warn")
	elif is_immune_to_tower(source_tower_id):
		pass
	elif source_tower_id == "waf" and data.id == "sql_injection":
		Events.impact_spark_requested.emit(global_position, UITokens.NEON_CYAN)
		if _feedback_cd <= 0.0:
			_feedback_cd = 1.6
			Events.soc_log_emitted.emit("WAF", "WAF inspected HTTP body & blocked SQL Injection!", "good")

	current_hp -= effective
	AudioManager.play_sfx("enemy_hit")
	_play_hit_flash()
	_update_hp_bar()

	if current_hp <= 0.0:
		_die()


func _play_hit_flash() -> void:
	if sprite == null or not GameState.animations_enabled():
		return
	sprite.modulate = Color(2.2, 2.2, 2.2, sprite.modulate.a)
	var tw: Tween = create_tween()
	tw.tween_property(sprite, "modulate", _get_base_modulate(), 0.10)


func _get_base_modulate() -> Color:
	if not is_revealed:
		# Trojan masquerades as green trusted traffic until flagged
		return Color(0.35, 0.95, 0.65, 0.48)
	if is_patched:
		return Color(1.0, 0.88, 0.45, 1.0)
	if _slow_amount > 0.0:
		return Color(0.45, 0.92, 1.0, 1.0)
	return Color.WHITE


func _update_visuals() -> void:
	if sprite != null:
		sprite.modulate = _get_base_modulate()
	_update_hp_bar()
	queue_redraw()


func _update_hp_bar() -> void:
	if hp_bg == null or hp_fill == null:
		return
	var ratio: float = clampf(current_hp / maxf(1.0, max_hp), 0.0, 1.0)
	hp_bg.visible = ratio < 0.999 or (data != null and data.is_boss)
	hp_fill.size.x = hp_bg.size.x * ratio


func _die() -> void:
	if _is_dead:
		return
	_is_dead = true
	var pos: Vector2 = global_position
	var reward: int = data.reward if data != null else 0
	GameState.total_kills += 1
	GameState.wave_enemies_killed += 1
	GameState.add_budget(reward, true)
	Events.enemy_killed.emit(self, reward, pos)
	if reward > 0:
		Events.floating_text_requested.emit("+$%d" % reward, pos + Vector2(0, -14), UITokens.REWARD_GOLD)
	died.emit(self)
	queue_free()


func _reach_server() -> void:
	if _is_dead:
		return
	_is_dead = true
	var dmg: int = data.integrity_damage if data != null else 1
	GameState.total_threats_missed += 1
	GameState.wave_enemies_leaked += 1
	GameState.wave_integrity_damage += dmg
	if data != null:
		GameState.integrity_loss_by_enemy[data.id] = int(GameState.integrity_loss_by_enemy.get(data.id, 0)) + dmg
	if data != null and data.id in ["phishing_bait", "credential_thief"] and not is_credential_blocked and GameState.budget >= 10:
		GameState.budget -= 10
		GameState.wave_creds_stolen += 10
		Events.budget_changed.emit(GameState.budget, -10)
		Events.floating_text_requested.emit("-%d%% -$10" % dmg, global_position + Vector2(-18, -14), UITokens.THREAT_RED)
		Events.soc_log_emitted.emit("BREACH", "%s stole credentials (-$10) & damaged integrity!" % data.display_name, "alert")
	else:
		Events.floating_text_requested.emit("-%d%%" % dmg, global_position + Vector2(0, -14), UITokens.THREAT_RED)
		if data != null and data.id in ["sql_injection", "data_exfiltrator"]:
			Events.soc_log_emitted.emit("EXFIL", "%s exfiltrated sensitive records!" % data.display_name, "alert")
	Events.enemy_reached_server.emit(self, dmg)
	GameState.apply_integrity_damage(dmg, data.id if data != null else "")
	reached_server.emit(self)
	queue_free()
