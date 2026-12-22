extends TestBase

## Tier 2 Boundary & Corner Cases: REQ-10..REQ-16 (35 tests)


func test_t2_10_01_prologue_pickups_double_collision_fires_collected_once() -> void:
	var gs1 := mount_scene("res://world/galaxy_s1_amoled.tscn") as GalaxyS1Amoled
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	watch_signals(gs1)
	gs1.call("_on_body_entered", sam)
	gs1.call("_on_body_entered", sam)
	assert_signal_emit_count(gs1, "collected", 1)

	var cb := mount_scene("res://world/crowbar_pickup.tscn") as CrowbarPickup
	watch_signals(cb)
	cb.call("_on_body_entered", sam)
	cb.call("_on_body_entered", sam)
	assert_signal_emit_count(cb, "collected", 1)


func test_t2_10_02_prologue_pickups_and_kcc_spawn_idempotency() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.call("_spawn_galaxy_s1")
	var first_gs1: Node = s1.get("_galaxy_s1_node")
	assert_not_null(first_gs1)
	s1.call("_spawn_galaxy_s1")
	assert_eq(s1.get("_galaxy_s1_node"), first_gs1, "Second _spawn_galaxy_s1 call must not spawn duplicate")

	s1.call("_spawn_crowbar_pickup")
	var first_cb: Node = s1.get("_crowbar_node")
	assert_not_null(first_cb)
	s1.call("_spawn_crowbar_pickup")
	assert_eq(s1.get("_crowbar_node"), first_cb, "Second _spawn_crowbar_pickup call must not spawn duplicate")

	var kcc := mount_scene("res://world/kcc_npc.tscn") as KccNpc
	watch_signals(kcc)
	kcc.trigger_approach()
	kcc.trigger_approach()
	assert_signal_emit_count(kcc, "sam_approached", 1)


func test_t2_10_03_s1_defeat_before_galaxy_s1_keeps_world_monochrome() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.sam.take_damage(500.0)
	await step_process_frames(2)
	assert_false(CampaignProgress.is_color_world_unlocked())
	assert_false(CampaignProgress.is_mission_unlocked("s2"))


func test_t2_10_04_s1_defeat_after_galaxy_s1_keeps_amoled_but_not_s2_unlock() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.call("_on_galaxy_s1_collected")
	await step_process_frames(2)
	await advance_neo_dialogue_with_confirm(s1.get("_dialogue_box") as CanvasLayer)
	s1.sam.take_damage(500.0)
	await step_process_frames(2)
	assert_true(CampaignProgress.is_color_world_unlocked())
	assert_false(CampaignProgress.is_mission_unlocked("s2"))


func test_t2_10_05_s1_replay_victory_after_amoled_no_duplicate_reward() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "s1_galaxy_s1_super_amoled")
	var s1 := mount_scene("res://missions/s1_rd_center.tscn") as S1RdCenterMission
	await step_physics_frames(2)
	assert_eq(int(s1.get("_prologue_state")), S1RdCenterMission.PrologueState.COMBAT_ACTIVE)
	s1.call("_on_galaxy_s1_collected")
	await advance_neo_dialogue_with_confirm(s1.get("_dialogue_box") as CanvasLayer)
	assert_eq(CampaignProgress.claimed_rewards.size(), 1)
	assert_eq(CampaignProgress.unlocked_permanent_upgrades.size(), 1)
	assert_eq(str(s1.get("_newly_unlocked_perm_id")), "")


func test_t2_11_01_s2_locked_in_mission_select_until_s1_completed() -> void:
	if not ContractGuard.require_playable_generation(self, "s2", "PENDING_M3"):
		return
	var ms := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(2)
	var grid := ms.get_node("%MissionGrid") as GridContainer
	var s2_card := grid.get_child(1)
	for b: BaseButton in UiInspector.collect_buttons(s2_card):
		assert_true(b.disabled, "S2 button must be disabled before S1 is completed")


func test_t2_11_02_exit_hall_gate_rejects_traversal_while_neo_in_combat() -> void:
	if not ContractGuard.require_resources(self, ["res://missions/s2_rd_center.tscn", "res://actors/bosses/neo_boss.tscn", "res://world/exit_hall_gate.tscn"], "PENDING_M3"):
		return
	var s2 := mount_scene("res://missions/s2_rd_center.tscn")
	await step_physics_frames(2)
	var gate: Node = find_node_with_method(s2, "is_unlocked")
	assert_not_null(gate)
	assert_true(gate.has_method("is_unlocked"), "ExitHallGate must expose is_unlocked()")
	assert_false(bool(gate.call("is_unlocked")), "ExitHallGate must stay locked while Neo is in combat")
	if gate.has_method("can_traverse"):
		assert_false(bool(gate.call("can_traverse")))
	var sam_node := s2.get("sam") as Node2D
	sam_node.global_position = (gate as Node2D).global_position
	await step_physics_frames(4)
	assert_false(CampaignProgress.is_mission_completed("s2"), "Locked ExitHallGate must reject traversal")


func test_t2_11_03_double_collect_s2_slim_greaves_no_duplicate_speed_boost() -> void:
	if not ContractGuard.require_resources(self, ["res://missions/s2_rd_center.tscn", "res://world/s2_slim_greaves.tscn"], "PENDING_M3"):
		return
	var greaves := mount_scene("res://world/s2_slim_greaves.tscn") as Area2D
	assert_not_null(greaves)
	assert_true(greaves.has_signal("collected"), "s2_slim_greaves must expose collected signal")
	var rs := RunState.new()
	rs.reset_for_mission("s2", 1)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.global_position = Vector2.ZERO
	sam.setup(rs, Vector2(1024, 720))
	var collected_count := [0]
	greaves.connect("collected", func() -> void: collected_count[0] += 1)
	greaves.global_position = sam.global_position
	await step_physics_frames(4)
	if is_instance_valid(greaves):
		greaves.global_position = sam.global_position + Vector2(200.0, 0.0)
		await step_physics_frames(2)
		if is_instance_valid(greaves):
			greaves.global_position = sam.global_position
			await step_physics_frames(4)
	assert_eq(collected_count[0], 1, "Physical overlap with s2_slim_greaves must emit collected exactly once")
	assert_true(CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "s2_slim_greaves"))
	assert_false(CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "s2_slim_greaves"))
	assert_eq(CampaignProgress.unlocked_permanent_upgrades.count("perm_s2_slim_design"), 1)


func test_t2_11_04_defeat_in_s2_after_greaves_keeps_perm_and_resets_run() -> void:
	if not ContractGuard.require_resources(self, ["res://missions/s2_rd_center.tscn", "res://world/s2_slim_greaves.tscn"], "PENDING_M3"):
		return
	CampaignProgress.complete_mission("s1")
	var s2 := mount_scene("res://missions/s2_rd_center.tscn")
	await step_physics_frames(2)
	assert_true(await collect_s2_greaves_in_mission(s2))
	var sam_node := s2.get("sam") as SamPlayer
	sam_node.take_damage(500.0)
	await step_process_frames(2)
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s2_slim_design"))
	assert_false(CampaignProgress.is_mission_completed("s2"))


func test_t2_11_05_reenter_exit_hall_gate_does_not_double_complete_s2() -> void:
	if not ContractGuard.require_resources(self, ["res://missions/s2_rd_center.tscn", "res://actors/bosses/neo_boss.tscn", "res://world/exit_hall_gate.tscn"], "PENDING_M3"):
		return
	CampaignProgress.complete_mission("s1")
	var s2 := mount_scene("res://missions/s2_rd_center.tscn")
	await step_physics_frames(2)
	var neo: Node = await ensure_s2_boss_neo(s2)
	var gate: Node = find_node_with_method(s2, "is_unlocked")
	neo.call("take_damage", 999999.0, Vector2.ZERO)
	await step_process_frames(2)
	await advance_neo_dialogue_with_confirm(s2.get("_dialogue_box") as CanvasLayer)
	var sam_node := s2.get("sam") as Node2D
	sam_node.global_position = (gate as Node2D).global_position
	await step_physics_frames(3)
	# Re-enter ExitHallGate again -> must remain idempotent
	sam_node.global_position = (gate as Node2D).global_position + Vector2(120.0, 0.0)
	await step_physics_frames(2)
	sam_node.global_position = (gate as Node2D).global_position
	await step_physics_frames(3)
	assert_eq(CampaignProgress.completed_missions.count("s2"), 1)


func test_t2_12_01_neo_massive_overkill_stays_alive_and_pacifies() -> void:
	if not ContractGuard.require_resources(self, ["res://missions/s2_rd_center.tscn", "res://actors/bosses/neo_boss.tscn"], "PENDING_M3"):
		return
	var s2 := mount_scene("res://missions/s2_rd_center.tscn")
	await step_physics_frames(2)
	var neo: Node = await ensure_s2_boss_neo(s2)
	assert_not_null(neo)
	assert_true(neo.has_method("take_damage"))
	assert_true(neo.has_method("is_hostile"))
	neo.call("take_damage", 999999.0, Vector2.RIGHT * 300.0)
	await step_process_frames(2)
	assert_true(is_instance_valid(neo) and not neo.is_queued_for_deletion())
	assert_gte(float(neo.get("hp")), 0.0)
	assert_false(bool(neo.call("is_hostile")))


func test_t2_12_02_damage_to_pacified_neo_ignored() -> void:
	if not ContractGuard.require_resources(self, ["res://missions/s2_rd_center.tscn", "res://actors/bosses/neo_boss.tscn"], "PENDING_M3"):
		return
	var s2 := mount_scene("res://missions/s2_rd_center.tscn")
	await step_physics_frames(2)
	var neo: Node = await ensure_s2_boss_neo(s2)
	assert_not_null(neo)
	assert_true(neo.has_method("take_damage"))
	assert_true(neo.has_method("is_hostile"))
	neo.call("take_damage", 999999.0, Vector2.ZERO)
	await step_process_frames(2)
	await advance_neo_dialogue_with_confirm(s2.get("_dialogue_box") as CanvasLayer)
	var hp_after_pacify: float = float(neo.get("hp"))
	neo.call("take_damage", 500.0, Vector2.ZERO)
	assert_almost_eq(float(neo.get("hp")), hp_after_pacify, 0.01)
	assert_gte(float(neo.get("hp")), 0.0)
	assert_false(bool(neo.call("is_hostile")))


func test_t2_12_03_skip_seen_neo_dialogue_still_opens_gate_zero_dup_rewards() -> void:
	if not ContractGuard.require_resources(self, ["res://missions/s2_rd_center.tscn", "res://actors/bosses/neo_boss.tscn", "res://world/exit_hall_gate.tscn"], "PENDING_M3"):
		return
	CampaignProgress.mark_dialogue_seen("dlg_neo_post_battle")
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "s2_slim_greaves")
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	var rewards_before := CampaignProgress.claimed_rewards.size()
	var perms_before := CampaignProgress.unlocked_permanent_upgrades.size()

	var s2 := mount_scene("res://missions/s2_rd_center.tscn")
	await step_physics_frames(2)
	var neo: Node = await ensure_s2_boss_neo(s2)
	var gate: Node = find_node_with_method(s2, "is_unlocked")
	assert_not_null(neo)
	assert_not_null(gate)
	assert_false(bool(gate.call("is_unlocked")))

	neo.call("take_damage", 999999.0, Vector2.ZERO)
	await step_process_frames(2)
	var dlg_box := s2.get("_dialogue_box") as CanvasLayer
	assert_true(dlg_box.visible)
	var skip_btn := dlg_box.get_node("%SkipButton") as Button
	assert_true(skip_btn.visible, "SkipButton must be visible on seen Neo dialogue")
	skip_btn.pressed.emit()
	await step_process_frames(2)

	assert_false(dlg_box.visible)
	assert_false(get_tree().paused)
	assert_false(bool(neo.call("is_hostile")))
	assert_true(bool(gate.call("is_unlocked")), "Skipping seen Neo dialogue must still unlock ExitHallGate")
	assert_true(bool(CampaignProgress.get_story_flag("neo_rd_pacified", false)))

	var sam_node := s2.get("sam") as Node2D
	sam_node.global_position = (gate as Node2D).global_position
	await step_physics_frames(4)
	assert_eq(CampaignProgress.claimed_rewards.size(), rewards_before)
	assert_eq(CampaignProgress.unlocked_permanent_upgrades.size(), perms_before)
	assert_eq(CampaignProgress.completed_missions.count("s2"), 1)


func test_t2_12_04_unseen_neo_dialogue_skip_policy() -> void:
	if not ContractGuard.require_resources(self, ["res://missions/s2_rd_center.tscn", "res://actors/bosses/neo_boss.tscn"], "PENDING_M3"):
		return
	assert_false(CampaignProgress.has_seen_dialogue("dlg_neo_post_battle"))
	var dlg_box := mount_scene("res://ui/dialogue/dialogue_box.tscn") as CanvasLayer
	var dlg := CampaignCatalog.get_dialogue("dlg_neo_post_battle")
	assert_not_null(dlg)
	dlg_box.call("start_dialogue", dlg, false)
	await step_process_frames(1)
	var skip_btn := dlg_box.get_node("%SkipButton") as Button
	assert_not_null(skip_btn)
	assert_false(skip_btn.visible, "Skip must be hidden when can_skip is false on first encounter")


func test_t2_12_05_neo_pacify_clears_all_lingering_hazards() -> void:
	if not ContractGuard.require_resources(self, ["res://missions/s2_rd_center.tscn", "res://actors/bosses/neo_boss.tscn"], "PENDING_M3"):
		return
	var s2 := mount_scene("res://missions/s2_rd_center.tscn")
	await step_physics_frames(2)
	var neo: Node = await ensure_s2_boss_neo(s2)
	assert_not_null(neo)

	var container := mount_node(Node2D.new()) as Node2D
	var proj := load("res://combat/projectiles/enemy_projectile.tscn").instantiate() as EnemyProjectile
	container.add_child(proj)
	proj.setup(Vector2(100.0, 0.0), Vector2.LEFT)
	await step_physics_frames(2)

	# Trigger Neo HP=0 WITHOUT manually calling clear_all_combat_hazards()
	neo.call("take_damage", 999999.0, Vector2.ZERO)
	await step_process_frames(3)
	assert_false(is_instance_valid(proj), "Neo HP=0 must automatically clear active enemy projectiles")
	assert_true(get_tree().get_nodes_in_group("enemy_projectiles").is_empty())
	assert_true(get_tree().get_nodes_in_group("combat_hazards").is_empty())


func test_t2_13_01_esc_does_not_overwrite_active_modal() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.call("_on_xp_collected", s1.run_state.xp_to_next)
	await step_process_frames(2)
	assert_eq(str(s1.get("_active_modal")), "level_up")
	InputSim.tap_action_event(get_tree(), "pause_game")
	await step_process_frames(2)
	assert_eq(str(s1.get("_active_modal")), "level_up", "Esc must not overwrite level-up modal with Pause")
	var pause_menu := s1.get("_pause_menu") as CanvasLayer
	assert_false(pause_menu.visible)


func test_t2_13_02_focus_out_does_not_pause_when_setting_disabled() -> void:
	assert_true(CampaignProgress.settings.has("auto_pause_on_focus_loss"), "Settings must expose auto_pause_on_focus_loss")
	CampaignProgress.update_settings({"auto_pause_on_focus_loss": false})
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await step_process_frames(2)
	assert_false(get_tree().paused, "Focus-out must NOT pause when auto_pause_on_focus_loss is false")


func test_t2_13_03_focus_out_when_already_paused_or_ended_no_stack() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.sam.take_damage(500.0)
	await step_process_frames(2)
	assert_eq(str(s1.get("_active_modal")), "result")
	s1.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await step_process_frames(2)
	assert_eq(str(s1.get("_active_modal")), "result", "Focus-out after mission end must not open Pause over ResultScreen")


func test_t2_13_04_dialogue_box_empty_lines_fails_safe() -> void:
	var dlg_box := mount_scene("res://ui/dialogue/dialogue_box.tscn") as CanvasLayer
	watch_signals(dlg_box)
	var empty_lines: Array[Dictionary] = []
	dlg_box.call("start_dialogue", empty_lines, true)
	await step_process_frames(1)
	assert_false(dlg_box.visible)
	assert_false(get_tree().paused)
	assert_signal_emitted(dlg_box, "dialogue_finished")


func test_t2_13_05_dialogue_rapid_confirm_reveals_then_advances_safely() -> void:
	var dlg_box := mount_scene("res://ui/dialogue/dialogue_box.tscn") as CanvasLayer
	var lines: Array[Dictionary] = [{"speaker": "Sam", "text": "Một câu thoại dài để kiểm tra typewriter."}]
	watch_signals(dlg_box)
	dlg_box.call("start_dialogue", lines, true)
	await step_process_frames(1)
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(1)
	assert_true(dlg_box.visible, "First confirm finishes reveal without closing")
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(1)
	assert_false(dlg_box.visible, "Second confirm completes single-line dialogue")
	assert_signal_emitted(dlg_box, "dialogue_finished")


func test_t2_14_01_main_menu_continue_disabled_without_save() -> void:
	SaveManager.delete_save()
	var mm := mount_scene("res://ui/menus/main_menu.tscn") as Control
	await step_process_frames(2)
	var continue_btn := mm.get_node("%ContinueButton") as Button
	assert_true(continue_btn.disabled, "Continue must be disabled when no save exists")


func test_t2_14_02_main_menu_new_game_prompts_overwrite_confirm_when_save_exists() -> void:
	CampaignProgress.complete_mission("s1")
	var mm := mount_scene("res://ui/menus/main_menu.tscn") as Control
	await step_process_frames(2)
	var new_btn := mm.get_node("%NewGameButton") as Button
	var overlay := mm.get_node("%ConfirmNewGameOverlay") as Control
	var cancel_btn := mm.get_node("%CancelNewGameButton") as Button
	assert_false(overlay.visible)
	# Trigger New Game when save exists -> must show confirmation overlay, NOT wipe s2 unlock!
	new_btn.pressed.emit()
	await step_process_frames(2)
	assert_true(overlay.visible, "ConfirmNewGameOverlay must become visible when save exists")
	assert_true(CampaignProgress.is_mission_unlocked("s2"), "Clicking Chơi mới with existing save must prompt confirmation before wiping progress")

	cancel_btn.pressed.emit()
	await step_process_frames(2)
	assert_false(overlay.visible, "CancelNewGameButton must hide confirmation overlay")
	assert_true(CampaignProgress.is_mission_unlocked("s2"), "Canceling New Game must preserve s2 unlock")


func test_t2_14_03_font_scale_presets_keep_visible_controls_non_zero() -> void:
	var menu_scenes := [
		"res://ui/menus/main_menu.tscn",
		"res://ui/menus/mission_select.tscn",
		"res://ui/menus/sam_profile.tscn",
		"res://ui/menus/settings_menu.tscn"
	]
	for sc: float in [0.9, 1.0, 1.15]:
		CampaignProgress.update_settings({"font_scale": sc})
		for scene_path: String in menu_scenes:
			var ui := mount_scene(scene_path)
			await step_process_frames(3)
			var bad := UiInspector.find_zero_size_visible_controls(ui)
			assert_true(bad.is_empty(), "No zero-size visible controls in %s at font_scale=%.2f" % [scene_path, sc])
			ui.queue_free()
			_mounted_nodes.erase(ui)
			await step_process_frames(1)

		# Also verify HUD and all populated modals at every font_scale preset
		var hud := mount_scene("res://ui/hud/game_hud.tscn") as CanvasLayer
		hud.call("update_vitals", 80.0, 100.0, 10.0, 30.0, 2)
		hud.call("update_timer", 20.0, 105.0, 1, 5)
		await step_process_frames(3)
		assert_true(UiInspector.find_zero_size_visible_controls(hud).is_empty(), "Zero-size in game_hud at %.2f" % sc)
		hud.queue_free()
		_mounted_nodes.erase(hud)

		var lu := mount_scene("res://ui/hud/level_up_modal.tscn") as CanvasLayer
		lu.call("show_choices", CampaignCatalog.get_run_upgrades().slice(0, 3), {})
		await step_process_frames(3)
		assert_true(UiInspector.find_zero_size_visible_controls(lu).is_empty(), "Zero-size in level_up_modal at %.2f" % sc)
		lu.queue_free()
		_mounted_nodes.erase(lu)

		var pm := mount_scene("res://ui/hud/permanent_upgrade_modal.tscn") as CanvasLayer
		pm.call("show_upgrade", "Màn 01 — S1", "Super AMOLED", "Galaxy S1 (Super AMOLED)", "Mở màu thế giới vĩnh viễn.")
		await step_process_frames(3)
		assert_true(UiInspector.find_zero_size_visible_controls(pm).is_empty(), "Zero-size in permanent_upgrade_modal at %.2f" % sc)
		pm.queue_free()
		_mounted_nodes.erase(pm)

		var pause := mount_scene("res://ui/hud/pause_menu.tscn") as CanvasLayer
		var empty_run_upgs: Array[Dictionary] = []
		var empty_perm_upgs: Array[String] = []
		pause.call("open_pause", empty_run_upgs, empty_perm_upgs, "")
		await step_process_frames(3)
		assert_true(UiInspector.find_zero_size_visible_controls(pause).is_empty(), "Zero-size in pause_menu at %.2f" % sc)
		pause.queue_free()
		_mounted_nodes.erase(pause)

		var res := mount_scene("res://ui/hud/result_screen.tscn") as CanvasLayer
		res.call("show_result", true, {"elapsed_sec": 60.0, "kills": 10, "level": 2, "wave": 2}, "", "")
		await step_process_frames(3)
		assert_true(UiInspector.find_zero_size_visible_controls(res).is_empty(), "Zero-size in result_screen at %.2f" % sc)
		res.queue_free()
		_mounted_nodes.erase(res)

		var dlg := mount_scene("res://ui/dialogue/dialogue_box.tscn") as CanvasLayer
		dlg.call("start_dialogue", CampaignCatalog.get_dialogue("dlg_s1_kcc_meeting"), true)
		await step_process_frames(3)
		assert_true(UiInspector.find_zero_size_visible_controls(dlg).is_empty(), "Zero-size in dialogue_box at %.2f" % sc)
		get_tree().paused = false
		dlg.queue_free()
		_mounted_nodes.erase(dlg)
		await step_process_frames(1)


func test_t2_14_04_locked_s2_to_s27_cards_have_no_crash_and_locked_notice() -> void:
	var ms := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(2)
	var grid := ms.get_node("%MissionGrid") as GridContainer
	assert_eq(grid.get_child_count(), 18)
	if grid.get_child_count() < 18:
		return
	for idx: int in range(1, 18):
		var card := grid.get_child(idx)
		var txt := UiInspector.find_all_text(card)
		assert_true(txt.contains("Chưa mở khóa") or txt.contains("TRÙM CUỐI"), "Locked card %d must show locked or final boss notice" % idx)
		for btn: BaseButton in UiInspector.collect_buttons(card):
			if btn is Button and (btn as Button).text.contains("Chơi"):
				assert_true(btn.disabled, "Locked stage button on card %d must be disabled" % idx)


func test_t2_14_05_every_button_across_all_ui_scenes_is_wired() -> void:
	for scene_path: String in [
		"res://ui/menus/main_menu.tscn",
		"res://ui/menus/mission_select.tscn",
		"res://ui/menus/sam_profile.tscn",
		"res://ui/menus/settings_menu.tscn",
		"res://ui/hud/game_hud.tscn",
		"res://ui/hud/level_up_modal.tscn",
		"res://ui/hud/pause_menu.tscn",
		"res://ui/hud/result_screen.tscn",
		"res://ui/hud/permanent_upgrade_modal.tscn",
		"res://ui/dialogue/dialogue_box.tscn"
	]:
		var ui := mount_scene(scene_path)
		if scene_path.ends_with("level_up_modal.tscn"):
			ui.call("show_choices", CampaignCatalog.get_run_upgrades().slice(0, 3), {})
		await step_process_frames(2)
		var unwired := UiInspector.find_unwired_buttons(ui)
		assert_true(unwired.is_empty(), "Unwired fake button found in %s" % scene_path)


func test_t2_15_01_rapid_xp_pickup_throttled_within_45ms() -> void:
	var pool: Array = AudioManager.get("_sfx_pool")
	for p: AudioStreamPlayer in pool:
		p.stop()
	AudioManager.set("_last_xp_play_ms", 0)
	for _i: int in range(20):
		AudioManager.play_sfx("xp_pickup")
	var playing_count := 0
	for p: AudioStreamPlayer in pool:
		if p.playing:
			playing_count += 1
	assert_lte(playing_count, 2, "XP pickup spam within <45ms must be throttled")


func test_t2_15_02_simultaneous_sfx_spam_capped_to_pool_size() -> void:
	for _i: int in range(30):
		AudioManager.play_sfx("crowbar_swing")
		AudioManager.play_ui("ui_click")
	var sfx_pool: Array = AudioManager.get("_sfx_pool")
	var ui_pool: Array = AudioManager.get("_ui_pool")
	assert_eq(sfx_pool.size(), AudioManager.SFX_POOL_SIZE)
	assert_eq(ui_pool.size(), AudioManager.UI_POOL_SIZE)


func test_t2_15_03_unknown_sfx_and_bgm_keys_noop_safely() -> void:
	AudioManager.play_sfx("nonexistent_sfx_key")
	AudioManager.play_ui("nonexistent_ui_key")
	assert_true(AudioManager.has_method("play_bgm"), "AudioManager must expose play_bgm")
	AudioManager.call("play_bgm", "nonexistent_bgm_key")


func test_t2_15_04_volume_zero_and_one_boundaries() -> void:
	CampaignProgress.update_settings({"sfx_vol": 0.0, "ui_vol": 1.0})
	var sfx_idx := AudioServer.get_bus_index(&"SFX")
	var ui_idx := AudioServer.get_bus_index(&"UI")
	assert_true(AudioServer.is_bus_mute(sfx_idx))
	assert_lte(AudioServer.get_bus_volume_db(sfx_idx), -72.0)
	assert_false(AudioServer.is_bus_mute(ui_idx))
	assert_almost_eq(AudioServer.get_bus_volume_db(ui_idx), 0.0, 0.1)


func test_t2_15_05_accessibility_toggles_suppress_damage_numbers_flash_shake() -> void:
	CampaignProgress.update_settings({"show_damage_numbers": false, "reduce_flash": true, "reduce_shake": true})
	var dmg := mount_scene("res://combat/effects/damage_number.tscn")
	dmg.call("setup", 42, Vector2.ZERO, false)
	await step_process_frames(2)
	assert_false(is_instance_valid(dmg), "DamageNumber must suppress itself when show_damage_numbers == false")

	var rs := RunState.new()
	rs.reset_for_mission("s1", 1)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.setup(rs, Vector2(1024, 720))
	sam.add_shake(10.0)
	assert_almost_eq(float(sam.get("_shake_intensity")), 0.0, 0.001, "reduce_shake must suppress camera shake")

	# Verify reduce_flash suppresses hit flash on both SamPlayer and EnemyBase
	sam.take_damage(10.0)
	var sam_mat: Variant = sam.get("_hit_flash_material")
	if sam_mat is ShaderMaterial:
		assert_almost_eq(float((sam_mat as ShaderMaterial).get_shader_parameter("flash_amount")), 0.0, 0.001, "reduce_flash must suppress Sam shader flash")
	assert_eq(sam.sprite.modulate, Color.WHITE, "reduce_flash must suppress Sam modulate flash")
	assert_eq(sam.fallback_visual.modulate, Color.WHITE)

	var enemy := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	enemy.setup(CampaignCatalog.get_enemy("enemy_drone_chaser"), sam)
	enemy.take_damage(5.0)
	var enemy_mat: Variant = enemy.get("_hit_flash_material")
	if enemy_mat is ShaderMaterial:
		assert_almost_eq(float((enemy_mat as ShaderMaterial).get_shader_parameter("flash_amount")), 0.0, 0.001, "reduce_flash must suppress Enemy shader flash")
	assert_eq(enemy.sprite.modulate, Color.WHITE, "reduce_flash must suppress Enemy modulate flash")
	assert_eq(enemy.fallback_visual.modulate, Color.WHITE)


func test_t2_16_01_sam_sprite_sheet_frame_bounds() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 1)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.setup(rs, Vector2(1024, 720))
	await step_physics_frames(4)
	var max_frames := sam.sprite.hframes * sam.sprite.vframes
	assert_lt(sam.sprite.frame, max_frames)
	assert_gte(sam.sprite.frame, 0)


func test_t2_16_02_sam_profile_uses_sam_master_png_without_null() -> void:
	var sp := mount_scene("res://ui/menus/sam_profile.tscn") as Control
	await step_process_frames(2)
	var portrait := sp.get_node("%PortraitRect") as TextureRect
	assert_not_null(portrait.texture)
	if portrait.texture != null:
		assert_true(portrait.texture.resource_path.ends_with("sam_master.png"))


func test_t2_16_03_spatial_grid_zero_radius_query_safe() -> void:
	if not ContractGuard.require_m4_pooling(self):
		return
	var grid_script := load("res://systems/run/spatial_grid.gd") as GDScript
	assert_not_null(grid_script)
	var grid: Object = grid_script.new()
	assert_true(grid.has_method("query_radius"), "SpatialGrid must expose query_radius()")
	var empty_zero: Array = grid.call("query_radius", Vector2.ZERO, 0.0)
	assert_true(empty_zero.is_empty(), "Empty SpatialGrid zero-radius query must return empty array")
	var empty_neg: Array = grid.call("query_radius", Vector2.ZERO, -5.0)
	assert_true(empty_neg.is_empty(), "Empty SpatialGrid negative-radius query must return empty array")

	var item := RefCounted.new()
	grid.call("insert", item, Vector2.ZERO)
	var pop_zero: Array = grid.call("query_radius", Vector2.ZERO, 0.0)
	assert_true(pop_zero.is_empty(), "Populated SpatialGrid zero-radius query must return empty array")
	var pop_neg: Array = grid.call("query_radius", Vector2.ZERO, -5.0)
	assert_true(pop_neg.is_empty(), "Populated SpatialGrid negative-radius query must return empty array")
	var pop_pos: Array = grid.call("query_radius", Vector2.ZERO, 10.0)
	assert_eq(pop_pos.size(), 1, "Populated SpatialGrid positive-radius query should return inserted item")


func test_t2_16_04_object_pool_exhaustion_boundary() -> void:
	if not ContractGuard.require_m4_pooling(self):
		return
	var packed := PackedScene.new()
	var proto := Node2D.new()
	proto.name = "PoolItem"
	packed.pack(proto)
	proto.free()

	var parent := mount_node(Node2D.new()) as Node2D
	var pool := ObjectPool.new(packed, parent, 2)
	var a := pool.acquire()
	var b := pool.acquire()
	assert_not_null(a)
	assert_not_null(b)
	assert_true(pool.is_exhausted())
	assert_null(pool.acquire(), "Pool at max_size=2 must return null")

	a.free()
	assert_false(pool.is_exhausted(), "External free() must free capacity slot")
	var c := pool.acquire()
	assert_not_null(c)
	assert_eq(pool.get_total_count(), 2)
	pool.clear()


func test_t2_16_05_500_enemy_benchmark_readiness() -> void:
	if not ContractGuard.require_resources(self, ["res://systems/run/object_pool.gd", "res://systems/run/spatial_grid.gd"], "PENDING_M4"):
		return
	assert_true(ResourceLoader.exists("res://systems/debug/bench_runner.gd"), "M4 should provide bench_runner.gd")
