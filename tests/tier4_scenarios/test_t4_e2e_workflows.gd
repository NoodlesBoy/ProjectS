extends TestBase

## Tier 4 End-to-End Application Scenarios: T4-01 .. T4-10 (10 tests)


func test_t4_01_full_fresh_campaign_phase1_s1_victory_flow() -> void:
	SaveManager.delete_save()
	var mm := mount_scene("res://ui/menus/main_menu.tscn") as Control
	await step_process_frames(2)
	assert_true((mm.get_node("%ContinueButton") as Button).disabled)
	mm.queue_free()
	_mounted_nodes.erase(mm)

	var s1 := mount_scene("res://missions/s1_rd_center.tscn") as S1RdCenterMission
	await step_physics_frames(2)
	assert_false(CampaignProgress.is_color_world_unlocked())

	# 1. Dismiss AwakeningSplash
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(2)
	assert_false(get_tree().paused, "Gameplay must unpause after AwakeningSplash")

	# 2. Approach KccNpc and finish 2-line meeting dialogue
	var kcc: KccNpc = s1.get("_kcc_npc") as KccNpc
	assert_not_null(kcc)
	kcc.trigger_approach()
	await step_process_frames(2)
	await advance_neo_dialogue_with_confirm(s1.get("_dialogue_box") as CanvasLayer)
	assert_false(get_tree().paused, "Gameplay must unpause after KCC meeting dialogue")

	# 3. Collect Galaxy S1 (Super AMOLED) -> alarm dialogue + color reveal
	var mat := s1.color_overlay_rect.material as ShaderMaterial
	assert_lt(float(mat.get_shader_parameter("color_amount")), 0.05)
	var gs1: GalaxyS1Amoled = s1.get("_galaxy_s1_node") as GalaxyS1Amoled
	assert_not_null(gs1)
	gs1.global_position = s1.sam.global_position
	await step_physics_frames(4)
	dismiss_item_showcase_if_active(s1)
	await step_process_frames(2)
	await advance_neo_dialogue_with_confirm(s1.get("_dialogue_box") as CanvasLayer)
	assert_true(CampaignProgress.is_color_world_unlocked())
	await get_tree().create_timer(1.65, true).timeout
	assert_gt(float(mat.get_shader_parameter("color_amount")), 0.95, "Live S1 AMOLED tween must reach color_amount > 0.95")

	# 4. Collect Crowbar pickup to reveal HUD and begin active combat
	var cb: CrowbarPickup = s1.get("_crowbar_node") as CrowbarPickup
	assert_not_null(cb)
	cb.global_position = s1.sam.global_position
	await step_physics_frames(4)
	dismiss_item_showcase_if_active(s1)
	await step_process_frames(2)
	assert_true(s1.sam.is_attacks_enabled())
	assert_true((s1.get("_hud") as CanvasLayer).visible)

	# 5. Level up once
	s1.call("_on_xp_collected", s1.run_state.xp_to_next)
	await step_process_frames(2)
	pass_samsung_quiz_if_active(s1)
	InputSim.tap_action_event(get_tree(), "choose_1")
	await step_process_frames(2)
	assert_eq(s1.run_state.level, 2)

	# 6. Complete S1 mission duration
	s1.run_state.elapsed_time = s1.mission_data.duration_sec + 1.0
	await step_physics_frames(2)
	var htc_boss2: HtcM7Boss = s1.get("_htc_m7_boss") as HtcM7Boss
	if htc_boss2 != null and is_instance_valid(htc_boss2):
		htc_boss2.take_damage(9999.0)
		await step_physics_frames(2)
	assert_true(CampaignProgress.is_mission_completed("s1"))
	assert_true(CampaignProgress.is_mission_unlocked("s2"))


func test_t4_02_full_campaign_phase1_to_phase2_boss_neo_exit_hall() -> void:
	if not ContractGuard.require_resources(self, [
		"res://missions/s2_rd_center.tscn",
		"res://actors/bosses/neo_boss.tscn",
		"res://world/s2_slim_greaves.tscn",
		"res://world/exit_hall_gate.tscn"
	], "PENDING_M3"):
		return
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "s1_galaxy_s1_super_amoled")
	CampaignProgress.complete_mission("s1")
	assert_true(CampaignProgress.is_mission_unlocked("s2"))

	var s2 := mount_scene("res://missions/s2_rd_center.tscn")
	assert_not_null(s2)
	await step_physics_frames(2)
	assert_true(await collect_s2_greaves_in_mission(s2), "Must collect Giáp chân (perm_s2_slim_design) in S2")
	assert_gt(float((s2.get("run_state") as RunState).get_computed_stats()["move_speed"]), 185.0)

	var neo: Node = await ensure_s2_boss_neo(s2)
	var gate: Node = find_node_with_method(s2, "is_unlocked")
	assert_not_null(neo)
	assert_not_null(gate)
	assert_false(bool(gate.call("is_unlocked")))

	neo.call("take_damage", 999999.0, Vector2.ZERO)
	await step_process_frames(2)
	var dlg_box := s2.get("_dialogue_box") as CanvasLayer
	assert_true(dlg_box.visible)
	await advance_neo_dialogue_with_confirm(dlg_box)

	assert_false(bool(neo.call("is_hostile")))
	assert_true(bool(gate.call("is_unlocked")))
	assert_true(bool(CampaignProgress.get_story_flag("neo_rd_pacified", false)))

	var sam_node := s2.get("sam") as Node2D
	sam_node.global_position = (gate as Node2D).global_position
	await step_physics_frames(4)
	assert_true(CampaignProgress.is_mission_completed("s2"))
	assert_true(CampaignProgress.is_mission_unlocked("s3"))
	var res_screen := s2.get("_result_screen") as CanvasLayer
	if res_screen != null:
		assert_true(res_screen.visible, "ResultScreen must open on ExitHallGate completion")


func test_t4_03_s1_defeat_clean_run_reset_and_retry_victory() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.call("_on_xp_collected", s1.run_state.xp_to_next)
	await step_process_frames(2)
	InputSim.tap_action_event(get_tree(), "choose_1")
	await step_process_frames(2)
	s1.sam.take_damage(500.0)
	await step_process_frames(2)
	assert_true((s1.get("_result_screen") as CanvasLayer).visible)
	s1.queue_free()
	_mounted_nodes.erase(s1)
	await step_process_frames(1)

	# Retry S1 -> clean RunState
	var s1_retry := mount_s1_active_combat()
	await step_physics_frames(2)
	assert_eq(s1_retry.run_state.level, 1)
	assert_true(s1_retry.run_state.run_upgrade_levels.is_empty())
	assert_almost_eq(s1_retry.run_state.hp, s1_retry.run_state.max_hp, 0.01)


func test_t4_04_save_persistence_across_simulated_restart() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "s1_galaxy_s1_super_amoled")
	CampaignProgress.complete_mission("s1")
	CampaignProgress.mark_dialogue_seen("dlg_s1_kcc_meeting")
	CampaignProgress.set_story_flag("test_flag", true)
	CampaignProgress.update_settings({"font_scale": 1.15, "music_vol": 0.45, "reduce_shake": true})

	# Simulate full process restart: clear ALL persistent fields in memory before load_from_disk()
	CampaignProgress.unlocked_missions = ["s1"]
	CampaignProgress.completed_missions = []
	CampaignProgress.claimed_rewards = []
	CampaignProgress.unlocked_permanent_upgrades = []
	CampaignProgress.seen_dialogues = []
	CampaignProgress.story_flags = {}
	CampaignProgress.settings = (CampaignProgress.get("DEFAULT_SETTINGS") as Dictionary).duplicate(true)
	CampaignProgress.load_from_disk()

	var mm := mount_scene("res://ui/menus/main_menu.tscn") as Control
	await step_process_frames(2)
	assert_false((mm.get_node("%ContinueButton") as Button).disabled)
	assert_true(CampaignProgress.is_mission_completed("s1"))
	assert_true(CampaignProgress.is_color_world_unlocked())
	assert_true(CampaignProgress.claimed_rewards.has("s1_galaxy_s1_super_amoled"))
	assert_true(CampaignProgress.has_seen_dialogue("dlg_s1_kcc_meeting"))
	assert_true(bool(CampaignProgress.get_story_flag("test_flag", false)))
	assert_almost_eq(float(CampaignProgress.settings["font_scale"]), 1.15, 0.01)
	assert_almost_eq(float(CampaignProgress.settings["music_vol"]), 0.45, 0.01)
	assert_true(bool(CampaignProgress.settings["reduce_shake"]))


func test_t4_05_s1_replay_idempotence_and_color_continuity() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "s1_galaxy_s1_super_amoled")
	CampaignProgress.complete_mission("s1")
	var s1 := mount_scene("res://missions/s1_rd_center.tscn") as S1RdCenterMission
	await step_physics_frames(2)
	var mat := s1.color_overlay_rect.material as ShaderMaterial
	assert_almost_eq(float(mat.get_shader_parameter("color_amount")), 1.0, 0.01)
	assert_eq(int(s1.get("_prologue_state")), S1RdCenterMission.PrologueState.COMBAT_ACTIVE)
	assert_true(s1.sam.is_attacks_enabled())
	assert_true((s1.get("_hud") as CanvasLayer).visible)
	s1.run_state.elapsed_time = s1.mission_data.duration_sec + 1.0
	await step_physics_frames(2)
	var htc_boss_replay: HtcM7Boss = s1.get("_htc_m7_boss") as HtcM7Boss
	if htc_boss_replay != null and is_instance_valid(htc_boss_replay):
		htc_boss_replay.take_damage(9999.0)
		await step_physics_frames(2)
	assert_eq(CampaignProgress.claimed_rewards.size(), 1)
	assert_false(CampaignProgress.is_mission_unlocked("s3"))


func test_t4_06_s2_replay_with_skipped_neo_dialogue() -> void:
	if not ContractGuard.require_resources(self, [
		"res://missions/s2_rd_center.tscn",
		"res://actors/bosses/neo_boss.tscn",
		"res://world/exit_hall_gate.tscn"
	], "PENDING_M3"):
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
	assert_true(dlg_box.visible)
	var skip_btn := dlg_box.get_node("%SkipButton") as Button
	assert_true(skip_btn.visible, "SkipButton must be visible on S2 replay")
	skip_btn.pressed.emit()
	await step_process_frames(2)

	assert_false(dlg_box.visible)
	assert_false(get_tree().paused)
	assert_false(bool(neo.call("is_hostile")))
	assert_true(bool(gate.call("is_unlocked")))

	var sam_node := s2.get("sam") as Node2D
	sam_node.global_position = (gate as Node2D).global_position
	await step_physics_frames(4)
	assert_eq(CampaignProgress.completed_missions.count("s2"), 1)
	assert_eq(CampaignProgress.claimed_rewards.size(), rewards_before)
	assert_eq(CampaignProgress.unlocked_permanent_upgrades.size(), perms_before)
	assert_almost_eq(float((s2.get("run_state") as RunState).get_computed_stats()["move_speed"]), speed_before, 0.01)


func test_t4_07_pause_inline_settings_focus_loss_and_resume() -> void:
	assert_true(CampaignProgress.settings.has("auto_pause_on_focus_loss"))
	CampaignProgress.update_settings({"auto_pause_on_focus_loss": true})
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await step_process_frames(2)
	assert_true(get_tree().paused)
	var pm := s1.get("_pause_menu") as CanvasLayer
	assert_true(pm.visible)
	var dmg_check := pm.get_node("%PauseShowDamageCheck") as CheckBox
	dmg_check.button_pressed = false
	dmg_check.toggled.emit(false)
	await step_process_frames(1)
	assert_false(bool(CampaignProgress.settings["show_damage_numbers"]))
	s1.call("_close_pause_menu")
	await step_physics_frames(3)
	assert_false(get_tree().paused)


func test_t4_08_new_game_overwrite_confirmation_cancel_then_confirm() -> void:
	CampaignProgress.complete_mission("s1")
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "s1_galaxy_s1_super_amoled")
	var mm := mount_scene("res://ui/menus/main_menu.tscn") as Control
	await step_process_frames(2)
	var new_btn := mm.get_node("%NewGameButton") as Button
	var overlay := mm.get_node("%ConfirmNewGameOverlay") as Control
	var cancel_btn := mm.get_node("%CancelNewGameButton") as Button
	var confirm_btn := mm.get_node("%ConfirmNewGameButton") as Button

	new_btn.pressed.emit()
	await step_process_frames(2)
	assert_true(overlay.visible, "ConfirmNewGameOverlay must appear when save exists")
	assert_true(CampaignProgress.is_mission_unlocked("s2"), "Must ask overwrite confirmation instead of immediately wiping save")

	cancel_btn.pressed.emit()
	await step_process_frames(2)
	assert_false(overlay.visible)
	assert_true(CampaignProgress.is_mission_unlocked("s2"))
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s1_super_amoled"))

	new_btn.pressed.emit()
	await step_process_frames(2)
	assert_true(overlay.visible)
	confirm_btn.pressed.emit()
	await step_process_frames(2)
	assert_eq(CampaignProgress.unlocked_missions, ["s1"])
	assert_true(CampaignProgress.completed_missions.is_empty())
	assert_true(CampaignProgress.unlocked_permanent_upgrades.is_empty())
	assert_true(CampaignProgress.claimed_rewards.is_empty())


func test_t4_09_full_vietnamese_ui_and_accessibility_walkthrough() -> void:
	for path: String in [
		"res://ui/menus/main_menu.tscn",
		"res://ui/menus/mission_select.tscn",
		"res://ui/menus/sam_profile.tscn",
		"res://ui/menus/settings_menu.tscn"
	]:
		var ui := mount_scene(path)
		await step_process_frames(2)
		assert_true(UiInspector.find_unwired_buttons(ui).is_empty(), "Fake button in %s" % path)
		assert_true(UiInspector.find_zero_size_visible_controls(ui).is_empty(), "Zero-size control in %s" % path)
		assert_true(UiInspector.has_vietnamese_diacritics(UiInspector.find_all_text(ui)))
		ui.queue_free()
		_mounted_nodes.erase(ui)
		await step_process_frames(1)


func test_t4_10_corrupt_save_recovery_allows_playable_s1_run() -> void:
	var f := FileAccess.open(SaveManager.get_active_save_path(), FileAccess.WRITE)
	f.store_string("{{{CORRUPT_DATA")
	f.close()
	CampaignProgress.load_from_disk()
	consume_json_parse_engine_error()
	assert_eq(CampaignProgress.unlocked_missions, ["s1"])
	var s1 := mount_s1_active_combat()
	await step_physics_frames(4)
	assert_not_null(s1.sam)
	assert_gt(s1.run_state.elapsed_time, 0.0)
