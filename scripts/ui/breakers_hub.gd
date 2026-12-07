class_name BreakersHubScreen
extends Control

## Mission Select (Chapters 1-3), Attack Encyclopedia (12 Core Concepts),
## and Chapter 1-3 Concept Quizzes for Firewall Breakers MVP.

const RED_ACCENT: Color = Color("#FF426D")
const PANEL_BG: Color = Color(0.032, 0.052, 0.11, 0.96)
const CARD_BG: Color = Color(0.055, 0.085, 0.165, 0.96)

const MISSION_PATHS: Array[String] = [
	"res://data/missions/mission_01.tres",
	"res://data/missions/mission_02.tres",
	"res://data/missions/mission_15.tres",
	"res://data/missions/mission_03.tres",
	"res://data/missions/mission_04.tres",
	"res://data/missions/mission_16.tres",
	"res://data/missions/mission_05.tres",
	"res://data/missions/mission_06.tres",
	"res://data/missions/mission_17.tres",
	"res://data/missions/mission_07.tres",
	"res://data/missions/mission_08.tres",
	"res://data/missions/mission_18.tres",
	"res://data/missions/mission_09.tres",
	"res://data/missions/mission_10.tres",
	"res://data/missions/mission_19.tres",
	"res://data/missions/mission_11.tres",
	"res://data/missions/mission_12.tres",
	"res://data/missions/mission_20.tres",
	"res://data/missions/mission_13.tres",
	"res://data/missions/mission_14.tres",
	"res://data/missions/mission_21.tres",
]

const CORE_ENCYCLOPEDIA_IDS: Array[String] = [
	"phishing",
	"ddos",
	"sql_injection",
	"worm",
	"trojan",
	"data_exfiltration",
	"reconnaissance_scanning",
	"header_spoofing",
	"network_pivoting",
	"stealth_obfuscation",
	"credential_stuffing",
	"zero_day",
]

var _missions: Array[MissionData] = []
var _encyclopedia: Array[Dictionary] = []
var _quizzes: Array[Dictionary] = []
var _challenges: Array[Dictionary] = []
var _advanced_ops: Array[Dictionary] = []

var _selected_mission_idx: int = 0
var _selected_enc_idx: int = 0
var _chapter_filter: int = 0 # 0 = ALL, 1..7 = Chapter filter
var _chapter_filter_btns: Array[Button] = []
var _difficulty_mode: String = "standard"

var _ops_panel: Control
var _chal_panel: Control
var _adv_panel: Control
var _enc_panel: Control
var _quiz_panel: Control
var _chal_box: VBoxContainer
var _adv_box: VBoxContainer

var _rank_lbl: Label
var _diff_btn: Button
var _mission_list_box: VBoxContainer
var _mission_detail_title: Label
var _mission_detail_body: RichTextLabel
var _launch_btn: Button

var _enc_list_box: VBoxContainer
var _enc_detail_title: Label
var _enc_detail_body: RichTextLabel

var _quiz_box: VBoxContainer
var _quiz_feedback_lbl: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	AttackManager.sandbox_range_mode = false
	AttackManager.active_challenge.clear()
	_load_data()
	_build_ui()
	_refresh_missions()
	_refresh_challenges()
	_refresh_advanced_ops()
	_refresh_encyclopedia()
	_refresh_quizzes()
	_switch_tab(0)


func _load_data() -> void:
	_missions.clear()
	for mp: String in MISSION_PATHS:
		var md: MissionData = ResourceLoader.load(mp) as MissionData
		if md != null:
			_missions.append(md)

	_encyclopedia.clear()
	var enc_text: String = FileAccess.get_file_as_string("res://data/attack_encyclopedia.json")
	var enc_parsed: Variant = JSON.parse_string(enc_text)
	if enc_parsed is Array:
		var by_id: Dictionary = {}
		for item: Variant in (enc_parsed as Array):
			if item is Dictionary:
				by_id[str((item as Dictionary).get("id", ""))] = item
		for cid: String in CORE_ENCYCLOPEDIA_IDS:
			if by_id.has(cid):
				_encyclopedia.append(by_id[cid] as Dictionary)

	_quizzes.clear()
	var q_text: String = FileAccess.get_file_as_string("res://data/breakers_quizzes.json")
	var q_parsed: Variant = JSON.parse_string(q_text)
	if q_parsed is Array:
		for qi: Variant in (q_parsed as Array):
			if qi is Dictionary:
				_quizzes.append(qi as Dictionary)

	_challenges.clear()
	var c_text: String = FileAccess.get_file_as_string("res://data/breakers_challenges.json")
	var c_parsed: Variant = JSON.parse_string(c_text)
	if c_parsed is Array:
		for ci: Variant in (c_parsed as Array):
			if ci is Dictionary:
				_challenges.append(ci as Dictionary)

	_advanced_ops.clear()
	var a_text: String = FileAccess.get_file_as_string("res://data/breakers_advanced_ops.json")
	var a_parsed: Variant = JSON.parse_string(a_text)
	if a_parsed is Array:
		for ai: Variant in (a_parsed as Array):
			if ai is Dictionary:
				_advanced_ops.append(ai as Dictionary)


func _make_style(border_col: Color = RED_ACCENT, bg: Color = PANEL_BG) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	return sb


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.025, 0.06, 1.0)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 12)
	margin.add_child(root_v)

	# --- Header ---
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	root_v.add_child(hdr)

	var back_btn := Button.new()
	back_btn.text = "< BACK"
	back_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		UIManager.change_scene("res://scenes/ui/screens/main_menu.tscn")
	)
	hdr.add_child(back_btn)

	var title := Label.new()
	title.text = "FIREWALL BREAKERS — RED TEAM COMMAND"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", RED_ACCENT)
	hdr.add_child(title)

	_rank_lbl = Label.new()
	_rank_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rank_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rank_lbl.add_theme_font_size_override("font_size", 13)
	_rank_lbl.add_theme_color_override("font_color", UITokens.NEON_CYAN)
	hdr.add_child(_rank_lbl)

	# --- Tabs ---
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 10)
	root_v.add_child(tab_row)

	var tab_ops := Button.new()
	tab_ops.text = "CAMPAIGN (21)"
	tab_ops.pressed.connect(func() -> void: _switch_tab(0))
	tab_row.add_child(tab_ops)

	var tab_adv := Button.new()
	tab_adv.text = "ADV OPS (8)"
	tab_adv.pressed.connect(func() -> void: _switch_tab(4))
	tab_row.add_child(tab_adv)

	var tab_chal := Button.new()
	tab_chal.text = "CHALLENGES (8)"
	tab_chal.pressed.connect(func() -> void: _switch_tab(3))
	tab_row.add_child(tab_chal)

	var tab_enc := Button.new()
	tab_enc.text = "ENCYCLOPEDIA (12)"
	tab_enc.pressed.connect(func() -> void: _switch_tab(1))
	tab_row.add_child(tab_enc)

	var tab_quiz := Button.new()
	tab_quiz.text = "QUIZZES (14)"
	tab_quiz.pressed.connect(func() -> void: _switch_tab(2))
	tab_row.add_child(tab_quiz)

	var range_btn := Button.new()
	range_btn.text = "ATTACK RANGE (SANDBOX)"
	range_btn.add_theme_color_override("font_color", UITokens.NEON_CYAN)
	range_btn.pressed.connect(_on_launch_attack_range)
	tab_row.add_child(range_btn)

	_diff_btn = Button.new()
	_diff_btn.text = "DIFFICULTY: STANDARD"
	_diff_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_diff_btn.pressed.connect(func() -> void:
		_difficulty_mode = "hardened" if _difficulty_mode == "standard" else "standard"
		_diff_btn.text = "DIFFICULTY: %s" % _difficulty_mode.to_upper()
		_diff_btn.add_theme_color_override("font_color", RED_ACCENT if _difficulty_mode == "hardened" else UITokens.SUCCESS_GREEN)
	)
	tab_row.add_child(_diff_btn)

	# --- Tab Content Stack ---
	var stack := Control.new()
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(stack)

	# Tab 0: Operations
	_ops_panel = HSplitContainer.new()
	_ops_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	stack.add_child(_ops_panel)

	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(400.0, 0.0)
	left_col.add_theme_constant_override("separation", 6)
	_ops_panel.add_child(left_col)

	var ch_filter_row := HBoxContainer.new()
	ch_filter_row.add_theme_constant_override("separation", 4)
	left_col.add_child(ch_filter_row)
	for fch: int in range(0, 8):
		var fb := Button.new()
		fb.text = "ALL" if fch == 0 else "C%d" % fch
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.add_theme_font_size_override("font_size", 11)
		var fch_copy: int = fch
		fb.pressed.connect(func() -> void:
			_chapter_filter = fch_copy
			_refresh_missions()
		)
		_chapter_filter_btns.append(fb)
		ch_filter_row.add_child(fb)

	var m_scroll := ScrollContainer.new()
	m_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(m_scroll)

	_mission_list_box = VBoxContainer.new()
	_mission_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mission_list_box.add_theme_constant_override("separation", 8)
	m_scroll.add_child(_mission_list_box)

	var m_detail := PanelContainer.new()
	m_detail.add_theme_stylebox_override("panel", _make_style(RED_ACCENT))
	m_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ops_panel.add_child(m_detail)

	var md_v := VBoxContainer.new()
	md_v.add_theme_constant_override("separation", 10)
	m_detail.add_child(md_v)

	_mission_detail_title = Label.new()
	_mission_detail_title.add_theme_font_size_override("font_size", 18)
	_mission_detail_title.add_theme_color_override("font_color", RED_ACCENT)
	md_v.add_child(_mission_detail_title)

	_mission_detail_body = RichTextLabel.new()
	_mission_detail_body.bbcode_enabled = true
	_mission_detail_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	md_v.add_child(_mission_detail_body)

	_launch_btn = Button.new()
	_launch_btn.text = "LAUNCH OPERATION"
	_launch_btn.custom_minimum_size = Vector2(0.0, 44.0)
	_launch_btn.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN)
	_launch_btn.pressed.connect(_on_launch_mission)
	md_v.add_child(_launch_btn)

	# Tab 1: Encyclopedia
	_enc_panel = HSplitContainer.new()
	_enc_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	stack.add_child(_enc_panel)

	var e_scroll := ScrollContainer.new()
	e_scroll.custom_minimum_size = Vector2(340.0, 0.0)
	_enc_panel.add_child(e_scroll)

	_enc_list_box = VBoxContainer.new()
	_enc_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_enc_list_box.add_theme_constant_override("separation", 6)
	e_scroll.add_child(_enc_list_box)

	var e_detail := PanelContainer.new()
	e_detail.add_theme_stylebox_override("panel", _make_style(UITokens.NEON_CYAN))
	e_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_enc_panel.add_child(e_detail)

	var ed_v := VBoxContainer.new()
	ed_v.add_theme_constant_override("separation", 10)
	e_detail.add_child(ed_v)

	_enc_detail_title = Label.new()
	_enc_detail_title.add_theme_font_size_override("font_size", 18)
	_enc_detail_title.add_theme_color_override("font_color", UITokens.NEON_CYAN)
	ed_v.add_child(_enc_detail_title)

	_enc_detail_body = RichTextLabel.new()
	_enc_detail_body.bbcode_enabled = true
	_enc_detail_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ed_v.add_child(_enc_detail_body)

	# Tab 2: Chapter Quizzes
	_quiz_panel = VBoxContainer.new()
	_quiz_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_quiz_panel.add_theme_constant_override("separation", 10)
	stack.add_child(_quiz_panel)

	_quiz_feedback_lbl = Label.new()
	_quiz_feedback_lbl.text = "Select the best defensive/red-team concept answer for +20 Learning XP."
	_quiz_feedback_lbl.add_theme_color_override("font_color", UITokens.NEON_CYAN)
	_quiz_panel.add_child(_quiz_feedback_lbl)

	var q_scroll := ScrollContainer.new()
	q_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_quiz_panel.add_child(q_scroll)

	_quiz_box = VBoxContainer.new()
	_quiz_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quiz_box.add_theme_constant_override("separation", 10)
	q_scroll.add_child(_quiz_box)

	# Tab 3: Challenge Mode (8 seeded scenarios)
	_chal_panel = VBoxContainer.new()
	_chal_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_chal_panel.add_theme_constant_override("separation", 10)
	stack.add_child(_chal_panel)

	var c_scroll := ScrollContainer.new()
	c_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chal_panel.add_child(c_scroll)

	_chal_box = VBoxContainer.new()
	_chal_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chal_box.add_theme_constant_override("separation", 8)
	c_scroll.add_child(_chal_box)

	# Tab 4: Advanced Operations (8 Defender-scenario replays from attacker perspective)
	_adv_panel = VBoxContainer.new()
	_adv_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_adv_panel.add_theme_constant_override("separation", 10)
	stack.add_child(_adv_panel)

	var a_scroll := ScrollContainer.new()
	a_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_adv_panel.add_child(a_scroll)

	_adv_box = VBoxContainer.new()
	_adv_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_adv_box.add_theme_constant_override("separation", 8)
	a_scroll.add_child(_adv_box)


func _switch_tab(tab_idx: int) -> void:
	_ops_panel.visible = (tab_idx == 0)
	_enc_panel.visible = (tab_idx == 1)
	_quiz_panel.visible = (tab_idx == 2)
	_chal_panel.visible = (tab_idx == 3)
	_adv_panel.visible = (tab_idx == 4)
	_refresh_header_stats()


func _refresh_advanced_ops() -> void:
	if _adv_box == null:
		return
	for ch: Node in _adv_box.get_children():
		_adv_box.remove_child(ch)
		ch.queue_free()
	for a_dict: Dictionary in _advanced_ops:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_style(UITokens.NEON_PURPLE, CARD_BG))
		_adv_box.add_child(card)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		card.add_child(h)
		var aid: String = str(a_dict.get("id", ""))
		var rec: Dictionary = ProgressManager.completed_missions.get("breakers_%s" % aid, {}) as Dictionary
		var st: int = int(rec.get("stars", 0))
		var star_str: String = " [%d★]" % st if st > 0 else ""
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.text = "%s%s (%s · %s)\n%s\n↳ %s" % [
			str(a_dict.get("title", "")),
			star_str,
			str(a_dict.get("map_id", "")).replace("_", " ").capitalize(),
			str(a_dict.get("objective", "")).to_upper(),
			str(a_dict.get("briefing", "")),
			str(a_dict.get("defender_investigation", "")),
		]
		h.add_child(lbl)
		var go_btn := Button.new()
		go_btn.text = "LAUNCH ADV OP"
		go_btn.add_theme_color_override("font_color", UITokens.NEON_PURPLE)
		var mpath: String = str(a_dict.get("mission_path", ""))
		go_btn.pressed.connect(func() -> void:
			AttackManager.sandbox_range_mode = false
			AttackManager.active_challenge.clear()
			AttackManager.selected_mission_path = mpath
			AttackManager.selected_difficulty_override = _difficulty_mode
			AudioManager.play_sfx("ui_click")
			UIManager.change_scene("res://scenes/levels/breakers_mission.tscn")
		)
		h.add_child(go_btn)


func _refresh_challenges() -> void:
	if _chal_box == null:
		return
	for ch: Node in _chal_box.get_children():
		_chal_box.remove_child(ch)
		ch.queue_free()
	for c_dict: Dictionary in _challenges:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_style(UITokens.WARNING_ORANGE, CARD_BG))
		_chal_box.add_child(card)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		card.add_child(h)
		var cleared: bool = bool(ProgressManager.challenge_records.get("breakers_%s" % str(c_dict.get("id", "")), false))
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.text = "%s%s — %s" % [str(c_dict.get("title", "")), " [CLEARED]" if cleared else "", str(c_dict.get("desc", ""))]
		h.add_child(lbl)
		var go_btn := Button.new()
		go_btn.text = "START CHALLENGE"
		go_btn.add_theme_color_override("font_color", RED_ACCENT)
		var c_copy: Dictionary = c_dict.duplicate(true)
		go_btn.pressed.connect(func() -> void:
			AttackManager.sandbox_range_mode = false
			AttackManager.active_challenge = c_copy
			AttackManager.selected_mission_path = str(c_copy.get("mission_path", "res://data/missions/mission_01.tres"))
			AttackManager.selected_difficulty_override = str(c_copy.get("difficulty", "standard"))
			AudioManager.play_sfx("ui_click")
			UIManager.change_scene("res://scenes/levels/breakers_mission.tscn")
		)
		h.add_child(go_btn)


func _on_launch_attack_range() -> void:
	var idx: int = clampi(_selected_mission_idx, 0, MISSION_PATHS.size() - 1)
	AttackManager.active_challenge.clear()
	AttackManager.sandbox_range_mode = true
	AttackManager.selected_mission_path = MISSION_PATHS[idx]
	AttackManager.selected_difficulty_override = "standard"
	AudioManager.play_sfx("ui_click")
	UIManager.change_scene("res://scenes/levels/breakers_mission.tscn")


func _refresh_header_stats() -> void:
	var earned_stars: int = 0
	for md: MissionData in _missions:
		var rec: Dictionary = ProgressManager.completed_missions.get("breakers_%s" % md.id, {}) as Dictionary
		earned_stars += int(rec.get("stars", 0))
	_rank_lbl.text = "%s  |  Attack XP: %d  |  Stars: %d / %d" % [
		ProgressManager.get_rank_title(),
		ProgressManager.attack_xp,
		earned_stars,
		_missions.size() * 3,
	]


func _refresh_missions() -> void:
	for b_idx: int in range(_chapter_filter_btns.size()):
		var f_btn: Button = _chapter_filter_btns[b_idx]
		f_btn.add_theme_color_override("font_color", UITokens.NEON_CYAN if b_idx == _chapter_filter else UITokens.MUTED_TEXT)
	for ch: Node in _mission_list_box.get_children():
		_mission_list_box.remove_child(ch)
		ch.queue_free()
	var first_visible: int = -1
	for i: int in range(_missions.size()):
		var md: MissionData = _missions[i]
		if _chapter_filter > 0 and md.chapter != _chapter_filter:
			continue
		if first_visible < 0:
			first_visible = i
		var rec: Dictionary = ProgressManager.completed_missions.get("breakers_%s" % md.id, {}) as Dictionary
		var st: int = int(rec.get("stars", 0))
		var star_str: String = " [%d★]" % st if st > 0 else " [NEW]"
		var btn := Button.new()
		btn.text = "Ch%d · %s (%s)%s" % [md.chapter, md.title, md.map_id.replace("_", " ").capitalize(), star_str]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0.0, 40.0)
		var is_sel_m: bool = (i == _selected_mission_idx)
		btn.add_theme_color_override("font_color", RED_ACCENT if is_sel_m else UITokens.BLUE_LIGHT)
		var idx_copy: int = i
		btn.pressed.connect(func() -> void:
			_selected_mission_idx = idx_copy
			_refresh_missions()
		)
		_mission_list_box.add_child(btn)
	if first_visible >= 0 and (_chapter_filter > 0 and _missions[clampi(_selected_mission_idx, 0, _missions.size() - 1)].chapter != _chapter_filter):
		_selected_mission_idx = first_visible
		_refresh_missions()
		return
	_show_mission_detail()


func _show_mission_detail() -> void:
	if _missions.is_empty():
		return
	var md: MissionData = _missions[clampi(_selected_mission_idx, 0, _missions.size() - 1)]
	_mission_detail_title.text = "CHAPTER %d — %s" % [md.chapter, md.title.to_upper()]
	_mission_detail_body.text = "[b]MAP:[/b] %s\n[b]OBJECTIVE:[/b] %s (%s)\n[b]START RESOURCES:[/b] $%d Budget · %d EP · Max %d Waves\n[b]PAR TARGETS:[/b] <= %d Waves · <= %.0f%% Detection\n\n[b]ROE SCOPE:[/b] %s\n[b]BRIEFING:[/b] %s\n[b]DEFENDER FOCUS:[/b] %s" % [
		md.map_id.replace("_", " ").capitalize(),
		md.objective_type.to_upper(),
		md.target_zone.to_upper(),
		md.starting_budget,
		md.starting_ep,
		md.wave_limit,
		md.par_waves,
		md.par_detection,
		md.roe_scope,
		md.briefing,
		md.defender_lesson,
	]


func _on_launch_mission() -> void:
	var idx: int = clampi(_selected_mission_idx, 0, MISSION_PATHS.size() - 1)
	AttackManager.sandbox_range_mode = false
	AttackManager.active_challenge.clear()
	AttackManager.selected_mission_path = MISSION_PATHS[idx]
	AttackManager.selected_difficulty_override = _difficulty_mode
	AudioManager.play_sfx("ui_click")
	UIManager.change_scene("res://scenes/levels/breakers_mission.tscn")


func _refresh_encyclopedia() -> void:
	for ch: Node in _enc_list_box.get_children():
		_enc_list_box.remove_child(ch)
		ch.queue_free()
	for i: int in range(_encyclopedia.size()):
		var entry: Dictionary = _encyclopedia[i]
		var btn := Button.new()
		btn.text = "%d. %s" % [i + 1, str(entry.get("name", entry.get("id", "")))]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var idx_copy: int = i
		btn.pressed.connect(func() -> void:
			_selected_enc_idx = idx_copy
			_show_enc_detail()
		)
		_enc_list_box.add_child(btn)
	_show_enc_detail()


func _show_enc_detail() -> void:
	if _encyclopedia.is_empty():
		return
	var e: Dictionary = _encyclopedia[clampi(_selected_enc_idx, 0, _encyclopedia.size() - 1)]
	_enc_detail_title.text = "%s (%s)" % [str(e.get("name", "")).to_upper(), str(e.get("category", ""))]
	var ctrls: Array = e.get("controls", []) as Array
	var q_raw: Variant = e.get("quiz", {})
	var q_dict: Dictionary = {}
	if q_raw is Array and not (q_raw as Array).is_empty():
		q_dict = (q_raw as Array)[0] as Dictionary
	elif q_raw is Dictionary:
		q_dict = q_raw as Dictionary
	var q_txt: String = str(q_dict.get("q", ""))
	_enc_detail_body.text = "[b]CONCEPT:[/b] %s\n\n[b]WHY IT WORKS (HIGH LEVEL):[/b] %s\n\n[b]DEFENDER VIEW:[/b] %s\n\n[b]EFFECTIVE CONTROLS:[/b] %s\n\n[b]AUTHORIZED SAFE PRACTICE:[/b] %s\n\n[b]QUICK CHECK:[/b] %s" % [
		str(e.get("concept", e.get("what_it_is", ""))),
		str(e.get("why_it_works", e.get("how_it_works", ""))),
		str(e.get("defender_view", e.get("how_to_prevent", ""))),
		", ".join(ctrls),
		str(e.get("safe_practice", "Authorized lab simulation only.")),
		q_txt,
	]


func _refresh_quizzes() -> void:
	for ch: Node in _quiz_box.get_children():
		_quiz_box.remove_child(ch)
		ch.queue_free()
	for i: int in range(_quizzes.size()):
		var q: Dictionary = _quizzes[i]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_style(Color(0.3, 0.65, 1.0, 0.55), CARD_BG))
		_quiz_box.add_child(card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		card.add_child(v)

		var q_lbl := Label.new()
		q_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		q_lbl.text = "Ch%d · %s: %s" % [int(q.get("chapter", 1)), str(q.get("topic", "")), str(q.get("q", ""))]
		v.add_child(q_lbl)

		var opts: Array = q.get("opts", []) as Array
		var ans_idx: int = int(q.get("ans", 0))
		var explain: String = str(q.get("explain", ""))
		var q_num: int = i
		for oi: int in range(opts.size()):
			var ob := Button.new()
			ob.text = str(opts[oi])
			ob.alignment = HORIZONTAL_ALIGNMENT_LEFT
			var oi_copy: int = oi
			ob.pressed.connect(func() -> void:
				if oi_copy == ans_idx:
					var xp_added: int = ProgressManager.award_objective_xp("breakers_q_%d" % q_num, 20)
					_refresh_header_stats()
					_quiz_feedback_lbl.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN)
					_quiz_feedback_lbl.text = "CORRECT%s — %s" % [" (+%d Learn XP)" % xp_added if xp_added > 0 else "", explain]
					AudioManager.play_sfx("quiz_correct" if AudioManager.has_sfx("quiz_correct") else "ui_click")
				else:
					_quiz_feedback_lbl.add_theme_color_override("font_color", RED_ACCENT)
					_quiz_feedback_lbl.text = "Not quite — hint: %s" % explain
					AudioManager.play_sfx("error")
			)
			v.add_child(ob)
