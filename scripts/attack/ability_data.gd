class_name AbilityData
extends Resource

## Data-driven red-team ability definition (EP cost, cooldown, Detection gain, effect parameters).

@export var id: String = ""
@export var display_name: String = ""
@export var ep_cost: int = 1
@export var cooldown: float = 20.0
@export var detection_cost: float = 0.0
@export var detection_per_sec: float = 0.0
@export var duration: float = 0.0
@export var radius_tiles: float = 0.0
@export var requires_unit_target: bool = false
@export var requires_zone_target: bool = false
@export var once_per_unit: bool = false
@export var description: String = ""
@export var defender_note: String = ""
@export var icon_texture: Texture2D
