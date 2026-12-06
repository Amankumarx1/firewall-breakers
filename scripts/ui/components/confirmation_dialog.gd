class_name ConfirmationDialogModal
extends Control

@onready var title_lbl: Label = $Center/Panel/VBox/TitleLbl
@onready var msg_lbl: Label = $Center/Panel/VBox/MsgLbl
@onready var cancel_btn: Button = $Center/Panel/VBox/Buttons/CancelBtn
@onready var confirm_btn: Button = $Center/Panel/VBox/Buttons/ConfirmBtn

var _on_confirm: Callable = Callable()


func setup(data: Dictionary) -> void:
	if title_lbl != null:
		title_lbl.text = str(data.get("title", "CONFIRM ACTION")).to_upper()
	if msg_lbl != null:
		msg_lbl.text = str(data.get("message", "Are you sure?"))
	if cancel_btn != null:
		cancel_btn.text = str(data.get("cancel_text", "CANCEL"))
	if confirm_btn != null:
		confirm_btn.text = str(data.get("confirm_text", "CONFIRM"))
		if bool(data.get("danger", false)):
			confirm_btn.theme_type_variation = &"DangerButton"
		else:
			confirm_btn.theme_type_variation = &"PrimaryButton"
	var cb: Variant = data.get("on_confirm", Callable())
	if cb is Callable:
		_on_confirm = cb as Callable


func _ready() -> void:
	cancel_btn.pressed.connect(on_cancel_pressed)
	confirm_btn.pressed.connect(_on_confirm_pressed)
	cancel_btn.grab_focus()


func _on_confirm_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	var cb: Callable = _on_confirm
	UIManager.pop_modal()
	if cb.is_valid():
		cb.call()


func on_cancel_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	UIManager.pop_modal()
