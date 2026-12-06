class_name SectionHeader
extends VBoxContainer

## Reusable centered section title, subtitle, and restrained accent divider.

@onready var title_lbl: Label = $TitleLabel
@onready var sub_lbl: Label = $SubtitleLabel
@onready var divider: ColorRect = $Divider


func configure(title_text: String, subtitle_text: String = "", accent_color: Color = UITokens.BLUE_PRIMARY, compact: bool = false) -> void:
	if title_lbl != null:
		title_lbl.text = title_text
		title_lbl.add_theme_color_override("font_color", accent_color)
		title_lbl.add_theme_font_size_override("font_size", 16 if compact else 20)
	if sub_lbl != null:
		sub_lbl.text = subtitle_text
		sub_lbl.visible = not subtitle_text.is_empty()
		sub_lbl.add_theme_font_size_override("font_size", 10 if compact else 11)
	if divider != null:
		divider.color = Color(accent_color.r, accent_color.g, accent_color.b, 0.55)
