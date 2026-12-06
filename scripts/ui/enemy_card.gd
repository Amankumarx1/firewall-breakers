class_name EnemyCard
extends PanelContainer

@onready var sprite_rect: TextureRect = $VBox/TopHBox/SpriteRect
@onready var name_label: Label = $VBox/TopHBox/TitleVBox/NameLabel
@onready var class_chip: Label = $VBox/TopHBox/TitleVBox/ClassChip/ChipLabel
@onready var behavior_label: Label = $VBox/BehaviorLabel
@onready var pips_container: HBoxContainer = $VBox/HpRow/Pips
@onready var counter_icon: TextureRect = $VBox/CounterRow/CounterIcon
@onready var counter_label: Label = $VBox/CounterRow/CounterLabel
@onready var bypass_label: Label = $VBox/BypassLabel


func setup(ed: EnemyData) -> void:
	if ed == null:
		return
	if sprite_rect != null:
		sprite_rect.texture = ed.icon_texture
	if name_label != null:
		name_label.text = ed.display_name
	if class_chip != null:
		class_chip.text = ed.threat_class.to_upper()
	if behavior_label != null:
		behavior_label.text = ed.behavior_line

	if pips_container != null:
		for i: int in range(pips_container.get_child_count()):
			var pip: ColorRect = pips_container.get_child(i) as ColorRect
			if pip != null:
				if i < ed.health_pips:
					pip.color = UITokens.NEON_PURPLE if ed.is_boss else UITokens.THREAT_RED
				else:
					pip.color = UITokens.DARK_SURFACE

	var counter_td: TowerData = GameState.get_tower_data(ed.recommended_counter_id)
	if counter_icon != null and counter_td != null:
		counter_icon.texture = counter_td.icon_texture
	if counter_label != null:
		var stop_txt: String = ed.stopped_by_summary if not ed.stopped_by_summary.is_empty() else (counter_td.display_name if counter_td != null else "Any")
		counter_label.text = "STOP: %s" % stop_txt
	if bypass_label != null:
		var glm: Node = get_node_or_null("/root/GameplayLearningManager")
		var ecur: Dictionary = glm.call("get_enemy_curriculum", ed.id) as Dictionary if glm != null else {}
		var rw: String = str(ecur.get("real_world", ""))
		bypass_label.visible = not ed.bypassed_summary.is_empty() or not rw.is_empty()
		if not rw.is_empty() and not ed.bypassed_summary.is_empty():
			bypass_label.text = "RISK: %s | REAL: %s" % [ed.bypassed_summary, rw]
		else:
			bypass_label.text = "RISK: %s" % ed.bypassed_summary
	add_theme_stylebox_override("panel", UITokens.make_panel_box(UITokens.BLUE_ELEVATED, UITokens.BLUE_BORDER, 2, 4, 8.0, 8.0))
