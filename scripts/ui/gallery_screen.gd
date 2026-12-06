class_name GalleryScreen
extends Control

@onready var towers_grid: GridContainer = $Center/Panel/VBox/Scroll/GroupsVBox/TowersGrid
@onready var enemies_grid: GridContainer = $Center/Panel/VBox/Scroll/GroupsVBox/EnemiesGrid
@onready var back_btn: Button = $Center/Panel/VBox/Header/BackBtn


func _ready() -> void:
	back_btn.pressed.connect(on_cancel_pressed)
	_populate()
	back_btn.grab_focus()


func _populate() -> void:
	for c: Node in towers_grid.get_children():
		c.queue_free()
	for c: Node in enemies_grid.get_children():
		c.queue_free()

	for td: TowerData in GameState.get_tower_catalog():
		_add_cell(towers_grid, td.icon_texture, td.display_name, 1, td.id)

	for ed: EnemyData in GameState.get_main_enemies():
		_add_cell(enemies_grid, ed.icon_texture, ed.display_name, 0, ed.id)


func _add_cell(parent: GridContainer, tex: Texture2D, label_text: String, codex_tab: int, entry_id: String) -> void:
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(124, 124)
	btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		UIManager.push_modal("res://scenes/ui/screens/codex_screen.tscn", {
			"tab": codex_tab,
			"entry_id": entry_id,
		})
	)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(vbox)

	var img: TextureRect = TextureRect.new()
	img.custom_minimum_size = Vector2(72, 72)
	img.texture = tex
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(img)

	var lbl: Label = Label.new()
	lbl.text = label_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(lbl)

	parent.add_child(btn)


func on_cancel_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	UIManager.pop_modal()
