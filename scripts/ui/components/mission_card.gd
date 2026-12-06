class_name MissionCard
extends PanelContainer

signal selected(card_id: String)

@onready var title_lbl: Label = $VBox/Top/TitleLbl
@onready var lock_ind: HBoxContainer = $VBox/Top/LockIndicator
@onready var meta_lbl: Label = $VBox/MetaLbl
@onready var desc_lbl: Label = $VBox/DescLbl
@onready var click_btn: Button = $ClickBtn

var card_id: String = ""
var _accent: Color = UITokens.NEON_CYAN
var _selected_state: bool = false


func _ready() -> void:
	click_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		selected.emit(card_id)
	)


func configure(data: Dictionary) -> void:
	card_id = str(data.get("id", ""))
	_accent = data.get("accent", UITokens.NEON_CYAN)
	var is_locked: bool = bool(data.get("locked", false))
	var is_done: bool = bool(data.get("completed", false))
	if title_lbl != null:
		title_lbl.text = str(data.get("title", card_id))
		title_lbl.add_theme_color_override("font_color", UITokens.MUTED_TEXT if is_locked else UITokens.PRIMARY_TEXT)
	if meta_lbl != null:
		meta_lbl.text = str(data.get("meta", ""))
		meta_lbl.add_theme_color_override("font_color", UITokens.MUTED_TEXT if is_locked else _accent)
	if desc_lbl != null:
		var d: String = str(data.get("desc", ""))
		desc_lbl.text = d
		desc_lbl.visible = not d.is_empty()
	if lock_ind != null and lock_ind.has_method("configure"):
		lock_ind.call("configure", is_locked, is_done, str(data.get("ready_label", "READY")))
	set_selected(_selected_state)


func set_selected(sel: bool) -> void:
	_selected_state = sel
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.bg_color = Color(_accent.r * 0.16, _accent.g * 0.16, _accent.b * 0.22, 0.95) if sel else Color(0.043, 0.098, 0.188, 0.92)
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.border_color = _accent if sel else Color(_accent.r, _accent.g, _accent.b, 0.42)
	add_theme_stylebox_override("panel", sb)
