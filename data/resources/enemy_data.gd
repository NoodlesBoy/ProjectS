class_name EnemyData
extends Resource

## Enemy archetype definition. R&D Center enemies in Phase 1 are marked is_prototype_proposal = true.

@export var id: String = ""
@export var name: String = ""
@export var role: String = "chaser" # chaser, runner, heavy, ranged
@export var max_hp: float = 30.0 # Prototype default
@export var move_speed: float = 88.0 # Prototype default
@export var contact_damage: float = 10.0 # Prototype default
@export var knockback_resist: float = 0.0 # 0.0 to 1.0
@export var xp_value: int = 10 # Prototype default
@export var sprite_path: String = ""
@export var radius: float = 14.0
@export var shoots_projectiles: bool = false
@export var fire_interval: float = 2.6 # Prototype default
@export var preferred_range: float = 220.0 # Prototype default
@export var is_prototype_proposal: bool = true
