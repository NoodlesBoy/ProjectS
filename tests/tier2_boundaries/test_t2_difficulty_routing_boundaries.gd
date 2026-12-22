extends TestBase

## Tier 2 Boundary & Corner Cases: F1 (Difficulty Config & SceneRouter) + F2 (RunState & Carry-Over)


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


func test_t2_dr_01_invalid_difficulty_ids_coerce_to_normal() -> void:
	var normal_cfg: Dictionary = SceneRouter.get_difficulty_config("normal")
	var bad_ids: Array[String] = ["", "NIGHTMARE", "Easy", "  normal ", "insane", "s1"]
	for bad: String in bad_ids:
		assert_false(SceneRouter.is_valid_difficulty(bad), "Invalid id '%s' must fail is_valid_difficulty" % bad)
		SceneRouter.set_selected_difficulty("hard")
		SceneRouter.set_selected_difficulty(bad)
		assert_eq(SceneRouter.get_selected_difficulty(), "normal", "Invalid id '%s' must coerce to 'normal'" % bad)
		assert_eq(SceneRouter.get_difficulty_config(bad), normal_cfg, "get_difficulty_config('%s') must return normal config" % bad)


func test_t2_dr_02_difficulty_config_returned_dict_is_defensive_copy() -> void:
	var cfg: Dictionary = SceneRouter.get_difficulty_config("hard")
	cfg["enemy_hp_mult"] = 999.0
	cfg["label"] = "Corrupted"
	var fresh: Dictionary = SceneRouter.get_difficulty_config("hard")
	assert_almost_eq(float(fresh.get("enemy_hp_mult", 0.0)), 1.35, 0.0001, "Mutating returned config dict must not corrupt SceneRouter")
	assert_eq(str(fresh.get("label", "")), "Khó (Quá Tải)")

	var all_diffs: Array[Dictionary] = SceneRouter.get_all_difficulties()
	all_diffs[0]["enemy_hp_mult"] = 888.0
	assert_almost_eq(float(SceneRouter.get_difficulty_config("easy").get("enemy_hp_mult", 0.0)), 0.75, 0.0001)


func test_t2_dr_03_test_base_resets_difficulty_between_tests() -> void:
	assert_eq(SceneRouter.get_selected_difficulty(), "normal", "TestBase must start each test with normal difficulty")
	SceneRouter.set_selected_difficulty("nightmare")
	assert_eq(SceneRouter.get_selected_difficulty(), "nightmare")
	await super.before_each()
	assert_eq(SceneRouter.get_selected_difficulty(), "normal", "TestBase.before_each() must reset SceneRouter difficulty to normal")


func test_t2_dr_04_invalid_mission_id_start_mission_preserves_difficulty() -> void:
	SceneRouter.set_selected_difficulty("hard")
	SceneRouter.start_mission("nonexistent_99")
	await step_process_frames(3)
	assert_eq(SceneRouter.get_selected_difficulty(), "hard", "Invalid mission fallback must preserve selected difficulty")
	var current: Node = get_tree().current_scene
	assert_not_null(current)
	if current != null:
		assert_eq(current.scene_file_path, SceneRouter.MISSION_SELECT_SCENE)


func test_t2_dr_05_difficulty_multipliers_strict_monotonic_bounds() -> void:
	var configs: Array[Dictionary] = []
	for d: String in SceneRouter.DIFFICULTY_ORDER:
		configs.append(SceneRouter.get_difficulty_config(d))
	assert_eq(configs.size(), 4)

	for i: int in range(3):
		assert_lt(float(configs[i]["enemy_hp_mult"]), float(configs[i + 1]["enemy_hp_mult"]), "enemy_hp_mult strictly increasing")
		assert_lt(float(configs[i]["boss_hp_mult"]), float(configs[i + 1]["boss_hp_mult"]), "boss_hp_mult strictly increasing")
		assert_lt(float(configs[i]["damage_mult"]), float(configs[i + 1]["damage_mult"]), "damage_mult strictly increasing")
		assert_lt(float(configs[i]["enemy_speed_mult"]), float(configs[i + 1]["enemy_speed_mult"]), "enemy_speed_mult strictly increasing")
		assert_lt(float(configs[i]["spawn_rate_mult"]), float(configs[i + 1]["spawn_rate_mult"]), "spawn_rate_mult strictly increasing")
		assert_lte(int(configs[i]["max_elites"]), int(configs[i + 1]["max_elites"]), "max_elites non-decreasing")

	for c: Dictionary in configs:
		assert_gte(int(c["min_elites"]), 1)
		assert_lte(int(c["min_elites"]), int(c["max_elites"]))


func test_t2_dr_06_run_state_invalid_explicit_difficulty_falls_back_to_normal() -> void:
	SceneRouter.set_selected_difficulty("hard")
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s1", 1, "bogus_tier")
	assert_eq(rs.difficulty_id, "normal", "Invalid explicit difficulty must fall back to normal")
	assert_almost_eq(float(rs.get_difficulty_config().get("enemy_hp_mult", 0.0)), 1.0, 0.0001)

	rs.reset_for_mission("s1", 2, "NIGHTMARE")
	assert_eq(rs.difficulty_id, "normal", "Case-mismatched explicit difficulty must fall back to normal")


func test_t2_dr_07_run_state_continue_into_mission_clamps_hp_and_preserves_diff() -> void:
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s1", 5, "nightmare")
	rs.hp = 9999.0
	rs.temp_modifiers["damage_pct"] = 0.5
	rs.elapsed_time = 150.0
	rs.wave_index = 2
	rs.continue_into_mission("s2")
	assert_eq(rs.difficulty_id, "nightmare")
	assert_almost_eq(rs.hp, rs.max_hp, 0.01, "HP above max_hp must clamp down to max_hp")
	assert_true(rs.temp_modifiers.is_empty(), "temp_modifiers must clear on transition")
	assert_almost_eq(rs.elapsed_time, 0.0, 0.0001)
	assert_eq(rs.wave_index, 0)

	rs.hp = 0.0
	rs.continue_into_mission("s2")
	assert_eq(rs.difficulty_id, "nightmare")
	assert_almost_eq(rs.hp, 1.0, 0.01, "HP <= 0 must clamp up to 1.0 on transition")


func test_t2_dr_08_consume_carried_run_state_clears_pending_once() -> void:
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s1", 10, "easy")
	SceneRouter.transition_to_chained_mission("s2", rs)
	var first: RunState = SceneRouter.consume_carried_run_state()
	assert_not_null(first)
	if first != null:
		assert_eq(first.difficulty_id, "easy")
	var second: RunState = SceneRouter.consume_carried_run_state()
	assert_null(second, "Second consume_carried_run_state() must return null")
	await step_process_frames(2)


func test_t2_dr_09_menu_navigation_clears_carried_run_state_keeps_difficulty() -> void:
	SceneRouter.set_selected_difficulty("nightmare")
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s1", 7, "nightmare")
	SceneRouter.pending_carried_run_state = rs
	SceneRouter.go_to_settings()
	await step_process_frames(2)
	assert_null(SceneRouter.consume_carried_run_state(), "Menu navigation must clear pending_carried_run_state")
	assert_eq(SceneRouter.get_selected_difficulty(), "nightmare", "Menu navigation must retain selected_difficulty")


func test_t2_dr_10_s2_direct_start_without_hatch_uses_scene_router_difficulty() -> void:
	SceneRouter.set_selected_difficulty("easy")
	SceneRouter.pending_carried_run_state = null
	var s2: S2RdCenterMission = mount_scene("res://missions/s2_rd_center.tscn") as S2RdCenterMission
	await step_physics_frames(2)
	assert_not_null(s2)
	if s2 == null:
		return
	assert_eq(s2.run_state.mission_id, "s2")
	assert_eq(s2.run_state.difficulty_id, "easy")
	var neo: NeoBoss = s2.spawn_boss_neo()
	assert_not_null(neo)
	if neo != null:
		assert_almost_eq(neo.max_hp, 1890.0, 0.1, "Direct S2 start on Easy must scale NeoBoss HP to 1890.0")
