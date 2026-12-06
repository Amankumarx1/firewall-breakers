class_name AchievementCard
extends PanelContainer

@onready var icon_rect: TextureRect = $HBox/IconRect
@onready var status_lbl: Label = $HBox/StatusLbl
@onready var title_lbl: Label = $HBox/VBox/TitleLbl
@onready var desc_lbl: Label = $HBox/VBox/DescLbl


func configure(title_text: String, desc_text: String, unlocked: bool, xp_reward: int = 0, icon_path: String = "") -> void:
	if icon_rect != null:
		if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
			icon_rect.texture = load(icon_path) as Texture2D
			icon_rect.visible = icon_rect.texture != null
			icon_rect.modulate = Color.WHITE if unlocked else Color(0.45, 0.5, 0.6, 0.7)
		else:
			icon_rect.visible = false
	if status_lbl != null:
		status_lbl.text = "[UNLOCKED]" if unlocked else "[LOCKED]"
		status_lbl.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN if unlocked else UITokens.MUTED_TEXT)
	if title_lbl != null:
		var xp_str: String = (" (+%d XP)" % xp_reward) if xp_reward > 0 else ""
		title_lbl.text = "%s%s" % [title_text, xp_str]
		title_lbl.add_theme_color_override("font_color", UITokens.PRIMARY_TEXT if unlocked else UITokens.MUTED_TEXT)
	if desc_lbl != null:
		desc_lbl.text = desc_text
		desc_lbl.add_theme_color_override("font_color", UITokens.SECONDARY_TEXT if unlocked else UITokens.DISABLED_TEXT)
