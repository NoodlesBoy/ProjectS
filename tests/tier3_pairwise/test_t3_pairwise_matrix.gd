extends TestBase

## Tier 3 Cross-Feature Pairwise Matrix: T3-01 .. T3-20 (20 tests)


func test_t3_01_save_load_and_stat_pipeline_no_reload_double_stack() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "evt_t3_01_s2")
	CampaignProgress.save_to_disk()
	CampaignProgress.unlocked_permanent_upgrades.clear()
	CampaignProgress.load_from_disk()
	var rs := RunState.new()
	rs.reset_for_mission("s1", 1)
	var s1_speed := float(rs.get_computed_stats()["move_speed"])
	rs.reset_for_mission("s1", 2)
	var s2_speed := float(rs.get_computed_stats()["move_speed"])
	assert_almost_eq(s1_speed, 185.0 * 1.12, 0.1)
	assert_almost_eq(s2_speed, s1_speed, 0.001)


func test_t3_02_run_state_reset_clears_level_up_upgrades() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 1)
	rs.add_xp(100)
	rs.apply_run_upgrade("upg_crowbar_force")
	rs.apply_run_upgrade("upg_crowbar_tempo")
	rs.apply_run_upgrade("upg_armor_plate")
	rs.reset_for_mission("s1", 2)
	assert_eq(rs.level, 1)
	assert_true(rs.run_upgrade_levels.is_empty())
	assert_almost_eq(float(rs.get_computed_stats()["damage_multiplier"]), 1.0, 0.001)


func test_t3_03_stat_pipeline_and_crowbar_combat_multipliers() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 1)
	rs.apply_run_upgrade("upg_crowbar_force")
	rs.apply_run_upgrade("upg_crowbar_tempo")
	rs.apply_run_upgrade("upg_crowbar_arc")
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.global_position = Vector2.ZERO
	sam.setup(rs, Vector2(1024, 720))

	var enemy := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	enemy.global_position = Vector2(50.0, 0.0)
	enemy.setup(CampaignCatalog.get_enemy("enemy_chassis_heavy"), sam)
	var hp_before := enemy.hp
	sam.crowbar_weapon.set("_cooldown_timer", 0.01)
	await step_physics_frames(4)
	var expected_dmg := 22.0 * 1.28
	assert_almost_eq(hp_before - enemy.hp, expected_dmg, 0.5)


func test_t3_04_permanent_upgrades_and_story_weapon_gating() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "evt_t3_04_1")
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "evt_t3_04_2")
	var rs := RunState.new()
	rs.reset_for_mission("s1", 4)
	for wid: String in ["weapon_s_beam", "weapon_s_pen", "weapon_galaxy_ai_drone"]:
		var w := CampaignCatalog.get_weapon(wid)
		assert_false(CampaignProgress.has_permanent_upgrade(w.required_permanent_upgrade_id))
		assert_false(rs.is_weapon_unlocked(wid))
	assert_eq(rs.get_available_weapons().size(), 1)
	assert_eq(CampaignCatalog.get_unlocked_weapons(CampaignProgress.unlocked_permanent_upgrades).size(), 1)

	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_t3_04_3")
	assert_true(rs.is_weapon_unlocked("weapon_s_beam"))
	assert_false(rs.is_weapon_unlocked("weapon_s_pen"))
	assert_false(rs.is_weapon_unlocked("weapon_galaxy_ai_drone"))
	assert_eq(rs.get_available_weapons().size(), 2)
	assert_eq(CampaignCatalog.get_unlocked_weapons(CampaignProgress.unlocked_permanent_upgrades).size(), 2)

	assert_true(rs.is_weapon_unlocked("weapon_s_pen", ["perm_s21_s_pen"]))
	assert_true(rs.is_weapon_unlocked("weapon_galaxy_ai_drone", ["perm_s24_galaxy_ai_drone"]))


func test_t3_05_perm_anti_duplicate_across_s1_replay_and_defeat() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.call("_on_galaxy_s1_collected")
	await step_process_frames(2)
	await advance_neo_dialogue_with_confirm(s1.get("_dialogue_box") as CanvasLayer)
	s1.sam.take_damage(500.0)
	s1.queue_free()
	_mounted_nodes.erase(s1)
	await step_process_frames(2)

	var s1_replay := mount_s1_active_combat()
	await step_physics_frames(2)
	s1_replay.call("_on_galaxy_s1_collected")
	await advance_neo_dialogue_with_confirm(s1_replay.get("_dialogue_box") as CanvasLayer)
	assert_eq(CampaignProgress.claimed_rewards.size(), 1)
	assert_eq(CampaignProgress.unlocked_permanent_upgrades.size(), 1)


func test_t3_06_8dir_movement_and_enemy_safe_spawn_distance() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	InputSim.press_action("move_right")
	InputSim.press_action("move_down")
	await step_physics_frames(10)
	for _i: int in range(10):
		var pos: Vector2 = s1.call("_find_safe_spawn_position")
		assert_gte(pos.distance_to(s1.sam.global_position), S1RdCenterMission.MIN_SPAWN_DIST_FROM_SAM)


func test_t3_07_enemy_death_xp_gem_triggers_multi_level_overflow() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.call("_on_xp_collected", 240)
	await step_process_frames(2)
	assert_gte(s1.run_state.level, 3, "Large XP pickup must trigger multi-level overflow")
	var modal := s1.get("_level_up_modal") as CanvasLayer
	assert_true(get_tree().paused)
	assert_true(modal.visible)

	# Pick #1 -> must stay paused and immediately show 2nd chained LevelUpModal
	pass_samsung_quiz_if_active(s1)
	InputSim.tap_action_event(get_tree(), "choose_1")
	await step_process_frames(2)
	assert_true(get_tree().paused, "Tree must remain paused for 2nd queued level-up modal")
	assert_true(modal.visible, "2nd queued level-up modal must appear immediately after pick #1")

	# Pick #2 -> unpauses cleanly with >= 2 upgrade levels applied
	pass_samsung_quiz_if_active(s1)
	InputSim.tap_action_event(get_tree(), "choose_1")
	await step_process_frames(2)
	assert_false(get_tree().paused, "Tree must unpause after final queued level-up pick")
	assert_false(modal.visible)
	var total_levels := 0
	for k: String in s1.run_state.run_upgrade_levels.keys():
		total_levels += int(s1.run_state.run_upgrade_levels[k])
	assert_gte(total_levels, 2)


func test_t3_08_level_up_modal_and_scene_tree_pause_freeze() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.call("_on_xp_collected", s1.run_state.xp_to_next)
	await step_process_frames(2)
	assert_true(get_tree().paused)
	var t_before := s1.run_state.elapsed_time
	await step_physics_frames(15)
	assert_almost_eq(s1.run_state.elapsed_time, t_before, 0.0001)
	pass_samsung_quiz_if_active(s1)
	InputSim.tap_action_event(get_tree(), "choose_1")
	await step_process_frames(2)
	assert_false(get_tree().paused)


func test_t3_09_amoled_alarm_dialogue_pauses_and_keeps_color_on_confirm() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.call("_on_galaxy_s1_collected")
	await step_process_frames(2)
	assert_true(get_tree().paused)
	dismiss_item_showcase_if_active(s1)
	await step_process_frames(2)
	var dlg := s1.get("_dialogue_box") as CanvasLayer
	assert_true(dlg.visible)
	await advance_neo_dialogue_with_confirm(dlg)
	assert_false(get_tree().paused)
	assert_true(CampaignProgress.is_color_world_unlocked())


func test_t3_10_pause_and_dialogue_keep_ui_audio_and_music_responsive() -> void:
	get_tree().paused = true
	assert_eq(AudioManager.process_mode, Node.PROCESS_MODE_ALWAYS)
	AudioManager.play_ui("ui_click")
	assert_true(AudioManager.has_method("play_bgm"), "AudioManager must expose play_bgm")
	AudioManager.call("play_bgm", "menu")
	var dlg := mount_scene("res://ui/dialogue/dialogue_box.tscn") as CanvasLayer
	assert_eq(dlg.process_mode, Node.PROCESS_MODE_ALWAYS)


func test_t3_11_s2_slim_design_speed_persists_across_s1_replay() -> void:
	if not ContractGuard.require_resources(self, ["res://missions/s2_rd_center.tscn", "res://world/s2_slim_greaves.tscn"], "PENDING_M3"):
		return
	var s2 := mount_scene("res://missions/s2_rd_center.tscn")
	await step_physics_frames(2)
	assert_true(await collect_s2_greaves_in_mission(s2))
	s2.queue_free()
	_mounted_nodes.erase(s2)
	await step_process_frames(2)

	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	var speed := float(s1.run_state.get_computed_stats()["move_speed"])
	assert_gt(speed, 185.0)
	s1.queue_free()
	_mounted_nodes.erase(s1)
	await step_process_frames(2)

	var s1_again := mount_s1_active_combat()
	await step_physics_frames(2)
	assert_almost_eq(float(s1_again.run_state.get_computed_stats()["move_speed"]), speed, 0.01)


func test_t3_12_boss_neo_hp_zero_and_dialogue_freeze_transition() -> void:
	if not ContractGuard.require_resources(self, ["res://missions/s2_rd_center.tscn", "res://actors/bosses/neo_boss.tscn"], "PENDING_M3"):
		return
	var s2 := mount_scene("res://missions/s2_rd_center.tscn")
	await step_physics_frames(2)
	var neo: Node = await ensure_s2_boss_neo(s2)
	assert_not_null(neo)
	assert_true(bool(neo.call("is_hostile")))
	neo.call("take_damage", 999999.0, Vector2.ZERO)
	await step_process_frames(2)

	var dlg_box := s2.get("_dialogue_box") as CanvasLayer
	assert_true(get_tree().paused)
	assert_true(dlg_box.visible)
	assert_true(is_instance_valid(neo) and not neo.is_queued_for_deletion())
	assert_false(bool(neo.call("is_hostile")))

	var sam_node := s2.get("sam") as Node2D
	var pos_before := sam_node.global_position
	InputSim.press_action("move_right")
	await step_physics_frames(10)
	assert_eq(sam_node.global_position, pos_before, "Sam must freeze during Boss Neo dialogue")


func test_t3_13_boss_neo_pacification_unlocks_exit_hall_gate() -> void:
	if not ContractGuard.require_resources(self, ["res://missions/s2_rd_center.tscn", "res://actors/bosses/neo_boss.tscn", "res://world/exit_hall_gate.tscn"], "PENDING_M3"):
		return
	var s2 := mount_scene("res://missions/s2_rd_center.tscn")
	await step_physics_frames(2)
	var neo: Node = await ensure_s2_boss_neo(s2)
	var gate: Node = find_node_with_method(s2, "is_unlocked")
	assert_not_null(neo)
	assert_not_null(gate)
	assert_false(bool(gate.call("is_unlocked")))

	neo.call("take_damage", 999999.0, Vector2.ZERO)
	await step_process_frames(2)
	await advance_neo_dialogue_with_confirm(s2.get("_dialogue_box") as CanvasLayer)

	assert_false(bool(neo.call("is_hostile")))
	assert_true(bool(gate.call("is_unlocked")))
	assert_true(bool(CampaignProgress.get_story_flag("neo_rd_pacified", false)))


func test_t3_14_boss_neo_replay_skip_dialogue_zero_duplicate_rewards() -> void:
	if not ContractGuard.require_resources(self, ["res://missions/s2_rd_center.tscn", "res://actors/bosses/neo_boss.tscn", "res://world/exit_hall_gate.tscn"], "PENDING_M3"):
		return
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "s2_slim_greaves")
	CampaignProgress.mark_dialogue_seen("dlg_neo_post_battle")
	var rewards_before := CampaignProgress.claimed_rewards.size()
	var perms_before := CampaignProgress.unlocked_permanent_upgrades.size()

	var s2 := mount_scene("res://missions/s2_rd_center.tscn")
	await step_physics_frames(2)
	var speed_before := float((s2.get("run_state") as RunState).get_computed_stats()["move_speed"])
	var neo: Node = await ensure_s2_boss_neo(s2)
	var gate: Node = find_node_with_method(s2, "is_unlocked")
	neo.call("take_damage", 999999.0, Vector2.ZERO)
	await step_process_frames(2)
	var dlg_box := s2.get("_dialogue_box") as CanvasLayer
	var skip_btn := dlg_box.get_node("%SkipButton") as Button
	assert_true(skip_btn.visible)
	skip_btn.pressed.emit()
	await step_process_frames(2)

	assert_false(bool(neo.call("is_hostile")))
	assert_true(bool(gate.call("is_unlocked")))
	var sam_node := s2.get("sam") as Node2D
	sam_node.global_position = (gate as Node2D).global_position
	await step_physics_frames(4)
	assert_eq(CampaignProgress.claimed_rewards.size(), rewards_before)
	assert_eq(CampaignProgress.unlocked_permanent_upgrades.size(), perms_before)
	assert_almost_eq(float((s2.get("run_state") as RunState).get_computed_stats()["move_speed"]), speed_before, 0.01)


func test_t3_15_settings_accessibility_live_ui_and_combat_effects() -> void:
	CampaignProgress.update_settings({
		"font_scale": 1.15,
		"show_damage_numbers": false,
		"reduce_shake": true,
		"reduce_flash": true
	})
	var dmg := mount_scene("res://combat/effects/damage_number.tscn")
	dmg.call("setup", 33, Vector2.ZERO, false)
	await step_process_frames(2)
	assert_false(is_instance_valid(dmg))
	var theme := load("res://ui/theme/game_theme.tres") as Theme
	assert_eq(theme.default_font_size, 18, "font_scale=1.15 must set theme.default_font_size == 18")

	var rs := RunState.new()
	rs.reset_for_mission("s1", 1)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.setup(rs, Vector2(1024, 720))
	sam.add_shake(10.0)
	assert_almost_eq(float(sam.get("_shake_intensity")), 0.0, 0.001)
	sam.take_damage(10.0)
	var sam_mat: Variant = sam.get("_hit_flash_material")
	if sam_mat is ShaderMaterial:
		assert_almost_eq(float((sam_mat as ShaderMaterial).get_shader_parameter("flash_amount")), 0.0, 0.001)
	assert_eq(sam.sprite.modulate, Color.WHITE)

	var enemy := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	enemy.setup(CampaignCatalog.get_enemy("enemy_drone_chaser"), sam)
	enemy.take_damage(5.0)
	var enemy_mat: Variant = enemy.get("_hit_flash_material")
	if enemy_mat is ShaderMaterial:
		assert_almost_eq(float((enemy_mat as ShaderMaterial).get_shader_parameter("flash_amount")), 0.0, 0.001)
	assert_eq(enemy.sprite.modulate, Color.WHITE)


func test_t3_16_mission_select_ui_matches_18_gen_catalog_and_progress() -> void:
	CampaignProgress.complete_mission("s1")
	var ms := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(2)
	var grid := ms.get_node("%MissionGrid") as GridContainer
	assert_eq(grid.get_child_count(), 18)
	if grid.get_child_count() < 18:
		return
	var card_s1_txt := UiInspector.find_all_text(grid.get_child(0))
	var card_s2_txt := UiInspector.find_all_text(grid.get_child(1))
	assert_true(card_s1_txt.contains("[Đã hoàn thành]"))
	assert_true(card_s2_txt.contains("[Đã mở khóa]"))


func test_t3_17_sam_profile_reflects_permanent_upgrades_and_live_stats() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "evt_t3_17_1")
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "evt_t3_17_2")
	var sp := mount_scene("res://ui/menus/sam_profile.tscn") as Control
	await step_process_frames(2)
	var txt := UiInspector.find_all_text(sp)
	assert_true(txt.contains("Đã mở"))
	assert_true(txt.contains("207 px/s"))


func test_t3_18_main_menu_new_game_overwrite_confirm_and_save_isolation() -> void:
	var main_existed_before := FileAccess.file_exists(SaveManager.SAVE_PATH_MAIN)
	var main_raw_before := FileAccess.get_file_as_string(SaveManager.SAVE_PATH_MAIN) if main_existed_before else ""
	CampaignProgress.complete_mission("s1")
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "evt_t3_18")
	var mm := mount_scene("res://ui/menus/main_menu.tscn") as Control
	await step_process_frames(2)
	var new_btn := mm.get_node("%NewGameButton") as Button
	var overlay := mm.get_node("%ConfirmNewGameOverlay") as Control
	var cancel_btn := mm.get_node("%CancelNewGameButton") as Button
	var confirm_btn := mm.get_node("%ConfirmNewGameButton") as Button

	new_btn.pressed.emit()
	await step_process_frames(2)
	assert_true(overlay.visible, "ConfirmNewGameOverlay must open when save exists")
	assert_true(CampaignProgress.is_mission_unlocked("s2"))

	# Cancel preserves progress
	cancel_btn.pressed.emit()
	await step_process_frames(2)
	assert_false(overlay.visible)
	assert_true(CampaignProgress.is_mission_unlocked("s2"))

	# Reopen and Confirm wipes campaign to ["s1"]
	new_btn.pressed.emit()
	await step_process_frames(2)
	assert_true(overlay.visible)
	confirm_btn.pressed.emit()
	await step_process_frames(2)
	assert_eq(CampaignProgress.unlocked_missions, ["s1"])
	assert_true(CampaignProgress.completed_missions.is_empty())
	assert_true(CampaignProgress.unlocked_permanent_upgrades.is_empty())
	assert_eq(SaveManager.get_active_save_path(), SaveManager.SAVE_PATH_DEBUG)
	assert_eq(FileAccess.file_exists(SaveManager.SAVE_PATH_MAIN), main_existed_before)
	if main_existed_before:
		assert_eq(FileAccess.get_file_as_string(SaveManager.SAVE_PATH_MAIN), main_raw_before)


func test_t3_19_maxed_run_upgrade_excluded_while_crowbar_uses_max_cleave() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 7)
	var cleave := CampaignCatalog.get_run_upgrade("upg_crowbar_cleave")
	for _i: int in range(cleave.max_level):
		rs.apply_run_upgrade(cleave.id)
	assert_eq(int(rs.get_computed_stats()["cleave_level"]), cleave.max_level)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for c: RunUpgradeData in rs.get_valid_upgrade_choices(9, rng):
		assert_ne(c.id, cleave.id)


func test_t3_20_focus_loss_auto_pause_freezes_active_ranged_telegraph() -> void:
	assert_true(CampaignProgress.settings.has("auto_pause_on_focus_loss"))
	CampaignProgress.update_settings({"auto_pause_on_focus_loss": true})
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	var ranged := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	ranged.global_position = Vector2(220.0, 0.0)
	ranged.setup(CampaignCatalog.get_enemy("enemy_turret_probe"), s1.sam)
	ranged.set("_fire_timer", 0.01)
	await step_physics_frames(3)
	assert_true(bool(ranged.get("_is_telegraphing")))
	var timer_before := float(ranged.get("_telegraph_timer"))
	s1.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await step_physics_frames(10)
	assert_true(get_tree().paused)
	assert_almost_eq(float(ranged.get("_telegraph_timer")), timer_before, 0.0001)
