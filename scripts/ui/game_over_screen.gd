class_name GameOverScreen
extends Control

@onready var waves_label: Label = $Center/Panel/VBox/WavesLabel
@onready var takeaway_label: Label = $Center/Panel/VBox/TakeawayLabel
@onready var glitch_layer: Control = $GlitchLayer
@onready var retry_btn: Button = $Center/Panel/VBox/Buttons/RetryBtn
@onready var menu_btn: Button = $Center/Panel/VBox/Buttons/MenuBtn

var _glitch_timer: float = 0.0


func setup(data: Dictionary) -> void:
	var waves: int = int(data.get("waves_survived", 0))
	var total_w: int = int(data.get("total_waves", GameState.total_waves))
	if waves_label != null:
		if data.has("duel_summary"):
			waves_label.text = "1V1 BREACH DUEL DEFEAT vs %s  |  WAVES %d/%d  |  PREVENTED %d" % [
				str(data.get("opponent_name", "Rival")).to_upper(), waves, total_w, GameState.total_kills
			]
		else:
			waves_label.text = "WAVES %d/%d  |  PREVENTED %d  |  MISSED %d" % [
				waves, total_w, GameState.total_kills, GameState.total_threats_missed
			]
	if takeaway_label != null:
		takeaway_label.text = "WEAKNESS & FIX: %s\nWHAT YOU LEARNED: Layer specialized controls—WAF stops SQLi, Rate Limiter stops DDoS, IDS exposes Trojans, and Backup Vault restores Ransomware locks." % GameState.get_top_vulnerability_takeaway()


func _ready() -> void:
	var nm_go: Node = get_node_or_null("/root/NetworkManager")
	var in_mp: bool = nm_go != null and bool(nm_go.call("is_multiplayer"))
	if in_mp:
		retry_btn.text = "RETURN TO LOBBY"
	retry_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		if nm_go != null and bool(nm_go.call("is_multiplayer")):
			nm_go.call("end_match_cleanup")
			UIManager.change_scene("res://scenes/ui/screens/multiplayer_lobby.tscn")
		else:
			UIManager.change_scene("res://scenes/levels/level_01.tscn")
	)
	menu_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		if nm_go != null:
			nm_go.call("end_match_cleanup")
		GameState.active_challenge.clear()
		GameState.challenge_upgrades_disabled = false
		GameState.challenge_perfect_network = false
		GameState.challenge_endless = false
		GameState.challenge_seed = 0
		UIManager.change_scene("res://scenes/ui/screens/main_menu.tscn")
	)
	retry_btn.grab_focus()


func _process(delta: float) -> void:
	if not GameState.full_animations_enabled() or glitch_layer == null:
		return
	_glitch_timer += delta
	if _glitch_timer >= 0.14:
		_glitch_timer = 0.0
		for child: Node in glitch_layer.get_children():
			if child is ColorRect:
				(child as ColorRect).position.x = randf_range(-12.0, 12.0)
