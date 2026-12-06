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


func _ready() -> void:
	name_edit.text = ProgressManager.player_username
	save_name_btn.pressed.connect(_on_save_name)
	name_edit.text_submitted.connect(func(_t: String) -> void: _on_save_name())
	_refresh_view()
	badge_cos_btn.pressed.connect(_cycle_cosmetic.bind("badge"))
	skin_cos_btn.pressed.connect(_cycle_cosmetic.bind("tower_skin"))
	core_cos_btn.pressed.connect(_cycle_cosmetic.bind("core_style"))
	theme_cos_btn.pressed.connect(_cycle_cosmetic.bind("ui_theme"))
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
	UIManager.pop_modal()
