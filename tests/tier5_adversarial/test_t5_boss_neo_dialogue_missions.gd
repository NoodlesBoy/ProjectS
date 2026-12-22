extends TestBase

## Tier 5 Adversarial Tests: NeoBoss, DialogueBox, S1/S2 Missions, ExitHallGate, Focus-Loss, Shaders

const R2_LINE_1_NEO := "Người cũng mạnh đấy ! Đúng là thời thế loạn lạc, kẻ mạnh như vậy mà phải đi ăn trộm, ăn cắp để kiếm ăn."
const R2_LINE_2_SAM := "Ta nhắc lại lần nữa, ta không phải kẻ trộm, những đồ này là ta nhặt được và Kiên Cún Con đồng ý cho ta."
const R2_LINE_3_NEO := "Ồ...Hoá ra ngươi là người quen của Kiên Cún Con, anh em 1 nhà cả. Ta nóng vội rồi, cậu đi qua đi"


func test_t5_17_actor_nan_damage_rejected_on_sam_enemy_neo() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 10)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.setup(rs, Vector2(1024, 720))
	sam.take_damage(NAN)
	assert_false(is_nan(rs.hp), "Sam HP must never become NaN")
	assert_almost_eq(rs.hp, rs.max_hp, 0.01)

	var enemy := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	enemy.setup(CampaignCatalog.get_enemy("enemy_drone_chaser"), sam)
	var e_hp := enemy.hp
	enemy.take_damage(NAN)
	assert_false(is_nan(enemy.hp), "Enemy HP must never become NaN")
	assert_almost_eq(enemy.hp, e_hp, 0.01)

	var neo := mount_scene("res://actors/bosses/neo_boss.tscn") as NeoBoss
	neo.setup(sam)
	var n_hp := neo.hp
	neo.take_damage(NAN)
	assert_false(is_nan(neo.hp), "Neo HP must never become NaN")
	assert_almost_eq(neo.hp, n_hp, 0.01)


func test_t5_18_neo_boss_double_lethal_hit_same_frame_and_post_pacify_hits() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s2", 20)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.setup(rs, Vector2(1024, 832))
	var neo := mount_scene("res://actors/bosses/neo_boss.tscn") as NeoBoss
	neo.setup(sam)
	watch_signals(neo)

	# Two lethal hits in the exact same frame
	neo.take_damage(9999.0, Vector2.RIGHT * 200.0)
	neo.take_damage(9999.0, Vector2.LEFT * 200.0)

	assert_signal_emit_count(neo, "battle_pacified", 1)
	assert_signal_emit_count(neo, "dialogue_requested", 1)
	assert_eq(neo.get_state(), NeoBoss.State.PACIFIED_DIALOGUE)
	assert_almost_eq(neo.hp, 0.0, 0.001)
	assert_false(neo.is_hostile())

	# Hit during PACIFIED_DIALOGUE and FRIENDLY_IDLE
	assert_false(neo.take_damage(500.0))
	neo.enter_friendly_idle()
	assert_eq(neo.get_state(), NeoBoss.State.FRIENDLY_IDLE)
	assert_false(neo.take_damage(500.0))
	assert_true(is_instance_valid(neo) and not neo.is_queued_for_deletion())


func test_t5_19_neo_boss_clears_slash_waves_and_minions_on_pacify() -> void:
	var s2 := mount_scene("res://missions/s2_rd_center.tscn") as S2RdCenterMission
	await step_physics_frames(2)
	var neo := await ensure_s2_boss_neo(s2) as NeoBoss
	assert_not_null(neo)

	# Spawn active NeoSlashWave fan + EnemyProjectile + EnemyBase minion
	neo.call("_fire_slash_wave_fan", Vector2.DOWN)
	var minion := s2.spawn_pooled_enemy(CampaignCatalog.get_enemy("enemy_drone_chaser"), Vector2(200.0, 200.0))
	assert_not_null(minion)
	await step_physics_frames(2)
	assert_gt(get_tree().get_nodes_in_group("combat_hazards").size(), 0)

	neo.take_damage(99999.0)
	await step_process_frames(2)
	assert_true(get_tree().get_nodes_in_group("combat_hazards").is_empty(), "All NeoSlashWave hazards must be cleared on HP=0")
	assert_true(get_tree().get_nodes_in_group("enemy_projectiles").is_empty())
	assert_false(minion.is_in_group("enemies"))


func test_t5_20_s2_simultaneous_sam_death_and_neo_pacify_no_modal_overlap() -> void:
	var s2 := mount_scene("res://missions/s2_rd_center.tscn") as S2RdCenterMission
	await step_physics_frames(2)
	var neo := await ensure_s2_boss_neo(s2) as NeoBoss

	s2.sam.take_damage(9999.0)
	neo.take_damage(9999.0)
	await step_process_frames(2)

	var res := s2.get("_result_screen") as CanvasLayer
	var dlg := s2.get("_dialogue_box") as CanvasLayer
	assert_true(res.visible, "ResultScreen must be visible on Sam defeat")
	assert_false(dlg.visible, "DialogueBox must NOT open over ResultScreen when Sam died on same frame")
	assert_eq(str(s2.get("_active_modal")), "result")


func test_t5_21_s2_greaves_modal_and_neo_pacify_no_modal_overlap() -> void:
	var s2 := mount_scene("res://missions/s2_rd_center.tscn") as S2RdCenterMission
	await step_physics_frames(2)
	var neo := await ensure_s2_boss_neo(s2) as NeoBoss

	s2.call("_on_greaves_collected")
	neo.take_damage(9999.0)
	await step_process_frames(2)

	var pm := s2.get("_perm_modal") as CanvasLayer
	var dlg := s2.get("_dialogue_box") as CanvasLayer
	# Both must NOT be visible simultaneously
	assert_false(pm.visible and dlg.visible, "PermanentUpgradeModal and DialogueBox must never overlap simultaneously")


func test_t5_22_s2_exit_hall_flanking_walls_block_gate_bypass() -> void:
	var s2 := mount_scene("res://missions/s2_rd_center.tscn") as S2RdCenterMission
	await step_physics_frames(2)
	var gate: ExitHallGate = s2.get("_exit_gate") as ExitHallGate
	assert_not_null(gate)
	assert_false(gate.is_unlocked())

	var gate_y: float = gate.global_position.y
	for test_x: float in [-60.0, -56.0, -52.0, -48.0, 0.0, 48.0, 52.0, 56.0, 60.0]:
		s2.sam.global_position = Vector2(test_x, gate_y + 68.0)
		InputSim.press_action("move_up")
		await step_physics_frames(25)
		InputSim.release_all(get_tree())
		assert_gte(s2.sam.global_position.y, gate_y, "Flanking walls + locked gate must block Sam at x=%.1f" % test_x)
		assert_false(CampaignProgress.is_mission_completed("s2"))


func test_t5_23_s2_exit_hall_gate_idempotency_across_replay_and_skip() -> void:
	CampaignProgress.complete_mission("s1")
	var s2 := mount_scene("res://missions/s2_rd_center.tscn") as S2RdCenterMission
	await step_physics_frames(2)

	# Verify exact verbatim 3 lines on first encounter + no Skip button
	var neo := await ensure_s2_boss_neo(s2) as NeoBoss
	var gate := s2.get("_exit_gate") as ExitHallGate
	neo.take_damage(99999.0)
	await step_process_frames(2)

	var dlg_box := s2.get("_dialogue_box") as CanvasLayer
	var skip_btn := dlg_box.get_node("%SkipButton") as Button
	var speaker_lbl := dlg_box.get_node("%SpeakerLabel") as Label
	var text_lbl := dlg_box.get_node("%DialogueText") as Label
	assert_false(skip_btn.visible)
	assert_eq(speaker_lbl.text, "Neo")
	assert_eq(text_lbl.text, R2_LINE_1_NEO)
	await advance_neo_dialogue_with_confirm(dlg_box)

	assert_true(gate.is_unlocked())
	s2.sam.global_position = gate.global_position
	await step_physics_frames(4)
	assert_true(CampaignProgress.is_mission_completed("s2"))
	assert_true(bool(CampaignProgress.get_story_flag("neo_rd_pacified", false)))

	# Replay & skip
	s2.queue_free()
	_mounted_nodes.erase(s2)
	await step_process_frames(2)

	var s2_r := mount_scene("res://missions/s2_rd_center.tscn") as S2RdCenterMission
	await step_physics_frames(2)
	var neo_r := await ensure_s2_boss_neo(s2_r) as NeoBoss
	var gate_r := s2_r.get("_exit_gate") as ExitHallGate
	neo_r.take_damage(99999.0)
	await step_process_frames(2)
	var dlg_r := s2_r.get("_dialogue_box") as CanvasLayer
	var skip_r := dlg_r.get_node("%SkipButton") as Button
	assert_true(skip_r.visible)
	skip_r.pressed.emit()
	await step_process_frames(2)

	assert_true(gate_r.is_unlocked())
	s2_r.sam.global_position = gate_r.global_position
	await step_physics_frames(4)
	assert_eq(CampaignProgress.completed_missions.count("s2"), 1)


func test_t5_24_dialogue_box_closed_guard_reentrancy_and_pause_restore() -> void:
	var dlg := mount_scene("res://ui/dialogue/dialogue_box.tscn") as CanvasLayer
	await step_process_frames(1)
	watch_signals(dlg)

	# Pressing skip/next while closed must be a no-op
	dlg.call("_on_skip_pressed")
	dlg.call("_on_next_pressed")
	assert_signal_emit_count(dlg, "dialogue_finished", 0, "Closed DialogueBox must not emit dialogue_finished")

	# Pre-paused state must be preserved when DialogueBox closes
	get_tree().paused = true
	dlg.call("start_dialogue", [{"speaker": "Sam", "text": "Test."}], true)
	await step_process_frames(1)
	dlg.call("_on_skip_pressed")
	await step_process_frames(1)
	assert_true(get_tree().paused, "DialogueBox must restore pre-existing paused=true state")
	get_tree().paused = false

	# Real KEY_ENTER advances reveal -> next line -> finish cleanly
	var lines: Array[Dictionary] = [
		{"speaker": "Neo", "text": "Line one text."},
		{"speaker": "Sam", "text": "Line two text."}
	]
	dlg.call("start_dialogue", lines, false)
	await step_process_frames(1)
	InputSim.push_key_event(get_tree(), KEY_ENTER, true)
	InputSim.push_key_event(get_tree(), KEY_ENTER, false)
	await step_process_frames(1)
	assert_eq(int(dlg.get("_current_index")), 0, "1st Enter must only finish typewriter reveal on line 0")
	assert_false(bool(dlg.get("_is_revealing")))

	InputSim.push_key_event(get_tree(), KEY_ENTER, true)
	InputSim.push_key_event(get_tree(), KEY_ENTER, false)
	await step_process_frames(1)
	assert_eq(int(dlg.get("_current_index")), 1, "2nd Enter must advance to line 1")


func test_t5_25_mission_focus_out_auto_pause_and_modal_guards() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)

	# Focus out during active combat pauses when enabled
	CampaignProgress.update_settings({"auto_pause_on_focus_loss": true})
	s1.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await step_process_frames(1)
	assert_true(get_tree().paused)
	assert_eq(str(s1.get("_active_modal")), "pause")
	s1.call("_close_pause_menu")

	# Focus out during level_up must NOT overwrite with pause
	s1.call("_on_xp_collected", s1.run_state.xp_to_next)
	await step_process_frames(1)
	assert_eq(str(s1.get("_active_modal")), "level_up")
	s1.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await step_process_frames(1)
	assert_eq(str(s1.get("_active_modal")), "level_up")
	pass_samsung_quiz_if_active(s1)
	InputSim.tap_action_event(get_tree(), "choose_1")
	await step_process_frames(1)

	# Focus out when disabled must NOT pause
	CampaignProgress.update_settings({"auto_pause_on_focus_loss": false})
	s1.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await step_process_frames(1)
	assert_false(get_tree().paused)


func test_t5_26_s1_amoled_shader_toggle_and_font_scale_presets() -> void:
	# Font scale cycle 0.9 -> 1.15 -> 1.0 -> 0.9 must not compound
	var theme := load("res://ui/theme/game_theme.tres") as Theme
	for sc: float in [0.9, 1.15, 1.0, 0.9]:
		CampaignProgress.update_settings({"font_scale": sc})
		assert_eq(theme.default_font_size, maxi(10, int(roundf(16.0 * sc))))

	# S1 pre-AMOLED -> collect -> post-AMOLED
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	var mat := s1.color_overlay_rect.material as ShaderMaterial
	assert_almost_eq(float(mat.get_shader_parameter("color_amount")), 0.0, 0.01)
	s1.call("_on_galaxy_s1_collected")
	await get_tree().create_timer(1.65, true).timeout
	assert_gt(float(mat.get_shader_parameter("color_amount")), 0.95)
	await advance_neo_dialogue_with_confirm(s1.get("_dialogue_box") as CanvasLayer)


func test_t5_27_safe_spawn_distance_all_corners_and_obstacles() -> void:
	for scene_path: String in ["res://missions/s1_rd_center.tscn", "res://missions/s2_rd_center.tscn"]:
		var m := mount_scene(scene_path) as MissionControllerBase
		if m != null and m.has_method("skip_prologue_for_combat"):
			m.call("skip_prologue_for_combat")
		await step_physics_frames(2)
		var half: Vector2 = m.get("_arena_playable_half")
		var test_positions: Array[Vector2] = [
			Vector2.ZERO,
			Vector2(-half.x + 32.0, -half.y + 32.0),
			Vector2(half.x - 32.0, -half.y + 32.0),
			Vector2(-half.x + 32.0, half.y - 32.0),
			Vector2(half.x - 32.0, half.y - 32.0),
			Vector2(-380.0, -240.0)
		]
		for p: Vector2 in test_positions:
			m.sam.global_position = p
			for _i: int in range(8):
				var sp: Vector2 = m.call("_find_safe_spawn_position")
				assert_gte(sp.distance_to(p), MissionControllerBase.MIN_SPAWN_DIST_FROM_SAM)
				assert_lte(absf(sp.x), half.x)
				assert_lte(absf(sp.y), half.y)
		m.queue_free()
		_mounted_nodes.erase(m)
		await step_process_frames(1)


func test_t5_29_play_dialogue_does_not_overlap_open_level_up_modal() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)

	# Open LevelUpModal first
	s1.call("_on_xp_collected", s1.run_state.xp_to_next)
	await step_process_frames(1)
	var lu := s1.get("_level_up_modal") as CanvasLayer
	var dlg := s1.get("_dialogue_box") as CanvasLayer
	assert_true(lu.visible, "LevelUpModal should be open")
	assert_eq(str(s1.get("_active_modal")), "level_up")

	# Direct play_dialogue() while LevelUpModal is open must NOT overlap or clobber _active_modal
	var cb_state := {"called": false}
	s1.play_dialogue("dlg_s1_kcc_meeting", func() -> void: cb_state["called"] = true)
	await step_process_frames(1)
	assert_true(lu.visible, "LevelUpModal must remain visible")
	assert_false(dlg.visible, "DialogueBox must NOT open simultaneously on top of LevelUpModal")
	assert_eq(str(s1.get("_active_modal")), "level_up", "_active_modal must remain 'level_up'")
	assert_false(bool(cb_state["called"]))

	# Choose upgrade to close LevelUpModal -> queued dialogue must flush cleanly
	pass_samsung_quiz_if_active(s1)
	InputSim.tap_action_event(get_tree(), "choose_1")
	await step_process_frames(2)
	assert_false(lu.visible)
	assert_true(dlg.visible, "Queued dialogue must flush after LevelUpModal closes")
	assert_eq(str(s1.get("_active_modal")), "dialogue")
	assert_true(get_tree().paused)

	# Finish dialogue -> callback runs and game unpauses cleanly
	await advance_neo_dialogue_with_confirm(dlg)
	await step_process_frames(1)
	assert_false(dlg.visible)
	assert_true(bool(cb_state["called"]), "Queued dialogue callback must execute when flushed dialogue completes")
	assert_eq(str(s1.get("_active_modal")), "")
	assert_false(get_tree().paused)
