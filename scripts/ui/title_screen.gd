class_name TitleScreen
extends Control

@onready var press_label: Label = $Margin/VBox/BottomPrompt
@onready var shield_sprite: TextureRect = $RightLayer/ShieldEmblem
@onready var packet_layer: Control = $PacketLayer

var _blink_t: float = 0.0
var _packets: Array[ColorRect] = []
var _packet_speeds: Array[float] = []


func _ready() -> void:
	AudioManager.play_music("build_loop")
	_spawn_idle_packets()


func _spawn_idle_packets() -> void:
	if not GameState.animations_enabled():
		return
	for i: int in range(18):
		var pkt: ColorRect = ColorRect.new()
		var is_threat: bool = (i % 5 == 0)
		pkt.size = Vector2(6, 3)
		pkt.color = UITokens.THREAT_RED if is_threat else UITokens.NEON_CYAN
		pkt.color.a = 0.45
		var vp: Vector2 = get_viewport_rect().size
		pkt.position = Vector2(randf_range(0.0, maxf(vp.x, 320.0)), randf_range(40.0, maxf(vp.y - 40.0, 200.0)))
		pkt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		packet_layer.add_child(pkt)
		_packets.append(pkt)
		_packet_speeds.append(randf_range(28.0, 82.0))


func _process(delta: float) -> void:
	if not GameState.animations_enabled():
		return
	_blink_t += delta
	if press_label != null:
		press_label.modulate.a = 0.4 + 0.6 * absf(sin(_blink_t * 2.6))
	if shield_sprite != null and GameState.full_animations_enabled():
		shield_sprite.modulate = Color(1.0, 1.0, 1.0, 0.8 + 0.2 * sin(_blink_t * 2.0))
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


func _go_main_menu() -> void:
	AudioManager.play_sfx("ui_click")
	UIManager.change_scene("res://scenes/ui/screens/main_menu.tscn")
