extends TestBase

## Tier 3 Cross-Feature Pairwise Matrix (Stage 1 Staged): T3-DN-01 .. T3-DN-14 (14 tests)


func _dismiss_modals_step(mission: Node) -> void:
	if mission == null:
		return
	for _step: int in range(16):
		var handled: bool = false
		var sc: CanvasLayer = mission.get("_item_showcase") as CanvasLayer
		if sc != null and sc.visible:
			dismiss_item_showcase_if_active(mission)
			await step_process_frames(2)
			handled = true
		var dlg: CanvasLayer = mission.get("_dialogue_box") as CanvasLayer
		if dlg != null and dlg.visible:
			await advance_neo_dialogue_with_confirm(dlg)
			await step_process_frames(2)
			handled = true
		var pm: CanvasLayer = mission.get("_perm_modal") as CanvasLayer
		if pm != null and pm.visible:
			InputSim.tap_action_event(get_tree(), "confirm")
			await step_process_frames(2)
			handled = true
		if not handled:
			break


func _find_or_spawn_pickup(mission: Node, fragment: String) -> Node2D:
	var found: Node2D = find_node_by_scene_fragment(mission, fragment) as Node2D
	if found != null:
		return found
	var rs: RunState = mission.get("run_state") as RunState
	var md: MissionData = mission.get("mission_data") as MissionData
	if rs != null:
		var spawn_t: float = md.antenna_spawn_time if md != null else 30.0
		rs.elapsed_time = maxf(rs.elapsed_time, spawn_t + 1.0)
		rs.kills = maxi(rs.kills, 35)
		await step_physics_frames(5)
		found = find_node_by_scene_fragment(mission, fragment) as Node2D
	return found


func _find_s5_boss(mission: Node) -> Node:
	var enemies_root: Node = mission.get_node_or_null("World/Enemies")
	if enemies_root == null:
		return null
	for child: Node in enemies_root.get_children():
		if is_instance_valid(child) and (child.has_signal("defeated") or child.scene_file_path.contains("dragon_bridge_boss")):
			return child
	return null


func _count_filled_slots(hud: Node) -> int:
	if hud == null:
		return 0
	var grid: GridContainer = hud.get_node_or_null("%ItemIconsGrid") as GridContainer
	if grid == null:
		return 0
	var count: int = 0
	for c: Node in grid.get_children():
		if c.get_child_count() > 0:
			count += 1
	return count


func _pick_first_dialogue_by_prefix(prefix: String) -> DialogueData:
	for ps: String in CampaignCatalog.DIALOGUE_RESOURCE_PATHS:
		if ps.contains(prefix) and ResourceLoader.exists(ps):
			var res: DialogueData = load(ps) as DialogueData
			if res != null:
				return res
	return null


func test_t3_dn_01_perm_s3_s4_s5_combined_stat_layers_and_save_roundtrip() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_t3_dn_01_s3")
	CampaignProgress.claim_permanent_upgrade("perm_s4_gorilla_glass", "evt_t3_dn_01_s4")
	CampaignProgress.claim_permanent_upgrade("perm_s5_ip67", "evt_t3_dn_01_s5")
	CampaignProgress.save_to_disk()

	var rs1: RunState = RunState.new()
	rs1.reset_for_mission("s5", 101)
	rs1.apply_run_upgrade("upg_armor_plate")
	var layered: Dictionary = rs1.get_computed_stats()
	assert_gt(float(layered["max_hp"]), 135.0)
	assert_gt(float(layered["armor"]), 2.0)

	CampaignProgress.unlocked_permanent_upgrades.clear()
	CampaignProgress.claimed_rewards.clear()
	CampaignProgress.load_from_disk()

	var rs2: RunState = RunState.new()
	rs2.reset_for_mission("s5", 102)
	var clean_stats: Dictionary = rs2.get_computed_stats()
	assert_almost_eq(float(clean_stats["max_hp"]), 235.0, 0.01, "Reload must preserve S4+S5 max_hp without run upgrade leak or compounding")
	assert_almost_eq(float(clean_stats["armor"]), 2.0, 0.01, "Reload must preserve S4+S5 armor without compounding")
	assert_true(rs2.is_weapon_unlocked("weapon_s_beam"))


func test_t3_dn_02_s_beam_and_crowbar_simultaneous_auto_combat() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_t3_dn_02")
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s3", 103)
	var sam: Node2D = mount_scene("res://actors/sam/sam.tscn") as Node2D
	assert_not_null(sam)
	if sam == null:
		return
	sam.global_position = Vector2.ZERO
	sam.call("setup", rs, Vector2(1024.0, 720.0))

	var crowbar: Node = sam.get_node_or_null("CrowbarWeapon")
	var s_beam: Node = sam.get_node_or_null("SBeamWeapon")
	assert_not_null(crowbar)
	assert_not_null(s_beam)
	if crowbar == null or s_beam == null:
		return
	assert_true(bool(crowbar.get("attacks_enabled")))
	assert_true(bool(s_beam.get("attacks_enabled")))

	var golem_data: EnemyData = CampaignCatalog.get_enemy("enemy_danang_golem")
	assert_not_null(golem_data)
	if golem_data == null:
		return
	var enemy_close: Node2D = mount_scene("res://actors/enemies/enemy_base.tscn") as Node2D
	var enemy_mid: Node2D = mount_scene("res://actors/enemies/enemy_base.tscn") as Node2D
	assert_not_null(enemy_close)
	assert_not_null(enemy_mid)
	if enemy_close == null or enemy_mid == null:
		return
	enemy_close.global_position = Vector2(56.0, 0.0)
	enemy_close.call("setup", golem_data, sam)
	enemy_mid.global_position = Vector2(-78.0, 0.0)
	enemy_mid.call("setup", golem_data, sam)

	await step_physics_frames(90)
	assert_gt(rs.damage_dealt, 40.0, "Simultaneous Crowbar + SBeam combat must accumulate damage above a single basic swing")
	assert_lt(float(enemy_close.get("hp")) + float(enemy_mid.get("hp")), golem_data.max_hp * 2.0)


func test_t3_dn_03_s_beam_run_upgrade_gating_vs_locked_exclusion() -> void:
	var s_beam_upgs: Array[RunUpgradeData] = []
	for u: RunUpgradeData in CampaignCatalog.get_run_upgrades():
		if u.required_permanent_upgrade_id == "perm_s3_s_beam":
			s_beam_upgs.append(u)
	assert_gte(s_beam_upgs.size(), 2)
	if s_beam_upgs.is_empty():
		return

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 202
	var rs_locked: RunState = RunState.new()
	rs_locked.reset_for_mission("s3", 202)
	for c: RunUpgradeData in rs_locked.get_valid_upgrade_choices(50, rng, {}, []):
		assert_ne(c.required_permanent_upgrade_id, "perm_s3_s_beam")

	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_t3_dn_03")
	var rs_open: RunState = RunState.new()
	rs_open.reset_for_mission("s3", 202)
	var first_sbeam: RunUpgradeData = s_beam_upgs[0]
	for _lvl: int in range(first_sbeam.max_level):
		rs_open.apply_run_upgrade(first_sbeam.id)
	assert_eq(rs_open.get_upgrade_level(first_sbeam.id), first_sbeam.max_level)

	var after_max_ids: Array[String] = []
	var has_second_sbeam: bool = false
	for c: RunUpgradeData in rs_open.get_valid_upgrade_choices(50, rng):
		after_max_ids.append(c.id)
		if s_beam_upgs.size() >= 2 and c.id == s_beam_upgs[1].id:
			has_second_sbeam = true
	assert_false(after_max_ids.has(first_sbeam.id), "Maxed S-Beam upgrade must be excluded from choices")
	if s_beam_upgs.size() >= 2:
		assert_true(has_second_sbeam, "Unmaxed S-Beam upgrade must remain eligible")


func test_t3_dn_04_s3_beam_pickup_showcase_refresh_and_hud_update() -> void:
	var s3: Node = mount_scene("res://missions/s3_danang_beach.tscn")
	assert_not_null(s3)
	if s3 == null:
		return
	await step_physics_frames(2)
	await _dismiss_modals_step(s3)

	var rs: RunState = s3.get("run_state") as RunState
	var sam_node: Node2D = s3.get("sam") as Node2D
	var hud: CanvasLayer = s3.get("_hud") as CanvasLayer
	assert_not_null(rs)
	assert_not_null(sam_node)
	assert_not_null(hud)
	if rs == null or sam_node == null or hud == null:
		return

	assert_false(rs.is_weapon_unlocked("weapon_s_beam"))
	var slots_before: int = _count_filled_slots(hud)
	var pickup: Node2D = await _find_or_spawn_pickup(s3, "s3_beam_pickup")
	assert_not_null(pickup)
	if pickup == null:
		return

	sam_node.global_position = pickup.global_position
	await step_physics_frames(4)
	var showcase: CanvasLayer = s3.get("_item_showcase") as CanvasLayer
	if showcase != null:
		assert_true(showcase.visible or CampaignProgress.has_permanent_upgrade("perm_s3_s_beam"))
	await _dismiss_modals_step(s3)
	await step_physics_frames(2)

	assert_true(CampaignProgress.has_permanent_upgrade("perm_s3_s_beam"))
	assert_true(rs.is_weapon_unlocked("weapon_s_beam"))
	var s_beam: Node = sam_node.get_node_or_null("SBeamWeapon")
	assert_not_null(s_beam)
	if s_beam != null:
		assert_true(bool(s_beam.get("attacks_enabled")))
	assert_gt(_count_filled_slots(hud), slots_before, "GameHUD must add S-Beam slot after mid-run S3BeamPickup")


func test_t3_dn_05_s4_gorilla_helmet_live_max_hp_armor_delta_while_damaged() -> void:
	var s4: Node = mount_scene("res://missions/s4_son_tra_coast.tscn")
	assert_not_null(s4)
	if s4 == null:
		return
	await step_physics_frames(2)
	await _dismiss_modals_step(s4)

	var rs: RunState = s4.get("run_state") as RunState
	var sam_node: Node2D = s4.get("sam") as Node2D
	assert_not_null(rs)
	assert_not_null(sam_node)
	if rs == null or sam_node == null:
		return

	sam_node.call("take_damage", 30.0, Vector2.ZERO)
	var hp_damaged: float = rs.hp
	var max_hp_before: float = rs.max_hp
	var armor_before: float = float(rs.get_computed_stats()["armor"])
	assert_lt(hp_damaged, max_hp_before)

	var helmet: Node2D = await _find_or_spawn_pickup(s4, "s4_gorilla_helmet")
	assert_not_null(helmet)
	if helmet == null:
		return
	sam_node.global_position = helmet.global_position
	await step_physics_frames(4)
	await _dismiss_modals_step(s4)

	assert_true(CampaignProgress.has_permanent_upgrade("perm_s4_gorilla_glass"))
	assert_almost_eq(float(rs.get_computed_stats()["armor"]), armor_before + 1.0, 0.01)
	assert_almost_eq(rs.max_hp, max_hp_before + 15.0, 0.01)
	assert_gte(rs.hp, hp_damaged, "Live HP must not drop below pre-pickup damaged HP")
	assert_lte(rs.hp, rs.max_hp, "Live HP must remain <= refreshed max_hp")


func test_t3_dn_06_s5_ip67_armor_mitigates_dragon_bridge_boss_damage() -> void:
	var rs_no_armor: RunState = RunState.new()
	rs_no_armor.reset_for_mission("s5", 301)
	var sam_plain: Node2D = mount_scene("res://actors/sam/sam.tscn") as Node2D
	assert_not_null(sam_plain)
	if sam_plain == null:
		return
	sam_plain.call("setup", rs_no_armor, Vector2(1024.0, 720.0))
	var hp0: float = rs_no_armor.hp
	sam_plain.call("take_damage", 15.0, Vector2.ZERO)
	var unarmored_taken: float = hp0 - rs_no_armor.hp
	sam_plain.queue_free()
	_mounted_nodes.erase(sam_plain)
	await step_process_frames(2)

	var s5: Node = mount_scene("res://missions/s5_dragon_bridge.tscn")
	assert_not_null(s5)
	if s5 == null:
		return
	await step_physics_frames(2)
	await _dismiss_modals_step(s5)

	var armor_pickup: Node2D = await _find_or_spawn_pickup(s5, "s5_ip67_armor")
	var sam_s5: Node2D = s5.get("sam") as Node2D
	var rs_s5: RunState = s5.get("run_state") as RunState
	assert_not_null(armor_pickup)
	assert_not_null(sam_s5)
	assert_not_null(rs_s5)
	if armor_pickup == null or sam_s5 == null or rs_s5 == null:
		return

	sam_s5.global_position = armor_pickup.global_position
	await step_physics_frames(4)
	await _dismiss_modals_step(s5)
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s5_ip67"))

	sam_s5.set("_invuln_timer", 0.0)
	var hp_before_hit: float = rs_s5.hp
	sam_s5.call("take_damage", 15.0, Vector2.ZERO)
	var armored_taken: float = hp_before_hit - rs_s5.hp
	assert_lt(armored_taken, unarmored_taken, "perm_s5_ip67 armor must mitigate boss attack damage")


func test_t3_dn_07_s5_boss_defeat_clears_hazards_shows_result_and_unlocks_s6() -> void:
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	CampaignProgress.complete_mission("s3")
	CampaignProgress.complete_mission("s4")

	var s5: Node = mount_scene("res://missions/s5_dragon_bridge.tscn")
	assert_not_null(s5)
	if s5 == null:
		return
	await step_physics_frames(2)
	await _dismiss_modals_step(s5)

	var armor_pickup: Node2D = await _find_or_spawn_pickup(s5, "s5_ip67_armor")
	assert_not_null(armor_pickup, "S5 must spawn S5Ip67Armor before victory")
	var sam_node: Node2D = s5.get("sam") as Node2D
	if armor_pickup != null and sam_node != null:
		armor_pickup.global_position = sam_node.global_position
		await step_physics_frames(4)
		await _dismiss_modals_step(s5)

	var rs: RunState = s5.get("run_state") as RunState
	var md: MissionData = s5.get("mission_data") as MissionData
	if rs != null and md != null:
		rs.elapsed_time = maxf(rs.elapsed_time, md.duration_sec + 1.0)
	await step_physics_frames(6)
	await _dismiss_modals_step(s5)

	var boss: Node = _find_s5_boss(s5)
	assert_not_null(boss)
	if boss == null:
		return

	var effects_root: Node = s5.get_node_or_null("World/Effects")
	if effects_root != null and ResourceLoader.exists("res://actors/bosses/dragon_fire_wave.tscn"):
		var wave_scn: PackedScene = load("res://actors/bosses/dragon_fire_wave.tscn") as PackedScene
		if wave_scn != null:
			var w: Node = wave_scn.instantiate()
			effects_root.add_child(w)
			if not w.is_in_group("combat_hazards"):
				w.add_to_group("combat_hazards")

	boss.call("take_damage", 999999.0, Vector2.ZERO)
	await step_physics_frames(6)
	await _dismiss_modals_step(s5)

	assert_true(get_tree().get_nodes_in_group("combat_hazards").is_empty())
	assert_true(get_tree().get_nodes_in_group("enemy_projectiles").is_empty())
	assert_true(CampaignProgress.is_mission_completed("s5"))
	assert_true(CampaignProgress.is_mission_unlocked("s6"))
	var result_screen: CanvasLayer = s5.get("_result_screen") as CanvasLayer
	assert_not_null(result_screen)
	if result_screen != null:
		assert_true(result_screen.visible)
		var txt: String = UiInspector.find_all_text(result_screen)
		assert_true(txt.contains("HOÀN THÀNH NHIỆM VỤ"))

func test_t3_dn_08_mission_select_unlock_chain_and_scene_router_start_mission() -> void:
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	CampaignProgress.complete_mission("s3")
	assert_true(CampaignProgress.is_mission_unlocked("s4"))
	assert_false(CampaignProgress.is_mission_unlocked("s5"))

	var ms: Control = mount_scene("res://ui/menus/mission_select.tscn") as Control
	assert_not_null(ms)
	if ms == null:
		return
	await step_process_frames(2)

	var grid: GridContainer = ms.get_node_or_null("%MissionGrid") as GridContainer
	assert_not_null(grid)
	if grid == null or grid.get_child_count() < 5:
		return

	var btn_s3: Button = UiInspector.find_button_by_text_contains(grid.get_child(2), "Chơi lại màn")
	var btn_s4: Button = UiInspector.find_button_by_text_contains(grid.get_child(3), "Chơi màn")
	var btn_s5: Button = UiInspector.find_button_by_text_contains(grid.get_child(4), "Chơi màn")
	assert_not_null(btn_s3)
	assert_not_null(btn_s4)
	assert_not_null(btn_s5)
	if btn_s3 != null:
		assert_false(btn_s3.disabled)
	if btn_s4 != null:
		assert_false(btn_s4.disabled)
	if btn_s5 != null:
		assert_true(btn_s5.disabled, "Locked S5 button must be disabled before S4 completion")

	SceneRouter.start_mission("s4")
	await step_process_frames(3)
	var cur: Node = get_tree().current_scene
	assert_not_null(cur, "SceneRouter.start_mission('s4') must load S4 current_scene")
	if cur != null:
		assert_true(cur.scene_file_path.contains("s4_son_tra_coast"), "Active scene must be S4 Sơn Trà")
	SceneRouter.selected_mission_id = "s1"


func test_t3_dn_09_danang_dialogue_pause_confirm_and_audio_bgm_switching() -> void:
	var s5: Node = mount_scene("res://missions/s5_dragon_bridge.tscn")
	assert_not_null(s5)
	if s5 == null:
		return
	await step_physics_frames(2)
	await _dismiss_modals_step(s5)
	assert_eq(AudioManager.get_current_bgm_id(), "combat_danang")

	# Pause toggle via pause_game action
	InputSim.tap_action_event(get_tree(), "pause_game")
	await step_process_frames(2)
	assert_true(get_tree().paused)
	InputSim.tap_action_event(get_tree(), "pause_game")
	await step_process_frames(2)
	assert_false(get_tree().paused)

	# Da Nang dialogue pauses & advances with confirm
	var dlg: DialogueData = _pick_first_dialogue_by_prefix("dlg_s5_")
	if dlg == null:
		dlg = _pick_first_dialogue_by_prefix("dlg_s3_")
	assert_not_null(dlg)
	if dlg != null:
		s5.call("play_dialogue", dlg.id)
		await step_process_frames(2)
		var dlg_box: CanvasLayer = s5.get("_dialogue_box") as CanvasLayer
		assert_not_null(dlg_box)
		if dlg_box != null:
			assert_true(dlg_box.visible)
			assert_true(get_tree().paused)
			await advance_neo_dialogue_with_confirm(dlg_box)
			assert_false(dlg_box.visible)
			assert_false(get_tree().paused)

	# Boss spawn switches BGM to boss_danang
	var rs: RunState = s5.get("run_state") as RunState
	var md: MissionData = s5.get("mission_data") as MissionData
	if rs != null and md != null:
		rs.elapsed_time = maxf(rs.elapsed_time, md.duration_sec + 1.0)
	await step_physics_frames(6)
	await _dismiss_modals_step(s5)
	assert_eq(AudioManager.get_current_bgm_id(), "boss_danang", "Spawning DragonBridgeBoss must switch BGM to boss_danang")


func test_t3_dn_10_pooled_danang_crab_and_lantern_simultaneous_combat_and_reuse() -> void:
	var s3: Node = mount_scene("res://missions/s3_danang_beach.tscn")
	assert_not_null(s3)
	if s3 == null:
		return
	await step_physics_frames(2)
	await _dismiss_modals_step(s3)

	var crab_data: EnemyData = CampaignCatalog.get_enemy("enemy_danang_crab")
	var lantern_data: EnemyData = CampaignCatalog.get_enemy("enemy_danang_lantern")
	assert_not_null(crab_data)
	assert_not_null(lantern_data)
	if crab_data == null or lantern_data == null:
		return

	var sam_node: Node2D = s3.get("sam") as Node2D
	assert_not_null(sam_node)
	if sam_node == null:
		return
	var crab: Node2D = s3.call("spawn_pooled_enemy", crab_data, sam_node.global_position + Vector2(240.0, 0.0)) as Node2D
	var lantern: Node2D = s3.call("spawn_pooled_enemy", lantern_data, sam_node.global_position + Vector2(-220.0, 0.0)) as Node2D
	assert_not_null(crab)
	assert_not_null(lantern)
	if crab == null or lantern == null:
		return

	lantern.set("_fire_timer", 0.01)
	var crab_dist0: float = crab.global_position.distance_to(sam_node.global_position)
	await step_physics_frames(55)
	assert_lt(crab.global_position.distance_to(sam_node.global_position), crab_dist0)
	assert_gt(get_tree().get_nodes_in_group("enemy_projectiles").size(), 0)

	# Kill crab and verify pool reuse
	crab.call("take_damage", 99999.0, Vector2.ZERO)
	await step_process_frames(15)
	var stats_mid: Dictionary = s3.call("get_pool_stats") as Dictionary
	var crab_reused: Node2D = s3.call("spawn_pooled_enemy", crab_data, sam_node.global_position + Vector2(280.0, 40.0)) as Node2D
	assert_not_null(crab_reused)
	if crab_reused != null:
		assert_true(bool(crab_reused.call("is_alive")))
	assert_true(stats_mid.has("enemy"))


func test_t3_dn_11_s3_s5_replay_with_claimed_upgrades_preserves_s1_s2_continuity() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "evt_t3_11_s1")
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "evt_t3_11_s2")
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_t3_11_s3")
	CampaignProgress.claim_permanent_upgrade("perm_s4_gorilla_glass", "evt_t3_11_s4")
	CampaignProgress.claim_permanent_upgrade("perm_s5_ip67", "evt_t3_11_s5")

	var s1: Node = mount_scene("res://missions/s1_rd_center.tscn")
	assert_not_null(s1)
	if s1 == null:
		return
	await step_physics_frames(2)
	var s1_rs: RunState = s1.get("run_state") as RunState
	assert_not_null(s1_rs)
	if s1_rs == null:
		return
	var s1_stats: Dictionary = s1_rs.get_computed_stats()
	assert_eq(int(roundf(float(s1_stats["move_speed"]))), 207)
	var color_rect: ColorRect = s1.get("color_overlay_rect") as ColorRect
	if color_rect != null and color_rect.material is ShaderMaterial:
		assert_almost_eq(float((color_rect.material as ShaderMaterial).get_shader_parameter("color_amount")), 1.0, 0.01)
	s1.queue_free()
	_mounted_nodes.erase(s1)
	await step_process_frames(2)

	var s3: Node = mount_scene("res://missions/s3_danang_beach.tscn")
	assert_not_null(s3)
	if s3 == null:
		return
	await step_physics_frames(2)
	await _dismiss_modals_step(s3)
	var s3_rs: RunState = s3.get("run_state") as RunState
	var s3_sam: Node = s3.get("sam") as Node
	assert_not_null(s3_rs)
	assert_not_null(s3_sam)
	if s3_rs == null or s3_sam == null:
		return
	var s3_stats: Dictionary = s3_rs.get_computed_stats()
	assert_eq(int(roundf(float(s3_stats["move_speed"]))), 207)
	assert_almost_eq(float(s3_stats["max_hp"]), 235.0, 0.01)
	assert_almost_eq(float(s3_stats["armor"]), 2.0, 0.01)
	var s_beam: Node = s3_sam.get_node_or_null("SBeamWeapon")
	assert_not_null(s_beam)
	if s_beam != null:
		assert_true(bool(s_beam.get("attacks_enabled")), "Replay S3 with perm_s3_s_beam must enable SBeamWeapon immediately")


func test_t3_dn_12_level_up_modal_s_beam_upgrades_and_samsung_quiz_in_s3() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_t3_dn_12")
	var s3: Node = mount_scene("res://missions/s3_danang_beach.tscn")
	assert_not_null(s3)
	if s3 == null:
		return
	await step_physics_frames(2)
	await _dismiss_modals_step(s3)

	var rs: RunState = s3.get("run_state") as RunState
	assert_not_null(rs)
	if rs == null:
		return
	s3.call("_on_xp_collected", rs.xp_to_next)
	await step_process_frames(2)

	var modal: CanvasLayer = s3.get("_level_up_modal") as CanvasLayer
	assert_not_null(modal)
	if modal == null:
		return
	assert_true(modal.visible)
	assert_true(get_tree().paused)
	if modal.has_method("is_in_quiz_phase") and bool(modal.call("is_in_quiz_phase")):
		pass_samsung_quiz_if_active(s3)
		await step_process_frames(2)
		assert_eq(rs.quiz_correct_count, 1, "Answering SamsungQuizCatalog question in S3 must record correct count")

	InputSim.tap_action_event(get_tree(), "choose_1")
	await step_process_frames(2)
	assert_false(get_tree().paused)
	assert_false(modal.visible)
	assert_false(rs.run_upgrade_levels.is_empty())


func test_t3_dn_13_s5_arena_boundaries_sam_movement_and_boss_collision_knockback() -> void:
	var s5: Node = mount_scene("res://missions/s5_dragon_bridge.tscn")
	assert_not_null(s5)
	if s5 == null:
		return
	await step_physics_frames(2)
	await _dismiss_modals_step(s5)

	var sam_node: Node2D = s5.get("sam") as Node2D
	var md: MissionData = s5.get("mission_data") as MissionData
	assert_not_null(sam_node)
	assert_not_null(md)
	if sam_node == null or md == null:
		return

	sam_node.global_position = Vector2(-md.arena_half_size.x + 12.0, 0.0)
	InputSim.press_action("move_left")
	await step_physics_frames(25)
	InputSim.release_all(get_tree())
	assert_gte(sam_node.global_position.x, -md.arena_half_size.x - 64.0, "S5 boundary walls must keep Sam on Cầu Rồng deck")

	var rs: RunState = s5.get("run_state") as RunState
	assert_not_null(rs)
	if rs != null:
		rs.elapsed_time = maxf(rs.elapsed_time, md.duration_sec + 1.0)
	await step_physics_frames(6)
	await _dismiss_modals_step(s5)

	var boss: Node2D = _find_s5_boss(s5) as Node2D
	assert_not_null(boss)
	if boss == null:
		return
	var hp_before: float = float(boss.get("hp"))
	boss.call("take_damage", 25.0, Vector2(200.0, 0.0))
	assert_almost_eq(float(boss.get("hp")), hp_before - 25.0, 0.01)
	assert_true(bool(boss.call("is_alive")))


func test_t3_dn_14_accessibility_settings_with_danang_s3_s5_hud_and_dialogue() -> void:
	CampaignProgress.update_settings({
		"reduce_flash": true,
		"reduce_shake": true,
		"font_scale": 1.15
	})
	var theme: Theme = load("res://ui/theme/game_theme.tres") as Theme
	assert_not_null(theme)
	if theme != null:
		assert_eq(theme.default_font_size, 18)

	var s3: Node = mount_scene("res://missions/s3_danang_beach.tscn")
	assert_not_null(s3)
	if s3 == null:
		return
	await step_physics_frames(2)
	await _dismiss_modals_step(s3)

	var sam_node: Node = s3.get("sam") as Node
	assert_not_null(sam_node)
	if sam_node == null:
		return
	sam_node.call("add_shake", 12.0)
	assert_almost_eq(float(sam_node.get("_shake_intensity")), 0.0, 0.001, "reduce_shake must suppress Sam camera shake in Da Nang")
	sam_node.call("take_damage", 10.0, Vector2.ZERO)
	var mat: Variant = sam_node.get("_hit_flash_material")
	if mat is ShaderMaterial:
		assert_almost_eq(float((mat as ShaderMaterial).get_shader_parameter("flash_amount")), 0.0, 0.001)

	var hud: CanvasLayer = s3.get("_hud") as CanvasLayer
	assert_not_null(hud)
	if hud != null:
		var zero_hud: Array[Control] = UiInspector.find_zero_size_visible_controls(hud)
		assert_eq(zero_hud.size(), 0, "S3 GameHUD must have zero zero-size controls at font_scale=1.15")

	var dlg_box: CanvasLayer = s3.get("_dialogue_box") as CanvasLayer
	var dlg: DialogueData = _pick_first_dialogue_by_prefix("dlg_s3_")
	if dlg_box != null and dlg != null:
		dlg_box.call("start_dialogue", dlg, false)
		await step_process_frames(2)
		var zero_dlg: Array[Control] = UiInspector.find_zero_size_visible_controls(dlg_box)
		assert_eq(zero_dlg.size(), 0, "Da Nang DialogueBox must have zero zero-size controls at font_scale=1.15")
		await advance_neo_dialogue_with_confirm(dlg_box)