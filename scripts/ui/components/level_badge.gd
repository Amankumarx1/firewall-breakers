class_name LevelBadge
extends PanelContainer

@onready var name_lbl: Label = $HBox/VBox/NameLbl
@onready var rank_lbl: Label = $HBox/VBox/RankLbl
@onready var lv_lbl: Label = $HBox/LvLbl


func _ready() -> void:
	refresh()
	if not ProgressManager.profile_updated.is_connected(refresh):
		ProgressManager.profile_updated.connect(refresh)


func _exit_tree() -> void:
	if ProgressManager.profile_updated.is_connected(refresh):
		ProgressManager.profile_updated.disconnect(refresh)


func refresh() -> void:
	if not is_instance_valid(self) or name_lbl == null:
		return
	var lv: int = ProgressManager.get_player_level()
	name_lbl.text = ProgressManager.player_username.to_upper()
	rank_lbl.text = "%s (%d XP)" % [ProgressManager.get_rank_title(), ProgressManager.total_xp]
	lv_lbl.text = "LV %d" % lv
