extends TestBase

## Tier 1 Feature Tests: F3 (Enemy & Boss HP/Damage/Speed Scaling) + F4 (Spawn Rate, Elites, XP Gain)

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


func _simulate_elites_for_mission(mission: Node, total_duration: float, step_dt: float = 0.2) -> int:
	var rs: RunState = mission.get("run_state") as RunState
	var enemies_root: Node = mission.get("enemies_root") as Node
	var sam_node: SamPlayer = mission.get("sam") as SamPlayer
	if sam_node != null:
		sam_node.set_attacks_enabled(false)
	mission.set("_chaser_flock_timer", 99999.0)

	var seen_elite_ids: Dictionary = {}
	var t: float = 0.0
	while t < total_duration:
		rs.elapsed_time = t
		mission.call("_update_wave_index")
		mission.call("_process_spawning", step_dt)
		if enemies_root != null:
			var non_elites: Array[EnemyBase] = []
			for child: Node in enemies_root.get_children():
				if child is EnemyBase and is_instance_valid(child):
					var eb: EnemyBase = child as EnemyBase
					if eb.is_elite():
						seen_elite_ids[eb.get_instance_id()] = true
					else:
						non_elites.append(eb)
			if enemies_root.get_child_count() >= 10:
				for eb: EnemyBase in non_elites:
					eb.release_to_pool()
		t += step_dt
	return seen_elite_ids.size()


func test_t1_ds_01_enemy_hp_scales_across_all_4_difficulties() -> void:
	var tiers: Dictionary = {
		"easy": 0.75,
		"normal": 1.0,
		"hard": 1.35,
		"nightmare": 1.8
	}
	var turret_data: EnemyData = CampaignCatalog.get_enemy("enemy_turret_probe")
	assert_not_null(turret_data)
	for diff_id: String in tiers.keys():
		var mult: float = float(tiers[diff_id])
		SceneRouter.set_selected_difficulty(diff_id)
		var s1: S1RdCenterMission = mount_s1_active_combat()
		await step_physics_frames(2)
		var enemy: EnemyBase = s1.spawn_pooled_enemy(turret_data, s1.sam.global_position + Vector2(360.0, 0.0))
		assert_not_null(enemy)
		if enemy != null:
			var expected_hp: float = turret_data.max_hp * mult
			assert_almost_eq(enemy.max_hp, expected_hp, 0.05, "Enemy max_hp must scale by %.2fx on %s" % [mult, diff_id])
			assert_almost_eq(enemy.hp, expected_hp, 0.05, "Enemy hp must scale by %.2fx on %s" % [mult, diff_id])
		await _free_mounted(s1)


func test_t1_ds_02_boss_hp_scales_across_all_3_bosses() -> void:
	var tiers: Dictionary = {
		"easy": 0.75,
		"normal": 1.0,
		"hard": 1.4,
		"nightmare": 2.0
	}
	for diff_id: String in tiers.keys():
		var mult: float = float(tiers[diff_id])
		SceneRouter.set_selected_difficulty(diff_id)

		# 1. HTC M7 Boss (S1: 1040.0 base)
		var s1: S1RdCenterMission = mount_s1_active_combat()
		await step_physics_frames(2)
		s1.run_state.elapsed_time = s1.mission_data.duration_sec + 0.5
		await step_physics_frames(2)
		var htc: HtcM7Boss = s1.get("_htc_m7_boss") as HtcM7Boss
		assert_not_null(htc, "HTC M7 must spawn in S1 on %s" % diff_id)
		if htc != null:
			assert_almost_eq(htc.max_hp, 1040.0 * mult, 0.1, "HTC M7 max_hp on %s" % diff_id)
			assert_almost_eq(htc.hp, 1040.0 * mult, 0.1, "HTC M7 hp on %s" % diff_id)
		await _free_mounted(s1)

		# 2. Neo Boss (S2: 2520.0 base)
		var s2: S2RdCenterMission = mount_scene(S2_SCENE) as S2RdCenterMission
		await step_physics_frames(2)
		var neo: NeoBoss = s2.spawn_boss_neo()
		assert_not_null(neo, "NeoBoss must spawn in S2 on %s" % diff_id)
		if neo != null:
			assert_almost_eq(neo.max_hp, 2520.0 * mult, 0.1, "NeoBoss max_hp on %s" % diff_id)
			assert_almost_eq(neo.hp, 2520.0 * mult, 0.1, "NeoBoss hp on %s" % diff_id)
		await _free_mounted(s2)

		# 3. Dragon Bridge Boss (S5: 720.0 base)
		var s5: S5DragonBridgeMission = mount_scene(S5_SCENE) as S5DragonBridgeMission
		await step_physics_frames(2)
		await _clear_modals_for_combat(s5)
		var dragon: DragonBridgeBoss = s5.spawn_dragon_boss()
		assert_not_null(dragon, "DragonBridgeBoss must spawn in S5 on %s" % diff_id)
		if dragon != null:
			assert_almost_eq(dragon.max_hp, 720.0 * mult, 0.1, "DragonBridgeBoss max_hp on %s" % diff_id)
			assert_almost_eq(dragon.hp, 720.0 * mult, 0.1, "DragonBridgeBoss hp on %s" % diff_id)
		await _clear_modals_for_combat(s5)
		await _free_mounted(s5)


func test_t1_ds_03_enemy_contact_and_projectile_damage_scales() -> void:
	var tiers: Dictionary = {
		"easy": 0.75,
		"normal": 1.0,
		"nightmare": 1.6
	}
	var heavy_data: EnemyData = CampaignCatalog.get_enemy("enemy_chassis_heavy")
	var turret_data: EnemyData = CampaignCatalog.get_enemy("enemy_turret_probe")
	assert_not_null(heavy_data)
	assert_not_null(turret_data)

	for diff_id: String in tiers.keys():
		var mult: float = float(tiers[diff_id])
		SceneRouter.set_selected_difficulty(diff_id)

		# Part A: Contact damage via enemy_chassis_heavy (15.0 base)
		var s1_contact: S1RdCenterMission = mount_s1_active_combat()
		await step_physics_frames(2)
		s1_contact.sam.set_attacks_enabled(false)
		s1_contact.set("_spawn_timer", 999.0)
		s1_contact.set("_chaser_flock_timer", 999.0)
		assert_almost_eq(float(s1_contact.run_state.get_computed_stats().get("armor", 0.0)), 0.0, 0.001)
		s1_contact.sam.global_position = Vector2.ZERO
		var heavy: EnemyBase = s1_contact.spawn_pooled_enemy(heavy_data, Vector2(10.0, 0.0))
		assert_not_null(heavy)
		var hp_before_contact: float = s1_contact.run_state.hp
		await step_physics_frames(2)
		var contact_delta: float = hp_before_contact - s1_contact.run_state.hp
		assert_almost_eq(contact_delta, heavy_data.contact_damage * mult, 0.05, "Heavy contact damage delta on %s" % diff_id)
		await _free_mounted(s1_contact)

		# Part B: Ranged EnemyProjectile damage via enemy_turret_probe (10.0 base)
		var s1_proj: S1RdCenterMission = mount_s1_active_combat()
		await step_physics_frames(2)
		s1_proj.sam.set_attacks_enabled(false)
		s1_proj.set("_spawn_timer", 999.0)
		s1_proj.set("_chaser_flock_timer", 999.0)
		s1_proj.sam.global_position = Vector2.ZERO
		var turret: EnemyBase = s1_proj.spawn_pooled_enemy(turret_data, Vector2(64.0, 0.0))
		assert_not_null(turret)
		turret.set("_fire_timer", 0.01)
		turret.set("_telegraph_duration", 0.05)
		var hp_before_proj: float = s1_proj.run_state.hp
		for _f: int in range(40):
			await step_physics_frames(1)
			if s1_proj.run_state.hp < hp_before_proj:
				break
		var proj_delta: float = hp_before_proj - s1_proj.run_state.hp
		assert_almost_eq(proj_delta, (turret_data.contact_damage + 2.0) * mult, 0.05, "EnemyProjectile damage delta on %s" % diff_id)
		await _free_mounted(s1_proj)


func test_t1_ds_04_boss_attack_and_hazard_damage_scales() -> void:
	var tiers: Dictionary = {
		"easy": 0.75,
		"nightmare": 1.6
	}
	for diff_id: String in tiers.keys():
		var mult: float = float(tiers[diff_id])
		SceneRouter.set_selected_difficulty(diff_id)

		# 1. HTC M7 contact (14.0) & HtcM7Shockwave (18.0)
		var s1: S1RdCenterMission = mount_s1_active_combat()
		await step_physics_frames(2)
		s1.sam.set_attacks_enabled(false)
		s1.set("_spawn_timer", 999.0)
		s1.set("_chaser_flock_timer", 999.0)
		s1.call("_spawn_htc_m7_boss")
		var htc: HtcM7Boss = s1.get("_htc_m7_boss") as HtcM7Boss
		assert_not_null(htc)
		htc.global_position = s1.sam.global_position + Vector2(360.0, 0.0)
		await step_physics_frames(1)
		var hp_before: float = s1.run_state.hp
		htc.global_position = s1.sam.global_position
		await step_physics_frames(3)
		assert_almost_eq(hp_before - s1.run_state.hp, 14.0 * mult, 0.1, "HTC M7 contact damage on %s" % diff_id)

		s1.sam.set("_invuln_timer", 0.0)
		s1.run_state.hp = s1.run_state.max_hp
		htc.global_position = s1.sam.global_position + Vector2(140.0, 0.0)
		hp_before = s1.run_state.hp
		htc.call("_perform_slam_impact")
		htc.global_position = Vector2(900.0, 900.0)
		htc.set_physics_process(false)
		for _f: int in range(45):
			await step_physics_frames(1)
			if s1.run_state.hp < hp_before:
				break
		assert_almost_eq(hp_before - s1.run_state.hp, 18.0 * mult, 0.1, "HtcM7Shockwave damage on %s" % diff_id)
		await _free_mounted(s1)

		# 2. Neo Boss contact (12.0) & NeoSlashWave (15.0)
		var s2: S2RdCenterMission = mount_scene(S2_SCENE) as S2RdCenterMission
		await step_physics_frames(2)
		s2.sam.set_attacks_enabled(false)
		s2.set("_spawn_timer", 999.0)
		s2.set("_chaser_flock_timer", 999.0)
		var neo: NeoBoss = s2.spawn_boss_neo()
		assert_not_null(neo)
		neo.global_position = s2.sam.global_position + Vector2(360.0, 0.0)
		await step_physics_frames(1)
		hp_before = s2.run_state.hp
		neo.global_position = s2.sam.global_position
		await step_physics_frames(3)
		assert_almost_eq(hp_before - s2.run_state.hp, 12.0 * mult, 0.1, "NeoBoss contact damage on %s" % diff_id)

		s2.sam.set("_invuln_timer", 0.0)
		s2.run_state.hp = s2.run_state.max_hp
		neo.global_position = s2.sam.global_position + Vector2(-120.0, 0.0)
		hp_before = s2.run_state.hp
		neo.call("_fire_slash_wave_fan", Vector2.RIGHT)
		neo.global_position = Vector2(900.0, 900.0)
		neo.set_physics_process(false)
		for _f: int in range(45):
			await step_physics_frames(1)
			if s2.run_state.hp < hp_before:
				break
		assert_almost_eq(hp_before - s2.run_state.hp, 15.0 * mult, 0.1, "NeoSlashWave damage on %s" % diff_id)
		await _free_mounted(s2)

		# 3. Dragon Bridge Boss contact (15.0) & DragonFireWave (16.0)
		var s5: S5DragonBridgeMission = mount_scene(S5_SCENE) as S5DragonBridgeMission
		await step_physics_frames(2)
		await _clear_modals_for_combat(s5)
		s5.sam.set_attacks_enabled(false)
		s5.set("_spawn_timer", 999.0)
		s5.set("_chaser_flock_timer", 999.0)
		var dragon: DragonBridgeBoss = s5.spawn_dragon_boss()
		await _clear_modals_for_combat(s5)
		assert_not_null(dragon)
		dragon.global_position = s5.sam.global_position + Vector2(360.0, 0.0)
		await step_physics_frames(1)
		hp_before = s5.run_state.hp
		dragon.global_position = s5.sam.global_position
		await step_physics_frames(3)
		assert_almost_eq(hp_before - s5.run_state.hp, 15.0 * mult, 0.1, "DragonBridgeBoss contact damage on %s" % diff_id)

		s5.sam.set("_invuln_timer", 0.0)
		s5.run_state.hp = s5.run_state.max_hp
		dragon.global_position = s5.sam.global_position + Vector2(-140.0, 0.0)
		hp_before = s5.run_state.hp
		dragon.call("_fire_dragon_breath_fan", Vector2.RIGHT)
		dragon.global_position = Vector2(900.0, 400.0)
		dragon.set_physics_process(false)
		for _f: int in range(45):
			await step_physics_frames(1)
			if s5.run_state.hp < hp_before:
				break
		assert_almost_eq(hp_before - s5.run_state.hp, 16.0 * mult, 0.1, "DragonFireWave damage on %s" % diff_id)
		await _free_mounted(s5)


func test_t1_ds_05_enemy_speed_scales_across_all_4_difficulties() -> void:
	var tiers: Dictionary = {
		"easy": 0.9,
		"normal": 1.0,
		"hard": 1.12,
		"nightmare": 1.25
	}
	var runner_data: EnemyData = CampaignCatalog.get_enemy("enemy_spark_runner")
	assert_not_null(runner_data)
	for diff_id: String in tiers.keys():
		var mult: float = float(tiers[diff_id])
		SceneRouter.set_selected_difficulty(diff_id)
		var s1: S1RdCenterMission = mount_s1_active_combat()
		await step_physics_frames(2)
		s1.sam.set_attacks_enabled(false)
		s1.set("_spawn_timer", 999.0)
		s1.set("_chaser_flock_timer", 999.0)
		s1.sam.global_position = Vector2.ZERO
		var runner: EnemyBase = s1.spawn_pooled_enemy(runner_data, Vector2(500.0, 0.0))
		assert_not_null(runner)
		var total_dist: float = 0.0
		var total_dt: float = 0.0
		for _f: int in range(20):
			var prev_pos: Vector2 = runner.global_position
			await step_physics_frames(1)
			total_dist += runner.global_position.distance_to(prev_pos)
			total_dt += runner.get_physics_process_delta_time()
		var measured_speed: float = total_dist / maxf(0.001, total_dt)
		assert_almost_eq(measured_speed, runner_data.move_speed * mult, 3.0, "Runner speed on %s" % diff_id)
		await _free_mounted(s1)


func test_t1_ds_06_player_weapon_damage_not_scaled_by_difficulty() -> void:
	var heavy_data: EnemyData = CampaignCatalog.get_enemy("enemy_chassis_heavy")
	assert_not_null(heavy_data)
	for diff_id: String in ["easy", "nightmare"]:
		SceneRouter.set_selected_difficulty(diff_id)
		var s1: S1RdCenterMission = mount_s1_active_combat()
		await step_physics_frames(2)
		s1.set("_spawn_timer", 999.0)
		s1.set("_chaser_flock_timer", 999.0)
		var heavy: EnemyBase = s1.spawn_pooled_enemy(heavy_data, s1.sam.global_position + Vector2(40.0, 0.0))
		assert_not_null(heavy)
		var hp_before: float = heavy.hp
		s1.sam.crowbar_weapon.set("_cooldown_timer", 0.01)
		await step_physics_frames(3)
		assert_almost_eq(hp_before - heavy.hp, 22.0, 0.05, "Sam Crowbar damage must stay 22.0 on %s" % diff_id)
		await _free_mounted(s1)


func test_t1_ds_07_spawn_rate_and_max_active_density_scale() -> void:
	var caps: Dictionary = {}
	var spawns_10s: Dictionary = {}
	for diff_id: String in ["easy", "normal", "hard", "nightmare"]:
		SceneRouter.set_selected_difficulty(diff_id)
		var s1: S1RdCenterMission = mount_s1_active_combat()
		await step_physics_frames(2)
		s1.sam.set_attacks_enabled(false)
		s1.set("_chaser_flock_timer", 99999.0)
		s1.run_state.elapsed_time = 10.0

		for step: int in range(600):
			s1.call("_process_spawning", 0.1)
			if step == 99:
				spawns_10s[diff_id] = s1.enemies_root.get_child_count()
		caps[diff_id] = s1.enemies_root.get_child_count()
		await _free_mounted(s1)

	assert_eq(int(caps["easy"]), 22, "Easy max active density cap for S1 wave 1 must equal 22")
	assert_eq(int(caps["normal"]), 26, "Normal max active density cap for S1 wave 1 must equal 26")
	assert_eq(int(caps["hard"]), 32, "Hard max active density cap for S1 wave 1 must equal 32")
	assert_eq(int(caps["nightmare"]), 38, "Nightmare max active density cap for S1 wave 1 must equal 38")
	assert_lt(int(spawns_10s["easy"]), int(spawns_10s["normal"]), "Spawn rate Easy < Normal")
	assert_lt(int(spawns_10s["normal"]), int(spawns_10s["hard"]), "Spawn rate Normal < Hard")
	assert_lt(int(spawns_10s["hard"]), int(spawns_10s["nightmare"]), "Spawn rate Hard < Nightmare")


func test_t1_ds_08_max_elites_easy_equals_1() -> void:
	SceneRouter.set_selected_difficulty("easy")
	var s1: S1RdCenterMission = mount_s1_active_combat()
	await step_physics_frames(2)
	var elite_count: int = _simulate_elites_for_mission(s1, 155.0)
	assert_eq(elite_count, 1, "Easy mode must spawn exactly 1 elite on S1")
	await _free_mounted(s1)


func test_t1_ds_09_max_elites_normal_hard_nightmare_ranges() -> void:
	var expected_ranges: Dictionary = {
		"normal": [1, 2],
		"hard": [2, 3],
		"nightmare": [3, 4]
	}
	for diff_id: String in expected_ranges.keys():
		var bounds: Array = expected_ranges[diff_id] as Array
		SceneRouter.set_selected_difficulty(diff_id)
		var s1: S1RdCenterMission = mount_s1_active_combat()
		await step_physics_frames(2)
		var elite_count: int = _simulate_elites_for_mission(s1, 155.0)
		assert_gte(elite_count, int(bounds[0]), "%s must spawn at least %d elites" % [diff_id, int(bounds[0])])
		assert_lte(elite_count, int(bounds[1]), "%s must spawn at most %d elites" % [diff_id, int(bounds[1])])
		await _free_mounted(s1)


func test_t1_ds_10_xp_gain_multiplier_across_all_4_difficulties() -> void:
	var expected_xp: Dictionary = {
		"easy": 23,
		"normal": 20,
		"hard": 24,
		"nightmare": 28
	}
	for diff_id: String in expected_xp.keys():
		var rs: RunState = RunState.new()
		rs.reset_for_mission("s1", 1, diff_id)
		var leveled: bool = rs.add_xp(20)
		assert_false(leveled, "20 base XP must stay below level 2 threshold (60)")
		assert_eq(rs.xp, int(expected_xp[diff_id]), "20 base XP on %s must yield %d" % [diff_id, int(expected_xp[diff_id])])


func test_t1_ds_11_xp_gem_in_mission_applies_difficulty_xp_mult() -> void:
	SceneRouter.set_selected_difficulty("nightmare")
	var s1: S1RdCenterMission = mount_s1_active_combat()
	await step_physics_frames(2)
	assert_eq(s1.run_state.xp, 0)
	s1.call("_spawn_xp_gem", s1.sam.global_position, 10)
	await step_physics_frames(6)
	assert_eq(s1.run_state.xp, 14, "10 XP gem in Nightmare mission (1.4x) must grant 14 XP")
