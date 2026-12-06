class_name ChallengeScreen
extends Control

const MISSION_CARD_SCENE: PackedScene = preload("res://scenes/ui/components/mission_card.tscn")

@onready var main_margin: MarginContainer = $Margin
@onready var left_panel: PanelContainer = $Margin/VBox/Body/LeftPanel
@onready var back_btn: Button = $Margin/VBox/Header/BackBtn
@onready var list_vbox: VBoxContainer = $Margin/VBox/Body/LeftPanel/Scroll/ChallengeList
@onready var title_lbl: Label = $Margin/VBox/Body/RightPanel/RightVBox/ChlTitle
@onready var meta_lbl: Label = $Margin/VBox/Body/RightPanel/RightVBox/ChlMeta
@onready var desc_lbl: Label = $Margin/VBox/Body/RightPanel/RightVBox/ChlDesc
@onready var rules_lbl: Label = $Margin/VBox/Body/RightPanel/RightVBox/ChlRules
@onready var record_lbl: Label = $Margin/VBox/Body/RightPanel/RightVBox/ChlRecord
@onready var launch_btn: Button = $Margin/VBox/Body/RightPanel/RightVBox/LaunchBtn

var _selected: Dictionary = {}
var _cards: Dictionary = {}


func _ready() -> void:
	ModeManager.set_mode(ModeManager.GameMode.DEFENCE)
	back_btn.pressed.connect(_on_back_pressed)
	launch_btn.pressed.connect(_on_launch_pressed)
	UITokens.apply_blue_button(back_btn, false)
	UITokens.apply_blue_button(launch_btn, true)
	_populate()
	_apply_responsive_layout()
	if ResponsiveManager != null and not ResponsiveManager.layout_changed.is_connected(_on_responsive_layout):
		ResponsiveManager.layout_changed.connect(_on_responsive_layout)


func _exit_tree() -> void:
	if ResponsiveManager != null and ResponsiveManager.layout_changed.is_connected(_on_responsive_layout):
		ResponsiveManager.layout_changed.disconnect(_on_responsive_layout)


func _on_responsive_layout(_profile: int, _metrics: Dictionary) -> void:
	_apply_responsive_layout()


func _apply_responsive_layout() -> void:
	var vp: Vector2 = ResponsiveManager.logical_size if ResponsiveManager != null else get_viewport_rect().size
	if main_margin != null:
		var pad_x: int = maxi(18, int((vp.x - 1040.0) * 0.5))
		var pad_y: int = maxi(14, int((vp.y - 640.0) * 0.5))
		main_margin.add_theme_constant_override("margin_left", pad_x)
		main_margin.add_theme_constant_override("margin_right", pad_x)
		main_margin.add_theme_constant_override("margin_top", pad_y)
		main_margin.add_theme_constant_override("margin_bottom", pad_y)
	if left_panel != null:
		left_panel.custom_minimum_size.x = clampf(vp.x * 0.34, 240.0, 360.0)


func _populate() -> void:
	for c: Node in list_vbox.get_children():
		c.queue_free()
	_cards.clear()

	var all_c: Array[Dictionary] = ChallengeManager.get_all_challenges()
	var first_item: Dictionary = {}
	for ch: Dictionary in all_c:
		var cid: String = str(ch["id"])
		var rec: Dictionary = ProgressManager.challenge_records.get(cid, {})
		var cleared: bool = bool(rec.get("cleared", false))
		var card: PanelContainer = MISSION_CARD_SCENE.instantiate() as PanelContainer
		list_vbox.add_child(card)
		card.call("configure", {
			"id": cid,
			"title": str(ch["title"]),
			"meta": "%s · Seed #%d · +%d XP / +%d RP" % [str(ch["group"]), int(ch["seed"]), int(ch["xp_reward"]), int(ch["rp_reward"])],
			"desc": "",
			"locked": false,
			"completed": cleared,
			"ready_label": "CLEARED" if cleared else "OPEN",
			"accent": UITokens.SUCCESS_GREEN if cleared else UITokens.REWARD_GOLD,
		})
		card.connect("selected", _select_challenge)
		_cards[cid] = card
		if first_item.is_empty():
			first_item = ch

	if not first_item.is_empty():
		_select_challenge(str(first_item["id"]))


func _select_challenge(cid: String) -> void:
	_selected = ChallengeManager.get_challenge(cid)
	for k: String in _cards.keys():
		(_cards[k] as PanelContainer).call("set_selected", k == cid)
	if _selected.is_empty():
		return

	title_lbl.text = str(_selected["title"]).to_upper()
	meta_lbl.text = "%s  |  SEED #%d  |  MAP: %s  |  FIRST CLEAR: +%d XP / +%d RP" % [
		str(_selected["group"]).to_upper(),
		int(_selected["seed"]),
		str(_selected["map_id"]).to_upper().replace("_", " "),
		int(_selected["xp_reward"]),
		int(_selected["rp_reward"]),
	]
	desc_lbl.text = str(_selected["desc"])

	var rules: Array[String] = [
		"• Starting Budget: $%d" % int(_selected.get("starting_budget", 600)),
		"• Total Waves: %s" % ("ENDLESS (MILESTONE +1 RP EVERY 5 WAVES)" if bool(_selected.get("endless", false)) else str(int(_selected.get("total_waves", 8)))),
		"• Tower Upgrades: %s" % ("ENABLED" if bool(_selected.get("allow_upgrades", true)) else "DISABLED (LEVEL 1 ONLY)"),
		"• Threat Schedule: %s" % ("DETERMINISTIC RANDOMIZED MIX" if bool(_selected.get("randomize_waves", false)) else "CURATED MULTI-ROUTE"),
		"• Integrity Rule: %s" % ("PERFECT 100% REQUIRED (ANY LEAK FAILS)" if bool(_selected.get("perfect_required", false)) else "STANDARD SURVIVAL"),
	]
	rules_lbl.text = "\n".join(rules)

	var rec: Dictionary = ProgressManager.challenge_records.get(cid, {})
	if rec.is_empty():
		record_lbl.text = "LOCAL PERSONAL RECORD: Not attempted yet."
	else:
		record_lbl.text = "LOCAL RECORD: Best Wave %d  |  Best Score %d  |  Best Integrity %d%%  |  Attempts %d" % [
			int(rec.get("best_wave", 0)),
			int(rec.get("best_score", 0)),
			int(rec.get("best_integrity", 0)),
			int(rec.get("attempts", 0)),
		]


func _on_launch_pressed() -> void:
	if _selected.is_empty():
		return
	AudioManager.play_sfx("wave_start")
	GameState.sandbox_mode = false
	GameState.active_challenge = _selected.duplicate(true)
	GameState.challenge_upgrades_disabled = not bool(_selected.get("allow_upgrades", true))
	GameState.challenge_perfect_network = bool(_selected.get("perfect_required", false))
	GameState.challenge_endless = bool(_selected.get("endless", false))
	GameState.challenge_seed = int(_selected.get("seed", 1))
	GameState.selected_level_id = str(_selected.get("map_id", "server_room"))
	GameState.selected_level_path = str(_selected.get("level_path", "res://data/waves/level_01.tres"))
	ProgressManager.active_campaign_chapter = 0
	ProgressManager.last_run_from_campaign = false
	UIManager.change_scene("res://scenes/levels/level_01.tscn")


func _on_back_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	UIManager.change_scene("res://scenes/ui/screens/main_menu.tscn")
