class_name EnemyInfoScreen
extends Control

const ENEMY_CARD_SCENE: PackedScene = preload("res://scenes/ui/components/enemy_card.tscn")

@onready var grid: GridContainer = $Center/Panel/VBox/Grid
@onready var close_btn: Button = $Center/Panel/VBox/Header/CloseBtn


func _ready() -> void:
	close_btn.pressed.connect(on_cancel_pressed)
	for c: Node in grid.get_children():
		c.queue_free()
	for ed: EnemyData in GameState.get_main_enemies():
		var card: EnemyCard = ENEMY_CARD_SCENE.instantiate() as EnemyCard
		grid.add_child(card)
		card.setup(ed)
	close_btn.grab_focus()


func on_cancel_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	UIManager.pop_modal()
