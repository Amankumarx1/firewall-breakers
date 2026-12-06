class_name TowerData
extends Resource

enum TargetingMode { FIRST, LAST, STRONGEST, WEAKEST }

@export var id: String = ""
@export var display_name: String = ""
@export var short_name: String = ""
@export var role: String = ""
@export var cost: int = 50
@export var range_tiles: float = 3.0
@export var damage: float = 8.0
@export var fire_rate: float = 1.0
@export var projectile_scene: PackedScene
@export var targeting_mode: TargetingMode = TargetingMode.FIRST
@export var bonus_vs: Dictionary = {}
@export var pierces_armor: bool = false
@export var reveals_hidden: bool = false
@export var slow_amount: float = 0.0
@export var slow_duration: float = 1.8
@export var aoe_radius: float = 0.0
@export var restores_disabled: bool = false
@export var restore_delay: float = 2.0
@export var strips_armor: bool = false
@export var real_world_idea: String = ""
@export var description: String = ""
@export var icon_texture: Texture2D
@export var sprite_sheet_lv1: Texture2D
@export var sprite_sheet_lv2: Texture2D
@export var sprite_sheet_lv3: Texture2D
@export var accent_color: Color = Color("#00D9FF")
@export var upgrade_lv3_special_note: String = ""


func get_patch_upgrade_cost(current_level: int) -> int:
	if current_level == 1:
		return 2
	if current_level == 2:
		return 4
	return 0


func get_upgrade_cost(current_level: int) -> int:
	if current_level == 1:
		return int(round(cost * 0.6))
	if current_level == 2:
		return cost
	return 0


func get_damage_at_level(level: int) -> float:
	if level == 2:
		return damage * 1.3
	if level >= 3:
		return damage * 1.6
	return damage


func get_range_at_level(level: int) -> float:
	if level == 2:
		return range_tiles * 1.1
	if level >= 3:
		return range_tiles * 1.2
	return range_tiles


func get_fire_rate_at_level(level: int) -> float:
	if level >= 3 and id == "packet_filter":
		return fire_rate * 1.25
	return fire_rate


func get_slow_at_level(level: int) -> float:
	if slow_amount <= 0.0:
		return 0.0
	if level >= 3:
		return minf(0.65, slow_amount + 0.15)
	return slow_amount


func get_restore_delay_at_level(level: int) -> float:
	if level >= 3:
		return maxf(0.8, restore_delay * 0.6)
	return restore_delay


func get_sheet_for_level(level: int) -> Texture2D:
	if level >= 3 and sprite_sheet_lv3 != null:
		return sprite_sheet_lv3
	if level == 2 and sprite_sheet_lv2 != null:
		return sprite_sheet_lv2
	return sprite_sheet_lv1
