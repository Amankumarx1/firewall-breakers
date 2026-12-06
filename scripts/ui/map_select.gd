class_name MapSelect
extends Control

const ROOMS: Array[Dictionary] = [
	{
		"id": "server_room",
		"path": "res://data/waves/level_01.tres",
		"waves": 10,
		"tag": "10 WAVES · 4 GATEWAYS",
	},
	{
		"id": "data_center",
		"path": "res://data/waves/level_02.tres",
		"waves": 12,
		"tag": "12 WAVES · 4 GATEWAYS",
	},
	{
		"id": "cyber_city",
		"path": "res://data/waves/level_03.tres",
		"waves": 15,
		"tag": "15 WAVES · 4 GATEWAYS",
	},
]

@onready var root_vbox: VBoxContainer = $VBox
@onready var card_1: PanelContainer = $VBox/CardsRow/MapCard1
@onready var card_2: PanelContainer = $VBox/CardsRow/MapCard2
@onready var card_3: PanelContainer = $VBox/CardsRow/MapCard3
@onready var stars_1: Label = $VBox/CardsRow/MapCard1/VBox/StarsLabel
@onready var stars_2: Label = $VBox/CardsRow/MapCard2/VBox/StarsLabel
@onready var stars_3: Label = $VBox/CardsRow/MapCard3/VBox/StarsLabel
@onready var diff_btn: Button = $VBox/BottomRow/DifficultyBtn
@onready var sandbox_btn: Button = $VBox/BottomRow/SandboxBtn
@onready var start_btn: Button = $VBox/BottomRow/StartBtn
@onready var back_btn: Button = $VBox/BottomRow/BackBtn

var _selected_idx: int = 0
var _cards: Array[PanelContainer] = []
var _star_labels: Array[Label] = []


func _ready() -> void:
	ModeManager.set_mode(ModeManager.GameMode.DEFENCE)
	UITokens.apply_blue_button(diff_btn, false)
	if sandbox_btn != null:
		UITokens.apply_blue_button(sandbox_btn, false)
	UITokens.apply_blue_button(start_btn, true)
	UITokens.apply_blue_button(back_btn, false)
	_cards = [card_1, card_2, card_3]
	_star_labels = [stars_1, stars_2, stars_3]

	for i: int in range(_cards.size()):
		var room: Dictionary = ROOMS[i]
		var rid: String = str(room["id"])
		var best: int = int(GameState.best_stars.get(rid, 0))
		_star_labels[i].text = ("BEST: %s" % "*".repeat(best)) if best > 0 else str(room["tag"])
		var idx: int = i
		_cards[i].gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				AudioManager.play_sfx("ui_click")
				_select_room(idx)
		)

	# Restore previously selected room
	for i: int in range(ROOMS.size()):
		if str(ROOMS[i]["id"]) == GameState.selected_level_id:
			_selected_idx = i
			break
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
	if root_vbox != null:
		var pad_x: float = maxf(20.0, (vp.x - 860.0) * 0.5)
		var pad_y: float = maxf(16.0, (vp.y - 540.0) * 0.5)
		root_vbox.offset_left = pad_x
		root_vbox.offset_right = -pad_x
		root_vbox.offset_top = pad_y
		root_vbox.offset_bottom = -pad_y
	var avail_w: float = minf(vp.x - 40.0, 860.0)
	var card_w: float = clampf((avail_w - 36.0) / 3.0, 190.0, 256.0)
	for c: PanelContainer in _cards:
		if c != null:
			c.custom_minimum_size.x = card_w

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


func _select_room(idx: int) -> void:
	_selected_idx = clampi(idx, 0, ROOMS.size() - 1)
	for i: int in range(_cards.size()):
		if i == _selected_idx:
			_cards[i].add_theme_stylebox_override("panel", UITokens.make_panel_box(UITokens.BLUE_ELEVATED, UITokens.BLUE_PRIMARY, 2, 6, 12.0, 10.0))
			_cards[i].modulate = Color.WHITE
		else:
			_cards[i].add_theme_stylebox_override("panel", UITokens.make_panel_box(UITokens.BLUE_SURFACE, UITokens.BLUE_BORDER, 2, 6, 12.0, 10.0))
			_cards[i].modulate = Color(0.86, 0.91, 0.98, 1.0)
	var r: Dictionary = ROOMS[_selected_idx]
	GameState.selected_level_id = str(r["id"])
	GameState.selected_level_path = str(r["path"])


func _refresh_difficulty_btn() -> void:
	if GameState.hardened_mode:
		diff_btn.text = "MODE: HARDENED (+30% HP)"
		UITokens.apply_red_button(diff_btn, false)
	else:
		diff_btn.text = "MODE: STANDARD"
		UITokens.apply_blue_button(diff_btn, false)
