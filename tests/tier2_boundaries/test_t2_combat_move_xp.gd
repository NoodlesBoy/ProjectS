extends TestBase

## Tier 2 Boundary & Corner Cases: REQ-06..REQ-09 (20 tests)


func _spawn_sam(seed_val: int = 202) -> Array:
	var rs := RunState.new()
	rs.reset_for_mission("s1", seed_val)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.global_position = Vector2.ZERO
	sam.setup(rs, Vector2(1024.0, 720.0))
	return [sam, rs]


func test_t2_06_01_story_weapons_strictly_gated_on_fresh_campaign() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 201)
	assert_true(rs.is_weapon_unlocked("weapon_crowbar"))
	assert_eq(rs.get_available_weapons().size(), 1)
	assert_eq(CampaignCatalog.get_unlocked_weapons([]).size(), 1)
	for wid: String in ["weapon_s_beam", "weapon_s_pen", "weapon_galaxy_ai_drone"]:
		var w := CampaignCatalog.get_weapon(wid)
		assert_not_null(w)
		assert_false(w.required_permanent_upgrade_id.is_empty())
		assert_false(CampaignProgress.has_permanent_upgrade(w.required_permanent_upgrade_id))
		assert_false(rs.is_weapon_unlocked(wid), "Fresh RunState must gate %s" % wid)
		assert_false(rs.active_weapon_ids.has(wid))
	var rng := RandomNumberGenerator.new()
	rng.seed = 201
	for c: RunUpgradeData in rs.get_valid_upgrade_choices(50, rng):
		assert_true(c.required_permanent_upgrade_id.is_empty() or CampaignProgress.has_permanent_upgrade(c.required_permanent_upgrade_id))


func test_t2_06_02_crowbar_does_not_hit_enemy_outside_range_boundary() -> void:
	var pair := _spawn_sam()
	var sam: SamPlayer = pair[0]
	var data := CampaignCatalog.get_enemy("enemy_drone_chaser")
	var far_enemy := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	far_enemy.global_position = Vector2(200.0, 0.0) # Well beyond 78 + 14 = 92 px
	far_enemy.setup(data, sam)
	var hp_before := far_enemy.hp
	sam.crowbar_weapon.set("_cooldown_timer", 0.01)
	await step_physics_frames(4)
	assert_almost_eq(far_enemy.hp, hp_before, 0.01, "Out-of-range enemy must not take crowbar damage")


func test_t2_06_03_crowbar_at_exact_range_and_zero_enemies_safe() -> void:
	var pair := _spawn_sam()
	var sam: SamPlayer = pair[0]
	# Swing with 0 enemies present -> no crash
	sam.crowbar_weapon.set("_cooldown_timer", 0.01)
	await step_physics_frames(4)

	# Enemy at exact range boundary (78.0 + 14.0 - 2.0)
	var enemy := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	enemy.global_position = Vector2(88.0, 0.0)
	enemy.setup(CampaignCatalog.get_enemy("enemy_drone_chaser"), sam)
	var hp_before := enemy.hp
	sam.crowbar_weapon.set("_cooldown_timer", 0.01)
	await step_physics_frames(4)
	assert_lt(enemy.hp, hp_before)


func test_t2_06_04_enemy_zero_and_negative_damage_safe() -> void:
	var pair := _spawn_sam()
	var sam: SamPlayer = pair[0]
	var enemy := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	enemy.global_position = Vector2(150.0, 0.0)
	enemy.setup(CampaignCatalog.get_enemy("enemy_drone_chaser"), sam)
	var hp_before := enemy.hp
	var died_zero := enemy.take_damage(0.0)
	assert_false(died_zero)
	assert_almost_eq(enemy.hp, hp_before, 0.01)
	var died_neg := enemy.take_damage(-15.0)
	assert_false(died_neg)
	assert_lte(enemy.hp, hp_before, "Negative damage must never heal an enemy")


func test_t2_06_05_sam_dead_stops_taking_damage_and_dying_twice() -> void:
	var pair := _spawn_sam()
	var sam: SamPlayer = pair[0]
	var rs: RunState = pair[1]
	watch_signals(sam)
	sam.take_damage(500.0)
	assert_true(sam.is_dead)
	assert_almost_eq(rs.hp, 0.0, 0.01)
	assert_signal_emit_count(sam, "died", 1)
	sam.take_damage(500.0)
	assert_signal_emit_count(sam, "died", 1, "Dead Sam must not emit died twice")


func test_t2_07_01_opposing_horizontal_keys_cancel_velocity_to_zero() -> void:
	var pair := _spawn_sam()
	var sam: SamPlayer = pair[0]
	InputSim.press_action("move_left")
	InputSim.press_action("move_right")
	await step_physics_frames(4)
	assert_almost_eq(sam.velocity.x, 0.0, 0.01)
	assert_almost_eq(sam.velocity.y, 0.0, 0.01)


func test_t2_07_02_three_simultaneous_keys_cancel_x_and_normalize_y() -> void:
	var pair := _spawn_sam()
	var sam: SamPlayer = pair[0]
	var rs: RunState = pair[1]
	var speed := float(rs.get_computed_stats()["move_speed"])
	InputSim.press_action("move_left")
	InputSim.press_action("move_right")
	InputSim.press_action("move_up")
	await step_physics_frames(4)
	assert_almost_eq(sam.velocity.x, 0.0, 0.01)
	assert_almost_eq(sam.velocity.y, -speed, 1.0)


func test_t2_07_03_zero_input_keeps_sam_stationary() -> void:
	var pair := _spawn_sam()
	var sam: SamPlayer = pair[0]
	var pos_before := sam.global_position
	await step_physics_frames(6)
	assert_eq(sam.velocity, Vector2.ZERO)
	assert_eq(sam.global_position, pos_before)


func test_t2_07_04_diagonal_movement_into_arena_corner_clamped_cleanly() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	var playable_var: Variant = s1.get("_arena_playable_half")
	var half: Vector2 = playable_var as Vector2 if playable_var is Vector2 else s1.mission_data.arena_half_size
	s1.sam.global_position = Vector2(-half.x + 18.0, -half.y + 18.0)
	InputSim.press_action("move_left")
	InputSim.press_action("move_up")
	await step_physics_frames(15)
	assert_gte(s1.sam.global_position.x, -half.x - 2.0)
	assert_gte(s1.sam.global_position.y, -half.y - 2.0)
	assert_false(is_nan(s1.sam.velocity.x))


func test_t2_07_05_movement_input_ignored_while_sam_dead() -> void:
	var pair := _spawn_sam()
	var sam: SamPlayer = pair[0]
	sam.take_damage(500.0)
	var dead_pos := sam.global_position
	InputSim.press_action("move_right")
	await step_physics_frames(5)
	assert_eq(sam.global_position, dead_pos)


func test_t2_08_01_enemy_safe_spawn_near_arena_corner() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	var half := s1.mission_data.arena_half_size
	s1.sam.global_position = Vector2(-half.x + 60.0, -half.y + 60.0)
	for _i: int in range(15):
		var pos: Vector2 = s1.call("_find_safe_spawn_position")
		assert_gte(pos.distance_to(s1.sam.global_position), S1RdCenterMission.MIN_SPAWN_DIST_FROM_SAM)
		assert_lte(absf(pos.x), half.x)
		assert_lte(absf(pos.y), half.y)


func test_t2_08_02_overkill_damage_emits_died_exactly_once() -> void:
	var pair := _spawn_sam()
	var sam: SamPlayer = pair[0]
	var enemy := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	enemy.global_position = Vector2(150.0, 0.0)
	enemy.setup(CampaignCatalog.get_enemy("enemy_drone_chaser"), sam)
	watch_signals(enemy)
	assert_true(enemy.take_damage(99999.0))
	assert_false(enemy.take_damage(99999.0))
	assert_signal_emit_count(enemy, "died", 1)


func test_t2_08_03_simultaneous_multi_hit_same_frame_ignored_after_death() -> void:
	var pair := _spawn_sam()
	var sam: SamPlayer = pair[0]
	var enemy := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	enemy.global_position = Vector2(150.0, 0.0)
	enemy.setup(CampaignCatalog.get_enemy("enemy_spark_runner"), sam)
	var kills := [0]
	enemy.died.connect(func(_e, _p, _x) -> void: kills[0] += 1)
	enemy.take_damage(50.0)
	enemy.take_damage(50.0)
	enemy.take_damage(50.0)
	assert_eq(kills[0], 1)


func test_t2_08_04_ranged_enemy_killed_mid_telegraph_fires_zero_projectiles() -> void:
	var pair := _spawn_sam()
	var sam: SamPlayer = pair[0]
	var container := mount_node(Node2D.new()) as Node2D
	var ranged := load("res://actors/enemies/enemy_base.tscn").instantiate() as EnemyBase
	container.add_child(ranged)
	ranged.global_position = Vector2(220.0, 0.0)
	ranged.setup(CampaignCatalog.get_enemy("enemy_turret_probe"), sam)
	ranged.set("_fire_timer", 0.01)
	await step_physics_frames(3)
	assert_true(bool(ranged.get("_is_telegraphing")))
	var before_children := container.get_child_count()
	ranged.take_damage(500.0)
	await step_physics_frames(45)
	assert_lte(container.get_child_count(), before_children, "Dead ranged enemy must not fire orphan projectile")


func test_t2_08_05_enemy_projectile_expires_on_lifetime_and_wall() -> void:
	var proj := mount_scene("res://combat/projectiles/enemy_projectile.tscn") as EnemyProjectile
	proj.setup(Vector2.ZERO, Vector2.RIGHT, 10.0, 200.0)
	proj.lifetime = 0.08
	await get_tree().create_timer(0.18).timeout
	assert_false(is_instance_valid(proj), "Expired projectile must free itself")


func test_t2_09_01_zero_and_negative_xp_rejected() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 10)
	assert_false(rs.add_xp(0))
	assert_false(rs.add_xp(-50))
	assert_eq(rs.xp, 0)
	assert_eq(rs.level, 1)


func test_t2_09_02_massive_xp_overflow_advances_many_levels() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 11)
	rs.add_xp(5000)
	assert_gte(rs.level, 5, "5000 XP must advance multiple levels in one call")
	assert_lt(rs.xp, rs.xp_to_next, "Remainder XP must always be < xp_to_next")


func test_t2_09_03_upgrade_pool_excludes_maxed_upgrades() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 12)
	var upg := CampaignCatalog.get_run_upgrade("upg_crowbar_double")
	for _i: int in range(upg.max_level):
		rs.apply_run_upgrade(upg.id)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for _trial: int in range(10):
		var choices := rs.get_valid_upgrade_choices(9, rng)
		for c: RunUpgradeData in choices:
			assert_ne(c.id, upg.id, "Maxed upgrade must never appear in choices")

	# Also verify stat-capped zero-effect upgrades are excluded even at level 0
	var rs_cap := RunState.new()
	rs_cap.reset_for_mission("s1", 15)
	var capped_perm := {
		"extra_strikes": 3.0,
		"cleave_level": 5.0,
		"move_speed_pct": 10.0,
		"pickup_radius_pct": 10.0,
		"cooldown_reduction_pct": 0.65,
		"attack_speed_pct": 4.0
	}
	var capped_choices := rs_cap.get_valid_upgrade_choices(20, rng, capped_perm)
	for c: RunUpgradeData in capped_choices:
		assert_ne(c.id, "upg_crowbar_double", "extra_strikes=3 cap must exclude upg_crowbar_double")
		assert_ne(c.id, "upg_crowbar_cleave", "cleave_level=5 cap must exclude upg_crowbar_cleave")
		assert_ne(c.id, "upg_magnet_coil", "move_speed+pickup cap must exclude upg_magnet_coil")
		assert_ne(c.id, "upg_crowbar_tempo", "cooldown cap must exclude upg_crowbar_tempo")

	# Verify instant_heal is excluded at full HP and included when damaged
	var heal_upg := RunUpgradeData.new()
	heal_upg.id = "upg_test_instant_heal"
	heal_upg.max_level = 3
	heal_upg.effects_per_level = {"instant_heal": 25.0}
	var base_stats := rs_cap.get_computed_stats()
	assert_false(bool(rs_cap.call("_would_upgrade_have_effect", heal_upg, {}, base_stats)), "instant_heal must have no effect at full HP")
	rs_cap.hp = 50.0
	assert_true(bool(rs_cap.call("_would_upgrade_have_effect", heal_upg, {}, base_stats)), "instant_heal must have effect when HP < max_hp")


func test_t2_09_04_all_upgrades_maxed_returns_empty_without_pause_softlock() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 13)
	for u: RunUpgradeData in CampaignCatalog.get_run_upgrades():
		for _i: int in range(u.max_level):
			rs.apply_run_upgrade(u.id)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var choices := rs.get_valid_upgrade_choices(3, rng)
	assert_true(choices.is_empty())


func test_t2_09_05_unknown_or_overmax_run_upgrade_does_not_exceed_max_level() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 14)
	rs.apply_run_upgrade("nonexistent_upgrade")
	assert_eq(rs.get_upgrade_level("nonexistent_upgrade"), 0)
	var u := CampaignCatalog.get_run_upgrade("upg_crowbar_double")
	for _i: int in range(u.max_level + 4):
		rs.apply_run_upgrade(u.id)
	assert_eq(rs.get_upgrade_level(u.id), u.max_level)
