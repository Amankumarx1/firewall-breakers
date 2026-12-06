class_name StatRow
extends HBoxContainer

@onready var name_label: Label = $NameLabel
@onready var value_label: Label = $ValueLabel
@onready var delta_label: Label = $DeltaLabel


func set_stat(stat_name: String, value_text: String, delta_text: String = "") -> void:
	if name_label != null:
		name_label.text = stat_name
	if value_label != null:
		value_label.text = value_text
	if delta_label != null:
		delta_label.visible = not delta_text.is_empty()
		delta_label.text = delta_text
