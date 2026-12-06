class_name ModeSelectionCard
extends PanelContainer

## Reusable Defence Mode map selection card with crisp thumbnail, difficulty badge, and selected state.

signal card_selected(card_id: String)

var card_id: String = ""
var is_selected: bool = false

@onready var top_bar: ColorRect = $VBox/TopAccentBar
@onready var thumb_rect: TextureRect = $VBox/ThumbFrame/Thumb
@onready var selected_tag: PanelContainer = $VBox/TopRow/SelectedBadge
@onready var diff_badge: PanelContainer = $VBox/TopRow/DiffBadge
@onready var diff_lbl: Label = $VBox/TopRow/DiffBadge/DiffLabel
@onready var title_lbl: Label = $VBox/TitleLabel
@onready var desc_lbl: Label = $VBox/DescLabel
@onready var stats_lbl: Label = $VBox/FooterPanel/StatsLabel


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL
	gui_input.connect(_on_gui_input)
	focus_entered.connect(_on_focus_entered)


func configure(cfg: Dictionary) -> void:
	card_id = str(cfg.get("id", ""))
	if thumb_rect != null and cfg.has("thumbnail") and cfg["thumbnail"] is Texture2D:
		thumb_rect.texture = cfg["thumbnail"] as Texture2D
	if title_lbl != null:
		title_lbl.text = str(cfg.get("title", "MAP"))
	if desc_lbl != null:
		desc_lbl.text = str(cfg.get("description", ""))
	if stats_lbl != null:
		stats_lbl.text = str(cfg.get("stats", ""))

	var diff_text: String = str(cfg.get("difficulty", "BEGINNER")).to_upper()
	var diff_col: Color = cfg.get("difficulty_color", UITokens.SUCCESS_GREEN) as Color
	if diff_lbl != null:
		diff_lbl.text = diff_text
		diff_lbl.add_theme_color_override("font_color", diff_col)
	if diff_badge != null:
		diff_badge.add_theme_stylebox_override("panel", UITokens.make_panel_box(
			Color(diff_col.r * 0.16, diff_col.g * 0.16, diff_col.b * 0.16, 1.0),
			Color(diff_col.r, diff_col.g, diff_col.b, 0.7),
			1, 3, 6.0, 2.0
		))
	if selected_tag != null:
		selected_tag.add_theme_stylebox_override("panel", UITokens.make_panel_box(
			UITokens.BLUE_PRIMARY,
			UITokens.BLUE_LIGHT,
			1, 3, 6.0, 2.0
		))
	set_selected(is_selected)


func set_selected(selected: bool) -> void:
	is_selected = selected
	if selected_tag != null:
		selected_tag.visible = selected
	if top_bar != null:
		top_bar.color = UITokens.BLUE_PRIMARY if selected else UITokens.INACTIVE_BORDER
	var bg: Color = UITokens.ELEVATED_PANEL if selected else UITokens.PANEL_BACKGROUND
	var bd: Color = UITokens.BLUE_PRIMARY if selected else UITokens.MAIN_BORDER
	add_theme_stylebox_override("panel", UITokens.make_panel_box(bg, bd, 2 if selected else 1, 5, 10.0, 10.0))
	if title_lbl != null:
		title_lbl.add_theme_color_override("font_color", Color("#FFFFFF") if selected else UITokens.PRIMARY_TEXT)


func set_stars_text(stats_txt: String) -> void:
	if stats_lbl != null:
		stats_lbl.text = stats_txt


func _on_gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			AudioManager.play_sfx("ui_click")
			card_selected.emit(card_id)
	elif ev.is_action_pressed("ui_accept"):
		AudioManager.play_sfx("ui_click")
		card_selected.emit(card_id)


func _on_focus_entered() -> void:
	if not is_selected and not card_id.is_empty():
		card_selected.emit(card_id)
