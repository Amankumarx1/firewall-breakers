extends Node

const FADE_DURATION: float = 0.15

var _modal_layer: CanvasLayer
var _modal_stack: Array[Control] = []
var _focus_restore_stack: Array[Control] = []
var _was_paused_before_stack: bool = false
var _is_modal_pause_active: bool = false
var _portrait_layer: CanvasLayer
var _portrait_overlay: Control
var _paused_by_portrait: bool = false
var _transition_layer: CanvasLayer
var _transition_rect: ColorRect
var _is_transitioning: bool = false
var _scene_history: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_modal_layer = CanvasLayer.new()
	_modal_layer.layer = 50
	_modal_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_modal_layer)
	_build_transition_layer()
	_build_portrait_guard()
	get_viewport().size_changed.connect(_check_orientation)
	call_deferred("_check_orientation")
	var rmgr: Node = get_node_or_null("/root/ResponsiveManager")
	if rmgr != null and rmgr.has_signal("layout_changed"):
		rmgr.connect("layout_changed", _on_responsive_layout_changed)


func _build_transition_layer() -> void:
	_transition_layer = CanvasLayer.new()
	_transition_layer.layer = 110
	_transition_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_transition_layer)
	_transition_rect = ColorRect.new()
	_transition_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transition_rect.color = Color(0.0196078, 0.0431373, 0.101961, 0.0)
	_transition_layer.add_child(_transition_rect)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if has_open_modals():
			var top: Control = top_modal()
			if top != null and top.has_method("on_cancel_pressed"):
				top.call("on_cancel_pressed")
			else:
				pop_modal()
			get_viewport().set_input_as_handled()
			return
		var cur: Node = get_tree().current_scene
		if cur != null:
			if cur.has_method("_on_back_pressed"):
				cur.call("_on_back_pressed")
				get_viewport().set_input_as_handled()
			elif cur.has_method("_request_exit_confirmation") and not GameState.is_web():
				cur.call("_request_exit_confirmation")
				get_viewport().set_input_as_handled()


func _build_portrait_guard() -> void:
	_portrait_layer = CanvasLayer.new()
	_portrait_layer.layer = 120
	_portrait_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_portrait_layer)

	_portrait_overlay = Control.new()
	_portrait_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_portrait_overlay.visible = false
	_portrait_layer.add_child(_portrait_overlay)

	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = UITokens.DEEP_BACKGROUND
	_portrait_overlay.add_child(bg)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_portrait_overlay.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(360, 180)
	panel.theme_type_variation = &"ElevatedPanel"
	center.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var title: Label = Label.new()
	title.text = "LANDSCAPE ONLY"
	title.theme_type_variation = &"TitleHeading"
	title.add_theme_color_override("font_color", UITokens.NEON_CYAN)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var msg: Label = Label.new()
	msg.text = "Rotate your phone, tablet, or resize window to landscape to play."
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(msg)


func _check_orientation() -> void:
	if _portrait_overlay == null:
		return
	var sz: Vector2 = get_viewport().get_visible_rect().size
	if sz.x <= 0.0 or sz.y <= 0.0:
		return
	var is_portrait: bool = sz.x < sz.y
	if is_portrait and not _portrait_overlay.visible:
		_portrait_overlay.visible = true
		if not get_tree().paused:
			_paused_by_portrait = true
			get_tree().paused = true
	elif not is_portrait and _portrait_overlay.visible:
		_portrait_overlay.visible = false
		if _paused_by_portrait:
			_paused_by_portrait = false
			if _modal_stack.is_empty():
				get_tree().paused = false


func change_scene(scene_path: String, record_history: bool = true) -> void:
	if _is_transitioning:
		return
	var cur: Node = get_tree().current_scene
	if record_history and cur != null and not cur.scene_file_path.is_empty() and cur.scene_file_path != scene_path:
		_scene_history.append(cur.scene_file_path)
		if _scene_history.size() > 16:
			_scene_history.pop_front()
	clear_modals()
	get_tree().paused = false
	Engine.time_scale = 1.0
	if GameState.animations_enabled() and _transition_rect != null and get_tree().current_scene != null:
		_is_transitioning = true
		var tw: Tween = create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(_transition_rect, "color:a", 1.0, FADE_DURATION * 0.7)
		tw.tween_callback(func() -> void:
			get_tree().change_scene_to_file(scene_path)
		)
		tw.tween_property(_transition_rect, "color:a", 0.0, FADE_DURATION * 0.8)
		tw.tween_callback(func() -> void:
			_is_transitioning = false
		)
	else:
		get_tree().change_scene_to_file(scene_path)


func go_back(fallback_scene: String = "res://scenes/ui/screens/main_menu.tscn") -> void:
	var target: String = fallback_scene
	if not _scene_history.is_empty():
		target = _scene_history.pop_back()
	change_scene(target, false)


func push_modal(scene_path: String, data: Dictionary = {}) -> Control:
	if not ResourceLoader.exists(scene_path):
		push_warning("Modal scene not found: %s" % scene_path)
		return null
	var packed: PackedScene = load(scene_path) as PackedScene
	if packed == null:
		return null

	if _modal_stack.is_empty() and not _is_modal_pause_active:
		_was_paused_before_stack = get_tree().paused
		_is_modal_pause_active = true
	if _modal_stack.is_empty():
		get_tree().paused = true

	var prev_focus: Control = get_viewport().gui_get_focus_owner()
	_focus_restore_stack.append(prev_focus)

	var modal: Control = packed.instantiate() as Control
	modal.process_mode = Node.PROCESS_MODE_ALWAYS
	_modal_layer.add_child(modal)
	_modal_stack.append(modal)
	_fit_modal_to_safe_viewport(modal)

	if modal.has_method("setup") and not data.is_empty():
		modal.call("setup", data)

	if GameState.animations_enabled():
		modal.modulate.a = 0.0
		var tw: Tween = create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(modal, "modulate:a", 1.0, FADE_DURATION)

	return modal


func pop_modal() -> void:
	if _modal_stack.is_empty():
		return
	var top: Control = _modal_stack.pop_back()
	var restore: Control = _focus_restore_stack.pop_back() if not _focus_restore_stack.is_empty() else null
	if _modal_stack.is_empty():
		get_tree().paused = _was_paused_before_stack
		_is_modal_pause_active = false
	if is_instance_valid(top):
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if GameState.animations_enabled() and is_instance_valid(top):
		var top_wr: WeakRef = weakref(top)
		var res_wr: WeakRef = weakref(restore)
		var tw: Tween = create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(top, "modulate:a", 0.0, FADE_DURATION)
		tw.finished.connect(func() -> void:
			var top_obj: Object = top_wr.get_ref()
			if top_obj != null and is_instance_valid(top_obj):
				(top_obj as Node).queue_free()
			_after_modal_popped(res_wr.get_ref() as Control)
		)
	else:
		if is_instance_valid(top):
			top.queue_free()
		_after_modal_popped(restore)


func _after_modal_popped(restore: Control) -> void:
	if _modal_stack.is_empty():
		get_tree().paused = _was_paused_before_stack
		_is_modal_pause_active = false
	if is_instance_valid(restore) and restore.is_visible_in_tree():
		restore.grab_focus()


func clear_modals() -> void:
	for m: Control in _modal_stack:
		if is_instance_valid(m):
			m.queue_free()
	_modal_stack.clear()
	_focus_restore_stack.clear()
	_is_modal_pause_active = false
	get_tree().paused = false


func has_open_modals() -> bool:
	return not _modal_stack.is_empty()


func _on_responsive_layout_changed(_profile: int, _metrics: Dictionary) -> void:
	for m: Control in _modal_stack:
		if is_instance_valid(m):
			_fit_modal_to_safe_viewport(m)


func _fit_modal_to_safe_viewport(modal: Control) -> void:
	var rmgr: Node = get_node_or_null("/root/ResponsiveManager")
	if rmgr == null or modal == null:
		return
	var lsz: Vector2 = rmgr.get("logical_size") as Vector2
	var safe: Dictionary = rmgr.get("safe_margins") as Dictionary
	var max_w: float = maxf(320.0, lsz.x - float(safe.get("left", 0)) - float(safe.get("right", 0)) - 28.0)
	var max_h: float = maxf(240.0, lsz.y - float(safe.get("top", 0)) - float(safe.get("bottom", 0)) - 28.0)
	var pnl: Control = modal.get_node_or_null("Center/Panel") as Control
	if pnl == null:
		pnl = modal.get_node_or_null("Center/ModalPanel") as Control
	if pnl == null:
		pnl = modal.get_node_or_null("Center/PausePanel") as Control
	if pnl != null:
		pnl.custom_minimum_size.x = minf(pnl.custom_minimum_size.x, max_w)
		pnl.custom_minimum_size.y = minf(pnl.custom_minimum_size.y, max_h)


func top_modal() -> Control:
	if _modal_stack.is_empty():
		return null
	return _modal_stack.back()
