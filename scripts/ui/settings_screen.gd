class_name SettingsScreen
extends Control

const UI_SCALE_VALUES: Array[float] = [0.9, 1.0, 1.1, 1.2]

@onready var master_slider: HSlider = $Center/Panel/VBox/FormScroll/Form/MasterRow/MasterSlider
@onready var master_val: Label = $Center/Panel/VBox/FormScroll/Form/MasterRow/MasterVal
@onready var music_slider: HSlider = $Center/Panel/VBox/FormScroll/Form/MusicRow/MusicSlider
@onready var music_val: Label = $Center/Panel/VBox/FormScroll/Form/MusicRow/MusicVal
@onready var sfx_slider: HSlider = $Center/Panel/VBox/FormScroll/Form/SfxRow/SfxSlider
@onready var sfx_val: Label = $Center/Panel/VBox/FormScroll/Form/SfxRow/SfxVal
@onready var fullscreen_check: CheckButton = $Center/Panel/VBox/FormScroll/Form/FullscreenRow/FullscreenCheck
@onready var res_row: HBoxContainer = $Center/Panel/VBox/FormScroll/Form/ResolutionRow
@onready var res_option: OptionButton = $Center/Panel/VBox/FormScroll/Form/ResolutionRow/ResOption
@onready var scale_option: OptionButton = $Center/Panel/VBox/FormScroll/Form/ScaleRow/ScaleOption
@onready var anim_option: OptionButton = $Center/Panel/VBox/FormScroll/Form/AnimRow/AnimOption
@onready var tooltips_check: CheckButton = $Center/Panel/VBox/FormScroll/Form/TooltipRow/TooltipsCheck
@onready var dmg_check: CheckButton = $Center/Panel/VBox/FormScroll/Form/DmgRow/DmgCheck
@onready var explain_check: CheckButton = $Center/Panel/VBox/FormScroll/Form/ExplainRow/ExplainCheck

@onready var controls_btn: Button = $Center/Panel/VBox/Buttons/ControlsBtn
@onready var reset_btn: Button = $Center/Panel/VBox/Buttons/ResetBtn
@onready var apply_btn: Button = $Center/Panel/VBox/Buttons/ApplyBtn
@onready var back_btn: Button = $Center/Panel/VBox/Buttons/BackBtn
@onready var controls_overlay: ColorRect = $ControlsOverlay
@onready var close_controls_btn: Button = $ControlsOverlay/Center/Panel/ModalVBox/CloseControlsBtn


func _ready() -> void:
	res_option.clear()
	res_option.add_item("1280 x 720 (HD 16:9)")
	res_option.add_item("1600 x 900 (HD+ 16:9)")
	res_option.add_item("1920 x 1080 (FHD 16:9)")
	res_row.visible = not GameState.is_web() and not GameState.is_mobile()
	if fullscreen_check != null and fullscreen_check.get_parent() is Control:
		(fullscreen_check.get_parent() as Control).visible = not GameState.is_mobile()

	scale_option.clear()
	scale_option.add_item("90% (Compact)")
	scale_option.add_item("100% (Standard)")
	scale_option.add_item("110% (Large)")
	scale_option.add_item("120% (Extra Large)")

	anim_option.clear()
	anim_option.add_item("Full")
	anim_option.add_item("Reduced")
	anim_option.add_item("Off")

	_sync_from_state()

	master_slider.value_changed.connect(func(v: float) -> void:
		master_val.text = "%d%%" % int(round(v * 100.0))
	)
	music_slider.value_changed.connect(func(v: float) -> void:
		music_val.text = "%d%%" % int(round(v * 100.0))
	)
	sfx_slider.value_changed.connect(func(v: float) -> void:
		sfx_val.text = "%d%%" % int(round(v * 100.0))
	)
	controls_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		controls_overlay.visible = true
		close_controls_btn.grab_focus()
	)
	close_controls_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		controls_overlay.visible = false
		controls_btn.grab_focus()
	)
	reset_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		GameState.reset_settings_to_defaults()
		_sync_from_state()
	)
	apply_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_apply_to_state()
	)
	back_btn.pressed.connect(on_cancel_pressed)
	back_btn.grab_focus()


func _sync_from_state() -> void:
	master_slider.value = GameState.master_volume
	master_val.text = "%d%%" % int(round(GameState.master_volume * 100.0))
	music_slider.value = GameState.music_volume
	music_val.text = "%d%%" % int(round(GameState.music_volume * 100.0))
	sfx_slider.value = GameState.sfx_volume
	sfx_val.text = "%d%%" % int(round(GameState.sfx_volume * 100.0))
	fullscreen_check.button_pressed = GameState.fullscreen_enabled
	res_option.selected = clampi(GameState.resolution_index, 0, 2)

	var best_idx: int = 1
	var best_diff: float = 99.0
	for i: int in range(UI_SCALE_VALUES.size()):
		var diff: float = absf(GameState.ui_scale - UI_SCALE_VALUES[i])
		if diff < best_diff:
			best_diff = diff
			best_idx = i
	scale_option.selected = best_idx

	anim_option.selected = clampi(GameState.animation_mode, 0, 2)
	tooltips_check.button_pressed = GameState.show_tooltips
	dmg_check.button_pressed = GameState.show_damage_indicators
	explain_check.button_pressed = GameState.show_learning_explanations


func _apply_to_state() -> void:
	GameState.master_volume = master_slider.value
	GameState.music_volume = music_slider.value
	GameState.sfx_volume = sfx_slider.value
	GameState.fullscreen_enabled = fullscreen_check.button_pressed
	GameState.resolution_index = res_option.selected
	var sc_idx: int = clampi(scale_option.selected, 0, UI_SCALE_VALUES.size() - 1)
	GameState.ui_scale = UI_SCALE_VALUES[sc_idx]
	GameState.animation_mode = anim_option.selected
	GameState.show_tooltips = tooltips_check.button_pressed
	GameState.show_damage_indicators = dmg_check.button_pressed
	GameState.show_learning_explanations = explain_check.button_pressed
	GameState.save_settings()


func on_cancel_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	if controls_overlay != null and controls_overlay.visible:
		controls_overlay.visible = false
		controls_btn.grab_focus()
		return
	UIManager.pop_modal()
