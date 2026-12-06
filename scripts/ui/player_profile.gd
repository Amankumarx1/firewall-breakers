class_name PlayerProfileScreen
extends Control

const ACH_CARD_SCENE: PackedScene = preload("res://scenes/ui/components/achievement_card.tscn")

@onready var name_edit: LineEdit = $Center/Panel/VBox/NameRow/NameEdit
@onready var save_name_btn: Button = $Center/Panel/VBox/NameRow/SaveNameBtn
@onready var rank_label: Label = $Center/Panel/VBox/RankLabel
@onready var overall_xp: VBoxContainer = $Center/Panel/VBox/OverallXp
@onready var blue_xp: VBoxContainer = $Center/Panel/VBox/TeamsRow/BlueXp
@onready var learn_xp: VBoxContainer = $Center/Panel/VBox/TeamsRow/LearnXp
@onready var stats_label: Label = $Center/Panel/VBox/StatsLabel
@onready var cat_stats_label: Label = $Center/Panel/VBox/CategoryStatsLabel
@onready var badge_cos_btn: Button = $Center/Panel/VBox/CosmeticsRow/BadgeCosBtn
@onready var skin_cos_btn: Button = $Center/Panel/VBox/CosmeticsRow/SkinCosBtn
@onready var core_cos_btn: Button = $Center/Panel/VBox/CosmeticsRow/CoreCosBtn
@onready var theme_cos_btn: Button = $Center/Panel/VBox/CosmeticsRow/ThemeCosBtn
@onready var ach_title: Label = $Center/Panel/VBox/BottomRow/AchCol/AchTitle
@onready var ach_list: VBoxContainer = $Center/Panel/VBox/BottomRow/AchCol/AchScroll/AchVBox
@onready var activity_list: VBoxContainer = $Center/Panel/VBox/BottomRow/ActivityCol/ActivityScroll/ActivityVBox
@onready var close_btn: Button = $Center/Panel/VBox/CloseBtn

var _backup_overlay: ColorRect = null
var _backup_title: Label = null
var _backup_input: LineEdit = null
var _backup_status: Label = null
var _backup_apply_btn: Button = null
var _backup_is_import: bool = false


func _ready() -> void:
	name_edit.text = ProgressManager.player_username
	save_name_btn.pressed.connect(_on_save_name)
	name_edit.text_submitted.connect(func(_t: String) -> void: _on_save_name())
	_refresh_view()
	badge_cos_btn.pressed.connect(_cycle_cosmetic.bind("badge"))
	skin_cos_btn.pressed.connect(_cycle_cosmetic.bind("tower_skin"))
	core_cos_btn.pressed.connect(_cycle_cosmetic.bind("core_style"))
	theme_cos_btn.pressed.connect(_cycle_cosmetic.bind("ui_theme"))
	_setup_save_portability_ui()
	close_btn.pressed.connect(on_cancel_pressed)
	close_btn.grab_focus()


func _refresh_view() -> void:
	var lv: int = ProgressManager.get_player_level()
	var title: String = ProgressManager.get_rank_title()
	var next_xp: int = ProgressManager.get_next_level_xp()
	rank_label.text = "%s  —  LEVEL %d / 10: %s" % [ProgressManager.player_username.to_upper(), lv, title.to_upper()]

	overall_xp.call("configure", "TOTAL EXPERIENCE", ProgressManager.total_xp, next_xp, UITokens.REWARD_GOLD)
	var team_cap: int = maxi(500, maxi(ProgressManager.defence_xp, ProgressManager.learning_xp) + 200)
	blue_xp.call("configure", "BLUE TEAM (DEFENCE)", ProgressManager.defence_xp, team_cap, UITokens.BLUE_PRIMARY)
	learn_xp.call("configure", "CAMPAIGN & MASTERY", ProgressManager.learning_xp, team_cap, UITokens.REWARD_GOLD)

	var total_ch: int = maxi(1, LearningManager.campaign_chapters.size())
	var ch_cleared: int = ProgressManager.completed_chapters.size()
	stats_label.text = "CAMPAIGN: %d/%d  |  RESEARCH PTS: %d RP  |  MISSIONS: %d  |  LABS: %d/%d  |  QUIZ ACCURACY: %d%%" % [
		ch_cleared, total_ch,
		ProgressManager.research_points,
		ProgressManager.completed_missions.size(),
		ProgressManager.completed_labs.size(), LearningManager.practical_labs.size(),
		ProgressManager.get_quiz_accuracy_pct(),
	]

	_refresh_cosmetic_buttons()

	var ksum: Dictionary = ProgressManager.get_knowledge_summary()
	cat_stats_label.text = "CONCEPTS: %d ENCOUNTERED · %d UNDERSTOOD · %d MASTERED  |  DEFENCE: %d  |  RETRIES: %d" % [
		int(ksum.get("encountered", 0)),
		int(ksum.get("understood", 0)),
		int(ksum.get("mastered", 0)),
		int(ksum.get("defence_count", 0)),
		int(ksum.get("repeated_attempts", 0)),
	]

	for c: Node in ach_list.get_children():
		c.queue_free()
	var unlocked_cnt: int = 0
	for a: Dictionary in ProgressManager.ACHIEVEMENTS_CATALOG:
		var unlocked: bool = bool(ProgressManager.unlocked_achievements.get(str(a["id"]), false))
		if unlocked:
			unlocked_cnt += 1
		var card: PanelContainer = ACH_CARD_SCENE.instantiate() as PanelContainer
		ach_list.add_child(card)
		card.call(
			"configure",
			str(a["title"]),
			str(a["desc"]),
			unlocked,
			int(a.get("reward", 0)),
			str(a.get("icon", ""))
		)
	ach_title.text = "ACHIEVEMENTS (%d / %d UNLOCKED)" % [unlocked_cnt, ProgressManager.ACHIEVEMENTS_CATALOG.size()]

	for c: Node in activity_list.get_children():
		c.queue_free()
	if ProgressManager.recent_activity.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_font_size_override("font_size", 10)
		empty_lbl.add_theme_color_override("font_color", UITokens.MUTED_TEXT)
		empty_lbl.text = "No completed actions recorded yet. Finish a lesson, lab, mission, or quiz to log career milestones."
		activity_list.add_child(empty_lbl)
	else:
		for item: Variant in ProgressManager.recent_activity:
			var act_lbl: Label = Label.new()
			act_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			act_lbl.add_theme_font_size_override("font_size", 10)
			act_lbl.add_theme_color_override("font_color", Color(0.88, 0.94, 1.0, 1.0))
			act_lbl.text = "• " + str(item)
			activity_list.add_child(act_lbl)


func _refresh_cosmetic_buttons() -> void:
	var slots: Array[Array] = [
		["badge", "BADGE", badge_cos_btn],
		["tower_skin", "SKIN", skin_cos_btn],
		["core_style", "CORE", core_cos_btn],
		["ui_theme", "THEME", theme_cos_btn],
	]
	for s_info: Array in slots:
		var slot: String = str(s_info[0])
		var prefix: String = str(s_info[1])
		var btn: Button = s_info[2] as Button
		var eq: String = str(ProgressManager.equipped_cosmetics.get(slot, ""))
		var it: Dictionary = CosmeticsCatalog.get_item(eq)
		btn.text = "%s: %s" % [prefix, str(it.get("title", "Default"))]
		btn.tooltip_text = "Cosmetic Only (Zero gameplay advantage): " + str(it.get("desc", ""))


func _cycle_cosmetic(slot: String) -> void:
	AudioManager.play_sfx("ui_click")
	var unlocked_ids: Array[String] = []
	for it: Dictionary in CosmeticsCatalog.get_items():
		if str(it.get("slot", "")) == slot and CosmeticsCatalog.is_unlocked(str(it["id"]), ProgressManager):
			unlocked_ids.append(str(it["id"]))
	if unlocked_ids.is_empty():
		return
	var cur: String = str(ProgressManager.equipped_cosmetics.get(slot, unlocked_ids[0]))
	var idx: int = unlocked_ids.find(cur)
	var next_id: String = unlocked_ids[(idx + 1) % unlocked_ids.size()]
	ProgressManager.equip_cosmetic(slot, next_id)
	_refresh_cosmetic_buttons()


func _on_save_name() -> void:
	AudioManager.play_sfx("ui_click")
	ProgressManager.set_username(name_edit.text)
	name_edit.text = ProgressManager.player_username
	_refresh_view()


func on_cancel_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	if _backup_overlay != null and _backup_overlay.visible:
		_backup_overlay.visible = false
		return
	UIManager.pop_modal()


func _setup_save_portability_ui() -> void:
	if close_btn == null or close_btn.get_parent() == null:
		return
	var parent_vbox: Node = close_btn.get_parent()
	var backup_row: HBoxContainer = HBoxContainer.new()
	backup_row.add_theme_constant_override("separation", 8)
	parent_vbox.add_child(backup_row)
	parent_vbox.move_child(backup_row, close_btn.get_index())

	var exp_btn: Button = Button.new()
	exp_btn.text = "EXPORT SAVE CODE"
	exp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exp_btn.custom_minimum_size = Vector2(0, 30)
	exp_btn.add_theme_font_size_override("font_size", 10)
	exp_btn.pressed.connect(_open_save_export)
	backup_row.add_child(exp_btn)
	UITokens.apply_blue_button(exp_btn, false)

	var imp_btn: Button = Button.new()
	imp_btn.text = "IMPORT SAVE CODE"
	imp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	imp_btn.custom_minimum_size = Vector2(0, 30)
	imp_btn.add_theme_font_size_override("font_size", 10)
	imp_btn.pressed.connect(_open_save_import)
	backup_row.add_child(imp_btn)
	UITokens.apply_blue_button(imp_btn, false)

	_backup_overlay = ColorRect.new()
	_backup_overlay.visible = false
	_backup_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backup_overlay.color = Color(0.02, 0.04, 0.09, 0.82)
	add_child(_backup_overlay)

	var cc: CenterContainer = CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backup_overlay.add_child(cc)

	var pnl: PanelContainer = PanelContainer.new()
	pnl.custom_minimum_size = Vector2(520, 190)
	pnl.add_theme_stylebox_override("panel", UITokens.make_panel_box(UITokens.BLUE_SURFACE, UITokens.NEON_CYAN, 2, 6, 14.0, 12.0))
	cc.add_child(pnl)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pnl.add_child(v)

	_backup_title = Label.new()
	_backup_title.add_theme_font_size_override("font_size", 12)
	_backup_title.add_theme_color_override("font_color", UITokens.BLUE_LIGHT)
	v.add_child(_backup_title)

	_backup_input = LineEdit.new()
	_backup_input.custom_minimum_size = Vector2(0, 36)
	_backup_input.placeholder_text = "FD1:..."
	v.add_child(_backup_input)

	_backup_status = Label.new()
	_backup_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_backup_status.add_theme_font_size_override("font_size", 10)
	_backup_status.add_theme_color_override("font_color", UITokens.BLUE_TEXT_SEC)
	v.add_child(_backup_status)

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	v.add_child(btn_row)

	_backup_apply_btn = Button.new()
	_backup_apply_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_backup_apply_btn.custom_minimum_size = Vector2(0, 32)
	_backup_apply_btn.pressed.connect(_on_backup_action_pressed)
	btn_row.add_child(_backup_apply_btn)
	UITokens.apply_blue_button(_backup_apply_btn, true)

	var close_dlg_btn: Button = Button.new()
	close_dlg_btn.text = "CLOSE"
	close_dlg_btn.custom_minimum_size = Vector2(100, 32)
	close_dlg_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_backup_overlay.visible = false
	)
	btn_row.add_child(close_dlg_btn)
	UITokens.apply_blue_button(close_dlg_btn, false)


func _open_save_export() -> void:
	AudioManager.play_sfx("ui_click")
	ProgressManager.flush_save_now()
	GameState.save_progress()
	GameState.save_codex_unlocks()
	var code: String = SaveManager.export_save_code()
	DisplayServer.clipboard_set(code)
	_backup_is_import = false
	_backup_title.text = "PORTABLE SAVE BACKUP CODE"
	_backup_input.editable = true
	_backup_input.text = code
	_backup_input.select_all()
	_backup_status.text = "Copied to clipboard! Store this code safely to restore progress on Web or Desktop."
	_backup_status.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN)
	_backup_apply_btn.text = "COPY AGAIN"
	_backup_overlay.visible = true
	_backup_input.grab_focus()


func _open_save_import() -> void:
	AudioManager.play_sfx("ui_click")
	_backup_is_import = true
	_backup_title.text = "IMPORT SAVE BACKUP CODE"
	_backup_input.editable = true
	_backup_input.text = ""
	_backup_status.text = "Paste an FD1:... save code below and click APPLY to restore profile & progress."
	_backup_status.add_theme_color_override("font_color", UITokens.BLUE_TEXT_SEC)
	_backup_apply_btn.text = "APPLY CODE"
	_backup_overlay.visible = true
	_backup_input.grab_focus()


func _on_backup_action_pressed() -> void:
	if not _backup_is_import:
		AudioManager.play_sfx("ui_click")
		DisplayServer.clipboard_set(_backup_input.text)
		_backup_status.text = "Code copied to clipboard!"
		return
	var res: Dictionary = SaveManager.import_save_code(_backup_input.text)
	if not bool(res.get("ok", false)):
		AudioManager.play_sfx("error")
		_backup_status.text = str(res.get("msg", "Invalid code."))
		_backup_status.add_theme_color_override("font_color", UITokens.THREAT_RED)
		return
	AudioManager.play_sfx("quiz_correct" if AudioManager.has_sfx("quiz_correct") else "upgrade")
	ProgressManager.load_profile()
	GameState.load_progress()
	GameState.load_codex_unlocks()
	ProgressManager.profile_updated.emit()
	name_edit.text = ProgressManager.player_username
	_refresh_view()
	_backup_status.text = str(res.get("msg", "Restored!"))
	_backup_status.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN)
