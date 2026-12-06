class_name CodexScreen
extends Control

const TAB_KEYS: Array[String] = ["enemies", "towers", "concepts", "tips"]

@onready var tab_bar: TabBar = $Center/Panel/VBox/TabBar
@onready var entry_list: VBoxContainer = $Center/Panel/VBox/Split/ListPanel/Scroll/EntryList
@onready var illus_rect: TextureRect = $Center/Panel/VBox/Split/DetailPanel/VBox/TopRow/IllusBox/IllusRect
@onready var entry_title: Label = $Center/Panel/VBox/Split/DetailPanel/VBox/TopRow/TitleLabel
@onready var short_label: Label = $Center/Panel/VBox/Split/DetailPanel/VBox/ShortLabel
@onready var real_label: Label = $Center/Panel/VBox/Split/DetailPanel/VBox/RealLabel
@onready var counter_label: Label = $Center/Panel/VBox/Split/DetailPanel/VBox/CounterLabel
@onready var back_btn: Button = $Center/Panel/VBox/Header/BackBtn

var _current_tab: int = 0
var _focus_entry_id: String = ""


func setup(data: Dictionary) -> void:
	if data.has("tab"):
		_current_tab = clampi(int(data["tab"]), 0, 3)
	if data.has("entry_id"):
		_focus_entry_id = str(data["entry_id"])
	if tab_bar != null:
		tab_bar.current_tab = _current_tab
		_populate_tab(_current_tab)


func _ready() -> void:
	tab_bar.clear_tabs()
	tab_bar.add_tab("Enemies")
	tab_bar.add_tab("Defensive Towers")
	tab_bar.add_tab("Cyber Concepts")
	tab_bar.add_tab("Tips")
	tab_bar.current_tab = _current_tab
	tab_bar.tab_changed.connect(func(idx: int) -> void:
		AudioManager.play_sfx("ui_click")
		_current_tab = idx
		_focus_entry_id = ""
		_populate_tab(idx)
	)
	back_btn.pressed.connect(on_cancel_pressed)
	_populate_tab(_current_tab)
	back_btn.grab_focus()


func _populate_tab(tab_idx: int) -> void:
	for c: Node in entry_list.get_children():
		c.queue_free()

	var items: Array[Dictionary] = _get_entries_for_tab(tab_idx)
	var first_selected: bool = false
	for item: Dictionary in items:
		var eid: String = str(item.get("id", ""))
		var unlocked: bool = _is_entry_unlocked(tab_idx, eid)
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(0, 36)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = str(item.get("name", eid)) if unlocked else "???"
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click")
			_show_entry(tab_idx, item, unlocked)
		)
		entry_list.add_child(btn)

		if (not _focus_entry_id.is_empty() and eid == _focus_entry_id) or (_focus_entry_id.is_empty() and not first_selected):
			first_selected = true
			_show_entry(tab_idx, item, unlocked)


func _get_entries_for_tab(tab_idx: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var key: String = TAB_KEYS[tab_idx]
	var raw: Variant = GameState.codex_data.get(key, {})
	if typeof(raw) == TYPE_DICTIONARY:
		var dict: Dictionary = raw as Dictionary
		for k: Variant in dict.keys():
			out.append(dict[k] as Dictionary)
	elif typeof(raw) == TYPE_ARRAY:
		for item: Variant in (raw as Array):
			out.append(item as Dictionary)
	return out


func _is_entry_unlocked(tab_idx: int, eid: String) -> bool:
	if tab_idx >= 2:
		return true # Concepts & Tips always readable
	return GameState.is_codex_unlocked(eid)


func _show_entry(tab_idx: int, item: Dictionary, unlocked: bool) -> void:
	var eid: String = str(item.get("id", ""))
	var tex: Texture2D = null
	if tab_idx == 0:
		var ed: EnemyData = GameState.get_enemy_data(eid)
		if ed != null:
			tex = ed.icon_texture
	elif tab_idx == 1:
		var td: TowerData = GameState.get_tower_data(eid)
		if td != null:
			tex = td.icon_texture
	else:
		tex = load("res://assets/ui/icons/codex.png") as Texture2D

	illus_rect.texture = tex
	if not unlocked:
		illus_rect.modulate = Color(0.03, 0.05, 0.12, 1.0)
		entry_title.text = "??? (LOCKED)"
		short_label.text = "Encounter this threat or deploy this defense in Server Room to unlock its dossier."
		real_label.text = ""
		counter_label.text = ""
		return

	illus_rect.modulate = Color.WHITE
	entry_title.text = str(item.get("name", eid))
	if tab_idx == 0:
		short_label.text = str(item.get("what_it_does", ""))
		real_label.text = "Real World: %s %s" % [str(item.get("real_world", "")), str(item.get("defense_tip", ""))]
		counter_label.text = "Best Counter: %s" % str(item.get("best_counter_name", ""))
	else:
		short_label.text = str(item.get("short_desc", ""))
		real_label.text = "Real World: %s" % str(item.get("real_world", ""))
		counter_label.text = str(item.get("counter_info", ""))


func on_cancel_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	UIManager.pop_modal()
