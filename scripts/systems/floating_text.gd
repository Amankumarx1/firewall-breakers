class_name FloatingText
extends Label

const FLOAT_DISTANCE: float = 24.0
const DURATION: float = 0.75


func setup(p_text: String, p_pos: Vector2, p_color: Color) -> void:
	text = p_text
	global_position = p_pos
	add_theme_color_override("font_color", p_color)
	add_theme_font_size_override("font_size", 12)
	z_index = 40

	if not GameState.animations_enabled():
		var timer: SceneTreeTimer = get_tree().create_timer(0.45)
		timer.timeout.connect(_safe_queue_free)
		return

	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "global_position:y", p_pos.y - FLOAT_DISTANCE, DURATION).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 0.0, DURATION).set_delay(0.2)
	tw.chain().tween_callback(queue_free)


func _safe_queue_free() -> void:
	if is_instance_valid(self) and not is_queued_for_deletion():
		queue_free()
