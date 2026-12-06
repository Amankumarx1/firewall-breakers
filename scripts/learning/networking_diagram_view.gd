class_name NetworkingDiagramView
extends PanelContainer

const DOMAIN_MAP: Dictionary = {
	"portal.novatech.sim": "192.168.10.10",
	"db.novatech.sim": "192.168.10.20",
	"files.novatech.sim": "192.168.10.30",
	"bank.novacorp.sim": "10.20.4.20",
}

@onready var mode_title: Label = $VBox/TopRow/ModeTitle
@onready var domain_edit: LineEdit = $VBox/TopRow/DomainEdit
@onready var action_btn: Button = $VBox/TopRow/ActionBtn
@onready var canvas: Control = $VBox/Canvas
@onready var info_lbl: Label = $VBox/InfoLbl

var _diagram_type: String = "dns"
var _step: int = 0
var _pulse_t: float = 0.0
var _nodes: Array[Dictionary] = []
var _selected_idx: int = 0


func _ready() -> void:
	canvas.draw.connect(_on_draw)
	canvas.gui_input.connect(_on_canvas_input)
	action_btn.pressed.connect(_on_action_pressed)
	configure("dns")


func _process(delta: float) -> void:
	_pulse_t += delta
	if canvas != null and is_instance_valid(canvas):
		canvas.queue_redraw()


func configure(diagram_type: String) -> void:
	_diagram_type = diagram_type if not diagram_type.is_empty() else "topology"
	_step = 0
	_selected_idx = 0
	domain_edit.visible = (_diagram_type == "dns")

	match _diagram_type:
		"dns":
			mode_title.text = "INTERACTIVE DNS LOOKUP (OFFLINE)"
			action_btn.text = "RESOLVE DNS"
			_nodes = [
				{"label": "Client", "pos": [0.14, 0.50], "info": "Step 1: Browser requests IP for '%s'." % domain_edit.text},
				{"label": "Local Cache", "pos": [0.38, 0.50], "info": "Step 2: Checks OS/browser cache -> cache miss, forwards query."},
				{"label": "Resolver", "pos": [0.62, 0.50], "info": "Step 3: Recursive resolver queries .sim nameserver cleanly."},
				{"label": "Auth DNS", "pos": [0.86, 0.50], "info": "Step 4: Returns simulated IP %s cleanly back to Client!" % DOMAIN_MAP.get(domain_edit.text.strip_edges().to_lower(), "192.168.10.55")},
			]
		"tcp":
			mode_title.text = "INTERACTIVE TCP 3-WAY HANDSHAKE"
			action_btn.text = "NEXT STEP"
			_nodes = [
				{"label": "Client (SYN)", "pos": [0.18, 0.50], "info": "1. SYN: Client sends initial sequence number (State: SYN_SENT)."},
				{"label": "Server (SYN-ACK)", "pos": [0.50, 0.50], "info": "2. SYN-ACK: Server acknowledges and allocates session (SYN_RECEIVED)."},
				{"label": "Established (ACK)", "pos": [0.82, 0.50], "info": "3. ACK: Reliable ordered TCP stream active; SYN floods abuse step 2!"},
			]
		"osi":
			mode_title.text = "INTERACTIVE OSI 7-LAYER EXPLORER"
			action_btn.text = "NEXT LAYER"
			_nodes = [
				{"label": "L1-L2 Link/MAC", "pos": [0.14, 0.50], "info": "Physical & Data Link (MAC/ARP/Ethernet): Protected by Switch DAI & port security."},
				{"label": "L3-L4 Net/Trans", "pos": [0.38, 0.50], "info": "Network (IP) & Transport (TCP/UDP): Filtered by Packet Filter Firewalls & Rate Limiters."},
				{"label": "L5-L6 Sess/TLS", "pos": [0.62, 0.50], "info": "Session & Presentation: TLS/HTTPS encryption prevents MitM sniffing."},
				{"label": "L7 App (HTTP)", "pos": [0.86, 0.50], "info": "Application Layer: Protected against SQLi/XSS by WAF + secure parameterized code!"},
			]
		"client_server":
			mode_title.text = "CLIENT-SERVER REQUEST FLOW"
			action_btn.text = "SEND REQUEST"
			_nodes = [
				{"label": "Client App", "pos": [0.15, 0.50], "info": "Untrusted client initiates HTTPS GET/POST request; never enforce trust solely client-side."},
				{"label": "WAF / Filter", "pos": [0.40, 0.50], "info": "Inspects HTTP parameters & headers before forwarding to app backend."},
				{"label": "App Server", "pos": [0.65, 0.50], "info": "Validates auth, checks object ownership (stops IDOR), binds SQL parameters."},
				{"label": "DB Vault", "pos": [0.87, 0.50], "info": "Runs parameterized SQL safely using a least-privilege database role."},
			]
		"routing":
			mode_title.text = "PACKET ROUTING & GATEWAY HOP"
			action_btn.text = "TRACE HOP"
			_nodes = [
				{"label": "Host (.40)", "pos": [0.14, 0.50], "info": "Workstation (MAC AA:01, IP 192.168.10.40) checks subnet mask -> needs Default Gateway."},
				{"label": "Gateway (.1)", "pos": [0.40, 0.50], "info": "Router strips LAN MAC header, inspects Layer-3 destination IP against routing table."},
				{"label": "Firewall ACL", "pos": [0.64, 0.50], "info": "Verifies policy allows DMZ port 443 and blocks internal DB port 5432 from user subnet."},
				{"label": "Server (.10)", "pos": [0.86, 0.50], "info": "Destination Web Server delivers HTTPS response back through the Gateway."},
			]
		_:
			mode_title.text = "SEGMENTED NETWORK TOPOLOGY"
			action_btn.text = "CYCLE ZONES"
			_nodes = [
				{"label": "Perimeter GW", "pos": [0.16, 0.50], "info": "Perimeter Firewall filters untrusted WAN traffic entering the organization."},
				{"label": "DMZ Web", "pos": [0.42, 0.28], "info": "Public servers live in a DMZ so compromises stay isolated from employee/vault subnets."},
				{"label": "User LAN", "pos": [0.42, 0.74], "info": "Employee DHCP workstations segmented behind internal ACLs."},
				{"label": "Secure Vault", "pos": [0.80, 0.50], "info": "Internal DB & Backup servers permit connections ONLY from authorized endpoints."},
			]
	_update_info()


func _on_action_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	if _diagram_type == "dns":
		var dom: String = domain_edit.text.strip_edges().to_lower()
		if dom.is_empty():
			dom = "portal.novatech.sim"
			domain_edit.text = dom
		var resolved_ip: String = str(DOMAIN_MAP.get(dom, "192.168.10.55"))
		_nodes[0]["info"] = "Step 1: Browser requests IP for '%s' (fictional local lookup)." % dom
		_nodes[3]["info"] = "Step 4: Authoritative simulator resolved '%s' -> %s!" % [dom, resolved_ip]
	_step = (_step + 1) % maxi(1, _nodes.size())
	_selected_idx = _step
	_update_info()


func _update_info() -> void:
	if _selected_idx >= 0 and _selected_idx < _nodes.size():
		info_lbl.text = str(_nodes[_selected_idx].get("info", "Click any node to inspect."))


func _on_canvas_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			for i: int in range(_nodes.size()):
				var p: Vector2 = _node_pos(_nodes[i])
				if p.distance_to(mb.position) <= 28.0:
					AudioManager.play_sfx("ui_click")
					_selected_idx = i
					_step = i
					_update_info()
					break


func _node_pos(nd: Dictionary) -> Vector2:
	var arr: Array = nd.get("pos", [0.5, 0.5])
	return Vector2(float(arr[0]) * canvas.size.x, float(arr[1]) * canvas.size.y)


func _on_draw() -> void:
	var sz: Vector2 = canvas.size
	if sz.x < 20.0 or sz.y < 20.0 or _nodes.is_empty():
		return
	var font: Font = ThemeDB.fallback_font
	for i: int in range(_nodes.size() - 1):
		var pa: Vector2 = _node_pos(_nodes[i])
		var pb: Vector2 = _node_pos(_nodes[i + 1])
		var active: bool = i < _step
		canvas.draw_line(pa, pb, UITokens.SUCCESS_GREEN if active else Color(0.24, 0.45, 0.65, 0.7), 2.5 if active else 1.5)
		var pt: float = fmod(_pulse_t * 0.7, 1.0)
		if i == _step or _step == 0:
			canvas.draw_circle(pa.lerp(pb, pt), 3.5, UITokens.NEON_CYAN)

	for i: int in range(_nodes.size()):
		var p: Vector2 = _node_pos(_nodes[i])
		var is_sel: bool = (i == _selected_idx)
		var col: Color = UITokens.NEON_CYAN if is_sel else (UITokens.SUCCESS_GREEN if i <= _step else UITokens.ELECTRIC_BLUE)
		canvas.draw_rect(Rect2(p - Vector2(36, 15), Vector2(72, 30)), Color(0.06, 0.14, 0.25, 0.96))
		canvas.draw_rect(Rect2(p - Vector2(36, 15), Vector2(72, 30)), col, false, 2.0 if is_sel else 1.2)
		canvas.draw_string(font, p + Vector2(-34, 4), str(_nodes[i].get("label", "")), HORIZONTAL_ALIGNMENT_CENTER, 68, 9, UITokens.PRIMARY_TEXT)
