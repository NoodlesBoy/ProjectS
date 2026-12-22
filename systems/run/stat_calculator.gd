class_name StatCalculator
extends RefCounted

## Deterministic stat calculation pipeline.
## Always recomputes from source (base -> permanent -> run -> temp) so reloads never double-stack.

const DEFAULT_BASE_STATS: Dictionary = {
	"max_hp": 200.0,            # Prototype default (GDD)
	"move_speed": 185.0,        # Prototype default (GDD)
	"armor": 0.0,               # Prototype default (GDD)
	"pickup_radius": 72.0,      # Prototype default (GDD)
	"attack_speed": 1.0,        # Prototype default (GDD)
	"damage_multiplier": 1.0,   # Prototype default (GDD)
	"hp_regen": 0.0,
	"knockback_multiplier": 1.0,
	"cooldown_multiplier": 1.0,
	"arc_bonus_deg": 0.0,
	"range_multiplier": 1.0,
	"extra_strikes": 0,
	"cleave_level": 0,
	"execute_haste_pct": 0.0,
	"camera_zoom_out": 0.0,
	"crit_chance": 0.0,
	"crit_damage_multiplier": 1.3,
	"s_beam_damage_multiplier": 1.0,
	"s_beam_cooldown_multiplier": 1.0,
	"s_beam_arc_bonus_deg": 0.0,
	"s_beam_range_multiplier": 1.0,
	"orbit_chips_level": 0,
	"emp_aura_level": 0,
	"ricochet_beam_level": 0,
	"thermal_core_level": 0,
	"plasma_axe_level": 0,
	"signal_pillar_level": 0,
	"laser_knife_level": 0,
	"arc_lightning_level": 0,
	"gold_gain_multiplier": 1.0,
	"crowbar_damage_multiplier": 1.0,
	"crowbar_range_multiplier": 1.0,
	"xp_gain_multiplier": 1.0,
	"duration_multiplier": 1.0,
	"projectile_speed_multiplier": 1.0,
	"revivals": 0,
	"luck": 1.0,
	"invuln_bonus_sec": 0.0,
	"retaliation_pct": 0.0,
	"curse_multiplier": 1.0,
	"combo_shot_unlocked": 0.0,
	"night_vision": 0.0,
	"titanium_shield": 0.0,
	"epoch_unlocked": 0.0,
	"sam_armor_tier": 1
}


static func _safe_float(dict: Dictionary, key: String, default_val: float = 0.0) -> float:
	if not dict.has(key):
		return default_val
	var raw: Variant = dict.get(key, default_val)
	if typeof(raw) != TYPE_INT and typeof(raw) != TYPE_FLOAT:
		return default_val
	var f: float = float(raw)
	if is_nan(f) or not is_finite(f):
		return default_val
	return f


static func compute(
	base_stats: Dictionary,
	perm_mods: Dictionary,
	run_mods: Dictionary,
	temp_mods: Dictionary = {}
) -> Dictionary:
	var b: Dictionary = DEFAULT_BASE_STATS.duplicate(true)
	for k: String in DEFAULT_BASE_STATS.keys():
		if base_stats.has(k):
			b[k] = _safe_float(base_stats, k, float(DEFAULT_BASE_STATS[k]))

	var layers: Array[Dictionary] = [perm_mods, run_mods, temp_mods]

	var max_hp_flat: float = 0.0
	var max_hp_pct: float = 0.0
	var move_speed_flat: float = 0.0
	var move_speed_pct: float = 0.0
	var armor_flat: float = 0.0
	var pickup_radius_flat: float = 0.0
	var pickup_radius_pct: float = 0.0
	var attack_speed_pct: float = 0.0
	var damage_pct: float = 0.0
	var knockback_pct: float = 0.0
	var cooldown_reduction_pct: float = 0.0
	var arc_deg_flat: float = 0.0
	var range_pct: float = 0.0
	var hp_regen_flat: float = 0.0
	var extra_strikes: int = int(round(clampf(_safe_float(b, "extra_strikes", 0.0), -1000.0, 1000.0)))
	var cleave_level: int = int(round(clampf(_safe_float(b, "cleave_level", 0.0), -1000.0, 1000.0)))
	var execute_haste_pct: float = _safe_float(b, "execute_haste_pct", 0.0)
	var camera_zoom_out: float = _safe_float(b, "camera_zoom_out", 0.0)
	var crit_chance_pct: float = 0.0
	var crit_damage_pct: float = 0.0
	var s_beam_damage_pct: float = 0.0
	var s_beam_cooldown_reduction_pct: float = 0.0
	var s_beam_arc_deg_flat: float = 0.0
	var s_beam_range_pct: float = 0.0
	var orbit_chips_level: int = int(round(clampf(_safe_float(b, "orbit_chips_level", 0.0), 0.0, 10.0)))
	var emp_aura_level: int = int(round(clampf(_safe_float(b, "emp_aura_level", 0.0), 0.0, 10.0)))
	var ricochet_beam_level: int = int(round(clampf(_safe_float(b, "ricochet_beam_level", 0.0), 0.0, 10.0)))
	var thermal_core_level: int = int(round(clampf(_safe_float(b, "thermal_core_level", 0.0), 0.0, 10.0)))
	var plasma_axe_level: int = int(round(clampf(_safe_float(b, "plasma_axe_level", 0.0), 0.0, 10.0)))
	var signal_pillar_level: int = int(round(clampf(_safe_float(b, "signal_pillar_level", 0.0), 0.0, 10.0)))
	var laser_knife_level: int = int(round(clampf(_safe_float(b, "laser_knife_level", 0.0), 0.0, 10.0)))
	var arc_lightning_level: int = int(round(clampf(_safe_float(b, "arc_lightning_level", 0.0), 0.0, 10.0)))
	var gold_gain_pct: float = 0.0
	var crowbar_damage_pct: float = 0.0
	var crowbar_range_pct: float = 0.0
	var xp_gain_pct: float = 0.0
	var duration_pct: float = 0.0
	var projectile_speed_pct: float = 0.0
	var revivals_acc: int = int(round(clampf(_safe_float(b, "revivals", 0.0), 0.0, 5.0)))
	var luck_pct: float = 0.0
	var invuln_bonus_sec_acc: float = _safe_float(b, "invuln_bonus_sec", 0.0)
	var retaliation_pct_acc: float = _safe_float(b, "retaliation_pct", 0.0)
	var curse_pct: float = 0.0
	var combo_shot_unlocked: float = _safe_float(b, "combo_shot_unlocked", 0.0)
	var night_vision: float = _safe_float(b, "night_vision", 0.0)
	var titanium_shield: float = _safe_float(b, "titanium_shield", 0.0)
	var epoch_unlocked: float = _safe_float(b, "epoch_unlocked", 0.0)
	var sam_armor_tier: int = clampi(int(round(_safe_float(b, "sam_armor_tier", 1.0))), 1, 3)

	for layer: Dictionary in layers:
		if layer.is_empty():
			continue
		max_hp_flat += _safe_float(layer, "max_hp_flat", 0.0)
		max_hp_pct += _safe_float(layer, "max_hp_pct", 0.0)
		move_speed_flat += _safe_float(layer, "move_speed_flat", 0.0)
		move_speed_pct += _safe_float(layer, "move_speed_pct", 0.0)
		armor_flat += _safe_float(layer, "armor_flat", 0.0)
		pickup_radius_flat += _safe_float(layer, "pickup_radius_flat", 0.0)
		pickup_radius_pct += _safe_float(layer, "pickup_radius_pct", 0.0)
		attack_speed_pct += _safe_float(layer, "attack_speed_pct", 0.0)
		damage_pct += _safe_float(layer, "damage_pct", 0.0)
		knockback_pct += _safe_float(layer, "knockback_pct", 0.0)
		cooldown_reduction_pct += _safe_float(layer, "cooldown_reduction_pct", 0.0)
		arc_deg_flat += _safe_float(layer, "arc_deg_flat", 0.0)
		range_pct += _safe_float(layer, "range_pct", 0.0)
		hp_regen_flat += _safe_float(layer, "hp_regen_flat", 0.0)
		extra_strikes += int(round(clampf(_safe_float(layer, "extra_strikes", 0.0), -1000.0, 1000.0)))
		cleave_level += int(round(clampf(_safe_float(layer, "cleave_level", 0.0), -1000.0, 1000.0)))
		execute_haste_pct += _safe_float(layer, "execute_haste_pct", 0.0)
		camera_zoom_out += _safe_float(layer, "camera_zoom_out", 0.0)
		crit_chance_pct += _safe_float(layer, "crit_chance_pct", 0.0)
		crit_damage_pct += _safe_float(layer, "crit_damage_pct", 0.0)
		s_beam_damage_pct += _safe_float(layer, "s_beam_damage_pct", 0.0)
		s_beam_cooldown_reduction_pct += _safe_float(layer, "s_beam_cooldown_reduction_pct", 0.0)
		s_beam_arc_deg_flat += _safe_float(layer, "s_beam_arc_deg_flat", 0.0)
		s_beam_range_pct += _safe_float(layer, "s_beam_range_pct", 0.0)
		orbit_chips_level += int(round(clampf(_safe_float(layer, "orbit_chips_level", 0.0), 0.0, 10.0)))
		emp_aura_level += int(round(clampf(_safe_float(layer, "emp_aura_level", 0.0), 0.0, 10.0)))
		ricochet_beam_level += int(round(clampf(_safe_float(layer, "ricochet_beam_level", 0.0), 0.0, 10.0)))
		thermal_core_level += int(round(clampf(_safe_float(layer, "thermal_core_level", 0.0), 0.0, 10.0)))
		plasma_axe_level += int(round(clampf(_safe_float(layer, "plasma_axe_level", 0.0), 0.0, 10.0)))
		signal_pillar_level += int(round(clampf(_safe_float(layer, "signal_pillar_level", 0.0), 0.0, 10.0)))
		laser_knife_level += int(round(clampf(_safe_float(layer, "laser_knife_level", 0.0), 0.0, 10.0)))
		arc_lightning_level += int(round(clampf(_safe_float(layer, "arc_lightning_level", 0.0), 0.0, 10.0)))
		gold_gain_pct += _safe_float(layer, "gold_gain_pct", 0.0)
		crowbar_damage_pct += _safe_float(layer, "crowbar_damage_pct", 0.0)
		crowbar_range_pct += _safe_float(layer, "crowbar_range_pct", 0.0)
		xp_gain_pct += _safe_float(layer, "xp_gain_pct", 0.0)
		duration_pct += _safe_float(layer, "duration_pct", 0.0)
		projectile_speed_pct += _safe_float(layer, "projectile_speed_pct", 0.0)
		revivals_acc += int(round(clampf(_safe_float(layer, "revivals", 0.0), -5.0, 5.0)))
		luck_pct += _safe_float(layer, "luck_pct", 0.0)
		invuln_bonus_sec_acc += _safe_float(layer, "invuln_bonus_sec", 0.0)
		retaliation_pct_acc += _safe_float(layer, "retaliation_pct", 0.0)
		curse_pct += _safe_float(layer, "curse_pct", 0.0)
		combo_shot_unlocked = maxf(combo_shot_unlocked, _safe_float(layer, "combo_shot_unlocked", 0.0))
		night_vision = maxf(night_vision, _safe_float(layer, "night_vision", 0.0))
		titanium_shield = maxf(titanium_shield, _safe_float(layer, "titanium_shield", 0.0))
		epoch_unlocked = maxf(epoch_unlocked, _safe_float(layer, "epoch_unlocked", 0.0))
		var layer_tier: int = int(round(_safe_float(layer, "sam_armor_tier", 0.0)))
		if layer_tier > sam_armor_tier:
			sam_armor_tier = clampi(layer_tier, 1, 3)

	var base_max_hp: float = _safe_float(b, "max_hp", 200.0)
	var base_move_speed: float = _safe_float(b, "move_speed", 185.0)
	var base_armor: float = _safe_float(b, "armor", 0.0)
	var base_pickup_radius: float = _safe_float(b, "pickup_radius", 72.0)
	var base_attack_speed: float = _safe_float(b, "attack_speed", 1.0)
	var base_damage_mult: float = _safe_float(b, "damage_multiplier", 1.0)
	var base_knockback_mult: float = _safe_float(b, "knockback_multiplier", 1.0)
	var base_cooldown_mult: float = _safe_float(b, "cooldown_multiplier", 1.0)
	var base_arc_bonus: float = _safe_float(b, "arc_bonus_deg", 0.0)
	var base_range_mult: float = _safe_float(b, "range_multiplier", 1.0)
	var base_hp_regen: float = _safe_float(b, "hp_regen", 0.0)

	var final_max_hp: float = maxf(20.0, (base_max_hp + max_hp_flat) * (1.0 + max_hp_pct))
	if is_nan(final_max_hp) or not is_finite(final_max_hp):
		final_max_hp = maxf(20.0, base_max_hp)
	var final_move_speed: float = clampf((base_move_speed + move_speed_flat) * (1.0 + move_speed_pct), 60.0, 520.0)
	var final_armor: float = maxf(0.0, base_armor + armor_flat)
	if is_nan(final_armor) or not is_finite(final_armor):
		final_armor = maxf(0.0, base_armor)
	var final_pickup_radius: float = clampf((base_pickup_radius + pickup_radius_flat) * (1.0 + pickup_radius_pct), 32.0, 420.0)
	var final_attack_speed: float = clampf(base_attack_speed * (1.0 + attack_speed_pct), 0.25, 4.0)
	var final_damage_mult: float = maxf(0.1, base_damage_mult * (1.0 + damage_pct))
	if is_nan(final_damage_mult) or not is_finite(final_damage_mult):
		final_damage_mult = maxf(0.1, base_damage_mult)
	var final_knockback_mult: float = clampf(base_knockback_mult * (1.0 + knockback_pct), 0.2, 4.0)
	var cdr_clamped: float = clampf(cooldown_reduction_pct, -0.5, 0.65)
	var final_cooldown_mult: float = clampf(base_cooldown_mult * (1.0 - cdr_clamped) / final_attack_speed, 0.28, 2.5)
	var final_arc_bonus: float = clampf(base_arc_bonus + arc_deg_flat, 0.0, 245.0)
	var final_range_mult: float = clampf(base_range_mult * (1.0 + range_pct), 0.5, 2.5)
	var final_hp_regen: float = maxf(0.0, base_hp_regen + hp_regen_flat)
	if is_nan(final_hp_regen) or not is_finite(final_hp_regen):
		final_hp_regen = maxf(0.0, base_hp_regen)
	var base_crit_chance: float = _safe_float(b, "crit_chance", 0.0)
	var final_crit_chance: float = clampf(base_crit_chance + crit_chance_pct, 0.0, 0.20)
	var base_crit_damage_mult: float = _safe_float(b, "crit_damage_multiplier", 1.3)
	var final_crit_damage_mult: float = maxf(1.0, base_crit_damage_mult + crit_damage_pct)
	if is_nan(final_crit_damage_mult) or not is_finite(final_crit_damage_mult):
		final_crit_damage_mult = maxf(1.0, base_crit_damage_mult)

	var base_s_beam_dmg_mult: float = _safe_float(b, "s_beam_damage_multiplier", 1.0)
	var final_s_beam_dmg_mult: float = maxf(0.1, base_s_beam_dmg_mult * (1.0 + s_beam_damage_pct))
	if is_nan(final_s_beam_dmg_mult) or not is_finite(final_s_beam_dmg_mult):
		final_s_beam_dmg_mult = maxf(0.1, base_s_beam_dmg_mult)
	var base_s_beam_cd_mult: float = _safe_float(b, "s_beam_cooldown_multiplier", 1.0)
	var s_beam_cdr_clamped: float = clampf(s_beam_cooldown_reduction_pct, -0.5, 0.65)
	var final_s_beam_cd_mult: float = clampf(base_s_beam_cd_mult * (1.0 - s_beam_cdr_clamped), 0.28, 2.5)
	var base_s_beam_arc_bonus: float = _safe_float(b, "s_beam_arc_bonus_deg", 0.0)
	var final_s_beam_arc_bonus: float = clampf(base_s_beam_arc_bonus + s_beam_arc_deg_flat, 0.0, 225.0)
	var base_s_beam_range_mult: float = _safe_float(b, "s_beam_range_multiplier", 1.0)
	var final_s_beam_range_mult: float = clampf(base_s_beam_range_mult * (1.0 + s_beam_range_pct), 0.5, 2.5)

	var base_xp_gain: float = _safe_float(b, "xp_gain_multiplier", 1.0)
	var final_xp_gain: float = clampf(base_xp_gain * (1.0 + xp_gain_pct), 0.25, 3.0)
	if is_nan(final_xp_gain) or not is_finite(final_xp_gain):
		final_xp_gain = clampf(base_xp_gain, 0.25, 3.0)
	var base_duration: float = _safe_float(b, "duration_multiplier", 1.0)
	var final_duration: float = clampf(base_duration * (1.0 + duration_pct), 0.4, 2.5)
	if is_nan(final_duration) or not is_finite(final_duration):
		final_duration = clampf(base_duration, 0.4, 2.5)
	var base_proj_speed: float = _safe_float(b, "projectile_speed_multiplier", 1.0)
	var final_proj_speed: float = clampf(base_proj_speed * (1.0 + projectile_speed_pct), 0.5, 2.5)
	if is_nan(final_proj_speed) or not is_finite(final_proj_speed):
		final_proj_speed = clampf(base_proj_speed, 0.5, 2.5)
	var base_luck: float = _safe_float(b, "luck", 1.0)
	var final_luck: float = clampf(base_luck * (1.0 + luck_pct), 0.25, 3.0)
	if is_nan(final_luck) or not is_finite(final_luck):
		final_luck = clampf(base_luck, 0.25, 3.0)
	var final_invuln_bonus: float = clampf(invuln_bonus_sec_acc, 0.0, 1.0)
	if is_nan(final_invuln_bonus) or not is_finite(final_invuln_bonus):
		final_invuln_bonus = 0.0
	var final_retaliation: float = clampf(retaliation_pct_acc, 0.0, 5.0)
	if is_nan(final_retaliation) or not is_finite(final_retaliation):
		final_retaliation = 0.0
	var base_curse: float = _safe_float(b, "curse_multiplier", 1.0)
	var final_curse: float = clampf(base_curse * (1.0 + curse_pct), 0.5, 2.5)
	if is_nan(final_curse) or not is_finite(final_curse):
		final_curse = clampf(base_curse, 0.5, 2.5)

	return {
		"max_hp": final_max_hp,
		"move_speed": final_move_speed,
		"armor": final_armor,
		"pickup_radius": final_pickup_radius,
		"attack_speed": final_attack_speed,
		"damage_multiplier": final_damage_mult,
		"knockback_multiplier": final_knockback_mult,
		"cooldown_multiplier": final_cooldown_mult,
		"arc_bonus_deg": final_arc_bonus,
		"range_multiplier": final_range_mult,
		"hp_regen": final_hp_regen,
		"extra_strikes": clampi(extra_strikes, 0, 3),
		"cleave_level": clampi(cleave_level, 0, 5),
		"execute_haste_pct": clampf(execute_haste_pct, 0.0, 1.5),
		"camera_zoom_out": clampf(camera_zoom_out, 0.0, 0.35),
		"crit_chance": final_crit_chance,
		"crit_damage_multiplier": final_crit_damage_mult,
		"s_beam_damage_multiplier": final_s_beam_dmg_mult,
		"s_beam_cooldown_multiplier": final_s_beam_cd_mult,
		"s_beam_arc_bonus_deg": final_s_beam_arc_bonus,
		"s_beam_range_multiplier": final_s_beam_range_mult,
		"plasma_axe_level": clampi(plasma_axe_level, 0, 5),
		"signal_pillar_level": clampi(signal_pillar_level, 0, 5),
		"laser_knife_level": clampi(laser_knife_level, 0, 5),
		"arc_lightning_level": clampi(arc_lightning_level, 0, 5),
		"gold_gain_multiplier": clampf(_safe_float(b, "gold_gain_multiplier", 1.0) * (1.0 + gold_gain_pct), 0.5, 4.0),
		"crowbar_damage_multiplier": clampf(_safe_float(b, "crowbar_damage_multiplier", 1.0) * (1.0 + crowbar_damage_pct), 0.5, 4.0),
		"crowbar_range_multiplier": clampf(_safe_float(b, "crowbar_range_multiplier", 1.0) * (1.0 + crowbar_range_pct), 0.5, 2.5),
		"orbit_chips_level": clampi(orbit_chips_level, 0, 5),
		"emp_aura_level": clampi(emp_aura_level, 0, 5),
		"ricochet_beam_level": clampi(ricochet_beam_level, 0, 5),
		"thermal_core_level": clampi(thermal_core_level, 0, 5),
		"xp_gain_multiplier": final_xp_gain,
		"duration_multiplier": final_duration,
		"projectile_speed_multiplier": final_proj_speed,
		"revivals": clampi(revivals_acc, 0, 5),
		"luck": final_luck,
		"invuln_bonus_sec": final_invuln_bonus,
		"retaliation_pct": final_retaliation,
		"curse_multiplier": final_curse,
		"combo_shot_unlocked": clampf(combo_shot_unlocked, 0.0, 1.0),
		"night_vision": clampf(night_vision, 0.0, 1.0),
		"titanium_shield": clampf(titanium_shield, 0.0, 1.0),
		"epoch_unlocked": clampf(epoch_unlocked, 0.0, 1.0),
		"sam_armor_tier": clampi(sam_armor_tier, 1, 3)
	}
