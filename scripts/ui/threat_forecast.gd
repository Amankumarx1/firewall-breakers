class_name ThreatForecastScreen
extends Control

@onready var wave_label: Label = $Center/Panel/VBox/WaveLabel
@onready var debrief_label: Label = $Center/Panel/VBox/DebriefLabel
@onready var gateways_box: VBoxContainer = $Center/Panel/VBox/GatewaysBox
@onready var threats_row: HBoxContainer = $Center/Panel/VBox/ThreatsRow
@onready var specialist_label: Label = $Center/Panel/VBox/SpecialistLabel
@onready var threat_level_label: Label = $Center/Panel/VBox/ThreatLevelLabel
@onready var prep_label: Label = $Center/Panel/VBox/PrepLabel
@onready var prep_bar: ProgressBar = $Center/Panel/VBox/PrepBar
@onready var start_btn: Button = $Center/Panel/VBox/Buttons/StartBtn
@onready var prep_btn: Button = $Center/Panel/VBox/Buttons/PrepBtn
@onready var codex_btn: Button = $Center/Panel/VBox/Buttons/CodexBtn

var _prep_time: float = 10.0
var _forecast_data: Dictionary = {}
var _closed_by_user: bool = false
var _learn_box: PanelContainer = null
var _learn_hdr: Label = null
var _learn_txt: Label = null


func setup(data: Dictionary) -> void:
	_forecast_data = data
	_populate()


func _ready() -> void:
	var pnl: PanelContainer = get_node_or_null("Center/Panel") as PanelContainer
	if pnl != null:
		pnl.add_theme_stylebox_override("panel", UITokens.make_panel_box(UITokens.BLUE_SURFACE, UITokens.BLUE_PRIMARY, 2, 6, 14.0, 12.0))
	UITokens.apply_blue_button(start_btn, true)
	UITokens.apply_blue_button(prep_btn, false)
	UITokens.apply_blue_button(codex_btn, false)
	var title_lbl: Label = get_node_or_null("Center/Panel/VBox/Title") as Label
	if title_lbl != null:
		title_lbl.add_theme_color_override("font_color", UITokens.BLUE_LIGHT)
	_ensure_learning_box()
	start_btn.pressed.connect(_on_start_wave)
	prep_btn.pressed.connect(on_cancel_pressed)
	codex_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		UIManager.push_modal("res://scenes/ui/screens/codex_screen.tscn")
	)
	_populate()
	start_btn.grab_focus()


func _populate() -> void:
	if _forecast_data.is_empty() or wave_label == null:
		return
	var w_num: int = int(_forecast_data.get("wave_number", 1))
	wave_label.text = "WAVE %02d" % w_num
	if debrief_label != null:
		debrief_label.visible = not GameState.last_wave_debrief.is_empty() and w_num > 1
		debrief_label.text = "DEBRIEF: %s" % GameState.last_wave_debrief

	for c: Node in gateways_box.get_children():
		c.queue_free()
	var route_meta: Dictionary = {
		"north": {"name": "North — Email Gateway", "col": UITokens.THREAT_RED},
		"east": {"name": "East — Public Web Gateway", "col": UITokens.NEON_PURPLE},
		"south": {"name": "South — Remote Access VPN", "col": UITokens.BRIGHT_TEAL},
		"west": {"name": "West — Third-Party API Gateway", "col": UITokens.WARNING_ORANGE},
	}
	for r: Variant in _forecast_data.get("routes", ["north"]):
		var rid: String = str(r)
		var meta: Dictionary = route_meta.get(rid, {"name": rid.capitalize(), "col": UITokens.NEON_CYAN})
		var lbl: Label = Label.new()
		lbl.text = "• %s" % str(meta["name"])
		lbl.add_theme_color_override("font_color", meta["col"] as Color)
		lbl.add_theme_font_size_override("font_size", 12)
		gateways_box.add_child(lbl)

	for c: Node in threats_row.get_children():
		c.queue_free()
	var intel_lv: int = int(_forecast_data.get("intel_level", 0))
	var counts: Dictionary = _forecast_data.get("enemy_counts", {})
	var needs_specialist: bool = false
	for eid: Variant in _forecast_data.get("enemy_ids", []):
		var eid_s: String = str(eid)
		if eid_s in ["zero_day", "worm"]:
			needs_specialist = true
		var ed: EnemyData = GameState.get_enemy_data(eid_s)
		if ed == null:
			continue
		var chip: HBoxContainer = HBoxContainer.new()
		chip.add_theme_constant_override("separation", 4)
		var ico: TextureRect = TextureRect.new()
		ico.custom_minimum_size = Vector2(22, 22)
		ico.texture = ed.icon_texture
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		chip.add_child(ico)
		var elbl: Label = Label.new()
		var qty: int = int(counts.get(eid_s, 0))
		if intel_lv >= 2 and qty > 0:
			elbl.text = "%s ×%d" % [ed.display_name, qty]
		elif qty > 0:
			var band: String = "Heavy" if qty >= 15 else ("Group" if qty >= 6 else "Small")
			elbl.text = "%s (%s)" % [ed.display_name, band]
		else:
			elbl.text = ed.display_name
		elbl.add_theme_font_size_override("font_size", 11)
		chip.add_child(elbl)
		threats_row.add_child(chip)

	var tl: String = str(_forecast_data.get("threat_level", "LOW"))
	var tip_str: String = str(_forecast_data.get("strategy_tip", ""))
	var next_r_cnt: int = int(_forecast_data.get("next_wave_routes_count", 0))
	var intel_note: String = "[IDS/IPS Lv%d INTEL ACTIVE]" % intel_lv if intel_lv >= 2 else "Route Intel: Basic (Upgrade IDS/IPS Lv2+ for exact packet counts)"
	if intel_lv >= 3 and next_r_cnt > 0:
		intel_note += " | EARLY WARNING W%02d: %d active gateway(s) incoming!" % [w_num + 1, next_r_cnt]
	if specialist_label != null:
		if needs_specialist:
			specialist_label.visible = true
			specialist_label.text = "TIP: Press ALL (B) in the dock to deploy Patch Server or Antivirus! %s (%s)" % [tip_str, intel_note]
		elif not tip_str.is_empty():
			specialist_label.visible = true
			specialist_label.text = "STRATEGY: %s\n%s" % [tip_str, intel_note]
		else:
			specialist_label.visible = false
	threat_level_label.text = "THREAT LEVEL: %s" % tl
	var tcol: Color = UITokens.SUCCESS_GREEN
	if tl == "CRITICAL":
		tcol = UITokens.THREAT_RED
	elif tl == "HIGH":
		tcol = UITokens.WARNING_ORANGE
	elif tl == "MODERATE":
		tcol = UITokens.BLUE_LIGHT
	threat_level_label.add_theme_color_override("font_color", tcol)
	_refresh_forecast_learning()


func _ensure_learning_box() -> void:
	if _learn_box != null:
		return
	var vb: VBoxContainer = get_node_or_null("Center/Panel/VBox") as VBoxContainer
	if vb == null:
		return
	_learn_box = PanelContainer.new()
	_learn_box.add_theme_stylebox_override("panel", UITokens.make_panel_box(UITokens.BLUE_ELEVATED, UITokens.BLUE_BORDER, 1, 4, 8.0, 6.0))
	var lv: VBoxContainer = VBoxContainer.new()
	lv.add_theme_constant_override("separation", 3)
	_learn_box.add_child(lv)
	_learn_hdr = Label.new()
	_learn_hdr.add_theme_color_override("font_color", UITokens.BLUE_LIGHT)
	_learn_hdr.add_theme_font_size_override("font_size", 11)
	lv.add_child(_learn_hdr)
	_learn_txt = Label.new()
	_learn_txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_learn_txt.add_theme_color_override("font_color", UITokens.BLUE_TEXT)
	_learn_txt.add_theme_font_size_override("font_size", 10)
	lv.add_child(_learn_txt)
	var idx: int = threat_level_label.get_index() if threat_level_label != null else vb.get_child_count()
	vb.add_child(_learn_box)
	vb.move_child(_learn_box, idx)


func _refresh_forecast_learning() -> void:
	_ensure_learning_box()
	if _learn_box == null:
		return
	var glm: Node = get_node_or_null("/root/GameplayLearningManager")
	if glm == null:
		_learn_box.visible = false
		return
	var b: Dictionary = glm.call("build_forecast_learning_brief", _forecast_data) as Dictionary
	_learn_box.visible = not b.is_empty()
	if not b.is_empty():
		_learn_hdr.text = "WHAT YOU WILL LEARN · %s" % str(b.get("topic", "Wave Strategy")).to_upper()
		_learn_txt.text = "%s\nOPTIONS: %s\nREAL WORLD: %s" % [
			str(b.get("what_you_learn", "")),
			str(b.get("options_guide", "")),
			str(b.get("real_world", "")),
		]


func _process(delta: float) -> void:
	if _closed_by_user:
		return
	# Pause countdown if user opened Codex on top of Forecast
	if UIManager.top_modal() != self:
		return
	_prep_time = maxf(0.0, _prep_time - delta)
	if prep_label != null:
		prep_label.text = "PREPARATION TIME: %d SECONDS" % int(ceil(_prep_time))
	if prep_bar != null:
		prep_bar.value = _prep_time * 10.0
	if _prep_time <= 0.0:
		_on_start_wave()


func _on_start_wave() -> void:
	if _closed_by_user:
		return
	_closed_by_user = true
	AudioManager.play_sfx("ui_click")
	UIManager.pop_modal()
	Events.request_start_wave.emit()


func on_cancel_pressed() -> void:
	if _closed_by_user:
		return
	_closed_by_user = true
	AudioManager.play_sfx("ui_click")
	UIManager.pop_modal()
