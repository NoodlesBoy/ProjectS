class_name MissionData
extends Resource

## Mission configuration for a playable stage. Prototype defaults can be tuned per stage.

@export var id: String = ""
@export var generation_id: String = ""
@export var title: String = ""
@export var subtitle: String = ""
@export var region_name: String = ""
@export var duration_sec: float = 157.5 # +50% extended duration (was 105.0)
@export var antenna_spawn_time: float = 67.5 # +50% extended (was 45.0)
@export var arena_half_size: Vector2 = Vector2(1024.0, 720.0) # 2048x1440 arena
