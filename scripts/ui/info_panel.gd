class_name InfoPanel
extends PanelContainer

@export var header_title: String = "INFO":
	set(val):
		header_title = val
		if title_label != null:
			title_label.text = val

@onready var title_label: Label = $VBox/HeaderBar/Margin/TitleLabel
@onready var body_container: VBoxContainer = $VBox/BodyMargin/BodyVBox


func _ready() -> void:
	if title_label != null:
		title_label.text = header_title


func set_title(t: String) -> void:
	header_title = t
