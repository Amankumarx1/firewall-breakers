class_name GameplayUI
extends Control

const TOWER_SLOT_SCENE: PackedScene = preload("res://scenes/ui/components/tower_slot.tscn")

# Zone A — Top HUD
@onready var integrity_bar: ProgressBar = $TopHud/Margin/HBox/IntegrityBox/BarRow/IntegrityBar
@onready var integrity_label: Label = $TopHud/Margin/HBox/IntegrityBox/BarRow/IntegrityValue
@onready var patch_val_label: Label = $TopHud/Margin/HBox/PatchBox/PatchVal
@onready var wave_num_label: Label = $TopHud/Margin/HBox/WaveBox/WaveNumLabel
@onready var wave_total_label: Label = $TopHud/Margin/HBox/WaveBox/WaveTotalLabel
@onready var left_label: Label = $TopHud/Margin/HBox/EnemyBox/LeftLabel
@onready var enemies_info_btn: Button = $TopHud/Margin/HBox/ThreatsBtn
@onready var speed_btn: Button = $TopHud/Margin/HBox/SpeedBtn
@onready var exit_btn: Button = $TopHud/Margin/HBox/ExitBtn
@onready var pause_btn: Button = $TopHud/Margin/HBox/PauseBtn

# Zone C — Tower Dock (Section A: 5 Core Cards, Section B: Contextual Inspector)
@onready var slots_row: HBoxContainer = $TowerDock/Margin/DockHBox/SelectionSection/SlotsScroll/SlotsRow
@onready var more_btn: Button = $TowerDock/Margin/DockHBox/SelectionSection/MoreBtn
@onready var drawer_buttons_col: VBoxContainer = $TowerDock/Margin/DockHBox/SelectionSection/DrawerButtonsCol
@onready var insp_toggle_btn: Button = $TowerDock/Margin/DockHBox/SelectionSection/DrawerButtonsCol/InspToggleBtn
@onready var em_toggle_btn: Button = $TowerDock/Margin/DockHBox/SelectionSection/DrawerButtonsCol/EmToggleBtn
@onready var inspector_section: PanelContainer = $TowerDock/Margin/DockHBox/InspectorSection
@onready var sep_dock: ColorRect = $TowerDock/Margin/DockHBox/SepDock
@onready var top_hud: PanelContainer = $TopHud
@onready var tower_dock: PanelContainer = $TowerDock
@onready var integrity_title_lbl: Label = $TopHud/Margin/HBox/IntegrityBox/TitleRow/IntegrityTitle
@onready var patch_tag_lbl: Label = $TopHud/Margin/HBox/PatchBox/PatchTag
@onready var wave_prefix_lbl: Label = $TopHud/Margin/HBox/WaveBox/WavePrefix
@onready var enemy_box: HBoxContainer = $TopHud/Margin/HBox/EnemyBox

var _mobile_inspector_open: bool = false
var _mobile_em_open: bool = false
var _learn_panel: PanelContainer = null
var _learn_title: Label = null
var _learn_body: Label = null
var _learn_meta: Label = null
var _learn_toggle_btn: Button = null
var _insp_brief_btn: Button = null
var _learn_timer: float = 0.0

@onready var inspector_title: Label = $TowerDock/Margin/DockHBox/InspectorSection/VBox/Header/TitleLabel
@onready var inspector_sub: Label = $TowerDock/Margin/DockHBox/InspectorSection/VBox/Header/SubLabel
@onready var inspector_icon: TextureRect = $TowerDock/Margin/DockHBox/InspectorSection/VBox/Header/IconRect
@onready var inspector_body: Label = $TowerDock/Margin/DockHBox/InspectorSection/VBox/BodyLabel
@onready var inspector_stats: Label = $TowerDock/Margin/DockHBox/InspectorSection/VBox/StatsLabel
@onready var inspector_actions: HBoxContainer = $TowerDock/Margin/DockHBox/InspectorSection/VBox/ActionsRow
@onready var target_btn: Button = $TowerDock/Margin/DockHBox/InspectorSection/VBox/ActionsRow/TargetBtn
@onready var upgrade_btn: Button = $TowerDock/Margin/DockHBox/InspectorSection/VBox/ActionsRow/UpgradeBtn
@onready var patch_upg_btn: Button = $TowerDock/Margin/DockHBox/InspectorSection/VBox/ActionsRow/PatchUpgBtn
@onready var sell_btn: Button = $TowerDock/Margin/DockHBox/InspectorSection/VBox/ActionsRow/SellBtn
@onready var cancel_inspect_btn: Button = $TowerDock/Margin/DockHBox/InspectorSection/VBox/ActionsRow/CancelBtn
@onready var emrg_patch_btn: Button = $TowerDock/Margin/DockHBox/InspectorSection/VBox/ActionsRow/EmrgPatchBtn
@onready var isolate_btn: Button = $TowerDock/Margin/DockHBox/InspectorSection/VBox/ActionsRow/IsolateBtn

# Sandbox Lab Bar
@onready var sandbox_bar: PanelContainer = $SandboxBar
@onready var sandbox_route_btn: Button = $SandboxBar/HBox/RouteBtn
@onready var sandbox_spawns_row: HBoxContainer = $SandboxBar/HBox/SpawnsRow
@onready var emergency_bar: PanelContainer = $EmergencyBar
@onready var em_isolate_btn: Button = $EmergencyBar/HBox/EmIsolateBtn
@onready var em_filter_btn: Button = $EmergencyBar/HBox/EmFilterBtn
@onready var em_patch_btn: Button = $EmergencyBar/HBox/EmPatchBtn
@onready var em_recover_btn: Button = $EmergencyBar/HBox/EmRecoverBtn
@onready var em_scan_btn: Button = $EmergencyBar/HBox/EmScanBtn
@onready var em_research_btn: Button = $EmergencyBar/HBox/EmResearchBtn

# Battlefield floating non-intrusive widgets
@onready var start_wave_btn: Button = $StartWaveBtn
@onready var forecast_btn: Button = $ForecastBtn
@onready var next_wave_panel: PanelContainer = $NextWavePanel
@onready var next_wave_label: Label = $NextWavePanel/NextWaveLabel
@onready var soc_panel: PanelContainer = $SocLogPanel
@onready var soc_label: Label = $SocLogPanel/SocLabel
@onready var toast_panel: PanelContainer = $ToastPanel
@onready var toast_label: Label = $ToastPanel/HBox/ToastLabel
@onready var wave_banner: PanelContainer = $WaveBanner
@onready var wave_banner_label: Label = $WaveBanner/Label

@onready var confirm_modal: Control = $RoomConfirmModal
@onready var confirm_label: Label = $RoomConfirmModal/Center/Panel/VBox/ConfirmLabel
@onready var confirm_yes_btn: Button = $RoomConfirmModal/Center/Panel/VBox/Buttons/YesBtn
@onready var confirm_no_btn: Button = $RoomConfirmModal/Center/Panel/VBox/Buttons/NoBtn

var _selected_tower: TowerBase = null
var _selected_enemy: EnemyBase = null
var _selected_gateway_id: String = ""
var _pending_td: TowerData = null
var _sandbox_routes: Array[String] = ["north", "east", "south", "west"]
var _sandbox_route_idx: int = 0
var _toast_timer: float = 0.0
var _banner_timer: float = 0.0
var _soc_timer: float = 0.0
var _soc_cooldown: float = 0.0
var _pending_room_action: String = ""
var _confirm_paused_lock: bool = false
var _insp_refresh_accum: float = 0.0
var _integrity_fill_style: StyleBoxFlat = null
var _towers_built_count: int = 0
var _distinct_towers_built: Dictionary = {}

# Widescreen desktop tactical rails (inspired by Mission Objectives / Threat Forecast / Target Intel / Mission Log)
var _left_rail: VBoxContainer = null
var _right_rail: VBoxContainer = null
var _obj_checks: Array[Label] = []
var _fc_card_icon: TextureRect = null
var _fc_card_title: Label = null
var _fc_card_desc: Label = null
var _intel_icon: TextureRect = null
var _intel_title: Label = null
var _intel_sub: Label = null
var _intel_services: Label = null
var _intel_risk_lbl: Label = null
var _intel_risk_bars: Array[ColorRect] = []
var _intel_gw_btns: Dictionary = {}
var _intel_action_1: Button = null
var _intel_action_2: Button = null
var _mission_log_vbox: VBoxContainer = null
var _mission_log_entries: Array[Dictionary] = []
var _mp_panel: PanelContainer = null
var _mp_status_lbl: Label = null
var _em_cooldowns: Dictionary = {
	"isolate": 0.0,
	"traffic_filter": 0.0,
	"rapid_patch": 0.0,
	"backup_recovery": 0.0,
	"security_scan": 0.0,
}
const EM_BASE_COOLDOWNS: Dictionary = {
	"isolate": 24.0,
	"traffic_filter": 20.0,
	"rapid_patch": 22.0,
	"backup_recovery": 30.0,
	"security_scan": 18.0,
}
const EM_BASE_LABELS: Dictionary = {
	"isolate": "ISOLATE",
	"traffic_filter": "FILTER",
	"rapid_patch": "PATCH -1P",
	"backup_recovery": "RECOVER",
	"security_scan": "SEC SCAN",
}


func _ready() -> void:
	_populate_tower_dock()
	_connect_signals()
	_update_integrity(GameState.integrity, GameState.MAX_INTEGRITY)
	_update_patch_points(GameState.patch_points, 0)
	_update_wave(GameState.current_wave, GameState.total_waves)
	_update_enemies_left(0)
	_update_speed(GameState.speed_multiplier)
	_setup_sandbox_bar()
	_setup_emergency_bar()
	_setup_learning_overlay()
	_setup_command_rails()
	_apply_blue_team_theme()
	_refresh_inspector()
	_refresh_objectives()
	_refresh_target_intel()
	var glm: Node = get_node_or_null("/root/GameplayLearningManager")
	if glm != null:
		glm.call("reset_session_tracking")
		if not glm.is_connected("concept_brief_updated", _on_concept_brief_updated):
			glm.connect("concept_brief_updated", _on_concept_brief_updated)
		if not glm.is_connected("threat_intel_introduced", _on_threat_intel_introduced):
			glm.connect("threat_intel_introduced", _on_threat_intel_introduced)
	if insp_toggle_btn != null:
		insp_toggle_btn.pressed.connect(_on_insp_toggle_pressed)
	if em_toggle_btn != null:
		em_toggle_btn.pressed.connect(_on_em_toggle_pressed)
	var rmgr: Node = get_node_or_null("/root/ResponsiveManager")
	if rmgr != null:
		rmgr.connect("layout_changed", _on_responsive_layout_changed)
		_apply_responsive_profile(int(rmgr.get("current_profile")), rmgr.get("safe_margins") as Dictionary)
	call_deferred("_refresh_next_wave_preview")
	call_deferred("_refresh_target_intel")
	call_deferred("_refresh_forecast_rail")
	call_deferred("_sync_initial_wave_hud")


func _setup_emergency_bar() -> void:
	if emergency_bar == null:
		return
	emergency_bar.visible = not GameState.sandbox_mode
	if GameState.sandbox_mode:
		return
	em_isolate_btn.pressed.connect(_trigger_em_action.bind("isolate"))
	em_filter_btn.pressed.connect(_trigger_em_action.bind("traffic_filter"))
	em_patch_btn.pressed.connect(_trigger_em_action.bind("rapid_patch"))
	em_recover_btn.pressed.connect(_trigger_em_action.bind("backup_recovery"))
	em_scan_btn.pressed.connect(_trigger_em_action.bind("security_scan"))
	em_research_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		UIManager.push_modal("res://scenes/ui/screens/research_modal.tscn")
	)
	_refresh_emergency_buttons()


func _trigger_em_action(action_id: String) -> void:
	if float(_em_cooldowns.get(action_id, 0.0)) > 0.0:
		return
	var spawner: Node = get_tree().get_first_node_in_group("wave_spawner_group")
	if spawner == null or not spawner.has_method("trigger_emergency_action"):
		return
	var res: Dictionary = spawner.call("trigger_emergency_action", action_id)
	if not bool(res.get("ok", false)):
		_show_toast(str(res.get("msg", "Action unavailable.")), true)
		return
	var cd: float = float(EM_BASE_COOLDOWNS.get(action_id, 20.0))
	if ResearchCatalog.has_research("ir_emrg_cd"):
		cd *= 0.82
	_em_cooldowns[action_id] = cd
	_show_toast(str(res.get("msg", "Action activated!")), false)
	_refresh_emergency_buttons()


func _refresh_emergency_buttons() -> void:
	if emergency_bar == null or not emergency_bar.visible:
		return
	var map_btns: Dictionary = {
		"isolate": em_isolate_btn,
		"traffic_filter": em_filter_btn,
		"rapid_patch": em_patch_btn,
		"backup_recovery": em_recover_btn,
		"security_scan": em_scan_btn,
	}
	for aid: String in map_btns.keys():
		var b: Button = map_btns[aid] as Button
		var rem: float = float(_em_cooldowns.get(aid, 0.0))
		if rem > 0.0:
			b.text = "%ds" % int(ceil(rem))
			b.disabled = true
		else:
			b.text = str(EM_BASE_LABELS.get(aid, aid))
			b.disabled = (aid == "rapid_patch" and not GameState.can_afford_patch(1))
	em_research_btn.text = "RES (%d)" % ProgressManager.research_points


func _setup_sandbox_bar() -> void:
	if sandbox_bar == null:
		return
	sandbox_bar.visible = GameState.sandbox_mode
	if not GameState.sandbox_mode:
		return
	if start_wave_btn != null:
		start_wave_btn.visible = false
	if forecast_btn != null:
		forecast_btn.visible = false
	sandbox_route_btn.text = "GW: %s" % _sandbox_routes[_sandbox_route_idx].to_upper()
	sandbox_route_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_sandbox_route_idx = (_sandbox_route_idx + 1) % _sandbox_routes.size()
		sandbox_route_btn.text = "GW: %s" % _sandbox_routes[_sandbox_route_idx].to_upper()
	)
	for c: Node in sandbox_spawns_row.get_children():
		c.queue_free()
	for ed: EnemyData in GameState.get_main_enemies():
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(68, 26)
		btn.add_theme_font_size_override("font_size", 9)
		btn.text = ed.display_name.split(" ")[0].to_upper()
		var eid: String = ed.id
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click")
			Events.sandbox_spawn_requested.emit(eid, _sandbox_routes[_sandbox_route_idx])
		)
		sandbox_spawns_row.add_child(btn)


func _populate_tower_dock() -> void:
	for c: Node in slots_row.get_children():
		c.queue_free()
	var catalog: Array[TowerData] = GameState.get_tower_catalog()
	var core_count: int = mini(5, catalog.size())
	for i: int in range(core_count):
		var td: TowerData = catalog[i]
		var slot: TowerSlot = TOWER_SLOT_SCENE.instantiate() as TowerSlot
		slots_row.add_child(slot)
		slot.setup(td, i + 1)
		slot.tower_slot_pressed.connect(_on_slot_pressed)


func _connect_signals() -> void:
	Events.integrity_changed.connect(_update_integrity)
	Events.patch_points_changed.connect(_update_patch_points)
	Events.budget_changed.connect(_on_budget_changed)
	Events.wave_started.connect(_on_wave_started)
	Events.wave_cleared.connect(_on_wave_cleared)
	Events.enemies_remaining_changed.connect(_update_enemies_left)
	Events.speed_changed.connect(_update_speed)
	Events.toast_requested.connect(_show_toast)
	Events.soc_log_emitted.connect(_on_soc_log)

	Events.build_mode_entered.connect(_on_build_mode_entered)
	Events.build_mode_exited.connect(_on_build_mode_exited)
	Events.tower_selected.connect(_on_tower_selected)
	Events.tower_deselected.connect(_on_tower_deselected)
	Events.enemy_selected.connect(_on_enemy_selected)
	Events.enemy_deselected.connect(_on_enemy_deselected)
	Events.gateway_selected.connect(_on_gateway_selected)
	Events.gateway_deselected.connect(_on_gateway_deselected)
	Events.tower_placed.connect(_on_tower_placed_hud)
	Events.route_status_changed.connect(_on_route_status_changed_hud)
	Events.tower_upgraded.connect(_on_tower_upgraded)
	Events.boss_spawned.connect(_on_boss_spawned)
	var nm: Node = get_node_or_null("/root/NetworkManager")
	if nm != null and not nm.is_connected("opponent_status_updated", _on_mp_opponent_updated):
		nm.connect("opponent_status_updated", _on_mp_opponent_updated)

	start_wave_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		Events.request_start_wave.emit()
	)
	forecast_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		var spw: Node = get_tree().get_first_node_in_group("wave_spawner_group")
		if spw != null and spw.has_method("request_forecast_for_next_wave"):
			spw.call("request_forecast_for_next_wave")
	)
	speed_btn.pressed.connect(func() -> void:
		var nm_spd: Node = get_node_or_null("/root/NetworkManager")
		if nm_spd != null and bool(nm_spd.call("is_multiplayer")):
			Events.toast_requested.emit("Speed locked to 1X in Multiplayer.", false)
			return
		AudioManager.play_sfx("ui_click")
		GameState.toggle_speed()
	)
	pause_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		UIManager.push_modal("res://scenes/ui/screens/pause_menu.tscn")
	)
	exit_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_open_room_confirm("exit_room", "Exit this room and return to Room Selection?")
	)
	confirm_no_btn.pressed.connect(_close_room_confirm)
	confirm_yes_btn.pressed.connect(_confirm_room_action)
	more_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		Events.request_toggle_build_panel.emit()
	)
	enemies_info_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		UIManager.push_modal("res://scenes/ui/screens/enemy_info.tscn")
	)

	# Inspector action buttons
	target_btn.pressed.connect(func() -> void:
		if _selected_tower != null and is_instance_valid(_selected_tower):
			AudioManager.play_sfx("ui_click")
			var bm_t: BuildManager = get_tree().get_first_node_in_group("build_manager_group") as BuildManager
			if bm_t != null:
				bm_t.cycle_targeting_checked(_selected_tower)
			else:
				_selected_tower.cycle_targeting_mode()
			_refresh_inspector()
			_refresh_target_intel()
	)
	upgrade_btn.pressed.connect(func() -> void:
		if _selected_tower != null and is_instance_valid(_selected_tower):
			var bm_u: BuildManager = get_tree().get_first_node_in_group("build_manager_group") as BuildManager
			var ok_u: bool = bm_u.upgrade_tower_checked(_selected_tower, false) if bm_u != null else _selected_tower.upgrade()
			if ok_u:
				_refresh_inspector()
				_refresh_target_intel()
	)
	patch_upg_btn.pressed.connect(func() -> void:
		if _selected_tower != null and is_instance_valid(_selected_tower):
			var bm_p: BuildManager = get_tree().get_first_node_in_group("build_manager_group") as BuildManager
			var ok_p: bool = bm_p.upgrade_tower_checked(_selected_tower, true) if bm_p != null else _selected_tower.upgrade_with_patch_points()
			if ok_p:
				_refresh_inspector()
				_refresh_target_intel()
	)
	sell_btn.pressed.connect(func() -> void:
		if _selected_tower != null and is_instance_valid(_selected_tower):
			var bm: BuildManager = get_tree().get_first_node_in_group("build_manager_group") as BuildManager
			if bm != null:
				bm.sell_tower(_selected_tower)
			_selected_tower = null
			_refresh_inspector()
	)
	cancel_inspect_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		Events.build_mode_exited.emit()
	)
	emrg_patch_btn.pressed.connect(func() -> void:
		Events.emergency_patch_requested.emit()
		_refresh_inspector()
	)
	isolate_btn.pressed.connect(func() -> void:
		Events.isolate_gateway_requested.emit()
		_refresh_inspector()
	)
	if inspector_actions != null:
		_insp_brief_btn = Button.new()
		_insp_brief_btn.custom_minimum_size = Vector2(54, 26)
		_insp_brief_btn.add_theme_font_size_override("font_size", 9)
		_insp_brief_btn.text = "INFO"
		_insp_brief_btn.visible = false
		_insp_brief_btn.pressed.connect(_on_insp_brief_pressed)
		inspector_actions.add_child(_insp_brief_btn)
		UITokens.apply_blue_button(_insp_brief_btn, false)


func _apply_blue_team_theme() -> void:
	var blue_panel: StyleBoxFlat = UITokens.make_panel_box(Color("#071528"), Color("#166CE0"), 2, 5, 8.0, 6.0)
	var blue_elev: StyleBoxFlat = UITokens.make_panel_box(Color("#0A1D38"), Color("#00D4FF"), 2, 5, 8.0, 6.0)
	for pnl: PanelContainer in [inspector_section, emergency_bar, sandbox_bar, next_wave_panel, soc_panel, wave_banner]:
		if pnl != null:
			pnl.add_theme_stylebox_override("panel", blue_elev if pnl in [emergency_bar, wave_banner] else blue_panel)
	if top_hud != null:
		var hud_box: StyleBoxFlat = StyleBoxFlat.new()
		hud_box.bg_color = Color("#061325")
		hud_box.border_width_bottom = 2
		hud_box.border_color = Color("#00BFFF")
		top_hud.add_theme_stylebox_override("panel", hud_box)
	if tower_dock != null:
		var dock_box: StyleBoxFlat = StyleBoxFlat.new()
		dock_box.bg_color = Color("#061325")
		dock_box.border_width_top = 2
		dock_box.border_color = Color("#00BFFF")
		tower_dock.add_theme_stylebox_override("panel", dock_box)
	if integrity_bar != null:
		var bar_bg: StyleBoxFlat = UITokens.make_panel_box(Color("#040D1B"), Color("#1A4B7C"), 1, 3, 0.0, 0.0)
		var bar_fill: StyleBoxFlat = UITokens.make_panel_box(Color("#2EE67A"), Color("#80FFB0"), 1, 2, 0.0, 0.0)
		integrity_bar.add_theme_stylebox_override("background", bar_bg)
		integrity_bar.add_theme_stylebox_override("fill", bar_fill)
	UITokens.apply_blue_button(start_wave_btn, true)
	if start_wave_btn != null:
		var cta_norm: StyleBoxFlat = UITokens.make_panel_box(Color("#0984E3"), Color("#00E5FF"), 2, 5, 10.0, 6.0)
		var cta_hov: StyleBoxFlat = UITokens.make_panel_box(Color("#1BA1FF"), Color("#80F3FF"), 2, 5, 10.0, 6.0)
		start_wave_btn.add_theme_stylebox_override("normal", cta_norm)
		start_wave_btn.add_theme_stylebox_override("hover", cta_hov)
		start_wave_btn.add_theme_color_override("font_color", Color.WHITE)
	UITokens.apply_blue_button(forecast_btn, false)
	UITokens.apply_blue_button(more_btn, false)
	UITokens.apply_blue_button(enemies_info_btn, false)
	UITokens.apply_blue_button(speed_btn, false)
	UITokens.apply_blue_button(pause_btn, false)
	UITokens.apply_blue_button(exit_btn, false)
	UITokens.apply_blue_button(upgrade_btn, true)
	UITokens.apply_blue_button(emrg_patch_btn, true)
	if wave_banner_label != null:
		wave_banner_label.add_theme_color_override("font_color", UITokens.BLUE_LIGHT)


func _setup_learning_overlay() -> void:
	_learn_toggle_btn = Button.new()
	_learn_toggle_btn.text = "CONCEPT BRIEF"
	_learn_toggle_btn.add_theme_font_size_override("font_size", 9)
	_learn_toggle_btn.custom_minimum_size = Vector2(106, 24)
	_learn_toggle_btn.position = Vector2(12, 92)
	_learn_toggle_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		if _learn_panel != null:
			_learn_panel.visible = not _learn_panel.visible
			_learn_timer = 14.0 if _learn_panel.visible else 0.0
	)
	add_child(_learn_toggle_btn)
	UITokens.apply_blue_button(_learn_toggle_btn, false)

	_learn_panel = PanelContainer.new()
	_learn_panel.visible = false
	_learn_panel.custom_minimum_size = Vector2(310, 0)
	_learn_panel.size = Vector2(330, 145)
	_learn_panel.position = Vector2(12, 120)
	_learn_panel.add_theme_stylebox_override("panel", UITokens.make_panel_box(UITokens.BLUE_ELEVATED, UITokens.BLUE_PRIMARY, 2, 5, 10.0, 8.0))
	add_child(_learn_panel)

	var lv: VBoxContainer = VBoxContainer.new()
	lv.add_theme_constant_override("separation", 4)
	_learn_panel.add_child(lv)

	var hrow: HBoxContainer = HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 6)
	lv.add_child(hrow)

	_learn_title = Label.new()
	_learn_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_learn_title.add_theme_font_size_override("font_size", 11)
	_learn_title.add_theme_color_override("font_color", UITokens.BLUE_LIGHT)
	_learn_title.text = "BLUE TEAM CONCEPT BRIEF"
	hrow.add_child(_learn_title)

	var close_b: Button = Button.new()
	close_b.text = "X"
	close_b.custom_minimum_size = Vector2(24, 20)
	close_b.add_theme_font_size_override("font_size", 9)
	close_b.pressed.connect(func() -> void:
		_learn_panel.visible = false
		_learn_timer = 0.0
	)
	hrow.add_child(close_b)
	UITokens.apply_blue_button(close_b, false)

	_learn_body = Label.new()
	_learn_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_learn_body.add_theme_font_size_override("font_size", 10)
	_learn_body.add_theme_color_override("font_color", UITokens.BLUE_TEXT)
	lv.add_child(_learn_body)

	_learn_meta = Label.new()
	_learn_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_learn_meta.add_theme_font_size_override("font_size", 9)
	_learn_meta.add_theme_color_override("font_color", UITokens.BLUE_TEXT_SEC)
	lv.add_child(_learn_meta)


func _show_learning_card(title_s: String, body_s: String, meta_s: String, duration_s: float = 11.0) -> void:
	if _learn_panel == null:
		return
	_learn_title.text = title_s
	_learn_body.text = body_s
	_learn_meta.text = meta_s
	var rmgr: Node = get_node_or_null("/root/ResponsiveManager")
	var prof: int = int(rmgr.get("current_profile")) if rmgr != null else 0
	if prof != 3: # Keep phones clean unless user explicitly opens BRIEF
		_learn_panel.visible = true
		_learn_timer = duration_s


func _on_concept_brief_updated(brief: Dictionary) -> void:
	if brief.is_empty():
		return
	_show_learning_card(
		"%s · %s" % [str(brief.get("stage", "BLUE TEAM")), str(brief.get("title", ""))],
		"%s\n%s" % [str(brief.get("definition", "")), str(brief.get("why_it_matters", ""))],
		str(brief.get("defence_link", "")),
		12.0
	)


func _on_threat_intel_introduced(intel: Dictionary) -> void:
	if intel.is_empty():
		return
	_show_learning_card(
		"NEW THREAT · %s (%s)" % [str(intel.get("title", "")).to_upper(), str(intel.get("category", ""))],
		"%s\nBEHAVIOR: %s" % [str(intel.get("represents", "")), str(intel.get("in_game_behavior", ""))],
		"COUNTERS: %s | REAL WORLD: %s" % [str(intel.get("counters", "")), str(intel.get("real_world", ""))],
		13.0
	)


func _on_insp_brief_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	var glm: Node = get_node_or_null("/root/GameplayLearningManager")
	if glm == null:
		return
	var td_ctx: TowerData = _pending_td
	if _selected_tower != null and is_instance_valid(_selected_tower):
		td_ctx = _selected_tower.data
	if td_ctx != null:
		var tcur: Dictionary = glm.call("get_tower_curriculum", td_ctx.id) as Dictionary
		if not tcur.is_empty():
			ProgressManager.record_concept_encounter("def_tower:" + td_ctx.id, "defence")
			_show_learning_card(
				"CONTROL BRIEF · %s" % str(tcur["title"]),
				"WHAT IT IS: %s\nSOLVES: %s\nHOW IT WORKS: %s\nCOUNTERS: %s" % [
					str(tcur["what_it_is"]), str(tcur["problem_solved"]), str(tcur["in_game_mechanic"]), str(tcur["counters"])
				],
				"LIMITS: %s | REAL WORLD: %s" % [str(tcur["cannot_counter"]), str(tcur["real_world"])],
				18.0
			)
			_learn_panel.visible = true
			return
	if _selected_enemy != null and is_instance_valid(_selected_enemy) and _selected_enemy.data != null:
		var ecur: Dictionary = glm.call("get_enemy_curriculum", _selected_enemy.data.id) as Dictionary
		if not ecur.is_empty():
			ProgressManager.record_concept_encounter("def_enemy:" + _selected_enemy.data.id, "defence")
			_show_learning_card(
				"THREAT BRIEF · %s" % str(ecur["title"]).to_upper(),
				"%s\nIN-GAME: %s\nRISK: %s" % [str(ecur["represents"]), str(ecur["in_game_behavior"]), str(ecur["why_dangerous"])],
				"COUNTERS: %s | REAL WORLD: %s" % [str(ecur["counters"]), str(ecur["real_world"])],
				18.0
			)
			_learn_panel.visible = true


func _refresh_inspector() -> void:
	if inspector_title == null:
		return
	target_btn.visible = false
	upgrade_btn.visible = false
	patch_upg_btn.visible = false
	sell_btn.visible = false
	cancel_inspect_btn.visible = false
	emrg_patch_btn.visible = false
	isolate_btn.visible = false
	if _insp_brief_btn != null:
		_insp_brief_btn.visible = false

	var glm: Node = get_node_or_null("/root/GameplayLearningManager")
	if _selected_tower != null and is_instance_valid(_selected_tower) and _selected_tower.data != null:
		var td: TowerData = _selected_tower.data
		var lv: int = _selected_tower.level
		var tcur: Dictionary = glm.call("get_tower_curriculum", td.id) as Dictionary if glm != null else {}
		inspector_icon.visible = true
		inspector_icon.texture = td.icon_texture
		inspector_title.text = td.display_name
		inspector_sub.text = "LV %d / 3 · %s" % [lv, td.role]
		if lv == 2 and not td.upgrade_lv3_special_note.is_empty():
			inspector_body.text = td.upgrade_lv3_special_note
		elif not tcur.is_empty():
			inspector_body.text = "Stops: %s | Limits: %s" % [str(tcur.get("counters", "")), str(tcur.get("cannot_counter", td.real_world_idea))]
		else:
			inspector_body.text = td.real_world_idea
		var cd_sec: float = 1.0 / maxf(0.1, _selected_tower.get_effective_fire_rate())
		inspector_stats.text = "DMG %.0f | RNG %.1f | CD %.2fs" % [
			_selected_tower.get_effective_damage(),
			_selected_tower.get_effective_range_tiles(),
			cd_sec,
		]
		target_btn.visible = true
		target_btn.text = "TGT:%s" % _selected_tower.get_targeting_label()
		target_btn.disabled = (td.aoe_radius > 0.0 or td.restores_disabled or td.strips_armor)
		if _insp_brief_btn != null:
			_insp_brief_btn.visible = true

		upgrade_btn.visible = true
		patch_upg_btn.visible = true
		if _selected_tower.can_upgrade():
			var u_cost: int = _selected_tower.get_upgrade_cost()
			var pp_cost: int = _selected_tower.get_patch_upgrade_cost()
			upgrade_btn.text = "UPG $%d" % u_cost
			upgrade_btn.disabled = not GameState.can_afford(u_cost)
			patch_upg_btn.text = "PATCH %dP" % pp_cost
			patch_upg_btn.disabled = not GameState.can_afford_patch(pp_cost)
		else:
			upgrade_btn.text = "MAX LV"
			upgrade_btn.disabled = true
			patch_upg_btn.visible = false

		sell_btn.visible = true
		sell_btn.text = "SELL +$%d" % _selected_tower.get_sell_refund()
	elif _pending_td != null:
		var tcur2: Dictionary = glm.call("get_tower_curriculum", _pending_td.id) as Dictionary if glm != null else {}
		inspector_icon.visible = true
		inspector_icon.texture = _pending_td.icon_texture
		inspector_title.text = _pending_td.display_name
		inspector_sub.text = "COST $%d · CLICK TILE TO DEPLOY" % _pending_td.cost
		inspector_body.text = "%s\nCounters: %s" % [_pending_td.description, str(tcur2.get("counters", _pending_td.real_world_idea))]
		inspector_stats.text = "DMG %.0f | RNG %.1f | SPD %.1f/s" % [
			_pending_td.damage,
			_pending_td.range_tiles,
			_pending_td.fire_rate,
		]
		cancel_inspect_btn.visible = true
		if _insp_brief_btn != null:
			_insp_brief_btn.visible = true
	elif _selected_enemy != null and is_instance_valid(_selected_enemy) and _selected_enemy.is_alive() and _selected_enemy.data != null:
		var ed: EnemyData = _selected_enemy.data
		inspector_icon.visible = true
		inspector_icon.texture = ed.icon_texture
		inspector_title.text = ed.display_name
		inspector_sub.text = "ROUTE: %s · HP %.0f/%.0f" % [_selected_enemy.route_id.to_upper(), _selected_enemy.current_hp, _selected_enemy.max_hp]
		var stop_txt: String = ed.stopped_by_summary if not ed.stopped_by_summary.is_empty() else "Layered Defenses"
		inspector_body.text = "STOPPED BY: %s" % stop_txt
		var status_bits: Array[String] = []
		if not _selected_enemy.is_revealed:
			status_bits.append("CLOAKED")
		if _selected_enemy.is_patched:
			status_bits.append("PATCHED")
		elif not ed.immune_to_tower_ids.is_empty():
			status_bits.append("SIG IMMUNE")
		elif ed.armor_vs_non_counter > 0.0:
			status_bits.append("%.0f%% L4 ARMOR" % (ed.armor_vs_non_counter * 100.0))
		if status_bits.is_empty():
			status_bits.append("VULNERABLE")
		inspector_stats.text = "STATUS: %s | RISK: %s" % [", ".join(status_bits), ed.bypassed_summary]
		if _insp_brief_btn != null:
			_insp_brief_btn.visible = true
	else:
		inspector_icon.visible = false
		inspector_title.text = "No Tower Selected"
		inspector_sub.text = "$%d  |  %d PP" % [GameState.budget, GameState.patch_points]
		inspector_body.text = "Select a card (1-5) to build, or click any tower/enemy to inspect."
		inspector_stats.text = "Incident Response (Patch Points):"
		emrg_patch_btn.visible = true
		isolate_btn.visible = true
		emrg_patch_btn.disabled = not GameState.can_afford_patch(3)
		isolate_btn.disabled = not GameState.can_afford_patch(4)


func _refresh_next_wave_preview() -> void:
	if next_wave_panel == null or next_wave_label == null:
		return
	var spawner: Node = get_tree().get_first_node_in_group("wave_spawner_group")
	if spawner == null or not spawner.has_method("get_next_wave_preview"):
		next_wave_panel.visible = false
		return
	var txt: String = str(spawner.call("get_next_wave_preview"))
	if next_wave_panel != null:
		next_wave_panel.visible = not txt.is_empty() and not GameState.wave_active and not _is_command_rails_visible()
	next_wave_label.text = txt
	if forecast_btn != null:
		forecast_btn.visible = not GameState.wave_active and not GameState.level_finished and not _is_command_rails_visible()
	_refresh_forecast_rail()


func _open_room_confirm(action_id: String, msg: String) -> void:
	_pending_room_action = action_id
	if not _confirm_paused_lock:
		_confirm_paused_lock = true
		UIManager.set_external_pause(true)
	confirm_label.text = msg
	confirm_modal.visible = true
	confirm_no_btn.grab_focus()


func _close_room_confirm() -> void:
	AudioManager.play_sfx("ui_click")
	_pending_room_action = ""
	confirm_modal.visible = false
	if _confirm_paused_lock:
		_confirm_paused_lock = false
		UIManager.set_external_pause(false)


func _confirm_room_action() -> void:
	AudioManager.play_sfx("ui_click")
	var action: String = _pending_room_action
	_pending_room_action = ""
	confirm_modal.visible = false
	if _confirm_paused_lock:
		_confirm_paused_lock = false
		UIManager.set_external_pause(false)
	Engine.time_scale = 1.0
	if action == "exit_room":
		AudioManager.play_music("build_loop")
		var nm_ex: Node = get_node_or_null("/root/NetworkManager")
		if nm_ex != null and bool(nm_ex.call("is_multiplayer")):
			nm_ex.call("end_match_cleanup")
			UIManager.change_scene("res://scenes/ui/screens/multiplayer_lobby.tscn")
		else:
			UIManager.change_scene("res://scenes/ui/screens/map_select.tscn")


func _on_slot_pressed(td: TowerData) -> void:
	if GameState.can_afford(td.cost):
		Events.build_mode_entered.emit(td)
	else:
		GameState.spend_budget(td.cost)


func _update_integrity(val: int, max_val: int) -> void:
	integrity_bar.max_value = max_val
	integrity_bar.value = val
	integrity_label.text = "%d%%" % val
	# Section 3 thresholds: Green 70-100%, Orange 30-69%, Red 0-29%
	var fill_col: Color = UITokens.SUCCESS_GREEN
	if val < 30:
		fill_col = UITokens.THREAT_RED
	elif val < 70:
		fill_col = UITokens.WARNING_ORANGE
	if _integrity_fill_style == null:
		_integrity_fill_style = StyleBoxFlat.new()
		integrity_bar.add_theme_stylebox_override("fill", _integrity_fill_style)
	_integrity_fill_style.bg_color = fill_col
	_refresh_objectives()
	_refresh_target_intel()


func _update_patch_points(pts: int, _delta: int) -> void:
	if patch_val_label != null:
		patch_val_label.text = "%02d" % pts
	_refresh_inspector()
	_refresh_target_intel()


func _sync_initial_wave_hud() -> void:
	_update_wave(GameState.current_wave, GameState.total_waves)


func _update_wave(cur: int, total: int) -> void:
	wave_num_label.text = "%02d" % cur
	wave_total_label.text = "/%02d" % total


func _on_wave_started(wave_num: int, total: int) -> void:
	_update_wave(wave_num, total)
	start_wave_btn.visible = false
	forecast_btn.visible = false
	if next_wave_panel != null:
		next_wave_panel.visible = false
	wave_banner_label.text = "WAVE %02d / %02d" % [wave_num, total]
	wave_banner.visible = true
	_banner_timer = 1.6
	_append_mission_log("WAVE", "Wave %02d/%02d incoming!" % [wave_num, total], "warn")
	_refresh_objectives()
	_refresh_forecast_rail()


func _on_wave_cleared(_wave_num: int, _bonus: int) -> void:
	_append_mission_log("CLEAR", "Wave %02d repelled (+$%d, +2 PP)" % [_wave_num, _bonus], "good")
	_refresh_objectives()
	if GameState.current_wave < GameState.total_waves and not GameState.level_finished:
		start_wave_btn.visible = true
		_refresh_next_wave_preview()


func _update_enemies_left(count: int) -> void:
	left_label.text = "%02d ACTIVE" % count


func _update_speed(mult: float) -> void:
	speed_btn.text = "2X" if mult > 1.5 else "1X"


func _show_toast(message: String, is_warning: bool) -> void:
	toast_label.text = message
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = UITokens.ELEVATED_PANEL
	style.set_border_width_all(2)
	style.border_color = UITokens.WARNING_ORANGE if is_warning else UITokens.NEON_CYAN
	style.set_content_margin_all(8)
	toast_panel.add_theme_stylebox_override("panel", style)
	toast_panel.visible = true
	_toast_timer = 3.2


func _on_soc_log(tag: String, message: String, severity: String) -> void:
	_append_mission_log(tag, message, severity)
	if soc_panel == null or soc_label == null:
		return
	if _is_command_rails_visible():
		soc_panel.visible = false
		return
	if _soc_cooldown > 0.0 and severity != "alert":
		return
	_soc_cooldown = 0.75
	soc_label.text = "[SOC:%s] %s" % [tag, message]
	var col: Color = UITokens.SOFT_CYAN
	if severity == "good":
		col = UITokens.SUCCESS_GREEN
	elif severity == "warn":
		col = UITokens.WARNING_ORANGE
	elif severity == "alert":
		col = UITokens.THREAT_RED
	soc_label.add_theme_color_override("font_color", col)
	soc_panel.visible = true
	_soc_timer = 4.0


func _process(delta: float) -> void:
	if _soc_cooldown > 0.0:
		_soc_cooldown -= delta
	if _soc_timer > 0.0:
		_soc_timer -= delta
		if _soc_timer <= 0.0 and soc_panel != null:
			soc_panel.visible = false
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_panel.visible = false
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			wave_banner.visible = false
	if _learn_timer > 0.0:
		_learn_timer -= delta
		if _learn_timer <= 0.0 and _learn_panel != null:
			_learn_panel.visible = false
	var em_changed: bool = false
	for aid: String in _em_cooldowns.keys():
		var rem: float = float(_em_cooldowns[aid])
		if rem > 0.0:
			_em_cooldowns[aid] = maxf(0.0, rem - delta)
			em_changed = true
	if em_changed:
		_refresh_emergency_buttons()
	if _selected_enemy != null:
		if is_instance_valid(_selected_enemy) and _selected_enemy.is_alive():
			_insp_refresh_accum += delta
			if _insp_refresh_accum >= 0.15:
				_insp_refresh_accum = 0.0
				_refresh_inspector()
		else:
			_selected_enemy = null
			_insp_refresh_accum = 0.0
			_refresh_inspector()


func _exit_tree() -> void:
	if _confirm_paused_lock:
		_confirm_paused_lock = false
		UIManager.set_external_pause(false)
	if Events.integrity_changed.is_connected(_update_integrity):
		Events.integrity_changed.disconnect(_update_integrity)
	if Events.patch_points_changed.is_connected(_update_patch_points):
		Events.patch_points_changed.disconnect(_update_patch_points)
	if Events.budget_changed.is_connected(_on_budget_changed):
		Events.budget_changed.disconnect(_on_budget_changed)
	if Events.wave_started.is_connected(_on_wave_started):
		Events.wave_started.disconnect(_on_wave_started)
	if Events.wave_cleared.is_connected(_on_wave_cleared):
		Events.wave_cleared.disconnect(_on_wave_cleared)
	if Events.enemies_remaining_changed.is_connected(_update_enemies_left):
		Events.enemies_remaining_changed.disconnect(_update_enemies_left)
	if Events.speed_changed.is_connected(_update_speed):
		Events.speed_changed.disconnect(_update_speed)
	if Events.toast_requested.is_connected(_show_toast):
		Events.toast_requested.disconnect(_show_toast)
	if Events.soc_log_emitted.is_connected(_on_soc_log):
		Events.soc_log_emitted.disconnect(_on_soc_log)
	if Events.build_mode_entered.is_connected(_on_build_mode_entered):
		Events.build_mode_entered.disconnect(_on_build_mode_entered)
	if Events.build_mode_exited.is_connected(_on_build_mode_exited):
		Events.build_mode_exited.disconnect(_on_build_mode_exited)
	if Events.tower_selected.is_connected(_on_tower_selected):
		Events.tower_selected.disconnect(_on_tower_selected)
	if Events.tower_deselected.is_connected(_on_tower_deselected):
		Events.tower_deselected.disconnect(_on_tower_deselected)
	if Events.enemy_selected.is_connected(_on_enemy_selected):
		Events.enemy_selected.disconnect(_on_enemy_selected)
	if Events.enemy_deselected.is_connected(_on_enemy_deselected):
		Events.enemy_deselected.disconnect(_on_enemy_deselected)
	if Events.gateway_selected.is_connected(_on_gateway_selected):
		Events.gateway_selected.disconnect(_on_gateway_selected)
	if Events.gateway_deselected.is_connected(_on_gateway_deselected):
		Events.gateway_deselected.disconnect(_on_gateway_deselected)
	if Events.tower_placed.is_connected(_on_tower_placed_hud):
		Events.tower_placed.disconnect(_on_tower_placed_hud)
	if Events.route_status_changed.is_connected(_on_route_status_changed_hud):
		Events.route_status_changed.disconnect(_on_route_status_changed_hud)
	var nm_exit: Node = get_node_or_null("/root/NetworkManager")
	if nm_exit != null and nm_exit.is_connected("opponent_status_updated", _on_mp_opponent_updated):
		nm_exit.disconnect("opponent_status_updated", _on_mp_opponent_updated)
	if Events.tower_upgraded.is_connected(_on_tower_upgraded):
		Events.tower_upgraded.disconnect(_on_tower_upgraded)
	if Events.boss_spawned.is_connected(_on_boss_spawned):
		Events.boss_spawned.disconnect(_on_boss_spawned)
	var rmgr: Node = get_node_or_null("/root/ResponsiveManager")
	if rmgr != null and rmgr.is_connected("layout_changed", _on_responsive_layout_changed):
		rmgr.disconnect("layout_changed", _on_responsive_layout_changed)
	var glm: Node = get_node_or_null("/root/GameplayLearningManager")
	if glm != null:
		if glm.is_connected("concept_brief_updated", _on_concept_brief_updated):
			glm.disconnect("concept_brief_updated", _on_concept_brief_updated)
		if glm.is_connected("threat_intel_introduced", _on_threat_intel_introduced):
			glm.disconnect("threat_intel_introduced", _on_threat_intel_introduced)


func _on_responsive_layout_changed(prof: int, metrics: Dictionary) -> void:
	_apply_responsive_profile(prof, metrics.get("safe_margins", {}) as Dictionary)


func _on_insp_toggle_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	_mobile_inspector_open = not _mobile_inspector_open
	_refresh_compact_drawers()


func _on_em_toggle_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	_mobile_em_open = not _mobile_em_open
	_refresh_compact_drawers()


func _apply_responsive_profile(prof: int, safe: Dictionary) -> void:
	var sl: int = int(safe.get("left", 0))
	var st: int = int(safe.get("top", 0))
	var sr: int = int(safe.get("right", 0))
	var sb: int = int(safe.get("bottom", 0))
	var is_mob: bool = (prof == 3)
	var is_tab: bool = (prof == 2)
	var compact: bool = is_mob or is_tab

	if top_hud != null:
		var hud_h: float = 46.0 if is_mob else 56.0
		top_hud.offset_bottom = hud_h + float(st)
		var tm: MarginContainer = top_hud.get_node_or_null("Margin") as MarginContainer
		if tm != null:
			tm.add_theme_constant_override("margin_left", 8 + sl)
			tm.add_theme_constant_override("margin_right", 8 + sr)
			tm.add_theme_constant_override("margin_top", st)

	if integrity_title_lbl != null:
		integrity_title_lbl.visible = not is_mob
	if patch_tag_lbl != null:
		patch_tag_lbl.visible = not is_mob
	if wave_prefix_lbl != null:
		wave_prefix_lbl.visible = not is_mob
	if enemy_box != null:
		enemy_box.visible = not is_mob

	if tower_dock != null:
		var dock_h: float = 78.0 if is_mob else (96.0 if is_tab else 120.0)
		tower_dock.offset_top = -(dock_h + float(sb))
		var dm: MarginContainer = tower_dock.get_node_or_null("Margin") as MarginContainer
		if dm != null:
			dm.add_theme_constant_override("margin_left", 8 + sl)
			dm.add_theme_constant_override("margin_right", 8 + sr)
			dm.add_theme_constant_override("margin_bottom", 6 + sb)

	if drawer_buttons_col != null:
		drawer_buttons_col.visible = compact

	var rmgr_cur: Node = get_node_or_null("/root/ResponsiveManager")
	var vp_cur: Vector2 = rmgr_cur.get("logical_size") as Vector2 if rmgr_cur != null else get_viewport_rect().size
	var show_rails: bool = (prof <= 1) and vp_cur.x >= 1000.0
	var dock_off_y: float = dock_h_cur(prof) + float(sb)
	var rail_top_y: float = (62.0 if not GameState.sandbox_mode else 60.0) + float(st)
	if _left_rail != null:
		_left_rail.visible = show_rails
		_left_rail.anchor_left = 0.0
		_left_rail.anchor_right = 0.0
		_left_rail.anchor_top = 0.0
		_left_rail.anchor_bottom = 1.0
		_left_rail.offset_left = 8.0 + float(sl)
		_left_rail.offset_right = 192.0 + float(sl)
		_left_rail.offset_top = rail_top_y
		_left_rail.offset_bottom = -(dock_off_y + 8.0)
	if _right_rail != null:
		_right_rail.visible = show_rails
		_right_rail.anchor_left = 1.0
		_right_rail.anchor_right = 1.0
		_right_rail.anchor_top = 0.0
		_right_rail.anchor_bottom = 1.0
		_right_rail.custom_minimum_size = Vector2(202.0, 0.0)
		_right_rail.offset_left = -(210.0 + float(sr))
		_right_rail.offset_right = -(8.0 + float(sr))
		_right_rail.offset_top = rail_top_y
		_right_rail.offset_bottom = -(dock_off_y + (50.0 if not GameState.sandbox_mode else 8.0))

	if start_wave_btn != null:
		var dock_off: float = 78.0 if is_mob else (96.0 if is_tab else 120.0)
		start_wave_btn.offset_bottom = -(dock_off + 8.0 + float(sb))
		start_wave_btn.offset_top = start_wave_btn.offset_bottom - (38.0 if compact else 36.0)
		start_wave_btn.offset_right = -(8.0 + float(sr)) if show_rails else -(12.0 + float(sr))
		start_wave_btn.offset_left = start_wave_btn.offset_right - (202.0 if show_rails else (168.0 if is_mob else 192.0))
	if forecast_btn != null and start_wave_btn != null:
		forecast_btn.visible = (not GameState.wave_active) and (not GameState.level_finished) and (not show_rails) and (not GameState.sandbox_mode)
		forecast_btn.offset_bottom = start_wave_btn.offset_bottom
		forecast_btn.offset_top = start_wave_btn.offset_top
		forecast_btn.offset_right = start_wave_btn.offset_left - 8.0
		forecast_btn.offset_left = forecast_btn.offset_right - (90.0 if is_mob else 104.0)

	if inspector_section != null:
		inspector_section.custom_minimum_size.x = 240.0 if is_mob else (276.0 if is_tab else 316.0)
	if emergency_bar != null:
		emergency_bar.offset_top = (48.0 if is_mob else 58.0) + float(st)
		emergency_bar.offset_bottom = emergency_bar.offset_top + (34.0 if compact else 28.0)
	if _learn_toggle_btn != null:
		_learn_toggle_btn.position = Vector2((200.0 if show_rails else 12.0) + float(sl), (86.0 if is_mob else 92.0) + float(st))
	if _learn_panel != null:
		_learn_panel.position = Vector2((200.0 if show_rails else 12.0) + float(sl), (114.0 if is_mob else 120.0) + float(st))
		var panel_w: float = 260.0 if is_mob else (300.0 if is_tab else 330.0)
		_learn_panel.custom_minimum_size.x = panel_w
		_learn_panel.size.x = panel_w

	_refresh_compact_drawers()
	_refresh_next_wave_preview()


static func dock_h_cur(prof: int) -> float:
	if prof == 3:
		return 78.0
	elif prof == 2:
		return 96.0
	return 120.0


func _refresh_compact_drawers() -> void:
	var rmgr: Node = get_node_or_null("/root/ResponsiveManager")
	var prof: int = int(rmgr.get("current_profile")) if rmgr != null else 0
	var compact: bool = prof in [2, 3]
	var has_ctx: bool = (_selected_tower != null and is_instance_valid(_selected_tower)) or (_selected_enemy != null and is_instance_valid(_selected_enemy)) or (_pending_td != null)
	if inspector_section != null:
		var show_insp: bool = (not compact) or _mobile_inspector_open or has_ctx
		inspector_section.visible = show_insp
		if sep_dock != null:
			sep_dock.visible = show_insp
	if emergency_bar != null and not GameState.sandbox_mode:
		emergency_bar.visible = (prof != 3) or _mobile_em_open


func _on_budget_changed(_b: int, _d: int) -> void:
	_refresh_inspector()
	_refresh_target_intel()


func _on_build_mode_entered(td: Resource) -> void:
	_selected_tower = null
	_selected_enemy = null
	_pending_td = td as TowerData
	_refresh_inspector()


func _on_build_mode_exited() -> void:
	_pending_td = null
	_refresh_inspector()


func _on_tower_selected(t: Node2D) -> void:
	_pending_td = null
	_selected_enemy = null
	_selected_gateway_id = ""
	_selected_tower = t as TowerBase
	_mobile_inspector_open = true
	_refresh_compact_drawers()
	_refresh_inspector()
	_refresh_target_intel()


func _on_tower_deselected() -> void:
	_selected_tower = null
	_mobile_inspector_open = false
	_refresh_compact_drawers()
	_refresh_inspector()
	_refresh_target_intel()


func _on_enemy_selected(e: Node2D) -> void:
	_pending_td = null
	_selected_tower = null
	_selected_gateway_id = ""
	_selected_enemy = e as EnemyBase
	_mobile_inspector_open = true
	_refresh_compact_drawers()
	_refresh_inspector()
	_refresh_target_intel()


func _on_enemy_deselected() -> void:
	_selected_enemy = null
	_refresh_inspector()
	_refresh_target_intel()


func _on_gateway_selected(route_id: String) -> void:
	_pending_td = null
	_selected_tower = null
	_selected_enemy = null
	_selected_gateway_id = route_id
	_refresh_target_intel()


func _on_gateway_deselected() -> void:
	_selected_gateway_id = ""
	_refresh_target_intel()


func _on_tower_placed_hud(_t: Node2D, td: Resource, _g: Vector2i) -> void:
	_towers_built_count += 1
	if td is TowerData:
		_distinct_towers_built[(td as TowerData).id] = true
	_refresh_objectives()


func _on_route_status_changed_hud(_rid: String, _act: bool, _cnt: int) -> void:
	_refresh_target_intel()


func _on_tower_upgraded(t: Node2D, _l: int, _c: int) -> void:
	if t == _selected_tower:
		_refresh_inspector()
	_refresh_target_intel()


func _on_boss_spawned(bname: String) -> void:
	_show_toast("WARNING: %s Incoming!" % bname, true)
	_append_mission_log("BOSS", "%s breached outer perimeter!" % bname, "alert")


func _is_command_rails_visible() -> bool:
	return _left_rail != null and _left_rail.visible


func _setup_command_rails() -> void:
	_left_rail = VBoxContainer.new()
	_left_rail.name = "LeftCommandRail"
	_left_rail.clip_contents = true
	_left_rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left_rail.add_theme_constant_override("separation", 8)
	add_child(_left_rail)
	move_child(_left_rail, 0)

	# 1. MISSION OBJECTIVES CARD
	var obj_panel: PanelContainer = PanelContainer.new()
	obj_panel.add_theme_stylebox_override("panel", UITokens.make_panel_box(Color("#061326EE"), UITokens.THREAT_RED, 2, 6, 8.0, 8.0))
	_left_rail.add_child(obj_panel)
	var obj_v: VBoxContainer = VBoxContainer.new()
	obj_v.add_theme_constant_override("separation", 5)
	obj_panel.add_child(obj_v)

	var obj_hdr: Label = Label.new()
	obj_hdr.text = "MISSION OBJECTIVES"
	obj_hdr.add_theme_font_size_override("font_size", 10)
	obj_hdr.add_theme_color_override("font_color", UITokens.RED_LIGHT)
	obj_v.add_child(obj_hdr)

	_obj_checks.clear()
	for _i: int in range(3):
		var c_lbl: Label = Label.new()
		c_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c_lbl.add_theme_font_size_override("font_size", 9)
		c_lbl.add_theme_color_override("font_color", UITokens.BLUE_TEXT)
		obj_v.add_child(c_lbl)
		_obj_checks.append(c_lbl)

	# 2. THREAT FORECAST CARD
	var fc_panel: PanelContainer = PanelContainer.new()
	fc_panel.add_theme_stylebox_override("panel", UITokens.make_panel_box(Color("#120D1CEB"), UITokens.WARNING_ORANGE, 2, 6, 8.0, 8.0))
	_left_rail.add_child(fc_panel)
	var fc_v: VBoxContainer = VBoxContainer.new()
	fc_v.add_theme_constant_override("separation", 5)
	fc_panel.add_child(fc_v)

	var fc_hdr: Label = Label.new()
	fc_hdr.text = "! THREAT FORECAST"
	fc_hdr.add_theme_font_size_override("font_size", 10)
	fc_hdr.add_theme_color_override("font_color", UITokens.WARNING_ORANGE)
	fc_v.add_child(fc_hdr)

	var fc_row: HBoxContainer = HBoxContainer.new()
	fc_row.add_theme_constant_override("separation", 6)
	fc_v.add_child(fc_row)

	_fc_card_icon = TextureRect.new()
	_fc_card_icon.custom_minimum_size = Vector2(36, 36)
	_fc_card_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fc_card_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	fc_row.add_child(_fc_card_icon)

	var fc_txt_col: VBoxContainer = VBoxContainer.new()
	fc_txt_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fc_txt_col.add_theme_constant_override("separation", 2)
	fc_row.add_child(fc_txt_col)

	_fc_card_title = Label.new()
	_fc_card_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fc_card_title.add_theme_font_size_override("font_size", 9)
	_fc_card_title.add_theme_color_override("font_color", Color.WHITE)
	fc_txt_col.add_child(_fc_card_title)

	_fc_card_desc = Label.new()
	_fc_card_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fc_card_desc.add_theme_font_size_override("font_size", 8)
	_fc_card_desc.add_theme_color_override("font_color", UITokens.BLUE_TEXT_SEC)
	fc_txt_col.add_child(_fc_card_desc)

	var fc_open_btn: Button = Button.new()
	fc_open_btn.text = "FULL INTEL"
	fc_open_btn.custom_minimum_size = Vector2(0, 24)
	fc_open_btn.add_theme_font_size_override("font_size", 8)
	fc_open_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		var spw: Node = get_tree().get_first_node_in_group("wave_spawner_group")
		if spw != null and spw.has_method("request_forecast_for_next_wave"):
			spw.call("request_forecast_for_next_wave")
	)
	fc_v.add_child(fc_open_btn)
	UITokens.apply_blue_button(fc_open_btn, false)

	_setup_multiplayer_rail_card()

	# RIGHT COMMAND RAIL
	_right_rail = VBoxContainer.new()
	_right_rail.name = "RightCommandRail"
	_right_rail.clip_contents = true
	_right_rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_rail.add_theme_constant_override("separation", 6)
	add_child(_right_rail)
	move_child(_right_rail, 1)

	# 3. TARGET INTELLIGENCE CARD
	var intel_panel: PanelContainer = PanelContainer.new()
	intel_panel.add_theme_stylebox_override("panel", UITokens.make_panel_box(Color("#061428EE"), UITokens.NEON_CYAN, 2, 6, 7.0, 6.0))
	_right_rail.add_child(intel_panel)
	var intel_v: VBoxContainer = VBoxContainer.new()
	intel_v.add_theme_constant_override("separation", 3)
	intel_panel.add_child(intel_v)

	var intel_hdr: Label = Label.new()
	intel_hdr.text = "TARGET INTELLIGENCE"
	intel_hdr.add_theme_font_size_override("font_size", 10)
	intel_hdr.add_theme_color_override("font_color", UITokens.BLUE_LIGHT)
	intel_v.add_child(intel_hdr)

	var gw_row: HBoxContainer = HBoxContainer.new()
	gw_row.add_theme_constant_override("separation", 4)
	intel_v.add_child(gw_row)
	for gpair: Array in [["north", "N"], ["east", "E"], ["south", "S"], ["west", "W"]]:
		var gid: String = str(gpair[0])
		var gb: Button = Button.new()
		gb.text = str(gpair[1])
		gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gb.custom_minimum_size = Vector2(0, 22)
		gb.add_theme_font_size_override("font_size", 8)
		gb.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click")
			_selected_gateway_id = gid
			var rm: RouteManager = get_tree().get_first_node_in_group("route_manager_group") as RouteManager
			if rm != null:
				rm.set_selected_route(gid)
			Events.gateway_selected.emit(gid)
		)
		gw_row.add_child(gb)
		UITokens.apply_blue_button(gb, false)
		_intel_gw_btns[gid] = gb

	var id_row: HBoxContainer = HBoxContainer.new()
	id_row.add_theme_constant_override("separation", 6)
	intel_v.add_child(id_row)

	_intel_icon = TextureRect.new()
	_intel_icon.custom_minimum_size = Vector2(30, 30)
	_intel_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_intel_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	id_row.add_child(_intel_icon)

	var id_txt_col: VBoxContainer = VBoxContainer.new()
	id_txt_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	id_txt_col.add_theme_constant_override("separation", 1)
	id_row.add_child(id_txt_col)

	_intel_title = Label.new()
	_intel_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_intel_title.add_theme_font_size_override("font_size", 10)
	_intel_title.add_theme_color_override("font_color", Color.WHITE)
	id_txt_col.add_child(_intel_title)

	_intel_sub = Label.new()
	_intel_sub.add_theme_font_size_override("font_size", 8)
	_intel_sub.add_theme_color_override("font_color", UITokens.NEON_CYAN)
	id_txt_col.add_child(_intel_sub)

	_intel_services = Label.new()
	_intel_services.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_intel_services.add_theme_font_size_override("font_size", 8)
	_intel_services.add_theme_color_override("font_color", UITokens.BLUE_TEXT_SEC)
	intel_v.add_child(_intel_services)

	var risk_row: HBoxContainer = HBoxContainer.new()
	risk_row.add_theme_constant_override("separation", 3)
	intel_v.add_child(risk_row)
	_intel_risk_lbl = Label.new()
	_intel_risk_lbl.text = "RISK: LOW"
	_intel_risk_lbl.add_theme_font_size_override("font_size", 8)
	_intel_risk_lbl.add_theme_color_override("font_color", UITokens.WARNING_ORANGE)
	risk_row.add_child(_intel_risk_lbl)
	_intel_risk_bars.clear()
	for _r: int in range(4):
		var bar_seg: ColorRect = ColorRect.new()
		bar_seg.custom_minimum_size = Vector2(18, 7)
		bar_seg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar_seg.color = Color(0.12, 0.22, 0.36, 0.8)
		risk_row.add_child(bar_seg)
		_intel_risk_bars.append(bar_seg)

	var act_row: HBoxContainer = HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 4)
	intel_v.add_child(act_row)
	_intel_action_1 = Button.new()
	_intel_action_1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_intel_action_1.custom_minimum_size = Vector2(0, 24)
	_intel_action_1.add_theme_font_size_override("font_size", 8)
	_intel_action_1.pressed.connect(_on_intel_action_1)
	act_row.add_child(_intel_action_1)
	UITokens.apply_blue_button(_intel_action_1, true)

	_intel_action_2 = Button.new()
	_intel_action_2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_intel_action_2.custom_minimum_size = Vector2(0, 24)
	_intel_action_2.add_theme_font_size_override("font_size", 8)
	_intel_action_2.pressed.connect(_on_intel_action_2)
	act_row.add_child(_intel_action_2)
	UITokens.apply_blue_button(_intel_action_2, false)

	# 4. MISSION LOG CARD
	var log_panel: PanelContainer = PanelContainer.new()
	log_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_panel.clip_contents = true
	log_panel.custom_minimum_size = Vector2(0, 60)
	log_panel.add_theme_stylebox_override("panel", UITokens.make_panel_box(Color("#051020EB"), Color("#1E4B7A"), 2, 6, 7.0, 6.0))
	_right_rail.add_child(log_panel)
	var log_outer: VBoxContainer = VBoxContainer.new()
	log_outer.add_theme_constant_override("separation", 3)
	log_panel.add_child(log_outer)

	var log_hdr: Label = Label.new()
	log_hdr.text = "MISSION LOG"
	log_hdr.add_theme_font_size_override("font_size", 10)
	log_hdr.add_theme_color_override("font_color", UITokens.BLUE_LIGHT)
	log_outer.add_child(log_hdr)

	var log_scroll: ScrollContainer = ScrollContainer.new()
	log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	log_outer.add_child(log_scroll)

	_mission_log_vbox = VBoxContainer.new()
	_mission_log_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mission_log_vbox.add_theme_constant_override("separation", 2)
	log_scroll.add_child(_mission_log_vbox)

	_append_mission_log("INIT", "Network map initialized", "good")
	_append_mission_log("INTEL", "Click N/E/S/W gateways to inspect", "info")


func _append_mission_log(tag: String, msg: String, severity: String) -> void:
	_mission_log_entries.append({"tag": tag, "msg": msg, "sev": severity})
	while _mission_log_entries.size() > 5:
		_mission_log_entries.remove_at(0)
	if _mission_log_vbox == null:
		return
	for c: Node in _mission_log_vbox.get_children():
		c.queue_free()
	for entry: Dictionary in _mission_log_entries:
		var lbl: Label = Label.new()
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 8)
		var sev: String = str(entry.get("sev", "info"))
		var col: Color = UITokens.BLUE_TEXT_SEC
		var dot: String = "•"
		if sev == "good":
			col = UITokens.SUCCESS_GREEN
		elif sev == "warn":
			col = UITokens.WARNING_ORANGE
		elif sev == "alert":
			col = UITokens.RED_LIGHT
		lbl.add_theme_color_override("font_color", col)
		lbl.text = "%s [%s] %s" % [dot, str(entry["tag"]), str(entry["msg"])]
		_mission_log_vbox.add_child(lbl)


func _refresh_objectives() -> void:
	if _obj_checks.size() < 3:
		return
	var o1: bool = _towers_built_count >= 2
	var o2: bool = _distinct_towers_built.size() >= 2
	var o3: bool = GameState.integrity >= 75
	var lines: Array[Array] = [
		[o1, "Deploy 2+ controls (%d/2)" % mini(_towers_built_count, 2)],
		[o2, "Layer 2+ control types (%d/2)" % mini(_distinct_towers_built.size(), 2)],
		[o3, "Integrity >= 75%% (%d%%)" % GameState.integrity],
	]
	for i: int in range(3):
		var done: bool = bool(lines[i][0])
		var lbl: Label = _obj_checks[i]
		lbl.text = "%s %s" % ["[OK]" if done else "[  ]", str(lines[i][1])]
		lbl.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN if done else UITokens.BLUE_TEXT_SEC)


func _refresh_forecast_rail() -> void:
	if _fc_card_title == null:
		return
	var spw: Node = get_tree().get_first_node_in_group("wave_spawner_group")
	if spw == null or GameState.sandbox_mode:
		_fc_card_title.text = "CYBER LAB SANDBOX"
		_fc_card_desc.text = "Spawn any threat freely to test counters."
		_fc_card_icon.texture = load("res://assets/ui/shield_emblem.png") as Texture2D
		return
	var wd: Node = spw.get("wave_director") as Node
	var next_w: int = GameState.current_wave + 1
	if wd == null or next_w > GameState.total_waves:
		_fc_card_title.text = "FINAL WAVE ENGAGED"
		_fc_card_desc.text = "All hostile waves queued."
		return
	var fc: Dictionary = wd.call("get_forecast_for_wave", next_w) as Dictionary
	var eids: Array = fc.get("enemy_ids", []) as Array
	var routes: Array = fc.get("routes", []) as Array
	var lead_ed: EnemyData = GameState.get_enemy_data(str(eids[0])) if not eids.is_empty() else null
	if lead_ed != null:
		_fc_card_icon.texture = lead_ed.icon_texture
		_fc_card_title.text = "W%02d: %s" % [next_w, lead_ed.display_name]
		var extra: String = " (+%d more)" % (eids.size() - 1) if eids.size() > 1 else ""
		var r_list: Array[String] = []
		for r: Variant in routes:
			r_list.append(str(r).to_upper())
		_fc_card_desc.text = "Routes: %s%s" % [", ".join(r_list), extra]


func _refresh_target_intel() -> void:
	if _intel_title == null:
		return
	var rm: RouteManager = get_tree().get_first_node_in_group("route_manager_group") as RouteManager
	var risk_rank: int = 1
	if _selected_tower != null and is_instance_valid(_selected_tower) and _selected_tower.data != null:
		var td: TowerData = _selected_tower.data
		_intel_icon.texture = td.icon_texture
		_intel_title.text = td.display_name
		_intel_sub.text = "LV %d/3 · %s" % [_selected_tower.level, td.role]
		_intel_services.text = "DMG %.0f | RNG %.1f | TGT %s" % [_selected_tower.get_effective_damage(), _selected_tower.get_effective_range_tiles(), _selected_tower.get_targeting_label()]
		risk_rank = 1
		_intel_risk_lbl.text = "STATUS: %s" % ("DISABLED" if _selected_tower.is_disabled else ("SATURATED" if _selected_tower.is_saturated else "ONLINE"))
		_intel_action_1.text = "UPG $%d" % _selected_tower.get_upgrade_cost() if _selected_tower.can_upgrade() else "MAX LV"
		_intel_action_1.disabled = not (_selected_tower.can_upgrade() and GameState.can_afford(_selected_tower.get_upgrade_cost()))
		_intel_action_2.text = "TARGET"
		_intel_action_2.disabled = (td.aoe_radius > 0.0 or td.restores_disabled or td.strips_armor)
	elif _selected_enemy != null and is_instance_valid(_selected_enemy) and _selected_enemy.is_alive() and _selected_enemy.data != null:
		var ed: EnemyData = _selected_enemy.data
		_intel_icon.texture = ed.icon_texture
		_intel_title.text = ed.display_name
		_intel_sub.text = "%s GW · HP %.0f/%.0f" % [_selected_enemy.route_id.to_upper(), _selected_enemy.current_hp, _selected_enemy.max_hp]
		_intel_services.text = "STOPPED BY: %s" % (ed.stopped_by_summary if not ed.stopped_by_summary.is_empty() else "Layered Defense")
		risk_rank = 4 if ed.is_boss else (3 if ed.integrity_damage >= 10 else 2)
		_intel_risk_lbl.text = "RISK: %s" % ("CRITICAL" if risk_rank == 4 else ("HIGH" if risk_rank == 3 else "MEDIUM"))
		_intel_action_1.text = "ISOLATE GW"
		_intel_action_1.disabled = not GameState.can_afford_patch(4)
		_intel_action_2.text = "PATCH -3P"
		_intel_action_2.disabled = not GameState.can_afford_patch(3)
	else:
		var rid: String = _selected_gateway_id if not _selected_gateway_id.is_empty() else "east"
		var rinfo: RouteManager.RouteInfo = rm.get_route(rid) if rm != null else null
		if rinfo != null:
			_intel_icon.texture = load("res://assets/ui/server_rack.png") as Texture2D
			_intel_title.text = rinfo.gateway_name.split("—")[0].strip_edges() + " GW"
			_intel_sub.text = "IP: %s" % rinfo.ip_addr
			_intel_services.text = "Services: %s\nActive Threats: %d%s" % [rinfo.services, rinfo.active_enemy_count, " (ISOLATED)" if rinfo.is_isolated else ""]
			var rl: String = rinfo.risk_level
			risk_rank = 4 if rl == "CRITICAL" else (3 if rl == "HIGH" else (2 if rl == "MEDIUM" else 1))
			_intel_risk_lbl.text = "RISK: %s" % rl
			_intel_action_1.text = "ISOLATE (-4P)"
			_intel_action_1.disabled = not GameState.can_afford_patch(4)
			_intel_action_2.text = "FILTER (-2P)"
			_intel_action_2.disabled = not GameState.can_afford_patch(2)
		else:
			_intel_icon.texture = load("res://assets/ui/shield_emblem.png") as Texture2D
			_intel_title.text = "SERVER CORE"
			_intel_sub.text = "INTEGRITY %d%%" % GameState.integrity
			_intel_services.text = "Click a Gateway, Tower, or Enemy to inspect telemetry."
			_intel_risk_lbl.text = "RISK: LOW"
			_intel_action_1.text = "ISOLATE (-4P)"
			_intel_action_1.disabled = not GameState.can_afford_patch(4)
			_intel_action_2.text = "PATCH (-3P)"
			_intel_action_2.disabled = not GameState.can_afford_patch(3)

	var bar_cols: Array[Color] = [UITokens.SUCCESS_GREEN, UITokens.REWARD_GOLD, UITokens.WARNING_ORANGE, UITokens.THREAT_RED]
	for idx: int in range(_intel_risk_bars.size()):
		_intel_risk_bars[idx].color = bar_cols[idx] if idx < risk_rank else Color(0.12, 0.22, 0.36, 0.75)


func _on_intel_action_1() -> void:
	if _selected_tower != null and is_instance_valid(_selected_tower):
		var bm_1: BuildManager = get_tree().get_first_node_in_group("build_manager_group") as BuildManager
		var ok_1: bool = bm_1.upgrade_tower_checked(_selected_tower, false) if bm_1 != null else _selected_tower.upgrade()
		if ok_1:
			_refresh_inspector()
			_refresh_target_intel()
		return
	var spw: Node = get_tree().get_first_node_in_group("wave_spawner_group")
	if spw == null:
		return
	var rid: String = _selected_enemy.route_id if (_selected_enemy != null and is_instance_valid(_selected_enemy)) else (_selected_gateway_id if not _selected_gateway_id.is_empty() else "east")
	if GameState.spend_patch_points(4):
		spw.call("isolate_specific_gateway", rid, true)
		_refresh_target_intel()


func _on_intel_action_2() -> void:
	if _selected_tower != null and is_instance_valid(_selected_tower):
		AudioManager.play_sfx("ui_click")
		var bm_2: BuildManager = get_tree().get_first_node_in_group("build_manager_group") as BuildManager
		if bm_2 != null:
			bm_2.cycle_targeting_checked(_selected_tower)
		else:
			_selected_tower.cycle_targeting_mode()
		_refresh_inspector()
		_refresh_target_intel()
		return
	var spw: Node = get_tree().get_first_node_in_group("wave_spawner_group")
	if _selected_enemy != null and is_instance_valid(_selected_enemy):
		Events.emergency_patch_requested.emit()
		_refresh_target_intel()
	elif spw != null and not _selected_gateway_id.is_empty() and spw.has_method("filter_specific_gateway"):
		var res: Dictionary = spw.call("filter_specific_gateway", _selected_gateway_id) as Dictionary
		if not bool(res.get("ok", false)):
			_show_toast(str(res.get("msg", "Need 2 Patch Points!")), true)
		_refresh_target_intel()
	else:
		Events.emergency_patch_requested.emit()
		_refresh_target_intel()


func _setup_multiplayer_rail_card() -> void:
	var nm: Node = get_node_or_null("/root/NetworkManager")
	if nm == null or not bool(nm.call("is_multiplayer")) or _left_rail == null:
		return
	var is_duel_m: bool = bool(nm.call("is_duel"))
	_mp_panel = PanelContainer.new()
	var border_c: Color = UITokens.THREAT_RED if is_duel_m else UITokens.BRIGHT_TEAL
	_mp_panel.add_theme_stylebox_override("panel", UITokens.make_panel_box(Color("#07182CEE"), border_c, 2, 6, 7.0, 7.0))
	_left_rail.add_child(_mp_panel)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_mp_panel.add_child(v)

	var hdr: Label = Label.new()
	hdr.text = "1V1 BREACH OPS" if is_duel_m else ("CO-OP · %s" % str(nm.get("room_code")))
	hdr.add_theme_font_size_override("font_size", 10)
	hdr.add_theme_color_override("font_color", UITokens.THREAT_RED if is_duel_m else UITokens.BRIGHT_TEAL)
	v.add_child(hdr)

	_mp_status_lbl = Label.new()
	_mp_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mp_status_lbl.add_theme_font_size_override("font_size", 8)
	_mp_status_lbl.add_theme_color_override("font_color", UITokens.BLUE_TEXT)
	v.add_child(_mp_status_lbl)

	if is_duel_m:
		var grid: GridContainer = GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 4)
		grid.add_theme_constant_override("v_separation", 4)
		v.add_child(grid)
		var attacks: Array[Array] = [
			["phishing_bait", 90, "PHISH $90"],
			["ddos_swarm", 130, "DDOS $130"],
			["sql_injection", 180, "SQLI $180"],
			["zero_day", 300, "0DAY $300"],
		]
		for a: Array in attacks:
			var eid: String = str(a[0])
			var cost: int = int(a[1])
			var btn: Button = Button.new()
			btn.text = str(a[2])
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.custom_minimum_size = Vector2(0, 22)
			btn.add_theme_font_size_override("font_size", 8)
			btn.pressed.connect(func() -> void:
				var spw_d: Node = get_tree().get_first_node_in_group("wave_spawner_group")
				if spw_d != null and spw_d.has_method("send_duel_threat_to_opponent"):
					var rid: String = _selected_gateway_id if not _selected_gateway_id.is_empty() else "east"
					var res: Dictionary = spw_d.call("send_duel_threat_to_opponent", eid, cost, rid) as Dictionary
					if not bool(res.get("ok", false)):
						_show_toast(str(res.get("msg", "Cannot dispatch!")), true)
			)
			grid.add_child(btn)
			UITokens.apply_blue_button(btn, false)
	else:
		var ping_btn: Button = Button.new()
		ping_btn.text = "PING SELECTED GW"
		ping_btn.custom_minimum_size = Vector2(0, 24)
		ping_btn.add_theme_font_size_override("font_size", 8)
		ping_btn.pressed.connect(func() -> void:
			var rm_p: RouteManager = get_tree().get_first_node_in_group("route_manager_group") as RouteManager
			var rid: String = _selected_gateway_id if not _selected_gateway_id.is_empty() else "north"
			var rinfo: RouteManager.RouteInfo = rm_p.get_route(rid) if rm_p != null else null
			var pos: Vector2 = rinfo.spawn_gate_pos if rinfo != null else Vector2(480, 232)
			var my_slot: int = int(nm.get("local_slot"))
			var pcol: Color = nm.call("get_peer_color", my_slot) as Color
			Events.multiplayer_ping_requested.emit(pos, "P%d PING" % my_slot, pcol)
			nm.call("send_action", "ping", {"x": pos.x, "y": pos.y})
		)
		v.add_child(ping_btn)
		UITokens.apply_blue_button(ping_btn, false)
	_on_mp_opponent_updated(int(nm.get("opponent_integrity")), int(nm.get("opponent_wave")))


func _on_mp_opponent_updated(opp_int: int, opp_wave: int) -> void:
	if _mp_status_lbl == null:
		return
	var nm: Node = get_node_or_null("/root/NetworkManager")
	if nm == null:
		return
	if bool(nm.call("is_duel")):
		_mp_status_lbl.text = "RIVAL %s\nCORE %d%% | WAVE %02d\nSend to selected GW:" % [
			str(nm.call("get_opponent_name")).to_upper(), opp_int, opp_wave
		]
	else:
		_mp_status_lbl.text = "P1: %s\nP2: %s\nAlt+Click map to Ping" % [
			str(nm.call("get_peer_name", 1)),
			str(nm.call("get_peer_name", 2)),
		]
