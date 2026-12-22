class_name RunUpgradeData
extends Resource

## Temporary per-run upgrade offered on level-up. Reset at the start of every run.

@export var id: String = ""
@export var name: String = ""
@export var description_template: String = ""
@export var icon_path: String = ""
@export var max_level: int = 3
@export var category: String = "weapon" # "weapon" (counts toward 6-weapon cap), or passive: "offense", "defense", "utility" (counts toward 6-passive cap)
@export_range(0, 3, 1) var rarity: int = 0 # 0: Common (White), 1: Rare (Blue), 2: Epic (Green), 3: Legendary (Red)
@export var effects_per_level: Dictionary = {} # Prototype defaults
@export var required_permanent_upgrade_id: String = ""
@export var unlocks_weapon_id: String = ""


static func get_rarity_color(p_rarity: int) -> Color:
	match clampi(p_rarity, 0, 3):
		1:
			return Color(0.76, 0.36, 1.0, 1.0) # Mức 1: Tím
		2:
			return Color(1.0, 0.56, 0.16, 1.0) # Mức 2: Cam
		3:
			return Color(1.0, 0.24, 0.24, 1.0) # Mức 3: Đỏ
		_:
			return Color(0.24, 0.94, 0.45, 1.0) # Mức 0: Xanh lá
