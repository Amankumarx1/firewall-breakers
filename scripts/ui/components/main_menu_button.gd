class_name MainMenuButton
extends Button

## Neutral utility menu button for secondary destinations (Profile, Settings, Credits, Exit).

@export var danger_hover: bool = false


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_style()


func set_compact(is_compact: bool) -> void:
	custom_minimum_size.y = 34.0 if is_compact else 38.0
	add_theme_font_size_override("font_size", 11 if is_compact else 12)


func _apply_style() -> void:
	var hov_bd: Color = UITokens.THREAT_RED if danger_hover else UITokens.NEON_CYAN
	var hov_tx: Color = UITokens.THREAT_RED if danger_hover else UITokens.NEON_CYAN
	add_theme_stylebox_override("normal", UITokens.make_panel_box(UITokens.CARD_SURFACE, UITokens.MAIN_BORDER, 2, 4, 12.0, 6.0))
	add_theme_stylebox_override("hover", UITokens.make_panel_box(UITokens.ELEVATED_PANEL, hov_bd, 2, 4, 12.0, 6.0))
	add_theme_stylebox_override("focus", UITokens.make_panel_box(UITokens.ELEVATED_PANEL, hov_bd, 2, 4, 12.0, 6.0))
	add_theme_stylebox_override("pressed", UITokens.make_panel_box(UITokens.PANEL_BACKGROUND, UITokens.BLUE_PRIMARY, 2, 4, 12.0, 6.0))
	add_theme_color_override("font_color", UITokens.PRIMARY_TEXT)
	add_theme_color_override("font_hover_color", hov_tx)
	add_theme_color_override("font_focus_color", hov_tx)
	add_theme_color_override("font_pressed_color", UITokens.PRIMARY_TEXT)
	add_theme_font_size_override("font_size", 12)
