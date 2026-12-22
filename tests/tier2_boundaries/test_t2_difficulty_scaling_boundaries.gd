extends TestBase

## Tier 2 Boundary & Corner Cases: F3 (Combat Scaling Isolation) + F4 (Elites, Spawn Caps, XP Remainders)

const S2_SCENE: String = "res://missions/s2_rd_center.tscn"
const S5_SCENE: String = "res://missions/s5_dragon_bridge.tscn"


func _reset_scene_router() -> void:
	var sr: Node = get_node_or_null("/root/SceneRouter")
	if sr != null:
		if sr.has_method("set_selected_difficulty"):
			sr.call("set_selected_difficulty", "normal")
		else:
			sr.set("selected_difficulty", "normal")
		sr.set("selected_mission_id", "s1")
		sr.set("pending_carried_run_state", null)


func before_each() -> void:
	await super.before_each()
	_reset_scene_router()


func after_each() -> void:
	_reset_scene_router()
	await super.after_each()


func _free_mounted(node: Node) -> void:
	get_tree().paused = false
	for group_name: String in ["enemy_projectiles", "combat_hazards"]:
		for hazard: Node in get_tree().get_nodes_in_group(group_name):
			if is_instance_valid(hazard):
				if hazard.get_parent() != null:
					hazard.get_parent().remove_child(hazard)
				hazard.queue_free()
	if node != null and is_instance_valid(node):
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.queue_free()
	_mounted_nodes.erase(node)
	await step_process_frames(2)


func _clear_modals_for_combat(mission: Node) -> void:
	if mission == null:
		return
	for _i: int in range(30):
		var modal_name: String = str(mission.get("_active_modal"))
		if modal_name == "result":
			break
		var dlg: CanvasLayer = mission.get("_dialogue_box") as CanvasLayer
		if dlg != null and dlg.visible:
			InputSim.tap_action_event(get_tree(), "confirm")
			await step_process_frames(2)
			continue
		var sc: CanvasLayer = mission.get("_item_showcase") as CanvasLayer
		if sc != null and sc.visible:
			dismiss_item_showcase_if_active(mission)
			await step_process_frames(2)
			continue
		var pm: CanvasLayer = mission.get("_perm_modal") as CanvasLayer
		if pm != null and pm.visible:
			InputSim.tap_action_event(get_tree(), "confirm")
			await step_process_frames(2)
			continue
		if get_tree().paused and not modal_name.is_empty():
			InputSim.tap_action_event(get_tree(), "confirm")
			await step_process_frames(2)
			continue
		break


func test_t2_ds_01_enemy_curse_multiplier_and_nightmare_stack_above_2_5() -> void:
	SceneRouter.set_selected_difficulty("nightmare")
	var s1: S1RdCenterMission = mount_s1_active_combat()
	await step_physics_frames(2)
	for _i: int in range(5):
		s1.run_state.apply_run_upgrade("upg_signal_beacon")
	assert_almost_eq(float(s1.run_state.get_computed_stats().get("curse_multiplier", 0.0)), 1.5, 0.001)

	var heavy_data: EnemyData = CampaignCatalog.get_enemy("enemy_chassis_heavy")
	assert_not_null(heavy_data)
	var heavy: EnemyBase = s1.spawn_pooled_enemy(heavy_data, s1.sam.global_position + Vector2(360.0, 0.0))
	assert_not_null(heavy)
	if heavy != null:
		assert_almost_eq(heavy.max_hp, 256.5, 0.5, "Nightmare 1.8x + Curse 1.5x (2.7x) must stack to 256.5")
		assert_gt(heavy.max_hp, heavy_data.max_hp * 2.5, "Combined multiplier must exceed 2.5x curse clamp")


func test_t2_ds_02_object_pool_reuse_does_not_compound_difficulty() -> void:
	var turret_data: EnemyData = CampaignCatalog.get_enemy("enemy_turret_probe")
	assert_not_null(turret_data)

	SceneRouter.set_selected_difficulty("nightmare")
	var s1_nm: S1RdCenterMission = mount_s1_active_combat()
	await step_physics_frames(2)
	s1_nm.sam.set_attacks_enabled(false)
	s1_nm.set("_spawn_timer", 999.0)
	s1_nm.set("_chaser_flock_timer", 999.0)

	var e1: EnemyBase = s1_nm.spawn_pooled_enemy(turret_data, Vector2(360.0, 0.0))
	assert_not_null(e1)
	assert_almost_eq(e1.max_hp, 75.6, 0.05)
	e1.release_to_pool()
	await step_process_frames(2)

	var e2: EnemyBase = s1_nm.spawn_pooled_enemy(turret_data, Vector2(360.0, 0.0))
	assert_not_null(e2)
	assert_almost_eq(e2.max_hp, 75.6, 0.05, "Pooled enemy reuse on Nightmare must stay 75.6 (not compound)")
	e2.take_damage(999.0)
	for _f: int in range(80):
		if not is_instance_valid(e2) or not e2.is_inside_tree():
			break
		await step_process_frames(1)
	var e3: EnemyBase = s1_nm.spawn_pooled_enemy(turret_data, Vector2(360.0, 0.0))
	assert_not_null(e3)
	assert_almost_eq(e3.max_hp, 75.6, 0.05, "Death-returned pooled enemy reuse must stay 75.6")
	await _free_mounted(s1_nm)

	SceneRouter.set_selected_difficulty("easy")
	var s1_easy: S1RdCenterMission = mount_s1_active_combat()
	await step_physics_frames(2)
	s1_easy.sam.set_attacks_enabled(false)
	s1_easy.set("_spawn_timer", 999.0)
	s1_easy.set("_chaser_flock_timer", 999.0)
	var e_easy_1: EnemyBase = s1_easy.spawn_pooled_enemy(turret_data, Vector2(360.0, 0.0))
	assert_almost_eq(e_easy_1.max_hp, 31.5, 0.05)
	e_easy_1.release_to_pool()
	await step_process_frames(2)
	var e_easy_2: EnemyBase = s1_easy.spawn_pooled_enemy(turret_data, Vector2(360.0, 0.0))
	assert_almost_eq(e_easy_2.max_hp, 31.5, 0.05, "Pooled enemy reuse on Easy must stay 31.5")
	await _free_mounted(s1_easy)


func test_t2_ds_03_flock_flyby_speed_respects_difficulty_speed_mult() -> void:
	var speeds: Dictionary = {}
	for diff_id: String in ["easy", "nightmare"]:
		SceneRouter.set_selected_difficulty(diff_id)
		var s1: S1RdCenterMission = mount_s1_active_combat()
		await step_physics_frames(2)
		s1.sam.set_attacks_enabled(false)
		s1.set("_spawn_timer", 999.0)
		s1.set("_chaser_flock_timer", 999.0)
		s1.call("_spawn_chaser_flock", 4)
		assert_gt(s1.enemies_root.get_child_count(), 0, "Flock must spawn enemies")
		var flocker: EnemyBase = s1.enemies_root.get_child(0) as EnemyBase
		assert_not_null(flocker)
		var p0: Vector2 = flocker.global_position
		var total_dt: float = 0.0
		for _f: int in range(10):
			await step_physics_frames(1)
			total_dt += flocker.get_physics_process_delta_time()
		speeds[diff_id] = p0.distance_to(flocker.global_position) / maxf(0.001, total_dt)
		await _free_mounted(s1)

	assert_almost_eq(float(speeds["easy"]), 195.0 * 0.9, 6.0, "Easy flock flyby speed must scale by 0.9x")
	assert_almost_eq(float(speeds["nightmare"]), 195.0 * 1.25, 6.0, "Nightmare flock flyby speed must scale by 1.25x")
	var ratio: float = float(speeds["nightmare"]) / maxf(1.0, float(speeds["easy"]))
	assert_almost_eq(ratio, 1.25 / 0.9, 0.08, "Flock flyby speed ratio Nightmare/Easy must match 1.25/0.9")


func test_t2_ds_04_elite_enemy_hp_stacks_4x_with_difficulty_mult() -> void:
	SceneRouter.set_selected_difficulty("nightmare")
	var s1: S1RdCenterMission = mount_s1_active_combat()
	await step_physics_frames(2)
	var turret_data: EnemyData = CampaignCatalog.get_enemy("enemy_turret_probe")
	assert_not_null(turret_data)
	var enemy: EnemyBase = s1.spawn_pooled_enemy(turret_data, s1.sam.global_position + Vector2(360.0, 0.0))
	assert_not_null(enemy)
	enemy.set_elite(true)
	assert_true(enemy.is_elite())
	assert_almost_eq(enemy.max_hp, 42.0 * 1.8 * 4.0, 0.2, "Nightmare Elite HP must equal 42 * 1.8 * 4.0 = 302.4")
	assert_almost_eq(enemy.hp, 302.4, 0.2)


func test_t2_ds_05_sam_armor_floor_1_damage_under_easy_075x() -> void:
	SceneRouter.set_selected_difficulty("easy")
	var s1: S1RdCenterMission = mount_s1_active_combat()
	await step_physics_frames(2)
	s1.sam.set_attacks_enabled(false)
	s1.set("_spawn_timer", 999.0)
	s1.set("_chaser_flock_timer", 999.0)
	s1.run_state.temp_modifiers["armor_flat"] = 10.0
	s1.sam.invalidate_stats_cache()
	assert_gte(float(s1.run_state.get_computed_stats().get("armor", 0.0)), 10.0)

	var runner_data: EnemyData = CampaignCatalog.get_enemy("enemy_spark_runner")
	assert_not_null(runner_data)
	s1.spawn_pooled_enemy(runner_data, s1.sam.global_position + Vector2(5.0, 0.0))
	var hp_before: float = s1.run_state.hp
	await step_physics_frames(2)
	assert_almost_eq(hp_before - s1.run_state.hp, 1.0, 0.01, "Easy 0.75x damage reduced by 10 armor must floor at 1.0")


func test_t2_ds_06_dragon_bridge_boss_enrage_threshold_scales_with_difficulty() -> void:
	SceneRouter.set_selected_difficulty("nightmare")
	var s5: S5DragonBridgeMission = mount_scene(S5_SCENE) as S5DragonBridgeMission
	await step_physics_frames(2)
	await _clear_modals_for_combat(s5)
	var boss: DragonBridgeBoss = s5.spawn_dragon_boss()
	await _clear_modals_for_combat(s5)
	assert_not_null(boss)
	if boss == null:
		return
	assert_almost_eq(boss.max_hp, 1440.0, 0.1)

	boss.take_damage(690.0, Vector2.ZERO)
	assert_almost_eq(boss.hp, 750.0, 0.1)
	assert_false(boss.is_enraged(), "DragonBridgeBoss at 750/1440 HP (>50%) must not enrage yet")

	boss.take_damage(50.0, Vector2.ZERO)
	assert_almost_eq(boss.hp, 700.0, 0.1)
	assert_true(boss.is_enraged(), "DragonBridgeBoss at 700/1440 HP (<=50%) must enrage")


func test_t2_ds_07_fractional_xp_accumulator_zero_loss_across_small_gems() -> void:
	var rs1: RunState = RunState.new()
	rs1.reset_for_mission("s1", 1, "easy")
	for _i: int in range(10):
		rs1.add_xp(1)
	assert_eq(rs1.xp, 11, "10x 1 XP on Easy (1.15x = 11.5) must award 11 XP and carry 0.5")
	rs1.add_xp(1)
	assert_eq(rs1.xp, 12, "11th 1 XP (11.5 + 1.15 = 12.65) must yield 12 XP")

	var rs2: RunState = RunState.new()
	rs2.reset_for_mission("s1", 2, "easy")
	rs2.add_xp(12)
	assert_eq(rs2.xp, 13, "First 12 XP on Easy (13.8) awards 13 and carries 0.8")
	rs2.add_xp(12)
	assert_eq(rs2.xp, 27, "Second 12 XP on Easy (13.8 + 0.8 = 14.6) adds 14 for 27 total")


func test_t2_ds_08_xp_gain_mult_not_capped_with_max_neural_overclock() -> void:
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s1", 1, "nightmare")
	for _i: int in range(5):
		rs.apply_run_upgrade("upg_neural_overclock")
	assert_almost_eq(float(rs.get_computed_stats().get("xp_gain_multiplier", 0.0)), 1.5, 0.001)
	rs.add_xp(20)
	assert_eq(rs.xp, 42, "Nightmare 1.4x * Neural Overclock 1.5x (2.1x) on 20 XP must yield 42 XP")


func test_t2_ds_09_s2_112_5s_duration_still_spawns_3_to_4_elites_on_nightmare() -> void:
	SceneRouter.set_selected_difficulty("nightmare")
	var s2: S2RdCenterMission = mount_scene(S2_SCENE) as S2RdCenterMission
	await step_physics_frames(2)
	assert_not_null(s2)
	if s2 == null:
		return
	s2.sam.set_attacks_enabled(false)
	s2.set("_chaser_flock_timer", 99999.0)

	var seen_elite_ids: Dictionary = {}
	var t: float = 0.0
	var step_dt: float = 0.2
	while t < 112.0:
		s2.run_state.elapsed_time = t
		s2.call("_update_wave_index")
		s2.call("_process_spawning", step_dt)
		var non_elites: Array[EnemyBase] = []
		for child: Node in s2.enemies_root.get_children():
			if child is EnemyBase and is_instance_valid(child):
				var eb: EnemyBase = child as EnemyBase
				if eb.is_elite():
					seen_elite_ids[eb.get_instance_id()] = true
				else:
					non_elites.append(eb)
		if s2.enemies_root.get_child_count() >= 10:
			for eb: EnemyBase in non_elites:
				eb.release_to_pool()
		t += step_dt

	assert_gte(seen_elite_ids.size(), 3, "S2 (112.5s) on Nightmare must spawn >= 3 elites before boss")
	assert_lte(seen_elite_ids.size(), 4, "S2 (112.5s) on Nightmare must spawn <= 4 elites before boss")


func test_t2_ds_10_spawn_cap_minimum_ceiling_under_easy_and_negative_curse() -> void:
	SceneRouter.set_selected_difficulty("easy")
	var s1: S1RdCenterMission = mount_s1_active_combat()
	await step_physics_frames(2)
	s1.sam.set_attacks_enabled(false)
	s1.set("_chaser_flock_timer", 99999.0)
	s1.run_state.elapsed_time = 10.0

	for _step: int in range(250):
		s1.call("_process_spawning", 0.2)
	var easy_count: int = s1.enemies_root.get_child_count()
	assert_gte(easy_count, 1)
	assert_lte(easy_count, 22, "Easy cap must never exceed ceili(18 * 1.4 * 0.85) = 22")
	var timer_val: float = float(s1.get("_spawn_timer"))
	assert_true(is_finite(timer_val) and timer_val > 0.0)

	# Release all and verify negative curse (0.5x) + Easy (0.85x) stays >= 1 and <= 11
	for child: Node in s1.enemies_root.get_children():
		if child is EnemyBase:
			(child as EnemyBase).release_to_pool()
	await step_process_frames(2)
	s1.run_state.temp_modifiers["curse_pct"] = -0.5
	for _step: int in range(250):
		s1.call("_process_spawning", 0.2)
	var neg_curse_count: int = s1.enemies_root.get_child_count()
	assert_gte(neg_curse_count, 1)
	assert_lte(neg_curse_count, 11, "Easy + 0.5x curse cap must never exceed 11")


func test_t2_ds_11_level_up_overflow_preserves_difficulty_xp_remainder() -> void:
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s1", 1, "hard")
	var needed: int = rs.xp_to_next
	var leveled: bool = rs.add_xp(needed)
	assert_true(leveled, "Granting xp_to_next on Hard (1.2x) must level up")
	assert_eq(rs.level, 2)
	var expected_remainder: int = int(floorf(float(needed) * 1.2)) - needed
	assert_eq(rs.xp, expected_remainder, "Difficulty-scaled XP overflow must preserve exact remainder after level-up")
