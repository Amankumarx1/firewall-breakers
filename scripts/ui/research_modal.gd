class_name ResearchModal
extends Control

@onready var rp_label: Label = $Center/Panel/VBox/Header/RpLabel
@onready var cat_vbox: VBoxContainer = $Center/Panel/VBox/Scroll/CatVBox
@onready var close_btn: Button = $Center/Panel/VBox/CloseBtn


func _ready() -> void:
	close_btn.pressed.connect(on_cancel_pressed)
	ProgressManager.profile_updated.connect(_refresh)
	_refresh()
	close_btn.grab_focus()


func _exit_tree() -> void:
	if ProgressManager.profile_updated.is_connected(_refresh):
		ProgressManager.profile_updated.disconnect(_refresh)


func _refresh() -> void:
	rp_label.text = "AVAILABLE: %d RP  (%d / %d UNLOCKED)" % [
		ProgressManager.research_points,
		ProgressManager.unlocked_research.size(),
		ResearchCatalog.get_all_nodes().size(),
	]
	for c: Node in cat_vbox.get_children():
		c.queue_free()

	for cat_name: String in ResearchCatalog.get_categories():
		var sec_lbl: Label = Label.new()
		sec_lbl.text = cat_name.to_upper()
		sec_lbl.add_theme_font_size_override("font_size", 11)
		sec_lbl.add_theme_color_override("font_color", UITokens.NEON_CYAN)
		cat_vbox.add_child(sec_lbl)

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		cat_vbox.add_child(row)

		for nd: Dictionary in ResearchCatalog.get_all_nodes():
			if str(nd["category"]) != cat_name:
				continue
			var nid: String = str(nd["id"])
			var unlocked: bool = ResearchCatalog.has_research(nid)
			var chk: Dictionary = ResearchCatalog.can_unlock(nid)
			var panel: PanelContainer = PanelContainer.new()
			panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var st: StyleBoxFlat = StyleBoxFlat.new()
			st.bg_color = Color(0.06, 0.14, 0.25, 0.95)
			st.set_border_width_all(1)
			st.border_color = UITokens.SUCCESS_GREEN if unlocked else (UITokens.NEON_CYAN if bool(chk.get("ok", false)) else Color(0.24, 0.34, 0.48, 0.7))
			st.set_content_margin_all(8)
			panel.add_theme_stylebox_override("panel", st)
			row.add_child(panel)

			var box: VBoxContainer = VBoxContainer.new()
			box.add_theme_constant_override("separation", 4)
			panel.add_child(box)

			var t_lbl: Label = Label.new()
			t_lbl.text = "%s (%d RP)" % [str(nd["title"]), int(nd["cost_rp"])]
			t_lbl.add_theme_font_size_override("font_size", 11)
			t_lbl.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN if unlocked else UITokens.REWARD_GOLD)
			box.add_child(t_lbl)

			var d_lbl: Label = Label.new()
			d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d_lbl.text = str(nd["desc"])
			d_lbl.add_theme_font_size_override("font_size", 10)
			d_lbl.add_theme_color_override("font_color", Color(0.88, 0.94, 1.0, 1.0))
			box.add_child(d_lbl)

			var btn: Button = Button.new()
			btn.custom_minimum_size = Vector2(0, 28)
			btn.add_theme_font_size_override("font_size", 10)
			if unlocked:
				btn.text = "RESEARCHED"
				btn.disabled = true
			elif bool(chk.get("ok", false)):
				btn.text = "UNLOCK (%d RP)" % int(nd["cost_rp"])
				btn.theme_type_variation = &"PrimaryButton"
				btn.pressed.connect(func() -> void:
					AudioManager.play_sfx("upgrade")
					ProgressManager.unlock_research_node(nid, int(nd["cost_rp"]), str(nd["title"]))
				)
			else:
				btn.text = str(chk.get("reason", "LOCKED"))
				btn.disabled = true
			box.add_child(btn)


func on_cancel_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	UIManager.pop_modal()
