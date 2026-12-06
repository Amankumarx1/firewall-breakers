class_name VictoryScreen
extends Control

const STAR_FULL: Texture2D = preload("res://assets/ui/icons/star_filled.png")
const STAR_EMPTY: Texture2D = preload("res://assets/ui/icons/star_empty.png")

@onready var stars_box: HBoxContainer = $Center/Panel/VBox/StarsBox
@onready var summary_label: Label = $Center/Panel/VBox/ReportBox/SummaryLabel
@onready var defenses_label: Label = $Center/Panel/VBox/ReportBox/DefensesLabel
@onready var posture_label: Label = $Center/Panel/VBox/ReportBox/PostureLabel
@onready var learned_label: Label = $Center/Panel/VBox/ReportBox/LearnedLabel
@onready var continue_btn: Button = $Center/Panel/VBox/Buttons/ContinueBtn
@onready var menu_btn: Button = $Center/Panel/VBox/Buttons/MenuBtn


func setup(data: Dictionary) -> void:
	var stars: int = int(data.get("stars", 3))
	var waves: int = int(data.get("waves_survived", GameState.total_waves))
	var total_w: int = int(data.get("total_waves", GameState.total_waves))
	var kills: int = int(data.get("total_kills", 0))
	var integ: int = int(data.get("integrity", GameState.integrity))

	if stars_box != null:
		for i: int in range(stars_box.get_child_count()):
			var tex: TextureRect = stars_box.get_child(i) as TextureRect
			if tex != null:
				tex.texture = STAR_FULL if i < stars else STAR_EMPTY

	if summary_label != null:
		if data.has("duel_summary"):
			summary_label.text = "1V1 BREACH DUEL VICTORY vs %s\n%s  |  WAVES %d/%d  |  STOPPED %d  |  CORE %d%%" % [
				str(data.get("opponent_name", "Rival")).to_upper(),
				str(data.get("duel_summary", "")),
				waves, total_w, kills, integ,
			]
		elif data.has("challenge"):
			var ch_d: Dictionary = data["challenge"] as Dictionary
			var elapsed: int = int(round(float(data.get("elapsed_sec", 0.0))))
			var rw: Dictionary = data.get("challenge_rewards", {})
			summary_label.text = "CHALLENGE: %s  |  TIME %ds  |  WAVES %d/%d  |  STOPPED %d  |  INTEGRITY %d%%\nBUDGET EFF: %d%%  |  SCORE: %d  |  +%d XP / +%d RP" % [
				str(ch_d.get("title", "")).to_upper(), elapsed, waves, total_w, kills, integ,
				int(data.get("budget_eff", 0)), int(data.get("challenge_score", 0)),
				int(rw.get("xp", 0)), int(rw.get("rp", 0))
			]
		else:
			summary_label.text = "WAVES %d/%d  |  ENCOUNTERED %d  |  PREVENTED %d  |  MISSED %d  |  INTEGRITY %d%%" % [
				waves, total_w, GameState.total_threats_encountered, kills, GameState.total_threats_missed, integ
			]
	if defenses_label != null:
		var used: String = ", ".join(GameState.towers_deployed_names) if not GameState.towers_deployed_names.is_empty() else "None"
		defenses_label.text = "DEFENSES DEPLOYED: %s  |  DETECTED STEALTH: %d" % [used, GameState.total_threats_detected]
	if posture_label != null:
		posture_label.text = "STRATEGY REVIEW: %s" % GameState.get_top_vulnerability_takeaway()
	if learned_label != null:
		learned_label.text = "WHAT YOU LEARNED: Defense in depth layers packet rules, Layer-7 WAF inspection, behavioral IDS, rate limiting, patching, and offline backups so one breach never stops the network."


func _ready() -> void:
	continue_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		var nm_v: Node = get_node_or_null("/root/NetworkManager")
		if nm_v != null and bool(nm_v.call("is_multiplayer")):
			nm_v.call("end_match_cleanup")
			UIManager.change_scene("res://scenes/ui/screens/multiplayer_lobby.tscn")
		elif not GameState.active_challenge.is_empty():
			GameState.active_challenge.clear()
			GameState.challenge_upgrades_disabled = false
			GameState.challenge_perfect_network = false
			GameState.challenge_endless = false
			GameState.challenge_seed = 0
			UIManager.change_scene("res://scenes/ui/screens/challenge_screen.tscn")
		elif ProgressManager.last_run_from_campaign:
			ProgressManager.last_run_from_campaign = false
			UIManager.change_scene("res://scenes/ui/screens/campaign_screen.tscn")
		else:
			UIManager.change_scene("res://scenes/ui/screens/map_select.tscn")
	)
	menu_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		var nm_m: Node = get_node_or_null("/root/NetworkManager")
		if nm_m != null:
			nm_m.call("end_match_cleanup")
		UIManager.change_scene("res://scenes/ui/screens/main_menu.tscn")
	)
	continue_btn.grab_focus()
