class_name CampaignScreen
extends Control

const MISSION_CARD_SCENE: PackedScene = preload("res://scenes/ui/components/mission_card.tscn")
const LAB_RUNNER_SCENE: String = "res://scenes/learning_hub/practical_lab_runner.tscn"
const DIAGRAM_VIEW_SCENE: String = "res://scenes/learning_hub/networking_diagram_view.tscn"
const PROFILE_SCENE: String = "res://scenes/ui/screens/player_profile.tscn"

@onready var progress_lbl: Label = $Margin/VBox/Header/ProgressLbl
@onready var profile_btn: Button = $Margin/VBox/Header/ProfileBtn
@onready var back_btn: Button = $Margin/VBox/Header/BackBtn
@onready var chapter_bar: VBoxContainer = $Margin/VBox/ChapterProgressBar

@onready var path_hdr_lbl: Label = $Margin/VBox/Body/LeftPanel/LeftVBox/Hdr
@onready var std_track_btn: Button = $Margin/VBox/Body/LeftPanel/LeftVBox/TrackRow/StdTrackBtn
@onready var adv_track_btn: Button = $Margin/VBox/Body/LeftPanel/LeftVBox/TrackRow/AdvTrackBtn
@onready var path_rail: Control = $Margin/VBox/Body/LeftPanel/LeftVBox/ChapterScroll/PathHBox/PathRail
@onready var chapter_list: VBoxContainer = $Margin/VBox/Body/LeftPanel/LeftVBox/ChapterScroll/PathHBox/ChapterList

@onready var ch_title_lbl: Label = $Margin/VBox/Body/RightPanel/RightVBox/ChTitle
@onready var ch_meta_lbl: Label = $Margin/VBox/Body/RightPanel/RightVBox/ChMeta
@onready var ch_briefing_lbl: Label = $Margin/VBox/Body/RightPanel/RightVBox/DetailScroll/DetailContent/ChBriefing
@onready var stage1_vbox: VBoxContainer = $Margin/VBox/Body/RightPanel/RightVBox/DetailScroll/DetailContent/Stage1Card/Stage1VBox
@onready var stage2_vbox: VBoxContainer = $Margin/VBox/Body/RightPanel/RightVBox/DetailScroll/DetailContent/Stage2Card/Stage2VBox
@onready var stage3_vbox: VBoxContainer = $Margin/VBox/Body/RightPanel/RightVBox/DetailScroll/DetailContent/Stage3Card/Stage3VBox
@onready var obj_vbox: VBoxContainer = $Margin/VBox/Body/RightPanel/RightVBox/DetailScroll/DetailContent/ObjectivesPanel/ObjVBox

@onready var ch_status_lbl: Label = $Margin/VBox/Body/RightPanel/RightVBox/ChStatus
@onready var quiz_btn: Button = $Margin/VBox/Body/RightPanel/RightVBox/ActionRow/QuizBtn
@onready var final_report_btn: Button = $Margin/VBox/Body/RightPanel/RightVBox/ActionRow/FinalReportBtn
@onready var complete_btn: Button = $Margin/VBox/Body/RightPanel/RightVBox/ActionRow/CompleteBtn

@onready var modal_overlay: ColorRect = $ModalOverlay
@onready var modal_panel: PanelContainer = $ModalOverlay/Center/ModalPanel
@onready var modal_title_lbl: Label = $ModalOverlay/Center/ModalPanel/ModalVBox/ModalHeader/ModalTitle
@onready var modal_close_btn: Button = $ModalOverlay/Center/ModalPanel/ModalVBox/ModalHeader/ModalCloseBtn
@onready var modal_body: VBoxContainer = $ModalOverlay/Center/ModalPanel/ModalVBox/ModalScroll/ModalBody
@onready var modal_actions: HBoxContainer = $ModalOverlay/Center/ModalPanel/ModalVBox/ModalActions
@onready var main_margin: MarginContainer = $Margin
@onready var left_panel: PanelContainer = $Margin/VBox/Body/LeftPanel

var _campaign_mgr: CampaignManager = CampaignManager.new()
var _showing_advanced: bool = false
var _selected_adv: Dictionary = {}
var _selected_chapter: Dictionary = {}
var _chapter_cards: Dictionary = {}
var _chapters_by_num: Dictionary = {}
var _chapter_states: Array[Dictionary] = []

# Quiz modal runtime state
var _quiz_questions: Array = []
var _quiz_idx: int = 0
var _quiz_correct: int = 0
var _quiz_answered: bool = false
var _quiz_feedback_lbl: Label = null
var _quiz_next_btn: Button = null


func _ready() -> void:
	ModeManager.set_mode(ModeManager.GameMode.CAMPAIGN)
	back_btn.pressed.connect(_on_back_pressed)
	profile_btn.pressed.connect(_on_profile_pressed)
	std_track_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_showing_advanced = false
		_populate_chapters()
	)
	adv_track_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_showing_advanced = true
		_populate_chapters()
	)
	quiz_btn.pressed.connect(_on_quiz_btn_pressed)
	final_report_btn.pressed.connect(_on_final_report_pressed)
	complete_btn.pressed.connect(_on_complete_chapter_pressed)
	modal_close_btn.pressed.connect(_close_modal)
	path_rail.draw.connect(_on_path_rail_draw)
	chapter_list.sort_children.connect(func() -> void: path_rail.queue_redraw())

	_populate_chapters()
	ProgressManager.profile_updated.connect(_on_profile_updated)
	UITokens.apply_blue_button(back_btn, false)
	UITokens.apply_blue_button(profile_btn, false)
	UITokens.apply_blue_button(quiz_btn, false)
	UITokens.apply_blue_button(final_report_btn, false)
	UITokens.apply_blue_button(complete_btn, true)
	UITokens.apply_blue_button(modal_close_btn, false)
	_apply_responsive_layout()
	if ResponsiveManager != null and not ResponsiveManager.layout_changed.is_connected(_on_responsive_layout):
		ResponsiveManager.layout_changed.connect(_on_responsive_layout)


func _exit_tree() -> void:
	if ProgressManager.profile_updated.is_connected(_on_profile_updated):
		ProgressManager.profile_updated.disconnect(_on_profile_updated)
	if ResponsiveManager != null and ResponsiveManager.layout_changed.is_connected(_on_responsive_layout):
		ResponsiveManager.layout_changed.disconnect(_on_responsive_layout)


func _on_responsive_layout(_profile: int, _metrics: Dictionary) -> void:
	_apply_responsive_layout()


func _apply_responsive_layout() -> void:
	var vp: Vector2 = ResponsiveManager.logical_size if ResponsiveManager != null else get_viewport_rect().size
	if main_margin != null:
		var pad_x: int = maxi(18, int((vp.x - 1080.0) * 0.5))
		var pad_y: int = maxi(12, int((vp.y - 680.0) * 0.5))
		main_margin.add_theme_constant_override("margin_left", pad_x)
		main_margin.add_theme_constant_override("margin_right", pad_x)
		main_margin.add_theme_constant_override("margin_top", pad_y)
		main_margin.add_theme_constant_override("margin_bottom", pad_y)
	if left_panel != null:
		left_panel.custom_minimum_size.x = clampf(vp.x * 0.34, 240.0, 365.0)
	if modal_panel != null:
		modal_panel.custom_minimum_size = Vector2(
			clampf(vp.x - 48.0, 320.0, 760.0),
			clampf(vp.y - 40.0, 260.0, 500.0)
		)


func _on_profile_updated() -> void:
	if is_inside_tree():
		_populate_chapters()


func _clear_container(box: Node) -> void:
	for c: Node in box.get_children():
		c.queue_free()


func _populate_chapters() -> void:
	_clear_container(chapter_list)
	_chapter_cards.clear()
	_chapters_by_num.clear()
	_chapter_states.clear()

	if _showing_advanced:
		_populate_advanced_chapters()
		return
	if path_hdr_lbl != null:
		path_hdr_lbl.text = "CAREER PROGRESSION PATH (CH 01 - 10)"

	var chapters: Array[Dictionary] = _campaign_mgr.get_chapters()
	var total_ch: int = maxi(1, chapters.size())
	var cleared_count: int = 0
	var active_frontier: int = 1

	for ch: Dictionary in chapters:
		var num: int = int(ch.get("chapter", 1))
		var status: Dictionary = _campaign_mgr.get_chapter_status(ch)
		var unlocked: bool = bool(status.get("unlocked", false))
		var cleared: bool = bool(status.get("completed", false))
		if cleared:
			cleared_count += 1
		elif unlocked and active_frontier == 1:
			active_frontier = num

	# Prefer restoring explicit active chapter, otherwise frontier unlocked chapter
	var desired_ch: int = LearningManager.selected_campaign_chapter
	if desired_ch <= 0 or desired_ch > total_ch:
		desired_ch = total_ch if cleared_count >= total_ch else active_frontier
	if not _selected_chapter.is_empty():
		desired_ch = int(_selected_chapter.get("chapter", desired_ch))

	var lv: int = ProgressManager.get_player_level()
	var rank: String = ProgressManager.get_rank_title()
	progress_lbl.text = "CLEARED: %d / %d  |  LV.%d %s" % [cleared_count, total_ch, lv, rank.to_upper()]
	if chapter_bar != null and chapter_bar.has_method("configure"):
		chapter_bar.call(
			"configure",
			"CAMPAIGN CAREER PROGRESS (%d / %d CHAPTERS CLEARED)" % [cleared_count, total_ch],
			cleared_count,
			total_ch,
			UITokens.NEON_PURPLE
		)
		var val_lbl: Label = chapter_bar.get_node_or_null("Row/ValueLbl") as Label
		if val_lbl != null:
			val_lbl.text = "%d / %d" % [cleared_count, total_ch]

	var initial_dict: Dictionary = {}
	for ch: Dictionary in chapters:
		var num: int = int(ch.get("chapter", 1))
		_chapters_by_num[num] = ch
		var status: Dictionary = _campaign_mgr.get_chapter_status(ch)
		var unlocked: bool = bool(status.get("unlocked", false))
		var cleared: bool = bool(status.get("completed", false))
		var done_c: int = int(status.get("done_count", 0))
		var tot_c: int = int(status.get("total_count", 0))
		var diff: String = str(ch.get("difficulty", "Beginner"))
		var dur: String = str(ch.get("estimated_duration", "10-15 min"))
		var xp_r: int = int(ch.get("xp_reward", 120))
		var is_current: bool = unlocked and not cleared and num == active_frontier

		_chapter_states.append({
			"chapter": num,
			"unlocked": unlocked,
			"cleared": cleared,
			"current": is_current,
		})

		var card: PanelContainer = MISSION_CARD_SCENE.instantiate() as PanelContainer
		chapter_list.add_child(card)
		var accent_col: Color = UITokens.SUCCESS_GREEN if cleared else (UITokens.REWARD_GOLD if is_current else UITokens.NEON_CYAN)
		card.call("configure", {
			"id": str(num),
			"title": "CH %02d: %s" % [num, str(ch.get("title", ""))],
			"meta": "%s · %s · +%d XP (%d/%d)" % [diff, dur, xp_r, done_c, tot_c],
			"desc": "",
			"locked": not unlocked,
			"completed": cleared,
			"accent": accent_col,
		})
		card.connect("selected", func(id_str: String) -> void:
			var picked_num: int = int(id_str)
			if _chapters_by_num.has(picked_num):
				_select_chapter(_chapters_by_num[picked_num])
		)
		_chapter_cards[num] = card

		if num == desired_ch or initial_dict.is_empty():
			initial_dict = ch

	if not initial_dict.is_empty():
		_select_chapter(initial_dict)
	call_deferred("_sync_rail_height")


func _sync_rail_height() -> void:
	if is_instance_valid(path_rail) and is_instance_valid(chapter_list):
		path_rail.custom_minimum_size = Vector2(24, maxf(200.0, chapter_list.size.y))
		path_rail.queue_redraw()


func _on_path_rail_draw() -> void:
	var cards: Array = chapter_list.get_children()
	if cards.is_empty():
		return
	var cx: float = 12.0
	var centers: Array[float] = []
	for card_node: Node in cards:
		if card_node is Control:
			var ctrl: Control = card_node as Control
			centers.append(ctrl.position.y + ctrl.size.y * 0.5)

	for i: int in range(centers.size() - 1):
		var y1: float = centers[i]
		var y2: float = centers[i + 1]
		var st_cur: Dictionary = _chapter_states[i] if i < _chapter_states.size() else {}
		var line_col: Color = UITokens.SUCCESS_GREEN if bool(st_cur.get("cleared", false)) else Color(0.22, 0.34, 0.52, 0.7)
		path_rail.draw_line(Vector2(cx, y1), Vector2(cx, y2), line_col, 3.0)

	for i: int in range(centers.size()):
		var cy: float = centers[i]
		var st: Dictionary = _chapter_states[i] if i < _chapter_states.size() else {}
		var cleared: bool = bool(st.get("cleared", false))
		var unlocked: bool = bool(st.get("unlocked", false))
		var is_cur: bool = bool(st.get("current", false))
		var sel_num: int = int(_selected_chapter.get("chapter", -1))
		var is_sel: bool = int(st.get("chapter", 0)) == sel_num

		var fill: Color = UITokens.SUCCESS_GREEN if cleared else (UITokens.REWARD_GOLD if is_cur else (UITokens.NEON_CYAN if unlocked else Color(0.18, 0.24, 0.36, 1.0)))
		var radius: float = 8.0 if is_sel else 6.0
		if is_sel:
			path_rail.draw_circle(Vector2(cx, cy), radius + 3.0, Color(fill.r, fill.g, fill.b, 0.35))
		path_rail.draw_circle(Vector2(cx, cy), radius, fill)
		path_rail.draw_circle(Vector2(cx, cy), 2.5, Color(0.02, 0.04, 0.1, 1.0))


func _select_chapter(ch: Dictionary) -> void:
	_selected_chapter = ch
	var num: int = int(ch.get("chapter", 1))
	LearningManager.selected_campaign_chapter = num
	for k: int in _chapter_cards:
		var card: PanelContainer = _chapter_cards[k]
		card.call("set_selected", k == num)
	path_rail.queue_redraw()

	var status: Dictionary = _campaign_mgr.get_chapter_status(ch)
	var unlocked: bool = bool(status.get("unlocked", false))
	var cleared: bool = bool(status.get("completed", false))
	var all_done: bool = bool(status.get("all_objectives_done", false))
	var done_c: int = int(status.get("done_count", 0))
	var tot_c: int = int(status.get("total_count", 0))

	ch_title_lbl.text = "CHAPTER %02d — %s" % [num, str(ch.get("title", "")).to_upper()]
	ch_meta_lbl.text = "DIFFICULTY: %s  |  DURATION: %s  |  REWARD: +%d XP  |  OBJECTIVES: %d/%d" % [
		str(ch.get("difficulty", "Beginner")).to_upper(),
		str(ch.get("estimated_duration", "10-15 min")),
		int(ch.get("xp_reward", 120)),
		done_c,
		tot_c,
	]
	ch_briefing_lbl.text = "%s\n\n%s" % [str(ch.get("subtitle", "")), str(ch.get("story_briefing", ch.get("intro", "")))]

	_populate_stage1(ch, unlocked)
	_populate_stage_action(stage2_vbox, "STAGE 2 — INVESTIGATE", ch.get("stage2_action", {}), ch, unlocked)
	_populate_stage_action(stage3_vbox, "STAGE 3 — DEFEND & VERIFY", ch.get("stage3_action", {}), ch, unlocked)
	_populate_objectives(status)

	var quiz_arr: Array = ch.get("quiz", [])
	quiz_btn.visible = not quiz_arr.is_empty()
	quiz_btn.disabled = not unlocked
	var q_best: int = int(status.get("quiz_best", 0))
	quiz_btn.text = "CHAPTER QUIZ (%d/%d)" % [q_best, quiz_arr.size()] if num < 10 else "FINAL EXAM (%d/%d)" % [q_best, quiz_arr.size()]

	final_report_btn.visible = num == 10 and (cleared or not ProgressManager.final_assessment_report.is_empty())

	if not unlocked:
		var reqs: Array = ch.get("required_chapters", [maxi(1, num - 1)])
		ch_status_lbl.text = "LOCKED — Complete Chapter %02d first to unlock this career stage." % int(reqs[0])
		ch_status_lbl.add_theme_color_override("font_color", UITokens.WARNING_ORANGE)
		complete_btn.disabled = true
		complete_btn.text = "LOCKED"
	elif cleared:
		ch_status_lbl.text = "CHAPTER CLEARED — Career milestone unlocked! You can replay activities or view your Chapter Report."
		ch_status_lbl.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN)
		complete_btn.disabled = false
		complete_btn.text = "VIEW CHAPTER REPORT"
	elif all_done:
		ch_status_lbl.text = "ALL OBJECTIVES VERIFIED — Ready to complete Chapter %02d and claim +%d XP!" % [num, int(ch.get("xp_reward", 120))]
		ch_status_lbl.add_theme_color_override("font_color", UITokens.REWARD_GOLD)
		complete_btn.disabled = false
		complete_btn.text = "COMPLETE CHAPTER (+%d XP)" % int(ch.get("xp_reward", 120))
	else:
		ch_status_lbl.text = "IN PROGRESS — Complete Stages 1-3 above (%d/%d objectives verified)." % [done_c, tot_c]
		ch_status_lbl.add_theme_color_override("font_color", UITokens.NEON_CYAN)
		complete_btn.disabled = true
		complete_btn.text = "COMPLETE CHAPTER (%d/%d)" % [done_c, tot_c]


func _populate_stage1(ch: Dictionary, unlocked: bool) -> void:
	_clear_container(stage1_vbox)
	var hdr: Label = Label.new()
	hdr.text = "STAGE 1 — UNDERSTAND (LESSONS & CONCEPTS)"
	hdr.add_theme_font_size_override("font_size", 12)
	hdr.add_theme_color_override("font_color", UITokens.NEON_CYAN)
	stage1_vbox.add_child(hdr)

	var lessons: Array = ch.get("stage1_lessons", [])
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	stage1_vbox.add_child(flow)

	for raw_id: Variant in lessons:
		var full_id: String = str(raw_id)
		var entry: Dictionary = _resolve_lesson_entry(full_id)
		var title_txt: String = str(entry.get("name", full_id))
		var done: bool = bool(ProgressManager.completed_lessons.get(full_id, false))
		var btn: Button = Button.new()
		btn.text = ("%s%s" % ["[DONE] " if done else "", title_txt])
		btn.disabled = not unlocked
		btn.custom_minimum_size = Vector2(0, 32)
		btn.add_theme_font_size_override("font_size", 11)
		UITokens.apply_blue_button(btn, false)
		if done:
			btn.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN)
		btn.pressed.connect(func() -> void:
			_open_lesson_modal(full_id)
		)
		flow.add_child(btn)


func _populate_stage_action(box: VBoxContainer, title_txt: String, action: Dictionary, ch: Dictionary, unlocked: bool) -> void:
	_clear_container(box)
	var hdr: Label = Label.new()
	hdr.text = title_txt
	hdr.add_theme_font_size_override("font_size", 12)
	hdr.add_theme_color_override("font_color", UITokens.THREAT_RED if title_txt.contains("STAGE 2") else UITokens.SUCCESS_GREEN)
	box.add_child(hdr)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)

	var desc_lbl: Label = Label.new()
	desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 11)
	desc_lbl.add_theme_color_override("font_color", Color(0.88, 0.94, 1.0, 1.0))
	desc_lbl.text = str(action.get("label", "Launch chapter activity"))
	row.add_child(desc_lbl)

	var launch_btn: Button = Button.new()
	launch_btn.custom_minimum_size = Vector2(172, 34)
	launch_btn.add_theme_font_size_override("font_size", 11)
	launch_btn.disabled = not unlocked
	launch_btn.text = _action_button_text(action)
	UITokens.apply_blue_button(launch_btn, title_txt.contains("STAGE 3"))
	launch_btn.pressed.connect(func() -> void:
		_execute_stage_action(action, ch)
	)
	row.add_child(launch_btn)


func _action_button_text(action: Dictionary) -> String:
	var t: String = str(action.get("type", ""))
	match t:
		"networking_lab":
			return "OPEN DIAGRAM LAB"
		"learning_hub":
			return "MALWARE CORRELATOR"
		"practical_lab":
			return "LAUNCH LAB"
		"defence_map":
			return "DEFENCE MODE"
		"chapter_quiz":
			return "START QUIZ"
	return "OPEN"


func _populate_objectives(status: Dictionary) -> void:
	_clear_container(obj_vbox)
	var hdr: Label = Label.new()
	hdr.text = "CHAPTER OBJECTIVES (%d / %d COMPLETE)" % [
		int(status.get("done_count", 0)),
		int(status.get("total_count", 0)),
	]
	hdr.add_theme_font_size_override("font_size", 11)
	hdr.add_theme_color_override("font_color", UITokens.REWARD_GOLD)
	obj_vbox.add_child(hdr)

	var evals: Array = status.get("objectives_eval", [])
	for ev_var: Variant in evals:
		if not (ev_var is Dictionary):
			continue
		var ev: Dictionary = ev_var as Dictionary
		var done: bool = bool(ev.get("done", false))
		var cur: int = int(ev.get("current", 0))
		var req: int = int(ev.get("required", 1))
		var lbl: Label = Label.new()
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.text = "%s  %s  (%d/%d)" % [
			"[OK]" if done else "[  ]",
			str(ev.get("desc", "")),
			cur,
			req,
		]
		lbl.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN if done else Color(0.86, 0.92, 1.0, 1.0))
		obj_vbox.add_child(lbl)


func _execute_stage_action(action: Dictionary, ch: Dictionary) -> void:
	if _selected_chapter.is_empty():
		return
	var num: int = int(ch.get("chapter", 1))
	if not _campaign_mgr.is_chapter_unlocked(num):
		return

	AudioManager.play_sfx("ui_click")
	var t: String = str(action.get("type", ""))
	var target: String = str(action.get("target", ""))

	match t:
		"networking_lab":
			_open_networking_lab_modal(ch)
		"learning_hub":
			_open_malware_correlator_modal(ch)
		"practical_lab":
			var lab_dict: Dictionary = LearningManager.get_practical_lab(target)
			if lab_dict.is_empty():
				return
			var runner_ps: PackedScene = load(LAB_RUNNER_SCENE) as PackedScene
			if runner_ps == null:
				return
			var runner: Control = runner_ps.instantiate() as Control
			add_child(runner)
			runner.call("setup", lab_dict)
			runner.connect("closed", func(_completed: bool) -> void:
				_populate_chapters()
			)
		"defence_map":
			LearningManager.selected_campaign_chapter = num
			GameState.sandbox_mode = false
			GameState.selected_level_id = target
			GameState.selected_level_path = str(ch.get("level_path", "res://data/waves/level_01.tres"))
			ProgressManager.active_campaign_chapter = 0
			ProgressManager.last_run_from_campaign = true
			AudioManager.play_sfx("wave_start")
			UIManager.change_scene("res://scenes/levels/level_01.tscn")
		"chapter_quiz":
			_open_quiz_modal(ch)


func _resolve_lesson_entry(full_id: String) -> Dictionary:
	var parts: PackedStringArray = full_id.split(":", false, 1)
	if parts.size() < 2:
		return {}
	var prefix: String = parts[0]
	var raw_id: String = parts[1]
	match prefix:
		"net":
			return LearningManager.get_networking_lesson(raw_id)
		"atk":
			return LearningManager.get_attack_entry(raw_id)
		"def":
			return LearningManager.get_defence_entry(raw_id)
	return {}


func _reset_modal(title_text: String) -> void:
	_clear_container(modal_body)
	_clear_container(modal_actions)
	modal_title_lbl.text = title_text
	_apply_responsive_layout()
	modal_overlay.visible = true


func _close_modal() -> void:
	AudioManager.play_sfx("ui_click")
	modal_overlay.visible = false
	_populate_chapters()


func _add_modal_label(text_str: String, color_val: Color = Color(0.92, 0.96, 1.0, 1.0), font_sz: int = 12) -> Label:
	var lbl: Label = Label.new()
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.text = text_str
	lbl.add_theme_color_override("font_color", color_val)
	lbl.add_theme_font_size_override("font_size", font_sz)
	modal_body.add_child(lbl)
	return lbl


func _add_modal_section(heading: String, body_txt: String, accent: Color, body_size: int = 12) -> void:
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UITokens.make_panel_box(
		Color("#0A1628"),
		Color(accent.r, accent.g, accent.b, 0.55),
		1, 6, 12, 10
	))
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 5)
	var h_lbl: Label = Label.new()
	h_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h_lbl.text = heading
	h_lbl.add_theme_color_override("font_color", accent)
	h_lbl.add_theme_font_size_override("font_size", 12)
	box.add_child(h_lbl)
	var b_lbl: Label = Label.new()
	b_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b_lbl.text = body_txt
	b_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0, 1.0))
	b_lbl.add_theme_font_size_override("font_size", body_size)
	box.add_child(b_lbl)
	card.add_child(box)
	modal_body.add_child(card)


func _open_lesson_modal(full_id: String) -> void:
	var entry: Dictionary = _resolve_lesson_entry(full_id)
	if entry.is_empty():
		return
	var title_txt: String = str(entry.get("name", full_id))
	_reset_modal("STAGE 1 LESSON — %s" % title_txt.to_upper())

	_add_modal_label("%s  |  Difficulty: %s" % [str(entry.get("category", "")), str(entry.get("difficulty", "Beginner"))], UITokens.NEON_CYAN, 11)

	if entry.has("diagram_type") and not str(entry.get("diagram_type", "")).is_empty():
		var diag_ps: PackedScene = load(DIAGRAM_VIEW_SCENE) as PackedScene
		if diag_ps != null:
			var dv: PanelContainer = diag_ps.instantiate() as PanelContainer
			dv.custom_minimum_size = Vector2(0, 190)
			modal_body.add_child(dv)
			dv.call("configure", str(entry.get("diagram_type", "dns")))

	var sections: Array[Array] = [
		["OVERVIEW", str(entry.get("what_it_is", entry.get("description", "")))],
		["HOW IT WORKS", str(entry.get("how_it_works", ""))],
		["WHY IT MATTERS", str(entry.get("why_important", entry.get("why_dangerous", entry.get("why_needed", ""))))],
		["PRACTICAL EXAMPLE", str(entry.get("practical_example", entry.get("real_world_example", entry.get("real_world_usage", ""))))],
		["HOW TO DETECT / DEFEND", str(entry.get("how_to_detect", entry.get("prevents_or_detects", ""))) + "\n" + str(entry.get("how_to_prevent", entry.get("configuration_guidance", "")))],
	]
	for sec: Array in sections:
		var body_str: String = str(sec[1]).strip_edges()
		if not body_str.is_empty():
			_add_modal_section(str(sec[0]), body_str, UITokens.REWARD_GOLD, 12)

	var done: bool = bool(ProgressManager.completed_lessons.get(full_id, false))
	var mark_btn: Button = Button.new()
	mark_btn.custom_minimum_size = Vector2(240, 36)
	mark_btn.theme_type_variation = &"PrimaryButton"
	mark_btn.text = "LESSON COMPLETED" if done else "MARK LESSON COMPLETE (+25 XP)"
	mark_btn.disabled = done
	mark_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("upgrade")
		ProgressManager.mark_lesson_completed(full_id)
		mark_btn.disabled = true
		mark_btn.text = "LESSON COMPLETED (+25 XP)"
		_populate_chapters()
	)
	modal_actions.add_child(mark_btn)


func _open_networking_lab_modal(ch: Dictionary) -> void:
	_reset_modal("STAGE 2 — INTERACTIVE TOPOLOGY & DNS/TCP LAB")
	_add_modal_label("Inspect all three architectural views (DNS Resolution, TCP 3-Way Handshake, and Client-Gateway-Server Topology), then verify your understanding.", UITokens.NEON_CYAN, 11)

	var diag_ps: PackedScene = load(DIAGRAM_VIEW_SCENE) as PackedScene
	var dv: PanelContainer = null
	var visited: Dictionary = {"dns": true}
	if diag_ps != null:
		dv = diag_ps.instantiate() as PanelContainer
		dv.custom_minimum_size = Vector2(0, 220)
		modal_body.add_child(dv)
		dv.call("configure", "dns")

	var tab_row: HBoxContainer = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	modal_body.add_child(tab_row)
	var status_note: Label = _add_modal_label("Inspected diagrams: DNS (1/3). Click TCP and Topology to inspect packet flows.", UITokens.REWARD_GOLD, 11)
	var done_btn: Button = Button.new()

	for d_info: Array in [["DNS Resolution", "dns"], ["TCP Handshake", "tcp"], ["Network Topology", "topology"]]:
		var btn: Button = Button.new()
		btn.text = str(d_info[0])
		btn.pressed.connect(func() -> void:
			var dtype: String = str(d_info[1])
			visited[dtype] = true
			if dv != null:
				dv.call("configure", dtype)
			status_note.text = "Inspected diagrams: %d / 3 (%s)." % [visited.size(), ", ".join(visited.keys()).to_upper()]
			if visited.size() >= 3:
				done_btn.disabled = false
				status_note.text = "All 3 network flows inspected! Click COMPLETE DIAGRAM LAB below to record Stage 2."
				status_note.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN)
		)
		tab_row.add_child(btn)

	var flag_done: bool = bool(ProgressManager.chapter_objectives.get("ch_01:investigate", false))
	done_btn.custom_minimum_size = Vector2(240, 36)
	done_btn.theme_type_variation = &"PrimaryButton"
	done_btn.text = "STAGE 2 VERIFIED" if flag_done else "COMPLETE DIAGRAM LAB (+40 XP)"
	done_btn.disabled = flag_done or visited.size() < 3
	done_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("upgrade")
		_campaign_mgr.record_stage_flag("ch_01:investigate", 40, "Completed Network Topology & DNS/TCP Lab")
		_close_modal()
	)
	modal_actions.add_child(done_btn)


func _open_malware_correlator_modal(ch: Dictionary) -> void:
	_reset_modal("STAGE 2 — MALWARE THREAT-TO-DEFENCE CORRELATION")
	_add_modal_label("Inspect each malware family below to understand how attackers compromise endpoints and which Blue Team controls break the attack chain.", UITokens.NEON_CYAN, 11)

	var mappings: Array[Dictionary] = [
		{
			"id": "worm",
			"threat": "WORM (Lateral Network Propagation)",
			"detail": "Self-replicates automatically across unsegmented ports (like SMB/445). Defence: Network Segmentation + Internal Firewall + Timely Patching.",
		},
		{
			"id": "trojan",
			"threat": "TROJAN (Disguised Backdoor Payload)",
			"detail": "Poses as trusted software to install hidden persistence. Defence: Endpoint Detection & Response (EDR) + Least Privilege + Allowlisting.",
		},
		{
			"id": "ransomware",
			"threat": "RANSOMWARE (Data Encryption & Extortion)",
			"detail": "Encrypts production servers & attempts to delete online backups. Defence: Tested Offline/Immutable Backups + EDR Behavioral Blocking.",
		},
	]
	var seen: Dictionary = {}
	var prog_lbl_local: Label = _add_modal_label("Inspected threat chains: 0 / 3", UITokens.REWARD_GOLD, 11)
	var detail_lbl: Label = _add_modal_label("Select a threat chain above to trace its defensive countermeasure.", Color(0.9, 0.95, 1.0, 1.0), 11)
	var verify_btn: Button = Button.new()

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	modal_body.add_child(row)
	modal_body.move_child(row, 1)

	for m_item: Dictionary in mappings:
		var b: Button = Button.new()
		b.text = str(m_item["threat"]).split(" ")[0]
		b.pressed.connect(func() -> void:
			seen[str(m_item["id"])] = true
			detail_lbl.text = "%s\n\n%s" % [str(m_item["threat"]), str(m_item["detail"])]
			prog_lbl_local.text = "Inspected threat chains: %d / 3" % seen.size()
			if seen.size() >= 3:
				verify_btn.disabled = false
				prog_lbl_local.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN)
		)
		row.add_child(b)

	var flag_done: bool = bool(ProgressManager.chapter_objectives.get("ch_07:investigate", false))
	verify_btn.custom_minimum_size = Vector2(250, 36)
	verify_btn.theme_type_variation = &"PrimaryButton"
	verify_btn.text = "STAGE 2 VERIFIED" if flag_done else "VERIFY MALWARE CORRELATIONS (+40 XP)"
	verify_btn.disabled = flag_done or seen.size() < 3
	verify_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("upgrade")
		_campaign_mgr.record_stage_flag("ch_07:investigate", 40, "Completed Malware-to-Defence Correlation")
		_close_modal()
	)
	modal_actions.add_child(verify_btn)


func _open_quiz_modal(ch: Dictionary) -> void:
	_quiz_questions = ch.get("quiz", []).duplicate(true)
	if _quiz_questions.is_empty():
		return
	_quiz_idx = 0
	_quiz_correct = 0
	_render_quiz_question(ch)


func _render_quiz_question(ch: Dictionary) -> void:
	var num: int = int(ch.get("chapter", 1))
	var ch_id: String = str(ch.get("id", "ch_%02d" % num))
	_reset_modal("%s (%d / %d)" % [
		"FINAL SECURITY ASSESSMENT EXAM" if num == 10 else "CHAPTER %02d ASSESSMENT QUIZ" % num,
		_quiz_idx + 1,
		_quiz_questions.size(),
	])

	if _quiz_idx >= _quiz_questions.size():
		var total_q: int = _quiz_questions.size()
		ProgressManager.record_quiz_completion(ch_id, _quiz_correct, total_q)
		var pct: int = int(round(float(_quiz_correct) / float(maxi(1, total_q)) * 100.0))
		var res_col: Color = UITokens.SUCCESS_GREEN if pct >= 60 else UITokens.WARNING_ORANGE
		_add_modal_section(
			"ASSESSMENT COMPLETE — SCORE: %d / %d (%d%%)" % [_quiz_correct, total_q, pct],
			"Your best chapter score has been recorded and synced to your career profile.",
			res_col,
			13
		)
		var finish_btn: Button = Button.new()
		finish_btn.custom_minimum_size = Vector2(220, 40)
		finish_btn.theme_type_variation = &"PrimaryButton"
		finish_btn.text = "RETURN TO CHAPTER"
		UITokens.apply_blue_button(finish_btn, true)
		finish_btn.pressed.connect(_close_modal)
		modal_actions.add_child(finish_btn)
		return

	var q: Dictionary = _quiz_questions[_quiz_idx]
	_quiz_answered = false

	# High-contrast highlighted Question Card so prompts never blend into backdrop
	var q_card: PanelContainer = PanelContainer.new()
	q_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	q_card.add_theme_stylebox_override("panel", UITokens.make_panel_box(
		UITokens.BLUE_ELEVATED,
		UITokens.BLUE_PRIMARY,
		2, 6, 16, 12
	))
	var q_vbox: VBoxContainer = VBoxContainer.new()
	q_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	q_vbox.add_theme_constant_override("separation", 6)

	var q_badge: Label = Label.new()
	q_badge.text = "QUESTION %d OF %d" % [_quiz_idx + 1, _quiz_questions.size()]
	q_badge.add_theme_color_override("font_color", UITokens.BLUE_LIGHT)
	q_badge.add_theme_font_size_override("font_size", 11)
	q_vbox.add_child(q_badge)

	var q_prompt: Label = Label.new()
	q_prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	q_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	q_prompt.text = str(q.get("q", ""))
	q_prompt.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	q_prompt.add_theme_font_size_override("font_size", 15)
	q_vbox.add_child(q_prompt)
	q_card.add_child(q_vbox)
	modal_body.add_child(q_card)

	var opts: Array = q.get("opts", [])
	var correct_idx: int = int(q.get("ans", 0))
	var opt_btns: Array[Button] = []

	var fb_card: PanelContainer = PanelContainer.new()
	fb_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fb_card.add_theme_stylebox_override("panel", UITokens.make_panel_box(
		Color("#0A1628"),
		UITokens.BLUE_BORDER,
		1, 6, 14, 10
	))

	for i: int in range(opts.size()):
		var btn: Button = Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.custom_minimum_size = Vector2(0, 48)
		btn.add_theme_font_size_override("font_size", 13)
		btn.text = "%s)  %s" % [char(65 + i), str(opts[i])]
		UITokens.apply_blue_button(btn, false)
		var chosen: int = i
		btn.pressed.connect(func() -> void:
			if _quiz_answered:
				return
			_quiz_answered = true
			var is_right: bool = (chosen == correct_idx)
			ProgressManager.record_quiz_answer(is_right)
			if is_right:
				_quiz_correct += 1
				AudioManager.play_sfx("upgrade")
				_quiz_feedback_lbl.text = "CORRECT: %s" % str(q.get("explain", ""))
				_quiz_feedback_lbl.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN)
				fb_card.add_theme_stylebox_override("panel", UITokens.make_panel_box(Color("#0A1F18"), UITokens.SUCCESS_GREEN, 2, 6, 14, 10))
			else:
				AudioManager.play_sfx("error")
				_quiz_feedback_lbl.text = "INCORRECT (Correct: %s): %s" % [char(65 + correct_idx), str(q.get("explain", ""))]
				_quiz_feedback_lbl.add_theme_color_override("font_color", UITokens.THREAT_RED)
				fb_card.add_theme_stylebox_override("panel", UITokens.make_panel_box(Color("#230D15"), UITokens.THREAT_RED, 2, 6, 14, 10))
			for idx: int in range(opt_btns.size()):
				var ob: Button = opt_btns[idx]
				ob.disabled = true
				if idx == correct_idx:
					var ok_box: StyleBoxFlat = UITokens.make_panel_box(Color("#0E2D20"), UITokens.SUCCESS_GREEN, 2, 4, 12, 8)
					ob.add_theme_stylebox_override("disabled", ok_box)
					ob.add_theme_color_override("font_disabled_color", UITokens.SUCCESS_GREEN)
				elif idx == chosen and not is_right:
					var bad_box: StyleBoxFlat = UITokens.make_panel_box(Color("#2D1119"), UITokens.THREAT_RED, 2, 4, 12, 8)
					ob.add_theme_stylebox_override("disabled", bad_box)
					ob.add_theme_color_override("font_disabled_color", UITokens.THREAT_RED)
				else:
					var dim_box: StyleBoxFlat = UITokens.make_panel_box(Color("#091322"), Color("#183250"), 1, 4, 12, 8)
					ob.add_theme_stylebox_override("disabled", dim_box)
					ob.add_theme_color_override("font_disabled_color", Color(0.55, 0.65, 0.78, 0.85))
			_quiz_next_btn.disabled = false
		)
		modal_body.add_child(btn)
		opt_btns.append(btn)

	_quiz_feedback_lbl = Label.new()
	_quiz_feedback_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quiz_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quiz_feedback_lbl.text = "Select the strongest answer above."
	_quiz_feedback_lbl.add_theme_color_override("font_color", UITokens.BLUE_TEXT_MUTED)
	_quiz_feedback_lbl.add_theme_font_size_override("font_size", 12)
	fb_card.add_child(_quiz_feedback_lbl)
	modal_body.add_child(fb_card)

	_quiz_next_btn = Button.new()
	_quiz_next_btn.custom_minimum_size = Vector2(220, 40)
	_quiz_next_btn.theme_type_variation = &"PrimaryButton"
	_quiz_next_btn.disabled = true
	_quiz_next_btn.text = "FINISH QUIZ" if _quiz_idx + 1 >= _quiz_questions.size() else "NEXT QUESTION"
	UITokens.apply_blue_button(_quiz_next_btn, true)
	_quiz_next_btn.pressed.connect(func() -> void:
		_quiz_idx += 1
		_render_quiz_question(ch)
	)
	modal_actions.add_child(_quiz_next_btn)


func _on_quiz_btn_pressed() -> void:
	if _selected_chapter.is_empty():
		return
	var num: int = int(_selected_chapter.get("chapter", 1))
	if not _campaign_mgr.is_chapter_unlocked(num):
		return
	AudioManager.play_sfx("ui_click")
	_open_quiz_modal(_selected_chapter)


func _on_complete_chapter_pressed() -> void:
	if _showing_advanced:
		if _selected_adv.is_empty():
			return
		var adv_res: Dictionary = _campaign_mgr.complete_advanced_chapter(_selected_adv)
		if not bool(adv_res.get("completed", false)):
			AudioManager.play_sfx("error")
			return
		AudioManager.play_sfx("win_jingle")
		_populate_chapters()
		_open_chapter_report_modal({
			"chapter": int(_selected_adv.get("num", 1)),
			"title": "CYBER OPS: " + str(_selected_adv.get("title", "")),
			"xp_earned": int(adv_res.get("awarded_xp", 0)),
			"quiz_total": 0,
			"what_you_learned": str(_selected_adv.get("brief", "")),
			"recommended_next": "Continue Cyber Operations or challenge Endless Defence Mode.",
		})
		return
	if _selected_chapter.is_empty():
		return
	var res: Dictionary = _campaign_mgr.complete_chapter_if_ready(_selected_chapter)
	if not bool(res.get("completed", false)):
		AudioManager.play_sfx("error")
		return
	AudioManager.play_sfx("win_jingle")
	_populate_chapters()
	var rep: Dictionary = res.get("report", {})
	if bool(rep.get("is_final", false)):
		_open_final_assessment_modal(rep.get("final_assessment", {}))
	else:
		_open_chapter_report_modal(rep)


func _populate_advanced_chapters() -> void:
	if path_hdr_lbl != null:
		path_hdr_lbl.text = "CYBER OPERATIONS: ADVANCED MISSIONS"
	var advs: Array[Dictionary] = _campaign_mgr.get_advanced_chapters()
	var unlocked: bool = _campaign_mgr.is_advanced_campaign_unlocked()
	var cleared_c: int = ProgressManager.completed_adv_chapters.size()
	progress_lbl.text = "CYBER OPS: %d / %d  |  %s" % [cleared_c, advs.size(), "ACTIVE" if unlocked else "LOCKED"]
	if chapter_bar != null and chapter_bar.has_method("configure"):
		chapter_bar.call("configure", "CYBER OPERATIONS PROGRESS (%d / %d)" % [cleared_c, advs.size()], cleared_c, maxi(1, advs.size()), UITokens.THREAT_RED)

	var first_adv: Dictionary = {}
	for adv: Dictionary in advs:
		var num: int = int(adv.get("num", 1))
		var st: Dictionary = _campaign_mgr.get_advanced_chapter_status(adv)
		var cleared: bool = bool(st.get("completed", false))
		_chapter_states.append({"chapter": num, "unlocked": unlocked, "cleared": cleared, "current": unlocked and not cleared})
		var card: PanelContainer = MISSION_CARD_SCENE.instantiate() as PanelContainer
		chapter_list.add_child(card)
		card.call("configure", {
			"id": str(adv["id"]),
			"title": "OPS %02d: %s" % [num, str(adv["title"])],
			"meta": "Advanced · +%d XP (%d/3)" % [int(adv.get("xp_reward", 240)), int(st.get("done_count", 0))],
			"desc": "",
			"locked": not unlocked,
			"completed": cleared,
			"accent": UITokens.SUCCESS_GREEN if cleared else UITokens.THREAT_RED,
		})
		card.connect("selected", func(aid: String) -> void:
			for a2: Dictionary in advs:
				if str(a2["id"]) == aid:
					_select_advanced_chapter(a2)
					break
		)
		_chapter_cards[num] = card
		if first_adv.is_empty():
			first_adv = adv

	if not first_adv.is_empty():
		_select_advanced_chapter(first_adv)
	call_deferred("_sync_rail_height")


func _select_advanced_chapter(adv: Dictionary) -> void:
	_selected_adv = adv
	var num: int = int(adv.get("num", 1))
	for k: int in _chapter_cards.keys():
		(_chapter_cards[k] as PanelContainer).call("set_selected", k == num)
	path_rail.queue_redraw()

	var st: Dictionary = _campaign_mgr.get_advanced_chapter_status(adv)
	var unlocked: bool = bool(st.get("unlocked", false))
	var cleared: bool = bool(st.get("completed", false))
	var all_done: bool = bool(st.get("all_done", false))

	ch_title_lbl.text = "CYBER OPS %02d — %s" % [num, str(adv.get("title", "")).to_upper()]
	ch_meta_lbl.text = "POST-CAMPAIGN OPERATION  |  REWARD: +%d XP & +2 RP  |  PROGRESS: %d/3" % [
		int(adv.get("xp_reward", 240)), int(st.get("done_count", 0))
	]
	ch_briefing_lbl.text = str(adv.get("brief", ""))
	quiz_btn.visible = false
	final_report_btn.visible = false

	_populate_stage1({"stage1_lessons": [str(adv.get("lesson_id", ""))]}, unlocked)
	var adv_lab: String = str(adv.get("lab_id", ""))
	var s2_act: Dictionary = {"type": "practical_lab", "target": adv_lab, "label": "Run Practical Lab: %s" % adv_lab} if not adv_lab.is_empty() else {"type": "networking_lab", "target": "networking", "label": "Inspect DNS & Topology Security Flows"}
	_populate_stage_action(stage2_vbox, "STAGE 2 — PRACTICAL INVESTIGATION", s2_act, {"chapter": 1}, unlocked)
	var d_map: String = str(adv.get("defence_map", ""))
	var s3_act: Dictionary = {"type": "defence_map", "target": d_map, "label": "Defend battlefield: %s" % d_map} if not d_map.is_empty() else {"type": "practical_lab", "target": str(adv.get("lab_id", "lab_ir")), "label": "Complete Practical Lab: %s" % str(adv.get("lab_id", ""))}
	_populate_stage_action(stage3_vbox, "STAGE 3 — LAB / DEFENCE", s3_act, {"chapter": 0, "level_path": "res://data/waves/level_02.tres" if d_map == "data_center" else ("res://data/waves/level_03.tres" if d_map == "cyber_city" else "res://data/waves/level_01.tres")}, unlocked)

	_clear_container(obj_vbox)
	for row_info: Array in [
		["Understand Concept Lesson", bool(st.get("lesson_done", false))],
		["Investigate Practical Lab / Flow", bool(st.get("lab_done", false))],
		["Defend / Complete Operation Stage", bool(st.get("defence_done", false))],
	]:
		var ol: Label = Label.new()
		ol.text = "%s  %s" % ["[OK]" if bool(row_info[1]) else "[  ]", str(row_info[0])]
		ol.add_theme_font_size_override("font_size", 10)
		ol.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN if bool(row_info[1]) else Color(0.86, 0.92, 1.0, 1.0))
		obj_vbox.add_child(ol)

	if not unlocked:
		ch_status_lbl.text = "LOCKED — Complete Original Campaign Chapter 10 to unlock Cyber Operations."
		ch_status_lbl.add_theme_color_override("font_color", UITokens.WARNING_ORANGE)
		complete_btn.disabled = true
		complete_btn.text = "COMPLETE CH 10 FIRST"
	elif cleared:
		ch_status_lbl.text = "OPERATION CLEARED — Rewards claimed!"
		ch_status_lbl.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN)
		complete_btn.disabled = false
		complete_btn.text = "VIEW REPORT"
	elif all_done:
		ch_status_lbl.text = "ALL 3 STAGES COMPLETE — Claim +%d XP & +2 RP!" % int(adv.get("xp_reward", 240))
		ch_status_lbl.add_theme_color_override("font_color", UITokens.REWARD_GOLD)
		complete_btn.disabled = false
		complete_btn.text = "COMPLETE OPS (+%d XP)" % int(adv.get("xp_reward", 240))
	else:
		ch_status_lbl.text = "IN PROGRESS — Finish Lesson, Investigation & Lab/Defence (%d/3)." % int(st.get("done_count", 0))
		ch_status_lbl.add_theme_color_override("font_color", UITokens.NEON_CYAN)
		complete_btn.disabled = true
		complete_btn.text = "COMPLETE OPS (%d/3)" % int(st.get("done_count", 0))


func _on_final_report_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	var final_rep: Dictionary = _campaign_mgr.build_final_assessment_report()
	_open_final_assessment_modal(final_rep)


func _open_chapter_report_modal(rep: Dictionary) -> void:
	var ch_num: int = int(rep.get("chapter", 1))
	_reset_modal("CHAPTER %02d COMPLETION REPORT" % ch_num)
	_add_modal_label(str(rep.get("title", "")).to_upper(), UITokens.NEON_PURPLE, 14)

	var xp_earned: int = int(rep.get("xp_earned", 0))
	var xp_txt: String = "+%d XP AWARDED" % xp_earned if xp_earned > 0 else "ALREADY CLAIMED (REPLAY)"
	var q_tot: int = int(rep.get("quiz_total", 0))
	var q_txt: String = "  |  QUIZ BEST: %d / %d" % [int(rep.get("quiz_score", 0)), q_tot] if q_tot > 0 else ""
	_add_modal_label("CAREER REWARD: %s%s" % [xp_txt, q_txt], UITokens.REWARD_GOLD, 12)

	_add_modal_section("WHAT YOU LEARNED", str(rep.get("what_you_learned", "")), UITokens.NEON_CYAN, 12)
	_add_modal_section("RECOMMENDED NEXT STEP", str(rep.get("recommended_next", "")), UITokens.SUCCESS_GREEN, 12)

	var ok_btn: Button = Button.new()
	ok_btn.custom_minimum_size = Vector2(200, 36)
	ok_btn.theme_type_variation = &"PrimaryButton"
	ok_btn.text = "CONTINUE CAMPAIGN"
	ok_btn.pressed.connect(_close_modal)
	modal_actions.add_child(ok_btn)


func _open_final_assessment_modal(report: Dictionary) -> void:
	if report.is_empty():
		report = _campaign_mgr.build_final_assessment_report()
	_reset_modal("FINAL SECURITY ASSESSMENT REPORT")

	_add_modal_label(
		"CAREER STANDING: LEVEL %d — %s  (%d XP)" % [
			int(report.get("level", 1)),
			str(report.get("rank_title", "Cyber Beginner")).to_upper(),
			int(report.get("total_xp", 0)),
		],
		UITokens.REWARD_GOLD,
		13
	)
	_add_modal_label(
		"OVERALL ASSESSMENT SCORE: %d%%  |  FINAL EXAM: %d / %d" % [
			int(report.get("overall_score", 0)),
			int(report.get("exam_score", 0)),
			int(report.get("exam_total", 8)),
		],
		UITokens.NEON_CYAN,
		12
	)

	_add_modal_label("DOMAIN PERFORMANCE BREAKDOWN", UITokens.NEON_PURPLE, 11)
	var domains: Array[Array] = [
		["Networking Fundamentals", int(report.get("networking_pct", 0))],
		["Threat Analysis Knowledge", int(report.get("attack_pct", 0))],
		["Defence Architecture", int(report.get("defence_pct", 0))],
		["Hands-On Practical Labs", int(report.get("labs_pct", 0))],
		["Knowledge Quiz Accuracy", int(report.get("quiz_pct", 0))],
		["Incident Response & Containment", int(report.get("ir_pct", 0))],
	]
	for d: Array in domains:
		var pct_val: int = int(d[1])
		var col: Color = UITokens.SUCCESS_GREEN if pct_val >= 75 else (UITokens.NEON_CYAN if pct_val >= 50 else UITokens.WARNING_ORANGE)
		_add_modal_label("  •  %s: %d%%" % [str(d[0]), pct_val], col, 11)

	var weak: Array = report.get("weak_areas", [])
	_add_modal_label("WEAK AREAS & RECOMMENDED REVIEW", UITokens.THREAT_RED if not weak.is_empty() else UITokens.SUCCESS_GREEN, 11)
	if weak.is_empty():
		_add_modal_label("  •  No critical weak domains identified (<50%).", UITokens.SUCCESS_GREEN, 11)
	else:
		for w: Variant in weak:
			_add_modal_label("  •  %s" % str(w), UITokens.WARNING_ORANGE, 11)

	var recs: Array = report.get("recommendations", [])
	for r: Variant in recs:
		_add_modal_label("  ->  %s" % str(r), Color(0.88, 0.94, 1.0, 1.0), 11)

	_add_modal_label(str(report.get("certification_note", CampaignManager.CERTIFICATION_DISCLAIMER)), UITokens.MUTED_TEXT, 10)

	var ok_btn: Button = Button.new()
	ok_btn.custom_minimum_size = Vector2(200, 36)
	ok_btn.theme_type_variation = &"PrimaryButton"
	ok_btn.text = "CLOSE REPORT"
	ok_btn.pressed.connect(_close_modal)
	modal_actions.add_child(ok_btn)


func _on_profile_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	UIManager.push_modal(PROFILE_SCENE)


func on_cancel_pressed() -> void:
	if modal_overlay.visible:
		_close_modal()
		return
	_on_back_pressed()


func _on_back_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	ProgressManager.active_campaign_chapter = 0
	ProgressManager.last_run_from_campaign = false
	UIManager.change_scene("res://scenes/ui/screens/main_menu.tscn")
