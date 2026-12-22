class_name WeaponData
extends Resource

## Weapon definition. Future weapons (S-Beam, S-Pen, Drone) remain locked behind required_permanent_upgrade_id.

@export var id: String = ""
@export var name: String = ""
@export var base_damage: float = 22.0 # Prototype default
@export var cooldown: float = 0.95 # Prototype default
@export var range_px: float = 78.0 # Prototype default
@export var arc_deg: float = 115.0 # Prototype default
@export var knockback: float = 210.0 # Prototype default
@export var icon_path: String = ""
@export var required_permanent_upgrade_id: String = "" # Empty = available from start (e.g. Crowbar)
@export var is_prototype_proposal: bool = true
@export var notes: String = ""
