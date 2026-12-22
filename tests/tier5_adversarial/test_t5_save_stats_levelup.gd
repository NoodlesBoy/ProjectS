extends TestBase

## Tier 5 Adversarial Tests: SaveManager, CampaignProgress, StatCalculator, RunState, LevelUpModal


func test_t5_10_save_manager_truncated_json_and_wrong_version_fallback() -> void:
	var path: String = SaveManager.get_active_save_path()

	# Truncated JSON
	var f1 := FileAccess.open(path, FileAccess.WRITE)
	f1.store_string('{"save_version":1,"unlocked_missions":["s1"')
	f1.close()
	var trunc := SaveManager.load_save()
	consume_json_parse_engine_error()
	assert_true(trunc.is_empty(), "Truncated save JSON must fall back to empty dictionary")

	# Unsupported future version (e.g. save_version = 999)
	var f2 := FileAccess.open(path, FileAccess.WRITE)
	f2.store_string('{"save_version":999,"unlocked_missions":["s1","s2"]}')
	f2.close()
	var future := SaveManager.load_save()
	assert_true(future.is_empty(), "Unsupported future save_version > SAVE_VERSION must fall back safely instead of trusting unknown schema")


func test_t5_11_campaign_progress_malformed_field_types_and_forbidden_ids() -> void:
	var path: String = SaveManager.get_active_save_path()
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"save_version":1,"unlocked_missions":["s11","s2","bogus"],"completed_missions":123,"claimed_rewards":null,"story_flags":"bad"}')
	f.close()

	CampaignProgress.load_from_disk()
	assert_true(CampaignProgress.is_mission_unlocked("s1"), "s1 must always be guaranteed unlocked")
	assert_false(CampaignProgress.is_mission_unlocked("s11"), "Forbidden s11 must be filtered on load")
	assert_false(CampaignProgress.is_mission_unlocked("bogus"), "Unknown mission ID must be filtered on load")
	assert_true(CampaignProgress.completed_missions.is_empty())
	assert_true(CampaignProgress.story_flags.is_empty())


func test_t5_12_settings_json_wrong_types_sanitized_without_script_errors() -> void:
	var f := FileAccess.open(SaveManager.SETTINGS_PATH, FileAccess.WRITE)
	f.store_string('{"font_scale":null,"show_damage_numbers":"false","master_vol":"bad","reduce_flash":123,"auto_pause_on_focus_loss":null}')
	f.close()

	CampaignProgress.load_from_disk()
	assert_eq(get_errors().size(), 0, "Loading malformed settings types must emit zero script errors")
	assert_almost_eq(CampaignProgress.get_font_scale(), 1.0, 0.01, "Invalid font_scale must fall back to 1.0")
	assert_true(CampaignProgress.settings["show_damage_numbers"] is bool, "show_damage_numbers must remain bool")
	assert_almost_eq(float(CampaignProgress.settings["master_vol"]), 0.85, 0.01, "Invalid master_vol must fall back to default 0.85")

	# Verify DamageNumber and SettingsMenu work without script errors
	var dmg := mount_scene("res://combat/effects/damage_number.tscn")
	dmg.call("setup", 10, Vector2.ZERO, false)
	var sm := mount_scene("res://ui/menus/settings_menu.tscn")
	await step_process_frames(2)
	assert_not_null(sm)
	assert_eq(get_errors().size(), 0)


func test_t5_13_debug_save_never_creates_or_mutates_main_save() -> void:
	var main_existed := FileAccess.file_exists(SaveManager.SAVE_PATH_MAIN)
	var main_raw := FileAccess.get_file_as_string(SaveManager.SAVE_PATH_MAIN) if main_existed else ""

	SaveManager.use_debug_save = true
	CampaignProgress.new_campaign()
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "evt_t5_iso")
	CampaignProgress.complete_mission("s1")
	CampaignProgress.save_to_disk()
	CampaignProgress.load_from_disk()
	SaveManager.delete_save()

	assert_eq(FileAccess.file_exists(SaveManager.SAVE_PATH_MAIN), main_existed)
	if main_existed:
		assert_eq(FileAccess.get_file_as_string(SaveManager.SAVE_PATH_MAIN), main_raw)


func test_t5_14_stat_pipeline_nan_and_story_weapon_gating_all_tiers() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 77)

	# Story weapons strictly gated behind S3, S21, S24
	assert_false(rs.is_weapon_unlocked("weapon_s_beam", ["perm_s1_super_amoled", "perm_s2_slim_design"]))
	assert_false(rs.is_weapon_unlocked("weapon_s_pen", ["perm_s3_s_beam"]))
	assert_false(rs.is_weapon_unlocked("weapon_galaxy_ai_drone", ["perm_s21_s_pen"]))
	assert_true(rs.is_weapon_unlocked("weapon_s_beam", ["perm_s3_s_beam"]))
	assert_true(rs.is_weapon_unlocked("weapon_s_pen", ["perm_s21_s_pen"]))
	assert_true(rs.is_weapon_unlocked("weapon_galaxy_ai_drone", ["perm_s24_galaxy_ai_drone"]))

	# StatCalculator deterministic layering (Base -> Permanent -> Run -> Temp)
	var out := StatCalculator.compute({}, {"move_speed_pct": 0.12}, {"max_hp_flat": 40.0, "damage_pct": 0.28}, {"attack_speed_pct": 0.12})
	assert_almost_eq(float(out["move_speed"]), 185.0 * 1.12, 0.05)
	assert_almost_eq(float(out["max_hp"]), 240.0, 0.05)
	assert_almost_eq(float(out["damage_multiplier"]), 1.28, 0.01)
	assert_almost_eq(float(out["attack_speed"]), 1.12, 0.01)

	# Hostile NaN / INF / null / wrong-type inputs in base_stats and modifier layers must never propagate NaN/INF
	var nan_out := StatCalculator.compute(
		{"max_hp": NAN, "armor": "bad", "extra_strikes": null},
		{"move_speed_pct": NAN, "max_hp_flat": INF},
		{"damage_pct": -INF, "pickup_radius_pct": null},
		{"attack_speed_pct": NAN, "armor_flat": "oops", "move_speed_flat": 15.0}
	)
	for stat_key: String in nan_out.keys():
		var val: Variant = nan_out[stat_key]
		assert_false(is_nan(float(val)), "StatCalculator output '%s' must never be NaN" % stat_key)
		assert_true(is_finite(float(val)), "StatCalculator output '%s' must always be finite" % stat_key)
	assert_almost_eq(float(nan_out["max_hp"]), 200.0, 0.05)
	assert_almost_eq(float(nan_out["move_speed"]), 200.0, 0.05)


func test_t5_15_multi_level_xp_overflow_exhausts_pool_without_softlock() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)

	# Massive XP gain -> dozens of pending level-ups
	s1.call("_on_xp_collected", 50000)
	await step_process_frames(2)
	assert_gt(s1.run_state.level, 10)
	assert_true(get_tree().paused)

	var modal := s1.get("_level_up_modal") as CanvasLayer
	var safety := 0
	while modal.visible and safety < 80:
		pass_samsung_quiz_if_active(s1)
		InputSim.tap_action_event(get_tree(), "choose_1")
		await step_process_frames(1)
		safety += 1

	assert_false(modal.visible, "Level-up queue must terminate cleanly once all upgrades are maxed")
	assert_false(get_tree().paused, "Tree must unpause when upgrade pool is exhausted mid-queue")
	assert_eq(str(s1.get("_active_modal")), "")
	assert_eq(int(s1.get("_pending_level_ups")), 0)


func test_t5_16_level_up_modal_null_dict_fields_and_freed_object_guard() -> void:
	var modal := mount_scene("res://ui/hud/level_up_modal.tscn") as CanvasLayer
	await step_process_frames(1)

	var freed := Node.new()
	freed.free()
	var hostile_choices: Array = [
		{"id": "upg_null_test", "name": null, "description_template": null, "max_level": null, "icon_path": null},
		freed
	]
	modal.call("show_choices", hostile_choices, {})
	await step_process_frames(1)
	assert_eq(get_errors().size(), 0, "LevelUpModal.show_choices must guard null dict values and freed Objects without script errors")
	assert_true(modal.visible)
	var cards_box := modal.get_node("%CardsContainer") as BoxContainer
	assert_eq(cards_box.get_child_count(), 1, "Freed Object entry should be skipped instead of creating a broken card")
	var txt := UiInspector.find_all_text(modal)
	assert_false(txt.contains("<null>"), "Null Dictionary fields must fall back cleanly instead of rendering '<null>'")
	assert_true(txt.contains("Cấp 1 / 3"), "Null max_level must fall back to default 3")


func test_t5_28_save_manager_float_overflow_version_rejected() -> void:
	var path: String = SaveManager.get_active_save_path()
	for raw_payload: String in [
		'{"save_version":1e20,"unlocked_missions":["s1"]}',
		'{"save_version":999999999999999999999,"unlocked_missions":["s1"]}'
	]:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(raw_payload)
		f.close()
		var loaded := SaveManager.load_save()
		assert_true(loaded.is_empty(), "Oversized float save_version must return {} instead of int64 overflow: %s" % raw_payload)
