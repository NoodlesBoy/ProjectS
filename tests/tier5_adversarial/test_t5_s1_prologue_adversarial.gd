extends TestBase

## Tier 5 Adversarial Tests for Map 1 (s1_rd_center) Awakening Prologue Hardening.
## Covers:
## - DialogueBox real KEY_ENTER (keycode + physical_keycode), KEY_KP_ENTER, KEY_SPACE single-step reveal/advance
## - PauseMenu Esc (pause_game) open + close toggle & ResumeButton across all prologue/combat states
## - AwakeningSplash & DialogueBox modal conflicts (Esc, focus-out, rapid double-confirm during fade-in)
## - Repeated KccNpc proximity overlap across all prologue/combat phases
## - CrowbarPickup modal race during dlg_s1_kcc_alarm & Sam defeat in ALARM_FIND_CROWBAR
## - ObjectivePointer directional accuracy, meter math & font_scale=1.25 bounds in 540x960 SubViewport
## - Save/reload mid-prologue (pre-Galaxy S1) vs post-Galaxy S1 (pre-Crowbar)


func _advance_to_meet_kcc(s1: S1RdCenterMission) -> void:
	await step_process_frames(2)
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(2)


func _advance_to_find_galaxy_s1(s1: S1RdCenterMission) -> void:
	await _advance_to_meet_kcc(s1)
	var kcc := find_node_by_scene_fragment(s1, "kcc_npc") as KccNpc
	s1.sam.global_position = kcc.global_position
	await step_physics_frames(4)
	var dlg := s1.get("_dialogue_box") as CanvasLayer
	await advance_neo_dialogue_with_confirm(dlg)


func _advance_to_alarm_find_crowbar(s1: S1RdCenterMission, close_alarm_dialogue: bool = true) -> void:
	await _advance_to_find_galaxy_s1(s1)
	var gs1 := s1.get("_galaxy_s1_node") as GalaxyS1Amoled
	s1.sam.global_position = gs1.global_position
	await step_physics_frames(4)
	dismiss_item_showcase_if_active(s1)
	await step_process_frames(2)
	if close_alarm_dialogue:
		var dlg := s1.get("_dialogue_box") as CanvasLayer
		await advance_neo_dialogue_with_confirm(dlg)


func test_t5_30_dialogue_box_real_key_enter_space_and_alarm_single_step() -> void:
	var dlg := mount_scene("res://ui/dialogue/dialogue_box.tscn") as CanvasLayer
	await step_process_frames(1)
	watch_signals(dlg)

	# 1. Alarm dialogue (1 line): single real KEY_ENTER (keycode + physical_keycode) must ONLY reveal, NOT close!
	var alarm_dlg := CampaignCatalog.get_dialogue("dlg_s1_kcc_alarm")
	assert_not_null(alarm_dlg)
	dlg.call("start_dialogue", alarm_dlg, false)
	await step_process_frames(1)
	assert_true(dlg.visible)
	assert_eq(int(dlg.get("_current_index")), 0)
	assert_true(bool(dlg.get("_is_revealing")))

	InputSim.tap_key_event(get_tree(), KEY_ENTER)
	await step_process_frames(1)
	assert_true(dlg.visible, "1st real KEY_ENTER must NOT close 1-line dlg_s1_kcc_alarm while revealing")
	assert_eq(int(dlg.get("_current_index")), 0)
	assert_false(bool(dlg.get("_is_revealing")), "1st real KEY_ENTER must finish typewriter reveal")
	assert_signal_emit_count(dlg, "dialogue_finished", 0)

	InputSim.tap_key_event(get_tree(), KEY_ENTER)
	await step_process_frames(1)
	assert_false(dlg.visible, "2nd real KEY_ENTER must close revealed 1-line alarm dialogue")
	assert_signal_emit_count(dlg, "dialogue_finished", 1)

	# 2. Meeting dialogue (2 lines): verify KEY_KP_ENTER, KEY_SPACE, and NextButton mouse click advance 1 step each
	var meeting_dlg := CampaignCatalog.get_dialogue("dlg_s1_kcc_meeting")
	assert_not_null(meeting_dlg)
	dlg.call("start_dialogue", meeting_dlg, false)
	await step_process_frames(1)

	InputSim.tap_key_event(get_tree(), KEY_KP_ENTER)
	await step_process_frames(1)
	assert_eq(int(dlg.get("_current_index")), 0, "KEY_KP_ENTER must only finish reveal on line 0")
	assert_false(bool(dlg.get("_is_revealing")))

	InputSim.tap_key_event(get_tree(), KEY_SPACE)
	await step_process_frames(1)
	assert_eq(int(dlg.get("_current_index")), 1, "KEY_SPACE must advance 1 step from revealed line 0 to line 1")
	assert_true(bool(dlg.get("_is_revealing")))

	InputSim.tap_key_event(get_tree(), KEY_SPACE)
	await step_process_frames(1)
	assert_eq(int(dlg.get("_current_index")), 1, "KEY_SPACE must only finish reveal on line 1")
	assert_false(bool(dlg.get("_is_revealing")))
	assert_true(dlg.visible)

	var next_btn := dlg.get_node("%NextButton") as Button
	next_btn.pressed.emit()
	await step_process_frames(1)
	assert_false(dlg.visible, "Mouse click on NextButton must close revealed final line")
	assert_signal_emit_count(dlg, "dialogue_finished", 2)

	# 3. AwakeningSplash: single real KEY_ENTER and KEY_SPACE emit finished once each
	var splash := mount_scene("res://ui/prologue/awakening_splash.tscn") as CanvasLayer
	await step_process_frames(1)
	watch_signals(splash)
	splash.call("start_sequence")
	await step_process_frames(1)
	InputSim.tap_key_event(get_tree(), KEY_ENTER)
	await step_process_frames(1)
	assert_false(splash.visible)
	assert_signal_emit_count(splash, "finished", 1)

	splash.call("start_sequence")
	await step_process_frames(1)
	InputSim.tap_key_event(get_tree(), KEY_SPACE)
	await step_process_frames(1)
	assert_false(splash.visible)
	assert_signal_emit_count(splash, "finished", 2)


func test_t5_31_pause_menu_esc_toggle_and_resume_across_prologue_and_combat() -> void:
	var s1 := mount_scene("res://missions/s1_rd_center.tscn") as S1RdCenterMission
	await _advance_to_meet_kcc(s1)

	var pm := s1.get("_pause_menu") as CanvasLayer
	var hud := s1.get("_hud") as CanvasLayer
	var pointer := find_node_by_scene_fragment(s1, "objective_pointer") as CanvasLayer
	var resume_btn := pm.get_node("%ResumeButton") as Button

	# Helper assertions across all 4 active states
	var checks: Array[Dictionary] = [
		{"state": S1RdCenterMission.PrologueState.MEET_KCC, "hud": false, "ptr": false, "atk": false},
		{"state": S1RdCenterMission.PrologueState.FIND_GALAXY_S1, "hud": false, "ptr": true, "atk": false},
		{"state": S1RdCenterMission.PrologueState.ALARM_FIND_CROWBAR, "hud": false, "ptr": true, "atk": false},
		{"state": S1RdCenterMission.PrologueState.COMBAT_ACTIVE, "hud": true, "ptr": false, "atk": true},
	]

	for idx: int in range(checks.size()):
		if idx == 1:
			var kcc := find_node_by_scene_fragment(s1, "kcc_npc") as KccNpc
			s1.sam.global_position = kcc.global_position
			await step_physics_frames(4)
			await advance_neo_dialogue_with_confirm(s1.get("_dialogue_box") as CanvasLayer)
		elif idx == 2:
			var gs1 := s1.get("_galaxy_s1_node") as GalaxyS1Amoled
			s1.sam.global_position = gs1.global_position
			await step_physics_frames(4)
			dismiss_item_showcase_if_active(s1)
			await step_process_frames(2)
			await advance_neo_dialogue_with_confirm(s1.get("_dialogue_box") as CanvasLayer)
		elif idx == 3:
			var cb := s1.get("_crowbar_node") as CrowbarPickup
			s1.sam.global_position = cb.global_position
			await step_physics_frames(4)
			dismiss_item_showcase_if_active(s1)
			await step_process_frames(2)

		var expected: Dictionary = checks[idx]
		assert_eq(int(s1.get("_prologue_state")), int(expected["state"]))

		# Esc opens PauseMenu
		InputSim.tap_key_event(get_tree(), KEY_ESCAPE)
		await step_process_frames(1)
		assert_true(pm.visible, "Esc must open PauseMenu in state %d" % idx)
		assert_true(get_tree().paused)
		assert_eq(str(s1.get("_active_modal")), "pause")

		# Esc closes PauseMenu while paused
		InputSim.tap_key_event(get_tree(), KEY_ESCAPE)
		await step_process_frames(1)
		assert_false(pm.visible, "Esc must close PauseMenu in state %d" % idx)
		assert_false(get_tree().paused)
		assert_eq(str(s1.get("_active_modal")), "")
		assert_eq(hud.visible, bool(expected["hud"]))
		assert_eq(bool(pointer.call("is_pointer_active")), bool(expected["ptr"]))
		assert_eq(s1.sam.is_attacks_enabled(), bool(expected["atk"]))

		# Re-open with Esc and close via ResumeButton
		InputSim.tap_key_event(get_tree(), KEY_ESCAPE)
		await step_process_frames(1)
		assert_true(pm.visible)
		resume_btn.pressed.emit()
		await step_process_frames(1)
		assert_false(pm.visible, "ResumeButton must close PauseMenu in state %d" % idx)
		assert_false(get_tree().paused)
		assert_eq(hud.visible, bool(expected["hud"]))
		assert_eq(bool(pointer.call("is_pointer_active")), bool(expected["ptr"]))
		assert_eq(s1.sam.is_attacks_enabled(), bool(expected["atk"]))


func test_t5_32_splash_and_dialogue_modal_conflicts_focus_out_and_double_confirm() -> void:
	CampaignProgress.update_settings({"auto_pause_on_focus_loss": true})
	var s1 := mount_scene("res://missions/s1_rd_center.tscn") as S1RdCenterMission
	await step_process_frames(1)

	var splash := find_node_by_scene_fragment(s1, "awakening_splash") as CanvasLayer
	var pm := s1.get("_pause_menu") as CanvasLayer
	var dlg := s1.get("_dialogue_box") as CanvasLayer
	watch_signals(splash)

	# Esc + focus-out blocked during AwakeningSplash fade-in
	InputSim.tap_key_event(get_tree(), KEY_ESCAPE)
	s1.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await step_process_frames(1)
	assert_false(pm.visible, "PauseMenu must not open over AwakeningSplash")
	assert_eq(str(s1.get("_active_modal")), "splash")
	assert_true(splash.visible)

	# Rapid double-confirm + KEY_SPACE during fade-in must emit finished exactly once
	InputSim.tap_action_event(get_tree(), "confirm")
	InputSim.tap_key_event(get_tree(), KEY_SPACE)
	InputSim.tap_key_event(get_tree(), KEY_ENTER)
	await step_process_frames(2)
	assert_signal_emit_count(splash, "finished", 1, "Rapid dismiss during AwakeningSplash fade-in must emit finished once")
	assert_false(splash.visible)
	assert_false(get_tree().paused)
	assert_eq(int(s1.get("_prologue_state")), S1RdCenterMission.PrologueState.MEET_KCC)

	# Trigger KCC meeting dialogue -> Esc + focus-out must be blocked
	var kcc := find_node_by_scene_fragment(s1, "kcc_npc") as KccNpc
	s1.sam.global_position = kcc.global_position
	await step_physics_frames(4)
	assert_true(dlg.visible)
	assert_eq(str(s1.get("_active_modal")), "dialogue")

	InputSim.tap_key_event(get_tree(), KEY_ESCAPE)
	s1.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await step_process_frames(1)
	assert_false(pm.visible, "PauseMenu must not open over dlg_s1_kcc_meeting")
	assert_true(dlg.visible)
	assert_eq(str(s1.get("_active_modal")), "dialogue")

	await advance_neo_dialogue_with_confirm(dlg)
	var gs1 := s1.get("_galaxy_s1_node") as GalaxyS1Amoled
	s1.sam.global_position = gs1.global_position
	await step_physics_frames(4)
	dismiss_item_showcase_if_active(s1)
	await step_process_frames(2)
	assert_true(dlg.visible)

	# Esc + focus-out blocked during dlg_s1_kcc_alarm
	InputSim.tap_key_event(get_tree(), KEY_ESCAPE)
	s1.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await step_process_frames(1)
	assert_false(pm.visible, "PauseMenu must not open over dlg_s1_kcc_alarm")
	assert_true(dlg.visible)
	assert_eq(str(s1.get("_active_modal")), "dialogue")


func test_t5_33_kcc_npc_repeated_proximity_overlap_across_all_phases() -> void:
	var s1 := mount_scene("res://missions/s1_rd_center.tscn") as S1RdCenterMission
	await _advance_to_meet_kcc(s1)

	var kcc := find_node_by_scene_fragment(s1, "kcc_npc") as KccNpc
	var dlg := s1.get("_dialogue_box") as CanvasLayer
	watch_signals(kcc)

	# 1. Enter in MEET_KCC -> emits once
	s1.sam.global_position = kcc.global_position
	await step_physics_frames(4)
	assert_signal_emit_count(kcc, "sam_approached", 1)
	assert_true(dlg.visible)

	# Exit & finish dialogue -> FIND_GALAXY_S1
	s1.sam.global_position = Vector2(300.0, 300.0)
	await advance_neo_dialogue_with_confirm(dlg)
	await step_physics_frames(2)

	# 2. Re-enter KccNpc in FIND_GALAXY_S1 -> no retrigger
	s1.sam.global_position = kcc.global_position
	await step_physics_frames(4)
	assert_signal_emit_count(kcc, "sam_approached", 1)
	assert_false(dlg.visible)

	# 3. Advance to ALARM_FIND_CROWBAR & re-enter KccNpc -> no retrigger
	s1.sam.global_position = (s1.get("_galaxy_s1_node") as GalaxyS1Amoled).global_position
	await step_physics_frames(4)
	dismiss_item_showcase_if_active(s1)
	await step_process_frames(2)
	await advance_neo_dialogue_with_confirm(dlg)
	s1.sam.global_position = Vector2(300.0, 300.0)
	await step_physics_frames(2)
	s1.sam.global_position = kcc.global_position
	await step_physics_frames(4)
	assert_signal_emit_count(kcc, "sam_approached", 1)
	assert_false(dlg.visible)

	# 4. Collect Crowbar -> COMBAT_ACTIVE & re-enter KccNpc -> no retrigger
	s1.sam.global_position = (s1.get("_crowbar_node") as CrowbarPickup).global_position
	await step_physics_frames(4)
	dismiss_item_showcase_if_active(s1)
	await step_process_frames(2)
	assert_eq(int(s1.get("_prologue_state")), S1RdCenterMission.PrologueState.COMBAT_ACTIVE)
	s1.sam.global_position = kcc.global_position
	await step_physics_frames(4)
	assert_signal_emit_count(kcc, "sam_approached", 1)
	assert_false(dlg.visible)


func test_t5_34_alarm_phase_crowbar_modal_race_and_defeat_in_alarm_phase() -> void:
	# Part A: CrowbarPickup must not prematurely start combat while dlg_s1_kcc_alarm is open, nor soft-lock
	var s1 := mount_scene("res://missions/s1_rd_center.tscn") as S1RdCenterMission
	await _advance_to_alarm_find_crowbar(s1, false)
	await step_process_frames(2)

	var dlg := s1.get("_dialogue_box") as CanvasLayer
	var hud := s1.get("_hud") as CanvasLayer
	var crowbar := s1.get("_crowbar_node") as CrowbarPickup
	assert_true(dlg.visible)
	assert_eq(str(s1.get("_active_modal")), "dialogue")
	assert_not_null(crowbar)
	assert_false(crowbar.is_collection_enabled(), "CrowbarPickup collection must be gated while dialogue is open")

	# Direct overlap + body_entered during open dialogue must NOT collect or transition
	s1.sam.global_position = crowbar.global_position
	crowbar.call("_on_body_entered", s1.sam)
	await step_process_frames(2)
	assert_true(is_instance_valid(crowbar))
	assert_false(s1.run_state.crowbar_collected)
	assert_eq(int(s1.get("_prologue_state")), S1RdCenterMission.PrologueState.ALARM_FIND_CROWBAR)
	assert_false(hud.visible)
	assert_false(s1.sam.is_attacks_enabled())

	# Even direct signal emission during open dialogue must NOT transition prematurely
	crowbar.collected.emit()
	await step_process_frames(1)
	assert_false(s1.run_state.crowbar_collected)
	assert_eq(int(s1.get("_prologue_state")), S1RdCenterMission.PrologueState.ALARM_FIND_CROWBAR)
	assert_false(hud.visible)
	assert_false(s1.sam.is_attacks_enabled())

	# Closing alarm dialogue re-enables CrowbarPickup and collects cleanly when overlapping (no soft-lock)
	InputSim.tap_key_event(get_tree(), KEY_ENTER)
	await step_process_frames(1)
	InputSim.tap_key_event(get_tree(), KEY_ENTER)
	await step_physics_frames(4)
	assert_false(dlg.visible)
	assert_true(s1.run_state.crowbar_collected, "CrowbarPickup must collect cleanly after alarm dialogue closes")
	assert_eq(int(s1.get("_prologue_state")), S1RdCenterMission.PrologueState.COMBAT_ACTIVE)
	assert_true(hud.visible)
	assert_true(s1.sam.is_attacks_enabled())

	# Part B: Sam dying during ALARM_FIND_CROWBAR hides ObjectivePointer and opens ResultScreen
	s1.queue_free()
	_mounted_nodes.erase(s1)
	await step_process_frames(2)
	CampaignProgress.new_campaign()

	var s1_defeat := mount_scene("res://missions/s1_rd_center.tscn") as S1RdCenterMission
	await _advance_to_alarm_find_crowbar(s1_defeat, true)
	var pointer := find_node_by_scene_fragment(s1_defeat, "objective_pointer") as CanvasLayer
	assert_true(bool(pointer.call("is_pointer_active")))

	s1_defeat.sam.take_damage(9999.0)
	await step_process_frames(2)
	var res := s1_defeat.get("_result_screen") as CanvasLayer
	assert_false(bool(pointer.call("is_pointer_active")), "ObjectivePointer must hide on defeat in ALARM_FIND_CROWBAR")
	assert_true(res.visible, "ResultScreen must appear on defeat in ALARM_FIND_CROWBAR")
	assert_true(get_tree().paused)
	assert_eq(str(s1_defeat.get("_active_modal")), "result")


func test_t5_35_objective_pointer_direction_meters_and_font_scale_125_viewport() -> void:
	CampaignProgress.update_settings({"font_scale": 1.25})
	var sv := SubViewport.new()
	sv.size = Vector2i(540, 960)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.gui_embed_subwindows = true
	mount_node(sv)

	var s1 := (load("res://missions/s1_rd_center.tscn") as PackedScene).instantiate() as S1RdCenterMission
	sv.add_child(s1)
	await step_process_frames(2)

	# AwakeningSplash at font_scale=1.25 must fit inside 540x960 without line clipping
	var splash := find_node_by_scene_fragment(s1, "awakening_splash") as CanvasLayer
	var splash_panel := splash.get_node("Root/BottomMargin/TextPanel") as Control
	var splash_lbl := splash.get_node("%SplashText") as Label
	var sr: Rect2 = splash_panel.get_global_rect()
	assert_gte(sr.position.x, 0.0)
	assert_lte(sr.end.x, 540.0)
	assert_gte(sr.position.y, 0.0)
	assert_lte(sr.end.y, 960.0)
	assert_eq(splash_lbl.get_visible_line_count(), splash_lbl.get_line_count())

	# Dismiss splash -> MEET_KCC (pointer hidden)
	splash.call("dismiss_for_test")
	await step_process_frames(2)
	var pointer := find_node_by_scene_fragment(s1, "objective_pointer") as CanvasLayer
	assert_false(bool(pointer.call("is_pointer_active")), "Pointer must be hidden in MEET_KCC")

	# Advance to FIND_GALAXY_S1 -> verify directional arrow, meter math, and 540x960 bounds
	var kcc := find_node_by_scene_fragment(s1, "kcc_npc") as KccNpc
	s1.sam.global_position = kcc.global_position
	await step_physics_frames(4)
	var dlg := s1.get("_dialogue_box") as CanvasLayer
	var safety: int = 0
	while dlg.visible and safety < 20:
		dlg.call("_on_next_pressed")
		await step_process_frames(1)
		safety += 1
	assert_false(dlg.visible)
	await step_process_frames(2)

	var gs1 := s1.get("_galaxy_s1_node") as GalaxyS1Amoled
	assert_not_null(gs1)
	var arrow_lbl := pointer.get_node("%PointerArrow") as Label
	var text_lbl := pointer.get_node("%PointerText") as Label
	var box := pointer.get_node("%PointerContainer") as Control

	var dir_cases: Array[Dictionary] = [
		{"offset": Vector2(-320.0, 0.0), "arrow": "→"},
		{"offset": Vector2(320.0, 0.0), "arrow": "←"},
		{"offset": Vector2(0.0, -320.0), "arrow": "↓"},
		{"offset": Vector2(0.0, 320.0), "arrow": "↑"},
	]
	for dc: Dictionary in dir_cases:
		var offset: Vector2 = dc["offset"]
		s1.sam.global_position = gs1.global_position + offset
		await step_physics_frames(2)
		assert_true(bool(pointer.call("is_pointer_active")))
		assert_eq(arrow_lbl.text, str(dc["arrow"]), "Arrow mismatch for offset %s" % str(offset))
		assert_eq(text_lbl.text, "Galaxy S1 (10m)")
		var r: Rect2 = box.get_global_rect()
		assert_gte(r.position.x, 0.0)
		assert_lte(r.end.x, 540.0)
		assert_gte(r.position.y, 0.0)
		assert_lte(r.end.y, 960.0)

	# Collect Galaxy S1 -> ALARM_FIND_CROWBAR pointer checks
	s1.sam.global_position = gs1.global_position
	await step_physics_frames(4)
	dismiss_item_showcase_if_active(s1)
	await step_process_frames(2)
	var safety2: int = 0
	while dlg.visible and safety2 < 20:
		dlg.call("_on_next_pressed")
		await step_process_frames(1)
		safety2 += 1
	assert_false(dlg.visible)
	await step_physics_frames(2)
	var cb := s1.get("_crowbar_node") as CrowbarPickup
	assert_not_null(cb)
	s1.sam.global_position = cb.global_position + Vector2(-160.0, 0.0)
	await step_physics_frames(2)
	assert_true(bool(pointer.call("is_pointer_active")))
	assert_eq(arrow_lbl.text, "→")
	assert_eq(text_lbl.text, "Xà Beng (5m)")
	var cr: Rect2 = box.get_global_rect()
	assert_gte(cr.position.x, 0.0)
	assert_lte(cr.end.x, 540.0)
	assert_gte(cr.position.y, 0.0)
	assert_lte(cr.end.y, 960.0)

	# Collect Crowbar -> COMBAT_ACTIVE (pointer hidden)
	s1.sam.global_position = cb.global_position
	await step_physics_frames(4)
	assert_false(bool(pointer.call("is_pointer_active")), "Pointer must hide in COMBAT_ACTIVE")


func test_t5_36_save_reload_mid_prologue_vs_post_galaxy_s1() -> void:
	assert_true(SaveManager.use_debug_save, "SaveManager must use debug save in tests")

	# 1. Mid-prologue save (seen dlg_s1_kcc_meeting, before collecting Galaxy S1)
	var s1_a := mount_scene("res://missions/s1_rd_center.tscn") as S1RdCenterMission
	await _advance_to_find_galaxy_s1(s1_a)
	assert_false(CampaignProgress.is_color_world_unlocked())
	assert_true(CampaignProgress.has_seen_dialogue("dlg_s1_kcc_meeting"))
	CampaignProgress.save_to_disk()

	s1_a.queue_free()
	_mounted_nodes.erase(s1_a)
	await step_process_frames(2)

	CampaignProgress.unlocked_missions = ["s1"]
	CampaignProgress.completed_missions = []
	CampaignProgress.claimed_rewards = []
	CampaignProgress.unlocked_permanent_upgrades = []
	CampaignProgress.seen_dialogues = []
	CampaignProgress.story_flags = {}
	CampaignProgress.load_from_disk()
	assert_false(CampaignProgress.is_color_world_unlocked())
	assert_true(CampaignProgress.has_seen_dialogue("dlg_s1_kcc_meeting"))

	# Reload Map 1 -> restarts prologue, but SkipButton is enabled on replay of dlg_s1_kcc_meeting
	var s1_b := mount_scene("res://missions/s1_rd_center.tscn") as S1RdCenterMission
	await step_process_frames(2)
	assert_eq(int(s1_b.get("_prologue_state")), S1RdCenterMission.PrologueState.SPLASH)
	var mat_b := s1_b.color_overlay_rect.material as ShaderMaterial
	assert_almost_eq(float(mat_b.get_shader_parameter("color_amount")), 0.0, 0.01)

	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(2)
	var kcc_b := find_node_by_scene_fragment(s1_b, "kcc_npc") as KccNpc
	s1_b.sam.global_position = kcc_b.global_position
	await step_physics_frames(4)
	var dlg_b := s1_b.get("_dialogue_box") as CanvasLayer
	var skip_b := dlg_b.get_node("%SkipButton") as Button
	assert_true(dlg_b.visible)
	assert_true(skip_b.visible, "SkipButton must be visible on replayed dlg_s1_kcc_meeting after save/reload")
	skip_b.pressed.emit()
	await step_process_frames(2)
	assert_eq(int(s1_b.get("_prologue_state")), S1RdCenterMission.PrologueState.FIND_GALAXY_S1)
	assert_not_null(s1_b.get("_galaxy_s1_node"))

	# 2. Collect Galaxy S1 (pre-Crowbar) -> save -> reload Map 1 -> skips prologue directly to COMBAT_ACTIVE
	s1_b.sam.global_position = (s1_b.get("_galaxy_s1_node") as GalaxyS1Amoled).global_position
	await step_physics_frames(4)
	await advance_neo_dialogue_with_confirm(dlg_b)
	assert_true(CampaignProgress.is_color_world_unlocked())
	assert_false(s1_b.run_state.crowbar_collected)

	s1_b.queue_free()
	_mounted_nodes.erase(s1_b)
	await step_process_frames(2)

	CampaignProgress.unlocked_missions = ["s1"]
	CampaignProgress.completed_missions = []
	CampaignProgress.claimed_rewards = []
	CampaignProgress.unlocked_permanent_upgrades = []
	CampaignProgress.seen_dialogues = []
	CampaignProgress.story_flags = {}
	CampaignProgress.load_from_disk()
	assert_true(CampaignProgress.is_color_world_unlocked())

	var s1_c := mount_scene("res://missions/s1_rd_center.tscn") as S1RdCenterMission
	await step_physics_frames(4)
	assert_eq(int(s1_c.get("_prologue_state")), S1RdCenterMission.PrologueState.COMBAT_ACTIVE)
	var mat_c := s1_c.color_overlay_rect.material as ShaderMaterial
	assert_almost_eq(float(mat_c.get_shader_parameter("color_amount")), 1.0, 0.01)
	assert_true((s1_c.get("_hud") as CanvasLayer).visible)
	assert_true(s1_c.sam.is_attacks_enabled())
	assert_gt(s1_c.run_state.elapsed_time, 0.0)
