class_name CampaignScaler
extends RefCounted

## Pure static campaign scaling module for Chronicles of S (S1..S27).
## Preserves S1..S5 at exact 1.0x multipliers so Phase 1/2 difficulty tests stay untouched.
## Scales enemy/boss HP, damage, and spawn density monotonically across S6..S27 relative
## to stage tier and unlocked permanent upgrade power score.

const POWER_WEIGHTS: Dictionary = {
	"perm_s2_slim_design": 1.0,
	"perm_s3_s_beam": 1.5,
	"perm_s4_gorilla_glass": 1.0,
	"perm_s5_ip67": 1.0,
	"perm_s6_curved_display": 1.0,
	"perm_s7_dual_pixel": 1.0,
	"perm_s9_dual_aperture": 1.0,
	"perm_s10_powershare": 1.0,
	"perm_s20_120hz": 1.0,
	"perm_s21_s_pen": 1.5,
	"perm_s22_armor_combo": 1.0,
	"perm_s23_nightography": 0.5,
	"perm_s24_galaxy_ai_drone": 1.5,
	"perm_s25_titanium_shield": 1.0,
	"perm_s26_privacy_display": 1.0,
	"perm_s27_liveevent_unpacked": 1.0
}


static func get_stage_tier(mission_id: String) -> int:
	var idx: int = CampaignCatalog.GENERATION_SEQUENCE.find(mission_id)
	if idx >= 0:
		return idx + 1
	return 1


static func _resolve_perm_ids(perm_ids_override: Variant = null) -> Array[String]:
	var out: Array[String] = []
	if perm_ids_override != null and typeof(perm_ids_override) == TYPE_ARRAY:
		for item: Variant in (perm_ids_override as Array):
			var s: String = str(item)
			if not s.is_empty() and not out.has(s):
				out.append(s)
		return out
	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		var cp: Node = (main_loop as SceneTree).root.get_node_or_null("CampaignProgress")
		if cp != null:
			var raw: Variant = cp.get("unlocked_permanent_upgrades")
			if typeof(raw) == TYPE_ARRAY:
				for item: Variant in (raw as Array):
					var s: String = str(item)
					if not s.is_empty() and not out.has(s):
						out.append(s)
	return out


static func compute_upgrade_power_score(perm_ids: Array[String]) -> float:
	var seen: Dictionary = {}
	var score: float = 0.0
	for pid: String in perm_ids:
		if seen.has(pid):
			continue
		seen[pid] = true
		if POWER_WEIGHTS.has(pid):
			score += float(POWER_WEIGHTS[pid])
	return score


static func get_player_damage_multiplier(mission_id: String, perm_ids_override: Variant = null) -> float:
	var tier: int = get_stage_tier(mission_id)
	if tier <= 5:
		return 1.0
	var t: float = float(tier - 5)
	var p: float = compute_upgrade_power_score(_resolve_perm_ids(perm_ids_override))
	return (1.0 + 0.42 * t + 0.085 * pow(t, 1.85)) * (1.0 + 0.045 * p)


static func get_player_hp_multiplier(mission_id: String, perm_ids_override: Variant = null) -> float:
	var tier: int = get_stage_tier(mission_id)
	if tier <= 5:
		return 1.0
	var t: float = float(tier - 5)
	var p: float = compute_upgrade_power_score(_resolve_perm_ids(perm_ids_override))
	return clampf((1.0 + 0.075 * t) * (1.0 + 0.015 * p), 1.0, 2.60)


static func get_enemy_hp_multiplier(mission_id: String, perm_ids_override: Variant = null) -> float:
	var tier: int = get_stage_tier(mission_id)
	if tier <= 5:
		return 1.0
	var t: float = float(tier - 5)
	var p: float = compute_upgrade_power_score(_resolve_perm_ids(perm_ids_override))
	return (1.0 + 0.36 * t + 0.072 * pow(t, 1.85)) * (1.0 + 0.048 * p)


static func get_boss_hp_multiplier(mission_id: String, perm_ids_override: Variant = null) -> float:
	var tier: int = get_stage_tier(mission_id)
	if tier <= 5:
		return 1.0
	var t: float = float(tier - 5)
	var p: float = compute_upgrade_power_score(_resolve_perm_ids(perm_ids_override))
	return (1.0 + 0.48 * t + 0.095 * pow(t, 1.88)) * (1.0 + 0.055 * p)


static func get_enemy_damage_multiplier(mission_id: String, perm_ids_override: Variant = null) -> float:
	var tier: int = get_stage_tier(mission_id)
	if tier <= 5:
		return 1.0
	var t: float = float(tier - 5)
	var p: float = compute_upgrade_power_score(_resolve_perm_ids(perm_ids_override))
	return clampf((1.0 + 0.24 * t + 0.015 * pow(t, 1.55)) * (1.0 + 0.025 * p), 1.0, 7.50)


static func get_spawn_rate_multiplier(mission_id: String, perm_ids_override: Variant = null) -> float:
	var tier: int = get_stage_tier(mission_id)
	if tier <= 5:
		return 1.0
	var t: float = float(tier - 5)
	var p: float = compute_upgrade_power_score(_resolve_perm_ids(perm_ids_override))
	return clampf((1.0 + 0.065 * t) * (1.0 + 0.035 * p), 1.0, 2.85)


static func get_max_active_cap(
	base_max_active: int,
	diff_spawn_mult: float,
	curse_mult: float,
	mission_id: String,
	perm_ids_override: Variant = null
) -> int:
	var spawn_rate_mult: float = get_spawn_rate_multiplier(mission_id, perm_ids_override)
	var safe_diff: float = maxf(0.25, diff_spawn_mult)
	var safe_curse: float = maxf(0.25, curse_mult)
	return mini(160, ceili(float(maxi(1, base_max_active)) * 1.4 * safe_diff * safe_curse * spawn_rate_mult))


static func get_spawn_interval(
	effective_interval: float,
	diff_spawn_mult: float,
	curse_mult: float,
	mission_id: String,
	perm_ids_override: Variant = null
) -> float:
	var spawn_rate_mult: float = get_spawn_rate_multiplier(mission_id, perm_ids_override)
	var safe_diff: float = maxf(0.25, diff_spawn_mult)
	var safe_curse: float = maxf(0.25, curse_mult)
	return maxf(0.14, (maxf(0.05, effective_interval) / 1.4) / (safe_diff * safe_curse * spawn_rate_mult))
