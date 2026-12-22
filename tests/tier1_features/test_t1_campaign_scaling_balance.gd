extends TestBase

## Milestone M6 — Tier 1 Scaling & Late-Game Balance Verification:
## - CampaignScaler returns exact 1.0 for S1..S5 regardless of permanent upgrades.
## - Multipliers increase monotonically across S6..S27 (stage_tier 6..18) and across
##   accumulated permanent upgrades (including perm_s23_nightography +0.5 weight).
## - EnemyBase._campaign_hp_mult survives apply_curse_multiplier() & resets on activate/deactivate/setup.
## - Late-game S27 TTK simulation stays balanced (neither 1-hit trivial nor extreme sponge).


func test_campaign_scaler_s1_to_s5_exact_one_and_stage_tiers() -> void:
	var all_perms: Array[String] = []
	for gen: GenerationData in CampaignCatalog.get_generations():
		if not gen.permanent_upgrade_id.is_empty():
			all_perms.append(gen.permanent_upgrade_id)

	var expected_tiers := {
		"s1": 1, "s2": 2, "s3": 3, "s4": 4, "s5": 5, "s6": 6, "s7": 7, "s8": 8, "s9": 9, "s10": 10,
		"s20": 11, "s21": 12, "s22": 13, "s23": 14, "s24": 15, "s25": 16, "s26": 17, "s27": 18
	}
	for sid: String in expected_tiers.keys():
		assert_eq(CampaignScaler.get_stage_tier(sid), int(expected_tiers[sid]))

	for early_id: String in ["s1", "s2", "s3", "s4", "s5"]:
		assert_almost_eq(CampaignScaler.get_player_damage_multiplier(early_id, all_perms), 1.0, 0.0001)
		assert_almost_eq(CampaignScaler.get_player_hp_multiplier(early_id, all_perms), 1.0, 0.0001)
		assert_almost_eq(CampaignScaler.get_enemy_hp_multiplier(early_id, all_perms), 1.0, 0.0001)
		assert_almost_eq(CampaignScaler.get_boss_hp_multiplier(early_id, all_perms), 1.0, 0.0001)
		assert_almost_eq(CampaignScaler.get_enemy_damage_multiplier(early_id, all_perms), 1.0, 0.0001)
		assert_almost_eq(CampaignScaler.get_spawn_rate_multiplier(early_id, all_perms), 1.0, 0.0001)


func test_campaign_scaler_monotonic_across_stages_and_upgrades() -> void:
	var mid_perms: Array[String] = ["perm_s2_slim_design", "perm_s3_s_beam", "perm_s6_curved_display", "perm_s10_powershare"]
	var late_stages: Array[String] = ["s6", "s7", "s8", "s9", "s10", "s20", "s21", "s22", "s23", "s24", "s25", "s26", "s27"]

	var prev_pdmg: float = 1.0
	var prev_php: float = 1.0
	var prev_ehp: float = 1.0
	var prev_bhp: float = 1.0
	var prev_dmg: float = 1.0
	var prev_spw: float = 1.0
	for sid: String in late_stages:
		var pdmg: float = CampaignScaler.get_player_damage_multiplier(sid, mid_perms)
		var php: float = CampaignScaler.get_player_hp_multiplier(sid, mid_perms)
		var ehp: float = CampaignScaler.get_enemy_hp_multiplier(sid, mid_perms)
		var bhp: float = CampaignScaler.get_boss_hp_multiplier(sid, mid_perms)
		var dmg: float = CampaignScaler.get_enemy_damage_multiplier(sid, mid_perms)
		var spw: float = CampaignScaler.get_spawn_rate_multiplier(sid, mid_perms)
		assert_gt(pdmg, prev_pdmg, "player_dmg_mult must increase strictly at %s" % sid)
		assert_gte(php, prev_php, "player_hp_mult must increase monotonically at %s" % sid)
		assert_gt(ehp, prev_ehp, "enemy_hp_mult must increase strictly at %s" % sid)
		assert_gt(bhp, prev_bhp, "boss_hp_mult must increase strictly at %s" % sid)
		assert_gt(dmg, prev_dmg, "enemy_dmg_mult must increase strictly at %s" % sid)
		assert_gte(spw, prev_spw, "spawn_rate_mult must increase monotonically at %s" % sid)
		prev_pdmg = pdmg
		prev_php = php
		prev_ehp = ehp
		prev_bhp = bhp
		prev_dmg = dmg
		prev_spw = spw

	# Monotonic across accumulated permanent upgrades (including perm_s23_nightography = +0.5)
	var accum: Array[String] = []
	var prev_score: float = 0.0
	var prev_s27_hp: float = CampaignScaler.get_enemy_hp_multiplier("s27", accum)
	var prev_s27_boss: float = CampaignScaler.get_boss_hp_multiplier("s27", accum)
	for gen: GenerationData in CampaignCatalog.get_generations():
		if gen.permanent_upgrade_id.is_empty() or gen.permanent_upgrade_id == "perm_s1_super_amoled":
			continue
		accum.append(gen.permanent_upgrade_id)
		var score: float = CampaignScaler.compute_upgrade_power_score(accum)
		var hp_m: float = CampaignScaler.get_enemy_hp_multiplier("s27", accum)
		var boss_m: float = CampaignScaler.get_boss_hp_multiplier("s27", accum)
		if CampaignScaler.POWER_WEIGHTS.has(gen.permanent_upgrade_id):
			assert_gt(score, prev_score, "Power score must increase on adding %s" % gen.permanent_upgrade_id)
			assert_gt(hp_m, prev_s27_hp, "S27 enemy_hp_mult must increase on adding %s" % gen.permanent_upgrade_id)
			assert_gt(boss_m, prev_s27_boss, "S27 boss_hp_mult must increase on adding %s" % gen.permanent_upgrade_id)
		else:
			# Utility-only upgrades (e.g., perm_s8_infinity_display FOV) preserve monotonic >=
			assert_gte(score, prev_score)
			assert_gte(hp_m, prev_s27_hp)
			assert_gte(boss_m, prev_s27_boss)
		prev_score = score
		prev_s27_hp = hp_m
		prev_s27_boss = boss_m

	# Verify exact perm_s23_nightography weight (+0.5)
	assert_almost_eq(CampaignScaler.compute_upgrade_power_score(["perm_s23_nightography"]), 0.5, 0.001)
	assert_almost_eq(CampaignScaler.compute_upgrade_power_score(["perm_s3_s_beam", "perm_s23_nightography"]), 2.0, 0.001)


func test_enemy_base_campaign_hp_mult_survives_curse_and_resets_cleanly() -> void:
	var enemy := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	assert_not_null(enemy)
	var data := CampaignCatalog.get_enemy("enemy_ip_sentinel")
	assert_not_null(data)
	enemy.setup(data, null)

	enemy.apply_campaign_multipliers(4.5, 1.4)
	assert_almost_eq(enemy.max_hp, data.max_hp * 4.5, 0.01)

	enemy.apply_curse_multiplier(1.5)
	assert_almost_eq(float(enemy.get("_campaign_hp_mult")), 4.5, 0.001, "Curse must NOT clobber _campaign_hp_mult")
	assert_almost_eq(enemy.max_hp, data.max_hp * 1.5 * 4.5, 0.01)

	enemy.deactivate()
	assert_almost_eq(float(enemy.get("_campaign_hp_mult")), 1.0, 0.001, "deactivate() must reset _campaign_hp_mult")
	assert_almost_eq(float(enemy.get("_campaign_dmg_mult")), 1.0, 0.001, "deactivate() must reset _campaign_dmg_mult")

	enemy.activate()
	assert_almost_eq(float(enemy.get("_campaign_hp_mult")), 1.0, 0.001, "activate() must reset _campaign_hp_mult")
	enemy.setup(data, null)
	assert_almost_eq(float(enemy.get("_campaign_hp_mult")), 1.0, 0.001, "setup() must reset _campaign_hp_mult")
	assert_almost_eq(enemy.max_hp, data.max_hp, 0.01)


func test_s27_late_game_ttk_simulation_balanced() -> void:
	var all_perms: Array[String] = []
	var perm_mods: Dictionary = {}
	for gen: GenerationData in CampaignCatalog.get_generations():
		if gen.permanent_upgrade_id.is_empty():
			continue
		all_perms.append(gen.permanent_upgrade_id)
		var u: PermanentUpgradeData = CampaignCatalog.get_permanent_upgrade(gen.permanent_upgrade_id)
		if u != null:
			for k: String in u.stat_modifiers.keys():
				perm_mods[k] = float(perm_mods.get(k, 0.0)) + float(u.stat_modifiers[k])

	# Realistic endgame S27 6-weapon-slot run build (4 story weapons + 2 TechArsenal + weapon/stat run upgrades)
	var run_levels := {
		"upg_crowbar_force": 5,
		"upg_crowbar_tempo": 5,
		"upg_crowbar_mastery": 1,
		"upg_s_beam_surge": 5,
		"upg_s_beam_mastery": 1,
		"upg_overvolt_core": 5,
		"upg_crit_strike": 5,
		"upg_capacitor_bank": 2,
		"upg_arc_lightning": 5,
		"upg_plasma_axe": 5
	}
	var stats: Dictionary = StatCalculator.compute(run_levels, perm_mods, {})
	var stage_dmg_scale: float = CampaignScaler.get_player_damage_multiplier("s27", all_perms)
	var stage_hp_scale: float = CampaignScaler.get_player_hp_multiplier("s27", all_perms)
	var dmg_mult: float = float(stats["damage_multiplier"]) * stage_dmg_scale
	var cd_mult: float = float(stats["cooldown_multiplier"])
	var crit_chance: float = float(stats["crit_chance"])
	var crit_mult: float = float(stats["crit_damage_multiplier"])
	var crit_ev: float = 1.0 + crit_chance * (crit_mult - 1.0)
	var strikes: float = 1.0 + float(stats.get("extra_strikes", 0))

	# Verify S27 individual weapon hits display exciting 4-digit numbers (>= 1,000)
	var s_beam_w: WeaponData = CampaignCatalog.get_weapon("weapon_s_beam")
	var sample_s_beam_hit: float = s_beam_w.base_damage * dmg_mult
	assert_gte(sample_s_beam_hit, 1000.0, "S27 weapon hits should display juicy 4-digit numbers (got %.1f)" % sample_s_beam_hit)

	# Combined single-target DPS from 4 story weapons (with S-Pen 4th-shot finisher + S22 3-shot combo fan)
	# + 2 TechArsenal weapons (Arc Lightning + Plasma Axe) + upgraded FAlly + LV3 NeoAlly
	var total_dps: float = 0.0
	for wid: String in ["weapon_crowbar", "weapon_s_beam", "weapon_s_pen", "weapon_galaxy_ai_drone"]:
		var w: WeaponData = CampaignCatalog.get_weapon(wid)
		assert_not_null(w)
		var eff_cd: float = maxf(0.16, w.cooldown * cd_mult)
		var w_dps: float = (w.base_damage * dmg_mult * crit_ev * strikes) / eff_cd
		if wid == "weapon_s_pen":
			w_dps *= 1.65 # Accounts for 4th-shot telekinetic finisher + S22 3-shot combo fan
		total_dps += w_dps
	total_dps += (38.0 * dmg_mult * crit_ev) / maxf(0.4, 1.35 * cd_mult) # Arc Lightning lv5
	total_dps += (44.0 * dmg_mult * crit_ev) / maxf(0.4, 1.45 * cd_mult) # Plasma Axe lv5
	total_dps += (34.0 * stage_dmg_scale * 2.0 / 0.36) # Upgraded FAlly twin sonic bolts
	total_dps += (46.0 * stage_dmg_scale / 0.65)       # NeoAlly power_level=3 S-Pen slashes

	# S27 standard enemy (enemy_ip_sentinel): snappy non-sponge kill time AND dangerous contact damage!
	var mob_data: EnemyData = CampaignCatalog.get_enemy("enemy_ip_sentinel")
	var mob_hp: float = mob_data.max_hp * CampaignScaler.get_enemy_hp_multiplier("s27", all_perms)
	var mob_ttk: float = mob_hp / total_dps
	assert_gte(mob_ttk, 0.08, "S27 mobs must not be 1-frame trivial (TTK=%.2fs)" % mob_ttk)
	assert_lte(mob_ttk, 2.0, "S27 mobs must NOT feel spongey (TTK=%.2fs)" % mob_ttk)

	var mob_raw_dmg: float = mob_data.contact_damage * CampaignScaler.get_enemy_damage_multiplier("s27", all_perms)
	var sam_armor: float = float(stats.get("armor", 0.0))
	var sam_s27_hp: float = float(stats.get("max_hp", 200.0)) * stage_hp_scale
	var post_armor_mob_dmg: float = maxf(1.0, mob_raw_dmg - sam_armor)
	var hits_to_kill_sam: float = sam_s27_hp / post_armor_mob_dmg
	assert_gte(post_armor_mob_dmg, 80.0, "S27 enemy hits must meaningfully cut through Sam's armor (got %.1f)" % post_armor_mob_dmg)
	assert_lte(hits_to_kill_sam, 12.0, "S27 enemies must pose real lethal threat (hits_to_kill=%.1f)" % hits_to_kill_sam)
	assert_gte(hits_to_kill_sam, 3.0, "S27 mobs must not unfairly 1-shot Sam (hits_to_kill=%.1f)" % hits_to_kill_sam)

	var boss_base_hp: float = 3600.0
	var boss_hp: float = boss_base_hp * CampaignScaler.get_boss_hp_multiplier("s27", all_perms)
	var boss_ttk: float = boss_hp / (total_dps * 1.15) # With Galaxy AI Drone +15% vulnerability mark
	assert_gte(boss_ttk, 5.0, "S27 finale boss must not melt instantaneously (TTK=%.2fs)" % boss_ttk)
	assert_lte(boss_ttk, 40.0, "S27 finale boss must not become a tedious sponge (TTK=%.2fs)" % boss_ttk)

	# Verify DamageNumber thousands formatting
	var dn_script: GDScript = load("res://combat/effects/damage_number.gd") as GDScript
	assert_eq(str(dn_script.call("format_damage_amount", 45)), "45")
	assert_eq(str(dn_script.call("format_damage_amount", 1857)), "1,857")
	assert_eq(str(dn_script.call("format_damage_amount", 125400)), "125.4K")
