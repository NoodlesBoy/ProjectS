class_name PermanentUpgradeData
extends Resource

## Permanent campaign upgrade unlocked once per generation and persisted across runs.

@export var id: String = ""
@export var generation_id: String = ""
@export var name: String = ""
@export var item_name: String = ""
@export var description: String = ""
@export var category: String = "utility" # visual, mobility, weapon, defense, attack_speed, utility
@export var stat_modifiers: Dictionary = {} # Prototype defaults where stats are not yet canonized
@export var is_canon: bool = false
@export var notes: String = ""
