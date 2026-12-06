extends Node

const SFX_POOL_SIZE: int = 10

var _sfx_streams: Dictionary = {}
var _music_streams: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _music_player: AudioStreamPlayer
var _current_track: String = ""
var _audio_unlocked: bool = false

var _master_linear: float = 1.0
var _music_linear: float = 0.75
var _sfx_linear: float = 0.85
var _last_sfx_msec: Dictionary = {}
const COMBAT_DEBOUNCE_SFX: Array[String] = ["enemy_hit", "packet_shot", "waf_shot", "enemy_death"]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Master"
	add_child(_music_player)

	for i: int in range(SFX_POOL_SIZE):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_sfx_players.append(p)

	_preload_audio()
	_connect_events()


func _preload_audio() -> void:
	var sfx_names: Array[String] = [
		"tower_placed", "tower_sold", "upgrade", "packet_shot", "waf_shot",
		"enemy_hit", "enemy_death", "enemy_reaches_server", "wave_start",
		"wave_clear", "boss_warning", "ui_click", "error", "win_jingle", "lose_jingle",
		"isolate_gate", "scan_ping", "quiz_correct",
	]
	for n: String in sfx_names:
		var path: String = "res://assets/audio/sfx/%s.wav" % n
		if ResourceLoader.exists(path):
			_sfx_streams[n] = load(path)

	for m: String in ["build_loop", "wave_loop"]:
		var ogg_path: String = "res://assets/audio/music/%s.ogg" % m
		var wav_path: String = "res://assets/audio/music/%s.wav" % m
		if ResourceLoader.exists(ogg_path):
			_music_streams[m] = load(ogg_path)
		elif ResourceLoader.exists(wav_path):
			_music_streams[m] = load(wav_path)


func has_sfx(sfx_name: String) -> bool:
	return _sfx_streams.has(sfx_name)


func _connect_events() -> void:
	Events.tower_placed.connect(func(_t: Node2D, _d: Resource, _g: Vector2i) -> void: play_sfx("tower_placed"))
	Events.tower_sold.connect(func(_t: Node2D, _r: int) -> void: play_sfx("tower_sold"))
	Events.tower_upgraded.connect(func(_t: Node2D, _l: int, _c: int) -> void: play_sfx("upgrade"))
	Events.enemy_killed.connect(func(_e: Node2D, _r: int, _p: Vector2) -> void: play_sfx("enemy_death"))
	Events.enemy_reached_server.connect(func(_e: Node2D, _d: int) -> void: play_sfx("enemy_reaches_server"))
	Events.wave_started.connect(func(_w: int, _t: int) -> void:
		play_sfx("wave_start")
		play_music("wave_loop")
	)
	Events.wave_cleared.connect(func(_w: int, _b: int) -> void:
		play_sfx("wave_clear")
		play_music("build_loop")
	)
	Events.boss_spawned.connect(func(_n: String) -> void: play_sfx("boss_warning"))
	Events.purchase_failed.connect(func(_r: String) -> void: play_sfx("error"))
	Events.level_won.connect(func(_s: int, _st: Dictionary) -> void:
		stop_music()
		play_sfx("win_jingle")
	)
	Events.level_lost.connect(func(_w: int, _st: Dictionary) -> void:
		stop_music()
		play_sfx("lose_jingle")
	)


func _input(event: InputEvent) -> void:
	if not _audio_unlocked and (event is InputEventMouseButton or event is InputEventKey):
		if event.is_pressed():
			_audio_unlocked = true
			if not _current_track.is_empty() and not _music_player.playing:
				_start_track(_current_track)


func apply_volumes(music_val: float, sfx_val: float, master_val: float = 1.0) -> void:
	_master_linear = clampf(master_val, 0.0, 1.0)
	_music_linear = clampf(music_val, 0.0, 1.0)
	_sfx_linear = clampf(sfx_val, 0.0, 1.0)
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, _master_linear <= 0.001)
		AudioServer.set_bus_volume_db(master_idx, linear_to_db(maxf(0.0001, _master_linear)))
	if _music_player != null:
		_music_player.volume_db = linear_to_db(maxf(0.0001, _music_linear * 0.65))
		if _music_linear <= 0.001:
			_music_player.volume_db = -80.0


func play_sfx(sfx_name: String) -> void:
	if _sfx_linear <= 0.001:
		return
	var resolved: String = sfx_name
	if resolved == "tower_upgrade":
		resolved = "upgrade"
	elif resolved == "error_buzz":
		resolved = "error"
	if resolved in COMBAT_DEBOUNCE_SFX:
		var now_ms: int = Time.get_ticks_msec()
		if now_ms - int(_last_sfx_msec.get(resolved, -1000)) < 45:
			return
		_last_sfx_msec[resolved] = now_ms
	var stream: AudioStream = _sfx_streams.get(resolved, null) as AudioStream
	if stream == null:
		return
	var player: AudioStreamPlayer = _sfx_players[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
	player.stream = stream
	player.volume_db = linear_to_db(maxf(0.0001, _sfx_linear))
	player.pitch_scale = randf_range(0.96, 1.04) if sfx_name in ["packet_shot", "waf_shot", "enemy_hit"] else 1.0
	player.play()


func play_music(track_name: String) -> void:
	if _current_track == track_name and _music_player.playing:
		return
	_current_track = track_name
	if OS.has_feature("web") and not _audio_unlocked:
		return
	_start_track(track_name)


func _start_track(track_name: String) -> void:
	var stream: AudioStream = _music_streams.get(track_name, null) as AudioStream
	if stream == null:
		return
	if stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_music_player.stream = stream
	apply_volumes(_music_linear, _sfx_linear, _master_linear)
	_music_player.play()


func stop_music() -> void:
	_current_track = ""
	if _music_player != null:
		_music_player.stop()
