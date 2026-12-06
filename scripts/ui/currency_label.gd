class_name CurrencyLabel
extends HBoxContainer

@onready var value_label: Label = $ValueLabel


func _ready() -> void:
	Events.budget_changed.connect(_on_budget_changed)
	Events.purchase_failed.connect(_on_purchase_failed)
	set_amount(GameState.budget)


func set_amount(amount: int) -> void:
	if value_label != null:
		value_label.text = "$%d" % amount


func _on_budget_changed(new_budget: int, delta: int) -> void:
	set_amount(new_budget)
	if delta > 0:
		_flash(UITokens.SUCCESS_GREEN)


func _on_purchase_failed(_reason: String) -> void:
	_flash(UITokens.THREAT_RED)


func _flash(col: Color) -> void:
	if value_label == null:
		return
	value_label.add_theme_color_override("font_color", col)
	if not GameState.animations_enabled():
		var t: SceneTreeTimer = get_tree().create_timer(0.25)
		t.timeout.connect(_reset_flash_color)
		return
	var tw: Tween = create_tween()
	tw.tween_interval(0.18)
	tw.tween_callback(_reset_flash_color)


func _reset_flash_color() -> void:
	if is_instance_valid(value_label):
		value_label.add_theme_color_override("font_color", UITokens.REWARD_GOLD)
