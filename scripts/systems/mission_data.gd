class_name MissionData
extends Resource

## Data-driven Firewall Breakers mission configuration, Rules of Engagement, and par scoring.

@export var id: String = ""
@export var title: String = ""
@export var chapter: int = 1
@export var map_id: String = "server_room"
@export_enum("breach", "exfiltrate") var objective_type: String = "breach"
@export var target_zone: String = "database"
@export var seed: int = 10101
@export var starting_budget: int = 500
@export var starting_ep: int = 6
@export var wave_limit: int = 4
@export_enum("standard", "hardened") var difficulty: String = "standard"
@export var defender_layout: DefenderLayoutData
@export var roe_scope: String = ""
@export var roe_authorization: String = "Written simulation scope approved. Test only in this authorized sandbox; never test real systems without explicit permission."
@export var roe_out_of_bounds: String = ""
@export var briefing: String = ""
@export var defender_lesson: String = ""
@export var par_waves: int = 3
@export var par_detection: float = 45.0
