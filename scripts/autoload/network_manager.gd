extends Node

## Cross-play WebSocket Room Client & Match Synchronizer for Firewall Defenders.
## Works identically on HTML5 Web builds (Vercel) and Windows Desktop (.exe).

signal connection_state_changed(state: int, detail: String)
signal room_updated()
signal match_started(mode: String, map_id: String, seed: int)
signal game_action_received(sender_id: int, sender_slot: int, action: String, data: Dictionary)
signal opponent_status_updated(integrity: int, wave: int)
signal duel_result_received(won: bool, reason: String)
signal error_received(msg: String)

enum ConnState { DISCONNECTED = 0, CONNECTING = 1, CONNECTED = 2, IN_ROOM = 3, IN_MATCH = 4 }

const CONFIG_PATH: String = "user://multiplayer.cfg"
const DEFAULT_RELAY_URL: String = "ws://127.0.0.1:8765"

var state: int = ConnState.DISCONNECTED
var relay_url: String = DEFAULT_RELAY_URL
var room_code: String = ""
var local_peer_id: int = 0
var local_slot: int = 1
var is_host: bool = false
var match_mode: String = "coop"
var match_map_id: String = "server_room"
var match_seed: int = 10001
var players: Array[Dictionary] = []
var match_active: bool = false
var opponent_integrity: int = 100
var opponent_wave: int = 0
var opponent_kills: int = 0
var duel_outcome_decided: bool = false
var ping_ms: int = 0

var _ws: WebSocketPeer = WebSocketPeer.new()
var _pending_envelope: Dictionary = {}
var _ping_accum: float = 0.0
var _last_ping_msec: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_relay_config()


func load_relay_config() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		var saved: String = str(cfg.get_value("network", "relay_url", DEFAULT_RELAY_URL)).strip_edges()
		if not saved.is_empty():
			relay_url = saved


func save_relay_url(url: String) -> void:
	var cleaned: String = url.strip_edges()
	if cleaned.is_empty():
		cleaned = DEFAULT_RELAY_URL
	relay_url = cleaned
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("network", "relay_url", relay_url)
	cfg.save(CONFIG_PATH)


func is_multiplayer() -> bool:
	return match_active and state == ConnState.IN_MATCH


func is_coop() -> bool:
	return is_multiplayer() and match_mode == "coop"


func is_duel() -> bool:
	return is_multiplayer() and match_mode == "duel"


func get_peer_color(slot: int) -> Color:
	return Color("#64C8FF") if slot == 1 else Color("#FFAA35")


func get_peer_name(slot: int) -> String:
	for p: Dictionary in players:
		if int(p.get("slot", 0)) == slot:
			return str(p.get("name", "Player %d" % slot))
	return "Player %d" % slot


func get_opponent_name() -> String:
	var target_slot: int = 2 if local_slot == 1 else 1
	return get_peer_name(target_slot)


func connect_to_relay(url: String = "") -> Error:
	if not url.strip_edges().is_empty():
		save_relay_url(url)
	_ws.close()
	_ws = WebSocketPeer.new()
	var err: Error = _ws.connect_to_url(relay_url)
	if err != OK:
		state = ConnState.DISCONNECTED
		connection_state_changed.emit(state, "Failed to initiate WebSocket (%d)" % err)
		return err
	state = ConnState.CONNECTING
	connection_state_changed.emit(state, "Connecting to %s..." % relay_url)
	return OK


func disconnect_from_relay() -> void:
	_pending_envelope.clear()
	_ws.close()
	_reset_room_state()
	state = ConnState.DISCONNECTED
	connection_state_changed.emit(state, "Disconnected")


func _reset_room_state() -> void:
	room_code = ""
	local_peer_id = 0
	local_slot = 1
	is_host = false
	players.clear()
	match_active = false
	opponent_integrity = 100
	opponent_wave = 0
	opponent_kills = 0
	duel_outcome_decided = false


func _ensure_connected_then_send(envelope: Dictionary) -> void:
	if state in [ConnState.CONNECTED, ConnState.IN_ROOM, ConnState.IN_MATCH] and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_send_json(envelope)
		return
	_pending_envelope = envelope
	if state == ConnState.DISCONNECTED:
		var err: Error = connect_to_relay()
		if err != OK:
			_pending_envelope.clear()
			error_received.emit("Unable to connect to Relay: %s" % relay_url)


func host_room(mode: String, map_id: String, seed: int = 0) -> void:
	var uname: String = str(ProgressManager.player_username) if ProgressManager != null else "Defender"
	_ensure_connected_then_send({
		"type": "host_room",
		"name": uname,
		"mode": mode,
		"map_id": map_id,
		"seed": seed if seed > 0 else randi_range(10000, 99999),
	})


func join_room(code: String) -> void:
	var cleaned: String = code.strip_edges().to_upper()
	if cleaned.length() < 4:
		error_received.emit("Enter a valid Room Code.")
		return
	var uname: String = str(ProgressManager.player_username) if ProgressManager != null else "Teammate"
	_ensure_connected_then_send({
		"type": "join_room",
		"room_code": cleaned,
		"name": uname,
	})


func leave_room() -> void:
	if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_send_json({"type": "leave_room"})
	_reset_room_state()
	state = ConnState.CONNECTED if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN else ConnState.DISCONNECTED
	room_updated.emit()
	connection_state_changed.emit(state, "Left room")


func set_ready(ready: bool) -> void:
	_send_json({"type": "set_ready", "ready": ready})


func update_room_config(mode: String, map_id: String) -> void:
	if not is_host:
		return
	_send_json({"type": "update_config", "mode": mode, "map_id": map_id})


func request_start_match() -> void:
	if not is_host:
		return
	_send_json({"type": "start_match"})


func send_action(action: String, data: Dictionary = {}, echo: bool = false) -> void:
	if not is_multiplayer() and state != ConnState.IN_ROOM:
		return
	_send_json({
		"type": "action",
		"action": action,
		"data": data,
		"echo": echo,
	})


func end_match_cleanup() -> void:
	match_active = false
	duel_outcome_decided = false
	if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN and not room_code.is_empty():
		state = ConnState.IN_ROOM
		leave_room()
	elif _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		state = ConnState.CONNECTED
	else:
		_reset_room_state()
		state = ConnState.DISCONNECTED


func _send_json(obj: Dictionary) -> void:
	if _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	_ws.send_text(JSON.stringify(obj))


func _process(delta: float) -> void:
	if state == ConnState.DISCONNECTED:
		return
	_ws.poll()
	var rs: int = _ws.get_ready_state()
	if rs == WebSocketPeer.STATE_OPEN:
		if state == ConnState.CONNECTING:
			state = ConnState.CONNECTED
			connection_state_changed.emit(state, "Connected to Relay")
			if not _pending_envelope.is_empty():
				var env: Dictionary = _pending_envelope.duplicate(true)
				_pending_envelope.clear()
				_send_json(env)
		while _ws.get_available_packet_count() > 0:
			var pkt: PackedByteArray = _ws.get_packet()
			if _ws.was_string_packet():
				_handle_message(pkt.get_string_from_utf8())
		_ping_accum += delta
		if _ping_accum >= 5.0:
			_ping_accum = 0.0
			_last_ping_msec = Time.get_ticks_msec()
			_send_json({"type": "ping", "t": _last_ping_msec})
	elif rs == WebSocketPeer.STATE_CLOSED:
		var was_active: bool = match_active
		_pending_envelope.clear()
		_reset_room_state()
		state = ConnState.DISCONNECTED
		connection_state_changed.emit(state, "Relay connection closed")
		if was_active:
			error_received.emit("Connection to multiplayer relay lost.")


func _handle_message(raw: String) -> void:
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var msg: Dictionary = parsed as Dictionary
	var t: String = str(msg.get("type", ""))

	match t:
		"welcome":
			local_peer_id = int(msg.get("peer_id", 0))
		"pong":
			if _last_ping_msec > 0:
				ping_ms = maxi(1, Time.get_ticks_msec() - _last_ping_msec)
		"error":
			error_received.emit(str(msg.get("msg", "Network error")))
		"room_joined":
			room_code = str(msg.get("room_code", ""))
			local_peer_id = int(msg.get("peer_id", local_peer_id))
			local_slot = int(msg.get("slot", 1))
			is_host = bool(msg.get("is_host", false))
			match_mode = str(msg.get("mode", "coop"))
			match_map_id = str(msg.get("map_id", "server_room"))
			match_seed = int(msg.get("seed", 10001))
			_set_players(msg.get("players", []) as Array)
			state = ConnState.IN_ROOM
			connection_state_changed.emit(state, "Joined Room %s" % room_code)
			room_updated.emit()
		"room_updated":
			match_mode = str(msg.get("mode", match_mode))
			match_map_id = str(msg.get("map_id", match_map_id))
			match_seed = int(msg.get("seed", match_seed))
			_set_players(msg.get("players", []) as Array)
			room_updated.emit()
		"player_left":
			var new_host_id: int = int(msg.get("host_id", 0))
			is_host = (new_host_id == local_peer_id and local_peer_id > 0)
			if is_host:
				local_slot = 1
			_set_players(msg.get("players", []) as Array)
			room_updated.emit()
			if match_active:
				Events.toast_requested.emit("Other player disconnected from room.", true)
		"left_room":
			_reset_room_state()
			state = ConnState.CONNECTED
			room_updated.emit()
		"match_started":
			match_mode = str(msg.get("mode", match_mode))
			match_map_id = str(msg.get("map_id", match_map_id))
			match_seed = int(msg.get("seed", match_seed))
			_set_players(msg.get("players", []) as Array)
			opponent_integrity = 100
			opponent_wave = 0
			opponent_kills = 0
			duel_outcome_decided = false
			match_active = true
			state = ConnState.IN_MATCH
			connection_state_changed.emit(state, "Match Started")
			match_started.emit(match_mode, match_map_id, match_seed)
		"action":
			var s_id: int = int(msg.get("sender_id", 0))
			var s_slot: int = int(msg.get("sender_slot", 1))
			var act: String = str(msg.get("action", ""))
			var data: Dictionary = msg.get("data", {}) as Dictionary
			if act == "duel_status":
				opponent_integrity = int(data.get("integrity", opponent_integrity))
				opponent_wave = int(data.get("wave", opponent_wave))
				opponent_kills = int(data.get("kills", opponent_kills))
				opponent_status_updated.emit(opponent_integrity, opponent_wave)
			elif act == "duel_lost" and is_duel() and not duel_outcome_decided:
				duel_outcome_decided = true
				duel_result_received.emit(true, "%s's Server Core collapsed!" % get_opponent_name())
			else:
				game_action_received.emit(s_id, s_slot, act, data)


func _set_players(arr: Array) -> void:
	players.clear()
	for v: Variant in arr:
		if typeof(v) == TYPE_DICTIONARY:
			players.append(v as Dictionary)
