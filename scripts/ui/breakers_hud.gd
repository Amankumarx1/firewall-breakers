class_name BreakersHUD
extends Control

## Red-Team HUD, ROE Briefing Card, Recon/Loadout Dock, Ability Bar,
## and Defender's Playbook Debrief UI for Firewall Breakers.

const RED_ACCENT: Color = Color("#FF426D")
const PANEL_BG: Color = Color(0.035, 0.055, 0.115, 0.94)
const CARD_BG: Color = Color(0.055, 0.085, 0.165, 0.96)

var controller: BreakersMissionController = null
var mission: MissionData = null

var _top_bar: PanelContainer
var _mission_lbl: Label
var _wave_lbl: Label
var _budget_lbl: Label
var _ep_lbl: Label
var _det_bar: ProgressBar
var _det_lbl: Label
var _det_fill_sb: StyleBoxFlat
var _obj_bar: ProgressBar
var _obj_lbl: Label
var _speed_btn: Button
var _exit_btn: Button
var _feed_lbl: Label

var _bottom_dock: PanelContainer
var _mode_hint_lbl: Label
var _route_btns: Dictionary = {}
var _unit_btns: Dictionary = {}
var _ability_btns: Dictionary = {}
var _core_unit_ids: Array[String] = ["phishing_bait", "ddos_swarm", "sql_injection", "worm", "trojan", "data_exfiltrator"]
var _specialist_page: bool = false
var _deck_page_btn: Button
var _range_bar: HBoxContainer
var _queue_lbl: Label
var _undo_btn: Button
var _launch_btn: Button

var _roe_overlay: ColorRect
var _roe_title: Label
var _roe_body: RichTextLabel
var _roe_accept_btn: Button

var _debrief_overlay: ColorRect
var _debrief_title: Label
var _debrief_summary: Label
var _playbook_box: VBoxContainer
var _debrief_lesson: Label
var _replay_btn: Button
var _next_btn: Button
var _menu_btn: Button

var _feed_lines: Array[String] = []
var _last_hud_refresh: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	Events.budget_changed.connect(_on_hud_value_event)
	Events.exploit_points_changed.connect(_on_hud_value_event)
	Events.detection_changed.connect(_on_detection_event)
	Events.objective_changed.connect(_on_objective_event)
	Events.soc_log_emitted.connect(_on_soc_log)
	Events.toast_requested.connect(_on_toast)


func _exit_tree() -> void:
	if Events.budget_changed.is_connected(_on_hud_value_event):
		Events.budget_changed.disconnect(_on_hud_value_event)
	if Events.exploit_points_changed.is_connected(_on_hud_value_event):
		Events.exploit_points_changed.disconnect(_on_hud_value_event)
	if Events.detection_changed.is_connected(_on_detection_event):
		Events.detection_changed.disconnect(_on_detection_event)
	if Events.objective_changed.is_connected(_on_objective_event):
		Events.objective_changed.disconnect(_on_objective_event)
	if Events.soc_log_emitted.is_connected(_on_soc_log):
		Events.soc_log_emitted.disconnect(_on_soc_log)
	if Events.toast_requested.is_connected(_on_toast):
		Events.toast_requested.disconnect(_on_toast)


func _on_hud_value_event(_a: int, _b: int) -> void:
	refresh_view()


func _on_detection_event(_v: float, _m: float, _d: float) -> void:
	refresh_view()


func _on_objective_event(_v: float, _m: float) -> void:
	refresh_view()


func bind_mission(p_ctrl: BreakersMissionController, p_mission: MissionData) -> void:
	controller = p_ctrl
	mission = p_mission
	if mission != null:
		var mode_tag: String = ""
		if AttackManager.sandbox_range_mode:
			mode_tag = " [ATTACK RANGE]"
		elif not AttackManager.active_challenge.is_empty():
			mode_tag = " [CHALLENGE]"
		elif GameState.hardened_mode:
			mode_tag = " [HARDENED]"
		_mission_lbl.text = "CH %d · %s%s" % [mission.chapter, mission.title.to_upper(), mode_tag]
		_roe_title.text = "RULES OF ENGAGEMENT — %s" % mission.title.to_upper()
		_roe_body.text = "[b]SCOPE:[/b] %s\n\n[b]AUTHORIZATION:[/b] %s\n\n[b]OUT OF BOUNDS:[/b] %s\n\n[b]MISSION BRIEFING:[/b] %s" % [
			mission.roe_scope,
			mission.roe_authorization,
			mission.roe_out_of_bounds,
			mission.briefing,
		]
	refresh_view()


func on_stage_changed(new_stage: int, extra: Dictionary = {}) -> void:
	_roe_overlay.visible = (new_stage == BreakersMissionController.MissionStage.ROE)
	_debrief_overlay.visible = (new_stage == BreakersMissionController.MissionStage.DEBRIEF)
	_bottom_dock.visible = (new_stage != BreakersMissionController.MissionStage.DEBRIEF)
	if new_stage == BreakersMissionController.MissionStage.DEBRIEF:
		_populate_debrief(extra)
	refresh_view()


func _process(delta: float) -> void:
	_last_hud_refresh += delta
	if _last_hud_refresh >= 0.12:
		_last_hud_refresh = 0.0
		if _speed_btn != null and controller != null:
			_speed_btn.text = "2x SPEED" if controller._speed_mult > 1.5 else "1x SPEED"
		_refresh_dynamic_bars()


func queue_deck_slot(slot_idx: int) -> void:
	var vis_ids: Array[String] = []
	for uid_k: Variant in _unit_btns.keys():
		var uid_s: String = str(uid_k)
		var is_core: bool = _core_unit_ids.has(uid_s)
		if (is_core and not _specialist_page) or (not is_core and _specialist_page):
			vis_ids.append(uid_s)
	if slot_idx >= 0 and slot_idx < vis_ids.size():
		var res: Dictionary = AttackManager.queue_unit_for_wave(vis_ids[slot_idx], AttackManager.selected_route_id)
		if not bool(res.get("ok", false)):
			Events.toast_requested.emit(str(res.get("msg", "Unavailable")), true)
		else:
			AudioManager.play_sfx("ui_click")
		refresh_view()


func _refresh_dynamic_bars() -> void:
	if not AttackManager.is_active:
		return
	var det: float = DetectionManager.detection
	_det_bar.value = det
	var state_str: String = DetectionManager.get_alert_state().to_upper()
	_det_lbl.text = "DETECTION: %.0f%% [%s]" % [det, state_str]
	var det_col: Color = RED_ACCENT if det >= 70.0 else (UITokens.WARNING_ORANGE if det >= 40.0 else UITokens.NEON_CYAN)
	_det_lbl.add_theme_color_override("font_color", det_col)
	if _det_fill_sb != null:
		_det_fill_sb.bg_color = det_col
	var obj: float = AttackManager.objective_progress
	_obj_bar.value = obj
	_obj_lbl.text = "OBJECTIVE: %.0f%%" % obj

	var banned: Array = AttackManager.active_challenge.get("banned_abilities", []) as Array if not AttackManager.active_challenge.is_empty() else []
	for aid: Variant in _ability_btns.keys():
		var aid_s: String = str(aid)
		var btn: Button = _ability_btns[aid] as Button
		var ab: AbilityData = GameState.get_ability_data(aid_s)
		var cd: float = AttackManager.get_cooldown_remaining(aid_s)
		var key_map: Dictionary = {"scan": "Q", "spoof": "W", "pivot": "E", "obfuscate": "R", "exfil": "T"}
		var k_tag: String = "[%s] " % str(key_map.get(aid_s, ""))
		var base_txt: String = "%s%s (%d EP)" % [k_tag, ab.display_name.to_upper() if ab != null else aid_s.to_upper(), ab.ep_cost if ab != null else 1]
		if banned.has(aid_s):
			btn.text = "%s · LOCKED" % [k_tag + (ab.display_name.to_upper() if ab != null else aid_s.to_upper())]
			btn.disabled = true
		elif cd > 0.05:
			btn.text = "%s · %.0fs" % [base_txt, ceilf(cd)]
			btn.disabled = true
		else:
			btn.text = "%s%s" % [base_txt, " [ARMED]" if AttackManager.selected_ability_id == aid_s else ""]
			btn.disabled = (ab != null and AttackManager.exploit_points < ab.ep_cost and not AttackManager.sandbox_range_mode) or AttackManager.mission_finished


func refresh_view() -> void:
	if _budget_lbl == null:
		return
	var max_w: int = mission.wave_limit if mission != null else 4
	_wave_lbl.text = "WAVE %d / %d" % [AttackManager.waves_launched, max_w]
	_budget_lbl.text = "BUDGET: $%d" % AttackManager.budget
	_ep_lbl.text = "EP: %d" % AttackManager.exploit_points

	var forced_gw: String = str(AttackManager.active_challenge.get("single_gateway", "")) if not AttackManager.active_challenge.is_empty() else ""
	for rid: Variant in _route_btns.keys():
		var rb: Button = _route_btns[rid] as Button
		var rid_str: String = str(rid)
		var is_sel: bool = (AttackManager.selected_route_id == rid_str)
		var gw_locked: bool = (not forced_gw.is_empty() and rid_str != forced_gw)
		rb.disabled = gw_locked
		rb.modulate = Color(0.45, 0.45, 0.55, 0.5) if gw_locked else (Color(1.0, 1.0, 1.0, 1.0) if is_sel else Color(0.65, 0.72, 0.85, 0.9))

	var q: Array[Dictionary] = AttackManager.get_queued_entries()
	if q.is_empty():
		_queue_lbl.text = "Queue: Empty — pick a gateway & unit"
		_launch_btn.text = "LAUNCH WAVE"
	else:
		var counts: Dictionary = {}
		for e: Dictionary in q:
			var k: String = "%s@%s" % [str(e["unit_id"]), str(e["route_id"]).left(1).to_upper()]
			counts[k] = int(counts.get(k, 0)) + 1
		var parts: Array[String] = []
		for kv: Variant in counts.keys():
			parts.append("%sx%d" % [str(kv), int(counts[kv])])
		_queue_lbl.text = "Queue ($%d): %s" % [AttackManager.get_queued_cost(), ", ".join(parts)]
		_launch_btn.text = "LAUNCH WAVE (%d)" % q.size()

	var can_loadout: bool = (controller != null and controller.stage == BreakersMissionController.MissionStage.RECON_LOADOUT)
	_undo_btn.disabled = (not can_loadout or q.is_empty())
	_launch_btn.disabled = (not can_loadout or q.is_empty())
	for uid_k: Variant in _unit_btns.keys():
		var uid_s: String = str(uid_k)
		var ub: Button = _unit_btns[uid_k] as Button
		var is_core: bool = _core_unit_ids.has(uid_s)
		ub.visible = (is_core and not _specialist_page) or (not is_core and _specialist_page)
		ub.disabled = not can_loadout
	if _deck_page_btn != null:
		_deck_page_btn.text = "SPECIALIST (6)" if _specialist_page else "CORE UNITS (6)"
	if _range_bar != null:
		_range_bar.visible = AttackManager.sandbox_range_mode

	if controller != null:
		if not controller.sandbox_place_tower_id.is_empty():
			_mode_hint_lbl.text = "RANGE PLACEMENT [%s]: Click buildable tile on map (click CLEAR BRUSH to stop)" % controller.sandbox_place_tower_id.to_upper()
		elif not AttackManager.selected_ability_id.is_empty():
			_mode_hint_lbl.text = "ARMED [%s]: Click target on battlefield (Right-click cancels)" % AttackManager.selected_ability_id.to_upper()
		elif controller.selected_unit != null and is_instance_valid(controller.selected_unit) and controller.selected_unit.data != null:
			_mode_hint_lbl.text = "SELECTED UNIT: %s (%s) — click SPOOF / PIVOT / EXFIL" % [controller.selected_unit.data.display_name, controller.selected_unit.route_id.to_upper()]
		elif can_loadout:
			_mode_hint_lbl.text = "RECON & LOADOUT: SCAN for controls, build queue, or Launch Wave"
		else:
			_mode_hint_lbl.text = "EXECUTION: Click a moving unit to target SPOOF, PIVOT, or EXFIL"
	if _speed_btn != null and controller != null:
		_speed_btn.text = "2x SPEED" if controller._speed_mult > 1.5 else "1x SPEED"
	_refresh_dynamic_bars()


func _make_panel_style(border_col: Color = RED_ACCENT) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL_BG
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb


func _build_ui() -> void:
	# --- Top HUD Bar ---
	_top_bar = PanelContainer.new()
	_top_bar.add_theme_stylebox_override("panel", _make_panel_style(Color(1.0, 0.26, 0.43, 0.75)))
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.offset_left = 12.0
	_top_bar.offset_right = -12.0
	_top_bar.offset_top = 8.0
	_top_bar.offset_bottom = 66.0
	add_child(_top_bar)

	var top_h := HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 14)
	_top_bar.add_child(top_h)

	_mission_lbl = Label.new()
	_mission_lbl.text = "FIREWALL BREAKERS"
	_mission_lbl.add_theme_font_size_override("font_size", 14)
	_mission_lbl.add_theme_color_override("font_color", RED_ACCENT)
	top_h.add_child(_mission_lbl)

	_wave_lbl = Label.new()
	_wave_lbl.add_theme_font_size_override("font_size", 13)
	top_h.add_child(_wave_lbl)

	_budget_lbl = Label.new()
	_budget_lbl.add_theme_font_size_override("font_size", 13)
	_budget_lbl.add_theme_color_override("font_color", UITokens.REWARD_GOLD)
	top_h.add_child(_budget_lbl)

	_ep_lbl = Label.new()
	_ep_lbl.add_theme_font_size_override("font_size", 13)
	_ep_lbl.add_theme_color_override("font_color", UITokens.NEON_CYAN)
	top_h.add_child(_ep_lbl)

	# Detection meter
	var det_v := VBoxContainer.new()
	det_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_det_lbl = Label.new()
	_det_lbl.add_theme_font_size_override("font_size", 11)
	_det_bar = ProgressBar.new()
	_det_bar.max_value = 100.0
	_det_bar.show_percentage = false
	_det_bar.custom_minimum_size = Vector2(140.0, 14.0)
	_det_fill_sb = StyleBoxFlat.new()
	_det_fill_sb.bg_color = UITokens.NEON_CYAN
	_det_fill_sb.set_corner_radius_all(3)
	_det_bar.add_theme_stylebox_override("fill", _det_fill_sb)
	det_v.add_child(_det_lbl)
	det_v.add_child(_det_bar)
	top_h.add_child(det_v)

	# Objective meter
	var obj_v := VBoxContainer.new()
	obj_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_obj_lbl = Label.new()
	_obj_lbl.add_theme_font_size_override("font_size", 11)
	_obj_lbl.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN)
	_obj_bar = ProgressBar.new()
	_obj_bar.max_value = 100.0
	_obj_bar.show_percentage = false
	_obj_bar.custom_minimum_size = Vector2(140.0, 14.0)
	obj_v.add_child(_obj_lbl)
	obj_v.add_child(_obj_bar)
	top_h.add_child(obj_v)

	_speed_btn = Button.new()
	_speed_btn.text = "1x SPEED"
	_speed_btn.pressed.connect(func() -> void:
		if controller != null:
			var m: float = controller.toggle_speed()
			_speed_btn.text = "2x SPEED" if m > 1.5 else "1x SPEED"
	)
	top_h.add_child(_speed_btn)

	_exit_btn = Button.new()
	_exit_btn.text = "HUB"
	_exit_btn.pressed.connect(func() -> void:
		AttackManager.sandbox_range_mode = false
		AttackManager.active_challenge.clear()
		UIManager.change_scene("res://scenes/ui/screens/breakers_hub.tscn")
	)
	top_h.add_child(_exit_btn)

	# --- Ops Feed (top-right under top bar) ---
	_feed_lbl = Label.new()
	_feed_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_feed_lbl.offset_left = -460.0
	_feed_lbl.offset_right = -16.0
	_feed_lbl.offset_top = 72.0
	_feed_lbl.offset_bottom = 132.0
	_feed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_feed_lbl.add_theme_font_size_override("font_size", 11)
	_feed_lbl.add_theme_color_override("font_color", UITokens.BLUE_LIGHT)
	_feed_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feed_lbl)

	# --- Bottom Operations Dock ---
	_bottom_dock = PanelContainer.new()
	_bottom_dock.add_theme_stylebox_override("panel", _make_panel_style(Color(1.0, 0.26, 0.43, 0.75)))
	_bottom_dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom_dock.offset_left = 12.0
	_bottom_dock.offset_right = -12.0
	_bottom_dock.offset_top = -182.0
	_bottom_dock.offset_bottom = -8.0
	add_child(_bottom_dock)

	var dock_v := VBoxContainer.new()
	dock_v.add_theme_constant_override("separation", 6)
	_bottom_dock.add_child(dock_v)

	# Top row of dock: Mode Hint + Route Picker + Queue + Launch
	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 8)
	dock_v.add_child(ctrl_row)

	for rpair: Array in [["north", "N: MAIL"], ["east", "E: WEB"], ["south", "S: VPN"], ["west", "W: API"]]:
		var rid_s: String = str(rpair[0])
		var rb := Button.new()
		rb.text = str(rpair[1])
		rb.pressed.connect(func() -> void:
			AttackManager.selected_route_id = rid_s
			if controller != null and controller.route_manager != null:
				controller.route_manager.set_selected_route(rid_s)
			refresh_view()
		)
		_route_btns[rid_s] = rb
		ctrl_row.add_child(rb)

	_queue_lbl = Label.new()
	_queue_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_queue_lbl.add_theme_font_size_override("font_size", 12)
	ctrl_row.add_child(_queue_lbl)

	_undo_btn = Button.new()
	_undo_btn.text = "UNDO"
	_undo_btn.pressed.connect(func() -> void:
		AttackManager.remove_last_queued_unit()
		refresh_view()
	)
	ctrl_row.add_child(_undo_btn)

	_launch_btn = Button.new()
	_launch_btn.text = "LAUNCH WAVE"
	_launch_btn.add_theme_color_override("font_color", RED_ACCENT)
	_launch_btn.pressed.connect(func() -> void:
		if controller != null:
			controller.launch_queued_wave()
		refresh_view()
	)
	ctrl_row.add_child(_launch_btn)

	# Attack Range optional defender control placement bar
	_range_bar = HBoxContainer.new()
	_range_bar.add_theme_constant_override("separation", 4)
	_range_bar.visible = false
	dock_v.add_child(_range_bar)

	var r_clr := Button.new()
	r_clr.text = "CLEAR BRUSH"
	r_clr.pressed.connect(func() -> void:
		if controller != null:
			controller.sandbox_place_tower_id = ""
		refresh_view()
	)
	_range_bar.add_child(r_clr)
	for td: TowerData in GameState.get_tower_catalog():
		var tid: String = td.id
		var tb_btn := Button.new()
		tb_btn.text = td.short_name
		tb_btn.add_theme_font_size_override("font_size", 10)
		tb_btn.pressed.connect(func() -> void:
			if controller != null:
				controller.sandbox_place_tower_id = tid
			refresh_view()
		)
		_range_bar.add_child(tb_btn)
	var r_rst := Button.new()
	r_rst.text = "RESET STEALTH"
	r_rst.pressed.connect(func() -> void:
		DetectionManager.reset_mission(false, true)
		refresh_view()
	)
	_range_bar.add_child(r_rst)

	# Middle row 1: Core/Specialist Switcher + 6 Attack Units
	var deck_row := HBoxContainer.new()
	deck_row.add_theme_constant_override("separation", 6)
	dock_v.add_child(deck_row)

	_deck_page_btn = Button.new()
	_deck_page_btn.text = "CORE UNITS (6)"
	_deck_page_btn.add_theme_color_override("font_color", UITokens.NEON_CYAN)
	_deck_page_btn.pressed.connect(func() -> void:
		_specialist_page = not _specialist_page
		refresh_view()
	)
	deck_row.add_child(_deck_page_btn)

	var core_slot_idx: int = 0
	var spec_slot_idx: int = 0
	for ud: AttackUnitData in GameState.get_attack_unit_catalog(true):
		var uid: String = ud.id
		var is_core_u: bool = _core_unit_ids.has(uid)
		var hk: int = (core_slot_idx + 1) if is_core_u else (spec_slot_idx + 1)
		if is_core_u:
			core_slot_idx += 1
		else:
			spec_slot_idx += 1
		var ub := Button.new()
		ub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ub.text = "[%d] %s\n$%d%s" % [hk, ud.display_name, ud.deploy_cost, " (x%d)" % ud.group_size if ud.group_size > 1 else ""]
		ub.tooltip_text = "%s — %s" % [ud.role_summary, ud.behavior_line]
		ub.pressed.connect(func() -> void:
			var res: Dictionary = AttackManager.queue_unit_for_wave(uid, AttackManager.selected_route_id)
			if not bool(res.get("ok", false)):
				Events.toast_requested.emit(str(res.get("msg", "Insufficient Budget")), true)
			else:
				AudioManager.play_sfx("ui_click")
			refresh_view()
		)
		_unit_btns[uid] = ub
		deck_row.add_child(ub)

	# Middle row 2: 5 Active Red-Team Abilities (with hotkeys Q/W/E/R/T)
	var ab_row := HBoxContainer.new()
	ab_row.add_theme_constant_override("separation", 6)
	dock_v.add_child(ab_row)

	for aid: String in ["scan", "spoof", "pivot", "obfuscate", "exfil"]:
		var ab: AbilityData = GameState.get_ability_data(aid)
		var ab_btn := Button.new()
		ab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ab_btn.tooltip_text = ab.description if ab != null else aid.to_upper()
		ab_btn.pressed.connect(func() -> void:
			if controller != null:
				var r: Dictionary = controller.select_ability_mode(aid)
				if not bool(r.get("ok", true)):
					Events.toast_requested.emit(str(r.get("msg", "Unavailable")), true)
			refresh_view()
		)
		_ability_btns[aid] = ab_btn
		ab_row.add_child(ab_btn)

	_mode_hint_lbl = Label.new()
	_mode_hint_lbl.add_theme_font_size_override("font_size", 11)
	_mode_hint_lbl.add_theme_color_override("font_color", UITokens.MUTED_TEXT)
	dock_v.add_child(_mode_hint_lbl)

	# --- Stage 1: Rules of Engagement Modal ---
	_roe_overlay = ColorRect.new()
	_roe_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_roe_overlay.color = Color(0.015, 0.025, 0.06, 0.84)
	add_child(_roe_overlay)

	var roe_center := CenterContainer.new()
	roe_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_roe_overlay.add_child(roe_center)

	var roe_panel := PanelContainer.new()
	roe_panel.custom_minimum_size = Vector2(680.0, 380.0)
	roe_panel.add_theme_stylebox_override("panel", _make_panel_style(RED_ACCENT))
	roe_center.add_child(roe_panel)

	var roe_v := VBoxContainer.new()
	roe_v.add_theme_constant_override("separation", 12)
	roe_panel.add_child(roe_v)

	_roe_title = Label.new()
	_roe_title.add_theme_font_size_override("font_size", 18)
	_roe_title.add_theme_color_override("font_color", RED_ACCENT)
	roe_v.add_child(_roe_title)

	_roe_body = RichTextLabel.new()
	_roe_body.bbcode_enabled = true
	_roe_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roe_v.add_child(_roe_body)

	_roe_accept_btn = Button.new()
	_roe_accept_btn.text = "ACCEPT RULES OF ENGAGEMENT & BEGIN RECON"
	_roe_accept_btn.pressed.connect(func() -> void:
		if controller != null:
			controller.accept_roe_and_begin()
	)
	roe_v.add_child(_roe_accept_btn)

	# --- Stage 5: Debrief & Defender's Playbook Overlay ---
	_debrief_overlay = ColorRect.new()
	_debrief_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_debrief_overlay.color = Color(0.015, 0.025, 0.06, 0.88)
	_debrief_overlay.visible = false
	add_child(_debrief_overlay)

	var deb_center := CenterContainer.new()
	deb_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_debrief_overlay.add_child(deb_center)

	var deb_panel := PanelContainer.new()
	deb_panel.custom_minimum_size = Vector2(760.0, 480.0)
	deb_panel.add_theme_stylebox_override("panel", _make_panel_style(UITokens.NEON_CYAN))
	deb_center.add_child(deb_panel)

	var deb_v := VBoxContainer.new()
	deb_v.add_theme_constant_override("separation", 10)
	deb_panel.add_child(deb_v)

	_debrief_title = Label.new()
	_debrief_title.add_theme_font_size_override("font_size", 20)
	deb_v.add_child(_debrief_title)

	_debrief_summary = Label.new()
	_debrief_summary.add_theme_font_size_override("font_size", 13)
	deb_v.add_child(_debrief_summary)

	var pb_hdr := Label.new()
	pb_hdr.text = "DEFENDER'S PLAYBOOK (HOW DEFENDERS STOP EACH UNIT)"
	pb_hdr.add_theme_font_size_override("font_size", 13)
	pb_hdr.add_theme_color_override("font_color", UITokens.NEON_CYAN)
	deb_v.add_child(pb_hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	deb_v.add_child(scroll)

	_playbook_box = VBoxContainer.new()
	_playbook_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_playbook_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_playbook_box)

	_debrief_lesson = Label.new()
	_debrief_lesson.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_debrief_lesson.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN)
	deb_v.add_child(_debrief_lesson)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	deb_v.add_child(btn_row)

	_replay_btn = Button.new()
	_replay_btn.text = "REPLAY MISSION"
	_replay_btn.pressed.connect(func() -> void:
		UIManager.change_scene("res://scenes/levels/breakers_mission.tscn")
	)
	btn_row.add_child(_replay_btn)

	_next_btn = Button.new()
	_next_btn.text = "NEXT MISSION"
	_next_btn.pressed.connect(func() -> void:
		AttackManager.sandbox_range_mode = false
		AttackManager.active_challenge.clear()
		if mission != null and mission.id.begins_with("adv_ops_"):
			var anum: int = clampi(int(mission.id.right(2)) + 1, 1, 8)
			AttackManager.selected_mission_path = "res://data/missions/adv_ops_%02d.tres" % anum
		elif mission != null and mission.id.begins_with("mission_"):
			var idx_in_order: int = BreakersHubScreen.MISSION_PATHS.find(AttackManager.selected_mission_path)
			if idx_in_order >= 0 and idx_in_order + 1 < BreakersHubScreen.MISSION_PATHS.size():
				AttackManager.selected_mission_path = BreakersHubScreen.MISSION_PATHS[idx_in_order + 1]
			else:
				AttackManager.selected_mission_path = "res://data/missions/mission_02.tres"
		else:
			AttackManager.selected_mission_path = "res://data/missions/mission_02.tres"
		UIManager.change_scene("res://scenes/levels/breakers_mission.tscn")
	)
	btn_row.add_child(_next_btn)

	_menu_btn = Button.new()
	_menu_btn.text = "HUB / MENU"
	_menu_btn.pressed.connect(func() -> void:
		AttackManager.sandbox_range_mode = false
		AttackManager.active_challenge.clear()
		UIManager.change_scene("res://scenes/ui/screens/breakers_hub.tscn")
	)
	btn_row.add_child(_menu_btn)


func _populate_debrief(stats: Dictionary) -> void:
	var won: bool = bool(stats.get("won", false))
	_debrief_title.text = "OPERATION COMPLETE — %d STAR(S)" % int(stats.get("stars", 0)) if won else "OPERATION HALTED (%s)" % str(stats.get("reason", "")).to_upper()
	_debrief_title.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN if won else RED_ACCENT)
	_debrief_summary.text = "Objective: %.0f%%  |  Detection: %.0f%%  |  Waves Used: %d  |  +%d Attack XP" % [
		float(stats.get("objective", 0.0)),
		float(stats.get("detection", 0.0)),
		int(stats.get("waves_used", 0)),
		int(stats.get("xp", 0)),
	]
	var is_adv: bool = (mission != null and mission.id.begins_with("adv_ops_"))
	_debrief_lesson.text = "%s%s" % ["" if is_adv else "DEFENDER TAKEAWAY: ", str(stats.get("defender_lesson", ""))]
	var has_next: bool = (mission != null and mission.id != "mission_21" and mission.id != "adv_ops_08" and AttackManager.active_challenge.is_empty() and not AttackManager.sandbox_range_mode)
	_next_btn.visible = has_next
	if has_next and mission != null:
		if is_adv:
			var next_a: int = clampi(int(mission.id.right(2)) + 1, 2, 8)
			_next_btn.text = "NEXT ADV OP (%02d)" % next_a
		else:
			var idx_next: int = BreakersHubScreen.MISSION_PATHS.find(AttackManager.selected_mission_path)
			_next_btn.text = "NEXT CAMPAIGN MISSION" if idx_next >= 0 else "NEXT MISSION"

	for ch: Node in _playbook_box.get_children():
		_playbook_box.remove_child(ch)
		ch.queue_free()
	var rows: Array = stats.get("playbook", []) as Array
	if rows.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No units were launched during this operation."
		_playbook_box.add_child(empty_lbl)
	else:
		for r: Variant in rows:
			var row: Dictionary = r as Dictionary
			var lbl := Label.new()
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl.add_theme_font_size_override("font_size", 12)
			lbl.text = "• %s: Sent %d | Reached %d | Stopped %d (Primary Counter: %s)\n  ↳ %s" % [
				str(row.get("display_name", "")),
				int(row.get("launched", 0)),
				int(row.get("reached", 0)),
				int(row.get("destroyed", 0)),
				str(row.get("stopped_by", "")),
				str(row.get("defender_tip", "")),
			]
			_playbook_box.add_child(lbl)


func _on_soc_log(tag: String, msg: String, _sev: String) -> void:
	_feed_lines.push_front("[%s] %s" % [tag, msg])
	if _feed_lines.size() > 3:
		_feed_lines.resize(3)
	if _feed_lbl != null:
		_feed_lbl.text = "\n".join(_feed_lines)


func _on_toast(msg: String, _is_warn: bool) -> void:
	_on_soc_log("OPS", msg, "info")
