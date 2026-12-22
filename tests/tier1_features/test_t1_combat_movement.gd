extends TestBase

## Tier 1 Feature Tests: REQ-06 (Story Weapon Gating & Crowbar), REQ-07 (8-Dir InputMap), REQ-08 (Waves & Enemies)


func _spawn_sam_with_run_state(seed_val: int = 101) -> Array:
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


func test_t1_06_01_crowbar_starting_weapon_available() -> void:
	var crowbar := CampaignCatalog.get_weapon("weapon_crowbar")
	assert_not_null(crowbar)
	assert_eq(crowbar.required_permanent_upgrade_id, "", "Crowbar must be unlocked at campaign start")
	assert_gt(crowbar.base_damage, 0.0)
	assert_gt(crowbar.knockback, 0.0)
	assert_true(crowbar.name.contains("Xà Beng"))


func test_t1_06_02_crowbar_auto_attacks_nearest_enemy() -> void:
	var pair := _spawn_sam_with_run_state()
	var sam: SamPlayer = pair[0]
	var enemy := _spawn_enemy("enemy_drone_chaser", Vector2(52.0, 0.0), sam)
	var initial_hp: float = enemy.hp
	sam.crowbar_weapon.set("_cooldown_timer", 0.02)
	await step_physics_frames(8)
	assert_lt(enemy.hp, initial_hp, "Crowbar must auto-attack enemy within range")


func test_t1_06_03_crowbar_applies_knockback_impulse() -> void:
	var pair := _spawn_sam_with_run_state()
	var sam: SamPlayer = pair[0]
	var enemy := _spawn_enemy("enemy_drone_chaser", Vector2(48.0, 0.0), sam)
	var start_x: float = enemy.global_position.x
	sam.crowbar_weapon.set("_cooldown_timer", 0.01)
	await step_physics_frames(6)
	assert_gt(enemy.global_position.x, start_x, "Crowbar hit must knock enemy outward along +X")


func test_t1_06_04_crowbar_cleave_hits_multiple_enemies_in_arc() -> void:
	var pair := _spawn_sam_with_run_state()
	var sam: SamPlayer = pair[0]
	var rs: RunState = pair[1]
	rs.apply_run_upgrade("upg_crowbar_cleave")
	var e1 := _spawn_enemy("enemy_drone_chaser", Vector2(46.0, -8.0), sam)
	var e2 := _spawn_enemy("enemy_drone_chaser", Vector2(50.0, 8.0), sam)
	var e3 := _spawn_enemy("enemy_drone_chaser", Vector2(44.0, 0.0), sam)
	var hp1: float = e1.hp
	var hp2: float = e2.hp
	var hp3: float = e3.hp
	sam.crowbar_weapon.set("_cooldown_timer", 0.01)
	await step_physics_frames(6)
	assert_lt(e1.hp, hp1)
	assert_lt(e2.hp, hp2)
	assert_lt(e3.hp, hp3)


func test_t1_06_05_story_weapons_locked_until_exact_milestones() -> void:
	var s_beam := CampaignCatalog.get_weapon("weapon_s_beam")
	var s_pen := CampaignCatalog.get_weapon("weapon_s_pen")
	var drone := CampaignCatalog.get_weapon("weapon_galaxy_ai_drone")
	assert_eq(s_beam.required_permanent_upgrade_id, "perm_s3_s_beam")
	assert_eq(s_pen.required_permanent_upgrade_id, "perm_s21_s_pen")
	assert_eq(drone.required_permanent_upgrade_id, "perm_s24_galaxy_ai_drone")

	var rs := RunState.new()
	rs.reset_for_mission("s1", 44)
	# Fresh campaign: RunState + CampaignCatalog unlock only weapon_crowbar
	assert_true(rs.is_weapon_unlocked("weapon_crowbar"))
	assert_false(rs.is_weapon_unlocked("weapon_s_beam"))
	assert_false(rs.is_weapon_unlocked("weapon_s_pen"))
	assert_false(rs.is_weapon_unlocked("weapon_galaxy_ai_drone"))
	assert_eq(rs.get_available_weapons().size(), 1)
	assert_eq(CampaignCatalog.get_unlocked_weapons([]).size(), 1)

	# Grant S1 + S2 -> still only weapon_crowbar
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "evt_test_s1")
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "evt_test_s2")
	assert_false(rs.is_weapon_unlocked("weapon_s_beam"))
	assert_false(rs.is_weapon_unlocked("weapon_s_pen"))
	assert_false(rs.is_weapon_unlocked("weapon_galaxy_ai_drone"))
	assert_eq(rs.get_available_weapons().size(), 1)

	# Grant S3 only -> only S-Beam unlocks alongside Crowbar
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_test_s3")
	assert_true(rs.is_weapon_unlocked("weapon_s_beam"))
	assert_false(rs.is_weapon_unlocked("weapon_s_pen"))
	assert_false(rs.is_weapon_unlocked("weapon_galaxy_ai_drone"))
	assert_eq(rs.get_available_weapons().size(), 2)
	assert_eq(CampaignCatalog.get_unlocked_weapons(CampaignProgress.unlocked_permanent_upgrades).size(), 2)

	# S21-only and S24-only isolation via override
	assert_true(rs.is_weapon_unlocked("weapon_s_pen", ["perm_s21_s_pen"]))
	assert_false(rs.is_weapon_unlocked("weapon_s_beam", ["perm_s21_s_pen"]))
	assert_true(rs.is_weapon_unlocked("weapon_galaxy_ai_drone", ["perm_s24_galaxy_ai_drone"]))
	assert_false(rs.is_weapon_unlocked("weapon_s_pen", ["perm_s24_galaxy_ai_drone"]))


func test_t1_07_01_input_map_has_all_required_actions() -> void:
	for act: String in ["move_up", "move_down", "move_left", "move_right", "pause_game", "choose_1", "choose_2", "choose_3", "confirm"]:
		assert_true(InputMap.has_action(act), "InputMap missing required action '%s'" % act)


func test_t1_07_02_cardinal_movement_right_matches_computed_speed() -> void:
	var pair := _spawn_sam_with_run_state()
	var sam: SamPlayer = pair[0]
	var rs: RunState = pair[1]
	var expected_speed := float(rs.get_computed_stats()["move_speed"])

	InputSim.press_action("move_right")
	await step_physics_frames(4)
	assert_almost_eq(sam.velocity.x, expected_speed, 1.0)
	assert_almost_eq(sam.velocity.y, 0.0, 0.5)
	assert_gt(sam.global_position.x, 0.0)


func test_t1_07_03_diagonal_movement_is_normalized_to_cardinal_speed() -> void:
	var pair := _spawn_sam_with_run_state()
	var sam: SamPlayer = pair[0]
	var rs: RunState = pair[1]
	var expected_speed := float(rs.get_computed_stats()["move_speed"])

	var dirs: Array[Dictionary] = [
		{"actions": ["move_right"], "sx": 1, "sy": 0},
		{"actions": ["move_left"], "sx": -1, "sy": 0},
		{"actions": ["move_up"], "sx": 0, "sy": -1},
		{"actions": ["move_down"], "sx": 0, "sy": 1},
		{"actions": ["move_right", "move_up"], "sx": 1, "sy": -1},
		{"actions": ["move_right", "move_down"], "sx": 1, "sy": 1},
		{"actions": ["move_left", "move_up"], "sx": -1, "sy": -1},
		{"actions": ["move_left", "move_down"], "sx": -1, "sy": 1}
	]
	for d: Dictionary in dirs:
		InputSim.release_all(get_tree())
		for act: String in (d["actions"] as Array):
			InputSim.press_action(act)
		await step_physics_frames(3)
		assert_almost_eq(sam.velocity.length(), expected_speed, 1.5, "All 8 directions must normalize speed to %.1f" % expected_speed)
		var sx := int(d["sx"])
		var sy := int(d["sy"])
		if sx != 0:
			assert_eq(int(signf(sam.velocity.x)), sx)
		else:
			assert_almost_eq(sam.velocity.x, 0.0, 0.5)
		if sy != 0:
			assert_eq(int(signf(sam.velocity.y)), sy)
		else:
			assert_almost_eq(sam.velocity.y, 0.0, 0.5)
	InputSim.release_all(get_tree())


func _has_key_in_action(action_name: String, keycode: Key) -> bool:
	for ev: InputEvent in InputMap.action_get_events(action_name):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == keycode:
			return true
	return false


func test_t1_07_04_arrow_keys_bound_alongside_wasd() -> void:
	assert_true(_has_key_in_action("move_up", KEY_W), "move_up must bind KEY_W")
	assert_true(_has_key_in_action("move_up", KEY_UP), "move_up must bind KEY_UP")
	assert_true(_has_key_in_action("move_down", KEY_S), "move_down must bind KEY_S")
	assert_true(_has_key_in_action("move_down", KEY_DOWN), "move_down must bind KEY_DOWN")
	assert_true(_has_key_in_action("move_left", KEY_A), "move_left must bind KEY_A")
	assert_true(_has_key_in_action("move_left", KEY_LEFT), "move_left must bind KEY_LEFT")
	assert_true(_has_key_in_action("move_right", KEY_D), "move_right must bind KEY_D")
	assert_true(_has_key_in_action("move_right", KEY_RIGHT), "move_right must bind KEY_RIGHT")
	assert_true(_has_key_in_action("choose_1", KEY_1), "choose_1 must bind KEY_1")
	assert_true(_has_key_in_action("choose_2", KEY_2), "choose_2 must bind KEY_2")
	assert_true(_has_key_in_action("choose_3", KEY_3), "choose_3 must bind KEY_3")
	assert_true(_has_key_in_action("confirm", KEY_ENTER), "confirm must bind KEY_ENTER")
	assert_true(_has_key_in_action("pause_game", KEY_ESCAPE), "pause_game must bind KEY_ESCAPE")


func test_t1_07_05_arena_wall_stops_sam_without_tunneling() -> void:
	var s1 := mount_s1_active_combat()
	assert_not_null(s1)
	await step_physics_frames(2)
	var half: Vector2 = s1.mission_data.arena_half_size
	s1.sam.global_position = Vector2(half.x - 12.0, 0.0)
	InputSim.press_action("move_right")
	await step_physics_frames(15)
	assert_lte(s1.sam.global_position.x, half.x + 2.0, "Arena perimeter wall must contain Sam")


func test_t1_08_01_s1_waves_populated_and_ordered() -> void:
	var waves := CampaignCatalog.get_s1_waves()
	assert_gte(waves.size(), 3)
	var prev_start := -1.0
	for w: WaveData in waves:
		assert_gte(w.start_time, prev_start, "Wave start_time must be non-decreasing")
		assert_gt(w.end_time, w.start_time)
		assert_gt(w.spawn_interval, 0.0)
		assert_false(w.enemy_weights.is_empty())
		prev_start = w.start_time


func test_t1_08_02_enemy_safe_spawn_distance_from_sam() -> void:
	var s1 := mount_s1_active_combat()
	assert_not_null(s1)
	await step_physics_frames(2)
	for _i: int in range(25):
		var pos: Vector2 = s1.call("_find_safe_spawn_position")
		var d: float = pos.distance_to(s1.sam.global_position)
		assert_gte(d, S1RdCenterMission.MIN_SPAWN_DIST_FROM_SAM, "Enemy must never spawn on top of Sam")


func test_t1_08_03_enemy_roles_have_distinct_stats_and_behaviors() -> void:
	var chaser := CampaignCatalog.get_enemy("enemy_drone_chaser")
	var runner := CampaignCatalog.get_enemy("enemy_spark_runner")
	var heavy := CampaignCatalog.get_enemy("enemy_chassis_heavy")
	var ranged := CampaignCatalog.get_enemy("enemy_turret_probe")
	assert_not_null(chaser)
	assert_not_null(runner)
	assert_not_null(heavy)
	assert_not_null(ranged)
	assert_gt(runner.move_speed, chaser.move_speed)
	assert_gt(heavy.max_hp, chaser.max_hp)
	assert_gt(heavy.knockback_resist, runner.knockback_resist)
	assert_true(ranged.shoots_projectiles)
	assert_true(chaser.shoots_projectiles)


func test_t1_08_04_ranged_enemy_telegraphs_before_firing_projectile() -> void:
	var pair := _spawn_sam_with_run_state()
	var sam: SamPlayer = pair[0]
	var container := mount_node(Node2D.new()) as Node2D
	var ranged := load("res://actors/enemies/enemy_base.tscn").instantiate() as EnemyBase
	container.add_child(ranged)
	ranged.global_position = Vector2(220.0, 0.0)
	ranged.setup(CampaignCatalog.get_enemy("enemy_turret_probe"), sam)
	ranged.set("_fire_timer", 0.02)
	await step_physics_frames(4)
	assert_true(bool(ranged.get("_is_telegraphing")), "Ranged enemy must enter telegraph phase before firing")
	var initial_children: int = container.get_child_count()
	await step_physics_frames(45)
	assert_gt(container.get_child_count(), initial_children, "Projectile should spawn inside container after telegraph finishes")


func test_t1_08_05_enemy_lethal_hit_emits_died_and_cleans_up() -> void:
	var pair := _spawn_sam_with_run_state()
	var sam: SamPlayer = pair[0]
	var enemy := _spawn_enemy("enemy_drone_chaser", Vector2(120.0, 0.0), sam)
	watch_signals(enemy)
	var killed := enemy.take_damage(999.0, Vector2.RIGHT * 50.0)
	assert_true(killed)
	assert_false(enemy.is_alive())
	assert_signal_emitted(enemy, "died")
	await get_tree().create_timer(0.25).timeout
	assert_false(is_instance_valid(enemy), "Dead enemy should clean up after short death transition")
