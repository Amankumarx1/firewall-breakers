class_name TowerBase
extends Node2D

const TILE_SIZE: float = 32.0

const TEX_WAF_BEAM: Texture2D = preload("res://assets/sprites/projectiles/waf_beam.png")
const TEX_IDS_PING: Texture2D = preload("res://assets/sprites/projectiles/ids_ping.png")
const TEX_MAIL_BOLT: Texture2D = preload("res://assets/sprites/projectiles/mail_bolt.png")
const TEX_AV_BOLT: Texture2D = preload("res://assets/sprites/projectiles/av_bolt.png")
const TEX_PACKET_BOLT: Texture2D = preload("res://assets/sprites/projectiles/packet_bolt.png")

var data: TowerData
var grid_pos: Vector2i = Vector2i.ZERO
var level: int = 1
var total_invested: int = 0
var targeting_mode: int = 0
var is_selected: bool = false
var is_hovered: bool = false
var is_disabled: bool = false
var is_saturated: bool = false
var owner_slot: int = 1
var is_multiplayer_owned: bool = false
var is_revealed_to_attacker: bool = true
var _temp_attacker_reveal_timer: float = 0.0
var disabled_timer: float = 0.0
var restore_progress: float = 0.0
var is_being_restored: bool = false

var _fire_cooldown: float = 0.0
var _saturation_timer: float = 0.45
var _reveal_timer: float = 0.0
var _sel_redraw_timer: float = 0.0
var _scrubbed_timer: float = 0.0
var _anim_timer: float = 0.0
var _anim_frame: int = 0
var _pulse_alpha: float = 0.0
var _pulse_color: Color = UITokens.BRIGHT_TEAL
var _backup_recovery_charges: int = 2
var _backup_recovery_cd: float = 0.0
var _honeypot_charges: int = 3
var _bloat_check_timer: float = 0.35
var _rule_bloat_mult: float = 1.0
var _edr_buff_mult: float = 1.0
var _edr_check_timer: float = 0.25

@onready var sprite: Sprite2D = $Sprite2D
@onready var range_area: Area2D = $RangeArea
@onready var range_shape: CollisionShape2D = $RangeArea/CollisionShape2D
@onready var status_label: Label = $StatusLabel
@onready var restore_bg: ColorRect = $RestoreBarBg
@onready var restore_fill: ColorRect = $RestoreBarBg/RestoreBarFill


func setup(p_data: TowerData, p_grid_pos: Vector2i) -> void:
	data = p_data
	grid_pos = p_grid_pos
	level = 1
	total_invested = data.cost
	targeting_mode = int(data.targeting_mode)
	_backup_recovery_charges = 3 if ResearchCatalog.has_research("ir_backup_rec") else 2
	_honeypot_charges = 3
	_apply_level_stats()
	_refresh_edr_buff()
	_play_place_pop()


func _ready() -> void:
	add_to_group("towers")
	if data != null:
		_apply_level_stats()
	queue_redraw()


func _apply_level_stats() -> void:
	if data == null:
		return
	if sprite != null:
		sprite.texture = data.get_sheet_for_level(level)
		sprite.hframes = 4
		_apply_cosmetic_skin()
	if range_shape != null and range_shape.shape is CircleShape2D:
		var circle: CircleShape2D = range_shape.shape as CircleShape2D
		circle.radius = get_effective_range_tiles() * TILE_SIZE
	queue_redraw()


func _play_place_pop() -> void:
	if not GameState.animations_enabled():
		return
	scale = Vector2(0.55, 0.55)
	var tw: Tween = create_tween()
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2.ONE, 0.18)


func _process(delta: float) -> void:
	if data == null:
		return

	_anim_timer += delta
	if _anim_timer >= 0.25:
		_anim_timer = 0.0
		_anim_frame = (_anim_frame + 1) % 4
		if sprite != null and not is_disabled:
			sprite.frame = _anim_frame

	if _pulse_alpha > 0.0:
		_pulse_alpha = maxf(0.0, _pulse_alpha - delta * 2.5)
		queue_redraw()
	elif is_selected:
		_sel_redraw_timer -= delta
		if _sel_redraw_timer <= 0.0:
			_sel_redraw_timer = 0.10
			queue_redraw()

	if _scrubbed_timer > 0.0:
		_scrubbed_timer -= delta
	if _drop_log_cd > 0.0:
		_drop_log_cd -= delta
	if _backup_recovery_cd > 0.0:
		_backup_recovery_cd -= delta
	if _temp_attacker_reveal_timer > 0.0:
		_temp_attacker_reveal_timer -= delta
		if _temp_attacker_reveal_timer <= 0.0:
			set_revealed_to_attacker(false)

	if is_disabled:
		disabled_timer -= delta
		if disabled_timer <= 0.0:
			_restore_now()
		return

	# Check DDoS connection saturation for stateless/L7 filters without Rate Limiter scrubbing
	if data.id in ["packet_filter", "email_filter", "waf"]:
		_saturation_timer -= delta
		if _saturation_timer <= 0.0:
			_saturation_timer = 0.45
			_update_ddos_saturation()
	if data.id in ["packet_filter", "email_filter"]:
		_bloat_check_timer -= delta
		if _bloat_check_timer <= 0.0:
			_bloat_check_timer = 0.55
			_update_rule_bloat()
	if data.id != "edr_sentinel":
		_edr_check_timer -= delta
		if _edr_check_timer <= 0.0:
			_edr_check_timer = 0.50
			_refresh_edr_buff()

	if data.reveals_hidden:
		_reveal_timer -= delta
		if _reveal_timer <= 0.0:
			_reveal_timer = 0.12
			_reveal_enemies_in_range()

	_fire_cooldown -= delta
	if _fire_cooldown <= 0.0:
		var eff_rate: float = maxf(0.1, get_effective_fire_rate())
		if data.restores_disabled:
			_check_and_restore_towers(delta)
			_fire_cooldown = 1.0 / eff_rate
		elif data.strips_armor:
			if _pulse_patch_aura():
				_fire_cooldown = 1.0 / eff_rate
			else:
				_fire_cooldown = 0.2
		elif data.aoe_radius > 0.0:
			if _pulse_rate_limiter():
				_fire_cooldown = 1.0 / eff_rate
			else:
				_fire_cooldown = 0.15
		else:
			var target: EnemyBase = _pick_target()
			if target != null:
				_fire_projectile(target)
				_fire_cooldown = 1.0 / eff_rate
			else:
				_fire_cooldown = 0.08


func _update_ddos_saturation() -> void:
	if _scrubbed_timer > 0.0:
		_set_saturated(false)
		return
	var r_sq: float = get_effective_range_tiles() * TILE_SIZE
	r_sq *= r_sq
	var swarm_count: int = 0
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyBase:
			var enemy: EnemyBase = node as EnemyBase
			if enemy.is_alive() and enemy.data != null and enemy.data.id == "ddos_swarm":
				if global_position.distance_squared_to(enemy.global_position) <= r_sq:
					swarm_count += 1
					if swarm_count >= 3:
						break
	_set_saturated(swarm_count >= 3)


func _update_rule_bloat() -> void:
	if data == null or not (data.id in ["packet_filter", "email_filter"]) or get_tree() == null:
		_rule_bloat_mult = 1.0
		return
	var same_count: int = 0
	for node: Node in get_tree().get_nodes_in_group("towers"):
		if node is TowerBase and is_instance_valid(node) and not node.is_queued_for_deletion():
			var tb: TowerBase = node as TowerBase
			if tb.data != null and tb.data.id == data.id and not tb.is_disabled:
				same_count += 1
	if same_count >= 4:
		_rule_bloat_mult = maxf(0.50, 1.0 - 0.15 * float(same_count - 3))
		if status_label != null and not is_disabled and not is_saturated:
			status_label.text = "RULE BLOAT"
			status_label.add_theme_color_override("font_color", UITokens.WARNING_ORANGE)
			status_label.visible = true
		Events.filter_rule_bloat_detected.emit(data.id, same_count)
	else:
		_rule_bloat_mult = 1.0
		if status_label != null and not is_disabled and not is_saturated and status_label.text == "RULE BLOAT":
			status_label.visible = false


func _set_saturated(sat: bool) -> void:
	if is_saturated == sat:
		return
	is_saturated = sat
	if status_label != null and not is_disabled:
		if sat:
			GameState.wave_ddos_congestions += 1
			status_label.text = "CONGESTED"
			status_label.add_theme_color_override("font_color", UITokens.WARNING_ORANGE)
			status_label.visible = true
			Events.soc_log_emitted.emit("DDOS", "DDoS saturating firewall connections — deploy Rate Limiter!", "warn")
			Events.ddos_saturation_triggered.emit(self)
		else:
			status_label.visible = false


func notify_rate_limiter_scrub() -> void:
	_scrubbed_timer = 1.5
	_set_saturated(false)


func _draw() -> void:
	if data == null or not is_revealed_to_attacker:
		return
	var r_px: float = get_effective_range_tiles() * TILE_SIZE
	var r_sq: float = r_px * r_px
	if _temp_attacker_reveal_timer > 0.0 and not is_selected and not is_hovered:
		draw_circle(Vector2.ZERO, r_px, Color(0.0, 0.85, 1.0, 0.06))
		draw_arc(Vector2.ZERO, r_px, 0.0, TAU, 36, Color(0.0, 0.85, 1.0, 0.35), 1.2)
	if is_selected or is_hovered:
		draw_circle(Vector2.ZERO, r_px, UITokens.RANGE_RING_FILL)
		draw_arc(Vector2.ZERO, r_px, 0.0, TAU, 48, UITokens.RANGE_RING_STROKE, 1.5)
	if is_selected:
		for node: Node in get_tree().get_nodes_in_group("enemies"):
			if node is EnemyBase:
				var e: EnemyBase = node as EnemyBase
				if e.is_alive() and e.is_targetable_by(data.reveals_hidden):
					if global_position.distance_squared_to(e.global_position) <= r_sq:
						var rel: Vector2 = to_local(e.global_position)
						draw_arc(rel, 14.0, 0.0, TAU, 16, UITokens.NEON_CYAN, 1.5)
	if _pulse_alpha > 0.0:
		draw_arc(Vector2.ZERO, r_px * (1.0 - _pulse_alpha * 0.25), 0.0, TAU, 40, Color(_pulse_color.r, _pulse_color.g, _pulse_color.b, _pulse_alpha), 2.0)
		draw_circle(Vector2.ZERO, r_px, Color(_pulse_color.r, _pulse_color.g, _pulse_color.b, _pulse_alpha * 0.12))
	if is_multiplayer_owned:
		var owner_col: Color = UITokens.NEON_CYAN if owner_slot == 1 else UITokens.WARNING_ORANGE
		draw_rect(Rect2(-15, -15, 7, 5), owner_col)
		draw_rect(Rect2(-15, -15, 7, 5), Color(0.02, 0.05, 0.10, 0.9), false, 1.0)


func get_effective_range_tiles() -> float:
	if data == null:
		return 3.0
	var r: float = data.get_range_at_level(level)
	if data.id in ["packet_filter", "network_segmentation"] and ResearchCatalog.has_research("net_filter_1"):
		r *= 1.12
	elif data.id in ["edr_sentinel", "ids_ips"] and ResearchCatalog.has_research("end_edr_range"):
		r *= 1.15
	return r


func get_effective_damage() -> float:
	if data == null:
		return 0.0
	var d: float = data.get_damage_at_level(level)
	if data.id in ["waf", "email_filter"] and ResearchCatalog.has_research("app_waf_1"):
		d *= 1.15
	elif data.id in ["antivirus", "patch_server"] and ResearchCatalog.has_research("end_patch_eff"):
		d *= 1.15
	elif data.id in ["mfa_gateway"] and ResearchCatalog.has_research("id_mfa_1"):
		d *= 1.20
	if data.id != "edr_sentinel":
		d *= _edr_buff_mult
	d *= _rule_bloat_mult
	return d


func _refresh_edr_buff() -> void:
	_edr_buff_mult = _get_nearby_edr_buff_mult()


func _get_nearby_edr_buff_mult() -> float:
	if get_tree() == null:
		return 1.0
	var best: float = 1.0
	for node: Node in get_tree().get_nodes_in_group("towers"):
		if node is TowerBase and node != self and is_instance_valid(node):
			var other: TowerBase = node as TowerBase
			if other.data != null and other.data.id == "edr_sentinel" and not other.is_disabled:
				var r_sq: float = other.get_effective_range_tiles() * TILE_SIZE
				r_sq *= r_sq
				if global_position.distance_squared_to(other.global_position) <= r_sq:
					best = maxf(best, 1.35 if other.level >= 3 else 1.20)
	return best


func _apply_cosmetic_skin() -> void:
	if sprite == null or is_disabled:
		return
	var skin_id: String = str(ProgressManager.equipped_cosmetics.get("tower_skin", "standard_navy"))
	var item: Dictionary = CosmeticsCatalog.get_item(skin_id)
	if item.is_empty():
		sprite.modulate = Color.WHITE
	else:
		sprite.modulate = item.get("color", Color.WHITE) as Color


func get_effective_fire_rate() -> float:
	var r: float = data.get_fire_rate_at_level(level) if data != null else 1.0
	if is_saturated:
		r *= 0.25 if (data != null and data.id in ["packet_filter", "email_filter"]) else 0.45
	r *= _rule_bloat_mult
	return r


func get_targeting_label() -> String:
	match targeting_mode:
		TowerData.TargetingMode.LAST:
			return "LAST"
		TowerData.TargetingMode.STRONGEST:
			return "STRONGEST"
		TowerData.TargetingMode.WEAKEST:
			return "WEAKEST"
		_:
			return "FIRST"


func cycle_targeting_mode() -> void:
	targeting_mode = (targeting_mode + 1) % 4


func get_patch_upgrade_cost() -> int:
	return data.get_patch_upgrade_cost(level) if data != null else 0


func upgrade_with_patch_points() -> bool:
	if not can_upgrade():
		return false
	var pp_cost: int = get_patch_upgrade_cost()
	if not GameState.spend_patch_points(pp_cost):
		return false
	level += 1
	_apply_level_stats()
	_refresh_edr_buff()
	_play_place_pop()
	Events.tower_upgraded.emit(self, level, 0)
	Events.floating_text_requested.emit("PATCH LV %d!" % level, global_position + Vector2(0, -18), UITokens.REWARD_GOLD)
	return true


func get_sell_refund() -> int:
	return int(round(total_invested * 0.70))


func can_upgrade() -> bool:
	if GameState.challenge_upgrades_disabled:
		return false
	return data != null and level < 3


func get_upgrade_cost() -> int:
	if data == null:
		return 0
	var base: int = data.get_upgrade_cost(level)
	if ResearchCatalog.has_research("app_upgrade_discount"):
		return maxi(10, int(round(float(base) * 0.85)))
	return base


func upgrade() -> bool:
	if not can_upgrade():
		return false
	var cost: int = get_upgrade_cost()
	if not GameState.spend_budget(cost):
		return false
	level += 1
	total_invested += cost
	_apply_level_stats()
	_refresh_edr_buff()
	_play_place_pop()
	Events.tower_upgraded.emit(self, level, cost)
	Events.floating_text_requested.emit("LV %d!" % level, global_position + Vector2(0, -18), UITokens.SUCCESS_GREEN)
	return true


func apply_remote_level(target_level: int) -> void:
	if target_level <= level or target_level > 3:
		return
	level = target_level
	_apply_level_stats()
	_refresh_edr_buff()
	_play_place_pop()
	Events.tower_upgraded.emit(self, level, 0)
	Events.floating_text_requested.emit("LV %d!" % level, global_position + Vector2(0, -18), UITokens.SUCCESS_GREEN)


func is_protected_by_immutable_backup() -> bool:
	if data != null and data.restores_disabled:
		return true
	for node: Node in get_tree().get_nodes_in_group("towers"):
		if node is TowerBase and node != self:
			var other: TowerBase = node as TowerBase
			if other.data != null and other.data.restores_disabled and other.level >= 3 and not other.is_disabled:
				var shield_r_px: float = other.get_effective_range_tiles() * TILE_SIZE
				if global_position.distance_to(other.global_position) <= shield_r_px:
					return true
	return false


func disable_tower(duration: float, reason_tag: String = "LOCKED") -> void:
	if is_protected_by_immutable_backup():
		Events.floating_text_requested.emit("IMMUTABLE", global_position + Vector2(-22, -18), UITokens.SUCCESS_GREEN)
		return
	is_disabled = true
	is_saturated = false
	disabled_timer = maxf(disabled_timer, duration)
	is_being_restored = false
	restore_progress = 0.0
	if sprite != null:
		sprite.modulate = Color(0.55, 0.35, 0.75, 0.75)
	if status_label != null:
		status_label.text = reason_tag
		status_label.add_theme_color_override("font_color", UITokens.NEON_PURPLE if reason_tag == "ENCRYPTED" else UITokens.THREAT_RED)
		status_label.visible = true
	Events.tower_disabled.emit(self, duration)


func notify_backup_restore_tick(tick_dt: float, restore_delay: float) -> void:
	if not is_disabled:
		return
	is_being_restored = true
	restore_progress += tick_dt / maxf(0.1, restore_delay)
	if restore_bg != null and restore_fill != null:
		restore_bg.visible = true
		restore_fill.size.x = restore_bg.size.x * clampf(restore_progress, 0.0, 1.0)
	if restore_progress >= 1.0:
		_restore_now()
		Events.impact_spark_requested.emit(global_position, UITokens.SUCCESS_GREEN)
		Events.floating_text_requested.emit("RESTORED", global_position + Vector2(0, -18), UITokens.SUCCESS_GREEN)
		Events.soc_log_emitted.emit("BACKUP", "Restored encrypted defense from offline snapshot!", "good")


func _restore_now() -> void:
	is_disabled = false
	is_saturated = false
	disabled_timer = 0.0
	is_being_restored = false
	restore_progress = 0.0
	if sprite != null:
		_apply_cosmetic_skin()
	if status_label != null:
		status_label.visible = false
	if restore_bg != null:
		restore_bg.visible = false
	Events.tower_restored.emit(self)


func clear_wave_debuffs() -> void:
	_scrubbed_timer = 0.0
	_honeypot_charges = 3
	if is_disabled:
		_restore_now()
	else:
		_set_saturated(false)


func set_revealed_to_attacker(revealed: bool, temp_duration: float = 0.0) -> void:
	is_revealed_to_attacker = revealed
	_temp_attacker_reveal_timer = temp_duration if (revealed and temp_duration > 0.0) else 0.0
	if sprite != null:
		sprite.visible = revealed
	if status_label != null and not revealed:
		status_label.visible = false
	queue_redraw()
	if revealed and data != null:
		Events.control_revealed.emit(self, data.id)


func _reveal_enemies_in_range() -> void:
	var r_px: float = get_effective_range_tiles() * TILE_SIZE
	var r_sq: float = r_px * r_px
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyBase:
			var enemy: EnemyBase = node as EnemyBase
			if enemy.is_alive():
				if global_position.distance_squared_to(enemy.global_position) <= r_sq:
					if enemy.has_method("is_obfuscated") and bool(enemy.call("is_obfuscated")):
						continue
					if enemy.has_method("notify_spotted_by"):
						enemy.call("notify_spotted_by", data.id)
					elif not enemy.is_revealed:
						enemy.reveal()
					# Lv3 IDS/IPS or EDR Sentinel heuristic detection strips Zero-Day / Phantom cloak
					if level >= 3 and enemy.data != null and enemy.data.id in ["zero_day", "zero_day_phantom"] and not enemy.is_patched:
						enemy.strip_armor(2.0)


func _pulse_patch_aura() -> bool:
	var r_px: float = get_effective_range_tiles() * TILE_SIZE
	var r_sq: float = r_px * r_px
	var hit_any: bool = false
	var slow_val: float = 0.30 if level >= 3 else data.slow_amount
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyBase:
			var enemy: EnemyBase = node as EnemyBase
			if enemy.is_alive() and enemy.is_targetable_by(false):
				if global_position.distance_squared_to(enemy.global_position) <= r_sq:
					enemy.strip_armor(2.2)
					if slow_val > 0.0:
						enemy.apply_slow(slow_val, 1.5)
					hit_any = true
	if hit_any:
		_pulse_color = UITokens.REWARD_GOLD
		_pulse_alpha = 0.85
		queue_redraw()
	return hit_any


var _drop_log_cd: float = 0.0


func _pulse_rate_limiter() -> bool:
	var r_px: float = get_effective_range_tiles() * TILE_SIZE
	var r_sq: float = r_px * r_px
	var in_range: Array[EnemyBase] = []
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyBase:
			var enemy: EnemyBase = node as EnemyBase
			if enemy.is_alive() and enemy.is_targetable_by(data.reveals_hidden):
				if global_position.distance_squared_to(enemy.global_position) <= r_sq:
					in_range.append(enemy)

	# Scrub nearby firewalls against DDoS connection exhaustion within Rate Limiter range
	for t_node: Node in get_tree().get_nodes_in_group("towers"):
		if t_node is TowerBase and t_node != self:
			var other: TowerBase = t_node as TowerBase
			if global_position.distance_squared_to(other.global_position) <= r_sq:
				other.notify_rate_limiter_scrub()

	if in_range.is_empty():
		return false

	# Token-bucket rate cap: allow first N requests through (throttled), shed excess with HTTP 429!
	in_range.sort_custom(func(a: EnemyBase, b: EnemyBase) -> bool:
		return a.progress > b.progress
	)

	var bucket_cap: int = 1 if level >= 3 else 2
	var base_slow: float = data.get_slow_at_level(level)
	if data.id == "network_segmentation" and ResearchCatalog.has_research("net_worm_contain"):
		base_slow = minf(0.65, base_slow + 0.12)
	elif data.id == "honeypot" and ResearchCatalog.has_research("id_mfa_1"):
		base_slow = minf(0.68, base_slow + 0.08)
	var shed_damage: float = 5.0
	if level == 2:
		shed_damage = 8.0
	elif level >= 3:
		shed_damage = 12.0

	var shed_count: int = 0
	for i: int in range(in_range.size()):
		var enemy: EnemyBase = in_range[i]
		if not is_instance_valid(enemy) or not enemy.is_alive():
			continue
		if data.id == "network_segmentation":
			enemy.apply_slow(base_slow, data.slow_duration)
			if enemy.data != null and not enemy.data.splits_into.is_empty():
				enemy.mark_quarantined()
			continue
		if data.id == "honeypot":
			if _honeypot_charges <= 0:
				continue
			_honeypot_charges -= 1
			enemy.apply_slow(base_slow, data.slow_duration)
			if not enemy.is_revealed:
				enemy.reveal()
			Events.unit_spotted.emit(enemy, "honeypot")
			if not AttackManager.is_active and not GameState.wave_honeypot_rp_awarded:
				GameState.wave_honeypot_rp_awarded = true
				ProgressManager.award_research_points(1, "Honeypot Threat Intel")
				Events.floating_text_requested.emit("+1 RP INTEL", global_position + Vector2(-22, -20), UITokens.REWARD_GOLD)
			continue
		if i < bucket_cap:
			enemy.apply_slow(base_slow, data.slow_duration)
		else:
			enemy.apply_slow(0.65, data.slow_duration)
			enemy.take_damage(shed_damage, data.id, true)
			shed_count += 1
			if shed_count <= 2:
				Events.impact_spark_requested.emit(enemy.global_position, UITokens.BRIGHT_TEAL)
				Events.floating_text_requested.emit("429 DROP", enemy.global_position + Vector2(-20, -16), UITokens.BRIGHT_TEAL)

	if shed_count > 0 and _drop_log_cd <= 0.0:
		_drop_log_cd = 1.6
		Events.soc_log_emitted.emit("429", "Rate Limiter shed %d excess flood packet(s)!" % shed_count, "good")

	_pulse_color = data.accent_color
	_pulse_alpha = 0.9
	queue_redraw()
	return true


func _check_and_restore_towers(dt_since_last: float) -> void:
	var r_px: float = get_effective_range_tiles() * TILE_SIZE
	var check_step: float = 1.0 / maxf(0.1, data.get_fire_rate_at_level(level))
	var delay: float = data.get_restore_delay_at_level(level)
	if ResearchCatalog.has_research("ir_backup_rec"):
		delay *= 0.75
	var restored_any: bool = false
	for node: Node in get_tree().get_nodes_in_group("towers"):
		if node is TowerBase and node != self:
			var other: TowerBase = node as TowerBase
			if other.is_disabled and global_position.distance_to(other.global_position) <= r_px:
				other.notify_backup_restore_tick(maxf(dt_since_last, check_step), delay)
				restored_any = true
	if restored_any:
		_pulse_color = UITokens.SUCCESS_GREEN
		_pulse_alpha = 0.75
		queue_redraw()
	if GameState.wave_active and _backup_recovery_charges > 0 and _backup_recovery_cd <= 0.0 and GameState.integrity < GameState.MAX_INTEGRITY - 4:
		var heal_amt: int = 4 if level == 1 else (6 if level == 2 else 10)
		_backup_recovery_charges -= 1
		_backup_recovery_cd = 12.0
		GameState.restore_integrity(heal_amt)
		Events.floating_text_requested.emit("+%d%% BACKUP" % heal_amt, global_position + Vector2(0, -18), UITokens.SUCCESS_GREEN)
		Events.soc_log_emitted.emit("VAULT", "Backup Vault restored +%d%% Server Core Integrity (%d charge(s) left)" % [heal_amt, _backup_recovery_charges], "good")
		_pulse_color = UITokens.SUCCESS_GREEN
		_pulse_alpha = 0.85
		queue_redraw()


func _pick_target() -> EnemyBase:
	var r_sq: float = get_effective_range_tiles() * TILE_SIZE
	r_sq *= r_sq
	var candidates: Array[EnemyBase] = []
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyBase:
			var enemy: EnemyBase = node as EnemyBase
			if enemy.is_alive() and enemy.is_targetable_by(data.reveals_hidden):
				if global_position.distance_squared_to(enemy.global_position) <= r_sq:
					candidates.append(enemy)

	if candidates.is_empty():
		return null

	# Skip immune or spoofed units completely so filters ignore SPOOFED units
	var hurt_candidates: Array[EnemyBase] = []
	for c: EnemyBase in candidates:
		if not c.is_immune_to_tower(data.id):
			hurt_candidates.append(c)
	if hurt_candidates.is_empty():
		return null
	candidates = hurt_candidates

	var best: EnemyBase = candidates[0]
	match targeting_mode:
		TowerData.TargetingMode.FIRST:
			for c: EnemyBase in candidates:
				if c.progress_ratio > best.progress_ratio:
					best = c
		TowerData.TargetingMode.LAST:
			for c: EnemyBase in candidates:
				if c.progress_ratio < best.progress_ratio:
					best = c
		TowerData.TargetingMode.STRONGEST:
			for c: EnemyBase in candidates:
				if c.current_hp > best.current_hp:
					best = c
		TowerData.TargetingMode.WEAKEST:
			for c: EnemyBase in candidates:
				if c.current_hp < best.current_hp:
					best = c
	return best


func _fire_projectile(target: EnemyBase) -> void:
	if data.projectile_scene == null:
		return
	var proj: Projectile = data.projectile_scene.instantiate() as Projectile
	if proj == null:
		return
	var proj_tex: Texture2D = TEX_PACKET_BOLT
	if data.id == "waf":
		proj_tex = TEX_WAF_BEAM
		AudioManager.play_sfx("waf_shot")
	elif data.id == "ids_ips" or data.id == "edr_sentinel" or data.id == "encryption_gateway":
		proj_tex = TEX_IDS_PING
		AudioManager.play_sfx("packet_shot")
	elif data.id == "email_filter":
		proj_tex = TEX_MAIL_BOLT
		AudioManager.play_sfx("packet_shot")
	elif data.id == "antivirus":
		proj_tex = TEX_AV_BOLT
		AudioManager.play_sfx("waf_shot")
	else:
		AudioManager.play_sfx("packet_shot")

	var eff_bonus: Dictionary = data.bonus_vs.duplicate()
	if level >= 3 and data.id == "waf" and eff_bonus.has("sql_injection"):
		eff_bonus["sql_injection"] = 2.5
	elif level >= 3 and data.id == "email_filter" and eff_bonus.has("phishing_bait"):
		eff_bonus["phishing_bait"] = 3.0
	elif level >= 3 and data.id == "mfa_gateway" and eff_bonus.has("phishing_bait"):
		eff_bonus["phishing_bait"] = 3.0
	elif level >= 3 and data.id == "antivirus":
		eff_bonus["zero_day"] = 1.5

	proj.global_position = global_position + Vector2(0, -6)
	get_parent().add_child(proj)
	proj.setup(
		target,
		get_effective_damage(),
		data.pierces_armor,
		eff_bonus,
		data.get_slow_at_level(level),
		data.slow_duration,
		data.reveals_hidden,
		data.id,
		proj_tex,
		data.accent_color
	)


func set_selected(selected: bool) -> void:
	is_selected = selected
	queue_redraw()


func set_hovered(hovered: bool) -> void:
	is_hovered = hovered
	queue_redraw()
