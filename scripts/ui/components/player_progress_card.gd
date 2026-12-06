class_name PlayerProgressCard
extends PanelContainer

## Displays player avatar, username, rank, level, and animated XP progress from ProgressManager.

@onready var avatar_rect: TextureRect = $Margin/VBox/TopRow/AvatarFrame/Avatar
@onready var name_lbl: Label = $Margin/VBox/TopRow/InfoBox/NameLabel
@onready var rank_lbl: Label = $Margin/VBox/TopRow/InfoBox/RankLabel
@onready var lv_pill: PanelContainer = $Margin/VBox/TopRow/LevelPill
@onready var lv_lbl: Label = $Margin/VBox/TopRow/LevelPill/LvLabel
@onready var xp_title_lbl: Label = $Margin/VBox/XpRow/XpTitle
@onready var xp_val_lbl: Label = $Margin/VBox/XpRow/XpValue
@onready var xp_bar: ProgressBar = $Margin/VBox/XpBar

var _bar_tween: Tween = null


func _ready() -> void:
	add_theme_stylebox_override("panel", UITokens.make_panel_box(UITokens.PANEL_BACKGROUND, UITokens.MAIN_BORDER, 2, 4, 0.0, 0.0))
	if lv_pill != null:
		lv_pill.add_theme_stylebox_override("panel", UITokens.make_panel_box(UITokens.ELEVATED_PANEL, UITokens.REWARD_GOLD, 1, 4, 8.0, 4.0))
	if xp_bar != null:
		var bg: StyleBoxFlat = UITokens.make_panel_box(Color("#081426"), UITokens.MAIN_BORDER, 1, 3, 0.0, 0.0)
		var fill: StyleBoxFlat = UITokens.make_panel_box(UITokens.BLUE_PRIMARY, UITokens.BLUE_LIGHT, 0, 2, 0.0, 0.0)
		xp_bar.add_theme_stylebox_override("background", bg)
		xp_bar.add_theme_stylebox_override("fill", fill)
	refresh(false)
	if ProgressManager != null and not ProgressManager.profile_updated.is_connected(_on_profile_updated):
		ProgressManager.profile_updated.connect(_on_profile_updated)


func _exit_tree() -> void:
	if ProgressManager != null and ProgressManager.profile_updated.is_connected(_on_profile_updated):
		ProgressManager.profile_updated.disconnect(_on_profile_updated)


func _on_profile_updated() -> void:
	refresh(true)


func set_compact(is_compact: bool) -> void:
	var mar: MarginContainer = $Margin as MarginContainer
	if mar != null:
		var px: int = 10 if is_compact else 12
		var py: int = 8 if is_compact else 10
		mar.add_theme_constant_override("margin_left", px)
		mar.add_theme_constant_override("margin_right", px)
		mar.add_theme_constant_override("margin_top", py)
		mar.add_theme_constant_override("margin_bottom", py)
	if name_lbl != null:
		name_lbl.add_theme_font_size_override("font_size", 12 if is_compact else 13)
	if xp_bar != null:
		xp_bar.custom_minimum_size.y = 10 if is_compact else 12


func refresh(animate: bool = false) -> void:
	if not is_instance_valid(self) or ProgressManager == null or name_lbl == null:
		return
	var lv: int = ProgressManager.get_player_level()
	var total_xp: int = ProgressManager.total_xp
	var next_xp: int = ProgressManager.get_next_level_xp()
	var rank_name: String = ProgressManager.get_rank_title()
	name_lbl.text = ProgressManager.player_username.to_upper()
	rank_lbl.text = "%s · %d XP" % [rank_name, total_xp]
	lv_lbl.text = "LV %d" % lv
	if xp_title_lbl != null:
		xp_title_lbl.text = "NEXT LEVEL" if total_xp < next_xp else "MAX RANK"
	if xp_val_lbl != null:
		xp_val_lbl.text = "%d / %d XP" % [total_xp, maxi(1, next_xp)]
	if xp_bar != null:
		xp_bar.max_value = maxf(1.0, float(next_xp))
		var target_val: float = clampf(float(total_xp), 0.0, xp_bar.max_value)
		if animate and GameState.animations_enabled():
			if _bar_tween != null and _bar_tween.is_valid():
				_bar_tween.kill()
			_bar_tween = create_tween()
			_bar_tween.tween_property(xp_bar, "value", target_val, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		else:
			xp_bar.value = target_val
	if avatar_rect != null:
		var badge_id: String = str(ProgressManager.equipped_cosmetics.get("badge", "default_shield"))
		var badge_path: String = "res://assets/ui/shield_emblem.png" if badge_id != "default_shield" and ResourceLoader.exists("res://assets/ui/shield_emblem.png") else "res://assets/ui/icons/shield.png"
		avatar_rect.texture = load(badge_path) as Texture2D
