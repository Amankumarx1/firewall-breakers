class_name AttackUnitPool
extends RefCounted

## Fixed-capacity (200) object pool for AttackUnitBase nodes to guarantee 60 FPS under DDoS & Worm splits.

const POOL_CAPACITY: int = 200
const UNIT_SCENE: PackedScene = preload("res://scenes/attack/attack_unit.tscn")

var _idle: Array[AttackUnitBase] = []
var _active: Array[AttackUnitBase] = []


func prewarm(count: int = 40) -> void:
	var target: int = mini(POOL_CAPACITY, count)
	while _idle.size() + _active.size() < target:
		var u: AttackUnitBase = UNIT_SCENE.instantiate() as AttackUnitBase
		if u == null:
			break
		u.pool_managed = true
		u.reset_for_pool()
		u.pool_recycled.connect(_on_unit_recycled)
		_idle.append(u)


func spawn_unit(parent_path: Node, p_data: AttackUnitData, start_progress: float, p_route_id: String, p_target_zone: String = "") -> AttackUnitBase:
	if parent_path == null or p_data == null:
		return null
	var unit: AttackUnitBase = null
	if not _idle.is_empty():
		unit = _idle.pop_back()
	elif _active.size() < POOL_CAPACITY:
		unit = UNIT_SCENE.instantiate() as AttackUnitBase
		if unit != null:
			unit.pool_managed = true
			unit.pool_recycled.connect(_on_unit_recycled)
	if unit == null:
		return null

	_active.append(unit)
	parent_path.add_child(unit)
	unit.activate_from_pool(p_data, start_progress, p_route_id, p_target_zone)
	return unit


func _on_unit_recycled(unit: AttackUnitBase) -> void:
	_active.erase(unit)
	if not _idle.has(unit) and (_idle.size() + _active.size()) <= POOL_CAPACITY:
		_idle.append(unit)


func release_all() -> void:
	var snapshot: Array[AttackUnitBase] = _active.duplicate()
	for u: AttackUnitBase in snapshot:
		if is_instance_valid(u):
			u.reset_for_pool()
			if not _idle.has(u):
				_idle.append(u)
	_active.clear()


func dispose_all() -> void:
	for u: AttackUnitBase in _active:
		if is_instance_valid(u):
			u.queue_free()
	for u2: AttackUnitBase in _idle:
		if is_instance_valid(u2):
			u2.queue_free()
	_active.clear()
	_idle.clear()


func get_stats() -> Dictionary:
	return {
		"active": _active.size(),
		"idle": _idle.size(),
		"total": _active.size() + _idle.size(),
		"capacity": POOL_CAPACITY,
	}
