extends TestBase

## Tier 1 Feature Tests: F1 (Difficulty Config & SceneRouter) + F2 (RunState & S1->S2 Carry-Over)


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


func test_t1_dr_01_scene_router_default_and_order() -> void:
	var expected_order: Array[String] = ["easy", "normal", "hard", "nightmare"]
	assert_eq(SceneRouter.DIFFICULTY_ORDER, expected_order, "DIFFICULTY_ORDER must list easy, normal, hard, nightmare")
	assert_eq(SceneRouter.get_selected_difficulty(), "normal", "Default selected difficulty must be normal")
	var all_diffs: Array[Dictionary] = SceneRouter.get_all_difficulties()
	assert_eq(all_diffs.size(), 4, "get_all_difficulties() must return all 4 difficulty tiers")
	var expected_short: Array[String] = ["Dễ", "Bình Thường", "Khó", "Ác Mộng"]
	for i: int in range(expected_order.size()):
		assert_true(SceneRouter.is_valid_difficulty(expected_order[i]), "Tier %s must be valid" % expected_order[i])
		assert_eq(str(all_diffs[i].get("short_label", "")), expected_short[i], "get_all_difficulties()[%d] must match order" % i)


func test_t1_dr_02_scene_router_exact_easy_and_normal_configs() -> void:
	var easy: Dictionary = SceneRouter.get_difficulty_config("easy")
	assert_eq(str(easy.get("label", "")), "Dễ (Thử Nghiệm)")
	assert_eq(str(easy.get("short_label", "")), "Dễ")
	assert_almost_eq(float(easy.get("enemy_hp_mult", 0.0)), 0.75, 0.0001)
	assert_almost_eq(float(easy.get("boss_hp_mult", 0.0)), 0.75, 0.0001)
	assert_almost_eq(float(easy.get("damage_mult", 0.0)), 0.75, 0.0001)
	assert_almost_eq(float(easy.get("enemy_speed_mult", 0.0)), 0.9, 0.0001)
	assert_almost_eq(float(easy.get("spawn_rate_mult", 0.0)), 0.85, 0.0001)
	assert_eq(int(easy.get("min_elites", 0)), 1)
	assert_eq(int(easy.get("max_elites", 0)), 1)
	assert_almost_eq(float(easy.get("xp_gain_mult", 0.0)), 1.15, 0.0001)

	var normal: Dictionary = SceneRouter.get_difficulty_config("normal")
	assert_eq(str(normal.get("label", "")), "Bình Thường (Chuẩn)")
	assert_eq(str(normal.get("short_label", "")), "Bình Thường")
	assert_almost_eq(float(normal.get("enemy_hp_mult", 0.0)), 1.0, 0.0001)
	assert_almost_eq(float(normal.get("boss_hp_mult", 0.0)), 1.0, 0.0001)
	assert_almost_eq(float(normal.get("damage_mult", 0.0)), 1.0, 0.0001)
	assert_almost_eq(float(normal.get("enemy_speed_mult", 0.0)), 1.0, 0.0001)
	assert_almost_eq(float(normal.get("spawn_rate_mult", 0.0)), 1.0, 0.0001)
	assert_eq(int(normal.get("min_elites", 0)), 1)
	assert_eq(int(normal.get("max_elites", 0)), 2)
	assert_almost_eq(float(normal.get("xp_gain_mult", 0.0)), 1.0, 0.0001)


func test_t1_dr_03_scene_router_exact_hard_and_nightmare_configs() -> void:
	var hard: Dictionary = SceneRouter.get_difficulty_config("hard")
	assert_eq(str(hard.get("label", "")), "Khó (Quá Tải)")
	assert_eq(str(hard.get("short_label", "")), "Khó")
	assert_almost_eq(float(hard.get("enemy_hp_mult", 0.0)), 1.35, 0.0001)
	assert_almost_eq(float(hard.get("boss_hp_mult", 0.0)), 1.4, 0.0001)
	assert_almost_eq(float(hard.get("damage_mult", 0.0)), 1.25, 0.0001)
	assert_almost_eq(float(hard.get("enemy_speed_mult", 0.0)), 1.12, 0.0001)
	assert_almost_eq(float(hard.get("spawn_rate_mult", 0.0)), 1.25, 0.0001)
	assert_eq(int(hard.get("min_elites", 0)), 2)
	assert_eq(int(hard.get("max_elites", 0)), 3)
	assert_almost_eq(float(hard.get("xp_gain_mult", 0.0)), 1.2, 0.0001)

	var nightmare: Dictionary = SceneRouter.get_difficulty_config("nightmare")
	assert_eq(str(nightmare.get("label", "")), "Ác Mộng (Hủy Diệt)")
	assert_eq(str(nightmare.get("short_label", "")), "Ác Mộng")
	assert_almost_eq(float(nightmare.get("enemy_hp_mult", 0.0)), 1.8, 0.0001)
	assert_almost_eq(float(nightmare.get("boss_hp_mult", 0.0)), 2.0, 0.0001)
	assert_almost_eq(float(nightmare.get("damage_mult", 0.0)), 1.6, 0.0001)
	assert_almost_eq(float(nightmare.get("enemy_speed_mult", 0.0)), 1.25, 0.0001)
	assert_almost_eq(float(nightmare.get("spawn_rate_mult", 0.0)), 1.5, 0.0001)
	assert_eq(int(nightmare.get("min_elites", 0)), 3)
	assert_eq(int(nightmare.get("max_elites", 0)), 4)
	assert_almost_eq(float(nightmare.get("xp_gain_mult", 0.0)), 1.4, 0.0001)


func test_t1_dr_04_scene_router_set_and_get_all_four_tiers() -> void:
	for d: String in ["easy", "normal", "hard", "nightmare"]:
		SceneRouter.set_selected_difficulty(d)
		assert_eq(SceneRouter.get_selected_difficulty(), d, "get_selected_difficulty() must return %s" % d)
		assert_eq(SceneRouter.selected_difficulty, d, "selected_difficulty field must equal %s" % d)


func test_t1_dr_05_scene_router_preserves_difficulty_across_start_mission_retry() -> void:
	SceneRouter.set_selected_difficulty("nightmare")
	SceneRouter.start_mission("s1")
	await step_process_frames(3)
	assert_eq(SceneRouter.get_selected_difficulty(), "nightmare", "start_mission('s1') must preserve selected difficulty")
	var first_scene: Node = get_tree().current_scene
	assert_not_null(first_scene)
	if first_scene != null:
		var rs1: RunState = first_scene.get("run_state") as RunState
		assert_not_null(rs1)
		if rs1 != null:
			assert_eq(rs1.difficulty_id, "nightmare")

	# Retry same mission
	get_tree().paused = false
	SceneRouter.start_mission("s1")
	await step_process_frames(3)
	assert_eq(SceneRouter.get_selected_difficulty(), "nightmare", "Retry start_mission('s1') must preserve selected difficulty")
	var retry_scene: Node = get_tree().current_scene
	assert_not_null(retry_scene)
	if retry_scene != null:
		var rs2: RunState = retry_scene.get("run_state") as RunState
		assert_not_null(rs2)
		if rs2 != null:
			assert_eq(rs2.difficulty_id, "nightmare")


func test_t1_dr_06_run_state_reads_scene_router_difficulty_on_reset() -> void:
	SceneRouter.set_selected_difficulty("hard")
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s1", 42)
	assert_eq(rs.difficulty_id, "hard", "RunState.reset_for_mission with empty difficulty must read SceneRouter")
	assert_almost_eq(float(rs.get_difficulty_config().get("boss_hp_mult", 0.0)), 1.4, 0.0001)


func test_t1_dr_07_run_state_explicit_difficulty_override_on_reset() -> void:
	SceneRouter.set_selected_difficulty("easy")
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s1", 99, "nightmare")
	assert_eq(rs.difficulty_id, "nightmare", "Explicit p_difficulty_id must override SceneRouter")
	assert_almost_eq(float(rs.get_difficulty_config().get("xp_gain_mult", 0.0)), 1.4, 0.0001)
	assert_eq(SceneRouter.get_selected_difficulty(), "easy", "RunState explicit override must not mutate SceneRouter")


func test_t1_dr_08_run_state_continue_into_mission_preserves_difficulty() -> void:
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s1", 12, "nightmare")
	rs.add_xp(300)
	rs.kills = 25
	rs.elapsed_time = 120.0
	rs.continue_into_mission("s2")
	assert_eq(rs.mission_id, "s2")
	assert_eq(rs.difficulty_id, "nightmare", "continue_into_mission('s2') must preserve difficulty_id")
	assert_almost_eq(rs.elapsed_time, 0.0, 0.0001)
	assert_eq(rs.kills, 25)
	assert_almost_eq(float(rs.get_difficulty_config().get("enemy_hp_mult", 0.0)), 1.8, 0.0001)


func test_t1_dr_09_s1_to_s2_chained_transition_carries_difficulty() -> void:
	SceneRouter.set_selected_difficulty("hard")
	var s1: S1RdCenterMission = mount_s1_active_combat()
	await step_physics_frames(2)
	assert_not_null(s1)
	if s1 == null:
		return
	s1.run_state.add_xp(s1.run_state.xp_to_next)
	s1.run_state.kills = 33
	var carried_level: int = s1.run_state.level
	assert_gte(carried_level, 2)

	var carried_state: RunState = s1.run_state
	s1.queue_free()
	_mounted_nodes.erase(s1)
	SceneRouter.transition_to_chained_mission("s2", carried_state)
	await step_process_frames(3)

	var s2: Node = get_tree().current_scene
	assert_not_null(s2, "Chained transition must load S2 scene")
	if s2 == null:
		return
	await step_physics_frames(2)
	var s2_rs: RunState = s2.get("run_state") as RunState
	assert_not_null(s2_rs)
	if s2_rs != null:
		assert_eq(s2_rs.mission_id, "s2")
		assert_eq(s2_rs.difficulty_id, "hard", "S1->S2 chained transition must preserve difficulty_id")
		assert_eq(s2_rs.level, carried_level)
		assert_eq(s2_rs.kills, 33)


func test_t1_dr_10_navigation_to_menus_retains_scene_router_difficulty() -> void:
	SceneRouter.set_selected_difficulty("easy")
	SceneRouter.go_to_mission_select()
	await step_process_frames(2)
	assert_eq(SceneRouter.get_selected_difficulty(), "easy", "Navigating to MissionSelect must retain difficulty")
	SceneRouter.go_to_main_menu()
	await step_process_frames(2)
	assert_eq(SceneRouter.get_selected_difficulty(), "easy", "Navigating to MainMenu must retain difficulty")
