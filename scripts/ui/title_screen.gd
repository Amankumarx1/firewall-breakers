class_name TitleScreen
extends Control

@onready var main_margin: MarginContainer = $Margin
@onready var firewall_lbl: Label = $Margin/VBox/HeaderBox/LogoRow/FirewallLabel
@onready var defenders_lbl: Label = $Margin/VBox/HeaderBox/LogoRow/DefendersLabel
@onready var tagline_lbl: Label = $Margin/VBox/HeaderBox/TaglineLabel
@onready var diorama: CyberNetworkDiorama = $Margin/VBox/StageFrame/Diorama
@onready var press_label: Label = $Margin/VBox/BottomPrompt
@onready var packet_layer: Control = $PacketLayer

var _blink_t: float = 0.0
var _packets: Array[ColorRect] = []
var _packet_speeds: Array[float] = []


func _ready() -> void:
	AudioManager.play_music("build_loop")
	if diorama != null:
		diorama.set_mode("splash")
	_spawn_idle_packets()
	_apply_responsive_layout()
	if ResponsiveManager != null and not ResponsiveManager.layout_changed.is_connected(_on_responsive_layout):
		ResponsiveManager.layout_changed.connect(_on_responsive_layout)


func _exit_tree() -> void:
	if ResponsiveManager != null and ResponsiveManager.layout_changed.is_connected(_on_responsive_layout):
		ResponsiveManager.layout_changed.disconnect(_on_responsive_layout)


func _on_responsive_layout(_prof: int, _metrics: Dictionary) -> void:
	_apply_responsive_layout()


func _apply_responsive_layout() -> void:
	var vp: Vector2 = ResponsiveManager.logical_size if ResponsiveManager != null else get_viewport_rect().size
	var compact: bool = vp.y < 480.0 or vp.x < 720.0
	if main_margin != null:
		var pad_x: int = maxi(24, int((vp.x - 920.0) * 0.5))
		var pad_y: int = maxi(14 if compact else 24, int((vp.y - 520.0) * 0.5))
		main_margin.add_theme_constant_override("margin_left", pad_x)
		main_margin.add_theme_constant_override("margin_right", pad_x)
		main_margin.add_theme_constant_override("margin_top", pad_y)
		main_margin.add_theme_constant_override("margin_bottom", pad_y)
	var title_sz: int = 22 if compact else 32
	if firewall_lbl != null:
		firewall_lbl.add_theme_font_size_override("font_size", title_sz)
	if defenders_lbl != null:
		defenders_lbl.add_theme_font_size_override("font_size", title_sz)
	if tagline_lbl != null:
		tagline_lbl.add_theme_font_size_override("font_size", 12 if compact else 15)
	if press_label != null:
		press_label.add_theme_font_size_override("font_size", 13 if compact else 15)
	if diorama != null:
		diorama.custom_minimum_size.y = 140.0 if compact else 220.0


func _spawn_idle_packets() -> void:
	if not GameState.animations_enabled():
		return
	for i: int in range(10):
		var pkt: ColorRect = ColorRect.new()
		var is_threat: bool = (i % 4 == 0)
		pkt.size = Vector2(5, 2)
		pkt.color = UITokens.THREAT_RED if is_threat else UITokens.BLUE_LIGHT
		pkt.color.a = 0.28
		var vp: Vector2 = get_viewport_rect().size
		pkt.position = Vector2(randf_range(0.0, maxf(vp.x, 320.0)), randf_range(30.0, maxf(vp.y - 30.0, 200.0)))
		pkt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		packet_layer.add_child(pkt)
		_packets.append(pkt)
		_packet_speeds.append(randf_range(18.0, 46.0))


func _process(delta: float) -> void:
	if not GameState.animations_enabled():
		return
	_blink_t += delta
	if press_label != null:
		press_label.modulate.a = 0.45 + 0.55 * absf(sin(_blink_t * 2.4))
	for i: int in range(_packets.size()):
		var p: ColorRect = _packets[i]
		p.position.x += _packet_speeds[i] * delta
		var wrap_x: float = maxf(get_viewport_rect().size.x + 28.0, 320.0)
		if p.position.x > wrap_x:
			p.position.x = -12.0


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		_go_main_menu()
	elif event is InputEventMouseButton and event.is_pressed():
		_go_main_menu()
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		_go_main_menu()


func _go_main_menu() -> void:
	AudioManager.play_sfx("ui_click")
	UIManager.change_scene("res://scenes/ui/screens/main_menu.tscn")
