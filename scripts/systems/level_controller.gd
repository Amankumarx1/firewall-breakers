class_name LevelController
extends Node2D

const TILE_SIZE: int = 16
const MAP_COLS: int = 60
const MAP_ROWS: int = 29

const TILE_FLOOR: int = 0
const TILE_BUILDABLE: int = 1
const TILE_PATH: int = 2
const TILE_RACK: int = 3
const TILE_TREE: int = 4
const TILE_TERMINAL: int = 5
const TILE_POWER: int = 6
const TILE_SERVER_PAD: int = 7

@onready var map_root: Node2D = $MapRoot
@onready var tile_layer: TileMapLayer = $MapRoot/TileMapLayer
@onready var route_manager: RouteManager = $MapRoot/RouteManager
@onready var towers_container: Node2D = $MapRoot/Towers
@onready var effects_container: Node2D = $MapRoot/Effects
@onready var server_sprite: Sprite2D = $MapRoot/ServerCore
@onready var server_shield: Node2D = $MapRoot/ServerCore/ShieldVisual
@onready var server_hp_label: Label = $MapRoot/ServerCore/CoreHpLabel
@onready var build_manager: BuildManager = $MapRoot/BuildManager
@onready var wave_spawner: WaveSpawner = $WaveSpawner
@onready var camera: Camera2D = $Camera2D

var _server_anim_timer: float = 0.0
var _server_frame: int = 0
var _shield_pulse: float = 0.0
var _shield_redraw_accum: float = 0.0
var _damage_flash_timer: float = 0.0
var _shake_intensity: float = 0.0
var _shake_timer: float = 0.0
var _pending_end_state: String = ""
var _pending_end_data: Dictionary = {}
var _sparks: Array[Dictionary] = []
var _pings: Array[Dictionary] = []
var _duel_sync_accum: float = 0.0
var _spark_drawer: Node2D = null


func _ready() -> void:
	var active_ld: LevelData = null
	if not GameState.selected_level_path.is_empty() and ResourceLoader.exists(GameState.selected_level_path):
		active_ld = load(GameState.selected_level_path) as LevelData
	if active_ld == null:
		active_ld = wave_spawner.level_data

	var total_w: int = active_ld.waves.size() if active_ld != null else 10
	var start_b: int = 600
	if not GameState.active_challenge.is_empty():
		total_w = int(GameState.active_challenge.get("total_waves", total_w))
		start_b = int(GameState.active_challenge.get("starting_budget", 600))
	GameState.reset_level(total_w, start_b)

	_setup_four_route_battlefield()
	wave_spawner.initialize_campaign(route_manager, active_ld)
	_connect_signals()
	_fit_battlefield_to_viewport()
	if effects_container != null:
		_spark_drawer = Node2D.new()
		_spark_drawer.draw.connect(_on_spark_drawer_draw)
		effects_container.add_child(_spark_drawer)
	AudioManager.play_music("build_loop")
	_update_server_core_label(GameState.integrity, GameState.MAX_INTEGRITY)

	# Show Threat Forecast for Wave 1 after scene finishes entering tree
	call_deferred("_open_initial_forecast")


func _open_initial_forecast() -> void:
	if GameState.sandbox_mode:
		route_manager.set_active_routes(["north", "east", "south", "west"])
		Events.toast_requested.emit("CYBER LAB SANDBOX: Build freely & spawn threats below!", false)
		return
	if _is_mp():
		var nm: Node = get_node_or_null("/root/NetworkManager")
		var mode_str: String = "2P SOC CO-OP" if (nm != null and bool(nm.call("is_coop"))) else "1V1 BREACH DUEL"
		Events.toast_requested.emit("%s ACTIVE! Alt+Click to Ping | Real-Time Sync" % mode_str, false)
		return
	if not GameState.level_finished:
		wave_spawner.request_forecast_for_next_wave()


func _is_mp() -> bool:
	var nm: Node = get_node_or_null("/root/NetworkManager")
	return nm != null and bool(nm.call("is_multiplayer"))


func _connect_signals() -> void:
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.enemy_reached_server.connect(_on_enemy_reached_server)
	Events.integrity_changed.connect(_update_server_core_label)
	Events.floating_text_requested.connect(_spawn_floating_text)
	Events.impact_spark_requested.connect(_spawn_impact_spark)
	Events.screen_shake_requested.connect(_on_screen_shake)
	Events.threat_report_requested.connect(_on_threat_report_requested)
	Events.social_event_requested.connect(_on_social_event_requested)
	Events.threat_forecast_requested.connect(_on_threat_forecast_requested)
	Events.tower_upgraded.connect(_on_tower_upgraded)
	Events.level_won.connect(_on_level_won)
	Events.level_lost.connect(_on_level_lost)
	Events.wave_cleared.connect(_on_wave_cleared)
	Events.multiplayer_ping_requested.connect(_on_multiplayer_ping)
	var nm: Node = get_node_or_null("/root/NetworkManager")
	if nm != null:
		if not nm.is_connected("game_action_received", _on_network_action):
			nm.connect("game_action_received", _on_network_action)
		if not nm.is_connected("duel_result_received", _on_duel_result):
			nm.connect("duel_result_received", _on_duel_result)
	var rmgr: Node = get_node_or_null("/root/ResponsiveManager")
	if rmgr != null and not rmgr.is_connected("layout_changed", _on_responsive_layout_changed):
		rmgr.connect("layout_changed", _on_responsive_layout_changed)


func _on_responsive_layout_changed(_prof: int, _metrics: Dictionary) -> void:
	_fit_battlefield_to_viewport()


func _fit_battlefield_to_viewport() -> void:
	if camera == null:
		return
	var rmgr: Node = get_node_or_null("/root/ResponsiveManager")
	var vp_sz: Vector2 = get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1280.0, 720.0)
	var safe: Dictionary = {"left": 0, "top": 0, "right": 0, "bottom": 0}
	var prof: int = 0
	if rmgr != null:
		vp_sz = rmgr.get("logical_size") as Vector2
		safe = rmgr.get("safe_margins") as Dictionary
		prof = int(rmgr.get("current_profile"))
	var show_rails: bool = (prof <= 1) and vp_sz.x >= 1000.0
	var rail_left_w: float = 196.0 if show_rails else 0.0
	var rail_right_w: float = 224.0 if show_rails else 0.0
	var top_hud_h: float = 48.0 if prof == 3 else (58.0 if GameState.sandbox_mode else 88.0)
	var dock_h: float = 68.0 if prof == 3 else (96.0 if prof == 2 else 120.0)
	var avail_w: float = maxf(300.0, vp_sz.x - float(safe.get("left", 0)) - float(safe.get("right", 0)) - rail_left_w - rail_right_w - 16.0)
	var avail_h: float = maxf(200.0, vp_sz.y - top_hud_h - dock_h - float(safe.get("top", 0)) - float(safe.get("bottom", 0)) - 12.0)

	var world_w: float = float(MAP_COLS * TILE_SIZE)
	var world_h: float = float(MAP_ROWS * TILE_SIZE)
	var z: float = clampf(minf(avail_w / world_w, avail_h / world_h), 0.45, 2.0)
	camera.zoom = Vector2(z, z)
	# Frame entire 4-gateway battlefield (0..960, y=56..520) cleanly between TopHud, BottomDock, and Command Rails
	var offset_x: float = ((float(safe.get("left", 0)) + rail_left_w) - (float(safe.get("right", 0)) + rail_right_w)) * 0.5 / z
	var offset_y: float = (top_hud_h + float(safe.get("top", 0)) - dock_h - float(safe.get("bottom", 0))) * 0.5 / z
	camera.position = Vector2(world_w * 0.5 - offset_x, 56.0 + world_h * 0.5 - offset_y)


func _get_battlefield_layout(level_id: String) -> Dictionary:
	return get_battlefield_layout(level_id)


static func get_battlefield_layout(level_id: String) -> Dictionary:
	var lid: String = level_id.to_lower()
	if lid == "data_center":
		return {
			"modulate": Color(0.84, 0.94, 1.15, 1.0),
			"routes": [
				{
					"id": "north", "gateway_name": "North — Email Gateway", "short_label": "N: EMAIL GW",
					"color": UITokens.THREAT_RED, "gate_icon": "res://assets/sprites/tiles/gate_north_mail.png",
					"badge_offset": Vector2(-46, 18), "ip_addr": "192.168.10.11", "services": "SMTP · MX Relay", "risk_level": "HIGH",
					"waypoints": PackedVector2Array([
						Vector2(29, 0), Vector2(29, 2), Vector2(7, 2), Vector2(7, 9),
						Vector2(23, 9), Vector2(23, 5), Vector2(32, 5), Vector2(32, 10),
						Vector2(29, 10), Vector2(29, 13)
					]),
				},
				{
					"id": "east", "gateway_name": "East — Public Web Gateway", "short_label": "E: WEB GW",
					"color": UITokens.NEON_PURPLE, "gate_icon": "res://assets/sprites/tiles/gate_east_web.png",
					"badge_offset": Vector2(-128, -32), "ip_addr": "192.168.10.20", "services": "HTTPS · Web Cluster", "risk_level": "HIGH",
					"waypoints": PackedVector2Array([
						Vector2(58, 14), Vector2(52, 14), Vector2(52, 4), Vector2(40, 4),
						Vector2(40, 11), Vector2(46, 11), Vector2(46, 17), Vector2(35, 17),
						Vector2(35, 13), Vector2(32, 13)
					]),
				},
				{
					"id": "south", "gateway_name": "South — Remote Access VPN", "short_label": "S: VPN GW",
					"color": UITokens.BRIGHT_TEAL, "gate_icon": "res://assets/sprites/tiles/gate_south_vpn.png",
					"badge_offset": Vector2(-42, -36), "ip_addr": "10.20.4.5", "services": "IPSec · Zero-Trust", "risk_level": "MEDIUM",
					"waypoints": PackedVector2Array([
						Vector2(29, 27), Vector2(29, 25), Vector2(51, 25), Vector2(51, 21),
						Vector2(32, 21), Vector2(32, 18), Vector2(29, 18), Vector2(29, 16)
					]),
				},
				{
					"id": "west", "gateway_name": "West — Third-Party API Gateway", "short_label": "W: API GW",
					"color": UITokens.WARNING_ORANGE, "gate_icon": "res://assets/sprites/tiles/gate_west_api.png",
					"badge_offset": Vector2(18, -34), "ip_addr": "172.16.40.8", "services": "REST · Partner Webhook", "risk_level": "MEDIUM",
					"waypoints": PackedVector2Array([
						Vector2(0, 14), Vector2(5, 14), Vector2(5, 25), Vector2(23, 25),
						Vector2(23, 20), Vector2(12, 20), Vector2(12, 14), Vector2(28, 14)
					]),
				},
			],
			"segments": [
				{"id": "dmz", "name": "INGRESS DMZ", "rect": Rect2(16, 16, 172, 432), "color": Color(1.0, 0.26, 0.43, 0.22)},
				{"id": "fabric", "name": "CORE FABRIC", "rect": Rect2(192, 16, 268, 224), "color": Color(0.10, 0.72, 1.0, 0.22)},
				{"id": "identity", "name": "IDENTITY BUS", "rect": Rect2(192, 244, 240, 204), "color": Color(1.0, 0.62, 0.26, 0.20)},
				{"id": "vault", "name": "DB VAULT", "rect": Rect2(464, 16, 240, 224), "color": Color(0.71, 0.42, 1.0, 0.22)},
				{"id": "san", "name": "STORAGE SAN", "rect": Rect2(708, 16, 236, 432), "color": Color(0.29, 0.87, 0.50, 0.20)},
			],
			"decos": {
				Vector2i(1, 1): TILE_RACK, Vector2i(2, 1): TILE_POWER, Vector2i(3, 1): TILE_RACK, Vector2i(4, 1): TILE_TERMINAL,
				Vector2i(1, 2): TILE_TERMINAL, Vector2i(2, 2): TILE_RACK, Vector2i(4, 2): TILE_POWER,
				Vector2i(1, 7): TILE_POWER, Vector2i(2, 7): TILE_RACK, Vector2i(1, 10): TILE_RACK, Vector2i(2, 11): TILE_TERMINAL,
				Vector2i(55, 1): TILE_RACK, Vector2i(56, 1): TILE_POWER, Vector2i(57, 1): TILE_RACK, Vector2i(58, 1): TILE_TERMINAL,
				Vector2i(56, 2): TILE_TERMINAL, Vector2i(57, 2): TILE_RACK, Vector2i(58, 6): TILE_POWER, Vector2i(56, 8): TILE_RACK,
				Vector2i(1, 26): TILE_RACK, Vector2i(2, 26): TILE_TERMINAL, Vector2i(1, 27): TILE_POWER, Vector2i(3, 27): TILE_RACK,
				Vector2i(55, 26): TILE_POWER, Vector2i(56, 26): TILE_RACK, Vector2i(57, 26): TILE_RACK, Vector2i(58, 26): TILE_TERMINAL,
				Vector2i(15, 6): TILE_TERMINAL, Vector2i(16, 6): TILE_RACK, Vector2i(43, 7): TILE_RACK, Vector2i(43, 8): TILE_POWER,
				Vector2i(16, 17): TILE_RACK, Vector2i(17, 17): TILE_TERMINAL, Vector2i(39, 14): TILE_POWER, Vector2i(39, 15): TILE_RACK,
			},
		}
	elif lid == "cyber_city":
		return {
			"modulate": Color(0.95, 0.85, 1.15, 1.0),
			"routes": [
				{
					"id": "north", "gateway_name": "North — Email Gateway", "short_label": "N: EMAIL GW",
					"color": UITokens.THREAT_RED, "gate_icon": "res://assets/sprites/tiles/gate_north_mail.png",
					"badge_offset": Vector2(-46, 18), "ip_addr": "203.0.113.10", "services": "SMTP · Civic Mail", "risk_level": "CRITICAL",
					"waypoints": PackedVector2Array([
						Vector2(29, 0), Vector2(29, 5), Vector2(19, 5), Vector2(19, 10),
						Vector2(29, 10), Vector2(29, 13)
					]),
				},
				{
					"id": "east", "gateway_name": "East — Public Web Gateway", "short_label": "E: WEB GW",
					"color": UITokens.NEON_PURPLE, "gate_icon": "res://assets/sprites/tiles/gate_east_web.png",
					"badge_offset": Vector2(-128, -32), "ip_addr": "203.0.113.44", "services": "HTTP/3 · Transit Portal", "risk_level": "HIGH",
					"waypoints": PackedVector2Array([
						Vector2(58, 13), Vector2(45, 13), Vector2(45, 6), Vector2(35, 6),
						Vector2(35, 13), Vector2(32, 13)
					]),
				},
				{
					"id": "south", "gateway_name": "South — Remote Access VPN", "short_label": "S: VPN GW",
					"color": UITokens.BRIGHT_TEAL, "gate_icon": "res://assets/sprites/tiles/gate_south_vpn.png",
					"badge_offset": Vector2(-42, -36), "ip_addr": "198.51.100.7", "services": "WireGuard · Grid OPS", "risk_level": "HIGH",
					"waypoints": PackedVector2Array([
						Vector2(29, 27), Vector2(29, 22), Vector2(40, 22), Vector2(40, 17),
						Vector2(29, 17), Vector2(29, 16)
					]),
				},
				{
					"id": "west", "gateway_name": "West — Third-Party API Gateway", "short_label": "W: API GW",
					"color": UITokens.WARNING_ORANGE, "gate_icon": "res://assets/sprites/tiles/gate_west_api.png",
					"badge_offset": Vector2(18, -34), "ip_addr": "198.51.100.92", "services": "GraphQL · Smart Grid", "risk_level": "HIGH",
					"waypoints": PackedVector2Array([
						Vector2(0, 14), Vector2(14, 14), Vector2(14, 21), Vector2(24, 21),
						Vector2(24, 15), Vector2(28, 15)
					]),
				},
			],
			"segments": [
				{"id": "ring_w", "name": "METRO WEST", "rect": Rect2(16, 16, 196, 432), "color": Color(1.0, 0.62, 0.26, 0.22)},
				{"id": "exchange", "name": "METRO EXCHANGE", "rect": Rect2(216, 16, 260, 184), "color": Color(1.0, 0.26, 0.43, 0.22)},
				{"id": "subway", "name": "FIBER SUBWAY", "rect": Rect2(216, 204, 260, 244), "color": Color(0.0, 0.85, 1.0, 0.20)},
				{"id": "citadel", "name": "CITADEL EDGE", "rect": Rect2(480, 16, 224, 432), "color": Color(0.71, 0.42, 1.0, 0.22)},
				{"id": "cloud", "name": "BACKUP CLOUD", "rect": Rect2(708, 16, 236, 432), "color": Color(0.29, 0.87, 0.50, 0.20)},
			],
			"decos": {
				Vector2i(2, 2): TILE_TREE, Vector2i(3, 2): TILE_RACK, Vector2i(4, 2): TILE_RACK, Vector2i(5, 2): TILE_TREE,
				Vector2i(3, 3): TILE_POWER, Vector2i(4, 3): TILE_TERMINAL, Vector2i(8, 3): TILE_TREE, Vector2i(9, 3): TILE_RACK,
				Vector2i(52, 2): TILE_TREE, Vector2i(53, 2): TILE_RACK, Vector2i(54, 2): TILE_POWER, Vector2i(55, 2): TILE_TREE,
				Vector2i(53, 3): TILE_TERMINAL, Vector2i(54, 3): TILE_RACK, Vector2i(56, 6): TILE_TREE, Vector2i(51, 8): TILE_TERMINAL,
				Vector2i(2, 25): TILE_TREE, Vector2i(3, 25): TILE_POWER, Vector2i(4, 25): TILE_RACK, Vector2i(5, 25): TILE_TREE,
				Vector2i(6, 23): TILE_TERMINAL, Vector2i(9, 25): TILE_RACK, Vector2i(10, 25): TILE_TREE,
				Vector2i(53, 25): TILE_TREE, Vector2i(54, 25): TILE_RACK, Vector2i(55, 25): TILE_POWER, Vector2i(56, 25): TILE_TREE,
				Vector2i(51, 22): TILE_TERMINAL, Vector2i(49, 19): TILE_TREE, Vector2i(8, 10): TILE_TREE, Vector2i(10, 8): TILE_RACK,
			},
		}
	# Default: server_room
	return {
		"modulate": Color.WHITE,
		"routes": [
			{
				"id": "north", "gateway_name": "North — Email Gateway", "short_label": "N: EMAIL GW",
				"color": UITokens.THREAT_RED, "gate_icon": "res://assets/sprites/tiles/gate_north_mail.png",
				"badge_offset": Vector2(-46, 18), "ip_addr": "192.168.1.10", "services": "SMTP · Phish Filter", "risk_level": "MEDIUM",
				"waypoints": PackedVector2Array([
					Vector2(29, 0), Vector2(29, 3), Vector2(15, 3),
					Vector2(15, 8), Vector2(29, 8), Vector2(29, 13)
				]),
			},
			{
				"id": "east", "gateway_name": "East — Public Web Gateway", "short_label": "E: WEB GW",
				"color": UITokens.NEON_PURPLE, "gate_icon": "res://assets/sprites/tiles/gate_east_web.png",
				"badge_offset": Vector2(-128, -32), "ip_addr": "192.168.10.20", "services": "HTTP/HTTPS · Web App", "risk_level": "HIGH",
				"waypoints": PackedVector2Array([
					Vector2(58, 13), Vector2(50, 13), Vector2(50, 4),
					Vector2(38, 4), Vector2(38, 13), Vector2(32, 13)
				]),
			},
			{
				"id": "south", "gateway_name": "South — Remote Access VPN", "short_label": "S: VPN GW",
				"color": UITokens.BRIGHT_TEAL, "gate_icon": "res://assets/sprites/tiles/gate_south_vpn.png",
				"badge_offset": Vector2(-42, -36), "ip_addr": "10.0.8.4", "services": "VPN · Remote Auth", "risk_level": "MEDIUM",
				"waypoints": PackedVector2Array([
					Vector2(29, 27), Vector2(29, 24), Vector2(44, 24),
					Vector2(44, 18), Vector2(29, 18), Vector2(29, 16)
				]),
			},
			{
				"id": "west", "gateway_name": "West — Third-Party API Gateway", "short_label": "W: API GW",
				"color": UITokens.WARNING_ORANGE, "gate_icon": "res://assets/sprites/tiles/gate_west_api.png",
				"badge_offset": Vector2(18, -34), "ip_addr": "172.16.0.15", "services": "API · Partner JSON", "risk_level": "LOW",
				"waypoints": PackedVector2Array([
					Vector2(0, 14), Vector2(8, 14), Vector2(8, 22),
					Vector2(21, 22), Vector2(21, 15), Vector2(28, 15)
				]),
			},
		],
		"segments": [],
		"decos": {
			Vector2i(1, 1): TILE_TREE, Vector2i(2, 1): TILE_RACK, Vector2i(3, 1): TILE_RACK, Vector2i(4, 1): TILE_TERMINAL, Vector2i(5, 1): TILE_TREE,
			Vector2i(2, 2): TILE_POWER, Vector2i(3, 2): TILE_TERMINAL, Vector2i(4, 2): TILE_RACK,
			Vector2i(1, 4): TILE_TREE, Vector2i(2, 5): TILE_RACK, Vector2i(5, 6): TILE_TREE,
			Vector2i(53, 2): TILE_TREE, Vector2i(54, 1): TILE_TREE, Vector2i(55, 1): TILE_TERMINAL, Vector2i(56, 1): TILE_RACK, Vector2i(57, 1): TILE_RACK, Vector2i(58, 1): TILE_TREE,
			Vector2i(56, 2): TILE_POWER, Vector2i(57, 2): TILE_TERMINAL, Vector2i(55, 5): TILE_RACK, Vector2i(57, 6): TILE_TREE,
			Vector2i(1, 26): TILE_TREE, Vector2i(2, 26): TILE_POWER, Vector2i(3, 26): TILE_RACK, Vector2i(4, 26): TILE_RACK, Vector2i(5, 26): TILE_TREE,
			Vector2i(2, 27): TILE_TERMINAL, Vector2i(3, 27): TILE_TREE, Vector2i(5, 24): TILE_TREE, Vector2i(2, 24): TILE_TERMINAL,
			Vector2i(54, 26): TILE_TREE, Vector2i(55, 26): TILE_POWER, Vector2i(56, 26): TILE_RACK, Vector2i(57, 26): TILE_RACK, Vector2i(58, 26): TILE_TREE,
			Vector2i(56, 27): TILE_TERMINAL, Vector2i(57, 27): TILE_TREE, Vector2i(55, 23): TILE_RACK, Vector2i(53, 25): TILE_TREE,
			Vector2i(22, 1): TILE_TREE, Vector2i(23, 1): TILE_RACK, Vector2i(24, 1): TILE_TERMINAL,
			Vector2i(35, 1): TILE_TERMINAL, Vector2i(36, 1): TILE_POWER, Vector2i(37, 1): TILE_TREE,
			Vector2i(22, 27): TILE_TREE, Vector2i(23, 27): TILE_POWER, Vector2i(36, 27): TILE_RACK, Vector2i(37, 27): TILE_TREE,
			Vector2i(10, 12): TILE_TREE, Vector2i(48, 21): TILE_TREE, Vector2i(18, 5): TILE_TERMINAL, Vector2i(41, 9): TILE_RACK,
		},
	}


func _setup_four_route_battlefield() -> void:
	setup_battlefield_nodes(GameState.selected_level_id, map_root, tile_layer, route_manager, build_manager, server_sprite)
	if server_sprite != null and server_shield != null:
		server_shield.draw.connect(_draw_server_shield)


static func setup_battlefield_nodes(level_id: String, p_map_root: Node2D, p_tile_layer: TileMapLayer, p_route_manager: RouteManager, p_build_manager: BuildManager, p_server_sprite: Sprite2D = null) -> void:
	var ts: TileSet = TileSet.new()
	ts.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	var src: TileSetAtlasSource = TileSetAtlasSource.new()
	src.texture = load("res://assets/sprites/tiles/battlefield_tiles_16.png") as Texture2D
	src.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	for i: int in range(12):
		src.create_tile(Vector2i(i, 0))
	ts.add_source(src, 0)
	p_tile_layer.tile_set = ts

	var layout: Dictionary = get_battlefield_layout(level_id)
	p_tile_layer.modulate = layout.get("modulate", Color.WHITE) as Color
	var route_defs: Array[Dictionary] = []
	for item: Variant in (layout.get("routes", []) as Array):
		route_defs.append(item as Dictionary)
	var seg_defs: Array[Dictionary] = []
	for seg_item: Variant in (layout.get("segments", []) as Array):
		seg_defs.append(seg_item as Dictionary)

	var route_info_map: Dictionary = p_route_manager.setup_four_routes(p_map_root, route_defs, seg_defs)
	var path_cells: Dictionary = route_info_map["path_cells"] as Dictionary
	var gate_cells: Dictionary = route_info_map["gate_cells"] as Dictionary

	# Central Server Core occupies 4x4 logical cells (28..31, 13..16), plus 1-tile port ring (27..32, 12..17)
	var server_cells: Dictionary = {}
	for sx: int in range(28, 32):
		for sy: int in range(13, 17):
			server_cells[Vector2i(sx, sy)] = true

	var deco_cells: Dictionary = layout.get("decos", {}) as Dictionary

	var buildable_list: Array[Vector2i] = []
	for y: int in range(MAP_ROWS):
		for x: int in range(MAP_COLS):
			var c := Vector2i(x, y)
			if server_cells.has(c):
				p_tile_layer.set_cell(c, 0, Vector2i(TILE_SERVER_PAD, 0))
			elif path_cells.has(c):
				p_tile_layer.set_cell(c, 0, Vector2i(int(path_cells[c]), 0))
			elif gate_cells.has(c):
				p_tile_layer.set_cell(c, 0, Vector2i(TILE_FLOOR, 0))
			elif deco_cells.has(c):
				p_tile_layer.set_cell(c, 0, Vector2i(int(deco_cells[c]), 0))
			elif x == 0 or x == MAP_COLS - 1 or y == 0 or y == MAP_ROWS - 1:
				p_tile_layer.set_cell(c, 0, Vector2i(TILE_FLOOR, 0))
			else:
				p_tile_layer.set_cell(c, 0, Vector2i(TILE_BUILDABLE, 0))
				buildable_list.append(c)

	p_build_manager.set_buildable_cells(buildable_list)

	if p_server_sprite != null:
		p_server_sprite.position = Vector2(480.0, 232.0)
		p_server_sprite.hframes = 4


func _draw_server_shield() -> void:
	if server_shield == null:
		return
	var pulse: float = 0.65 + 0.35 * sin(_shield_pulse * 3.0)
	var col: Color = UITokens.THREAT_RED if _damage_flash_timer > 0.0 else UITokens.NEON_CYAN
	# Outer holographic aura + double concentric pulse rings
	server_shield.draw_circle(Vector2.ZERO, 44.0, Color(col.r, col.g, col.b, 0.06 * pulse))
	server_shield.draw_circle(Vector2.ZERO, 36.0, Color(col.r, col.g, col.b, 0.12 * pulse))
	server_shield.draw_arc(Vector2.ZERO, 42.0, 0.0, TAU, 48, Color(col.r, col.g, col.b, 0.25 * pulse), 2.5)
	server_shield.draw_arc(Vector2.ZERO, 36.0, 0.0, TAU, 48, Color(col.r, col.g, col.b, 0.85 * pulse), 2.5)
	var rot_off: float = _shield_pulse * 0.7
	for k: int in range(4):
		var a0: float = rot_off + float(k) * (PI * 0.5)
		server_shield.draw_arc(Vector2.ZERO, 29.0, a0, a0 + 0.9, 12, Color(0.55, 0.96, 1.0, 0.65 * pulse), 1.5)
	# 4 dedicated gateway connector ports on Server Core perimeter
	server_shield.draw_rect(Rect2(-5, -39, 10, 7), UITokens.THREAT_RED)     # North
	server_shield.draw_rect(Rect2(32, -5, 7, 10), UITokens.NEON_PURPLE)     # East
	server_shield.draw_rect(Rect2(-5, 32, 10, 7), UITokens.BRIGHT_TEAL)     # South
	server_shield.draw_rect(Rect2(-39, -5, 7, 10), UITokens.WARNING_ORANGE) # West


func _update_server_core_label(val: int, _max_val: int) -> void:
	if server_hp_label == null:
		return
	server_hp_label.text = "%d%%" % val
	if val >= 70:
		server_hp_label.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN)
	elif val >= 30:
		server_hp_label.add_theme_color_override("font_color", UITokens.WARNING_ORANGE)
	else:
		server_hp_label.add_theme_color_override("font_color", UITokens.THREAT_RED)


func _on_enemy_reached_server(_enemy: Node2D, _dmg: int) -> void:
	_damage_flash_timer = 0.35
	if server_shield != null:
		server_shield.queue_redraw()


func _process(delta: float) -> void:
	if GameState.wave_active and not GameState.level_finished:
		GameState.run_elapsed_sec += delta
	_server_anim_timer += delta
	if _server_anim_timer >= 0.22:
		_server_anim_timer = 0.0
		_server_frame = (_server_frame + 1) % 4
		if server_sprite != null:
			server_sprite.frame = _server_frame

	if GameState.animations_enabled():
		_shield_pulse += delta
		var force_flash: bool = false
		if _damage_flash_timer > 0.0:
			_damage_flash_timer = maxf(0.0, _damage_flash_timer - delta)
			force_flash = true
		_shield_redraw_accum += delta
		if server_shield != null and (force_flash or _shield_redraw_accum >= 0.05):
			_shield_redraw_accum = 0.0
			server_shield.queue_redraw()

	if _shake_timer > 0.0 and camera != null:
		_shake_timer -= delta
		if _shake_timer <= 0.0 or not GameState.full_animations_enabled():
			camera.offset = Vector2.ZERO
		else:
			camera.offset = Vector2(
				randf_range(-_shake_intensity, _shake_intensity),
				randf_range(-_shake_intensity, _shake_intensity)
			)

	if not _sparks.is_empty():
		var i: int = _sparks.size() - 1
		while i >= 0:
			var sp: Dictionary = _sparks[i]
			var rem: float = float(sp["life"]) - delta
			if rem <= 0.0:
				_sparks.remove_at(i)
			else:
				sp["life"] = rem
				sp["pos"] = (sp["pos"] as Vector2) + (sp["vel"] as Vector2) * delta
			i -= 1
		if _spark_drawer != null:
			_spark_drawer.queue_redraw()
	elif _spark_drawer != null and _sparks.is_empty():
		pass

	if not _pings.is_empty():
		var pi: int = _pings.size() - 1
		while pi >= 0:
			var prem: float = float(_pings[pi]["life"]) - delta
			if prem <= 0.0:
				_pings.remove_at(pi)
			else:
				_pings[pi]["life"] = prem
			pi -= 1
		if _spark_drawer != null:
			_spark_drawer.queue_redraw()

	var nm_tick: Node = get_node_or_null("/root/NetworkManager")
	if nm_tick != null and bool(nm_tick.call("is_duel")) and not GameState.level_finished:
		_duel_sync_accum += delta
		if _duel_sync_accum >= 1.0:
			_duel_sync_accum = 0.0
			nm_tick.call("send_action", "duel_status", {
				"integrity": GameState.integrity,
				"wave": GameState.current_wave,
				"kills": GameState.total_kills,
			})


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if UIManager.has_open_modals():
			var top: Control = UIManager.top_modal()
			if top != null and top.has_method("on_cancel_pressed"):
				top.call("on_cancel_pressed")
		elif build_manager.is_placing():
			build_manager.cancel_placing()
		elif _try_close_build_panel():
			pass
		else:
			UIManager.push_modal("res://scenes/ui/screens/pause_menu.tscn")
		get_viewport().set_input_as_handled()
		return

	if UIManager.has_open_modals() or GameState.level_finished:
		return

	if event.is_action_pressed("start_wave"):
		wave_spawner.start_next_wave()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("speed_toggle"):
		if _is_mp():
			Events.toast_requested.emit("Speed locked at 1X during live Multiplayer.", false)
		else:
			AudioManager.play_sfx("ui_click")
			GameState.toggle_speed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("open_build_panel"):
		AudioManager.play_sfx("ui_click")
		Events.request_toggle_build_panel.emit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("upgrade_tower"):
		var sel_u: TowerBase = build_manager.get_selected_tower()
		if sel_u != null and is_instance_valid(sel_u) and sel_u.can_upgrade():
			build_manager.upgrade_tower_checked(sel_u, false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("sell_tower"):
		var sel_s: TowerBase = build_manager.get_selected_tower()
		if sel_s != null and is_instance_valid(sel_s):
			build_manager.sell_tower(sel_s)
		get_viewport().set_input_as_handled()
	else:
		for i: int in range(5):
			if event.is_action_pressed("tower_slot_%d" % (i + 1)):
				var catalog: Array[TowerData] = GameState.get_tower_catalog()
				if i < catalog.size():
					AudioManager.play_sfx("ui_click")
					build_manager.start_placing(catalog[i])
				get_viewport().set_input_as_handled()
				break


func _on_spark_drawer_draw() -> void:
	if _spark_drawer == null:
		return
	for sp: Dictionary in _sparks:
		var ratio: float = clampf(float(sp["life"]) / maxf(0.01, float(sp["max_life"])), 0.0, 1.0)
		var col: Color = sp["color"] as Color
		var sz: float = float(sp["size"]) * (0.45 + 0.55 * ratio)
		var p: Vector2 = _spark_drawer.to_local(sp["pos"] as Vector2)
		_spark_drawer.draw_rect(Rect2(p.x - sz * 0.5, p.y - sz * 0.5, sz, sz), Color(col.r, col.g, col.b, ratio))
	for pg: Dictionary in _pings:
		var pr: float = clampf(float(pg["life"]) / 1.8, 0.0, 1.0)
		var pcol: Color = pg["color"] as Color
		var wp: Vector2 = _spark_drawer.to_local(pg["pos"] as Vector2)
		var rad: float = 10.0 + (1.0 - pr) * 28.0
		_spark_drawer.draw_arc(wp, rad, 0.0, TAU, 28, Color(pcol.r, pcol.g, pcol.b, pr), 2.5)
		_spark_drawer.draw_circle(wp, 4.0, Color(pcol.r, pcol.g, pcol.b, pr))


func _on_multiplayer_ping(world_pos: Vector2, label_txt: String, col: Color) -> void:
	AudioManager.play_sfx("scan_ping" if AudioManager.has_sfx("scan_ping") else "ui_click")
	_pings.append({"pos": world_pos, "life": 1.8, "color": col})
	_spawn_floating_text(label_txt, world_pos + Vector2(-18, -18), col)
	if _spark_drawer != null:
		_spark_drawer.queue_redraw()


func _on_network_action(_sender_id: int, sender_slot: int, action: String, data: Dictionary) -> void:
	if GameState.level_finished:
		return
	match action:
		"place_tower":
			if build_manager != null:
				build_manager.apply_remote_place(Vector2i(int(data.get("x", 0)), int(data.get("y", 0))), str(data.get("id", "packet_filter")), sender_slot)
		"sell_tower":
			if build_manager != null:
				build_manager.apply_remote_sell(Vector2i(int(data.get("x", 0)), int(data.get("y", 0))))
		"upgrade_tower":
			if build_manager != null:
				build_manager.apply_remote_upgrade(Vector2i(int(data.get("x", 0)), int(data.get("y", 0))), int(data.get("level", 2)))
		"target_tower":
			if build_manager != null:
				build_manager.apply_remote_targeting(Vector2i(int(data.get("x", 0)), int(data.get("y", 0))), int(data.get("mode", 0)))
		"start_wave":
			if wave_spawner != null:
				wave_spawner.start_wave_from_net(int(data.get("wave", GameState.current_wave + 1)))
		"emergency":
			if wave_spawner != null:
				wave_spawner.apply_remote_emergency(str(data.get("kind", "")), str(data.get("route_id", "")))
		"ping":
			var nm: Node = get_node_or_null("/root/NetworkManager")
			var pcol: Color = nm.call("get_peer_color", sender_slot) as Color if nm != null else UITokens.NEON_CYAN
			_on_multiplayer_ping(Vector2(float(data.get("x", 480.0)), float(data.get("y", 232.0))), "P%d PING" % sender_slot, pcol)
		"duel_threat":
			if wave_spawner != null:
				wave_spawner.spawn_duel_threat(str(data.get("enemy_id", "phishing_bait")), str(data.get("route_id", "east")))


func _on_duel_result(won: bool, reason: String) -> void:
	if GameState.level_finished:
		return
	GameState.level_finished = true
	var nm: Node = get_node_or_null("/root/NetworkManager")
	var payload: Dictionary = {
		"stars": 3 if won else 0,
		"waves_survived": GameState.current_wave,
		"total_waves": GameState.total_waves,
		"total_kills": GameState.total_kills,
		"integrity": GameState.integrity,
		"elapsed_sec": GameState.run_elapsed_sec,
		"duel_summary": reason,
		"opponent_name": str(nm.call("get_opponent_name")) if nm != null else "Rival",
	}
	if won:
		AudioManager.play_sfx("win_jingle")
		UIManager.push_modal("res://scenes/ui/screens/victory_screen.tscn", payload)
	else:
		AudioManager.play_sfx("lose_jingle")
		UIManager.push_modal("res://scenes/ui/screens/game_over_screen.tscn", payload)


func _spawn_spark_burst(world_pos: Vector2, spark_color: Color, count: int, life: float, max_spd: float) -> void:
	if not is_inside_tree() or _spark_drawer == null or not GameState.animations_enabled():
		return
	for _k: int in range(count):
		if _sparks.size() >= 140:
			_sparks.remove_at(0)
		var ang: float = randf_range(0.0, TAU)
		var spd: float = randf_range(24.0, max_spd)
		_sparks.append({
			"pos": world_pos,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"life": life,
			"max_life": life,
			"size": randf_range(2.0, 4.0),
			"color": spark_color,
		})
	_spark_drawer.queue_redraw()


func _on_enemy_killed(_enemy: Node2D, _reward: int, world_pos: Vector2) -> void:
	_spawn_spark_burst(world_pos, UITokens.THREAT_RED, 8, 0.35, 85.0)


func _spawn_impact_spark(world_pos: Vector2, spark_color: Color) -> void:
	var rmgr: Node = get_node_or_null("/root/ResponsiveManager")
	var is_mob: bool = bool(rmgr.call("is_mobile")) if rmgr != null else false
	_spawn_spark_burst(world_pos, spark_color, 3 if is_mob else 5, 0.24, 65.0)


func _spawn_floating_text(p_text: String, world_pos: Vector2, p_color: Color) -> void:
	if not GameState.show_damage_indicators:
		return
	var ft: FloatingText = FloatingText.new()
	effects_container.add_child(ft)
	ft.setup(p_text, world_pos, p_color)


func _on_screen_shake(intensity: float, duration: float) -> void:
	if not GameState.full_animations_enabled():
		return
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_timer = maxf(_shake_timer, duration)


func _on_wave_cleared(wave_num: int, bonus: int) -> void:
	Events.toast_requested.emit("Wave %02d Cleared! +$%d | +2 Patch Pts" % [wave_num, bonus], false)


func _on_social_event_requested() -> void:
	if _is_mp():
		Events.soc_log_emitted.emit("SOC", "Social engineering alert countered in live multiplayer!", "info")
		return
	var modal: Control = UIManager.push_modal("res://scenes/ui/screens/social_event.tscn", {"in_game": true})
	if modal != null and modal.has_signal("closed"):
		modal.connect("closed", _on_threat_report_closed)


func _on_threat_forecast_requested(fc_data: Dictionary) -> void:
	if UIManager.has_open_modals() or GameState.level_finished or _is_mp():
		return
	UIManager.push_modal("res://scenes/ui/screens/threat_forecast.tscn", fc_data)


func _on_threat_report_requested(enemy_id: String, wave_number: int, total_waves: int) -> void:
	if _is_mp():
		Events.soc_log_emitted.emit("CLEAR", "Wave %d/%d telemetry logged (%s)." % [wave_number, total_waves, enemy_id], "good")
		return
	var modal: Control = UIManager.push_modal("res://scenes/ui/screens/threat_report.tscn", {
		"enemy_id": enemy_id,
		"wave_number": wave_number,
		"total_waves": total_waves,
	})
	if modal != null and modal.has_signal("closed"):
		modal.connect("closed", _on_threat_report_closed)


func _on_threat_report_closed() -> void:
	if _pending_end_state == "win":
		_pending_end_state = ""
		UIManager.push_modal("res://scenes/ui/screens/victory_screen.tscn", _pending_end_data)
	elif _pending_end_state == "lose":
		_pending_end_state = ""
		UIManager.push_modal("res://scenes/ui/screens/game_over_screen.tscn", _pending_end_data)
	elif not GameState.level_finished:
		GameState.set_phase(GameState.Phase.PREPARATION)
		wave_spawner.request_forecast_for_next_wave()


func _on_level_won(stars: int, stats: Dictionary) -> void:
	var nm_w: Node = get_node_or_null("/root/NetworkManager")
	if nm_w != null and bool(nm_w.call("is_duel")):
		nm_w.call("send_action", "duel_status", {"integrity": GameState.integrity, "wave": GameState.current_wave, "kills": GameState.total_kills})
	var payload: Dictionary = stats.duplicate()
	payload["stars"] = stars
	payload["elapsed_sec"] = GameState.run_elapsed_sec
	payload["towers_used"] = GameState.towers_deployed_names.duplicate()
	payload["budget_eff"] = clampi(int(round(float(GameState.budget) / maxf(1.0, float(GameState.total_earned + 600)) * 100.0)), 0, 100)
	if not GameState.sandbox_mode and GameState.active_challenge.is_empty():
		ProgressManager.award_research_points(2, "Victory: %s" % GameState.selected_level_id)
	if not GameState.active_challenge.is_empty():
		payload["challenge"] = GameState.active_challenge.duplicate(true)
		var sc: int = ChallengeManager.compute_challenge_score({
			"waves_survived": int(payload.get("waves_survived", GameState.current_wave)),
			"total_kills": int(payload.get("total_kills", GameState.total_kills)),
			"integrity": int(payload.get("integrity", GameState.integrity)),
			"budget_efficiency": int(payload["budget_eff"]),
		})
		payload["challenge_score"] = sc
		var rw: Dictionary = ProgressManager.record_challenge_result(
			str(GameState.active_challenge["id"]),
			true,
			{"waves_survived": int(payload.get("waves_survived", GameState.current_wave)), "score": sc, "integrity": int(payload.get("integrity", GameState.integrity))},
			int(GameState.active_challenge.get("rp_reward", 2)),
			int(GameState.active_challenge.get("xp_reward", 200))
		)
		payload["challenge_rewards"] = rw
	if UIManager.has_open_modals():
		_pending_end_state = "win"
		_pending_end_data = payload
	else:
		UIManager.push_modal("res://scenes/ui/screens/victory_screen.tscn", payload)


func _on_level_lost(waves_survived: int, stats: Dictionary) -> void:
	var nm_l: Node = get_node_or_null("/root/NetworkManager")
	if nm_l != null and bool(nm_l.call("is_duel")):
		nm_l.call("send_action", "duel_lost", {"waves": waves_survived})
	var payload: Dictionary = stats.duplicate()
	payload["waves_survived"] = waves_survived
	payload["elapsed_sec"] = GameState.run_elapsed_sec
	if not GameState.active_challenge.is_empty():
		var sc: int = ChallengeManager.compute_challenge_score({
			"waves_survived": waves_survived,
			"total_kills": int(payload.get("total_kills", GameState.total_kills)),
			"integrity": 0,
			"budget_efficiency": 0,
		})
		payload["challenge_score"] = sc
		ProgressManager.record_challenge_result(
			str(GameState.active_challenge["id"]),
			false,
			{"waves_survived": waves_survived, "score": sc, "integrity": 0},
			0,
			0
		)
	UIManager.push_modal("res://scenes/ui/screens/game_over_screen.tscn", payload)


func _on_tower_upgraded(_t: Node2D, _l: int, _c: int) -> void:
	GameState.wave_upgrades_count += 1


func _try_close_build_panel() -> bool:
	for n: Node in get_tree().get_nodes_in_group("build_panel_group"):
		if n is Control and (n as Control).visible and n.has_method("close_panel"):
			n.call("close_panel")
			return true
	return false


func _exit_tree() -> void:
	if Events.enemy_killed.is_connected(_on_enemy_killed):
		Events.enemy_killed.disconnect(_on_enemy_killed)
	if Events.enemy_reached_server.is_connected(_on_enemy_reached_server):
		Events.enemy_reached_server.disconnect(_on_enemy_reached_server)
	if Events.integrity_changed.is_connected(_update_server_core_label):
		Events.integrity_changed.disconnect(_update_server_core_label)
	if Events.floating_text_requested.is_connected(_spawn_floating_text):
		Events.floating_text_requested.disconnect(_spawn_floating_text)
	if Events.impact_spark_requested.is_connected(_spawn_impact_spark):
		Events.impact_spark_requested.disconnect(_spawn_impact_spark)
	if Events.screen_shake_requested.is_connected(_on_screen_shake):
		Events.screen_shake_requested.disconnect(_on_screen_shake)
	if Events.threat_report_requested.is_connected(_on_threat_report_requested):
		Events.threat_report_requested.disconnect(_on_threat_report_requested)
	if Events.social_event_requested.is_connected(_on_social_event_requested):
		Events.social_event_requested.disconnect(_on_social_event_requested)
	if Events.threat_forecast_requested.is_connected(_on_threat_forecast_requested):
		Events.threat_forecast_requested.disconnect(_on_threat_forecast_requested)
	if Events.tower_upgraded.is_connected(_on_tower_upgraded):
		Events.tower_upgraded.disconnect(_on_tower_upgraded)
	if Events.level_won.is_connected(_on_level_won):
		Events.level_won.disconnect(_on_level_won)
	if Events.level_lost.is_connected(_on_level_lost):
		Events.level_lost.disconnect(_on_level_lost)
	if Events.wave_cleared.is_connected(_on_wave_cleared):
		Events.wave_cleared.disconnect(_on_wave_cleared)
	if Events.multiplayer_ping_requested.is_connected(_on_multiplayer_ping):
		Events.multiplayer_ping_requested.disconnect(_on_multiplayer_ping)
	var nm_ex: Node = get_node_or_null("/root/NetworkManager")
	if nm_ex != null:
		if nm_ex.is_connected("game_action_received", _on_network_action):
			nm_ex.disconnect("game_action_received", _on_network_action)
		if nm_ex.is_connected("duel_result_received", _on_duel_result):
			nm_ex.disconnect("duel_result_received", _on_duel_result)
	var rmgr: Node = get_node_or_null("/root/ResponsiveManager")
	if rmgr != null and rmgr.is_connected("layout_changed", _on_responsive_layout_changed):
		rmgr.disconnect("layout_changed", _on_responsive_layout_changed)
