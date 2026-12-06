class_name RouteLegendItem
extends PanelContainer

## Compact horizontal route identity badge for Defence Mode Selection.

@onready var dir_pill: Label = $VBox/HBox/DirPill
@onready var icon_rect: TextureRect = $VBox/HBox/IconRect
@onready var name_lbl: Label = $VBox/HBox/NameLabel
@onready var accent_bar: ColorRect = $VBox/AccentBar


func configure(dir_tag: String, route_name: String, accent_color: Color, icon_tex: Texture2D) -> void:
	add_theme_stylebox_override("panel", UITokens.make_panel_box(
		UITokens.PANEL_BACKGROUND,
		Color(accent_color.r, accent_color.g, accent_color.b, 0.65),
		1, 4, 8.0, 5.0
	))
	if dir_pill != null:
		dir_pill.text = dir_tag
		dir_pill.add_theme_color_override("font_color", accent_color)
	if icon_rect != null and icon_tex != null:
		icon_rect.texture = icon_tex
	if name_lbl != null:
		name_lbl.text = route_name
		name_lbl.add_theme_color_override("font_color", UITokens.PRIMARY_TEXT)
	if accent_bar != null:
		accent_bar.color = accent_color
