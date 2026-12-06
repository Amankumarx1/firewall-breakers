class_name EnemyInfoScreen
extends Control

const ENEMY_CARD_SCENE: PackedScene = preload("res://scenes/ui/components/enemy_card.tscn")

@onready var grid: GridContainer = $Center/Panel/VBox/Scroll/Grid
@onready var close_btn: Button = $Center/Panel/VBox/Header/CloseBtn


func _ready() -> void:
	close_btn.pressed.connect(on_cancel_pressed)
	UITokens.apply_blue_button(close_btn, false)
	for c: Node in grid.get_children():
		c.queue_free()
	for ed: EnemyData in GameState.get_main_enemies():
		var card: EnemyCard = ENEMY_CARD_SCENE.instantiate() as EnemyCard
		grid.add_child(card)
		card.setup(ed)
	_apply_columns()
	var rmgr: Node = get_node_or_null("/root/ResponsiveManager")
	if rmgr != null and not rmgr.is_connected("layout_changed", _on_layout_changed):
		rmgr.connect("layout_changed", _on_layout_changed)
	close_btn.grab_focus()


func _exit_tree() -> void:
	var rmgr: Node = get_node_or_null("/root/ResponsiveManager")
	if rmgr != null and rmgr.is_connected("layout_changed", _on_layout_changed):
		rmgr.disconnect("layout_changed", _on_layout_changed)


func _on_layout_changed(_prof: int, _metrics: Dictionary) -> void:
	_apply_columns()


func _apply_columns() -> void:
	if grid == null:
		return
	var rmgr: Node = get_node_or_null("/root/ResponsiveManager")
	var prof: int = int(rmgr.get("current_profile")) if rmgr != null else 0
	grid.columns = 2 if prof == 3 else (3 if prof == 2 else 4)


func on_cancel_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	UIManager.pop_modal()
