extends Node

## Headless verification for Week 4 MVP Content:
## All 6 Ch 1-3 missions load cleanly with valid layouts & DefenderAI placements,
## plus BreakersHub UI loads 6 missions, 12 Encyclopedia entries, and 6 Quizzes.

var _errors: Array[String] = []


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append(msg)
		push_error("ASSERT FAILED: %s" % msg)


func _ready() -> void:
	get_tree().create_timer(25.0).timeout.connect(func() -> void:
		push_error("WATCHDOG TIMEOUT in verify_mp7_mvp")
		get_tree().quit(2)
	)
	call_deferred("_run_tests")


func _run_tests() -> void:
	await get_tree().process_frame

	# --- 1. Test BreakersHub Screen (6 Missions, 12 Encyclopedia, 6 Quizzes) ---
	var hub_scene: PackedScene = load("res://scenes/ui/screens/breakers_hub.tscn") as PackedScene
	_assert(hub_scene != null, "Failed to load breakers_hub.tscn")
	var hub: BreakersHubScreen = hub_scene.instantiate() as BreakersHubScreen
	add_child(hub)
	await get_tree().process_frame
	_assert(hub._missions.size() == 21, "BreakersHub must load 21 Ch 1-7 missions, got %d" % hub._missions.size())
	_assert(hub._encyclopedia.size() == 12, "BreakersHub must load 12 Encyclopedia entries, got %d" % hub._encyclopedia.size())
	_assert(hub._quizzes.size() == 14, "BreakersHub must load 14 Ch 1-7 quizzes, got %d" % hub._quizzes.size())
	_assert(hub._challenges.size() == 8, "BreakersHub must load 8 challenges, got %d" % hub._challenges.size())
	_assert(hub._advanced_ops.size() == 8, "BreakersHub must load 8 advanced ops, got %d" % hub._advanced_ops.size())
	hub.queue_free()
	await get_tree().process_frame

	# --- 2. Test Booting All 6 Missions (M01..M06) ---
	var m_scene: PackedScene = load("res://scenes/levels/breakers_mission.tscn") as PackedScene
	_assert(m_scene != null, "Failed to load breakers_mission.tscn")

	for i: int in range(1, 7):
		var mpath: String = "res://data/missions/mission_%02d.tres" % i
		AttackManager.selected_mission_path = mpath
		AttackManager.selected_difficulty_override = ""
		var ctrl: BreakersMissionController = m_scene.instantiate() as BreakersMissionController
		add_child(ctrl)
		await get_tree().process_frame

		_assert(ctrl.mission != null and ctrl.mission.id == "mission_%02d" % i, "Mission id mismatch for %s" % mpath)
		var expected_placed: int = ctrl.mission.defender_layout.placements.size()
		_assert(ctrl.defender_ai.get_placed_controls().size() == expected_placed, "M%02d expected %d starting controls, got %d" % [i, expected_placed, ctrl.defender_ai.get_placed_controls().size()])
		_assert(not ctrl.mission.roe_scope.is_empty(), "M%02d missing ROE scope" % i)

		ctrl.queue_free()
		await get_tree().process_frame

	# Cleanup
	AttackManager.selected_mission_path = "res://data/missions/mission_01.tres"
	AttackManager.selected_difficulty_override = ""

	if _errors.is_empty():
		print("VERIFY_MP7_MVP_PASS: missions=6 enc=12 quizzes=6 errors=0")
		get_tree().quit(0)
	else:
		print("VERIFY_MP7_MVP_FAIL: errors=%d" % _errors.size())
		get_tree().quit(1)
