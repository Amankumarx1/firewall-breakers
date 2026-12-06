class_name CreditsModal
extends Control

@onready var close_btn: Button = $Center/Panel/VBox/CloseBtn


func _ready() -> void:
	close_btn.pressed.connect(on_cancel_pressed)
	close_btn.grab_focus()


func on_cancel_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	UIManager.pop_modal()
