class_name DefenderLayoutData
extends Resource

## Pre-placed Defender AI control layout for a mission so players can scout & learn defenses.

@export var id: String = ""
@export var map_id: String = "server_room"
@export var display_name: String = ""
## Each item: {"tower_id": String, "grid": Vector2i, "level": int, "zone": String, "starts_hidden": bool}
@export var placements: Array[Dictionary] = []
