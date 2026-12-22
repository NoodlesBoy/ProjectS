extends TestBase

## Milestone 2 Focused Tests: Gươm S-Beam (SBeamWeapon), Multi-Weapon Sam, Mid-Run Refresh,
## S-Beam RunUpgradeData Gating/Isolation, GameHUD Slot 1 & SamProfile Compatibility.


func _spawn_sam(seed_val: int = 301, mission_id: String = "s1") -> Array:
	var rs := RunState.new()
	rs.reset_for_mission(mission_id, seed_val)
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


func test_t1_s_beam_locked_cannot_fire_even_if_enabled_forced() -> void:
	var pair := _spawn_sam(301, "s1")
	var sam: SamPlayer = pair[0]
	var rs: RunState = pair[1]

	assert_not_null(sam.s_beam_weapon, "Sam must mount SBeamWeapon sibling node")
	assert_false(rs.is_weapon_unlocked("weapon_s_beam"))
	assert_false(sam.s_beam_weapon.attacks_enabled, "Locked S-Beam must have attacks_enabled == false")
	assert_eq(sam.get_active_weapon_ids(), ["weapon_crowbar"] as Array[String])

	# Disable Crowbar so only S-Beam could possibly attack, and force attacks_enabled = true
	sam.crowbar_weapon.attacks_enabled = false
	sam.s_beam_weapon.attacks_enabled = true
	sam.s_beam_weapon.set("_cooldown_timer", 0.01)

	var enemy := _spawn_enemy("enemy_drone_chaser", Vector2(72.0, 0.0), sam)
	var hp_before: float = enemy.hp
	watch_signals(sam.s_beam_weapon)
	await step_physics_frames(8)

	assert_almost_eq(enemy.hp, hp_before, 0.01, "Locked S-Beam must NEVER damage enemies")
	assert_signal_not_emitted(sam.s_beam_weapon, "attack_started")
	assert_signal_not_emitted(sam.s_beam_weapon, "hit_landed")


func test_t1_s_beam_unlocked_auto_attacks_hits_and_knocks_back() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_t1_sbeam_start")
	var pair := _spawn_sam(302, "s3")
	var sam: SamPlayer = pair[0]
	var rs: RunState = pair[1]

	assert_true(rs.active_weapon_ids.has("weapon_s_beam"))
	assert_eq(sam.get_active_weapon_ids(), ["weapon_crowbar", "weapon_s_beam"] as Array[String])
	assert_true(sam.s_beam_weapon.attacks_enabled)

	# Disable Crowbar so only S-Beam attacks; enemy at 92px (within S-Beam 104px + radius, outside Crowbar 78px)
	# Use enemy_turret_probe (42 HP > 36 S-Beam damage, 0.15 knockback_resist) so it survives and shows knockback
	sam.crowbar_weapon.attacks_enabled = false
	var enemy := _spawn_enemy("enemy_turret_probe", Vector2(92.0, 0.0), sam)
	var hp_before: float = enemy.hp
	var start_x: float = enemy.global_position.x
	watch_signals(sam.s_beam_weapon)
	sam.s_beam_weapon.set("_cooldown_timer", 0.01)
	await step_physics_frames(4)

	assert_signal_emitted(sam.s_beam_weapon, "attack_started")
	assert_signal_emitted(sam.s_beam_weapon, "hit_landed")
	assert_lt(enemy.hp, hp_before, "Unlocked S-Beam must deal damage within 104px range")
	assert_gte(rs.damage_dealt, 35.0)
	assert_gt(enemy.global_position.x, start_x, "S-Beam hit must apply knockback impulse")


func test_t1_s_beam_mid_run_unlock_activates_weapon_and_hud() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)

	assert_false(s1.sam.s_beam_weapon.attacks_enabled)
	assert_false(s1.run_state.active_weapon_ids.has("weapon_s_beam"))

	var claimed: bool = CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_t1_sbeam_midrun")
	assert_true(claimed)
	await step_process_frames(2)

	assert_true(s1.run_state.active_weapon_ids.has("weapon_s_beam"), "Mid-run S3 claim must add weapon_s_beam to active_weapon_ids")
	assert_true(s1.sam.s_beam_weapon.attacks_enabled, "Mid-run S3 claim must enable SBeamWeapon immediately")
	assert_true(s1.sam.get_active_weapon_ids().has("weapon_s_beam"))

	var hud := s1.get("_hud") as CanvasLayer
	assert_not_null(hud)
	var grid := hud.get_node("%ItemIconsGrid") as GridContainer
	assert_gte(grid.get_child_count(), 6)
	# Slot 0 (Crowbar) and Slot 1 (S-Beam) must both have non-empty icon containers
	var slot0 := grid.get_child(0) as PanelContainer
	var slot1 := grid.get_child(1) as PanelContainer
	assert_gt(slot0.get_child_count(), 0, "HUD Slot 0 (Crowbar) must be populated")
	assert_gt(slot1.get_child_count(), 0, "HUD Slot 1 (S-Beam) must be populated after mid-run unlock")


func test_t1_s_beam_pause_freezes_cooldown() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_t1_sbeam_pause")
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)

	assert_true(s1.sam.s_beam_weapon.attacks_enabled)
	s1.sam.s_beam_weapon.set("_cooldown_timer", 0.02)
	s1.call("_open_pause_menu")
	var cd0 := float(s1.sam.s_beam_weapon.get("_cooldown_timer"))
	await step_physics_frames(20)
	assert_almost_eq(float(s1.sam.s_beam_weapon.get("_cooldown_timer")), cd0, 0.0001, "SBeamWeapon cooldown must freeze during SceneTree pause")


func test_t1_s_beam_run_upgrades_gated_and_isolated() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 305)
	var rng := RandomNumberGenerator.new()
	rng.seed = 305

	var locked_choices: Array[RunUpgradeData] = rs.get_valid_upgrade_choices(50, rng)
	var locked_ids: Array[String] = []
	for u: RunUpgradeData in locked_choices:
		locked_ids.append(u.id)
	assert_false(locked_ids.has("upg_s_beam_surge"), "upg_s_beam_surge must be gated when perm_s3_s_beam is locked")
	assert_false(locked_ids.has("upg_s_beam_arc"), "upg_s_beam_arc must be gated when perm_s3_s_beam is locked")

	rs.apply_run_upgrade("upg_s_beam_surge")
	assert_eq(rs.get_upgrade_level("upg_s_beam_surge"), 0, "Locked S-Beam upgrade must not apply")

	# Unlock perm_s3_s_beam -> both S-Beam run upgrades become valid and stay isolated from Crowbar multipliers
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_t1_sbeam_upgs")
	var unlocked_choices: Array[RunUpgradeData] = rs.get_valid_upgrade_choices(50, rng)
	var unlocked_ids: Array[String] = []
	for u: RunUpgradeData in unlocked_choices:
		unlocked_ids.append(u.id)
	assert_true(unlocked_ids.has("upg_s_beam_surge"))
	assert_true(unlocked_ids.has("upg_s_beam_arc"))

	rs.apply_run_upgrade("upg_s_beam_surge")
	rs.apply_run_upgrade("upg_s_beam_arc")
	assert_eq(rs.get_upgrade_level("upg_s_beam_surge"), 1)
	assert_eq(rs.get_upgrade_level("upg_s_beam_arc"), 1)

	var stats: Dictionary = rs.get_computed_stats()
	assert_almost_eq(float(stats["s_beam_damage_multiplier"]), 1.25, 0.001)
	assert_almost_eq(float(stats["s_beam_cooldown_multiplier"]), 0.90, 0.001)
	assert_almost_eq(float(stats["s_beam_arc_bonus_deg"]), 30.0, 0.01)
	assert_almost_eq(float(stats["s_beam_range_multiplier"]), 1.15, 0.001)
	# Crowbar stats remain untouched
	assert_almost_eq(float(stats["damage_multiplier"]), 1.0, 0.001)
	assert_almost_eq(float(stats["cooldown_multiplier"]), 1.0, 0.001)
	assert_almost_eq(float(stats["arc_bonus_deg"]), 0.0, 0.001)
	assert_almost_eq(float(stats["range_multiplier"]), 1.0, 0.001)


func test_t1_s_beam_hud_slots_and_sam_profile_207() -> void:
	var hud := mount_scene("res://ui/hud/game_hud.tscn") as CanvasLayer
	await step_process_frames(1)
	var grid := hud.get_node("%ItemIconsGrid") as GridContainer

	# 1-arg backwards compatibility
	hud.call("update_upgrades", [])
	await step_process_frames(1)
	assert_gte(grid.get_child_count(), 6)

	# 2-arg with S-Beam active
	hud.call("update_upgrades", [], ["weapon_crowbar", "weapon_s_beam"])
	await step_process_frames(1)
	assert_gte(grid.get_child_count(), 6)
	var slot0 := grid.get_child(0) as PanelContainer
	var slot1 := grid.get_child(1) as PanelContainer
	assert_gt(slot0.get_child_count(), 0)
	assert_gt(slot1.get_child_count(), 0)

	# SamProfile preserves "207 px/s" when S2 slim design is claimed
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "evt_t1_sbeam_profile")
	var sp := mount_scene("res://ui/menus/sam_profile.tscn") as Control
	await step_process_frames(2)
	var txt := UiInspector.find_all_text(sp)
	assert_true(txt.contains("207 px/s"), "SamProfile must preserve '207 px/s'")


func test_t1_s_beam_breakable_prop_shatter_excludes_damage_dealt_and_enemy_killed() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_t1_sbeam_breakable")
	var pair := _spawn_sam(307, "s3")
	var sam: SamPlayer = pair[0]
	var rs: RunState = pair[1]
	sam.crowbar_weapon.attacks_enabled = false

	var prop := mount_scene("res://world/breakable_prop.tscn") as BreakableProp
	assert_not_null(prop)
	prop.global_position = Vector2(80.0, 0.0)

	var grid := SpatialGrid.new(96.0)
	grid.insert(prop, prop.global_position)
	sam.set_enemy_grid(grid)

	watch_signals(sam.s_beam_weapon)
	sam.s_beam_weapon.set("_cooldown_timer", 0.01)
	await step_physics_frames(4)

	assert_true(not is_instance_valid(prop) or not prop.is_alive(), "S-Beam (36 dmg) must shatter BreakableProp (32 HP)")
	assert_signal_emitted(sam.s_beam_weapon, "hit_landed")
	assert_almost_eq(rs.damage_dealt, 0.0, 0.001, "Shattering BreakableProp must leave run_state.damage_dealt == 0.0")
	assert_eq(get_signal_emit_count(sam.s_beam_weapon, "enemy_killed"), 0, "Shattering BreakableProp must not emit enemy_killed")
	assert_eq(get_errors().size(), 0)


func test_t1_s_beam_detach_mid_multistrike_no_tree_errors() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_t1_sbeam_detach")
	var pair := _spawn_sam(308, "s3")
	var sam: SamPlayer = pair[0]
	var rs: RunState = pair[1]
	sam.crowbar_weapon.attacks_enabled = false
	rs.apply_run_upgrade("upg_crowbar_double")
	rs.apply_run_upgrade("upg_crowbar_double")

	var enemy := _spawn_enemy("enemy_turret_probe", Vector2(84.0, 0.0), sam)
	assert_not_null(enemy)
	var weapon: SBeamWeapon = sam.s_beam_weapon
	watch_signals(weapon)
	weapon.set("_cooldown_timer", 0.01)
	await step_physics_frames(2)

	assert_eq(get_signal_emit_count(weapon, "attack_started"), 1, "Initial S-Beam sweep must fire before detach")

	# Detach SBeamWeapon while extra_strikes timers (0.10s, 0.20s) are still pending
	sam.remove_child(weapon)
	assert_false(weapon.is_inside_tree())
	assert_false(bool(weapon.call("_is_reduce_flash_enabled")))
	assert_eq((weapon.call("_get_candidate_enemies", Vector2.ZERO, 100.0) as Array).size(), 0)

	await get_tree().create_timer(0.28).timeout
	assert_eq(get_signal_emit_count(weapon, "attack_started"), 1, "Detached SBeamWeapon must not fire pending extra_strikes")
	clear_signal_watcher()
	weapon.queue_free()
	await step_process_frames(2)
	assert_eq(get_errors().size(), 0, "Detaching SBeamWeapon mid-multi-strike must emit zero script/engine errors")


func test_t1_s_beam_plain_node2d_owner_no_script_error() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_t1_sbeam_plain_owner")
	var rs := RunState.new()
	rs.reset_for_mission("s3", 309)
	rs.apply_run_upgrade("upg_crowbar_double")

	var plain_owner := Node2D.new()
	plain_owner.global_position = Vector2.ZERO
	mount_node(plain_owner)

	var weapon := SBeamWeapon.new()
	plain_owner.add_child(weapon)
	weapon.setup(plain_owner, rs)
	weapon.attacks_enabled = true
	weapon.set("_cooldown_timer", 0.01)

	var enemy := _spawn_enemy("enemy_turret_probe", Vector2(84.0, 0.0), plain_owner)
	var hp_before: float = enemy.hp
	watch_signals(weapon)

	await step_physics_frames(3)
	assert_lt(enemy.hp, hp_before, "SBeamWeapon on plain Node2D owner must damage enemy")
	await get_tree().create_timer(0.16).timeout

	assert_gte(get_signal_emit_count(weapon, "attack_started"), 2, "Plain Node2D owner must execute initial and extra_strikes sweeps")
	assert_signal_emitted(weapon, "hit_landed")
	assert_gt(rs.damage_dealt, 0.0)
	assert_eq(get_errors().size(), 0, "SBeamWeapon attached to plain Node2D without is_dead must emit zero script errors")
