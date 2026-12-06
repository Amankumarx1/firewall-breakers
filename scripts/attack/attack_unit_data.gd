class_name AttackUnitData
extends EnemyData

## Attacker-side unit resource extending EnemyData so TowerBase & Projectile
## combat logic reuse works directly alongside red-team loadout & stealth rules.

@export var deploy_cost: int = 40
@export var group_size: int = 1
@export var spawn_interval: float = 0.25
@export var detection_weight: float = 1.0
@export var objective_value: float = 20.0
@export var target_zone: String = "" # "" = Server Core, or "database" for Exfiltrator
@export var max_per_mission: int = 0 # 0 = unlimited, >0 caps total launches per mission
@export var required_gateway: String = "" # "" = any gateway, e.g. "west" for Supply Chain Intruder
@export var start_mid_route: bool = false # true for Insider Threat (spawns inside EMPLOYEE NET)
@export var delayed_activation_sec: float = 0.0 # stealth delay before signature activation
@export var signature_evasion_sec: float = 0.0 # seconds ignored by signature controls (Zero-Day)
@export var weak_to_controls: Array[String] = []
@export var ability_hooks: Array[String] = []
@export var role_summary: String = ""
@export var concept_tip: String = ""
@export var defender_counter_tip: String = ""
