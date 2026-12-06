class_name UITokens
extends RefCounted

# Shared foundation palette
const DEEP_BACKGROUND := Color("#050B16")
const SECONDARY_BACKGROUND := Color("#07111F")
const PANEL_BACKGROUND := Color("#0D1B30")
const ELEVATED_PANEL := Color("#132943")
const DARK_SURFACE := Color("#10233B")
const CARD_SURFACE := Color("#10233B")
const MODAL_OVERLAY := Color(0.0196078, 0.0431373, 0.101961, 0.78)

# Accent colors
const NEON_CYAN := Color("#64C8FF")
const ELECTRIC_BLUE := Color("#168BFF")
const BRIGHT_TEAL := Color("#00BFA6")
const SOFT_CYAN := Color("#79E8FF")

# Semantic colors
const THREAT_RED := Color("#FF354F")
const GATE_RED := Color("#FF426D")
const WARNING_ORANGE := Color("#FFAA35")
const API_AMBER := Color("#FF9F43")
const NEON_PURPLE := Color("#B56AFF")
const REWARD_GOLD := Color("#F5D547")
const SUCCESS_GREEN := Color("#4ADE80")
const NEUTRAL_ACCENT := Color("#A4B8D3")

# Text colors
const PRIMARY_TEXT := Color("#EAF4FF")
const SECONDARY_TEXT := Color("#A9C1DB")
const MUTED_TEXT := Color("#7186A5")
const DISABLED_TEXT := Color("#4B5D79")

# Border colors
const MAIN_BORDER := Color("#24496B")
const ACTIVE_BORDER := Color("#168BFF")
const INACTIVE_BORDER := Color("#1B3654")

# Placement & preview tints
const VALID_BUILD_TINT := Color(0.29, 0.87, 0.50, 0.55)
const INVALID_BUILD_TINT := Color(1.0, 0.26, 0.43, 0.55)
const RANGE_RING_FILL := Color(0.0, 0.85, 1.0, 0.10)
const RANGE_RING_STROKE := Color(0.0, 0.85, 1.0, 0.70)

# Hex strings for BBCode / RichTextLabel (sourced only here per 15.9)
const HEX_PRIMARY_TEXT := "#EAF4FF"
const HEX_SECONDARY_TEXT := "#A4B8D3"
const HEX_NEON_CYAN := "#00D9FF"
const HEX_THREAT_RED := "#FF426D"
const HEX_WARNING_ORANGE := "#FF9F43"
const HEX_NEON_PURPLE := "#B56AFF"
const HEX_REWARD_GOLD := "#F5B942"
const HEX_SUCCESS_GREEN := "#4ADE80"
const HEX_SOFT_CYAN := "#79E8FF"

# ---------------------------------------------------------------------------
# RED TEAM VISUAL IDENTITY (Attack Mode)
# ---------------------------------------------------------------------------
const RED_BG := Color("#100912")
const RED_SURFACE := Color("#1B101C")
const RED_ELEVATED := Color("#2A1421")
const RED_BORDER := Color("#512035")
const RED_PRIMARY := Color("#FF354F")
const RED_SECONDARY := Color("#D92145")
const RED_LIGHT := Color("#FF7890")
const RED_DARK := Color("#8F1834")
const RED_TEXT := Color("#FFF0F2")
const RED_TEXT_SEC := Color("#C5AAB3")
const HEX_RED_PRIMARY := "#FF354F"
const HEX_RED_LIGHT := "#FF7890"
const HEX_RED_TEXT := "#FFF0F2"

# ---------------------------------------------------------------------------
# BLUE TEAM VISUAL IDENTITY (Defence Mode)
# ---------------------------------------------------------------------------
const BLUE_BG := Color("#07111F")
const BLUE_SURFACE := Color("#0D1B30")
const BLUE_ELEVATED := Color("#132943")
const BLUE_BORDER := Color("#24496B")
const BLUE_PRIMARY := Color("#168BFF")
const BLUE_SECONDARY := Color("#1764C5")
const BLUE_DEEP := Color("#113D7C")
const BLUE_LIGHT := Color("#64C8FF")
const BLUE_TEXT := Color("#EAF4FF")
const BLUE_TEXT_SEC := Color("#A9C1DB")
const HEX_BLUE_PRIMARY := "#168BFF"
const HEX_BLUE_LIGHT := "#64C8FF"
const HEX_BLUE_TEXT := "#EAF5FF"


static func make_panel_box(bg: Color, border: Color, border_w: int = 2, corner_r: int = 4, pad_x: float = 10.0, pad_y: float = 8.0) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_top = border_w
	sb.border_width_right = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = corner_r
	sb.corner_radius_top_right = corner_r
	sb.corner_radius_bottom_right = corner_r
	sb.corner_radius_bottom_left = corner_r
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func apply_red_button(btn: Button, is_primary: bool = false) -> void:
	if btn == null:
		return
	var bg_norm: Color = RED_PRIMARY if is_primary else RED_ELEVATED
	var bd_norm: Color = RED_LIGHT if is_primary else RED_BORDER
	var bg_hov: Color = RED_LIGHT if is_primary else RED_DARK
	var bd_hov: Color = RED_TEXT if is_primary else RED_PRIMARY
	btn.add_theme_stylebox_override("normal", make_panel_box(bg_norm, bd_norm, 2, 4, 10.0, 6.0))
	btn.add_theme_stylebox_override("hover", make_panel_box(bg_hov, bd_hov, 2, 4, 10.0, 6.0))
	btn.add_theme_stylebox_override("pressed", make_panel_box(RED_SECONDARY, RED_LIGHT, 2, 4, 10.0, 6.0))
	btn.add_theme_stylebox_override("disabled", make_panel_box(RED_SURFACE, Color(RED_BORDER.r, RED_BORDER.g, RED_BORDER.b, 0.45), 1, 4, 10.0, 6.0))
	btn.add_theme_color_override("font_color", RED_BG if is_primary else RED_TEXT)
	btn.add_theme_color_override("font_hover_color", RED_BG if is_primary else RED_TEXT)
	btn.add_theme_color_override("font_pressed_color", RED_TEXT)


static func apply_blue_button(btn: Button, is_primary: bool = false) -> void:
	if btn == null:
		return
	var bg_norm: Color = BLUE_PRIMARY if is_primary else DARK_SURFACE
	var bd_norm: Color = BLUE_LIGHT if is_primary else BLUE_BORDER
	var bg_hov: Color = BLUE_SECONDARY if is_primary else ELEVATED_PANEL
	var bd_hov: Color = Color("#FFFFFF") if is_primary else BLUE_PRIMARY
	btn.add_theme_stylebox_override("normal", make_panel_box(bg_norm, bd_norm, 2, 4, 12.0, 8.0))
	btn.add_theme_stylebox_override("hover", make_panel_box(bg_hov, bd_hov, 2, 4, 12.0, 8.0))
	btn.add_theme_stylebox_override("focus", make_panel_box(bg_hov, BLUE_LIGHT, 2, 4, 12.0, 8.0))
	btn.add_theme_stylebox_override("pressed", make_panel_box(BLUE_DEEP, BLUE_LIGHT, 2, 4, 12.0, 8.0))
	btn.add_theme_stylebox_override("disabled", make_panel_box(BLUE_SURFACE, Color(BLUE_BORDER.r, BLUE_BORDER.g, BLUE_BORDER.b, 0.45), 1, 4, 12.0, 8.0))
	btn.add_theme_color_override("font_color", Color("#FFFFFF") if is_primary else PRIMARY_TEXT)
	btn.add_theme_color_override("font_hover_color", Color("#FFFFFF") if is_primary else BLUE_LIGHT)
	btn.add_theme_color_override("font_pressed_color", Color("#FFFFFF"))
	btn.add_theme_color_override("font_focus_color", Color("#FFFFFF") if is_primary else BLUE_LIGHT)


static func apply_purple_button(btn: Button) -> void:
	if btn == null:
		return
	var bg_norm := Color("#5F2CA8")
	var bg_hov := Color("#7438C9")
	var bg_prs := Color("#4B208A")
	btn.add_theme_stylebox_override("normal", make_panel_box(bg_norm, NEON_PURPLE, 2, 4, 12.0, 8.0))
	btn.add_theme_stylebox_override("hover", make_panel_box(bg_hov, Color("#D6ACFF"), 2, 4, 12.0, 8.0))
	btn.add_theme_stylebox_override("focus", make_panel_box(bg_hov, Color("#FFFFFF"), 2, 4, 12.0, 8.0))
	btn.add_theme_stylebox_override("pressed", make_panel_box(bg_prs, NEON_PURPLE, 2, 4, 12.0, 8.0))
	btn.add_theme_stylebox_override("disabled", make_panel_box(PANEL_BACKGROUND, INACTIVE_BORDER, 1, 4, 12.0, 8.0))
	btn.add_theme_color_override("font_color", Color("#FFFFFF"))
	btn.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	btn.add_theme_color_override("font_focus_color", Color("#FFFFFF"))
	btn.add_theme_color_override("font_pressed_color", Color("#EAF4FF"))


static func apply_neutral_button(btn: Button) -> void:
	if btn == null:
		return
	btn.add_theme_stylebox_override("normal", make_panel_box(DARK_SURFACE, MAIN_BORDER, 2, 4, 12.0, 8.0))
	btn.add_theme_stylebox_override("hover", make_panel_box(ELEVATED_PANEL, NEON_CYAN, 2, 4, 12.0, 8.0))
	btn.add_theme_stylebox_override("focus", make_panel_box(ELEVATED_PANEL, NEON_CYAN, 2, 4, 12.0, 8.0))
	btn.add_theme_stylebox_override("pressed", make_panel_box(PANEL_BACKGROUND, ELECTRIC_BLUE, 2, 4, 12.0, 8.0))
	btn.add_theme_stylebox_override("disabled", make_panel_box(PANEL_BACKGROUND, INACTIVE_BORDER, 1, 4, 12.0, 8.0))
	btn.add_theme_color_override("font_color", PRIMARY_TEXT)
	btn.add_theme_color_override("font_hover_color", NEON_CYAN)
	btn.add_theme_color_override("font_focus_color", NEON_CYAN)
	btn.add_theme_color_override("font_pressed_color", PRIMARY_TEXT)
