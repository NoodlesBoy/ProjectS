extends TestBase

## Tier 2 Boundary & Corner Cases: REQ-01..REQ-05 (25 tests)


func test_t2_01_01_zero_parent_project_references_in_scripts_and_scenes() -> void:
	for p: String in [
		"res://project.godot",
		"res://systems/campaign/scene_router.gd",
		"res://missions/s1_rd_center.tscn",
		"res://ui/menus/main_menu.tscn"
	]:
		var txt := FileAccess.get_file_as_string(p)
		assert_false(txt.contains("../"), "File %s must not reference parent folder" % p)


func test_t2_01_02_scene_router_invalid_mission_id_no_crash() -> void:
	SceneRouter.selected_mission_id = "s1"
	SceneRouter.start_mission("nonexistent_99")
	await step_process_frames(2)
	assert_not_null(get_tree().current_scene, "Invalid mission ID must route safely to MissionSelect")
	if get_tree().current_scene != null:
		assert_eq(get_tree().current_scene.scene_file_path, SceneRouter.MISSION_SELECT_SCENE)


func test_t2_01_03_scene_router_change_scene_safe_missing_path() -> void:
	var before := get_tree().current_scene
	SceneRouter.call("_change_scene_safe", "res://does_not_exist_999.tscn")
	await step_process_frames(1)
	assert_eq(get_tree().current_scene, before, "Missing scene path must be safely ignored")


func test_t2_01_04_all_tscn_script_references_exist_on_disk() -> void:
	var scenes := [
		"res://ui/menus/main_menu.tscn",
		"res://ui/menus/mission_select.tscn",
		"res://ui/menus/sam_profile.tscn",
		"res://ui/menus/settings_menu.tscn",
		"res://missions/s1_rd_center.tscn",
		"res://actors/sam/sam.tscn",
		"res://actors/enemies/enemy_base.tscn",
		"res://ui/prologue/awakening_splash.tscn",
		"res://ui/hud/objective_pointer.tscn",
		"res://world/kcc_npc.tscn",
		"res://world/galaxy_s1_amoled.tscn",
		"res://world/crowbar_pickup.tscn",
		"res://world/xp_gem.tscn",
		"res://ui/dialogue/dialogue_box.tscn",
		"res://ui/hud/game_hud.tscn",
		"res://ui/hud/level_up_modal.tscn",
		"res://ui/hud/pause_menu.tscn",
		"res://ui/hud/permanent_upgrade_modal.tscn",
		"res://ui/hud/result_screen.tscn",
		"res://combat/projectiles/enemy_projectile.tscn",
		"res://combat/effects/damage_number.tscn",
		"res://combat/effects/hit_spark.tscn"
	]
	var re := RegEx.new()
	re.compile('path="(res://[^"]+\\.gd)"')
	for sc: String in scenes:
		assert_true(FileAccess.file_exists(sc), "Missing scene '%s'" % sc)
		var txt := FileAccess.get_file_as_string(sc)
		for m: RegExMatch in re.search_all(txt):
			var script_path := m.get_string(1)
			assert_true(FileAccess.file_exists(script_path), "Missing script '%s' referenced by %s" % [script_path, sc])


func test_t2_01_05_display_viewport_and_pixel_filter_settings() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://project.godot"), OK)
	assert_eq(int(cfg.get_value("display", "window/size/viewport_width", 0)), 1080)
	assert_eq(int(cfg.get_value("display", "window/size/viewport_height", 0)), 1920)
	assert_eq(str(cfg.get_value("display", "window/stretch/mode", "")), "canvas_items")
	assert_eq(int(cfg.get_value("rendering", "textures/canvas_textures/default_texture_filter", -1)), 0)


func test_t2_02_01_forbidden_s11_to_s19_absent_from_catalog() -> void:
	for num: int in range(11, 20):
		var forbidden_id := "s%d" % num
		assert_null(CampaignCatalog.get_generation(forbidden_id), "Forbidden generation '%s' must NEVER exist" % forbidden_id)
		assert_eq(CampaignCatalog.GENERATION_SEQUENCE.find(forbidden_id), -1)


func test_t2_02_02_generation_lookup_empty_and_wrong_case_safe() -> void:
	assert_null(CampaignCatalog.get_generation(""))
	assert_null(CampaignCatalog.get_generation("S1"))
	assert_null(CampaignCatalog.get_generation("unknown"))


func test_t2_02_03_next_mission_boundary_s27_and_invalid() -> void:
	assert_eq(CampaignCatalog.get_next_mission_id("s26"), "s27")
	assert_eq(CampaignCatalog.get_next_mission_id("s27"), "")
	assert_eq(CampaignCatalog.get_next_mission_id("invalid_id"), "")
	assert_eq(CampaignCatalog.get_next_mission_id(""), "")


func test_t2_02_04_generation_boundary_indices_1_10_11_18() -> void:
	var gens := CampaignCatalog.get_generations()
	assert_eq(gens[0].id, "s1")
	assert_eq(gens[0].index, 1)
	assert_eq(gens[9].id, "s10")
	assert_eq(gens[9].index, 10)
	assert_eq(gens[10].id, "s20")
	assert_eq(gens[10].index, 11)
	assert_eq(gens[16].id, "s26")
	assert_eq(gens[16].index, 17)
	assert_eq(gens[17].id, "s27")
	assert_eq(gens[17].index, 18)


func test_t2_02_05_no_display_names_spaces_or_diacritics_in_any_id() -> void:
	for g: GenerationData in CampaignCatalog.get_generations():
		assert_false(g.id.contains(" "), "Space in ID: %s" % g.id)
		assert_false(UiInspector.has_vietnamese_diacritics(g.id), "Diacritic in ID: %s" % g.id)
		assert_eq(g.id, g.id.to_lower())
	for k: String in CampaignCatalog.get_permanent_upgrades().keys():
		assert_false(k.contains(" "))
		assert_false(UiInspector.has_vietnamese_diacritics(k))


func test_t2_03_01_corrupt_save_json_falls_back_to_fresh_campaign() -> void:
	var f := FileAccess.open(SaveManager.get_active_save_path(), FileAccess.WRITE)
	f.store_string("{bad json!!!")
	f.close()
	var loaded := SaveManager.load_save()
	consume_json_parse_engine_error()
	assert_true(loaded.is_empty(), "Corrupt JSON must fall back to empty dictionary")
	CampaignProgress.load_from_disk()
	consume_json_parse_engine_error()
	assert_eq(CampaignProgress.unlocked_missions, ["s1"])
	assert_true(CampaignProgress.completed_missions.is_empty())


func test_t2_03_02_wrong_root_json_type_or_empty_file_safe() -> void:
	var path := SaveManager.get_active_save_path()
	var f1 := FileAccess.open(path, FileAccess.WRITE)
	f1.store_string("[1, 2, 3]")
	f1.close()
	assert_true(SaveManager.load_save().is_empty())

	var f2 := FileAccess.open(path, FileAccess.WRITE)
	f2.store_string("")
	f2.close()
	assert_true(SaveManager.load_save().is_empty())


func test_t2_03_03_missing_or_zero_save_version_migrates_safely() -> void:
	var path := SaveManager.get_active_save_path()
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"unlocked_missions":["s1","s2"]}')
	f.close()
	var loaded := SaveManager.load_save()
	assert_eq(int(loaded.get("save_version", 0)), SaveManager.SAVE_VERSION)
	CampaignProgress.load_from_disk()
	assert_true(CampaignProgress.is_mission_unlocked("s2"))


func test_t2_03_04_save_with_empty_unlocked_missions_guarantees_s1() -> void:
	var path := SaveManager.get_active_save_path()
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"save_version":1,"unlocked_missions":[]}')
	f.close()
	CampaignProgress.load_from_disk()
	assert_true(CampaignProgress.is_mission_unlocked("s1"), "s1 must always remain unlocked")


func test_t2_03_05_corrupt_settings_json_falls_back_without_crash() -> void:
	var f := FileAccess.open(SaveManager.SETTINGS_PATH, FileAccess.WRITE)
	f.store_string("not json")
	f.close()
	var loaded := SaveManager.load_settings()
	consume_json_parse_engine_error()
	assert_true(loaded.is_empty())
	CampaignProgress.load_from_disk()
	consume_json_parse_engine_error()
	assert_gt(float(CampaignProgress.settings.get("master_vol", 0.0)), 0.0)
	# Clean up corrupt settings file immediately so it cannot leak to later tests
	if FileAccess.file_exists(SaveManager.SETTINGS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveManager.SETTINGS_PATH))


func test_t2_04_01_extreme_negative_stat_modifiers_clamped_to_floors() -> void:
	var out := StatCalculator.compute({}, {"max_hp_flat": -500.0, "move_speed_flat": -500.0, "armor_flat": -100.0}, {})
	assert_gte(float(out["max_hp"]), 20.0)
	assert_gte(float(out["move_speed"]), 60.0)
	assert_gte(float(out["armor"]), 0.0)


func test_t2_04_02_extreme_positive_stat_modifiers_clamped_to_caps() -> void:
	var out := StatCalculator.compute({}, {"move_speed_pct": 10.0, "cooldown_reduction_pct": 0.99, "attack_speed_pct": 20.0}, {})
	assert_lte(float(out["move_speed"]), 520.0)
	assert_gte(float(out["cooldown_multiplier"]), 0.28)
	assert_lte(float(out["attack_speed"]), 4.0)


func test_t2_04_03_unknown_modifier_keys_ignored_cleanly() -> void:
	var baseline := StatCalculator.compute({}, {}, {})
	var with_bogus := StatCalculator.compute({}, {"bogus_stat": 999.0, "another_fake": -50.0}, {})
	assert_eq(with_bogus, baseline)


func test_t2_04_04_extra_strikes_and_cleave_level_clamped() -> void:
	var out := StatCalculator.compute({}, {}, {"extra_strikes": 99.0, "cleave_level": 99.0})
	assert_eq(int(out["extra_strikes"]), 3)
	assert_eq(int(out["cleave_level"]), 5)


func test_t2_04_05_reload_mission_three_times_does_not_stack_stats() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "evt_t2_04_05")
	var rs := RunState.new()
	var speeds: Array[float] = []
	for _i: int in range(3):
		rs.reset_for_mission("s1", 55)
		rs.apply_run_upgrade("upg_magnet_coil")
		rs.reset_for_mission("s1", 56)
		speeds.append(float(rs.get_computed_stats()["move_speed"]))
	assert_almost_eq(speeds[0], speeds[1], 0.001)
	assert_almost_eq(speeds[1], speeds[2], 0.001)
	assert_almost_eq(speeds[0], 185.0 * 1.12, 0.1)


func test_t2_05_01_duplicate_permanent_upgrade_id_rejected() -> void:
	assert_true(CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "evt_a"))
	assert_false(CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "evt_b"))
	assert_eq(CampaignProgress.unlocked_permanent_upgrades.size(), 1)


func test_t2_05_02_duplicate_reward_event_id_rejected() -> void:
	assert_true(CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "evt_shared"))
	assert_false(CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "evt_shared"))
	assert_false(CampaignProgress.has_permanent_upgrade("perm_s2_slim_design"))


func test_t2_05_03_empty_or_invalid_upgrade_id_rejected_safely() -> void:
	assert_false(CampaignProgress.claim_permanent_upgrade("", "evt_empty"))
	assert_true(CampaignProgress.unlocked_permanent_upgrades.is_empty())
	var modifiers := CampaignProgress.get_permanent_stat_modifiers()
	assert_true(modifiers.is_empty())


func test_t2_05_04_recompleting_s1_is_idempotent() -> void:
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s1")
	assert_eq(CampaignProgress.completed_missions.count("s1"), 1)
	assert_eq(CampaignProgress.unlocked_missions.count("s2"), 1)
	assert_false(CampaignProgress.is_mission_unlocked("s3"))


func test_t2_05_05_completing_final_s27_does_not_append_empty_unlock() -> void:
	var next_id := CampaignProgress.complete_mission("s27")
	assert_eq(next_id, "")
	assert_false(CampaignProgress.unlocked_missions.has(""))
