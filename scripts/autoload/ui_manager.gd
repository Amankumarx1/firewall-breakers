extends Node

const FADE_DURATION: float = 0.14

var _modal_layer: CanvasLayer
var _modal_stack: Array[Control] = []
var _focus_restore_stack: Array[Control] = []
var _external_pause_count: int = 0
var _transition_layer: CanvasLayer
var _transition_rect: ColorRect
var _transition_tween: Tween = null
var _is_transitioning: bool = false
var _scene_history: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_modal_layer = CanvasLayer.new()
	_modal_layer.layer = 50
	_modal_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_modal_layer)
	_build_transition_layer()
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


func sync_pause_state() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var nm: Node = get_node_or_null("/root/NetworkManager")
	if nm != null and bool(nm.call("is_multiplayer")):
		tree.paused = false
		return
	var rmgr: Node = get_node_or_null("/root/ResponsiveManager")
	var portrait_locked: bool = bool(rmgr.get("is_portrait")) if rmgr != null else false
	tree.paused = (not _modal_stack.is_empty()) or portrait_locked or (_external_pause_count > 0)


func set_external_pause(active: bool) -> void:
	if active:
		_external_pause_count += 1
	else:
		_external_pause_count = maxi(0, _external_pause_count - 1)
	sync_pause_state()


func reset_external_pause() -> void:
	_external_pause_count = 0
	sync_pause_state()


func change_scene(scene_path: String, record_history: bool = true) -> void:
	if _is_transitioning:
		if _transition_tween != null and _transition_tween.is_valid():
			_transition_tween.kill()
		_is_transitioning = false
	var cur: Node = get_tree().current_scene
	if record_history and cur != null and not cur.scene_file_path.is_empty() and cur.scene_file_path != scene_path:
		_scene_history.append(cur.scene_file_path)
		if _scene_history.size() > 16:
			_scene_history.pop_front()
	clear_modals()
	_external_pause_count = 0
	sync_pause_state()
	Engine.time_scale = 1.0
	if GameState.animations_enabled() and _transition_rect != null and get_tree().current_scene != null:
		_is_transitioning = true
		_transition_tween = create_tween()
		_transition_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_transition_tween.tween_property(_transition_rect, "color:a", 1.0, FADE_DURATION * 0.65)
		_transition_tween.tween_callback(func() -> void:
			var tree: SceneTree = get_tree()
			if tree != null:
				tree.change_scene_to_file(scene_path)
			_is_transitioning = false
		)
		_transition_tween.tween_property(_transition_rect, "color:a", 0.0, FADE_DURATION * 0.75)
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

	var prev_focus: Control = get_viewport().gui_get_focus_owner()
	_focus_restore_stack.append(prev_focus)

	var modal: Control = packed.instantiate() as Control
	modal.process_mode = Node.PROCESS_MODE_ALWAYS
	_modal_layer.add_child(modal)
	_modal_stack.append(modal)
	_fit_modal_to_safe_viewport(modal)
	sync_pause_state()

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
		sync_pause_state()
		return
	var top: Control = _modal_stack.pop_back()
	var restore: Control = _focus_restore_stack.pop_back() if not _focus_restore_stack.is_empty() else null
	if is_instance_valid(top):
		top.visible = false
		top.process_mode = Node.PROCESS_MODE_DISABLED
		_disable_mouse_recursive(top)
		top.queue_free()
	sync_pause_state()
	if is_instance_valid(restore) and restore.is_visible_in_tree():
		restore.grab_focus()


func _disable_mouse_recursive(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch: Node in node.get_children():
		_disable_mouse_recursive(ch)


func clear_modals() -> void:
	for m: Control in _modal_stack:
		if is_instance_valid(m):
			m.visible = false
			m.process_mode = Node.PROCESS_MODE_DISABLED
			_disable_mouse_recursive(m)
			m.queue_free()
	_modal_stack.clear()
	_focus_restore_stack.clear()
	sync_pause_state()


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
