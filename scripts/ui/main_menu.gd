class_name MainMenu
extends Control

@onready var main_margin: MarginContainer = $Margin
@onready var left_section: VBoxContainer = $Margin/Split/LeftSection
@onready var right_section: VBoxContainer = $Margin/Split/RightSection
@onready var stage_panel: PanelContainer = $Margin/Split/LeftSection/StagePanel
@onready var diorama: CyberNetworkDiorama = $Margin/Split/LeftSection/StagePanel/Diorama
@onready var about_panel: PanelContainer = $Margin/Split/LeftSection/AboutPanel
@onready var firewall_lbl: Label = $Margin/Split/LeftSection/LogoPanel/LogoVBox/LogoRow/FirewallText
@onready var defenders_lbl: Label = $Margin/Split/LeftSection/LogoPanel/LogoVBox/LogoRow/DefendersText

@onready var player_card: PlayerProgressCard = $Margin/Split/RightSection/PlayerCard
@onready var campaign_btn: ModeButton = $Margin/Split/RightSection/CampaignBtn
@onready var defence_btn: ModeButton = $Margin/Split/RightSection/DefenceBtn
@onready var multiplayer_btn: ModeButton = $Margin/Split/RightSection/MultiplayerBtn
@onready var profile_btn: MainMenuButton = $Margin/Split/RightSection/NavScroll/Buttons/ProfileBtn
@onready var settings_btn: MainMenuButton = $Margin/Split/RightSection/NavScroll/Buttons/SettingsBtn
@onready var credits_btn: MainMenuButton = $Margin/Split/RightSection/NavScroll/Buttons/CreditsBtn
@onready var quit_btn: MainMenuButton = $Margin/Split/RightSection/NavScroll/Buttons/QuitBtn

@onready var gallery_btn: MainMenuButton = $Margin/Split/LeftSection/ToolsRow/GalleryBtn
@onready var lab_btn: MainMenuButton = $Margin/Split/LeftSection/ToolsRow/LabBtn
@onready var challenges_btn: MainMenuButton = $Margin/Split/LeftSection/ToolsRow/ChallengesBtn
@onready var research_btn: MainMenuButton = $Margin/Split/LeftSection/ToolsRow/ResearchBtn
@onready var packet_layer: Control = $PacketLayer

var _packets: Array[ColorRect] = []
var _speeds: Array[float] = []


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
	if NetworkManager != null:
		NetworkManager.end_match_cleanup()
	AudioManager.play_music("build_loop")
	quit_btn.visible = not GameState.is_web()

	if defenders_lbl != null:
		defenders_lbl.text = "BREAKERS"
	if diorama != null:
		diorama.set_mode("showcase")
	if player_card != null:
		player_card.refresh(false)
	_spawn_bg_packets()
	_setup_nav_focus_chain()
	_apply_responsive_layout()
	if ResponsiveManager != null and not ResponsiveManager.layout_changed.is_connected(_on_responsive_layout):
		ResponsiveManager.layout_changed.connect(_on_responsive_layout)

	var breach_btn := Button.new()
	breach_btn.name = "BreachOpsBtn"
	breach_btn.text = "FIREWALL BREAKERS: RED TEAM OPS (CH 1-2)"
	breach_btn.custom_minimum_size = Vector2(0.0, 44.0)
	breach_btn.add_theme_color_override("font_color", UITokens.THREAT_RED)
	breach_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		AttackManager.selected_mission_path = "res://data/missions/mission_01.tres"
		UIManager.change_scene("res://scenes/levels/breakers_mission.tscn")
	)
	if right_section != null:
		right_section.add_child(breach_btn)
		right_section.move_child(breach_btn, 1)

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
	if multiplayer_btn != null:
		multiplayer_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click")
			ModeManager.set_mode(ModeManager.GameMode.DEFENCE)
			GameState.sandbox_mode = false
			UIManager.change_scene("res://scenes/ui/screens/multiplayer_lobby.tscn")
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
	if ResponsiveManager != null and ResponsiveManager.layout_changed.is_connected(_on_responsive_layout):
		ResponsiveManager.layout_changed.disconnect(_on_responsive_layout)


func _on_responsive_layout(_profile: int, _metrics: Dictionary) -> void:
	_apply_responsive_layout()


func _apply_responsive_layout() -> void:
	var vp: Vector2 = ResponsiveManager.logical_size if ResponsiveManager != null else get_viewport_rect().size
	var prof: int = int(ResponsiveManager.current_profile) if ResponsiveManager != null else 0
	var is_mobile: bool = (prof == 3) or vp.y < 460.0 or vp.x < 720.0
	var is_tablet: bool = (prof == 2) or (vp.x < 880.0 and not is_mobile)

	if main_margin != null:
		var pad_x: int = maxi(16 if is_mobile else 28, int((vp.x - 1120.0) * 0.5))
		var pad_y: int = maxi(12 if is_mobile else 20, int((vp.y - 600.0) * 0.5))
		main_margin.add_theme_constant_override("margin_left", pad_x)
		main_margin.add_theme_constant_override("margin_right", pad_x)
		main_margin.add_theme_constant_override("margin_top", pad_y)
		main_margin.add_theme_constant_override("margin_bottom", pad_y)

	if left_section != null and right_section != null:
		left_section.size_flags_stretch_ratio = 1.05 if is_mobile else 1.22
		right_section.size_flags_stretch_ratio = 1.0

	var title_sz: int = 18 if is_mobile else (21 if is_tablet else 24)
	if firewall_lbl != null:
		firewall_lbl.add_theme_font_size_override("font_size", title_sz)
	if defenders_lbl != null:
		defenders_lbl.add_theme_font_size_override("font_size", title_sz)

	if about_panel != null:
		about_panel.visible = vp.y >= 430.0
	if diorama != null:
		diorama.custom_minimum_size.y = 120.0 if is_mobile else 180.0
	if player_card != null:
		player_card.set_compact(is_mobile or is_tablet)
	for mb: ModeButton in [campaign_btn, defence_btn, multiplayer_btn]:
		if mb != null:
			mb.set_compact(is_mobile or is_tablet)
	for ub: MainMenuButton in [profile_btn, settings_btn, credits_btn, quit_btn, gallery_btn, lab_btn, challenges_btn, research_btn]:
		if ub != null:
			ub.set_compact(is_mobile)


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
		campaign_btn, defence_btn, multiplayer_btn,
		profile_btn, settings_btn, credits_btn, quit_btn,
	]
	for i: int in range(btns.size()):
		var b: Button = btns[i]
		b.focus_neighbor_top = btns[posmod(i - 1, btns.size())].get_path()
		b.focus_neighbor_bottom = btns[(i + 1) % btns.size()].get_path()


func _spawn_bg_packets() -> void:
	if not GameState.animations_enabled() or packet_layer == null:
		return
	for i: int in range(8):
		var pkt: ColorRect = ColorRect.new()
		pkt.size = Vector2(5, 2)
		pkt.color = UITokens.THREAT_RED if (i % 4 == 0) else UITokens.BLUE_LIGHT
		pkt.color.a = 0.25
		var vp: Vector2 = get_viewport_rect().size
		pkt.position = Vector2(randf_range(0.0, maxf(vp.x, 320.0)), randf_range(30.0, maxf(vp.y - 30.0, 200.0)))
		pkt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		packet_layer.add_child(pkt)
		_packets.append(pkt)
		_speeds.append(randf_range(16.0, 42.0))


func _process(delta: float) -> void:
	if not GameState.animations_enabled():
		return
	for i: int in range(_packets.size()):
		var p: ColorRect = _packets[i]
		p.position.x += _speeds[i] * delta
		var wrap_x: float = maxf(get_viewport_rect().size.x + 28.0, 320.0)
		if p.position.x > wrap_x:
			p.position.x = -12.0
