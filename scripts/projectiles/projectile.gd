class_name Projectile
extends Area2D

@export var speed: float = 360.0

var target: Node2D = null
var damage: float = 8.0
var pierces_armor: bool = false
var bonus_vs: Dictionary = {}
var slow_amount: float = 0.0
var slow_duration: float = 1.8
var reveals_hidden: bool = false
var source_tower_id: String = "packet_filter"
var projectile_color: Color = Color("#00D9FF")

var _last_target_pos: Vector2 = Vector2.ZERO
var _trail_points: PackedVector2Array = PackedVector2Array()
var _hit_done: bool = false

@onready var sprite: Sprite2D = $Sprite2D


func setup(
	p_target: Node2D,
	p_damage: float,
	p_pierces: bool,
	p_bonus_vs: Dictionary,
	p_slow: float,
	p_slow_dur: float,
	p_reveals: bool,
	p_tower_id: String,
	p_tex: Texture2D,
	p_color: Color
) -> void:
	target = p_target
	damage = p_damage
	pierces_armor = p_pierces
	bonus_vs = p_bonus_vs
	slow_amount = p_slow
	slow_duration = p_slow_dur
	reveals_hidden = p_reveals
	source_tower_id = p_tower_id
	projectile_color = p_color
	if is_instance_valid(target):
		_last_target_pos = target.global_position
	if sprite != null and p_tex != null:
		sprite.texture = p_tex


func _ready() -> void:
	if is_instance_valid(target):
		_last_target_pos = target.global_position


func _physics_process(delta: float) -> void:
	if _hit_done:
		return
	if not is_instance_valid(target) or (target.has_method("is_alive") and not target.call("is_alive")):
		queue_free()
		return
	_last_target_pos = target.global_position

	var to_target: Vector2 = _last_target_pos - global_position
	var dist: float = to_target.length()
	var step: float = speed * delta

	if GameState.full_animations_enabled():
		_trail_points.append(global_position)
		if _trail_points.size() > 6:
			_trail_points.remove_at(0)
		queue_redraw()

	if dist <= step + 6.0:
		_on_impact()
		return

	var dir: Vector2 = to_target / maxf(dist, 0.001)
	global_position += dir * step
	rotation = dir.angle()


func _draw() -> void:
	if _trail_points.size() < 2 or not GameState.full_animations_enabled():
		return
	for i: int in range(_trail_points.size() - 1):
		var p1: Vector2 = to_local(_trail_points[i])
		var p2: Vector2 = to_local(_trail_points[i + 1])
		var alpha: float = float(i + 1) / float(_trail_points.size()) * 0.55
		draw_line(p1, p2, Color(projectile_color.r, projectile_color.g, projectile_color.b, alpha), 2.0)


func _on_impact() -> void:
	_hit_done = true
	if is_instance_valid(target) and (not target.has_method("is_alive") or target.call("is_alive")) and target.has_method("take_damage"):
		var final_dmg: float = damage
		var enemy_id: String = ""
		if target.get("data") != null:
			enemy_id = str(target.get("data").id)
		if bonus_vs.has(enemy_id):
			final_dmg *= float(bonus_vs[enemy_id])
		target.call("take_damage", final_dmg, source_tower_id, pierces_armor)
		if is_instance_valid(target) and (not target.has_method("is_alive") or target.call("is_alive")):
			if reveals_hidden and target.has_method("reveal"):
				target.call("reveal")
			if slow_amount > 0.0 and target.has_method("apply_slow"):
				target.call("apply_slow", slow_amount, slow_duration)
	queue_free()
