class_name TowerCard
extends PanelContainer

signal build_requested(tower_data: TowerData)

var tower_data: TowerData

@onready var sprite_rect: TextureRect = $VBox/SpriteBox/SpriteRect
@onready var name_label: Label = $VBox/NameLabel
@onready var role_label: Label = $VBox/RoleLabel
@onready var cost_label: Label = $VBox/CostLabel
@onready var desc_label: Label = $VBox/DescLabel
@onready var stat_label: Label = $VBox/StatLabel
@onready var build_btn: Button = $VBox/BuildButton


func _ready() -> void:
	add_theme_stylebox_override("panel", UITokens.make_panel_box(UITokens.BLUE_ELEVATED, UITokens.BLUE_BORDER, 2, 4, 8.0, 8.0))
	if build_btn != null:
		build_btn.pressed.connect(_on_build_pressed)
		UITokens.apply_blue_button(build_btn, true)
	Events.budget_changed.connect(_on_budget_changed)


func _exit_tree() -> void:
	if Events.budget_changed.is_connected(_on_budget_changed):
		Events.budget_changed.disconnect(_on_budget_changed)


func _on_budget_changed(_b: int, _d: int) -> void:
	refresh_affordability()


func setup(td: TowerData) -> void:
	tower_data = td
	if sprite_rect != null:
		sprite_rect.texture = td.icon_texture
	if name_label != null:
		name_label.text = td.display_name
	if role_label != null:
		role_label.text = td.real_world_idea
	if cost_label != null:
		cost_label.text = "$%d" % td.cost
	var glm: Node = get_node_or_null("/root/GameplayLearningManager")
	var tcur: Dictionary = glm.call("get_tower_curriculum", td.id) as Dictionary if glm != null else {}
	if desc_label != null:
		if not tcur.is_empty():
			desc_label.text = "%s\nCounters: %s" % [td.description, str(tcur.get("counters", ""))]
		else:
			desc_label.text = td.description
	if stat_label != null:
		stat_label.text = "DMG %.0f | RNG %.1f | %.1f/s" % [td.damage, td.range_tiles, td.fire_rate]
	refresh_affordability()


func refresh_affordability() -> void:
	if tower_data == null:
		return
	var affordable: bool = GameState.can_afford(tower_data.cost)
	if cost_label != null:
		cost_label.add_theme_color_override("font_color", UITokens.REWARD_GOLD if affordable else UITokens.THREAT_RED)
	if build_btn != null:
		build_btn.disabled = not affordable
	modulate = Color.WHITE if affordable else Color(0.75, 0.78, 0.86, 0.85)


func _on_build_pressed() -> void:
	if tower_data != null:
		AudioManager.play_sfx("ui_click")
		build_requested.emit(tower_data)
