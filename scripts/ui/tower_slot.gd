class_name TowerSlot
extends Button

signal tower_slot_pressed(tower_data: TowerData)

var tower_data: TowerData
var hotkey_index: int = 1

@onready var icon_rect: TextureRect = $Margin/VBox/IconRect
@onready var name_label: Label = $Margin/VBox/NameLabel
@onready var cost_label: Label = $Margin/VBox/CostLabel
@onready var hotkey_label: Label = $HotkeyBadge/HotkeyLabel
@onready var accent_bar: ColorRect = $AccentBar
@onready var selected_outline: ReferenceRect = $SelectedOutline


func _ready() -> void:
	pressed.connect(_on_pressed)
	Events.budget_changed.connect(_on_budget_changed)
	Events.build_mode_entered.connect(_on_build_mode_entered)
	Events.build_mode_exited.connect(_on_build_mode_exited)
	Events.settings_changed.connect(_refresh_tooltip)


func _exit_tree() -> void:
	if Events.budget_changed.is_connected(_on_budget_changed):
		Events.budget_changed.disconnect(_on_budget_changed)
	if Events.build_mode_entered.is_connected(_on_build_mode_entered):
		Events.build_mode_entered.disconnect(_on_build_mode_entered)
	if Events.build_mode_exited.is_connected(_on_build_mode_exited):
		Events.build_mode_exited.disconnect(_on_build_mode_exited)
	if Events.settings_changed.is_connected(_refresh_tooltip):
		Events.settings_changed.disconnect(_refresh_tooltip)


func _on_budget_changed(_b: int, _d: int) -> void:
	refresh_affordability()


func setup(td: TowerData, index_1_based: int) -> void:
	tower_data = td
	hotkey_index = index_1_based
	if icon_rect != null:
		icon_rect.texture = td.icon_texture
	if name_label != null:
		name_label.text = td.short_name
	if cost_label != null:
		cost_label.text = "$%d" % td.cost
	if hotkey_label != null:
		hotkey_label.text = str(index_1_based)
	if accent_bar != null:
		accent_bar.color = td.accent_color
	_refresh_tooltip()
	refresh_affordability()


func _refresh_tooltip() -> void:
	if tower_data == null:
		return
	if GameState.show_tooltips:
		tooltip_text = "%s ($%d)\n%s\nDMG %.0f | RNG %.1f | SPD %.1f/s" % [
			tower_data.display_name,
			tower_data.cost,
			tower_data.description,
			tower_data.damage,
			tower_data.range_tiles,
			tower_data.fire_rate,
		]
	else:
		tooltip_text = ""


func refresh_affordability() -> void:
	if tower_data == null:
		return
	var affordable: bool = GameState.can_afford(tower_data.cost)
	disabled = not affordable
	modulate = Color.WHITE if affordable else Color(0.65, 0.70, 0.80, 0.85)
	if cost_label != null:
		cost_label.add_theme_color_override("font_color", UITokens.REWARD_GOLD if affordable else UITokens.THREAT_RED)


func _on_pressed() -> void:
	if tower_data != null:
		AudioManager.play_sfx("ui_click")
		tower_slot_pressed.emit(tower_data)


func _on_build_mode_entered(td: Resource) -> void:
	if selected_outline != null:
		selected_outline.visible = (td == tower_data)


func _on_build_mode_exited() -> void:
	if selected_outline != null:
		selected_outline.visible = false
