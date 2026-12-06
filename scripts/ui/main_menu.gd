class_name MainMenu
extends Control

@onready var campaign_btn: Button = $Margin/Split/RightSection/NavScroll/Buttons/CampaignBtn
@onready var defence_btn: Button = $Margin/Split/RightSection/NavScroll/Buttons/DefenceBtn
@onready var profile_btn: Button = $Margin/Split/RightSection/NavScroll/Buttons/ProfileBtn
@onready var settings_btn: Button = $Margin/Split/RightSection/NavScroll/Buttons/SettingsBtn
@onready var credits_btn: Button = $Margin/Split/RightSection/NavScroll/Buttons/CreditsBtn
@onready var quit_btn: Button = $Margin/Split/RightSection/NavScroll/Buttons/QuitBtn

@onready var gallery_btn: Button = $Margin/Split/LeftSection/ToolsRow/GalleryBtn
@onready var lab_btn: Button = $Margin/Split/LeftSection/ToolsRow/LabBtn
@onready var challenges_btn: Button = $Margin/Split/LeftSection/ToolsRow/ChallengesBtn
@onready var research_btn: Button = $Margin/Split/LeftSection/ToolsRow/ResearchBtn
@onready var xp_display: VBoxContainer = $Margin/Split/RightSection/XPDisplay
@onready var packet_layer: Control = $PacketLayer
@onready var main_margin: MarginContainer = $Margin
@onready var led_left: ColorRect = $Margin/Split/LeftSection/StagePanel/StageHBox/RackLeft/LedLeft
@onready var led_right: ColorRect = $Margin/Split/LeftSection/StagePanel/StageHBox/RackRight/LedRight

var _packets: Array[ColorRect] = []
var _speeds: Array[float] = []
var _blink_t: float = 0.0


func _ready() -> void:
	GameState.set_phase(GameState.Phase.MAIN_MENU)
	ModeManager.set_mode(ModeManager.GameMode.NONE)
	ProgressManager.active_campaign_chapter = 0
	ProgressManager.last_run_from_campaign = false
	GameState.active_challenge.clear()
	GameState.challenge_upgrades_disabled = false
	GameState.challenge_perfect_network = false
	GameState.challenge_endless = false
	GameState.challenge_seed = 0
	AudioManager.play_music("build_loop")
	quit_btn.visible = not GameState.is_web()
	_refresh_xp()
	if not ProgressManager.profile_updated.is_connected(_refresh_xp):
		ProgressManager.profile_updated.connect(_refresh_xp)
	_spawn_bg_packets()
	_setup_nav_focus_chain()
	UITokens.apply_blue_button(defence_btn, true)
	UITokens.apply_blue_button(challenges_btn, true)
	UITokens.apply_blue_button(gallery_btn, false)
	UITokens.apply_blue_button(lab_btn, false)
	UITokens.apply_blue_button(research_btn, false)
	UITokens.apply_blue_button(profile_btn, false)
	UITokens.apply_blue_button(settings_btn, false)
	UITokens.apply_blue_button(credits_btn, false)
	_apply_responsive_margins()
	if ResponsiveManager != null and not ResponsiveManager.layout_changed.is_connected(_on_responsive_layout):
		ResponsiveManager.layout_changed.connect(_on_responsive_layout)

	campaign_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		ModeManager.set_mode(ModeManager.GameMode.CAMPAIGN)
		UIManager.change_scene("res://scenes/ui/screens/campaign_screen.tscn")
	)
	defence_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		ModeManager.set_mode(ModeManager.GameMode.DEFENCE)
		GameState.sandbox_mode = false
		UIManager.change_scene("res://scenes/ui/screens/map_select.tscn")
	)
	profile_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		UIManager.push_modal("res://scenes/ui/screens/player_profile.tscn")
	)
	settings_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		UIManager.push_modal("res://scenes/ui/screens/settings_screen.tscn")
	)
	credits_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		UIManager.push_modal("res://scenes/ui/screens/credits_modal.tscn")
	)
	gallery_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		UIManager.push_modal("res://scenes/ui/screens/gallery_screen.tscn")
	)
	lab_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		GameState.sandbox_mode = true
		GameState.selected_level_id = "server_room"
		GameState.selected_level_path = "res://data/waves/level_01.tres"
		ProgressManager.active_campaign_chapter = 0
		ProgressManager.last_run_from_campaign = false
		UIManager.change_scene("res://scenes/levels/level_01.tscn")
	)
	challenges_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		ModeManager.set_mode(ModeManager.GameMode.DEFENCE)
		UIManager.change_scene("res://scenes/ui/screens/challenge_screen.tscn")
	)
	research_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		UIManager.push_modal("res://scenes/ui/screens/research_modal.tscn")
	)
	quit_btn.pressed.connect(_request_exit_confirmation)
	campaign_btn.grab_focus()


func _exit_tree() -> void:
	if ProgressManager.profile_updated.is_connected(_refresh_xp):
		ProgressManager.profile_updated.disconnect(_refresh_xp)
	if ResponsiveManager != null and ResponsiveManager.layout_changed.is_connected(_on_responsive_layout):
		ResponsiveManager.layout_changed.disconnect(_on_responsive_layout)


func _on_responsive_layout(_profile: int, _metrics: Dictionary) -> void:
	_apply_responsive_margins()


func _apply_responsive_margins() -> void:
	if main_margin == null:
		return
	var vp: Vector2 = ResponsiveManager.logical_size if ResponsiveManager != null else get_viewport_rect().size
	var pad_x: int = maxi(24, int((vp.x - 1000.0) * 0.5))
	var pad_y: int = maxi(18, int((vp.y - 560.0) * 0.5))
	main_margin.add_theme_constant_override("margin_left", pad_x)
	main_margin.add_theme_constant_override("margin_right", pad_x)
	main_margin.add_theme_constant_override("margin_top", pad_y)
	main_margin.add_theme_constant_override("margin_bottom", pad_y)


func _request_exit_confirmation() -> void:
	AudioManager.play_sfx("ui_click")
	UIManager.push_modal("res://scenes/ui/components/confirmation_dialog.tscn", {
		"title": "EXIT FIREWALL DEFENDERS",
		"message": "Your profile, XP, and settings are saved locally. Exit to desktop?",
		"confirm_text": "EXIT GAME",
		"cancel_text": "STAY",
		"danger": true,
		"on_confirm": func() -> void: get_tree().quit(),
	})


func _setup_nav_focus_chain() -> void:
	var btns: Array[Button] = [
		campaign_btn, defence_btn,
		profile_btn, settings_btn, credits_btn, quit_btn,
	]
	for i: int in range(btns.size()):
		var b: Button = btns[i]
		b.focus_neighbor_top = btns[posmod(i - 1, btns.size())].get_path()
		b.focus_neighbor_bottom = btns[(i + 1) % btns.size()].get_path()


func _refresh_xp() -> void:
	if xp_display != null and xp_display.has_method("configure"):
		xp_display.call("configure", "OVERALL PROGRESSION", ProgressManager.total_xp, ProgressManager.get_next_level_xp(), UITokens.NEON_CYAN)


func _spawn_bg_packets() -> void:
	if not GameState.animations_enabled() or packet_layer == null:
		return
	for i: int in range(14):
		var pkt: ColorRect = ColorRect.new()
		pkt.size = Vector2(6, 2)
		pkt.color = UITokens.THREAT_RED if (i % 3 == 0) else (UITokens.NEON_PURPLE if (i % 3 == 1) else UITokens.NEON_CYAN)
		pkt.color.a = 0.42
		var vp: Vector2 = get_viewport_rect().size
		pkt.position = Vector2(randf_range(0.0, maxf(vp.x, 320.0)), randf_range(30.0, maxf(vp.y - 30.0, 200.0)))
		pkt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		packet_layer.add_child(pkt)
		_packets.append(pkt)
		_speeds.append(randf_range(20.0, 62.0))


func _process(delta: float) -> void:
	if not GameState.animations_enabled():
		return
	_blink_t += delta
	if led_left != null:
		led_left.visible = fmod(_blink_t, 1.2) < 0.85
	if led_right != null:
		led_right.visible = fmod(_blink_t + 0.5, 1.4) < 0.95
	for i: int in range(_packets.size()):
		var p: ColorRect = _packets[i]
		p.position.x += _speeds[i] * delta
		var wrap_x: float = maxf(get_viewport_rect().size.x + 28.0, 320.0)
		if p.position.x > wrap_x:
			p.position.x = -12.0
