class_name PracticalLabRunner
extends Control

signal closed(completed: bool)

@onready var panel: PanelContainer = $Center/Panel
@onready var title_lbl: Label = $Center/Panel/VBox/Header/TitleLbl
@onready var close_btn: Button = $Center/Panel/VBox/Header/CloseBtn
@onready var briefing_lbl: Label = $Center/Panel/VBox/BriefingLbl
@onready var prog_lbl: Label = $Center/Panel/VBox/ProgLbl
@onready var body_vbox: VBoxContainer = $Center/Panel/VBox/Scroll/BodyVBox
@onready var hint_btn: Button = $Center/Panel/VBox/Actions/HintBtn
@onready var next_btn: Button = $Center/Panel/VBox/Actions/NextBtn

var _lab: Dictionary = {}
var _step: int = 0
var _mistakes: int = 0
var _hints: int = 0
var _quiz_phase: bool = false
var _report_phase: bool = false
var _step_passed: bool = false
var _quiz_correct: bool = false


func setup(lab_dict: Dictionary) -> void:
	_lab = lab_dict.duplicate(true)
	_step = 0
	_mistakes = 0
	_hints = 0
	_quiz_phase = false
	_report_phase = false
	_step_passed = false
	_quiz_correct = false
	_render()


func _ready() -> void:
	close_btn.pressed.connect(on_cancel_pressed)
	hint_btn.pressed.connect(_on_hint_pressed)
	next_btn.pressed.connect(_on_next_pressed)
	UITokens.apply_blue_button(close_btn, false)
	UITokens.apply_blue_button(hint_btn, false)
	UITokens.apply_blue_button(next_btn, true)
	_fit_panel()
	if ResponsiveManager != null and not ResponsiveManager.layout_changed.is_connected(_on_responsive_layout):
		ResponsiveManager.layout_changed.connect(_on_responsive_layout)


func _exit_tree() -> void:
	if ResponsiveManager != null and ResponsiveManager.layout_changed.is_connected(_on_responsive_layout):
		ResponsiveManager.layout_changed.disconnect(_on_responsive_layout)


func _on_responsive_layout(_profile: int, _metrics: Dictionary) -> void:
	_fit_panel()


func _fit_panel() -> void:
	if panel == null:
		return
	var vp: Vector2 = ResponsiveManager.logical_size if ResponsiveManager != null else get_viewport_rect().size
	panel.custom_minimum_size = Vector2(
		clampf(vp.x - 48.0, 320.0, 740.0),
		clampf(vp.y - 40.0, 260.0, 480.0)
	)


func _render() -> void:
	if _lab.is_empty() or title_lbl == null:
		return
	title_lbl.text = "%s (%s · +%d XP)" % [
		str(_lab.get("title", "LAB")).to_upper(),
		str(_lab.get("difficulty", "Beginner")).to_upper(),
		int(_lab.get("xp_reward", 80))
	]
	briefing_lbl.text = str(_lab.get("briefing", ""))

	for c: Node in body_vbox.get_children():
		c.queue_free()

	var tasks: Array = _lab.get("tasks", [])
	if _report_phase:
		_render_report(tasks.size())
		return
	if _quiz_phase:
		_render_quiz(tasks.size())
		return

	_step_passed = false
	next_btn.disabled = true
	next_btn.text = "NEXT STEP"
	hint_btn.visible = true
	prog_lbl.text = "STEP %d / %d" % [_step + 1, tasks.size()]

	var t: Dictionary = tasks[_step]
	var q_card: PanelContainer = PanelContainer.new()
	q_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	q_card.add_theme_stylebox_override("panel", UITokens.make_panel_box(UITokens.BLUE_ELEVATED, UITokens.BLUE_PRIMARY, 2, 6, 14, 10))
	var p_lbl: Label = Label.new()
	p_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_lbl.text = str(t.get("prompt", ""))
	p_lbl.add_theme_font_size_override("font_size", 14)
	p_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	p_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	q_card.add_child(p_lbl)
	body_vbox.add_child(q_card)

	var fb_lbl: Label = Label.new()
	fb_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fb_lbl.add_theme_font_size_override("font_size", 12)
	fb_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fb_lbl.visible = false

	var opts: Array = t.get("opts", [])
	var ans: int = int(t.get("ans", 0))
	for i: int in range(opts.size()):
		var ob: Button = Button.new()
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ob.custom_minimum_size = Vector2(0, 46)
		ob.alignment = HORIZONTAL_ALIGNMENT_LEFT
		ob.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ob.text = "%d. %s" % [i + 1, str(opts[i])]
		ob.add_theme_font_size_override("font_size", 13)
		UITokens.apply_blue_button(ob, false)
		ob.pressed.connect(func() -> void:
			fb_lbl.visible = true
			if i == ans:
				AudioManager.play_sfx("wave_clear")
				fb_lbl.text = str(t.get("feedback_ok", "Correct!"))
				fb_lbl.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN)
				_step_passed = true
				next_btn.disabled = false
				next_btn.text = "FINAL QUIZ" if (_step + 1 >= tasks.size()) else "NEXT STEP"
			else:
				AudioManager.play_sfx("error")
				_mistakes += 1
				fb_lbl.text = str(t.get("feedback_bad", "Try another option."))
				fb_lbl.add_theme_color_override("font_color", UITokens.THREAT_RED)
		)
		body_vbox.add_child(ob)
	body_vbox.add_child(fb_lbl)


func _on_hint_pressed() -> void:
	var tasks: Array = _lab.get("tasks", [])
	if _step >= tasks.size():
		return
	AudioManager.play_sfx("ui_click")
	_hints += 1
	var h_lbl: Label = Label.new()
	h_lbl.text = "HINT: %s" % str((tasks[_step] as Dictionary).get("hint", "Read carefully."))
	h_lbl.add_theme_color_override("font_color", UITokens.REWARD_GOLD)
	h_lbl.add_theme_font_size_override("font_size", 11)
	h_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	body_vbox.add_child(h_lbl)


func _render_quiz(task_cnt: int) -> void:
	hint_btn.visible = false
	prog_lbl.text = "POST-LAB KNOWLEDGE CHECK (%d/%d STEPS DONE)" % [task_cnt, task_cnt]
	next_btn.disabled = true
	next_btn.text = "COMPLETE LAB"
	var qd: Dictionary = _lab.get("quiz", {})

	var ql: Label = Label.new()
	ql.text = str(qd.get("q", ""))
	ql.add_theme_font_size_override("font_size", 13)
	ql.add_theme_color_override("font_color", UITokens.PRIMARY_TEXT)
	ql.autowrap_mode = TextServer.AUTOWRAP_WORD
	body_vbox.add_child(ql)

	var fb: Label = Label.new()
	fb.add_theme_font_size_override("font_size", 11)
	fb.autowrap_mode = TextServer.AUTOWRAP_WORD
	fb.visible = false

	var answered_once: bool = false
	var opts: Array = qd.get("opts", [])
	var ans: int = int(qd.get("ans", 0))
	for i: int in range(opts.size()):
		var b: Button = Button.new()
		b.custom_minimum_size = Vector2(0, 38)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = "%d. %s" % [i + 1, str(opts[i])]
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(func() -> void:
			var ok: bool = (i == ans)
			fb.visible = true
			if not answered_once:
				answered_once = true
				_quiz_correct = ok
				ProgressManager.record_quiz_answer(ok)
			if ok:
				AudioManager.play_sfx("wave_clear")
				fb.text = "CORRECT! %s" % str(qd.get("explain", ""))
				fb.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN)
			else:
				AudioManager.play_sfx("error")
				fb.text = "Review: %s" % str(qd.get("explain", ""))
				fb.add_theme_color_override("font_color", UITokens.THREAT_RED)
			next_btn.disabled = false
		)
		body_vbox.add_child(b)
	body_vbox.add_child(fb)


func _render_report(task_cnt: int) -> void:
	hint_btn.visible = false
	prog_lbl.text = "LAB REPORT"
	next_btn.disabled = false
	next_btn.text = "FINISH & SAVE"
	var lab_id: String = str(_lab.get("id", ""))
	var xp_r: int = int(_lab.get("xp_reward", 80))
	var gained: int = ProgressManager.mark_lab_completed(lab_id, xp_r)
	var rl: Label = Label.new()
	rl.text = "LAB COMPLETE: %s\nTASKS COMPLETED: %d / %d  |  MISTAKES: %d  |  HINTS: %d  |  QUIZ: %s\nXP AWARDED: +%d LEARNING XP%s" % [
		str(_lab.get("title", "")), task_cnt, task_cnt, _mistakes, _hints,
		"PASSED" if _quiz_correct else "REVIEWED", gained,
		" (Already completed — 0 duplicate XP)" if gained == 0 else ""
	]
	rl.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN)
	rl.add_theme_font_size_override("font_size", 12)
	rl.autowrap_mode = TextServer.AUTOWRAP_WORD
	body_vbox.add_child(rl)


func _on_next_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	var tasks: Array = _lab.get("tasks", [])
	if _report_phase:
		UIManager.pop_modal()
		closed.emit(true)
	elif _quiz_phase:
		_report_phase = true
		_render()
	else:
		_step += 1
		if _step >= tasks.size():
			_quiz_phase = true
		_render()


func on_cancel_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	UIManager.pop_modal()
	closed.emit(_report_phase)
