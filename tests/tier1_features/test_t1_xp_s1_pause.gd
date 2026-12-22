extends TestBase

## Tier 1 Feature Tests: REQ-09 (XP & Level-Up), REQ-10 (S1 AMOLED), REQ-13 (Pause & Dialogue)


func test_t1_09_01_xp_gem_pickup_adds_xp_to_run_state() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 1)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.global_position = Vector2.ZERO
	sam.setup(rs, Vector2(1024.0, 720.0))

	var gem := mount_scene("res://world/xp_gem.tscn") as XpGem
	var got_xp: Array[int] = []
	gem.collected.connect(func(amt: int) -> void: got_xp.append(amt))
	gem.setup(Vector2(10.0, 0.0), 15, sam)
	await step_physics_frames(6)
	assert_eq(got_xp, [15], "XpGem inside pickup radius must collect and emit xp_amount")


func test_t1_09_02_single_level_up_advances_level_and_subtracts_xp() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 2)
	var needed := rs.xp_to_next
	var leveled := rs.add_xp(needed)
	assert_true(leveled)
	assert_eq(rs.level, 2)
	assert_eq(rs.xp, 0)


func test_t1_09_03_multi_level_overflow_in_single_xp_gain() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 3)
	var lvl1_need := rs.xp_to_next
	# Compute threshold for level 2 via single-step reference or known formula
	var ref := RunState.new()
	ref.reset_for_mission("s1", 3)
	ref.add_xp(lvl1_need)
	var lvl2_need := ref.xp_to_next

	rs.add_xp(lvl1_need + lvl2_need + 5)
	assert_eq(rs.level, 3, "Single XP drop covering 2 levels must overflow cleanly from level 1 -> 3")
	assert_eq(rs.xp, 5, "Remainder XP after multi-level overflow must equal 5")


func test_t1_09_04_level_up_modal_displays_run_scope_label_and_pauses() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.call("_on_xp_collected", s1.run_state.xp_to_next)
	await step_process_frames(2)

	assert_true(get_tree().paused, "Level-up modal must pause SceneTree")
	var modal: CanvasLayer = s1.get("_level_up_modal") as CanvasLayer
	assert_not_null(modal)
	assert_true(modal.visible)
	var txt := UiInspector.find_all_text(modal)
	assert_false(txt.contains("Hiệu lực: Trong lượt hiện tại"), "Level-up modal must omit redundant run scope label")
	assert_true(txt.contains("THĂNG CẤP"), "Level-up modal must display THĂNG CẤP title")


func test_t1_09_05_choose_1_keyboard_selects_upgrade_and_unpauses() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.call("_on_xp_collected", s1.run_state.xp_to_next)
	await step_process_frames(2)
	pass_samsung_quiz_if_active(s1)
	await step_process_frames(1)

	InputSim.tap_action_event(get_tree(), "choose_1")
	await step_process_frames(2)
	assert_false(get_tree().paused, "Selecting upgrade via choose_1 must unpause gameplay")
	assert_false(s1.run_state.run_upgrade_levels.is_empty(), "Selected upgrade must be applied to RunState")


func test_t1_10_01_fresh_s1_starts_monochrome() -> void:
	var s1 := mount_scene("res://missions/s1_rd_center.tscn") as S1RdCenterMission
	await step_physics_frames(2)
	assert_false(CampaignProgress.is_color_world_unlocked())
	var mat := s1.color_overlay_rect.material as ShaderMaterial
	assert_not_null(mat)
	assert_almost_eq(float(mat.get_shader_parameter("color_amount")), 0.0, 0.01)


func test_t1_10_02_pre_amoled_entities_remain_visible_and_distinct() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	assert_true(s1.sam.visible)
	assert_true(s1.sam.sprite.visible or s1.sam.fallback_visual.visible)
	s1.call("_spawn_galaxy_s1")
	var gs1: GalaxyS1Amoled = s1.get("_galaxy_s1_node") as GalaxyS1Amoled
	assert_not_null(gs1)
	assert_true(gs1.visible)


func test_t1_10_03_collecting_galaxy_s1_unlocks_color_world_permanently() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.call("_spawn_galaxy_s1")
	var gs1: GalaxyS1Amoled = s1.get("_galaxy_s1_node") as GalaxyS1Amoled
	assert_not_null(gs1)
	gs1.global_position = s1.sam.global_position
	await step_physics_frames(4)

	assert_true(s1.run_state.galaxy_s1_collected)
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s1_super_amoled"))
	assert_true(CampaignProgress.is_color_world_unlocked())
	await advance_neo_dialogue_with_confirm(s1.get("_dialogue_box") as CanvasLayer)
	# Wait for 1.5s color reveal tween (TWEEN_PAUSE_PROCESS) to reach > 0.95
	await get_tree().create_timer(1.65, true).timeout
	var mat := s1.color_overlay_rect.material as ShaderMaterial
	assert_not_null(mat)
	assert_gt(float(mat.get_shader_parameter("color_amount")), 0.95, "Live S1 AMOLED tween must reveal color_amount > 0.95")


func test_t1_10_04_permanent_upgrade_modal_labels_vinh_vien() -> void:
	var pm := mount_scene("res://ui/hud/permanent_upgrade_modal.tscn") as CanvasLayer
	pm.call("show_upgrade", "Màn 01 — S1", "Super AMOLED", "Galaxy S1 (Super AMOLED)", "Mở màu thế giới vĩnh viễn.")
	await step_process_frames(2)
	var txt := UiInspector.find_all_text(pm)
	assert_true(txt.to_lower().contains("vĩnh viễn"), "Permanent modal must explicitly label 'Vĩnh viễn'")


func test_t1_10_05_replaying_s1_after_amoled_unlock_starts_in_color() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "evt_s1_replay_color")
	var s1 := mount_scene("res://missions/s1_rd_center.tscn") as S1RdCenterMission
	await step_physics_frames(2)
	var mat := s1.color_overlay_rect.material as ShaderMaterial
	assert_not_null(mat)
	assert_almost_eq(float(mat.get_shader_parameter("color_amount")), 1.0, 0.01)
	assert_false(get_tree().paused, "Unlocked replay must not pause on AwakeningSplash")
	assert_true(s1.sam.is_attacks_enabled(), "Unlocked replay must enable Sam attacks immediately")
	assert_true((s1.get("_hud") as CanvasLayer).visible, "Unlocked replay must show GameHUD immediately")


func test_t1_13_01_pause_game_action_opens_pause_menu_and_pauses_tree() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	InputSim.tap_action_event(get_tree(), "pause_game")
	await step_process_frames(2)
	assert_true(get_tree().paused)
	var pause_menu: CanvasLayer = s1.get("_pause_menu") as CanvasLayer
	assert_not_null(pause_menu)
	assert_true(pause_menu.visible)


func test_t1_13_02_gameplay_freezes_completely_during_scene_tree_pause() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(4)
	var enemy := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	enemy.global_position = Vector2(300.0, 0.0)
	enemy.setup(CampaignCatalog.get_enemy("enemy_drone_chaser"), s1.sam)

	var container := mount_node(Node2D.new()) as Node2D
	var proj := load("res://combat/projectiles/enemy_projectile.tscn").instantiate() as EnemyProjectile
	container.add_child(proj)
	proj.setup(Vector2(140.0, 0.0), Vector2.LEFT, 10.0, 220.0)
	s1.sam.crowbar_weapon.set("_cooldown_timer", 0.02)

	s1.call("_open_pause_menu")
	InputSim.press_action("move_right")
	var sam_pos_before: Vector2 = s1.sam.global_position
	var enemy_pos_before: Vector2 = enemy.global_position
	var proj_pos_before: Vector2 = proj.global_position
	var cd_before: float = float(s1.sam.crowbar_weapon.get("_cooldown_timer"))
	var time_before: float = s1.run_state.elapsed_time
	var count_before: int = s1.enemies_root.get_child_count()

	await step_physics_frames(25)
	assert_eq(s1.sam.global_position, sam_pos_before, "Sam must not move while paused")
	assert_eq(enemy.global_position, enemy_pos_before, "Enemy must not move while paused")
	assert_eq(proj.global_position, proj_pos_before, "EnemyProjectile must not move while paused")
	assert_almost_eq(float(s1.sam.crowbar_weapon.get("_cooldown_timer")), cd_before, 0.0001, "CrowbarWeapon cooldown must freeze while paused")
	assert_almost_eq(s1.run_state.elapsed_time, time_before, 0.0001, "Elapsed timer must freeze while paused")
	assert_eq(s1.enemies_root.get_child_count(), count_before, "Wave spawning must freeze while paused")


func test_t1_13_03_resuming_unpauses_gameplay_cleanly() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.call("_open_pause_menu")
	assert_true(get_tree().paused)
	s1.call("_close_pause_menu")
	await step_physics_frames(4)
	assert_false(get_tree().paused)
	assert_gt(s1.run_state.elapsed_time, 0.0)


func test_t1_13_04_focus_out_auto_pauses_when_enabled() -> void:
	assert_true(CampaignProgress.settings.has("auto_pause_on_focus_loss"), "Settings must include auto_pause_on_focus_loss")
	CampaignProgress.update_settings({"auto_pause_on_focus_loss": true})
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await step_process_frames(2)
	assert_true(get_tree().paused, "Focus-out must pause when auto_pause_on_focus_loss is true")
	var pause_menu: CanvasLayer = s1.get("_pause_menu") as CanvasLayer
	assert_true(pause_menu.visible)


func test_t1_13_05_dialogue_box_pauses_and_advances_on_confirm() -> void:
	var dlg_box := mount_scene("res://ui/dialogue/dialogue_box.tscn") as CanvasLayer
	assert_not_null(dlg_box)
	var dlg_data := CampaignCatalog.get_dialogue("dlg_s1_kcc_meeting")
	assert_not_null(dlg_data)

	watch_signals(dlg_box)
	# Part A: can_skip=false hides %SkipButton and confirm advances to completion
	dlg_box.call("start_dialogue", dlg_data, false)
	await step_process_frames(2)
	assert_true(dlg_box.visible)
	assert_true(get_tree().paused, "DialogueBox must freeze SceneTree during dialogue")
	var skip_btn := dlg_box.get_node("%SkipButton") as Button
	assert_false(skip_btn.visible, "SkipButton must be hidden when can_skip == false")

	await advance_neo_dialogue_with_confirm(dlg_box)
	assert_signal_emitted_with_parameters(dlg_box, "dialogue_finished", ["dlg_s1_kcc_meeting", false])
	assert_false(dlg_box.visible)
	assert_false(get_tree().paused)

	# Part B: can_skip=true shows %SkipButton and pressing it finishes with was_skipped=true
	dlg_box.call("start_dialogue", dlg_data, true)
	await step_process_frames(2)
	assert_true(dlg_box.visible)
	assert_true(get_tree().paused)
	assert_true(skip_btn.visible, "SkipButton must be visible when can_skip == true")
	skip_btn.pressed.emit()
	await step_process_frames(2)
	assert_signal_emitted_with_parameters(dlg_box, "dialogue_finished", ["dlg_s1_kcc_meeting", true])
	assert_false(dlg_box.visible)
	assert_false(get_tree().paused)


func test_t1_11_01_s2_scene_and_scene_router_mapping() -> void:
	if not ContractGuard.require_resource(self, "res://missions/s2_rd_center.tscn", "PENDING_M3"):
		return
	var s2 := mount_scene("res://missions/s2_rd_center.tscn")
	assert_not_null(s2, "S2 scene must instantiate cleanly")
	var mission_scenes: Variant = SceneRouter.get("MISSION_SCENES")
	assert_true(mission_scenes is Dictionary and (mission_scenes as Dictionary).has("s2"), "SceneRouter must map 's2'")


func test_t1_11_02_s2_wave_progression_and_mission_data() -> void:
	if not ContractGuard.require_resource(self, "res://missions/s2_rd_center.tscn", "PENDING_M3"):
		return
	var m_s2 := CampaignCatalog.get_mission("s2")
	assert_not_null(m_s2, "CampaignCatalog must define s2 MissionData")
	var s2 := mount_scene("res://missions/s2_rd_center.tscn")
	await step_physics_frames(3)
	assert_not_null(s2.get("sam"), "S2 must spawn Sam")


func test_t1_11_03_s2_slim_greaves_increases_move_speed_permanently() -> void:
	if not ContractGuard.require_resources(self, ["res://missions/s2_rd_center.tscn", "res://world/s2_slim_greaves.tscn"], "PENDING_M3"):
		return
	var base_speed := float(StatCalculator.compute({}, {}, {})["move_speed"])
	var s2 := mount_scene("res://missions/s2_rd_center.tscn")
	assert_not_null(s2)
	await step_physics_frames(2)
	var collected := await collect_s2_greaves_in_mission(s2)
	assert_true(collected, "Collecting Giáp chân in S2 must unlock perm_s2_slim_design")
	var boosted_speed := float((s2.get("run_state") as RunState).get_computed_stats()["move_speed"])
	assert_gt(boosted_speed, base_speed, "perm_s2_slim_design (Giáp chân) must increase move_speed")


func test_t1_11_04_exit_hall_gate_starts_locked_before_neo_pacified() -> void:
	if not ContractGuard.require_resource(self, "res://world/exit_hall_gate.tscn", "PENDING_M3"):
		return
	var gate := mount_scene("res://world/exit_hall_gate.tscn")
	assert_not_null(gate)
	await step_process_frames(1)
	assert_true(gate.has_method("is_unlocked"), "ExitHallGate must expose is_unlocked()")
	assert_false(bool(gate.call("is_unlocked")), "ExitHallGate must start locked before Boss Neo pacified")


func test_t1_11_05_exit_hall_gate_unlocks_and_completes_s2() -> void:
	if not ContractGuard.require_resources(self, ["res://missions/s2_rd_center.tscn", "res://actors/bosses/neo_boss.tscn", "res://world/exit_hall_gate.tscn"], "PENDING_M3"):
		return
	CampaignProgress.complete_mission("s1")
	var s2 := mount_scene("res://missions/s2_rd_center.tscn")
	assert_not_null(s2)
	await step_physics_frames(2)
	var neo: Node = await ensure_s2_boss_neo(s2)
	var gate: Node = find_node_with_method(s2, "is_unlocked")
	assert_not_null(neo)
	assert_not_null(gate)
	assert_false(bool(gate.call("is_unlocked")))

	neo.call("take_damage", 999999.0, Vector2.ZERO)
	await step_process_frames(2)
	await advance_neo_dialogue_with_confirm(s2.get("_dialogue_box") as CanvasLayer)
	assert_true(bool(gate.call("is_unlocked")), "ExitHallGate must unlock automatically after Neo dialogue")

	var sam_node := s2.get("sam") as Node2D
	sam_node.global_position = (gate as Node2D).global_position
	await step_physics_frames(4)
	assert_true(CampaignProgress.is_mission_completed("s2"), "Traversing unlocked ExitHallGate must complete s2")


func test_t1_12_01_boss_neo_spawns_in_combat_state() -> void:
	if not ContractGuard.require_resource(self, "res://actors/bosses/neo_boss.tscn", "PENDING_M3"):
		return
	var neo := mount_scene("res://actors/bosses/neo_boss.tscn")
	assert_not_null(neo)
	await step_process_frames(1)
	assert_true(neo.has_method("is_hostile"), "NeoBoss must expose is_hostile()")
	assert_true(bool(neo.call("is_hostile")), "Neo must begin encounter in hostile COMBAT state")


func test_t1_12_02_boss_neo_hp_zero_stops_combat_and_stays_alive() -> void:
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
	assert_true(is_instance_valid(neo) and not neo.is_queued_for_deletion(), "Neo must NOT die or be queue_free()'d at HP=0")
	assert_false(bool(neo.call("is_hostile")), "Neo must stop attacking at HP=0")


func test_t1_12_03_boss_neo_r2_dialogue_has_exact_3_verbatim_lines() -> void:
	if not ContractGuard.require_resource(self, "res://actors/bosses/neo_boss.tscn", "PENDING_M3"):
		return
	var dlg := CampaignCatalog.get_dialogue("dlg_neo_post_battle")
	assert_not_null(dlg)
	assert_eq(dlg.lines.size(), 3, "R2 Boss Neo dialogue must contain exact 3 lines")
	assert_eq(str(dlg.lines[0].get("text", "")), "Người cũng mạnh đấy ! Đúng là thời thế loạn lạc, kẻ mạnh như vậy mà phải đi ăn trộm, ăn cắp để kiếm ăn.")
	assert_eq(str(dlg.lines[1].get("text", "")), "Ta nhắc lại lần nữa, ta không phải kẻ trộm, những đồ này là ta nhặt được và Kiên Cún Con đồng ý cho ta.")
	assert_eq(str(dlg.lines[2].get("text", "")), "Ồ...Hoá ra ngươi là người quen của Kiên Cún Con, anh em 1 nhà cả. Ta nóng vội rồi, cậu đi qua đi")


func test_t1_12_04_boss_neo_post_dialogue_friendly_and_gate_unlock() -> void:
	if not ContractGuard.require_resources(self, ["res://missions/s2_rd_center.tscn", "res://actors/bosses/neo_boss.tscn", "res://world/exit_hall_gate.tscn"], "PENDING_M3"):
		return
	var s2 := mount_scene("res://missions/s2_rd_center.tscn")
	assert_not_null(s2)
	await step_physics_frames(2)
	var neo: Node = await ensure_s2_boss_neo(s2)
	var gate: Node = find_node_with_method(s2, "is_unlocked")
	assert_not_null(neo)
	assert_not_null(gate)
	assert_true(s2.has_method("clear_all_combat_hazards"), "S2/MissionController must expose clear_all_combat_hazards()")

	var container := mount_node(Node2D.new()) as Node2D
	var proj := load("res://combat/projectiles/enemy_projectile.tscn").instantiate() as EnemyProjectile
	container.add_child(proj)
	proj.setup(Vector2(100.0, 0.0), Vector2.LEFT)

	neo.call("take_damage", 999999.0, Vector2.ZERO)
	await step_process_frames(2)
	assert_false(is_instance_valid(proj), "Neo HP=0 must auto-clear active projectiles")
	await advance_neo_dialogue_with_confirm(s2.get("_dialogue_box") as CanvasLayer)

	assert_true(is_instance_valid(neo) and not neo.is_queued_for_deletion())
	assert_false(bool(neo.call("is_hostile")))
	assert_true(bool(gate.call("is_unlocked")), "ExitHallGate must unlock automatically post-dialogue")
	assert_true(bool(CampaignProgress.get_story_flag("neo_rd_pacified", false)))


func test_t1_12_05_boss_neo_encounter_saves_s2_completion() -> void:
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
	await step_physics_frames(4)

	CampaignProgress.unlocked_missions = ["s1"]
	CampaignProgress.completed_missions = []
	CampaignProgress.story_flags = {}
	CampaignProgress.load_from_disk()
	assert_true(CampaignProgress.is_mission_completed("s2"))
	assert_true(CampaignProgress.is_mission_unlocked("s3"))
	assert_true(bool(CampaignProgress.get_story_flag("neo_rd_pacified", false)))

