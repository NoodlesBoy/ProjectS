extends TestBase

## Tier 4 E2E Tests for Map 1 (s1_rd_center) Awakening Prologue (AC1..AC7) & Asset Cleanup Audit.

const LINE_MEETING_1 := "Thành công rồi, cuối cùng cũng thành công rồi, dự án Project S của chúng ta cũng thành công rồi. Ta sẽ gọi ngươi là Sam"
const LINE_MEETING_2 := "Chỉ còn 1 bước nữa thôi là hoàn chỉnh rồi, hãy nhặt lấy chiếc màn hình Super AMOLED ở phía kia để nhìn thế giới này màu sắc hơn đi"
const LINE_ALARM := "Chết rồi, ta quên chưa tắt báo động của toà nhà này, các Robot bảo vệ đang xác nhận ngươi là kẻ xâm nhập, hãy tìm lấy vũ khí và tự bảo vệ mình đi Sam"


func _count_pickups_of_fragment(root: Node, fragment: String) -> int:
	if root == null:
		return 0
	var count: int = 0
	for child: Node in root.get_children():
		if child.scene_file_path.contains(fragment):
			count += 1
	return count


func test_t4_s1_ac1_ac2_awakening_splash_and_peaceful_exploration() -> void:
	assert_false(CampaignProgress.is_color_world_unlocked())
	var s1 := mount_scene("res://missions/s1_rd_center.tscn") as S1RdCenterMission
	assert_not_null(s1)
	await step_process_frames(2)

	# AC1: Monochrome, AwakeningSplash visible, tree paused, exact Sam text, HUD hidden, attacks disabled
	var mat := s1.color_overlay_rect.material as ShaderMaterial
	assert_not_null(mat)
	assert_almost_eq(float(mat.get_shader_parameter("color_amount")), 0.0, 0.01)
	assert_eq(int(s1.get("_prologue_state")), S1RdCenterMission.PrologueState.SPLASH)

	var splash := find_node_by_scene_fragment(s1, "awakening_splash") as CanvasLayer
	assert_not_null(splash)
	assert_true(splash.visible, "AwakeningSplash must be visible on first Map 1 start")
	assert_true(get_tree().paused, "Tree must be paused during AwakeningSplash")
	assert_eq((splash.get_node("%SpeakerLabel") as Label).text, "Sam")
	assert_eq((splash.get_node("%SplashText") as Label).text, "Đây là đâu ? Tôi là ai ?")
	var splash_img := splash.get_node("%SplashImage") as TextureRect
	assert_not_null(splash_img.texture, "AwakeningSplash must render generated pixel-art texture")

	var hud := s1.get("_hud") as CanvasLayer
	assert_not_null(hud)
	assert_false(hud.visible, "GameHUD must be hidden during AwakeningSplash")
	assert_false(s1.sam.is_attacks_enabled(), "Sam attacks must be disabled during splash")

	# Esc must NOT open PauseMenu over AwakeningSplash
	InputSim.tap_action_event(get_tree(), "pause_game")
	await step_process_frames(1)
	assert_false((s1.get("_pause_menu") as CanvasLayer).visible, "Esc must not open PauseMenu over AwakeningSplash")
	assert_eq(str(s1.get("_active_modal")), "splash")

	# Dismiss splash
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(2)

	# AC2: Splash closed, Sam moves, HUD hidden, 0 enemies, no attacks, timer == 0.0
	assert_false(splash.visible)
	assert_false(get_tree().paused)
	assert_eq(int(s1.get("_prologue_state")), S1RdCenterMission.PrologueState.MEET_KCC)
	assert_false(hud.visible, "GameHUD must remain hidden in MEET_KCC")
	assert_false(s1.sam.is_attacks_enabled())
	assert_false(s1.sam.crowbar_weapon.attacks_enabled)

	var pos_before := s1.sam.global_position
	InputSim.press_action("move_left")
	await step_physics_frames(10)
	InputSim.release_all(get_tree())
	assert_lt(s1.sam.global_position.x, pos_before.x, "Sam must move freely after splash")

	# Verify 0 enemies spawn and weapon deals 0 damage to a dummy enemy
	var test_enemy := load("res://actors/enemies/enemy_base.tscn").instantiate() as EnemyBase
	add_child_autofree(test_enemy)
	test_enemy.global_position = s1.sam.global_position + Vector2(44.0, 0.0)
	test_enemy.setup(CampaignCatalog.get_enemy("enemy_drone_chaser"), s1.sam)
	var hp_before := test_enemy.hp
	s1.sam.crowbar_weapon.set("_cooldown_timer", 0.01)

	await step_physics_frames(30)
	assert_eq(s1.enemies_root.get_child_count(), 0, "Zero enemies must spawn before Galaxy S1 pickup")
	assert_almost_eq(test_enemy.hp, hp_before, 0.001, "Sam must not attack enemies before Crowbar pickup")
	assert_almost_eq(s1.run_state.elapsed_time, 0.0, 0.0001, "Mission timer must stay 0.0 during MEET_KCC")


func test_t4_s1_ac3_ac4_kcc_npc_meeting_spawns_galaxy_s1_with_pointer() -> void:
	var s1 := mount_scene("res://missions/s1_rd_center.tscn") as S1RdCenterMission
	await step_process_frames(2)
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(2)

	# AC3: KccNpc present with imported sprite; approaching opens 2-line canon dialogue
	var kcc := find_node_by_scene_fragment(s1, "kcc_npc") as KccNpc
	assert_not_null(kcc, "KccNpc must be spawned in Map 1 prologue")
	assert_true(kcc.sprite.visible)
	assert_true(kcc.sprite.texture.resource_path.ends_with("kcc_npc.png"))

	s1.sam.global_position = kcc.global_position
	await step_physics_frames(4)

	var dlg := s1.get("_dialogue_box") as CanvasLayer
	assert_true(dlg.visible, "Approaching KccNpc must open DialogueBox")
	assert_true(get_tree().paused)
	assert_false((dlg.get_node("%SkipButton") as Button).visible, "First-time canon dialogue must hide SkipButton")
	assert_false((dlg.get_node("%TagLabel") as Label).visible, "Canon dialogue must hide Proposal tag")
	assert_eq((dlg.get_node("%SpeakerLabel") as Label).text, "Kiên Cún Con")

	# Reveal line 1 cleanly
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(1)
	assert_eq((dlg.get_node("%DialogueText") as Label).text, LINE_MEETING_1)

	# Advance to line 2 and reveal
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(1)
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(1)
	assert_eq((dlg.get_node("%DialogueText") as Label).text, LINE_MEETING_2)

	# Close meeting dialogue
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(2)

	# AC4: Dialogue closed, 1 GalaxyS1Amoled spawned, ObjectivePointer active while HUD stays hidden
	assert_false(dlg.visible)
	assert_false(get_tree().paused)
	assert_eq(int(s1.get("_prologue_state")), S1RdCenterMission.PrologueState.FIND_GALAXY_S1)
	assert_eq(_count_pickups_of_fragment(s1.pickups_root, "galaxy_s1_amoled"), 1)

	var pointer := find_node_by_scene_fragment(s1, "objective_pointer") as CanvasLayer
	assert_not_null(pointer)
	assert_true(bool(pointer.call("is_pointer_active")), "ObjectivePointer must guide Sam to Galaxy S1")
	assert_true((pointer.get_node("%PointerText") as Label).text.contains("Galaxy S1"))
	assert_false((s1.get("_hud") as CanvasLayer).visible)
	assert_eq(s1.enemies_root.get_child_count(), 0)
	assert_false(s1.sam.is_attacks_enabled())
	assert_almost_eq(s1.run_state.elapsed_time, 0.0, 0.0001)


func test_t4_s1_ac5_ac6_galaxy_s1_alarm_and_crowbar_starts_combat() -> void:
	var s1 := mount_scene("res://missions/s1_rd_center.tscn") as S1RdCenterMission
	await step_process_frames(2)
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(2)

	var kcc := find_node_by_scene_fragment(s1, "kcc_npc") as KccNpc
	s1.sam.global_position = kcc.global_position
	await step_physics_frames(4)
	var dlg := s1.get("_dialogue_box") as CanvasLayer
	await advance_neo_dialogue_with_confirm(dlg)

	# Collect Galaxy S1 pickup
	var gs1 := s1.get("_galaxy_s1_node") as GalaxyS1Amoled
	assert_not_null(gs1)
	s1.sam.global_position = gs1.global_position
	await step_physics_frames(4)
	dismiss_item_showcase_if_active(s1)
	await step_process_frames(2)

	# AC5: Unlocked perm_s1_super_amoled, alarm dialogue with exact line, enemies + Crowbar + pointer
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s1_super_amoled"))
	assert_true(CampaignProgress.is_color_world_unlocked())
	assert_true(s1.run_state.galaxy_s1_collected)
	assert_false((s1.get("_perm_modal") as CanvasLayer).visible, "PermanentUpgradeModal must not block KCC alarm dialogue")
	assert_true(dlg.visible)
	assert_true(get_tree().paused)
	assert_false((dlg.get_node("%TagLabel") as Label).visible)
	assert_eq((dlg.get_node("%SpeakerLabel") as Label).text, "Kiên Cún Con")
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(1)
	assert_eq((dlg.get_node("%DialogueText") as Label).text, LINE_ALARM)

	# Close alarm dialogue and let color tween finish
	await advance_neo_dialogue_with_confirm(dlg)
	assert_false(get_tree().paused)
	await get_tree().create_timer(1.65, true).timeout
	var mat := s1.color_overlay_rect.material as ShaderMaterial
	assert_gt(float(mat.get_shader_parameter("color_amount")), 0.95, "World color must reveal to full AMOLED")

	assert_eq(int(s1.get("_prologue_state")), S1RdCenterMission.PrologueState.ALARM_FIND_CROWBAR)
	assert_gt(s1.enemies_root.get_child_count(), 0, "Enemies must spawn after Galaxy S1 alarm")
	assert_eq(_count_pickups_of_fragment(s1.pickups_root, "crowbar_pickup"), 1)
	var pointer := find_node_by_scene_fragment(s1, "objective_pointer") as CanvasLayer
	assert_true(bool(pointer.call("is_pointer_active")), "ObjectivePointer must guide Sam to Crowbar")
	assert_true((pointer.get_node("%PointerText") as Label).text.contains("Xà Beng"))
	assert_false((s1.get("_hud") as CanvasLayer).visible, "HUD must remain hidden until Crowbar pickup")
	assert_false(s1.sam.is_attacks_enabled(), "Sam attacks must remain disabled until Crowbar pickup")
	assert_almost_eq(s1.run_state.elapsed_time, 0.0, 0.0001, "Mission timer must stay 0.0 until Crowbar pickup")

	# Collect Crowbar pickup -> AC6
	var cb := s1.get("_crowbar_node") as CrowbarPickup
	assert_not_null(cb)
	s1.sam.global_position = cb.global_position
	await step_physics_frames(4)
	dismiss_item_showcase_if_active(s1)
	await step_process_frames(2)

	assert_true(s1.run_state.crowbar_collected)
	assert_eq(int(s1.get("_prologue_state")), S1RdCenterMission.PrologueState.COMBAT_ACTIVE)
	assert_false(bool(pointer.call("is_pointer_active")), "ObjectivePointer must hide once Crowbar collected")
	assert_true((s1.get("_hud") as CanvasLayer).visible, "GameHUD must become visible on Crowbar pickup")
	assert_true(s1.sam.is_attacks_enabled(), "Sam attacks must enable on Crowbar pickup")
	assert_true(s1.sam.crowbar_weapon.attacks_enabled)
	await step_physics_frames(6)
	assert_gt(s1.run_state.elapsed_time, 0.0, "Mission timer must start counting from 0 after Crowbar pickup")

	# Complete S1 victory cleanly
	s1.run_state.elapsed_time = s1.mission_data.duration_sec + 1.0
	await step_physics_frames(2)
	var htc_boss: HtcM7Boss = s1.get("_htc_m7_boss") as HtcM7Boss
	if htc_boss != null and is_instance_valid(htc_boss):
		htc_boss.take_damage(9999.0)
		await step_physics_frames(2)
	assert_true(CampaignProgress.is_mission_completed("s1"))
	assert_true(CampaignProgress.is_mission_unlocked("s2"))
	var hatch: ExitHallGate = s1.get("_top_hatch") as ExitHallGate
	assert_not_null(hatch, "Top hatch to Neo's chamber must exist in S1")
	assert_true(hatch.is_unlocked(), "Defeating HTC M7 must unlock top hatch to Neo's chamber")


func test_t4_s1_ac7_unlocked_replay_skips_prologue_to_active_combat() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "s1_galaxy_s1_super_amoled")
	var s1 := mount_scene("res://missions/s1_rd_center.tscn") as S1RdCenterMission
	await step_physics_frames(4)

	assert_eq(int(s1.get("_prologue_state")), S1RdCenterMission.PrologueState.COMBAT_ACTIVE)
	assert_null(find_node_by_scene_fragment(s1, "awakening_splash"))
	assert_null(find_node_by_scene_fragment(s1, "kcc_npc"))
	assert_eq(_count_pickups_of_fragment(s1.pickups_root, "galaxy_s1_amoled"), 0)
	assert_eq(_count_pickups_of_fragment(s1.pickups_root, "crowbar_pickup"), 0)
	assert_false((s1.get("_dialogue_box") as CanvasLayer).visible)
	assert_false(get_tree().paused)

	var pointer := find_node_by_scene_fragment(s1, "objective_pointer") as CanvasLayer
	assert_false(bool(pointer.call("is_pointer_active")))
	var mat := s1.color_overlay_rect.material as ShaderMaterial
	assert_almost_eq(float(mat.get_shader_parameter("color_amount")), 1.0, 0.01)
	assert_true((s1.get("_hud") as CanvasLayer).visible)
	assert_true(s1.sam.is_attacks_enabled())
	assert_gt(s1.run_state.elapsed_time, 0.0)


func _collect_files_recursive(dir_path: String, out_files: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while not name.is_empty():
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var full := dir_path.path_join(name)
		if dir.current_is_dir():
			if name != "addons" and name != "builds" and name != "tests":
				_collect_files_recursive(full, out_files)
		else:
			out_files.append(full)
		name = dir.get_next()
	dir.list_dir_end()


func test_t4_s1_asset_cleanup_zero_orphaned_imports_and_unreferenced_assets() -> void:
	# 1. Verify legacy Antenna assets & scene/script are completely deleted
	for removed_path: String in [
		"res://assets/sprites/antenna_amoled.png",
		"res://assets/sprites/antenna_amoled.png.import",
		"res://world/amoled_antenna.tscn",
		"res://world/amoled_antenna.gd",
		"res://world/amoled_antenna.gd.uid"
	]:
		assert_false(FileAccess.file_exists(removed_path), "Removed legacy file must not exist: %s" % removed_path)

	# 2. Audit every file under res://assets/
	var asset_files: Array[String] = []
	_collect_files_recursive("res://assets", asset_files)

	var project_files: Array[String] = []
	_collect_files_recursive("res://", project_files)
	var corpus: String = FileAccess.get_file_as_string("res://project.godot") + "\n"
	for pf: String in project_files:
		if pf.ends_with(".gd") or pf.ends_with(".tscn") or pf.ends_with(".tres") or pf.ends_with(".cfg") or pf.ends_with(".gdshader"):
			corpus += FileAccess.get_file_as_string(pf) + "\n"

	var dynamic_bgm: Array[String] = [
		"res://assets/audio/bgm_menu.wav",
		"res://assets/audio/bgm_combat_rd.wav",
		"res://assets/audio/bgm_boss_neo.wav"
	]

	for af: String in asset_files:
		if af.ends_with(".import"):
			var base_path := af.substr(0, af.length() - ".import".length())
			assert_true(FileAccess.file_exists(base_path), "Orphaned .import sidecar without asset: %s" % af)
			continue
		if af.ends_with("ASSET_MANIFEST.md") or af.ends_with("OFL-Inter-LICENSE.txt") or af.ends_with("Galmuri-LICENSE.txt"):
			continue
		assert_true(FileAccess.file_exists(af + ".import"), "Asset missing .import sidecar: %s" % af)
		var is_referenced: bool = corpus.contains(af) or dynamic_bgm.has(af)
		assert_true(is_referenced, "Unreferenced asset in assets/: %s" % af)
