class_name ThreatReportScreen
extends Control

signal closed

@onready var incident_label: Label = $Center/Panel/VBox/IncidentLabel
@onready var sprite_rect: TextureRect = $Center/Panel/VBox/BodyRow/SpriteBox/SpriteRect
@onready var name_label: Label = $Center/Panel/VBox/BodyRow/Details/NameLabel
@onready var type_label: Label = $Center/Panel/VBox/BodyRow/Details/TypeLabel
@onready var does_label: Label = $Center/Panel/VBox/DoesLabel
@onready var real_label: Label = $Center/Panel/VBox/RealLabel
@onready var counter_icon: TextureRect = $Center/Panel/VBox/CounterRow/CounterIcon
@onready var counter_label: Label = $Center/Panel/VBox/CounterRow/CounterLabel
@onready var bypass_label: Label = $Center/Panel/VBox/BypassLabel
@onready var wave_stats_label: Label = $Center/Panel/VBox/WaveStatsLabel
@onready var learned_label: Label = $Center/Panel/VBox/LearnedLabel
@onready var continue_btn: Button = $Center/Panel/VBox/ContinueBtn

var _micro_box: PanelContainer = null
var _micro_answered: bool = false


func setup(data: Dictionary) -> void:
	var enemy_id: String = str(data.get("enemy_id", "phishing_bait"))
	var wave_num: int = int(data.get("wave_number", 1))
	var total_waves: int = int(data.get("total_waves", 10))

	var enemies_dict: Dictionary = GameState.codex_data.get("enemies", {})
	var entry: Dictionary = enemies_dict.get(enemy_id, {})
	var ed: EnemyData = GameState.get_enemy_data(enemy_id)

	if incident_label != null:
		incident_label.text = "INC-%04d · WAVE %d/%d COMPLETE" % [wave_num, wave_num, total_waves]
	if sprite_rect != null and ed != null:
		sprite_rect.texture = ed.icon_texture
	if name_label != null:
		name_label.text = str(entry.get("name", ed.display_name if ed != null else enemy_id))
	if type_label != null:
		type_label.text = "ATTACK TYPE: %s" % str(entry.get("attack_type", "Cyber Threat")).to_upper()
	if does_label != null:
		does_label.text = "WHAT IT DOES: %s" % str(entry.get("what_it_does", ""))
	if real_label != null:
		real_label.text = "REAL LIFE: %s %s" % [str(entry.get("real_world", "")), str(entry.get("defense_tip", ""))]

	var counter_id: String = str(entry.get("best_counter_id", "packet_filter"))
	var counter_td: TowerData = GameState.get_tower_data(counter_id)
	if counter_icon != null and counter_td != null:
		counter_icon.texture = counter_td.icon_texture
	if counter_label != null:
		var stop_txt: String = ed.stopped_by_summary if (ed != null and not ed.stopped_by_summary.is_empty()) else str(entry.get("best_counter_name", "Packet Filter"))
		counter_label.text = "PREVENTED BY: %s" % stop_txt
	if bypass_label != null:
		var risk_txt: String = ed.bypassed_summary if (ed != null and not ed.bypassed_summary.is_empty()) else ""
		bypass_label.visible = not risk_txt.is_empty()
		bypass_label.text = "BYPASSES / RISK: %s" % risk_txt

	var snap: Dictionary = GameState.get_wave_telemetry_snapshot()
	var r_str: String = _join_items(snap.get("routes", []), ", ").to_upper()
	if r_str.is_empty():
		r_str = "NORTH"
	var t_str: String = _join_items(snap.get("towers", []), ", ")
	if t_str.is_empty():
		t_str = "None yet"
	if wave_stats_label != null:
		wave_stats_label.text = "ROUTES: %s  |  SPAWNED: %d  |  DEFEATED: %d  |  LEAKED: %d (-%d%%)  |  UPGRADES: %d\nTOWERS: %s" % [
			r_str,
			int(snap.get("spawned", 0)),
			int(snap.get("killed", 0)),
			int(snap.get("leaked", 0)),
			int(snap.get("integrity_damage", 0)),
			int(snap.get("upgrades", 0)),
			t_str
		]
		wave_stats_label.add_theme_color_override("font_color", UITokens.BLUE_LIGHT)
	var glm: Node = get_node_or_null("/root/GameplayLearningManager")
	var debrief: Dictionary = glm.call("build_defence_wave_debrief", snap, enemy_id) as Dictionary if glm != null else {}
	if learned_label != null:
		if not debrief.is_empty():
			learned_label.text = "EFFECTIVE: %s\nWEAKNESSES: %s\nCONCEPTS LEARNED: %s\nPRACTICAL TAKEAWAY: %s" % [
				str(debrief.get("effective", "")),
				str(debrief.get("weaknesses", "")),
				str(debrief.get("concepts_learned", "")),
				str(debrief.get("takeaway", ""))
			]
		else:
			learned_label.text = "WHAT YOU LEARNED: %s %s" % [
				str(snap.get("debrief", "")),
				str(entry.get("defense_tip", ""))
			]
	_build_micro_question(debrief.get("micro_question", {}) as Dictionary)


func _ready() -> void:
	var pnl: PanelContainer = get_node_or_null("Center/Panel") as PanelContainer
	if pnl != null:
		pnl.add_theme_stylebox_override("panel", UITokens.make_panel_box(UITokens.BLUE_SURFACE, UITokens.BLUE_PRIMARY, 2, 6, 12.0, 10.0))
		pnl.custom_minimum_size.x = 640.0
	var hdr: Label = get_node_or_null("Center/Panel/VBox/Header") as Label
	if hdr != null:
		hdr.add_theme_color_override("font_color", UITokens.BLUE_LIGHT)
	var vb: VBoxContainer = get_node_or_null("Center/Panel/VBox") as VBoxContainer
	if vb != null:
		vb.add_theme_constant_override("separation", 6)
		_wrap_middle_in_scroll(vb)
	UITokens.apply_blue_button(continue_btn, true)
	continue_btn.pressed.connect(on_cancel_pressed)
	continue_btn.grab_focus()


func _wrap_middle_in_scroll(vb: VBoxContainer) -> void:
	var middle_nodes: Array[Node] = []
	for child: Node in vb.get_children():
		if child.name in ["Header", "IncidentLabel", "ContinueBtn"]:
			continue
		middle_nodes.append(child)
	if middle_nodes.is_empty():
		return
	var scr: ScrollContainer = ScrollContainer.new()
	scr.name = "BodyScroll"
	scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scr.custom_minimum_size = Vector2(0, 320)
	scr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var inner_v: VBoxContainer = VBoxContainer.new()
	inner_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner_v.add_theme_constant_override("separation", 6)
	scr.add_child(inner_v)
	var c_idx: int = continue_btn.get_index() if continue_btn != null else vb.get_child_count()
	vb.add_child(scr)
	vb.move_child(scr, c_idx)
	for mn: Node in middle_nodes:
		vb.remove_child(mn)
		inner_v.add_child(mn)


func _build_micro_question(qdata: Dictionary) -> void:
	if _micro_box != null:
		_micro_box.queue_free()
		_micro_box = null
	if qdata.is_empty():
		return
	var vb: VBoxContainer = get_node_or_null("Center/Panel/VBox/BodyScroll/VBoxContainer") as VBoxContainer
	if vb == null:
		vb = get_node_or_null("Center/Panel/VBox") as VBoxContainer
	if vb == null:
		return
	_micro_answered = false
	_micro_box = PanelContainer.new()
	_micro_box.add_theme_stylebox_override("panel", UITokens.make_panel_box(UITokens.BLUE_ELEVATED, UITokens.BLUE_BORDER, 1, 4, 8.0, 6.0))
	var qv: VBoxContainer = VBoxContainer.new()
	qv.add_theme_constant_override("separation", 4)
	_micro_box.add_child(qv)

	var qlbl: Label = Label.new()
	qlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	qlbl.add_theme_font_size_override("font_size", 10)
	qlbl.add_theme_color_override("font_color", UITokens.BLUE_LIGHT)
	qlbl.text = "OPTIONAL DECISION CHECK: %s" % str(qdata.get("q", ""))
	qv.add_child(qlbl)

	var fb: Label = Label.new()
	fb.visible = false
	fb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fb.add_theme_font_size_override("font_size", 10)

	var opts: Array = qdata.get("opts", [])
	var ans: int = int(qdata.get("ans", 0))
	var cid: String = str(qdata.get("concept_id", "def:wave"))
	for i: int in range(opts.size()):
		var btn: Button = Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 10)
		btn.text = "%s) %s" % [char(65 + i), str(opts[i])]
		UITokens.apply_blue_button(btn, false)
		var idx_c: int = i
		btn.pressed.connect(func() -> void:
			if _micro_answered:
				return
			_micro_answered = true
			var ok: bool = (idx_c == ans)
			ProgressManager.record_concept_decision(cid, "defence", ok)
			fb.visible = true
			if ok:
				AudioManager.play_sfx("quiz_correct" if AudioManager.has_sfx("quiz_correct") else "wave_clear")
				fb.text = "CORRECT: %s" % str(qdata.get("explain", ""))
				fb.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN)
			else:
				AudioManager.play_sfx("error")
				fb.text = "NOT QUITE — %s" % str(qdata.get("explain", ""))
				fb.add_theme_color_override("font_color", UITokens.WARNING_ORANGE)
		)
		qv.add_child(btn)
	qv.add_child(fb)

	if vb.name == "VBox" and continue_btn != null:
		var c_idx: int = continue_btn.get_index()
		vb.add_child(_micro_box)
		vb.move_child(_micro_box, c_idx)
	else:
		vb.add_child(_micro_box)


func _join_items(arr: Array, sep: String) -> String:
	var out: PackedStringArray = PackedStringArray()
	for v: Variant in arr:
		out.append(str(v))
	return sep.join(out)


func on_cancel_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	UIManager.pop_modal()
	closed.emit()
