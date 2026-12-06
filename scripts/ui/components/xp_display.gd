class_name XPDisplay
extends VBoxContainer

@onready var title_lbl: Label = $Row/TitleLbl
@onready var value_lbl: Label = $Row/ValueLbl
@onready var bar: ProgressBar = $Bar


func configure(label_text: String, current_val: int, max_val: int, accent_color: Color = UITokens.NEON_CYAN) -> void:
	if title_lbl != null:
		title_lbl.text = label_text
	if value_lbl != null:
		value_lbl.text = "%d / %d XP" % [current_val, maxi(1, max_val)]
		value_lbl.add_theme_color_override("font_color", accent_color)
	if bar != null:
		bar.max_value = maxf(1.0, float(max_val))
		bar.value = clampf(float(current_val), 0.0, bar.max_value)
		var fill: StyleBoxFlat = StyleBoxFlat.new()
		fill.bg_color = accent_color
		bar.add_theme_stylebox_override("fill", fill)
