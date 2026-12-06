class_name ModeButton
extends Button

## Prominent primary mode navigation card/button with distinct Purple (Campaign) or Blue (Defence) theme.

@export_enum("purple", "blue", "teal") var theme_variant: String = "blue"
@export var title_text: String = "MODE"
@export var subtitle_text: String = ""
@export var icon_texture: Texture2D = null

@onready var accent_strip: ColorRect = $AccentStrip
@onready var icon_rect: TextureRect = $Margin/HBox/IconRect
@onready var title_lbl: Label = $Margin/HBox/TextBox/TitleLabel
@onready var sub_lbl: Label = $Margin/HBox/TextBox/SubLabel


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	configure(title_text, subtitle_text, theme_variant, icon_texture)


func configure(p_title: String, p_sub: String, p_variant: String, p_icon: Texture2D = null) -> void:
	title_text = p_title
	subtitle_text = p_sub
	theme_variant = p_variant
	if p_icon != null:
		icon_texture = p_icon
	if title_lbl != null:
		title_lbl.text = p_title
	if sub_lbl != null:
		sub_lbl.text = p_sub
		sub_lbl.visible = not p_sub.is_empty()
	if icon_rect != null and icon_texture != null:
		icon_rect.texture = icon_texture
	_apply_variant_style()


func set_compact(is_compact: bool) -> void:
	custom_minimum_size.y = 46.0 if is_compact else 56.0
	if title_lbl != null:
		title_lbl.add_theme_font_size_override("font_size", 12 if is_compact else 13)
	if sub_lbl != null:
		sub_lbl.visible = (not is_compact) and (not subtitle_text.is_empty())
	if icon_rect != null:
		var sz: float = 20.0 if is_compact else 26.0
		icon_rect.custom_minimum_size = Vector2(sz, sz)


func _apply_variant_style() -> void:
	var is_purple: bool = (theme_variant == "purple")
	var is_teal: bool = (theme_variant == "teal")
	var bg_n: Color = Color("#241447") if is_purple else (Color("#09353E") if is_teal else Color("#113D7C"))
	var bg_h: Color = Color("#341E63") if is_purple else (Color("#0F515E") if is_teal else Color("#1764C5"))
	var bg_p: Color = Color("#1B0E36") if is_purple else (Color("#06252B") if is_teal else Color("#0D2F60"))
	var bd_n: Color = UITokens.NEON_PURPLE if is_purple else (UITokens.BRIGHT_TEAL if is_teal else UITokens.BLUE_PRIMARY)
	var bd_h: Color = Color("#D6ACFF") if is_purple else (Color("#64F3DF") if is_teal else UITokens.BLUE_LIGHT)
	if accent_strip != null:
		accent_strip.color = bd_n
	add_theme_stylebox_override("normal", UITokens.make_panel_box(bg_n, bd_n, 2, 4, 0.0, 0.0))
	add_theme_stylebox_override("hover", UITokens.make_panel_box(bg_h, bd_h, 2, 4, 0.0, 0.0))
	add_theme_stylebox_override("focus", UITokens.make_panel_box(bg_h, Color("#FFFFFF"), 2, 4, 0.0, 0.0))
	add_theme_stylebox_override("pressed", UITokens.make_panel_box(bg_p, bd_h, 2, 4, 0.0, 0.0))
	if title_lbl != null:
		title_lbl.add_theme_color_override("font_color", UITokens.PRIMARY_TEXT)
	if sub_lbl != null:
		sub_lbl.add_theme_color_override("font_color", Color("#CBB2FF") if is_purple else (Color("#7CF7E4") if is_teal else UITokens.BLUE_LIGHT))
