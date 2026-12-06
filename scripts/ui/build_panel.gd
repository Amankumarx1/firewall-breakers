class_name BuildPanel
extends Control

const TOWER_CARD_SCENE: PackedScene = preload("res://scenes/ui/components/tower_card.tscn")

@onready var cards_row: GridContainer = $Center/Panel/VBox/CardsScroll/CardsRow
@onready var close_btn: Button = $Center/Panel/VBox/Header/CloseBtn


func _ready() -> void:
	add_to_group("build_panel_group")
	visible = false
	if close_btn != null:
		close_btn.pressed.connect(close_panel)
		UITokens.apply_blue_button(close_btn, false)
	var pnl: PanelContainer = get_node_or_null("Center/Panel") as PanelContainer
	if pnl != null:
		pnl.add_theme_stylebox_override("panel", UITokens.make_panel_box(UITokens.BLUE_SURFACE, UITokens.BLUE_PRIMARY, 2, 6, 12.0, 10.0))
	visibility_changed.connect(_on_visibility_changed)
	Events.request_toggle_build_panel.connect(toggle_panel)
	var rmgr: Node = get_node_or_null("/root/ResponsiveManager")
	if rmgr != null:
		rmgr.connect("layout_changed", _on_layout_changed)
		_on_layout_changed(int(rmgr.get("current_profile")), {})
	_populate()


func _exit_tree() -> void:
	if Events.request_toggle_build_panel.is_connected(toggle_panel):
		Events.request_toggle_build_panel.disconnect(toggle_panel)
	var rmgr: Node = get_node_or_null("/root/ResponsiveManager")
	if rmgr != null and rmgr.is_connected("layout_changed", _on_layout_changed):
		rmgr.disconnect("layout_changed", _on_layout_changed)


func _on_layout_changed(prof: int, _metrics: Dictionary) -> void:
	var cols: int = 5
	var pw: float = 916.0
	var sw: float = 892.0
	var ph: float = 420.0
	var sh: float = 360.0
	if prof == 2:
		cols = 4
		pw = 740.0
		sw = 716.0
	elif prof == 3:
		cols = 3
		pw = 560.0
		sw = 538.0
		ph = 370.0
		sh = 310.0
	if cards_row != null:
		cards_row.columns = cols
	var pnl: Control = get_node_or_null("Center/Panel") as Control
	var scr: ScrollContainer = get_node_or_null("Center/Panel/VBox/CardsScroll") as ScrollContainer
	if pnl != null:
		pnl.custom_minimum_size = Vector2(pw, ph)
	if scr != null:
		scr.custom_minimum_size = Vector2(sw, sh)


func _on_visibility_changed() -> void:
	if visible and close_btn != null and is_inside_tree():
		close_btn.grab_focus()


func _populate() -> void:
	if cards_row == null:
		return
	for c: Node in cards_row.get_children():
		c.queue_free()
	for td: TowerData in GameState.get_tower_catalog():
		var card: TowerCard = TOWER_CARD_SCENE.instantiate() as TowerCard
		cards_row.add_child(card)
		card.setup(td)
		card.build_requested.connect(_on_build_requested)


func toggle_panel() -> void:
	if visible:
		close_panel()
	else:
		open_panel()


func open_panel() -> void:
	visible = true
	for c: Node in cards_row.get_children():
		if c is TowerCard:
			(c as TowerCard).refresh_affordability()


func close_panel() -> void:
	visible = false


func _on_build_requested(td: TowerData) -> void:
	close_panel()
	if GameState.can_afford(td.cost):
		Events.build_mode_entered.emit(td)
	else:
		GameState.spend_budget(td.cost)
