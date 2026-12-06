extends Node

signal mode_changed(new_mode: int, old_mode: int)

enum GameMode {
	NONE,
	CAMPAIGN,
	DEFENCE,
}

var current_mode: GameMode = GameMode.NONE


func set_mode(mode: GameMode) -> void:
	if current_mode == mode:
		return
	var prev: int = current_mode
	current_mode = mode
	mode_changed.emit(current_mode, prev)


func get_mode_name() -> String:
	match current_mode:
		GameMode.CAMPAIGN:
			return "Campaign Mode"
		GameMode.DEFENCE:
			return "Defence Mode (Blue Team)"
		_:
			return "Main Menu"
