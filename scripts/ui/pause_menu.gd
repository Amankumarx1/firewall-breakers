class_name PauseMenu
extends Control

@onready var resume_btn: Button = $Center/Panel/VBox/MenuBox/ResumeBtn
@onready var settings_btn: Button = $Center/Panel/VBox/MenuBox/SettingsBtn
@onready var restart_btn: Button = $Center/Panel/VBox/MenuBox/RestartBtn
@onready var exit_room_btn: Button = $Center/Panel/VBox/MenuBox/ExitRoomBtn
@onready var quit_game_btn: Button = $Center/Panel/VBox/MenuBox/QuitGameBtn

@onready var menu_box: VBoxContainer = $Center/Panel/VBox/MenuBox
@onready var confirm_box: VBoxContainer = $Center/Panel/VBox/ConfirmBox
@onready var confirm_label: Label = $Center/Panel/VBox/ConfirmBox/ConfirmLabel
@onready var confirm_yes_btn: Button = $Center/Panel/VBox/ConfirmBox/Row/YesBtn
@onready var confirm_no_btn: Button = $Center/Panel/VBox/ConfirmBox/Row/NoBtn

var _pending_action: String = ""


func _ready() -> void:
	confirm_box.visible = false
	resume_btn.pressed.connect(on_cancel_pressed)
	settings_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		UIManager.push_modal("res://scenes/ui/screens/settings_screen.tscn")
	)
	restart_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_ask_confirm("restart_wave", "Restart current wave?")
	)
	exit_room_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_ask_confirm("exit_room", "Exit this room and return to Room Selection?")
	)
	quit_game_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		var qmsg: String = "Return to Title Screen?" if GameState.is_web() else "Quit Firewall Defenders completely?"
		_ask_confirm("quit_game", qmsg)
	)
	confirm_no_btn.pressed.connect(_cancel_confirm)
	confirm_yes_btn.pressed.connect(_confirm_yes)
	var nm_p: Node = get_node_or_null("/root/NetworkManager")
	if nm_p != null and bool(nm_p.call("is_multiplayer")) and restart_btn != null:
		restart_btn.disabled = true
	resume_btn.grab_focus()


func _ask_confirm(action_id: String, msg: String) -> void:
	_pending_action = action_id
	confirm_label.text = msg
	menu_box.visible = false
	confirm_box.visible = true
	confirm_no_btn.grab_focus()


func _cancel_confirm() -> void:
	AudioManager.play_sfx("ui_click")
	_pending_action = ""
	confirm_box.visible = false
	menu_box.visible = true
	resume_btn.grab_focus()


func _confirm_yes() -> void:
	AudioManager.play_sfx("ui_click")
	if _pending_action == "restart_wave":
		UIManager.pop_modal()
		Events.request_restart_wave.emit()
	elif _pending_action == "exit_room":
		AudioManager.play_music("build_loop")
		var nm_ex: Node = get_node_or_null("/root/NetworkManager")
		if nm_ex != null and bool(nm_ex.call("is_multiplayer")):
			nm_ex.call("end_match_cleanup")
			UIManager.change_scene("res://scenes/ui/screens/multiplayer_lobby.tscn")
		else:
			UIManager.change_scene("res://scenes/ui/screens/map_select.tscn")
	elif _pending_action == "quit_game":
		var nm_q: Node = get_node_or_null("/root/NetworkManager")
		if nm_q != null:
			nm_q.call("end_match_cleanup")
		if GameState.is_web():
			AudioManager.play_music("build_loop")
			UIManager.change_scene("res://scenes/ui/screens/title_screen.tscn")
		else:
			get_tree().quit()


func on_cancel_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	UIManager.pop_modal()
