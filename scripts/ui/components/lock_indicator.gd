class_name LockIndicator
extends HBoxContainer

const LOCK_ICON: Texture2D = preload("res://assets/ui/icons/padlock.png")

@onready var icon_rect: TextureRect = $Icon
@onready var lbl: Label = $StateLbl


func configure(is_locked: bool, is_completed: bool, ready_label: String = "READY") -> void:
	if icon_rect != null:
		icon_rect.texture = LOCK_ICON
		icon_rect.visible = is_locked
	if lbl != null:
		if is_locked:
			lbl.text = "LOCKED"
			lbl.add_theme_color_override("font_color", UITokens.MUTED_TEXT)
		elif is_completed:
			lbl.text = "DONE"
			lbl.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN)
		else:
			lbl.text = ready_label
			lbl.add_theme_color_override("font_color", UITokens.NEON_CYAN)
