class_name MapSelect
extends Control

const ROOMS: Array[Dictionary] = [
	{
		"id": "server_room",
		"path": "res://data/waves/level_01.tres",
		"title": "SERVER ROOM",
		"difficulty": "BEGINNER",
		"difficulty_color": UITokens.SUCCESS_GREEN,
		"desc": "Protect the core perimeter and defend four incoming network gateways.",
		"tag": "10 WAVES · 4 GATEWAYS",
		"thumb": "res://assets/ui/map_thumb_server_room.png",
	},
	{
		"id": "data_center",
		"path": "res://data/waves/level_02.tres",
		"title": "DATA CENTER",
		"difficulty": "INTERMEDIATE",
		"difficulty_color": UITokens.WARNING_ORANGE,
		"desc": "Defend a larger infrastructure against coordinated attacks and advanced threats.",
		"tag": "12 WAVES · 4 GATEWAYS",
		"thumb": "res://assets/ui/map_thumb_data_center.png",
	},
	{
		"id": "cyber_city",
		"path": "res://data/waves/level_03.tres",
		"title": "CYBER CITY",
		"difficulty": "ADVANCED",
		"difficulty_color": UITokens.THREAT_RED,
		"desc": "Protect a high-speed city network against complex multi-route attacks and a major ransomware threat.",
		"tag": "15 WAVES · 4 GATEWAYS",
		"thumb": "res://assets/ui/map_thumb_cyber_city.png",
	},
]

const GATE_DEFS: Array[Dictionary] = [
	{"dir": "N", "name": "EMAIL GATEWAY", "color": Color("#FF426D"), "icon": "res://assets/sprites/tiles/gate_north_mail.png"},
	{"dir": "E", "name": "PUBLIC WEB GATEWAY", "color": Color("#B56AFF"), "icon": "res://assets/sprites/tiles/gate_east_web.png"},
	{"dir": "S", "name": "REMOTE ACCESS VPN", "color": Color("#00BFA6"), "icon": "res://assets/sprites/tiles/gate_south_vpn.png"},
	{"dir": "W", "name": "THIRD-PARTY API", "color": Color("#FF9F43"), "icon": "res://assets/sprites/tiles/gate_west_api.png"},
]

@onready var root_vbox: VBoxContainer = $VBox
@onready var header_box: SectionHeader = $VBox/HeaderBox
@onready var north_item: RouteLegendItem = $VBox/GatewayPreview/PrevVBox/GatesRow/NorthItem
@onready var east_item: RouteLegendItem = $VBox/GatewayPreview/PrevVBox/GatesRow/EastItem
@onready var south_item: RouteLegendItem = $VBox/GatewayPreview/PrevVBox/GatesRow/SouthItem
@onready var west_item: RouteLegendItem = $VBox/GatewayPreview/PrevVBox/GatesRow/WestItem
@onready var card_1: ModeSelectionCard = $VBox/CardsRow/MapCard1
@onready var card_2: ModeSelectionCard = $VBox/CardsRow/MapCard2
@onready var card_3: ModeSelectionCard = $VBox/CardsRow/MapCard3
@onready var diff_btn: MainMenuButton = $VBox/BottomRow/DifficultyBtn
@onready var sandbox_btn: MainMenuButton = $VBox/BottomRow/SandboxBtn
@onready var start_btn: Button = $VBox/BottomRow/StartBtn
@onready var back_btn: MainMenuButton = $VBox/BottomRow/BackBtn

var _selected_idx: int = 0
var _cards: Array[ModeSelectionCard] = []


func _ready() -> void:
	ModeManager.set_mode(ModeManager.GameMode.DEFENCE)
	UITokens.apply_blue_button(start_btn, true)

	if header_box != null:
		header_box.configure(
			"DEFENCE MODE — BLUE TEAM",
			"ARCHITECT LAYERED DEFENCES. LEARN EVERY CONTROL. STOP INCOMING THREATS.",
			UITokens.BLUE_PRIMARY,
			false
		)

	var gate_nodes: Array[RouteLegendItem] = [north_item, east_item, south_item, west_item]
	for i: int in range(mini(gate_nodes.size(), GATE_DEFS.size())):
		var gd: Dictionary = GATE_DEFS[i]
		if gate_nodes[i] != null:
			gate_nodes[i].configure(
				str(gd["dir"]),
				str(gd["name"]),
				gd["color"] as Color,
				load(str(gd["icon"])) as Texture2D
			)

	_cards = [card_1, card_2, card_3]
	for i: int in range(_cards.size()):
		var room: Dictionary = ROOMS[i]
		var rid: String = str(room["id"])
		var best: int = int(GameState.best_stars.get(rid, 0))
		var stats_str: String = "%s · BEST %s" % [str(room["tag"]), "*".repeat(best)] if best > 0 else str(room["tag"])
		_cards[i].configure({
			"id": rid,
			"title": str(room["title"]),
			"difficulty": str(room["difficulty"]),
			"difficulty_color": room["difficulty_color"],
			"description": str(room["desc"]),
			"stats": stats_str,
			"thumbnail": load(str(room["thumb"])) as Texture2D,
		})
		var idx: int = i
		_cards[i].card_selected.connect(func(_id: String) -> void:
			_select_room(idx)
		)

	for i: int in range(ROOMS.size()):
		if str(ROOMS[i]["id"]) == GameState.selected_level_id:
			_selected_idx = i
			break
	_select_room(_selected_idx)
	_apply_responsive_layout()
	if ResponsiveManager != null and not ResponsiveManager.layout_changed.is_connected(_on_responsive_layout):
		ResponsiveManager.layout_changed.connect(_on_responsive_layout)

	_refresh_difficulty_btn()
	diff_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		GameState.hardened_mode = not GameState.hardened_mode
		_refresh_difficulty_btn()
	)
	back_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		UIManager.change_scene("res://scenes/ui/screens/main_menu.tscn")
	)
	start_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		var r: Dictionary = ROOMS[_selected_idx]
		GameState.sandbox_mode = false
		GameState.selected_level_id = str(r["id"])
		GameState.selected_level_path = str(r["path"])
		ProgressManager.active_campaign_chapter = 0
		ProgressManager.last_run_from_campaign = false
		UIManager.change_scene("res://scenes/levels/level_01.tscn")
	)
	if sandbox_btn != null:
		sandbox_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click")
			var r: Dictionary = ROOMS[_selected_idx]
			GameState.sandbox_mode = true
			GameState.selected_level_id = str(r["id"])
			GameState.selected_level_path = str(r["path"])
			ProgressManager.active_campaign_chapter = 0
			ProgressManager.last_run_from_campaign = false
			UIManager.change_scene("res://scenes/levels/level_01.tscn")
		)
	start_btn.grab_focus()


func _exit_tree() -> void:
	if ResponsiveManager != null and ResponsiveManager.layout_changed.is_connected(_on_responsive_layout):
		ResponsiveManager.layout_changed.disconnect(_on_responsive_layout)


func _on_responsive_layout(_prof: int, _metrics: Dictionary) -> void:
	_apply_responsive_layout()


func _apply_responsive_layout() -> void:
	var vp: Vector2 = ResponsiveManager.logical_size if ResponsiveManager != null else get_viewport_rect().size
	var compact_h: bool = vp.y < 640.0
	if header_box != null:
		header_box.configure(
			"DEFENCE MODE — BLUE TEAM",
			"ARCHITECT LAYERED DEFENCES. LEARN EVERY CONTROL. STOP INCOMING THREATS.",
			UITokens.BLUE_PRIMARY,
			compact_h
		)
	if root_vbox != null:
		var pad_x: float = maxf(24.0, (vp.x - 1060.0) * 0.5)
		var pad_y: float = maxf(12.0 if compact_h else 18.0, (vp.y - 620.0) * 0.5)
		root_vbox.offset_left = pad_x
		root_vbox.offset_right = -pad_x
		root_vbox.offset_top = pad_y
		root_vbox.offset_bottom = -pad_y
		root_vbox.add_theme_constant_override("separation", 8 if compact_h else 12)
	var avail_w: float = minf(vp.x - 48.0, 1060.0)
	var card_w: float = clampf((avail_w - 32.0) / 3.0, 210.0, 320.0)
	var card_h: float = 270.0 if compact_h else 320.0
	for c: ModeSelectionCard in _cards:
		if c != null:
			c.custom_minimum_size = Vector2(card_w, card_h)


func _select_room(idx: int) -> void:
	_selected_idx = clampi(idx, 0, ROOMS.size() - 1)
	for i: int in range(_cards.size()):
		if _cards[i] != null:
			_cards[i].set_selected(i == _selected_idx)
	var r: Dictionary = ROOMS[_selected_idx]
	GameState.selected_level_id = str(r["id"])
	GameState.selected_level_path = str(r["path"])


func _refresh_difficulty_btn() -> void:
	if GameState.hardened_mode:
		diff_btn.text = "MODE: HARDENED (+30% HP)"
		UITokens.apply_red_button(diff_btn, false)
	else:
		diff_btn.text = "MODE: STANDARD"
		diff_btn.add_theme_stylebox_override("normal", UITokens.make_panel_box(UITokens.CARD_SURFACE, UITokens.MAIN_BORDER, 2, 4, 12.0, 6.0))
		diff_btn.add_theme_stylebox_override("hover", UITokens.make_panel_box(UITokens.ELEVATED_PANEL, UITokens.BLUE_LIGHT, 2, 4, 12.0, 6.0))
		diff_btn.add_theme_color_override("font_color", UITokens.PRIMARY_TEXT)
		diff_btn.add_theme_color_override("font_hover_color", UITokens.BLUE_LIGHT)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left"):
		AudioManager.play_sfx("ui_click")
		_select_room(posmod(_selected_idx - 1, ROOMS.size()))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		AudioManager.play_sfx("ui_click")
		_select_room((_selected_idx + 1) % ROOMS.size())
		get_viewport().set_input_as_handled()


func on_cancel_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	UIManager.change_scene("res://scenes/ui/screens/main_menu.tscn")
