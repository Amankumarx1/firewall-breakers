extends Node

## Centralized display, aspect ratio, safe area, orientation, and profile manager.
## Uses 1920x1080 logical reference coordinates paired with canvas_items + expand.

signal layout_changed(profile: int, metrics: Dictionary)
signal orientation_changed(is_portrait: bool)

enum LayoutProfile { DESKTOP = 0, SMALL_LAPTOP = 1, TABLET = 2, MOBILE = 3 }

const REF_WIDTH: float = 1920.0
const REF_HEIGHT: float = 1080.0
const MIN_CONTENT_SCALE: float = 1.15
const MAX_CONTENT_SCALE: float = 2.05

var current_profile: int = LayoutProfile.DESKTOP
var physical_size: Vector2i = Vector2i(1920, 1080)
var logical_size: Vector2 = Vector2(1280.0, 720.0)
var aspect_ratio: float = 16.0 / 9.0
var is_portrait: bool = false
var current_content_scale: float = 1.45
var safe_margins: Dictionary = {"left": 0, "top": 0, "right": 0, "bottom": 0}
var is_touch_device: bool = false

var _simulated_size: Vector2i = Vector2i.ZERO
var _portrait_layer: CanvasLayer = null
var _portrait_overlay: Control = null
var _paused_by_portrait: bool = false
var _was_paused_before_portrait: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	is_touch_device = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	_build_portrait_overlay()
	var root_vp: Window = get_tree().root
	if root_vp != null:
		root_vp.size_changed.connect(_on_viewport_size_changed)
	call_deferred("recompute_layout")


func _exit_tree() -> void:
	var tree: SceneTree = get_tree()
	if tree != null and tree.root != null and tree.root.size_changed.is_connected(_on_viewport_size_changed):
		tree.root.size_changed.disconnect(_on_viewport_size_changed)


func _on_viewport_size_changed() -> void:
	recompute_layout()


func set_simulated_viewport(w: int, h: int) -> void:
	_simulated_size = Vector2i(maxi(1, w), maxi(1, h))
	recompute_layout()


func clear_simulated_viewport() -> void:
	_simulated_size = Vector2i.ZERO
	recompute_layout()


func recompute_layout() -> void:
	var win_sz: Vector2i = _resolve_physical_size()
	var prev_portrait: bool = is_portrait
	physical_size = win_sz
	aspect_ratio = float(win_sz.x) / float(maxi(1, win_sz.y))
	is_portrait = win_sz.y > win_sz.x

	var eff_w: int = maxi(win_sz.x, win_sz.y) if is_portrait else win_sz.x
	var eff_h: int = mini(win_sz.x, win_sz.y) if is_portrait else win_sz.y
	var new_profile: int = _classify_profile(eff_w, eff_h)

	var base_scale: float = _profile_base_scale(new_profile)
	var user_mult: float = 1.0
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null:
		user_mult = float(gs.get("ui_scale"))
	current_content_scale = clampf(base_scale * user_mult, MIN_CONTENT_SCALE, MAX_CONTENT_SCALE)

	var root_vp: Window = get_tree().root
	if root_vp != null and _simulated_size == Vector2i.ZERO:
		root_vp.content_scale_factor = current_content_scale

	# Compute resulting logical viewport coordinates cleanly
	var base_expand_scale: float = minf(float(win_sz.x) / REF_WIDTH, float(win_sz.y) / REF_HEIGHT)
	if base_expand_scale <= 0.0:
		base_expand_scale = 1.0
	var raw_logical := Vector2(float(win_sz.x) / base_expand_scale, float(win_sz.y) / base_expand_scale)
	logical_size = raw_logical / maxf(0.1, current_content_scale)

	safe_margins = _compute_safe_margins(win_sz, new_profile)
	current_profile = new_profile

	if prev_portrait != is_portrait:
		_update_portrait_overlay()
		orientation_changed.emit(is_portrait)
	elif _portrait_overlay != null:
		_portrait_overlay.visible = is_portrait

	layout_changed.emit(current_profile, get_metrics())


func _resolve_physical_size() -> Vector2i:
	if _simulated_size != Vector2i.ZERO:
		return _simulated_size
	var win_sz: Vector2i = DisplayServer.window_get_size()
	if win_sz.x > 64 and win_sz.y > 64:
		return win_sz
	var vp: Viewport = get_viewport()
	if vp != null:
		var r: Vector2 = vp.get_visible_rect().size
		if r.x > 64.0 and r.y > 64.0:
			return Vector2i(int(r.x), int(r.y))
	return Vector2i(1280, 720)


func _classify_profile(w: int, h: int) -> int:
	if w < 768 or h < 480:
		return LayoutProfile.MOBILE
	if w < 1024:
		return LayoutProfile.TABLET
	if w < 1440:
		return LayoutProfile.SMALL_LAPTOP
	return LayoutProfile.DESKTOP


func _profile_base_scale(prof: int) -> float:
	match prof:
		LayoutProfile.MOBILE:
			return 1.78
		LayoutProfile.TABLET:
			return 1.62
		LayoutProfile.SMALL_LAPTOP:
			return 1.48
		_:
			return 1.45


func _compute_safe_margins(win_sz: Vector2i, prof: int) -> Dictionary:
	var out: Dictionary = {"left": 0, "top": 0, "right": 0, "bottom": 0}
	if _simulated_size == Vector2i.ZERO:
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		if safe.size.x > 0 and safe.size.y > 0 and safe.size.x <= win_sz.x and safe.size.y <= win_sz.y:
			var px_to_log: float = logical_size.x / float(maxi(1, win_sz.x))
			out["left"] = int(ceil(float(maxi(0, safe.position.x)) * px_to_log))
			out["top"] = int(ceil(float(maxi(0, safe.position.y)) * px_to_log))
			out["right"] = int(ceil(float(maxi(0, win_sz.x - (safe.position.x + safe.size.x))) * px_to_log))
			out["bottom"] = int(ceil(float(maxi(0, win_sz.y - (safe.position.y + safe.size.y))) * px_to_log))
	if prof == LayoutProfile.MOBILE:
		out["left"] = maxi(int(out["left"]), 12)
		out["right"] = maxi(int(out["right"]), 12)
		out["top"] = maxi(int(out["top"]), 4)
		out["bottom"] = maxi(int(out["bottom"]), 4)
	return out


func get_profile_name(prof: int = -1) -> String:
	var p: int = current_profile if prof < 0 else prof
	match p:
		LayoutProfile.DESKTOP:
			return "DESKTOP"
		LayoutProfile.SMALL_LAPTOP:
			return "SMALL_LAPTOP"
		LayoutProfile.TABLET:
			return "TABLET"
		LayoutProfile.MOBILE:
			return "MOBILE"
	return "DESKTOP"


func get_metrics() -> Dictionary:
	return {
		"profile": current_profile,
		"profile_name": get_profile_name(current_profile),
		"physical_size": physical_size,
		"logical_size": logical_size,
		"aspect_ratio": aspect_ratio,
		"is_portrait": is_portrait,
		"content_scale": current_content_scale,
		"safe_margins": safe_margins.duplicate(),
	}


func get_safe_margins() -> Dictionary:
	return safe_margins


func is_compact() -> bool:
	return current_profile in [LayoutProfile.TABLET, LayoutProfile.MOBILE]


func is_mobile() -> bool:
	return current_profile == LayoutProfile.MOBILE


func _build_portrait_overlay() -> void:
	_portrait_layer = CanvasLayer.new()
	_portrait_layer.layer = 120
	_portrait_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_portrait_layer)

	var root_ctrl := Control.new()
	root_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	root_ctrl.visible = false
	_portrait_layer.add_child(root_ctrl)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.0196, 0.0431, 0.102, 0.96)
	root_ctrl.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ctrl.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(360, 180)
	panel.theme_type_variation = &"ElevatedPanel"
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	var title := Label.new()
	title.text = "ROTATE DEVICE TO LANDSCAPE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color(0.0, 0.85, 1.0, 1.0))
	title.add_theme_font_size_override("font_size", 16)
	vb.add_child(title)

	var desc := Label.new()
	desc.text = "Firewall Defenders is designed for landscape play.\nRotate your device horizontally to resume cleanly — mission progress is preserved."
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	desc.add_theme_color_override("font_color", Color(0.91, 0.95, 1.0, 1.0))
	desc.add_theme_font_size_override("font_size", 12)
	vb.add_child(desc)

	_portrait_overlay = root_ctrl


func _update_portrait_overlay() -> void:
	if _portrait_overlay == null:
		return
	_portrait_overlay.visible = is_portrait
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	if is_portrait and not _paused_by_portrait:
		_was_paused_before_portrait = tree.paused
		_paused_by_portrait = true
		tree.paused = true
	elif not is_portrait and _paused_by_portrait:
		_paused_by_portrait = false
		tree.paused = _was_paused_before_portrait
