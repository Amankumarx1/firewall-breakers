class_name EnemyData
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var threat_class: String = "Malware"
@export var max_hp: float = 20.0
@export var speed_tiles_per_sec: float = 2.0
@export var reward: int = 5
@export var integrity_damage: int = 2
@export_range(0.0, 1.0, 0.05) var armor_vs_non_counter: float = 0.0
@export var counter_tower_ids: Array[String] = []
@export var immune_to_tower_ids: Array[String] = []
@export var recommended_counter_id: String = "packet_filter"
@export var is_hidden: bool = false
@export var splits_into: String = ""
@export var split_count: int = 0
@export var is_boss: bool = false
@export var disable_radius_tiles: float = 3.0
@export var disable_duration: float = 4.0
@export var disable_cooldown: float = 6.0
@export var behavior_line: String = ""
@export var stopped_by_summary: String = ""
@export var bypassed_summary: String = ""
@export_range(1, 5) var health_pips: int = 1
@export var sprite_sheet: Texture2D
@export var icon_texture: Texture2D
