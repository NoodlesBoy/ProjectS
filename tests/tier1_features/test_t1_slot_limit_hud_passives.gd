extends TestBase

## Comprehensive tests for:
## - R1: 6-Weapon / 6-Passive independent slot limits & RunUpgradeData categorization
## - R3: GameHUD +20% icon slot size (31x31), 6/12 grid layout, and x1/x2/x3... level badges
## - All 13 Tier 1-3 passive skills (data, StatCalculator, RunState, TechArsenal, CrowbarWeapon, SamPlayer, EnemyBase, MissionControllerBase)


func _spawn_sam_with_run_state(seed_val: int = 901) -> Array:
	var rs := RunState.new()
	rs.reset_for_mission("s1", seed_val)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	assert_not_null(sam)
	sam.global_position = Vector2.ZERO
	sam.setup(rs, Vector2(1024.0, 720.0))
	return [sam, rs]


func _spawn_enemy(enemy_id: String, pos: Vector2, target: Node2D) -> EnemyBase:
	var data := CampaignCatalog.get_enemy(enemy_id)
	assert_not_null(data)
	var enemy := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	assert_not_null(enemy)
	enemy.global_position = pos
	enemy.setup(data, target)
	return enemy


# ==============================================================================
# R1: 6-Weapon / 6-Passive Slot Limits & Catalog Verification
# ==============================================================================

func test_r1_catalog_has_all_29_upgrades_with_valid_categories_and_no_vs_terms() -> void:
	var upgrades: Array[RunUpgradeData] = CampaignCatalog.get_run_upgrades()
	assert_eq(upgrades.size(), 37, "Catalog must register 29 existing + 8 Batch 1 upgrades = 37 run upgrades")

	var weapon_ids: Array[String] = []
	var passive_ids: Array[String] = []
	var forbidden: Array[String] = ["king_bible", "garlic", "santa_water", "vampire_survivors", "poncle"]

	for u: RunUpgradeData in upgrades:
		assert_true(
			u.category in ["weapon", "offense", "defense", "utility"],
			"Upgrade '%s' has invalid category '%s'" % [u.id, u.category]
		)
		if u.category == "weapon":
			weapon_ids.append(u.id)
		else:
			passive_ids.append(u.id)

		var raw_blob: String = ("%s %s %s %s" % [u.id, u.name, u.description_template, u.icon_path]).to_lower()
		for term: String in forbidden:
			assert_false(raw_blob.contains(term), "Forbidden term '%s' in upgrade '%s'" % [term, u.id])

	assert_eq(weapon_ids.size(), 10, "Exactly 10 weapon-category upgrades (8 TechArsenal + 2 starter masteries)")
	for wid: String in [
		"upg_orbit_chips", "upg_emp_aura", "upg_ricochet_beam", "upg_thermal_core",
		"upg_plasma_axe", "upg_signal_pillar", "upg_laser_knife", "upg_arc_lightning",
		"upg_crowbar_mastery", "upg_s_beam_mastery"
	]:
		assert_true(weapon_ids.has(wid), "Expected weapon category on %s" % wid)

	assert_eq(passive_ids.size(), 27, "25 existing passives + 2 Batch 1 passives = 27 passive entries")
	for pid: String in [
		"upg_crit_strike", "upg_crowbar_force", "upg_crowbar_tempo", "upg_crowbar_arc",
		"upg_crowbar_double", "upg_s_beam_surge", "upg_s_beam_arc",
		"upg_neural_overclock", "upg_capacitor_bank", "upg_accelerator_rail", "upg_graphene_cell",
		"upg_hyperthread_bus", "upg_vapor_chamber", "upg_wideband_emitter", "upg_overvolt_core",
		"upg_backup_firmware", "upg_quantum_rng", "upg_phase_buffer", "upg_reactive_plating",
		"upg_signal_beacon"
	]:
		assert_true(passive_ids.has(pid), "Expected non-weapon passive category on %s" % pid)


func test_r1_six_passive_slot_cap_excludes_unowned_and_keeps_owned_eligible() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 902)
	var rng := RandomNumberGenerator.new()
	rng.seed = 902

	var six_passives: Array[String] = [
		"upg_armor_plate",
		"upg_emergency_repair",
		"upg_magnet_coil",
		"upg_crit_strike",
		"upg_neural_overclock",
		"upg_capacitor_bank"
	]
	for pid: String in six_passives:
		rs.apply_run_upgrade(pid)
	assert_eq(rs.get_passive_slot_count(), 6)
	assert_eq(rs.get_weapon_slot_count(), 1, "Starter weapon_crowbar occupies 1 weapon slot")

	# Attempt to apply a 7th unowned passive directly -> must be blocked
	rs.apply_run_upgrade("upg_overvolt_core")
	assert_eq(rs.get_upgrade_level("upg_overvolt_core"), 0, "apply_run_upgrade must reject 7th unowned passive")
	assert_eq(rs.get_passive_slot_count(), 6)

	var choices: Array[RunUpgradeData] = rs.get_valid_upgrade_choices(50, rng)
	var choice_ids: Array[String] = []
	for c: RunUpgradeData in choices:
		choice_ids.append(c.id)

	# All 6 owned passives (< max_level) remain eligible
	for pid: String in six_passives:
		assert_true(choice_ids.has(pid), "Owned passive '%s' below max_level must stay eligible" % pid)

	# Unowned passives must be excluded
	for unowned_p: String in ["upg_overvolt_core", "upg_vapor_chamber", "upg_backup_firmware", "upg_quantum_rng"]:
		assert_false(choice_ids.has(unowned_p), "Unowned passive '%s' must be excluded at 6/6 passive cap" % unowned_p)

	# Unowned weapons remain eligible (independent 6-weapon cap, currently 1/6)
	for wid: String in ["upg_orbit_chips", "upg_emp_aura", "upg_ricochet_beam", "upg_thermal_core"]:
		assert_true(choice_ids.has(wid), "Unowned weapon '%s' must stay eligible when passive cap is full" % wid)


func test_r1_six_weapon_slot_cap_excludes_unowned_weapons_independently() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_r1_weapon_cap")
	var rs := RunState.new()
	rs.reset_for_mission("s3", 903)
	assert_eq(rs.get_weapon_slot_count(), 2, "weapon_crowbar + weapon_s_beam = 2 weapon slots")

	rs.apply_run_upgrade("upg_orbit_chips")
	rs.apply_run_upgrade("upg_emp_aura")
	rs.apply_run_upgrade("upg_ricochet_beam")
	rs.apply_run_upgrade("upg_thermal_core")
	assert_eq(rs.get_weapon_slot_count(), 6, "2 story weapons + 4 TechArsenal = 6 weapon slots")
	assert_eq(rs.get_passive_slot_count(), 0)

	# Verify owned weapons below max_level stay eligible when weapon cap is full
	var rng := RandomNumberGenerator.new()
	rng.seed = 903
	var choices: Array[RunUpgradeData] = rs.get_valid_upgrade_choices(50, rng)
	var choice_ids: Array[String] = []
	for c: RunUpgradeData in choices:
		choice_ids.append(c.id)
	assert_true(choice_ids.has("upg_orbit_chips"), "Owned weapon below max_level must stay eligible at 6/6 cap")
	assert_true(choice_ids.has("upg_neural_overclock"), "Passives must stay eligible when weapon cap is 6/6")

	# Simulate 5 active/owned weapon slots (without orbit_chips) -> 6th weapon (orbit_chips) blocked
	var rs2 := RunState.new()
	rs2.reset_for_mission("s3", 904)
	rs2.active_weapon_ids = ["weapon_crowbar", "weapon_s_beam", "weapon_s_pen"] # 3 slots
	rs2.apply_run_upgrade("upg_emp_aura")      # 4
	rs2.apply_run_upgrade("upg_ricochet_beam") # 5
	rs2.apply_run_upgrade("upg_thermal_core")  # 6
	assert_eq(rs2.get_weapon_slot_count(), 6)
	rs2.apply_run_upgrade("upg_orbit_chips")
	assert_eq(rs2.get_upgrade_level("upg_orbit_chips"), 0, "7th/overflow unowned weapon must be blocked at 6/6 cap")
	var choices2: Array[RunUpgradeData] = rs2.get_valid_upgrade_choices(50, rng)
	for c: RunUpgradeData in choices2:
		assert_ne(c.id, "upg_orbit_chips", "Unowned weapon must not appear when 6 weapon slots are occupied")


# ==============================================================================
# R3: HUD +20% Icon Slots (31x31), Grid Layout & x1/x2/x3... Badges
# ==============================================================================

func _collect_slot_badge_texts(slot: Control) -> Array[String]:
	var out: Array[String] = []
	for child: Node in slot.get_children():
		if child is Label:
			out.append((child as Label).text)
		else:
			for grand: Node in child.get_children():
				if grand is Label:
					out.append((grand as Label).text)
	return out


func test_r3_hud_icon_slots_31x31_grid_and_x_level_badges() -> void:
	var hud := mount_scene("res://ui/hud/game_hud.tscn") as CanvasLayer
	await step_process_frames(2)
	var grid := hud.get_node("%ItemIconsGrid") as GridContainer
	assert_not_null(grid)
	assert_eq(grid.columns, 6)

	# Case 1: Only starter weapon_crowbar (lvl 1) -> 6 slots total, slot 0 has "x1"
	hud.call("update_upgrades", [])
	await step_process_frames(1)
	assert_eq(grid.get_child_count(), 6)
	var slot0 := grid.get_child(0) as PanelContainer
	assert_eq(slot0.custom_minimum_size, Vector2(31, 31), "Slot size must be 31x31 (+20% from 26x26)")
	assert_true(_collect_slot_badge_texts(slot0).has("x1"), "Starter Crowbar at level 1 must show 'x1'")

	# Case 2: Crowbar + S-Beam + lvl 1 passive + lvl 3 passive -> 6 slots, badges x1, x1, x1, x3
	hud.call("update_upgrades", [
		{"id": "upg_neural_overclock", "name": "XP", "icon_path": "res://assets/icons/upg_neural_overclock.png", "level": 1},
		{"id": "upg_overvolt_core", "name": "Dmg", "icon_path": "res://assets/icons/upg_overvolt_core.png", "level": 3}
	], ["weapon_crowbar", "weapon_s_beam"])
	await step_process_frames(1)
	assert_eq(grid.get_child_count(), 6)
	assert_true(_collect_slot_badge_texts(grid.get_child(0) as Control).has("x1"))
	assert_true(_collect_slot_badge_texts(grid.get_child(1) as Control).has("x1"))
	assert_true(_collect_slot_badge_texts(grid.get_child(2) as Control).has("x1"))
	assert_true(_collect_slot_badge_texts(grid.get_child(3) as Control).has("x3"))

	# Case 3: 7 acquired items -> expands to 12 slots (2 rows of 6)
	var many: Array[Dictionary] = []
	for i: int in range(5):
		many.append({"id": "upg_t_%d" % i, "name": "T%d" % i, "icon_path": "", "level": i + 1})
	hud.call("update_upgrades", many, ["weapon_crowbar", "weapon_s_beam"])
	await step_process_frames(1)
	assert_eq(grid.get_child_count(), 12, "7+ items must expand grid to 12 slots")
	for idx: int in range(7):
		var s := grid.get_child(idx) as PanelContainer
		assert_eq(s.custom_minimum_size, Vector2(31, 31))
		assert_false(_collect_slot_badge_texts(s).is_empty(), "Every acquired item must render xN badge")


# ==============================================================================
# All 13 Tier 1-3 Passives: StatCalculator & Gameplay Hooks
# ==============================================================================

func test_passives_stat_calculator_nan_and_bounds() -> void:
	var nan_out := StatCalculator.compute(
		{"xp_gain_multiplier": NAN, "duration_multiplier": INF, "luck": -INF, "curse_multiplier": NAN, "revivals": null},
		{"xp_gain_pct": NAN, "duration_pct": INF, "projectile_speed_pct": -INF, "luck_pct": NAN},
		{"invuln_bonus_sec": INF, "retaliation_pct": -INF, "curse_pct": NAN, "revivals": 99},
		{}
	)
	for key: String in [
		"xp_gain_multiplier", "duration_multiplier", "projectile_speed_multiplier",
		"revivals", "luck", "invuln_bonus_sec", "retaliation_pct", "curse_multiplier"
	]:
		assert_true(nan_out.has(key), "Missing stat key: %s" % key)
		var v: float = float(nan_out[key])
		assert_false(is_nan(v), "Stat '%s' must not be NaN" % key)
		assert_true(is_finite(v), "Stat '%s' must be finite" % key)
		assert_gte(v, 0.0, "Stat '%s' must be >= 0" % key)
	assert_lte(int(nan_out["revivals"]), 5)


func test_t1_neural_overclock_xp_gain_and_fractional_carry() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 910)
	rs.apply_run_upgrade("upg_neural_overclock") # +10% XP
	assert_almost_eq(float(rs.get_computed_stats()["xp_gain_multiplier"]), 1.1, 0.001)

	rs.add_xp(5) # 5 * 1.1 = 5.5 -> +5 XP, fraction 0.5
	assert_eq(rs.xp, 5)
	rs.add_xp(5) # 5.5 + 0.5 = 6.0 -> +6 XP
	assert_eq(rs.xp, 11)


func test_t1_graphene_cell_max_hp_pct_heals_delta() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 911)
	rs.hp = 100.0
	var old_max: float = rs.max_hp
	rs.apply_run_upgrade("upg_graphene_cell") # +20% max_hp
	assert_almost_eq(rs.max_hp, old_max * 1.2, 0.01)
	assert_almost_eq(rs.hp, 100.0 + old_max * 0.2, 0.01)


func test_t1_t2_tech_arsenal_duration_proj_speed_extra_strikes_range() -> void:
	var pair := _spawn_sam_with_run_state(912)
	var sam: SamPlayer = pair[0]
	var rs: RunState = pair[1]

	rs.apply_run_upgrade("upg_orbit_chips")
	rs.apply_run_upgrade("upg_ricochet_beam")
	rs.apply_run_upgrade("upg_thermal_core")
	rs.apply_run_upgrade("upg_capacitor_bank")   # +15% duration
	rs.apply_run_upgrade("upg_accelerator_rail") # +15% proj speed
	rs.apply_run_upgrade("upg_hyperthread_bus")  # +1 extra_strikes
	rs.apply_run_upgrade("upg_wideband_emitter") # +12% range
	rs.apply_run_upgrade("upg_vapor_chamber")    # -8% cooldown
	rs.apply_run_upgrade("upg_overvolt_core")    # +12% damage
	sam.invalidate_stats_cache()

	var stats: Dictionary = rs.get_computed_stats()
	assert_almost_eq(float(stats["duration_multiplier"]), 1.15, 0.001)
	assert_almost_eq(float(stats["projectile_speed_multiplier"]), 1.15, 0.001)
	assert_eq(int(stats["extra_strikes"]), 1)
	assert_almost_eq(float(stats["range_multiplier"]), 1.12, 0.001)
	assert_almost_eq(float(stats["cooldown_multiplier"]), 0.92, 0.001)
	assert_almost_eq(float(stats["damage_multiplier"]), 1.12, 0.001)

	# Trigger Ricochet & Thermal Core spawns
	sam.tech_arsenal.set("_ricochet_cd", 0.01)
	sam.tech_arsenal.set("_thermal_cd", 0.01)
	await step_physics_frames(3)

	var bolts: Array = sam.tech_arsenal.get("_ricochet_bolts") as Array
	assert_eq(bolts.size(), 2, "Ricochet lvl 1 + extra_strikes 1 must spawn 2 bolts")
	var bolt0: Dictionary = bolts[0] as Dictionary
	assert_gt(float(bolt0["ttl"]), 3.4, "duration_multiplier must extend Ricochet bolt TTL")
	var vel0: Vector2 = bolt0["vel"] as Vector2
	assert_almost_eq(vel0.length(), (390.0 + 28.0) * 1.15, 2.0, "projectile_speed_multiplier must boost bolt speed")

	var zones: Array = sam.tech_arsenal.get("_thermal_zones") as Array
	assert_eq(zones.size(), 2, "Thermal Core lvl 1 + extra_strikes 1 must spawn 2 zones")
	var z0: Dictionary = zones[0] as Dictionary
	assert_gt(float(z0["max_ttl"]), 3.6, "duration_multiplier must extend Thermal Core TTL")

	# Verify range_multiplier > 1.5x is no longer clamped at 1.45/1.50
	rs.temp_modifiers["range_pct"] = 0.68 # 0.12 (wideband) + 0.68 = 0.80 -> range_multiplier = 1.80
	sam.invalidate_stats_cache()
	sam.tech_arsenal.set("_thermal_cd", 0.01)
	await step_physics_frames(2)
	var zones2: Array = sam.tech_arsenal.get("_thermal_zones") as Array
	var latest_z: Dictionary = zones2[zones2.size() - 1] as Dictionary
	assert_almost_eq(float(latest_z["radius"]), (48.0 + 8.0) * 1.80, 0.5, "TechArsenal radius cap raised from 1.45 to 2.0")


func test_t1_crowbar_execute_haste_scales_with_duration_multiplier() -> void:
	var pair := _spawn_sam_with_run_state(919)
	var sam: SamPlayer = pair[0]
	var rs: RunState = pair[1]
	rs.apply_run_upgrade("upg_capacitor_bank") # +15% duration
	rs.apply_run_upgrade("upg_crowbar_execute")
	sam.invalidate_stats_cache()
	sam.tech_arsenal.set_attacks_enabled(false)

	var weak_enemy := _spawn_enemy("enemy_drone_chaser", Vector2(40.0, 0.0), sam)
	weak_enemy.hp = 1.0
	sam.crowbar_weapon.set("_cooldown_timer", 0.01)
	await step_physics_frames(4)
	var haste_t: float = float(sam.crowbar_weapon.get("_execute_haste_timer"))
	assert_gt(haste_t, 2.5, "duration_multiplier must scale Crowbar execute haste timer (> 2.5s)")
	assert_almost_eq(haste_t, 2.5 * 1.15, 0.15)


func test_t2_backup_firmware_revival_consumes_charge_and_saves_sam() -> void:
	var pair := _spawn_sam_with_run_state(913)
	var sam: SamPlayer = pair[0]
	var rs: RunState = pair[1]
	rs.apply_run_upgrade("upg_backup_firmware") # 1 revival
	assert_eq(rs.get_remaining_revivals(), 1)

	var near_enemy := _spawn_enemy("enemy_turret_probe", Vector2(70.0, 0.0), sam)
	var hp_before_e: float = near_enemy.hp
	var breakable := mount_scene("res://world/breakable_prop.tscn") as BreakableProp
	breakable.global_position = Vector2(-60.0, 0.0)
	var prop_hp_before: float = breakable.hp

	watch_signals(sam)
	sam.take_damage(9999.0)
	assert_false(sam.is_dead, "Revival must keep Sam alive")
	assert_signal_emit_count(sam, "died", 0, "Revival must not emit died")
	assert_signal_emit_count(sam, "revived", 1)
	assert_almost_eq(rs.hp, rs.max_hp * 0.5, 0.1, "Revival must restore 50% max HP")
	assert_eq(rs.get_remaining_revivals(), 0)
	assert_gte(float(sam.get("_invuln_timer")), 1.99, "Revival must grant >= 2.0s i-frames")
	assert_lt(near_enemy.hp, hp_before_e, "Revival shockwave must damage nearby enemies")
	assert_almost_eq(breakable.hp, prop_hp_before, 0.01, "Revival shockwave must skip breakables")

	# Exhausted revivals -> next lethal hit kills Sam normally
	sam.set("_invuln_timer", 0.0)
	sam.take_damage(9999.0)
	assert_true(sam.is_dead)
	assert_signal_emit_count(sam, "died", 1)


func test_t3_phase_buffer_and_reactive_plating_hooks() -> void:
	var pair := _spawn_sam_with_run_state(914)
	var sam: SamPlayer = pair[0]
	var rs: RunState = pair[1]
	rs.apply_run_upgrade("upg_phase_buffer")    # +0.10s i-frames
	rs.apply_run_upgrade("upg_reactive_plating") # +1 armor, +25% retaliation
	sam.invalidate_stats_cache()

	var enemy := _spawn_enemy("enemy_turret_probe", Vector2(50.0, 0.0), sam)
	var enemy_hp_before: float = enemy.hp
	var breakable := mount_scene("res://world/breakable_prop.tscn") as BreakableProp
	breakable.global_position = Vector2(-50.0, 0.0)
	var prop_hp_before: float = breakable.hp

	sam.take_damage(10.0)
	assert_almost_eq(float(sam.get("_invuln_timer")), 0.65, 0.01, "0.55 + 0.10 invuln bonus")
	assert_almost_eq(rs.hp, rs.max_hp - 9.0, 0.01, "10 dmg - 1 armor = 9 dmg")
	assert_lt(enemy.hp, enemy_hp_before, "Reactive Plating must damage nearby enemy")
	assert_almost_eq(breakable.hp, prop_hp_before, 0.01, "Reactive Plating must skip breakables")


func test_t3_quantum_rng_luck_crit_damage_and_signal_beacon_curse() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 915)
	rs.apply_run_upgrade("upg_quantum_rng")
	var stats: Dictionary = rs.get_computed_stats()
	assert_almost_eq(float(stats["luck"]), 1.12, 0.001)
	assert_almost_eq(float(stats["crit_damage_multiplier"]), 1.40, 0.001)

	rs.apply_run_upgrade("upg_signal_beacon")
	rs.apply_run_upgrade("upg_signal_beacon") # +20% curse -> 1.20
	var curse_stats: Dictionary = rs.get_computed_stats()
	assert_almost_eq(float(curse_stats["curse_multiplier"]), 1.20, 0.001)

	# EnemyBase curse scaling + reset on setup()
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.setup(rs, Vector2(1024.0, 720.0))
	var edata := CampaignCatalog.get_enemy("enemy_drone_chaser")
	var enemy := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	enemy.setup(edata, sam)
	assert_almost_eq(enemy.max_hp, edata.max_hp, 0.01)
	enemy.apply_curse_multiplier(1.5)
	assert_almost_eq(enemy.max_hp, edata.max_hp * 1.5, 0.01)
	assert_almost_eq(float(enemy.get("_speed_mult")), 1.5, 0.001)
	enemy.set_elite(true)
	assert_almost_eq(enemy.max_hp, edata.max_hp * 1.5 * 4.0, 0.01)
	enemy.setup(edata, sam)
	assert_almost_eq(enemy.max_hp, edata.max_hp, 0.01, "setup() must reset curse multipliers")
