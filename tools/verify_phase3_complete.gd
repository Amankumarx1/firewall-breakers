extends Node

## Verifies mission_15..21 (completing 21 Campaign Missions across Ch 1-7)
## and adv_ops_01..08 (all 8 Advanced Operations ending with Defender's Investigation).

var _errors: Array[String] = []


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append(msg)
		push_error("ASSERT FAILED: %s" % msg)


func _ready() -> void:
	get_tree().create_timer(25.0).timeout.connect(func() -> void:
		push_error("WATCHDOG TIMEOUT in verify_phase3_complete")
		get_tree().quit(2)
	)
	call_deferred("_run_tests")


func _run_tests() -> void:
	await get_tree().process_frame
	var m_scene: PackedScene = load("res://scenes/levels/breakers_mission.tscn") as PackedScene
	_assert(m_scene != null, "Failed to load breakers_mission.tscn")

	var paths: Array[String] = []
	for i: int in range(15, 22):
		paths.append("res://data/missions/mission_%02d.tres" % i)
	for a: int in range(1, 9):
		paths.append("res://data/missions/adv_ops_%02d.tres" % a)

	for mpath: String in paths:
		AttackManager.sandbox_range_mode = false
		AttackManager.active_challenge.clear()
		AttackManager.selected_mission_path = mpath
		AttackManager.selected_difficulty_override = ""
		var ctrl: BreakersMissionController = m_scene.instantiate() as BreakersMissionController
		add_child(ctrl)
		await get_tree().process_frame
		_assert(ctrl.mission != null and not ctrl.mission.id.is_empty(), "Failed to instantiate %s" % mpath)
		var exp_cnt: int = ctrl.mission.defender_layout.placements.size()
		_assert(ctrl.defender_ai.get_placed_controls().size() == exp_cnt, "%s expected %d controls, got %d" % [mpath, exp_cnt, ctrl.defender_ai.get_placed_controls().size()])
		if ctrl.mission.id.begins_with("adv_ops_"):
			_assert(ctrl.mission.defender_lesson.begins_with("Defender's Investigation:"), "%s missing Defender's Investigation lesson" % mpath)
		ctrl.queue_free()
		await get_tree().process_frame

	AttackManager.selected_mission_path = "res://data/missions/mission_01.tres"
	if _errors.is_empty():
		print("VERIFY_PHASE3_COMPLETE_PASS: extra_ch=7 adv_ops=8 total_tested=15 errors=0")
		get_tree().quit(0)
	else:
		print("VERIFY_PHASE3_COMPLETE_FAIL: errors=%d" % _errors.size())
		get_tree().quit(1)
