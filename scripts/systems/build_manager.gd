class_name BuildManager
extends Node2D

const TILE_SIZE: int = 16
const MAP_COLS: int = 60
const MAP_ROWS: int = 29

@export var tower_scene: PackedScene
@export var towers_container_path: NodePath

var buildable_tiles: Dictionary = {} # Vector2i -> bool (16x16 logical cells)
var occupied_cells: Dictionary = {}  # Vector2i -> TowerBase

var _pending_tower: TowerData = null
var _selected_tower: TowerBase = null
var _selected_enemy: EnemyBase = null
var _hovered_grid: Vector2i = Vector2i(-1, -1) # top-left of 2x2 footprint
var _hovered_tower: TowerBase = null
var _towers_container: Node2D
var _phase_before_placing: GameState.Phase = GameState.Phase.PREPARATION
var _first_tower_placed: bool = false
var _guide_grid: Vector2i = Vector2i(24, 4)
var _guide_pulse: float = 0.0
var _last_touch_msec: int = 0
var _touch_dragged: bool = false


func _ready() -> void:
	add_to_group("build_manager_group")
	if not towers_container_path.is_empty():
		_towers_container = get_node_or_null(towers_container_path) as Node2D
	if _towers_container == null:
		_towers_container = get_parent() as Node2D

	Events.build_mode_entered.connect(_on_build_mode_entered)
	Events.build_mode_exited.connect(_on_build_mode_exited)


func _exit_tree() -> void:
	if Events.build_mode_entered.is_connected(_on_build_mode_entered):
		Events.build_mode_entered.disconnect(_on_build_mode_entered)
	if Events.build_mode_exited.is_connected(_on_build_mode_exited):
		Events.build_mode_exited.disconnect(_on_build_mode_exited)


func set_buildable_cells(cells: Array[Vector2i]) -> void:
	buildable_tiles.clear()
	for c: Vector2i in cells:
		buildable_tiles[c] = true
	queue_redraw()


func _can_interact_in_phase() -> bool:
	return GameState.current_phase in [
		GameState.Phase.PREPARATION,
		GameState.Phase.PLACING_TOWER,
		GameState.Phase.WAVE_RUNNING,
	]


func _on_build_mode_entered(tower_data: Resource) -> void:
	if tower_data is TowerData:
		deselect_tower()
		if GameState.current_phase != GameState.Phase.PLACING_TOWER:
			_phase_before_placing = GameState.current_phase
		GameState.set_phase(GameState.Phase.PLACING_TOWER)
		_pending_tower = tower_data as TowerData
		queue_redraw()


func _on_build_mode_exited() -> void:
	_pending_tower = null
	if GameState.current_phase == GameState.Phase.PLACING_TOWER:
		GameState.set_phase(GameState.Phase.WAVE_RUNNING if GameState.wave_active else GameState.Phase.PREPARATION)
	queue_redraw()


func start_placing(tower_data: TowerData) -> void:
	if AttackManager.is_active:
		return
	if tower_data == null or not _can_interact_in_phase():
		return
	if not GameState.can_afford(tower_data.cost):
		GameState.spend_budget(tower_data.cost)
		return
	Events.build_mode_entered.emit(tower_data)


func cancel_placing() -> void:
	if _pending_tower != null:
		Events.build_mode_exited.emit()


func is_placing() -> bool:
	return _pending_tower != null


func get_selected_tower() -> TowerBase:
	return _selected_tower


func select_tower(tower: TowerBase) -> void:
	_selected_enemy = null
	if _selected_tower != null and is_instance_valid(_selected_tower):
		_selected_tower.set_selected(false)
	_selected_tower = tower
	if _selected_tower != null:
		_selected_tower.set_selected(true)
		Events.tower_selected.emit(_selected_tower)
	else:
		Events.tower_deselected.emit()


func deselect_tower() -> void:
	if _selected_tower != null:
		if is_instance_valid(_selected_tower):
			_selected_tower.set_selected(false)
		_selected_tower = null
		Events.tower_deselected.emit()


func select_enemy(enemy: EnemyBase) -> void:
	deselect_tower()
	_selected_enemy = enemy
	if _selected_enemy != null:
		Events.enemy_selected.emit(_selected_enemy)
	else:
		Events.enemy_deselected.emit()
	queue_redraw()


func sell_tower(tower: TowerBase, from_net: bool = false) -> void:
	if tower == null or not is_instance_valid(tower):
		return
	var nm: Node = get_node_or_null("/root/NetworkManager")
	if not from_net and nm != null and bool(nm.call("is_coop")) and tower.owner_slot != int(nm.get("local_slot")):
		AudioManager.play_sfx("error")
		Events.toast_requested.emit("Owned by %s (P%d)" % [str(nm.call("get_peer_name", tower.owner_slot)), tower.owner_slot], true)
		return
	var gpos: Vector2i = tower.grid_pos
	var refund: int = tower.get_sell_refund()
	for dx: int in range(2):
		for dy: int in range(2):
			var c: Vector2i = gpos + Vector2i(dx, dy)
			if occupied_cells.get(c, null) == tower:
				occupied_cells.erase(c)
	if _selected_tower == tower:
		_selected_tower = null
		Events.tower_deselected.emit()
	if _hovered_tower == tower:
		_hovered_tower = null
	if not from_net:
		GameState.add_budget(refund, false)
		Events.floating_text_requested.emit("+$%d" % refund, tower.global_position + Vector2(0, -14), UITokens.REWARD_GOLD)
		if nm != null and bool(nm.call("is_coop")):
			nm.call("send_action", "sell_tower", {"x": gpos.x, "y": gpos.y})
	Events.tower_sold.emit(tower, 0 if from_net else refund)
	tower.queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if UIManager.has_open_modals() or GameState.level_finished or not _can_interact_in_phase():
		return

	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		var local_st: Vector2 = _screen_to_local(st.position)
		_last_touch_msec = Time.get_ticks_msec()
		if st.pressed:
			_touch_dragged = false
			_update_hover_at(local_st)
			if _pending_tower == null:
				_handle_left_click_at(local_st)
				get_viewport().set_input_as_handled()
		else:
			if _pending_tower != null and not _touch_dragged:
				_update_hover_at(local_st)
				_handle_left_click_at(local_st)
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		_last_touch_msec = Time.get_ticks_msec()
		if sd.relative.length_squared() > 16.0:
			_touch_dragged = true
		_update_hover_at(_screen_to_local(sd.position))
	elif event is InputEventMouseMotion:
		if Time.get_ticks_msec() - _last_touch_msec >= 250:
			_update_hover()
	elif event is InputEventMouseButton:
		if Time.get_ticks_msec() - _last_touch_msec < 250:
			return
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if not mb.pressed:
			return
		_update_hover()
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_handle_left_click()
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_handle_right_click()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("upgrade_tower"):
		if _selected_tower != null and is_instance_valid(_selected_tower):
			upgrade_tower_checked(_selected_tower, false)
	elif event.is_action_pressed("sell_tower"):
		if _selected_tower != null and is_instance_valid(_selected_tower):
			sell_tower(_selected_tower)


func _screen_to_local(screen_pos: Vector2) -> Vector2:
	return to_local(get_canvas_transform().affine_inverse() * screen_pos)


func _update_hover() -> void:
	_update_hover_at(get_local_mouse_position())


func _update_hover_at(local_pos: Vector2) -> void:
	if local_pos.x < 0.0 or local_pos.x >= float(MAP_COLS * TILE_SIZE) or local_pos.y < 0.0 or local_pos.y >= float(MAP_ROWS * TILE_SIZE):
		_hovered_grid = Vector2i(-1, -1)
	else:
		# Snap top-left of 2x2 (32x32) tower footprint on 16x16 grid
		var gx: int = clampi(int(round(local_pos.x / float(TILE_SIZE))) - 1, 0, MAP_COLS - 2)
		var gy: int = clampi(int(round(local_pos.y / float(TILE_SIZE))) - 1, 0, MAP_ROWS - 2)
		_hovered_grid = Vector2i(gx, gy)

	var raw_cell := Vector2i(
		clampi(int(floor(local_pos.x / float(TILE_SIZE))), 0, MAP_COLS - 1),
		clampi(int(floor(local_pos.y / float(TILE_SIZE))), 0, MAP_ROWS - 1)
	)
	var new_hover_tower: TowerBase = occupied_cells.get(raw_cell, null) as TowerBase
	if local_pos.x < 0.0 or local_pos.y < 0.0 or local_pos.x >= float(MAP_COLS * TILE_SIZE) or local_pos.y >= float(MAP_ROWS * TILE_SIZE):
		new_hover_tower = null

	if new_hover_tower != _hovered_tower:
		if _hovered_tower != null and is_instance_valid(_hovered_tower):
			_hovered_tower.set_hovered(false)
		_hovered_tower = new_hover_tower
		if _hovered_tower != null:
			_hovered_tower.set_hovered(true)

	queue_redraw()


func _process(delta: float) -> void:
	if not _first_tower_placed and GameState.current_wave <= 1 and not GameState.sandbox_mode:
		_guide_pulse += delta * 3.0
		queue_redraw()
	elif _selected_enemy != null:
		if not is_instance_valid(_selected_enemy) or not _selected_enemy.is_alive():
			_selected_enemy = null
			Events.enemy_deselected.emit()
		queue_redraw()


func _find_enemy_near(local_pos: Vector2) -> EnemyBase:
	var best: EnemyBase = null
	var best_d: float = 22.0 * 22.0
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyBase:
			var e: EnemyBase = node as EnemyBase
			if e.is_alive():
				var d: float = e.position.distance_squared_to(local_pos)
				if d < best_d:
					best_d = d
					best = e
	return best


func _handle_left_click() -> void:
	_handle_left_click_at(get_local_mouse_position())


func _handle_left_click_at(local_pos: Vector2) -> void:
	if AttackManager.is_active:
		return
	if _hovered_grid.x < 0:
		deselect_tower()
		_selected_enemy = null
		Events.enemy_deselected.emit()
		return

	var nm_ping: Node = get_node_or_null("/root/NetworkManager")
	if _pending_tower == null and Input.is_key_pressed(KEY_ALT) and nm_ping != null and bool(nm_ping.call("is_coop")):
		var my_slot: int = int(nm_ping.get("local_slot"))
		var my_col: Color = nm_ping.call("get_peer_color", my_slot) as Color
		Events.multiplayer_ping_requested.emit(local_pos, "P%d PING" % my_slot, my_col)
		nm_ping.call("send_action", "ping", {"x": local_pos.x, "y": local_pos.y})
		return

	if _pending_tower != null:
		if is_valid_placement(_hovered_grid):
			_place_tower_at(_hovered_grid, _pending_tower)
			if not Input.is_key_pressed(KEY_SHIFT):
				cancel_placing()
		else:
			AudioManager.play_sfx("error")
			Events.toast_requested.emit("Invalid node location — cannot block routes or core", true)
		return

	if _hovered_tower != null:
		AudioManager.play_sfx("ui_click")
		_clear_gateway_selection()
		select_tower(_hovered_tower)
	else:
		var clicked_enemy: EnemyBase = _find_enemy_near(local_pos)
		if clicked_enemy != null:
			AudioManager.play_sfx("ui_click")
			_clear_gateway_selection()
			select_enemy(clicked_enemy)
		else:
			var rm: RouteManager = get_tree().get_first_node_in_group("route_manager_group") as RouteManager
			var clicked_rid: String = rm.get_route_at_pos(local_pos) if rm != null else ""
			if not clicked_rid.is_empty():
				AudioManager.play_sfx("ui_click")
				deselect_tower()
				_selected_enemy = null
				Events.enemy_deselected.emit()
				rm.set_selected_route(clicked_rid)
				Events.gateway_selected.emit(clicked_rid)
			else:
				deselect_tower()
				_selected_enemy = null
				Events.enemy_deselected.emit()
				_clear_gateway_selection()


func _clear_gateway_selection() -> void:
	var rm: RouteManager = get_tree().get_first_node_in_group("route_manager_group") as RouteManager
	if rm != null and not rm.get_selected_route_id().is_empty():
		rm.set_selected_route("")
		Events.gateway_deselected.emit()


func _handle_right_click() -> void:
	if AttackManager.is_active:
		return
	if _pending_tower != null:
		cancel_placing()
		return
	if _hovered_tower != null:
		sell_tower(_hovered_tower)
	else:
		deselect_tower()


func is_valid_placement(top_left: Vector2i) -> bool:
	if not is_cell_free_for_ai(top_left):
		return false
	if _pending_tower != null and not GameState.can_afford(_pending_tower.cost):
		return false
	return true


func is_cell_free_for_ai(top_left: Vector2i) -> bool:
	if top_left.x < 0 or top_left.y < 0 or top_left.x > MAP_COLS - 2 or top_left.y > MAP_ROWS - 2:
		return false
	for dx: int in range(2):
		for dy: int in range(2):
			var c: Vector2i = top_left + Vector2i(dx, dy)
			if not buildable_tiles.get(c, false):
				return false
			if occupied_cells.has(c):
				return false
	return true


func place_defender_control(top_left: Vector2i, tower_id: String, target_level: int = 1, starts_hidden: bool = true) -> TowerBase:
	if not is_cell_free_for_ai(top_left):
		return null
	var td: TowerData = GameState.get_tower_data(tower_id)
	if td == null:
		return null
	var tower: TowerBase = _spawn_tower_node(top_left, td, 1, false)
	if tower == null:
		return null
	if target_level > 1:
		tower.apply_remote_level(target_level)
	tower.set_revealed_to_attacker(not starts_hidden)
	return tower


func _place_tower_at(top_left: Vector2i, td: TowerData) -> void:
	if not GameState.spend_budget(td.cost):
		return
	var nm: Node = get_node_or_null("/root/NetworkManager")
	var my_slot: int = int(nm.get("local_slot")) if (nm != null and bool(nm.call("is_multiplayer"))) else 1
	var is_mp_coop: bool = (nm != null and bool(nm.call("is_coop")))
	var tower: TowerBase = _spawn_tower_node(top_left, td, my_slot, is_mp_coop)
	if tower == null:
		return
	_first_tower_placed = true
	if not GameState.towers_deployed_names.has(td.display_name):
		GameState.towers_deployed_names.append(td.display_name)
	GameState.unlock_codex_entry(td.id, td.display_name)
	Events.tower_placed.emit(tower, td, top_left)
	if is_mp_coop:
		nm.call("send_action", "place_tower", {"x": top_left.x, "y": top_left.y, "id": td.id})


func _spawn_tower_node(top_left: Vector2i, td: TowerData, p_owner_slot: int, p_mp_owned: bool) -> TowerBase:
	var scene: PackedScene = tower_scene if tower_scene != null else load("res://scenes/towers/tower_base.tscn") as PackedScene
	var tower: TowerBase = scene.instantiate() as TowerBase
	if tower == null:
		return null
	tower.owner_slot = p_owner_slot
	tower.is_multiplayer_owned = p_mp_owned
	tower.position = Vector2((top_left.x + 1) * TILE_SIZE, (top_left.y + 1) * TILE_SIZE)
	_towers_container.add_child(tower)
	tower.setup(td, top_left)
	for dx: int in range(2):
		for dy: int in range(2):
			occupied_cells[top_left + Vector2i(dx, dy)] = tower
	return tower


func _find_tower_at_grid(top_left: Vector2i) -> TowerBase:
	var t: TowerBase = occupied_cells.get(top_left, null) as TowerBase
	if t != null and is_instance_valid(t) and t.grid_pos == top_left:
		return t
	return null


func apply_remote_place(top_left: Vector2i, tower_id: String, p_owner_slot: int) -> void:
	if occupied_cells.has(top_left):
		return
	var td: TowerData = GameState.get_tower_data(tower_id)
	if td == null:
		return
	var tower: TowerBase = _spawn_tower_node(top_left, td, p_owner_slot, true)
	if tower != null:
		Events.tower_placed.emit(tower, td, top_left)
		Events.soc_log_emitted.emit("P%d" % p_owner_slot, "Teammate deployed %s!" % td.display_name, "info")


func apply_remote_sell(top_left: Vector2i) -> void:
	var t: TowerBase = _find_tower_at_grid(top_left)
	if t != null:
		sell_tower(t, true)


func apply_remote_upgrade(top_left: Vector2i, target_level: int) -> void:
	var t: TowerBase = _find_tower_at_grid(top_left)
	if t != null:
		t.apply_remote_level(target_level)


func apply_remote_targeting(top_left: Vector2i, mode: int) -> void:
	var t: TowerBase = _find_tower_at_grid(top_left)
	if t != null:
		t.targeting_mode = posmod(mode, 4)


func upgrade_tower_checked(tower: TowerBase, use_patch: bool = false) -> bool:
	if tower == null or not is_instance_valid(tower):
		return false
	var nm: Node = get_node_or_null("/root/NetworkManager")
	if nm != null and bool(nm.call("is_coop")) and tower.owner_slot != int(nm.get("local_slot")):
		AudioManager.play_sfx("error")
		Events.toast_requested.emit("Owned by %s (P%d)" % [str(nm.call("get_peer_name", tower.owner_slot)), tower.owner_slot], true)
		return false
	var ok: bool = tower.upgrade_with_patch_points() if use_patch else tower.upgrade()
	if ok:
		if nm != null and bool(nm.call("is_coop")):
			nm.call("send_action", "upgrade_tower", {"x": tower.grid_pos.x, "y": tower.grid_pos.y, "level": tower.level})
		Events.tower_selected.emit(tower)
	return ok


func cycle_targeting_checked(tower: TowerBase) -> void:
	if tower == null or not is_instance_valid(tower):
		return
	var nm: Node = get_node_or_null("/root/NetworkManager")
	if nm != null and bool(nm.call("is_coop")) and tower.owner_slot != int(nm.get("local_slot")):
		AudioManager.play_sfx("error")
		Events.toast_requested.emit("Owned by %s (P%d)" % [str(nm.call("get_peer_name", tower.owner_slot)), tower.owner_slot], true)
		return
	tower.cycle_targeting_mode()
	if nm != null and bool(nm.call("is_coop")):
		nm.call("send_action", "target_tower", {"x": tower.grid_pos.x, "y": tower.grid_pos.y, "mode": tower.targeting_mode})


func _draw() -> void:
	# Wave 1 guided first-placement hint near North Email Gateway
	if not _first_tower_placed and GameState.current_wave <= 1 and not GameState.sandbox_mode and is_valid_placement(_guide_grid):
		var a: float = 0.45 + 0.35 * sin(_guide_pulse)
		var gr := Rect2(_guide_grid.x * TILE_SIZE, _guide_grid.y * TILE_SIZE, TILE_SIZE * 2, TILE_SIZE * 2)
		draw_rect(gr, Color(UITokens.NEON_CYAN.r, UITokens.NEON_CYAN.g, UITokens.NEON_CYAN.b, a * 0.25), true)
		draw_rect(gr, Color(UITokens.NEON_CYAN.r, UITokens.NEON_CYAN.g, UITokens.NEON_CYAN.b, a), false, 2.0)

	# Selected enemy packet-inspector reticle
	if _selected_enemy != null and is_instance_valid(_selected_enemy) and _selected_enemy.is_alive():
		draw_arc(_selected_enemy.position, 16.0, 0.0, TAU, 24, UITokens.WARNING_ORANGE, 2.0)

	if _pending_tower == null:
		return

	# Subtle grid overlay on valid buildable cells while placing (Section 8)
	for pos_key: Variant in buildable_tiles.keys():
		var cell: Vector2i = pos_key as Vector2i
		if not occupied_cells.has(cell) and cell.x % 2 == 0 and cell.y % 2 == 0:
			var r := Rect2(cell.x * TILE_SIZE + 1, cell.y * TILE_SIZE + 1, TILE_SIZE * 2 - 2, TILE_SIZE * 2 - 2)
			if is_valid_placement(cell):
				draw_rect(r, Color(UITokens.NEON_CYAN.r, UITokens.NEON_CYAN.g, UITokens.NEON_CYAN.b, 0.16), false, 1.0)

	if _hovered_grid.x < 0:
		return

	var valid: bool = is_valid_placement(_hovered_grid)
	var center := Vector2((_hovered_grid.x + 1) * TILE_SIZE, (_hovered_grid.y + 1) * TILE_SIZE)
	var foot_rect := Rect2(_hovered_grid.x * TILE_SIZE, _hovered_grid.y * TILE_SIZE, TILE_SIZE * 2, TILE_SIZE * 2)
	var tint: Color = UITokens.VALID_BUILD_TINT if valid else UITokens.INVALID_BUILD_TINT
	draw_rect(foot_rect, tint, true)
	draw_rect(foot_rect, UITokens.NEON_CYAN if valid else UITokens.THREAT_RED, false, 2.0)

	if _pending_tower.icon_texture != null:
		var tex_rect := Rect2(center - Vector2(16, 16), Vector2(32, 32))
		draw_texture_rect(_pending_tower.icon_texture, tex_rect, false, Color(1, 1, 1, 0.85) if valid else Color(1, 0.35, 0.45, 0.85))

	var range_px: float = _pending_tower.range_tiles * 32.0
	var ring_col: Color = UITokens.NEON_CYAN if valid else UITokens.THREAT_RED
	draw_circle(center, range_px, Color(ring_col.r, ring_col.g, ring_col.b, 0.10))
	draw_arc(center, range_px, 0.0, TAU, 48, Color(ring_col.r, ring_col.g, ring_col.b, 0.70), 1.5)

	if valid and get_tree() != null:
		var same_id_cnt: int = 0
		for n: Node in get_tree().get_nodes_in_group("towers"):
			if not (n is TowerBase) or not is_instance_valid(n):
				continue
			var tb: TowerBase = n as TowerBase
			if tb.data == null or tb.is_queued_for_deletion():
				continue
			if tb.data.id == _pending_tower.id:
				same_id_cnt += 1
			var tb_pos: Vector2 = to_local(tb.global_position)
			var tb_r_px: float = tb.get_effective_range_tiles() * 32.0
			var has_edr_link: bool = (_pending_tower.id == "edr_sentinel" and tb.data.id != "edr_sentinel" and center.distance_to(tb_pos) <= range_px) \
				or (tb.data.id == "edr_sentinel" and _pending_tower.id != "edr_sentinel" and center.distance_to(tb_pos) <= tb_r_px)
			var has_support_link: bool = (_pending_tower.restores_disabled and center.distance_to(tb_pos) <= range_px) \
				or (tb.data.restores_disabled and center.distance_to(tb_pos) <= tb_r_px) \
				or (_pending_tower.strips_armor and center.distance_to(tb_pos) <= range_px + tb_r_px * 0.45)
			if has_edr_link:
				draw_dashed_line(center, tb_pos, Color(0.29, 0.87, 0.50, 0.88), 2.0, 5.0)
				draw_circle(tb_pos, 5.0, Color(0.29, 0.87, 0.50, 0.45))
			elif has_support_link:
				draw_dashed_line(center, tb_pos, Color(0.39, 0.78, 1.0, 0.72), 1.5, 4.0)

		if _pending_tower.id in ["packet_filter", "email_filter"] and same_id_cnt >= 3:
			draw_rect(foot_rect.grow(2.0), UITokens.WARNING_ORANGE, false, 2.0)
			if ThemeDB.fallback_font != null:
				draw_string(ThemeDB.fallback_font, center + Vector2(-28.0, -20.0), "BLOAT RISK", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, UITokens.WARNING_ORANGE)
