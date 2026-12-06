class_name CyberNetworkDiorama
extends Control

## Reusable animated pixel-art cybersecurity network diorama for Splash and Main Menu showcase.

@export_enum("splash", "showcase") var diorama_mode: String = "splash"

const CORE_TEX: Texture2D = preload("res://assets/sprites/tiles/server_core.png")
const GUARD_TEX: Texture2D = preload("res://assets/sprites/characters/guardian.png")
const RACK_TEX: Texture2D = preload("res://assets/ui/server_rack.png")
const NODE_TEX: Texture2D = preload("res://assets/ui/network_node.png")

var _atlas_core: AtlasTexture = null
var _t: float = 0.0
var _frame_idx: int = 0
var _frame_accum: float = 0.0
var _redraw_accum: float = 0.0
var _packets: Array[Dictionary] = []

@onready var left_spr: TextureRect = $LeftSprite
@onready var center_spr: TextureRect = $CenterSprite
@onready var right_spr: TextureRect = $RightSprite
@onready var aux_left: TextureRect = $AuxLeft
@onready var aux_right: TextureRect = $AuxRight
@onready var left_tag: Label = $LeftTag
@onready var right_tag: Label = $RightTag
@onready var status_pill: Label = $StatusPill


func _ready() -> void:
	_atlas_core = AtlasTexture.new()
	_atlas_core.atlas = CORE_TEX
	_atlas_core.region = Rect2(0, 0, 64, 64)
	_apply_mode()
	resized.connect(_layout_sprites)
	call_deferred("_layout_sprites")


func set_mode(mode_name: String) -> void:
	diorama_mode = mode_name
	_apply_mode()
	_layout_sprites()


func _apply_mode() -> void:
	_packets.clear()
	if not is_node_ready():
		return
	if diorama_mode == "splash":
		if left_spr != null:
			left_spr.texture = GUARD_TEX
			left_spr.visible = true
		if center_spr != null:
			center_spr.visible = false
		if right_spr != null:
			right_spr.texture = _atlas_core
			right_spr.visible = true
		if aux_left != null:
			aux_left.texture = NODE_TEX
			aux_left.visible = true
		if aux_right != null:
			aux_right.texture = RACK_TEX
			aux_right.visible = true
		if left_tag != null:
			left_tag.text = "BLUE DEFENDER"
			left_tag.add_theme_color_override("font_color", UITokens.BLUE_LIGHT)
		if right_tag != null:
			right_tag.text = "SERVER CORE"
			right_tag.add_theme_color_override("font_color", UITokens.NEON_CYAN)
		if status_pill != null:
			status_pill.text = "PERIMETER SHIELD: ACTIVE · INTERCEPTING THREATS"
		for i: int in range(6):
			_packets.append({"t": float(i) / 6.0, "speed": 0.28 + 0.04 * (i % 3), "threat": (i % 2 == 1)})
	else:
		if left_spr != null:
			left_spr.texture = RACK_TEX
			left_spr.visible = true
		if center_spr != null:
			center_spr.texture = _atlas_core
			center_spr.visible = true
		if right_spr != null:
			right_spr.texture = RACK_TEX
			right_spr.visible = true
		if aux_left != null:
			aux_left.texture = GUARD_TEX
			aux_left.visible = true
		if aux_right != null:
			aux_right.texture = NODE_TEX
			aux_right.visible = true
		if left_tag != null:
			left_tag.text = "GATEWAYS: 4 PROTECTED"
			left_tag.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN)
		if right_tag != null:
			right_tag.text = "TELEMETRY: ONLINE"
			right_tag.add_theme_color_override("font_color", UITokens.BLUE_LIGHT)
		if status_pill != null:
			status_pill.text = "SERVER CORE · LAYERED DEFENCE TOPOLOGY"
		for i: int in range(8):
			_packets.append({"t": float(i) / 8.0, "speed": 0.22 + 0.05 * (i % 3), "threat": (i % 4 == 0)})
	queue_redraw()


func _layout_sprites() -> void:
	var sz: Vector2 = size
	if sz.x < 40.0 or sz.y < 40.0:
		return
	var compact: bool = sz.y < 170.0 or sz.x < 420.0
	var cy: float = sz.y * 0.48
	if diorama_mode == "splash":
		var main_sz: float = clampf(sz.y * 0.56, 68.0, 128.0)
		var sub_sz: float = clampf(main_sz * 0.42, 28.0, 52.0)
		if left_spr != null:
			left_spr.size = Vector2(main_sz, main_sz)
			left_spr.position = Vector2(sz.x * 0.14 - main_sz * 0.5, cy - main_sz * 0.5)
		if right_spr != null:
			right_spr.size = Vector2(main_sz, main_sz)
			right_spr.position = Vector2(sz.x * 0.86 - main_sz * 0.5, cy - main_sz * 0.5)
		if aux_left != null:
			aux_left.size = Vector2(sub_sz, sub_sz)
			aux_left.position = Vector2(sz.x * 0.30 - sub_sz * 0.5, sz.y * 0.24 - sub_sz * 0.5)
		if aux_right != null:
			aux_right.size = Vector2(sub_sz, sub_sz)
			aux_right.position = Vector2(sz.x * 0.70 - sub_sz * 0.5, sz.y * 0.24 - sub_sz * 0.5)
		if left_tag != null:
			left_tag.position = Vector2(sz.x * 0.03, sz.y - 26.0)
			left_tag.size = Vector2(sz.x * 0.30, 20.0)
			left_tag.visible = not compact
		if right_tag != null:
			right_tag.position = Vector2(sz.x * 0.67, sz.y - 26.0)
			right_tag.size = Vector2(sz.x * 0.30, 20.0)
			right_tag.visible = not compact
	else:
		var core_sz: float = clampf(sz.y * 0.58, 64.0, 112.0)
		var rack_w: float = clampf(core_sz * 0.68, 44.0, 76.0)
		var rack_h: float = clampf(core_sz * 0.96, 62.0, 106.0)
		var node_sz: float = clampf(core_sz * 0.48, 32.0, 50.0)
		if center_spr != null:
			center_spr.size = Vector2(core_sz, core_sz)
			center_spr.position = Vector2(sz.x * 0.5 - core_sz * 0.5, cy - core_sz * 0.5)
		if left_spr != null:
			left_spr.size = Vector2(rack_w, rack_h)
			left_spr.position = Vector2(sz.x * 0.14 - rack_w * 0.5, cy - rack_h * 0.5)
		if right_spr != null:
			right_spr.size = Vector2(rack_w, rack_h)
			right_spr.position = Vector2(sz.x * 0.86 - rack_w * 0.5, cy - rack_h * 0.5)
		if aux_left != null:
			aux_left.size = Vector2(node_sz, node_sz)
			aux_left.position = Vector2(sz.x * 0.32 - node_sz * 0.5, sz.y * 0.25 - node_sz * 0.5)
		if aux_right != null:
			aux_right.size = Vector2(node_sz, node_sz)
			aux_right.position = Vector2(sz.x * 0.68 - node_sz * 0.5, sz.y * 0.25 - node_sz * 0.5)
		if left_tag != null:
			left_tag.position = Vector2(10.0, sz.y - 24.0)
			left_tag.size = Vector2(sz.x * 0.38, 18.0)
			left_tag.visible = not compact
		if right_tag != null:
			right_tag.position = Vector2(sz.x * 0.58, sz.y - 24.0)
			right_tag.size = Vector2(sz.x * 0.40 - 10.0, 18.0)
			right_tag.visible = not compact
	if status_pill != null:
		status_pill.position = Vector2(10.0, 6.0)
		status_pill.size = Vector2(sz.x - 20.0, 18.0)


func _process(delta: float) -> void:
	if not GameState.animations_enabled():
		return
	_t += delta
	_frame_accum += delta
	if _frame_accum >= 0.24:
		_frame_accum = 0.0
		_frame_idx = (_frame_idx + 1) % 4
		if _atlas_core != null:
			_atlas_core.region = Rect2(_frame_idx * 64, 0, 64, 64)
	for pkt: Dictionary in _packets:
		pkt["t"] = fmod(float(pkt["t"]) + float(pkt["speed"]) * delta, 1.0)
	_redraw_accum += delta
	if _redraw_accum >= 0.04:
		_redraw_accum = 0.0
		queue_redraw()


func _draw() -> void:
	var sz: Vector2 = size
	if sz.x < 40.0 or sz.y < 40.0:
		return
	# Subtle pixel schematic grid inside diorama
	for gx: int in range(0, int(sz.x), 32):
		draw_line(Vector2(gx, 0), Vector2(gx, sz.y), Color(0.09, 0.26, 0.45, 0.16), 1.0)
	for gy: int in range(0, int(sz.y), 32):
		draw_line(Vector2(0, gy), Vector2(sz.x, gy), Color(0.09, 0.26, 0.45, 0.16), 1.0)

	var cy: float = sz.y * 0.48
	var pulse: float = 0.65 + 0.35 * sin(_t * 2.5)

	if diorama_mode == "splash":
		var lx: float = sz.x * 0.14
		var rx: float = sz.x * 0.86
		var mid_x: float = sz.x * 0.48
		# Defender energy shield arc protecting left-to-center lane
		var sh_r: float = clampf(sz.y * 0.32, 34.0, 64.0)
		draw_arc(Vector2(lx + sh_r * 0.25, cy), sh_r, -PI * 0.42, PI * 0.42, 24, Color(0.09, 0.55, 1.0, 0.75 * pulse), 3.0)
		draw_arc(Vector2(lx + sh_r * 0.25, cy), sh_r + 6.0, -PI * 0.35, PI * 0.35, 20, Color(0.39, 0.78, 1.0, 0.35 * pulse), 1.5)
		# Server core cyan aura
		draw_arc(Vector2(rx, cy), sh_r * 0.9, 0.0, TAU, 32, Color(0.39, 0.78, 1.0, 0.45 * pulse), 2.0)

		# Network circuit traces connecting Left Defender <-> Center Firewall Barrier <-> Server Core
		draw_line(Vector2(lx + sh_r * 0.8, cy), Vector2(rx - sh_r * 0.9, cy), Color(0.14, 0.29, 0.45, 0.8), 2.0)
		draw_polyline(PackedVector2Array([Vector2(lx + sh_r * 0.5, cy - 16), Vector2(sz.x * 0.30, sz.y * 0.24), Vector2(sz.x * 0.70, sz.y * 0.24), Vector2(rx - sh_r * 0.5, cy - 16)]), Color(0.09, 0.45, 0.75, 0.6), 2.0)
		# Shield intercept barrier in middle
		draw_line(Vector2(mid_x, cy - 32.0), Vector2(mid_x, cy + 32.0), Color(0.39, 0.78, 1.0, 0.75 * pulse), 2.0)

		# Animated blue defence pulses (left -> right) & red threat signals deflected at barrier
		for pkt: Dictionary in _packets:
			var pt_t: float = float(pkt["t"])
			if bool(pkt["threat"]):
				var px_x: float = lerpf(rx - 28.0, mid_x + 6.0, pt_t)
				var py_y: float = cy + (12.0 if int(round(pt_t * 10.0)) % 2 == 0 else -12.0) * 0.0
				draw_rect(Rect2(px_x - 4.0, py_y - 3.0, 8.0, 6.0), UITokens.THREAT_RED)
			else:
				var px_x: float = lerpf(lx + 24.0, rx - 28.0, pt_t)
				draw_rect(Rect2(px_x - 4.0, cy - 3.0, 8.0, 6.0), UITokens.BLUE_PRIMARY)
	else:
		var cx: float = sz.x * 0.50
		var lx: float = sz.x * 0.14
		var rx: float = sz.x * 0.86
		var ring_r: float = clampf(sz.y * 0.34, 34.0, 62.0)
		draw_arc(Vector2(cx, cy), ring_r, 0.0, TAU, 32, Color(0.09, 0.55, 1.0, 0.65 * pulse), 2.0)
		draw_arc(Vector2(cx, cy), ring_r + 7.0, 0.0, TAU, 32, Color(0.39, 0.78, 1.0, 0.25 * pulse), 1.5)
		# Horizontal primary trunks + upper telemetry arch
		draw_line(Vector2(lx + 30.0, cy), Vector2(rx - 30.0, cy), Color(0.14, 0.36, 0.62, 0.85), 2.0)
		draw_polyline(PackedVector2Array([Vector2(lx + 22.0, cy - 18.0), Vector2(sz.x * 0.32, sz.y * 0.25), Vector2(cx, cy - 26.0), Vector2(sz.x * 0.68, sz.y * 0.25), Vector2(rx - 22.0, cy - 18.0)]), Color(0.09, 0.45, 0.75, 0.55), 1.5)
		for pkt: Dictionary in _packets:
			var pt_t: float = float(pkt["t"])
			var col: Color = UITokens.THREAT_RED if bool(pkt["threat"]) else UITokens.BLUE_LIGHT
			var px_x: float = lerpf(lx + 28.0, rx - 28.0, pt_t) if not bool(pkt["threat"]) else lerpf(rx - 28.0, cx + ring_r, pt_t)
			draw_rect(Rect2(px_x - 3.5, cy - 2.5, 7.0, 5.0), col)
