class_name RouteManager
extends Node2D

const TILE_SIZE: int = 16

const NETWORK_SEGMENTS: Array[Dictionary] = [
	{"id": "public", "name": "PUBLIC NET", "rect": Rect2(16, 16, 176, 432), "color": Color(1.0, 0.26, 0.43, 0.22)},
	{"id": "employee", "name": "EMPLOYEE NET", "rect": Rect2(196, 260, 224, 188), "color": Color(1.0, 0.62, 0.26, 0.20)},
	{"id": "app", "name": "APP NET", "rect": Rect2(196, 16, 264, 240), "color": Color(0.71, 0.42, 1.0, 0.20)},
	{"id": "database", "name": "DATABASE NET", "rect": Rect2(464, 16, 240, 240), "color": Color(0.0, 0.85, 1.0, 0.20)},
	{"id": "backup", "name": "BACKUP NET", "rect": Rect2(708, 16, 236, 432), "color": Color(0.29, 0.87, 0.50, 0.20)},
]

class RouteInfo:
	var id: String = ""
	var gateway_name: String = ""
	var short_label: String = ""
	var color: Color = Color.WHITE
	var path_2d: Path2D = null
	var waypoints: PackedVector2Array = PackedVector2Array()
	var spawn_gate_pos: Vector2 = Vector2.ZERO
	var badge_offset: Vector2 = Vector2.ZERO
	var baked_points: PackedVector2Array = PackedVector2Array()
	var baked_length: float = 0.0
	var ip_addr: String = ""
	var services: String = ""
	var risk_level: String = "LOW"
	var is_active: bool = false
	var is_isolated: bool = false
	var isolated_timer: float = 0.0
	var active_enemy_count: int = 0

var _routes: Dictionary = {} # route_id -> RouteInfo
var _route_order: Array[String] = ["north", "east", "south", "west"]
var _active_segments: Array[Dictionary] = []
var _selected_route_id: String = ""
var _arrow_phase: float = 0.0
var _draw_accum: float = 0.0
var _badge_nodes: Dictionary = {}


func _ready() -> void:
	add_to_group("route_manager_group")


func setup_four_routes(parent_map: Node2D, route_defs: Array[Dictionary], segments: Array[Dictionary] = []) -> Dictionary:
	# Clear old paths/badges if re-initializing
	for child: Node in get_children():
		child.queue_free()
	_routes.clear()
	_badge_nodes.clear()
	_selected_route_id = ""
	_active_segments = segments.duplicate(true) if not segments.is_empty() else NETWORK_SEGMENTS.duplicate(true)

	var all_path_cells: Dictionary = {} # Vector2i -> int (tile_id 8..11)
	var spawn_gate_cells: Dictionary = {} # Vector2i -> int

	for idx: int in range(route_defs.size()):
		var def: Dictionary = route_defs[idx]
		var rid: String = str(def["id"])
		var info: RouteInfo = RouteInfo.new()
		info.id = rid
		info.gateway_name = str(def["gateway_name"])
		info.short_label = str(def["short_label"])
		info.color = def["color"] as Color
		info.ip_addr = str(def.get("ip_addr", "10.0.%d.1" % (idx + 1)))
		info.services = str(def.get("services", "TCP/UDP Gateway"))
		info.risk_level = str(def.get("risk_level", "MODERATE"))
		info.waypoints = def["waypoints"] as PackedVector2Array
		info.badge_offset = def.get("badge_offset", Vector2.ZERO) as Vector2

		var p2d: Path2D = Path2D.new()
		p2d.name = "RoutePath_%s" % rid
		parent_map.add_child(p2d)
		var curve: Curve2D = Curve2D.new()

		for k: int in range(info.waypoints.size()):
			var wp := Vector2i(int(info.waypoints[k].x), int(info.waypoints[k].y))
			var px_pt := Vector2(wp.x * TILE_SIZE + TILE_SIZE * 0.5, wp.y * TILE_SIZE + TILE_SIZE * 0.5)
			curve.add_point(px_pt)
			if k == 0:
				info.spawn_gate_pos = px_pt
				for dx: int in range(-1, 2):
					for dy: int in range(-1, 2):
						spawn_gate_cells[wp + Vector2i(dx, dy)] = 8 + idx

			if k < info.waypoints.size() - 1:
				var nb := Vector2i(int(info.waypoints[k + 1].x), int(info.waypoints[k + 1].y))
				var sx: int = signi(nb.x - wp.x)
				var sy: int = signi(nb.y - wp.y)
				var cur: Vector2i = wp
				for _step: int in range(256):
					# Carve 2-tile-wide conduit (cur and +1 perpendicular/diagonal)
					for ox: int in range(0, 2):
						for oy: int in range(0, 2):
							var cell: Vector2i = cur + Vector2i(ox, oy)
							if cell.x >= 0 and cell.x < 60 and cell.y >= 0 and cell.y < 29:
								all_path_cells[cell] = 8 + idx
					if cur == nb:
						break
					cur += Vector2i(sx, sy)

		p2d.curve = curve
		info.path_2d = p2d
		info.baked_points = curve.get_baked_points()
		info.baked_length = curve.get_baked_length()
		_routes[rid] = info
		_create_gate_landmark(info, def.get("gate_icon", "") as String)
		_create_gate_badge(info)

	_create_segment_labels()
	_create_static_grid_layer()
	queue_redraw()
	return {"path_cells": all_path_cells, "gate_cells": spawn_gate_cells}


func _create_static_grid_layer() -> void:
	var grid_node: Node2D = Node2D.new()
	grid_node.name = "StaticGridOverlay"
	grid_node.z_index = -1
	grid_node.draw.connect(func() -> void:
		for gx: int in range(0, 961, 16):
			var major_x: bool = (gx % 64 == 0)
			grid_node.draw_line(
				Vector2(gx, 0),
				Vector2(gx, 464),
				Color(0.08, 0.55, 0.98, 0.14 if major_x else 0.05),
				1.0
			)
		for gy: int in range(0, 465, 16):
			var major_y: bool = (gy % 64 == 0)
			grid_node.draw_line(
				Vector2(0, gy),
				Vector2(960, gy),
				Color(0.08, 0.55, 0.98, 0.14 if major_y else 0.05),
				1.0
			)
		for seg: Dictionary in _active_segments:
			var sr: Rect2 = seg["rect"] as Rect2
			var sc: Color = seg["color"] as Color
			grid_node.draw_rect(sr, Color(sc.r, sc.g, sc.b, 0.045), true)
			grid_node.draw_rect(sr, Color(sc.r, sc.g, sc.b, 0.45), false, 1.0)
	)
	add_child(grid_node)
	grid_node.queue_redraw()


func _create_segment_labels() -> void:
	for seg: Dictionary in _active_segments:
		var sr: Rect2 = seg["rect"] as Rect2
		var sc: Color = seg["color"] as Color
		var lbl: Label = Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.z_index = 2
		lbl.text = str(seg["name"])
		lbl.position = sr.position + Vector2(6, 4)
		lbl.add_theme_font_size_override("font_size", 8)
		lbl.add_theme_color_override("font_color", Color(sc.r, sc.g, sc.b, 0.72))
		add_child(lbl)


func _create_gate_landmark(info: RouteInfo, tex_path: String) -> void:
	if tex_path.is_empty() or not ResourceLoader.exists(tex_path):
		return
	var spr: Sprite2D = Sprite2D.new()
	spr.texture = load(tex_path) as Texture2D
	spr.position = info.spawn_gate_pos
	spr.z_index = 6
	add_child(spr)


func isolate_route(route_id: String, duration: float) -> void:
	if not _routes.has(route_id):
		return
	var info: RouteInfo = _routes[route_id] as RouteInfo
	info.is_isolated = true
	info.isolated_timer = maxf(info.isolated_timer, duration)
	_refresh_badge(info)
	Events.route_status_changed.emit(route_id, info.is_active, info.active_enemy_count)
	queue_redraw()


func set_selected_route(route_id: String) -> void:
	if _selected_route_id == route_id:
		return
	_selected_route_id = route_id
	for rid: String in _route_order:
		if _routes.has(rid):
			_refresh_badge(_routes[rid] as RouteInfo)
	queue_redraw()


func get_selected_route_id() -> String:
	return _selected_route_id


func get_route_at_pos(world_pos: Vector2) -> String:
	var best_rid: String = ""
	var best_d2: float = 34.0 * 34.0
	for rid: String in _route_order:
		if not _routes.has(rid):
			continue
		var info: RouteInfo = _routes[rid] as RouteInfo
		var d2: float = info.spawn_gate_pos.distance_squared_to(world_pos)
		if d2 <= best_d2:
			best_d2 = d2
			best_rid = rid
		var b: Dictionary = _badge_nodes.get(rid, {})
		if not b.is_empty():
			var pnl: PanelContainer = b["panel"] as PanelContainer
			if pnl != null and Rect2(pnl.position, pnl.size).has_point(world_pos):
				return rid
	return best_rid


func _create_gate_badge(info: RouteInfo) -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.z_index = 22
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.024, 0.058, 0.125, 0.94)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.border_color = Color(info.color.r, info.color.g, info.color.b, 0.55)
	style.content_margin_left = 7.0
	style.content_margin_right = 7.0
	style.content_margin_top = 3.0
	style.content_margin_bottom = 3.0
	panel.add_theme_stylebox_override("panel", style)

	var lbl: Label = Label.new()
	lbl.text = "%s · IDLE" % info.short_label
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", UITokens.MUTED_TEXT)
	panel.add_child(lbl)

	panel.position = info.spawn_gate_pos + info.badge_offset
	add_child(panel)
	_badge_nodes[info.id] = {"panel": panel, "label": lbl, "style": style}


func set_active_routes(active_ids: Array[String]) -> void:
	for rid: String in _route_order:
		if not _routes.has(rid):
			continue
		var info: RouteInfo = _routes[rid] as RouteInfo
		info.is_active = active_ids.has(rid)
		_refresh_badge(info)
	queue_redraw()


func update_route_enemy_count(route_id: String, delta: int) -> void:
	if not _routes.has(route_id):
		return
	var info: RouteInfo = _routes[route_id] as RouteInfo
	info.active_enemy_count = maxi(0, info.active_enemy_count + delta)
	_refresh_badge(info)
	Events.route_status_changed.emit(route_id, info.is_active, info.active_enemy_count)


func reset_route_counts() -> void:
	for rid: String in _route_order:
		if _routes.has(rid):
			var info: RouteInfo = _routes[rid] as RouteInfo
			info.active_enemy_count = 0
			_refresh_badge(info)


func _refresh_badge(info: RouteInfo) -> void:
	var b: Dictionary = _badge_nodes.get(info.id, {})
	if b.is_empty():
		return
	var lbl: Label = b["label"] as Label
	var style: StyleBoxFlat = b["style"] as StyleBoxFlat
	if info.is_active:
		var cnt_txt: String = " (%d)" % info.active_enemy_count if info.active_enemy_count > 0 else ""
		var iso_txt: String = " [ISO]" if info.is_isolated else ""
		lbl.text = "%s%s%s" % [info.short_label, cnt_txt, iso_txt]
		lbl.add_theme_color_override("font_color", info.color.lerp(Color.WHITE, 0.45))
		style.border_color = UITokens.NEON_CYAN if _selected_route_id == info.id else info.color
		style.bg_color = Color(0.05, 0.12, 0.24, 0.96) if _selected_route_id == info.id else Color(0.03, 0.07, 0.15, 0.96)
	else:
		lbl.text = "%s · STANDBY" % info.short_label
		lbl.add_theme_color_override("font_color", UITokens.BLUE_LIGHT if _selected_route_id == info.id else UITokens.MUTED_TEXT)
		style.border_color = UITokens.NEON_CYAN if _selected_route_id == info.id else Color(info.color.r, info.color.g, info.color.b, 0.40)
		style.bg_color = Color(0.05, 0.11, 0.22, 0.94) if _selected_route_id == info.id else Color(0.024, 0.058, 0.125, 0.94)


func get_route(route_id: String) -> RouteInfo:
	return _routes.get(route_id, null) as RouteInfo


func get_all_route_ids() -> Array[String]:
	return _route_order.duplicate()


func get_active_route_ids() -> Array[String]:
	var out: Array[String] = []
	for rid: String in _route_order:
		if _routes.has(rid) and (_routes[rid] as RouteInfo).is_active:
			out.append(rid)
	return out


func _process(delta: float) -> void:
	for rid: String in _route_order:
		if _routes.has(rid):
			var info: RouteInfo = _routes[rid] as RouteInfo
			if info.is_isolated:
				info.isolated_timer -= delta
				if info.isolated_timer <= 0.0:
					info.is_isolated = false
					_refresh_badge(info)
	if not GameState.animations_enabled():
		return
	_arrow_phase = fmod(_arrow_phase + delta * 0.22, 1.0)
	_draw_accum += delta
	if _draw_accum >= 0.04:
		_draw_accum = 0.0
		queue_redraw()


func get_segment_at_pos(world_pos: Vector2) -> Dictionary:
	for seg: Dictionary in _active_segments:
		if (seg["rect"] as Rect2).has_point(world_pos):
			return seg
	return _active_segments[0] if not _active_segments.is_empty() else NETWORK_SEGMENTS[0]


func get_next_zone_progress(route_id: String, current_progress: float) -> Dictionary:
	var info: RouteInfo = get_route(route_id)
	if info == null or info.path_2d == null or info.path_2d.curve == null:
		return {"found": false}
	var curve: Curve2D = info.path_2d.curve
	var total_len: float = info.baked_length
	if total_len <= 1.0:
		return {"found": false}
	var start_pos: Vector2 = curve.sample_baked(clampf(current_progress, 0.0, total_len))
	var cur_seg_id: String = str(get_segment_at_pos(start_pos).get("id", ""))
	var step: float = 16.0
	var d: float = clampf(current_progress + step, 0.0, total_len)
	while d <= total_len:
		var p: Vector2 = curve.sample_baked(d)
		var seg: Dictionary = get_segment_at_pos(p)
		var sid: String = str(seg.get("id", ""))
		if sid != cur_seg_id:
			return {
				"found": true,
				"progress": d,
				"zone_id": sid,
				"zone_name": str(seg.get("name", sid.to_upper())),
				"pos": p,
			}
		d += step
	return {"found": false}


func _draw() -> void:
	for rid: String in _route_order:
		if not _routes.has(rid):
			continue
		var info: RouteInfo = _routes[rid] as RouteInfo
		if info.path_2d == null or info.path_2d.curve == null:
			continue
		var curve: Curve2D = info.path_2d.curve
		var total_len: float = info.baked_length
		if total_len <= 1.0:
			continue

		var line_col: Color = info.color if info.is_active else Color(info.color.r, info.color.g, info.color.b, 0.32)
		var pts: PackedVector2Array = info.baked_points
		if pts.size() >= 2:
			if info.is_active:
				# Multi-pass neon conduit bloom (outer halo -> mid glow -> white-hot plasma core)
				draw_polyline(pts, Color(line_col.r, line_col.g, line_col.b, 0.12), 18.0)
				draw_polyline(pts, Color(line_col.r, line_col.g, line_col.b, 0.32), 9.0)
				draw_polyline(pts, line_col.lerp(Color.WHITE, 0.42), 3.5)
			else:
				draw_polyline(pts, Color(line_col.r, line_col.g, line_col.b, 0.08), 10.0)
				draw_polyline(pts, Color(line_col.r, line_col.g, line_col.b, 0.30), 2.5)

		# Spawn gate pulse ring
		var gate_r: float = 20.0
		if info.is_isolated:
			draw_circle(info.spawn_gate_pos, gate_r + 6.0, Color(UITokens.WARNING_ORANGE.r, UITokens.WARNING_ORANGE.g, UITokens.WARNING_ORANGE.b, 0.22))
			draw_arc(info.spawn_gate_pos, gate_r + 3.0, 0.0, TAU, 28, UITokens.WARNING_ORANGE, 2.5)
		elif info.is_active:
			draw_circle(info.spawn_gate_pos, gate_r + 6.0, Color(info.color.r, info.color.g, info.color.b, 0.14))
			draw_circle(info.spawn_gate_pos, gate_r, Color(info.color.r, info.color.g, info.color.b, 0.24))
			draw_arc(info.spawn_gate_pos, gate_r, 0.0, TAU, 28, info.color.lerp(Color.WHITE, 0.25), 2.5)
		else:
			draw_arc(info.spawn_gate_pos, gate_r - 2.0, 0.0, TAU, 24, Color(info.color.r, info.color.g, info.color.b, 0.35), 1.5)
		if _selected_route_id == info.id:
			draw_arc(info.spawn_gate_pos, gate_r + 8.0, 0.0, TAU, 32, UITokens.NEON_CYAN, 2.0)

		# Animated glowing directional chevrons along active routes
		if info.is_active:
			var arrow_count: int = 8
			var core_arrow_col: Color = info.color.lerp(Color.WHITE, 0.55)
			for a: int in range(arrow_count):
				var t: float = fmod(_arrow_phase + float(a) / float(arrow_count), 1.0)
				var d0: float = t * total_len
				var d1: float = minf(total_len, d0 + 8.0)
				var p0: Vector2 = curve.sample_baked(d0)
				var p1: Vector2 = curve.sample_baked(d1)
				var dir: Vector2 = (p1 - p0).normalized()
				if dir.length_squared() < 0.01:
					continue
				var perp: Vector2 = Vector2(-dir.y, dir.x)
				var tip: Vector2 = p0 + dir * 6.0
				var left: Vector2 = p0 - dir * 3.5 + perp * 4.5
				var right: Vector2 = p0 - dir * 3.5 - perp * 4.5
				var chevron := PackedVector2Array([left, tip, right])
				draw_polyline(chevron, Color(info.color.r, info.color.g, info.color.b, 0.45), 4.5)
				draw_polyline(chevron, core_arrow_col, 2.0)
