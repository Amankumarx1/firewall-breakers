class_name SocialEventScreen
extends Control

signal closed

@onready var channel_label: Label = $Center/Panel/VBox/ChannelLabel
@onready var sender_label: Label = $Center/Panel/VBox/ClientBox/VBox/SenderLabel
@onready var subject_label: Label = $Center/Panel/VBox/ClientBox/VBox/SubjectLabel
@onready var body_label: Label = $Center/Panel/VBox/ClientBox/VBox/BodyLabel
@onready var link_btn: Button = $Center/Panel/VBox/ClientBox/VBox/LinkBtn
@onready var url_preview: Label = $Center/Panel/VBox/ClientBox/VBox/UrlPreview
@onready var result_label: Label = $Center/Panel/VBox/ResultLabel
@onready var report_btn: Button = $Center/Panel/VBox/Buttons/ReportBtn
@onready var open_btn: Button = $Center/Panel/VBox/Buttons/OpenBtn
@onready var next_btn: Button = $Center/Panel/VBox/Buttons/NextBtn
@onready var close_btn: Button = $Center/Panel/VBox/Buttons/CloseBtn

var _current_event: Dictionary = {}
var _event_idx: int = 0
var _resolved: bool = false
var _in_game: bool = false


func setup(data: Dictionary) -> void:
	_in_game = bool(data.get("in_game", false))
	if next_btn != null:
		next_btn.visible = false


func _ready() -> void:
	link_btn.mouse_entered.connect(func() -> void: url_preview.visible = true)
	link_btn.mouse_exited.connect(func() -> void: url_preview.visible = false)
	link_btn.focus_entered.connect(func() -> void: url_preview.visible = true)
	link_btn.focus_exited.connect(func() -> void: url_preview.visible = false)

	report_btn.pressed.connect(func() -> void: _resolve(true))
	open_btn.pressed.connect(func() -> void: _resolve(false))
	next_btn.pressed.connect(_next_scenario)
	close_btn.pressed.connect(on_cancel_pressed)

	if GameState.events_data.is_empty():
		on_cancel_pressed()
		return
	_event_idx = randi() % GameState.events_data.size()
	_load_scenario(_event_idx)


func _load_scenario(idx: int) -> void:
	_resolved = false
	_current_event = GameState.events_data[idx] as Dictionary
	channel_label.text = "CHANNEL: %s" % str(_current_event.get("channel", "Email")).to_upper()
	sender_label.text = "FROM: %s" % str(_current_event.get("sender", ""))
	subject_label.text = "SUBJECT: %s" % str(_current_event.get("subject", ""))
	body_label.text = str(_current_event.get("body", ""))
	link_btn.text = "[ %s ]" % str(_current_event.get("link_label", "Inspect Link"))
	url_preview.text = "ACTUAL TARGET: %s" % str(_current_event.get("real_url", ""))
	url_preview.visible = false
	result_label.visible = false
	report_btn.visible = true
	open_btn.visible = true
	next_btn.visible = false
	report_btn.grab_focus()


func _resolve(chose_report: bool) -> void:
	if _resolved:
		return
	_resolved = true
	var is_malicious: bool = bool(_current_event.get("is_malicious", true))
	var correct: bool = (chose_report == is_malicious)
	var lesson: String = str(_current_event.get("lesson", ""))
	var bonus: int = int(_current_event.get("bonus", 30))

	if correct:
		AudioManager.play_sfx("wave_clear")
		result_label.add_theme_color_override("font_color", UITokens.SUCCESS_GREEN)
		if _in_game:
			GameState.add_budget(bonus, true)
			result_label.text = "GOOD CALL! +$%d Budget! %s" % [bonus, lesson]
		else:
			result_label.text = "GOOD CALL (+$%d in-game)! %s" % [bonus, lesson]
	else:
		AudioManager.play_sfx("error")
		result_label.add_theme_color_override("font_color", UITokens.THREAT_RED)
		if _in_game:
			_disable_random_tower()
			result_label.text = "COMPROMISED! Random tower locked for 12s! %s" % lesson
		else:
			result_label.text = "COMPROMISED! %s" % lesson

	result_label.visible = true
	report_btn.visible = false
	open_btn.visible = false
	next_btn.visible = not _in_game
	if next_btn.visible:
		next_btn.grab_focus()
	else:
		close_btn.grab_focus()


func _disable_random_tower() -> void:
	var towers: Array[Node] = get_tree().get_nodes_in_group("towers")
	if towers.is_empty():
		return
	var pick: Node = towers[randi() % towers.size()]
	if pick.has_method("disable_tower"):
		pick.call("disable_tower", 12.0, "COMPROMISED")


func _next_scenario() -> void:
	AudioManager.play_sfx("ui_click")
	_event_idx = (_event_idx + 1) % GameState.events_data.size()
	_load_scenario(_event_idx)


func on_cancel_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	UIManager.pop_modal()
	closed.emit()
