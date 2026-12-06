class_name MultiplayerLobby
extends Control

const MAP_DEFS: Array[Dictionary] = [
	{"id": "server_room", "path": "res://data/waves/level_01.tres", "label": "SERVER ROOM (10W)"},
	{"id": "data_center", "path": "res://data/waves/level_02.tres", "label": "DATA CENTER (12W)"},
	{"id": "cyber_city", "path": "res://data/waves/level_03.tres", "label": "CYBER CITY (15W)"},
]

@onready var main_margin: MarginContainer = $Margin
@onready var status_badge: Label = $Margin/VBox/Header/StatusBadge
@onready var back_btn: Button = $Margin/VBox/Header/BackBtn
@onready var relay_panel: PanelContainer = $Margin/VBox/RelayPanel
@onready var relay_input: LineEdit = $Margin/VBox/RelayPanel/RelayVBox/RelayRow/RelayInput
@onready var connect_btn: Button = $Margin/VBox/RelayPanel/RelayVBox/RelayRow/ConnectBtn
@onready var left_panel: PanelContainer = $Margin/VBox/Body/LeftPanel
@onready var right_panel: PanelContainer = $Margin/VBox/Body/RightPanel

@onready var coop_btn: Button = $Margin/VBox/Body/LeftPanel/LeftVBox/ModeRow/CoopBtn
@onready var duel_btn: Button = $Margin/VBox/Body/LeftPanel/LeftVBox/ModeRow/DuelBtn
@onready var map1_btn: Button = $Margin/VBox/Body/LeftPanel/LeftVBox/MapRow/Map1Btn
@onready var map2_btn: Button = $Margin/VBox/Body/LeftPanel/LeftVBox/MapRow/Map2Btn
@onready var map3_btn: Button = $Margin/VBox/Body/LeftPanel/LeftVBox/MapRow/Map3Btn
@onready var host_btn: Button = $Margin/VBox/Body/LeftPanel/LeftVBox/HostBtn
@onready var code_input: LineEdit = $Margin/VBox/Body/LeftPanel/LeftVBox/JoinRow/CodeInput
@onready var join_btn: Button = $Margin/VBox/Body/LeftPanel/LeftVBox/JoinRow/JoinBtn

@onready var room_code_label: Label = $Margin/VBox/Body/RightPanel/RightVBox/RoomCodeRow/RoomCodeLabel
@onready var copy_code_btn: Button = $Margin/VBox/Body/RightPanel/RightVBox/RoomCodeRow/CopyCodeBtn
@onready var room_meta_label: Label = $Margin/VBox/Body/RightPanel/RightVBox/RoomMetaLabel
@onready var players_box: VBoxContainer = $Margin/VBox/Body/RightPanel/RightVBox/PlayersBox
@onready var feedback_label: Label = $Margin/VBox/Body/RightPanel/RightVBox/FeedbackLabel
@onready var ready_btn: Button = $Margin/VBox/Body/RightPanel/RightVBox/RoomActions/ReadyBtn
@onready var launch_btn: Button = $Margin/VBox/Body/RightPanel/RightVBox/RoomActions/LaunchBtn
@onready var leave_btn: Button = $Margin/VBox/Body/RightPanel/RightVBox/RoomActions/LeaveBtn

var _selected_mode: String = "coop"
var _selected_map_idx: int = 0
var _local_ready: bool = false


func _ready() -> void:
	relay_input.text = NetworkManager.relay_url
	for pnl: PanelContainer in [relay_panel, left_panel, right_panel]:
		if pnl != null:
			pnl.add_theme_stylebox_override("panel", UITokens.make_panel_box(UITokens.BLUE_SURFACE, UITokens.BLUE_BORDER, 2, 6, 12.0, 10.0))

	UITokens.apply_blue_button(back_btn, false)
	UITokens.apply_blue_button(connect_btn, false)
	UITokens.apply_blue_button(host_btn, true)
	UITokens.apply_blue_button(join_btn, true)
	UITokens.apply_blue_button(copy_code_btn, false)
	UITokens.apply_blue_button(ready_btn, false)
	UITokens.apply_blue_button(launch_btn, true)
	UITokens.apply_blue_button(leave_btn, false)

	back_btn.pressed.connect(_on_back_pressed)
	connect_btn.pressed.connect(_on_connect_pressed)
	coop_btn.pressed.connect(_select_mode.bind("coop"))
	duel_btn.pressed.connect(_select_mode.bind("duel"))
	map1_btn.pressed.connect(_select_map.bind(0))
	map2_btn.pressed.connect(_select_map.bind(1))
	map3_btn.pressed.connect(_select_map.bind(2))
	host_btn.pressed.connect(_on_host_pressed)
	join_btn.pressed.connect(_on_join_pressed)
	code_input.text_submitted.connect(func(_t: String) -> void: _on_join_pressed())
	copy_code_btn.pressed.connect(_on_copy_code_pressed)
	ready_btn.pressed.connect(_on_ready_pressed)
	launch_btn.pressed.connect(_on_launch_pressed)
	leave_btn.pressed.connect(_on_leave_pressed)

	NetworkManager.connection_state_changed.connect(_on_conn_state_changed)
	NetworkManager.room_updated.connect(_refresh_room_ui)
	NetworkManager.error_received.connect(_on_net_error)
	NetworkManager.match_started.connect(_on_match_started)

	_select_mode("coop")
	_select_map(0)
	_refresh_room_ui()
	_on_conn_state_changed(NetworkManager.state, "")
	_apply_responsive_layout()
	if ResponsiveManager != null and not ResponsiveManager.layout_changed.is_connected(_on_responsive_layout):
		ResponsiveManager.layout_changed.connect(_on_responsive_layout)


func _exit_tree() -> void:
	if NetworkManager.connection_state_changed.is_connected(_on_conn_state_changed):
		NetworkManager.connection_state_changed.disconnect(_on_conn_state_changed)
	if NetworkManager.room_updated.is_connected(_refresh_room_ui):
		NetworkManager.room_updated.disconnect(_refresh_room_ui)
	if NetworkManager.error_received.is_connected(_on_net_error):
		NetworkManager.error_received.disconnect(_on_net_error)
	if NetworkManager.match_started.is_connected(_on_match_started):
		NetworkManager.match_started.disconnect(_on_match_started)
	if ResponsiveManager != null and ResponsiveManager.layout_changed.is_connected(_on_responsive_layout):
		ResponsiveManager.layout_changed.disconnect(_on_responsive_layout)


func _on_responsive_layout(_prof: int, _metrics: Dictionary) -> void:
	_apply_responsive_layout()


func _apply_responsive_layout() -> void:
	var vp: Vector2 = ResponsiveManager.logical_size if ResponsiveManager != null else get_viewport_rect().size
	if main_margin != null:
		var pad_x: int = maxi(16, int((vp.x - 1080.0) * 0.5))
		var pad_y: int = maxi(12, int((vp.y - 660.0) * 0.5))
		main_margin.add_theme_constant_override("margin_left", pad_x)
		main_margin.add_theme_constant_override("margin_right", pad_x)
		main_margin.add_theme_constant_override("margin_top", pad_y)
		main_margin.add_theme_constant_override("margin_bottom", pad_y)


func _select_mode(mode_id: String) -> void:
	AudioManager.play_sfx("ui_click")
	_selected_mode = mode_id
	UITokens.apply_blue_button(coop_btn, mode_id == "coop")
	UITokens.apply_blue_button(duel_btn, mode_id == "duel")
	if NetworkManager.state == NetworkManager.ConnState.IN_ROOM and NetworkManager.is_host:
		NetworkManager.update_room_config(_selected_mode, str(MAP_DEFS[_selected_map_idx]["id"]))


func _select_map(idx: int) -> void:
	AudioManager.play_sfx("ui_click")
	_selected_map_idx = clampi(idx, 0, MAP_DEFS.size() - 1)
	var btns: Array[Button] = [map1_btn, map2_btn, map3_btn]
	for i: int in range(btns.size()):
		UITokens.apply_blue_button(btns[i], i == _selected_map_idx)
	if NetworkManager.state == NetworkManager.ConnState.IN_ROOM and NetworkManager.is_host:
		NetworkManager.update_room_config(_selected_mode, str(MAP_DEFS[_selected_map_idx]["id"]))


func _on_connect_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	if NetworkManager.state == NetworkManager.ConnState.DISCONNECTED:
		NetworkManager.connect_to_relay(relay_input.text)
	else:
		NetworkManager.disconnect_from_relay()


func _on_host_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	NetworkManager.save_relay_url(relay_input.text)
	feedback_label.text = "Creating room on %s..." % NetworkManager.relay_url
	feedback_label.add_theme_color_override("font_color", UITokens.BLUE_LIGHT)
	NetworkManager.host_room(_selected_mode, str(MAP_DEFS[_selected_map_idx]["id"]))


func _on_join_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	NetworkManager.save_relay_url(relay_input.text)
	var c: String = code_input.text.strip_edges().to_upper()
	code_input.text = c
	feedback_label.text = "Joining room '%s'..." % c
	feedback_label.add_theme_color_override("font_color", UITokens.BLUE_LIGHT)
	NetworkManager.join_room(c)


func _on_copy_code_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	if not NetworkManager.room_code.is_empty():
		DisplayServer.clipboard_set(NetworkManager.room_code)
		feedback_label.text = "Copied room code '%s' to clipboard!" % NetworkManager.room_code
		feedback_label.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN)


func _on_ready_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	_local_ready = not _local_ready
	NetworkManager.set_ready(_local_ready)


func _on_launch_pressed() -> void:
	AudioManager.play_sfx("wave_start")
	NetworkManager.request_start_match()


func _on_leave_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	_local_ready = false
	NetworkManager.leave_room()


func _on_conn_state_changed(st: int, detail: String) -> void:
	match st:
		NetworkManager.ConnState.DISCONNECTED:
			status_badge.text = "OFFLINE"
			status_badge.add_theme_color_override("font_color", UITokens.MUTED_TEXT)
			connect_btn.text = "CONNECT"
		NetworkManager.ConnState.CONNECTING:
			status_badge.text = "CONNECTING..."
			status_badge.add_theme_color_override("font_color", UITokens.WARNING_ORANGE)
			connect_btn.text = "CANCEL"
		NetworkManager.ConnState.CONNECTED:
			status_badge.text = "RELAY ONLINE"
			status_badge.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN)
			connect_btn.text = "DISCONNECT"
		NetworkManager.ConnState.IN_ROOM, NetworkManager.ConnState.IN_MATCH:
			status_badge.text = "ROOM %s" % NetworkManager.room_code
			status_badge.add_theme_color_override("font_color", UITokens.BRIGHT_TEAL)
			connect_btn.text = "DISCONNECT"
	if not detail.is_empty():
		feedback_label.text = detail
		feedback_label.add_theme_color_override("font_color", UITokens.BLUE_LIGHT)


func _on_net_error(msg: String) -> void:
	AudioManager.play_sfx("error")
	feedback_label.text = msg
	feedback_label.add_theme_color_override("font_color", UITokens.THREAT_RED)


func _refresh_room_ui() -> void:
	var in_room: bool = NetworkManager.state == NetworkManager.ConnState.IN_ROOM
	room_code_label.text = "ROOM: %s" % NetworkManager.room_code if in_room else "ROOM: NONE"
	copy_code_btn.disabled = not in_room
	leave_btn.disabled = not in_room
	ready_btn.disabled = not in_room or NetworkManager.is_host
	ready_btn.text = "UNREADY" if _local_ready else "READY"

	for c: Node in players_box.get_children():
		c.queue_free()

	if not in_room:
		room_meta_label.text = "Create or join a room on the left to play 2P SOC Co-Op or 1v1 Breach Duel."
		launch_btn.disabled = true
		return

	var mode_txt: String = "2-PLAYER SOC CO-OP (SHARED CORE)" if NetworkManager.match_mode == "coop" else "1V1 BREACH DUEL (SEND THREATS)"
	room_meta_label.text = "MODE: %s  |  MAP: %s  |  SEED #%d" % [
		mode_txt,
		NetworkManager.match_map_id.to_upper().replace("_", " "),
		NetworkManager.match_seed,
	]

	var all_ready: bool = true
	for p: Dictionary in NetworkManager.players:
		var slot: int = int(p.get("slot", 1))
		var pname: String = str(p.get("name", "Player"))
		var is_r: bool = bool(p.get("ready", false))
		var is_h: bool = bool(p.get("is_host", false))
		if not is_r:
			all_ready = false
		var p_panel: PanelContainer = PanelContainer.new()
		var pcol: Color = NetworkManager.get_peer_color(slot)
		p_panel.add_theme_stylebox_override("panel", UITokens.make_panel_box(UITokens.BLUE_ELEVATED, pcol, 2, 5, 10.0, 8.0))
		var row: HBoxContainer = HBoxContainer.new()
		p_panel.add_child(row)
		var name_l: Label = Label.new()
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.text = "P%d: %s%s" % [slot, pname, " (HOST)" if is_h else ""]
		name_l.add_theme_color_override("font_color", pcol)
		row.add_child(name_l)
		var st_l: Label = Label.new()
		st_l.text = "READY" if is_r else "WAITING..."
		st_l.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN if is_r else UITokens.WARNING_ORANGE)
		row.add_child(st_l)
		players_box.add_child(p_panel)

	var enough_players: bool = NetworkManager.players.size() >= 2
	launch_btn.disabled = not (NetworkManager.is_host and enough_players and all_ready)
	if not enough_players:
		feedback_label.text = "Share Room Code '%s' — waiting for Player 2 to join..." % NetworkManager.room_code
		feedback_label.add_theme_color_override("font_color", UITokens.WARNING_ORANGE)
	elif not all_ready:
		feedback_label.text = "Player 2 joined! Waiting for Ready check."
		feedback_label.add_theme_color_override("font_color", UITokens.BLUE_LIGHT)
	else:
		feedback_label.text = "All players ready! Host can press LAUNCH MATCH."
		feedback_label.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN)


func _on_match_started(mode: String, map_id: String, seed_val: int) -> void:
	AudioManager.play_sfx("wave_start")
	ModeManager.set_mode(ModeManager.GameMode.DEFENCE)
	GameState.sandbox_mode = false
	GameState.active_challenge.clear()
	GameState.challenge_upgrades_disabled = false
	GameState.challenge_perfect_network = false
	GameState.challenge_endless = false
	GameState.challenge_seed = seed_val
	GameState.selected_level_id = map_id
	GameState.selected_level_path = "res://data/waves/level_02.tres" if map_id == "data_center" else ("res://data/waves/level_03.tres" if map_id == "cyber_city" else "res://data/waves/level_01.tres")
	ProgressManager.active_campaign_chapter = 0
	ProgressManager.last_run_from_campaign = false
	feedback_label.text = "Launching %s on %s..." % [mode.to_upper(), map_id.to_upper()]
	UIManager.change_scene("res://scenes/levels/level_01.tscn")


func _on_back_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	NetworkManager.end_match_cleanup()
	UIManager.change_scene("res://scenes/ui/screens/main_menu.tscn")
