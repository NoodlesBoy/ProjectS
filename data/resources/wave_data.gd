class_name WaveData
extends Resource

## Time-sliced wave schedule entry for mission enemy spawning.

@export var mission_id: String = "s1"
@export var wave_index: int = 1
@export var start_time: float = 0.0
@export var end_time: float = 40.0
@export var spawn_interval: float = 1.4 # Prototype default
@export var max_active: int = 18 # Prototype default
@export var enemy_weights: Dictionary = {} # enemy_id -> float weight
