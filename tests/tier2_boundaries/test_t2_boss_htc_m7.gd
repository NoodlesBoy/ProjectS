extends TestBase

const HTC_M7_SCENE: PackedScene = preload("res://actors/bosses/htc_m7_boss.tscn")


func test_htc_m7_spawns_in_s1_and_completes_mission_on_defeat() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)

	s1.run_state.elapsed_time = s1.mission_data.duration_sec + 0.5
	await step_physics_frames(2)

	var boss: HtcM7Boss = s1.get("_htc_m7_boss") as HtcM7Boss
	assert_not_null(boss, "Boss HTC M7 must spawn at end of S1 waves")
	assert_true(boss.is_alive())
	assert_true(boss.sprite.visible, "Boss HTC M7 must render htc_m7_sheet.png")
	assert_false(CampaignProgress.is_mission_completed("s1"), "S1 must not finish until HTC M7 is defeated")

	var boss_panel: Control = s1.get("_hud").get_node("%BossPanel") as Control
	assert_true(boss_panel.visible, "Boss HP bar must be visible during HTC M7 fight")

	boss.take_damage(9999.0)
	await step_physics_frames(2)
	assert_true(CampaignProgress.is_mission_completed("s1"), "Defeating HTC M7 completes S1")
	assert_true(CampaignProgress.is_mission_unlocked("s2"), "Defeating HTC M7 unlocks S2")
	var hatch: ExitHallGate = s1.get("_top_hatch") as ExitHallGate
	assert_not_null(hatch, "Top hatch must exist in S1")
	assert_true(hatch.is_unlocked(), "Defeating HTC M7 must unlock the top hatch to S2")


func test_s1_to_s2_carry_over_preserves_level_upgrades_and_neo_triple_hp() -> void:
	var carried := RunState.new()
	carried.reset_for_mission("s1", 77)
	carried.add_xp(500)
	carried.apply_run_upgrade("upg_crowbar_force")
	carried.apply_run_upgrade("upg_orbit_chips")
	carried.kills = 45
	carried.gold = 120
	carried.carried_spawn_interval = 1.65
	carried.carried_max_active = 42
	var expected_level: int = carried.level
	var expected_xp: int = carried.xp

	var sr: Node = get_node_or_null("/root/SceneRouter")
	assert_not_null(sr)
	sr.set("pending_carried_run_state", carried)

	var s2 := mount_scene("res://missions/s2_rd_center.tscn") as S2RdCenterMission
	await step_physics_frames(2)
	assert_eq(s2.run_state.mission_id, "s2")
	assert_eq(s2.run_state.level, expected_level, "S2 must preserve Sam's level from S1")
	assert_eq(s2.run_state.xp, expected_xp, "S2 must preserve Sam's XP from S1")
	assert_eq(s2.run_state.get_upgrade_level("upg_crowbar_force"), 1, "S2 must preserve run upgrades from S1")
	assert_eq(s2.run_state.get_upgrade_level("upg_orbit_chips"), 1, "S2 must preserve weapon upgrades from S1")
	assert_eq(s2.run_state.kills, 45, "S2 must preserve kills from S1")
	assert_eq(s2.run_state.gold, 120, "S2 must preserve gold from S1")
	assert_eq(s2.run_state.carried_max_active, 42, "S2 must carry over S1 max_active enemy density")
	assert_almost_eq(s2.run_state.carried_spawn_interval, 1.65, 0.01, "S2 must carry over S1 spawn_interval")

	var neo: NeoBoss = s2.spawn_boss_neo()
	assert_not_null(neo)
	assert_almost_eq(neo.max_hp, 2520.0, 0.01, "Neo Boss HP must be doubled to 2520.0")


func test_galaxy_s_pickups_match_s1_standard_world_size() -> void:
	var s1_pickup := load("res://world/galaxy_s1_amoled.tscn").instantiate() as Area2D
	var s2_pickup := load("res://world/s2_slim_greaves.tscn").instantiate() as Area2D
	add_child(s1_pickup)
	add_child(s2_pickup)
	var sp1 := s1_pickup.get_node("Sprite2D") as Sprite2D
	var sp2 := s2_pickup.get_node("Sprite2D") as Sprite2D
	var w1: float = float(sp1.texture.get_width()) * sp1.scale.x
	var w2: float = float(sp2.texture.get_width()) * sp2.scale.x
	assert_almost_eq(w1, 67.2, 0.2, "S1 pickup world width must be 67.2px")
	assert_almost_eq(w2, w1, 0.2, "S2 pickup world width must match S1 standard (67.2px)")
	s1_pickup.queue_free()
	s2_pickup.queue_free()


func test_htc_m7_three_attacks_punch_leap_slam_shockwave_and_charge() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.call("_spawn_htc_m7_boss")
	var boss: HtcM7Boss = s1.get("_htc_m7_boss") as HtcM7Boss
	assert_not_null(boss)

	# 1. Melee Punch damages Sam when in front range
	boss.global_position = s1.sam.global_position + Vector2(-70.0, 0.0)
	var hp_before: float = s1.run_state.hp
	boss.call("_start_punch", Vector2.RIGHT)
	assert_eq(boss.get_combat_phase(), HtcM7Boss.CombatPhase.TELEGRAPH_PUNCH)
	await step_physics_frames(32)
	assert_lt(s1.run_state.hp, hp_before, "HTC M7 Melee Punch must damage Sam in close front arc")

	# 2. Leap Slam spawns expanding BoomSound Shockwave
	var hazards_before: int = get_tree().get_nodes_in_group("combat_hazards").size()
	boss.call("_perform_slam_impact")
	await step_physics_frames(2)
	var hazards_after: int = get_tree().get_nodes_in_group("combat_hazards").size()
	assert_gt(hazards_after, hazards_before, "HTC M7 Leap Slam must spawn HtcM7Shockwave hazard")

	# 3. Charge launches boss rapidly along locked direction
	var pos_before: Vector2 = boss.global_position
	boss.call("_start_charge", Vector2.RIGHT)
	assert_eq(boss.get_combat_phase(), HtcM7Boss.CombatPhase.TELEGRAPH_CHARGE)
	await step_physics_frames(55)
	assert_gt(boss.global_position.x, pos_before.x + 60.0, "HTC M7 Charge must rush forward")
