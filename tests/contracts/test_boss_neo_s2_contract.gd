extends TestBase

## Boss Neo & Stage S2 Acceptance Contract Suite (R2 & AC-3/AC-4)
## Guarded via ResourceLoader.exists(...) so pre-M3 runs report PENDING_M3 cleanly
## and post-M3 runs fail hard on any specification violation (zero manual bypasses).

const S2_SCENE := "res://missions/s2_rd_center.tscn"
const NEO_SCENE := "res://actors/bosses/neo_boss.tscn"
const GREAVES_SCENE := "res://world/s2_slim_greaves.tscn"
const EXIT_GATE_SCENE := "res://world/exit_hall_gate.tscn"

const R2_LINE_1_NEO := "Người cũng mạnh đấy ! Đúng là thời thế loạn lạc, kẻ mạnh như vậy mà phải đi ăn trộm, ăn cắp để kiếm ăn."
const R2_LINE_2_SAM := "Ta nhắc lại lần nữa, ta không phải kẻ trộm, những đồ này là ta nhặt được và Kiên Cún Con đồng ý cho ta."
const R2_LINE_3_NEO := "Ồ...Hoá ra ngươi là người quen của Kiên Cún Con, anh em 1 nhà cả. Ta nóng vội rồi, cậu đi qua đi"


func test_contract_s2_slim_design_greaves_boosts_speed_permanently() -> void:
	if not ContractGuard.require_resources(self, [S2_SCENE, GREAVES_SCENE], "PENDING_M3"):
		return
	var base_speed := float(StatCalculator.compute({}, {}, {})["move_speed"])
	var s2 := mount_scene(S2_SCENE)
	assert_not_null(s2)
	await step_physics_frames(2)

	var collected := await collect_s2_greaves_in_mission(s2)
	assert_true(collected, "Collecting Giáp chân in S2 must unlock perm_s2_slim_design")
	var boosted := float((s2.get("run_state") as RunState).get_computed_stats()["move_speed"])
	assert_gt(boosted, base_speed, "perm_s2_slim_design (Giáp chân) must raise move_speed above 185")

	# Unmount, reload from disk, and verify non-compounding across scene reloads
	s2.queue_free()
	_mounted_nodes.erase(s2)
	await step_process_frames(2)

	CampaignProgress.unlocked_permanent_upgrades = []
	CampaignProgress.load_from_disk()
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s2_slim_design"))

	var s2_reload := mount_scene(S2_SCENE)
	await step_physics_frames(2)
	var reloaded_speed := float((s2_reload.get("run_state") as RunState).get_computed_stats()["move_speed"])
	assert_almost_eq(reloaded_speed, boosted, 0.01, "Reloading S2 must not compound Giáp chân speed bonus")


func test_contract_boss_neo_hp_zero_non_lethal_pacification_and_hazards_cleared() -> void:
	if not ContractGuard.require_resources(self, [S2_SCENE, NEO_SCENE, EXIT_GATE_SCENE], "PENDING_M3"):
		return
	var s2 := mount_scene(S2_SCENE)
	assert_not_null(s2)
	await step_physics_frames(2)

	var neo: Node = await ensure_s2_boss_neo(s2)
	assert_not_null(neo, "S2 must spawn NeoBoss")
	assert_true(neo.has_method("is_hostile"), "NeoBoss must expose is_hostile()")
	assert_true(neo.has_method("take_damage"), "NeoBoss must expose take_damage()")
	assert_true(neo.has_signal("battle_pacified"), "NeoBoss must expose battle_pacified signal")
	assert_true(neo.has_signal("dialogue_requested"), "NeoBoss must expose dialogue_requested signal")
	assert_true(neo.has_signal("exit_unlocked"), "NeoBoss must expose exit_unlocked signal")
	assert_true(bool(neo.call("is_hostile")), "NeoBoss must start combat hostile")

	# Spawn active projectile inside S2 without calling clear_all_combat_hazards() manually
	var proj := load("res://combat/projectiles/enemy_projectile.tscn").instantiate() as EnemyProjectile
	var effects_root: Node = s2.get("effects_root") as Node
	if effects_root != null:
		effects_root.add_child(proj)
	else:
		s2.add_child(proj)
	proj.setup(Vector2(150.0, 0.0), Vector2.LEFT)
	await step_physics_frames(2)
	assert_true(is_instance_valid(proj))

	neo.call("take_damage", 999999.0, Vector2.ZERO)
	await step_process_frames(3)

	assert_true(is_instance_valid(neo) and not neo.is_queued_for_deletion(), "Neo must NOT die or be queue_free()'d")
	assert_false(bool(neo.call("is_hostile")), "Neo must stop attacking immediately at HP <= 0")
	assert_false(is_instance_valid(proj), "Neo HP=0 must automatically clear active EnemyProjectile")
	assert_true(get_tree().get_nodes_in_group("enemy_projectiles").is_empty(), "No enemy_projectiles may remain after Neo HP=0")
	assert_true(get_tree().get_nodes_in_group("combat_hazards").is_empty(), "No combat_hazards may remain after Neo HP=0")

	var dlg_box: CanvasLayer = s2.get("_dialogue_box") as CanvasLayer
	assert_not_null(dlg_box)
	assert_true(dlg_box.visible, "DialogueBox must open automatically when Neo reaches HP=0")
	assert_true(get_tree().paused, "SceneTree must pause during Neo post-battle dialogue")


func test_contract_boss_neo_exact_verbatim_3_line_r2_dialogue() -> void:
	if not ContractGuard.require_resources(self, [S2_SCENE, NEO_SCENE], "PENDING_M3"):
		return
	var dlg := CampaignCatalog.get_dialogue("dlg_neo_post_battle")
	assert_not_null(dlg)
	assert_eq(dlg.lines.size(), 3, "Boss Neo post-battle dialogue must have exact 3 lines")
	assert_eq(str(dlg.lines[0].get("speaker", "")), "Neo")
	assert_eq(str(dlg.lines[0].get("text", "")), R2_LINE_1_NEO)
	assert_eq(str(dlg.lines[1].get("speaker", "")), "Sam")
	assert_eq(str(dlg.lines[1].get("text", "")), R2_LINE_2_SAM)
	assert_eq(str(dlg.lines[2].get("speaker", "")), "Neo")
	assert_eq(str(dlg.lines[2].get("text", "")), R2_LINE_3_NEO)

	# Verify live DialogueBox inside S2 displays those exact 3 lines in sequence on Neo HP=0
	var s2 := mount_scene(S2_SCENE)
	await step_physics_frames(2)
	var neo: Node = await ensure_s2_boss_neo(s2)
	assert_not_null(neo)
	neo.call("take_damage", 999999.0, Vector2.ZERO)
	await step_process_frames(2)

	var dlg_box: CanvasLayer = s2.get("_dialogue_box") as CanvasLayer
	assert_true(dlg_box.visible)
	var speaker_lbl := dlg_box.get_node("%SpeakerLabel") as Label
	var text_lbl := dlg_box.get_node("%DialogueText") as Label

	assert_eq(speaker_lbl.text, "Neo")
	assert_eq(text_lbl.text, R2_LINE_1_NEO)
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(1)
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(2)

	assert_eq(speaker_lbl.text, "Sam")
	assert_eq(text_lbl.text, R2_LINE_2_SAM)
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(1)
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(2)

	assert_eq(speaker_lbl.text, "Neo")
	assert_eq(text_lbl.text, R2_LINE_3_NEO)
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(1)
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(2)
	assert_false(dlg_box.visible)


func test_contract_boss_neo_post_dialogue_friendly_exit_gate_and_idempotence() -> void:
	if not ContractGuard.require_resources(self, [S2_SCENE, NEO_SCENE, GREAVES_SCENE, EXIT_GATE_SCENE], "PENDING_M3"):
		return
	CampaignProgress.complete_mission("s1")

	# Part A: First S2 clear via confirm advance
	var s2 := mount_scene(S2_SCENE)
	assert_not_null(s2)
	await step_physics_frames(2)
	await collect_s2_greaves_in_mission(s2)

	var neo: Node = await ensure_s2_boss_neo(s2)
	var gate: Node = find_node_with_method(s2, "is_unlocked")
	assert_not_null(neo)
	assert_not_null(gate)
	assert_true(gate.has_method("is_unlocked"))
	assert_false(bool(gate.call("is_unlocked")), "ExitHallGate must start locked before Neo pacification")

	neo.call("take_damage", 999999.0, Vector2.ZERO)
	await step_process_frames(2)
	var dlg_box: CanvasLayer = s2.get("_dialogue_box") as CanvasLayer
	assert_true(dlg_box.visible)
	assert_false((dlg_box.get_node("%SkipButton") as Button).visible, "SkipButton must be hidden on unseen Neo dialogue")

	await advance_neo_dialogue_with_confirm(dlg_box)
	assert_false(dlg_box.visible)
	assert_false(get_tree().paused)
	assert_true(is_instance_valid(neo) and not neo.is_queued_for_deletion())
	assert_false(bool(neo.call("is_hostile")), "Neo must transition to FRIENDLY_IDLE after dialogue")
	assert_true(bool(gate.call("is_unlocked")), "ExitHallGate must unlock automatically after Neo dialogue")
	assert_true(bool(CampaignProgress.get_story_flag("neo_rd_pacified", false)), "story_flags['neo_rd_pacified'] must be true")

	var sam_node := s2.get("sam") as Node2D
	sam_node.global_position = (gate as Node2D).global_position
	await step_physics_frames(4)
	assert_true(CampaignProgress.is_mission_completed("s2"), "Traversing ExitHallGate must complete mission s2")

	# Part B: Replay S2 with seen dialogue + %SkipButton -> 0 duplicate rewards
	s2.queue_free()
	_mounted_nodes.erase(s2)
	await step_process_frames(2)

	CampaignProgress.mark_dialogue_seen("dlg_neo_post_battle")
	var rewards_before := CampaignProgress.claimed_rewards.size()
	var perms_before := CampaignProgress.unlocked_permanent_upgrades.size()

	var s2_replay := mount_scene(S2_SCENE)
	await step_physics_frames(2)
	var speed_before := float((s2_replay.get("run_state") as RunState).get_computed_stats()["move_speed"])
	var neo_r: Node = await ensure_s2_boss_neo(s2_replay)
	var gate_r: Node = find_node_with_method(s2_replay, "is_unlocked")
	assert_not_null(neo_r)
	assert_not_null(gate_r)

	neo_r.call("take_damage", 999999.0, Vector2.ZERO)
	await step_process_frames(2)
	var dlg_r: CanvasLayer = s2_replay.get("_dialogue_box") as CanvasLayer
	assert_true(dlg_r.visible)
	var skip_btn := dlg_r.get_node("%SkipButton") as Button
	assert_true(skip_btn.visible, "SkipButton must be visible when dlg_neo_post_battle was already seen")
	skip_btn.pressed.emit()
	await step_process_frames(2)

	assert_false(dlg_r.visible)
	assert_false(get_tree().paused)
	assert_false(bool(neo_r.call("is_hostile")), "Skipped dialogue must still transition Neo to FRIENDLY_IDLE")
	assert_true(bool(gate_r.call("is_unlocked")), "Skipped dialogue must still unlock ExitHallGate automatically")
	assert_true(bool(CampaignProgress.get_story_flag("neo_rd_pacified", false)))

	var sam_r := s2_replay.get("sam") as Node2D
	sam_r.global_position = (gate_r as Node2D).global_position
	await step_physics_frames(4)

	assert_eq(CampaignProgress.claimed_rewards.size(), rewards_before, "Replay/skip must not duplicate claimed_rewards")
	assert_eq(CampaignProgress.unlocked_permanent_upgrades.size(), perms_before, "Replay/skip must not duplicate permanent upgrades")
	assert_eq(CampaignProgress.completed_missions.count("s2"), 1, "Replay must not duplicate completed_missions entry")
	assert_almost_eq(float((s2_replay.get("run_state") as RunState).get_computed_stats()["move_speed"]), speed_before, 0.01)
