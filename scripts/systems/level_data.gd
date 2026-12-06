class_name LevelData
extends Resource

@export var level_id: String = "server_room"
@export var display_name: String = "Server Room"
@export var starting_budget: int = 300
@export var tileset_texture: Texture2D
@export var paths: Array[PackedVector2Array] = []
@export var server_grid_pos: Vector2 = Vector2(28.5, 8.0)
@export var deco_positions: Array[Vector3i] = []
@export var waves: Array[WaveData] = []
