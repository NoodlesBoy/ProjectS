extends TestBase

## Milestone 3 Focused Tests: Da Nang Enemies, Missions (s3..s5), Waves, Dialogues,
## Catalog/Router/Audio Integration, Playable S3 Mỹ Khê & S4 Sơn Trà.


func _dismiss_dialogue_if_visible(mission: Node) -> void:
	var dlg_box := mission.get("_dialogue_box") as CanvasLayer
	if dlg_box != null and dlg_box.visible:
		dlg_box.call("_finish_dialogue", false)
		await step_process_frames(2)


func _dismiss_showcase_if_visible(mission: Node) -> void:
	var sc := mission.get("_item_showcase") as CanvasLayer
	if sc != null and sc.visible:
		sc.call("dismiss")
		await step_process_frames(2)


func test_t1_danang_enemies_catalog_and_4x1_visual_slicing() -> void:
	var expected := {
		"enemy_danang_crab": {"role": "chaser", "hp": 44.0, "speed": 98.0, "dmg": 12.0, "ranged": false},
		"enemy_danang_skimmer": {"role": "runner", "hp": 28.0, "speed": 148.0, "dmg": 10.0, "ranged": false},
		"enemy_danang_golem": {"role": "heavy", "hp": 135.0, "speed": 64.0, "dmg": 19.0, "ranged": false},
		"enemy_danang_lantern": {"role": "ranged", "hp": 56.0, "speed": 78.0, "dmg": 11.0, "ranged": true}
	}
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	assert_not_null(sam)
	var rs := RunState.new()
	rs.reset_for_mission("s3", 401)
	sam.setup(rs, Vector2(1024.0, 720.0))

	for eid: String in expected.keys():
		var data := CampaignCatalog.get_enemy(eid)
		assert_not_null(data, "Missing EnemyData: %s" % eid)
		assert_true(data.is_prototype_proposal, "%s must have is_prototype_proposal=true" % eid)
		assert_eq(data.role, expected[eid]["role"])
		assert_almost_eq(data.max_hp, float(expected[eid]["hp"]), 0.01)
		assert_almost_eq(data.move_speed, float(expected[eid]["speed"]), 0.01)
		assert_almost_eq(data.contact_damage, float(expected[eid]["dmg"]), 0.01)
		assert_eq(data.shoots_projectiles, bool(expected[eid]["ranged"]))
		assert_true(ResourceLoader.exists(data.sprite_path), "Missing sprite_path: %s" % data.sprite_path)

		var enemy := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
		assert_not_null(enemy)
		enemy.global_position = Vector2(220.0, 0.0)
		enemy.setup(data, sam)
		assert_true(enemy.sprite.visible, "Sprite2D must be visible for %s" % eid)
		assert_eq(enemy.sprite.hframes, 4, "384x96 sheet must auto-slice to 4 hframes for %s" % eid)
		assert_eq(enemy.sprite.vframes, 1, "384x96 sheet must have vframes=1 for %s" % eid)


func test_t1_danang_lantern_ranged_enemy_fires_projectile() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s3", 402)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.global_position = Vector2.ZERO
	sam.setup(rs, Vector2(1024.0, 720.0))
	sam.set_attacks_enabled(false)

	var lantern_data := CampaignCatalog.get_enemy("enemy_danang_lantern")
	assert_not_null(lantern_data)
	var lantern := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	lantern.global_position = Vector2(235.0, 0.0)
	lantern.setup(lantern_data, sam)
	lantern.set("_fire_timer", 0.02)

	await step_physics_frames(55)
	assert_gt(get_tree().get_nodes_in_group("enemy_projectiles").size(), 0, "enemy_danang_lantern must telegraph and fire EnemyProjectile")


func test_t1_danang_missions_waves_dialogues_and_catalog_validation() -> void:
	var errs := CampaignCatalog.validate_catalog()
	assert_eq(errs, [] as Array[String], "CampaignCatalog.validate_catalog() must return no errors")

	for mid: String in ["s3", "s4", "s5"]:
		var m := CampaignCatalog.get_mission(mid)
		assert_not_null(m, "Missing MissionData: %s" % mid)
		assert_eq(m.region_name, "Bãi biển / Đà Nẵng")
		var waves := CampaignCatalog.get_waves_for_mission(mid)
		assert_eq(waves.size(), 3, "Expected 3 waves for %s" % mid)
		assert_lt(waves[2].spawn_interval, waves[0].spawn_interval, "Wave spawn_interval must escalate in %s" % mid)
		assert_gt(waves[2].max_active, waves[0].max_active, "Wave max_active must escalate in %s" % mid)

	var dn_dialogues := [
		"dlg_s3_beach_intro",
		"dlg_s3_s_beam_unlock",
		"dlg_s4_son_tra_intro",
		"dlg_s4_helmet_unlock",
		"dlg_s5_dragon_bridge_intro",
		"dlg_s5_dragon_bridge_boss",
		"dlg_s5_dragon_bridge_victory"
	]
	for did: String in dn_dialogues:
		var dlg := CampaignCatalog.get_dialogue(did)
		assert_not_null(dlg, "Missing DialogueData: %s" % did)
		assert_false(dlg.is_canon, "Da Nang dialogue '%s' must have is_canon == false" % did)
		assert_gt(dlg.lines.size(), 0)

	# Canon S1/S2 dialogues remain untouched
	assert_true(CampaignCatalog.get_dialogue("dlg_s1_kcc_meeting").is_canon)
	assert_true(CampaignCatalog.get_dialogue("dlg_s1_kcc_alarm").is_canon)
	assert_true(CampaignCatalog.get_dialogue("dlg_neo_post_battle").is_canon)


func test_t1_danang_routing_generations_menu_and_audio() -> void:
	assert_true(CampaignCatalog.get_generation("s3").is_playable_in_build)
	assert_true(CampaignCatalog.get_generation("s4").is_playable_in_build)
	assert_true(CampaignCatalog.get_generation("s5").is_playable_in_build, "s5 must be playable in M4")

	assert_eq(SceneRouter.MISSION_SCENES.get("s3", ""), "res://missions/s3_danang_beach.tscn")
	assert_eq(SceneRouter.MISSION_SCENES.get("s4", ""), "res://missions/s4_son_tra_coast.tscn")
	assert_eq(SceneRouter.MISSION_SCENES.get("s5", ""), "res://missions/s5_dragon_bridge.tscn")

	var bgm_paths: Variant = AudioManager.get("BGM_TRACK_PATHS")
	assert_true(bgm_paths is Dictionary)
	assert_eq(str((bgm_paths as Dictionary).get("combat_danang", "")), "res://assets/audio/bgm_combat_danang.wav")
	assert_eq(str((bgm_paths as Dictionary).get("boss_danang", "")), "res://assets/audio/bgm_boss_danang.wav")

	for track_id: String in ["combat_danang", "boss_danang"]:
		var stream: Variant = AudioManager.call("_resolve_bgm_stream", track_id)
		assert_not_null(stream, "AudioManager must resolve %s" % track_id)
		assert_true(stream is AudioStreamWAV)
		assert_eq((stream as AudioStreamWAV).loop_mode, AudioStreamWAV.LOOP_FORWARD)

	CampaignProgress.unlock_all_missions()
	var ms := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(2)
	var grid := ms.get_node("%MissionGrid") as GridContainer
	assert_eq(grid.get_child_count(), 18)
	var s3_card_text := UiInspector.find_all_text(grid.get_child(2))
	var s4_card_text := UiInspector.find_all_text(grid.get_child(3))
	var s5_card_text := UiInspector.find_all_text(grid.get_child(4))
	assert_true(s3_card_text.contains("Chơi màn") or s3_card_text.contains("Chơi lại màn"))
	assert_true(s4_card_text.contains("Chơi màn") or s4_card_text.contains("Chơi lại màn"))
	assert_true(s5_card_text.contains("Chơi màn") or s5_card_text.contains("Chơi lại màn"))


func test_t1_s3_danang_beach_pickup_sbeam_showcase_dialogue_and_victory() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "evt_t1_s3_s1")
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "evt_t1_s3_s2")
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	assert_true(CampaignProgress.is_mission_unlocked("s3"))

	var s3 := mount_scene("res://missions/s3_danang_beach.tscn") as S3DanangBeachMission
	assert_not_null(s3)
	await step_process_frames(2)

	assert_eq(AudioManager.get_current_bgm_id(), "combat_danang")
	var dlg_box := s3.get("_dialogue_box") as CanvasLayer
	assert_true(dlg_box.visible, "S3 must open dlg_s3_beach_intro on start")
	assert_true(UiInspector.find_all_text(dlg_box).contains("[Đề xuất tạm]"))
	await _dismiss_dialogue_if_visible(s3)
	assert_false(get_tree().paused)
	assert_false(s3.sam.s_beam_weapon.attacks_enabled, "SBeamWeapon must start locked before S3 pickup")

	# Trigger S3BeamPickup spawn via antenna_spawn_time
	s3.run_state.elapsed_time = s3.mission_data.antenna_spawn_time + 0.5
	await step_physics_frames(3)
	var pickup := find_node_by_scene_fragment(s3, "s3_beam_pickup") as S3BeamPickup
	assert_not_null(pickup, "S3BeamPickup must spawn after antenna_spawn_time")

	var hud := s3.get("_hud") as CanvasLayer
	assert_not_null(hud)
	var beacon_ind := hud.get_node_or_null("%BeaconIndicator") as Control
	var beacon_txt := hud.get_node_or_null("%BeaconText") as Label
	assert_not_null(beacon_ind, "HUD must contain %BeaconIndicator")
	assert_not_null(beacon_txt, "HUD must contain %BeaconText")
	if beacon_ind != null:
		assert_true(beacon_ind.visible, "%BeaconIndicator must be visible while S3BeamPickup is active")
	if beacon_txt != null:
		assert_true(beacon_txt.text.contains("Galaxy S3"), "%BeaconText must reference Galaxy S3")

	# Collect S3BeamPickup
	pickup.global_position = s3.sam.global_position
	await step_physics_frames(4)

	assert_true(CampaignProgress.has_permanent_upgrade("perm_s3_s_beam"), "S3 pickup must claim perm_s3_s_beam")
	assert_true(s3.run_state.is_weapon_unlocked("weapon_s_beam"))
	assert_true(s3.sam.s_beam_weapon.attacks_enabled, "SBeamWeapon must activate immediately mid-run")
	var grid := hud.get_node("%ItemIconsGrid") as GridContainer
	assert_gt((grid.get_child(1) as PanelContainer).get_child_count(), 0, "HUD Slot 1 must show S-Beam icon")

	# ItemAcquireShowcase -> dlg_s3_s_beam_unlock
	var sc := s3.get("_item_showcase") as CanvasLayer
	assert_true(sc.visible, "ItemAcquireShowcase must play on first S3BeamPickup")
	await _dismiss_showcase_if_visible(s3)
	assert_true(dlg_box.visible, "dlg_s3_s_beam_unlock must follow ItemAcquireShowcase")
	await _dismiss_dialogue_if_visible(s3)
	assert_false(get_tree().paused)

	# Survive full duration -> victory unlocks s4
	s3.run_state.elapsed_time = s3.mission_data.duration_sec + 0.5
	await step_physics_frames(3)
	assert_true(CampaignProgress.is_mission_completed("s3"))
	assert_true(CampaignProgress.is_mission_unlocked("s4"), "Completing S3 must unlock S4")
	var result_screen := s3.get("_result_screen") as CanvasLayer
	assert_true(result_screen.visible, "ResultScreen must appear on S3 victory")


func test_t1_s4_son_tra_coast_helmet_live_stats_no_compound_and_victory() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "evt_t1_s4_s1")
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "evt_t1_s4_s2")
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_t1_s4_s3")
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	CampaignProgress.complete_mission("s3")
	assert_true(CampaignProgress.is_mission_unlocked("s4"))

	var s4 := mount_scene("res://missions/s4_son_tra_coast.tscn") as S4SonTraCoastMission
	assert_not_null(s4)
	await step_process_frames(2)

	var dlg_box := s4.get("_dialogue_box") as CanvasLayer
	assert_true(dlg_box.visible, "S4 must open dlg_s4_son_tra_intro on start")
	await _dismiss_dialogue_if_visible(s4)
	assert_false(get_tree().paused)

	assert_almost_eq(s4.run_state.max_hp, 200.0, 0.01)
	assert_almost_eq(float(s4.run_state.get_computed_stats()["armor"]), 0.0, 0.01)

	# Spawn & collect S4GorillaHelmet
	s4.run_state.elapsed_time = s4.mission_data.antenna_spawn_time + 0.5
	await step_physics_frames(3)
	var helmet := find_node_by_scene_fragment(s4, "s4_gorilla_helmet") as S4GorillaHelmet
	assert_not_null(helmet, "S4GorillaHelmet must spawn after antenna_spawn_time")

	var s4_hud := s4.get("_hud") as CanvasLayer
	assert_not_null(s4_hud)
	var s4_beacon_ind := s4_hud.get_node_or_null("%BeaconIndicator") as Control
	var s4_beacon_txt := s4_hud.get_node_or_null("%BeaconText") as Label
	assert_not_null(s4_beacon_ind, "S4 HUD must contain %BeaconIndicator")
	assert_not_null(s4_beacon_txt, "S4 HUD must contain %BeaconText")
	if s4_beacon_ind != null:
		assert_true(s4_beacon_ind.visible, "%BeaconIndicator must be visible while S4GorillaHelmet is active")
	if s4_beacon_txt != null:
		assert_true(s4_beacon_txt.text.contains("Galaxy S4"), "%BeaconText must reference Galaxy S4")

	helmet.global_position = s4.sam.global_position
	await step_physics_frames(4)

	assert_true(CampaignProgress.has_permanent_upgrade("perm_s4_gorilla_glass"))
	assert_almost_eq(s4.run_state.max_hp, 215.0, 0.01, "S4 helmet must raise live max_hp by +15")
	assert_almost_eq(s4.run_state.hp, 215.0, 0.01, "S4 helmet must grant +15 live HP gain")
	assert_almost_eq(float(s4.run_state.get_computed_stats()["armor"]), 1.0, 0.01, "S4 helmet must raise live armor to 1.0")

	await _dismiss_showcase_if_visible(s4)
	assert_true(dlg_box.visible, "dlg_s4_helmet_unlock must follow ItemAcquireShowcase")
	await _dismiss_dialogue_if_visible(s4)

	# Verify Sam's live armor mitigation works immediately
	s4.sam.take_damage(10.0)
	assert_almost_eq(s4.run_state.hp, 206.0, 0.01, "Armor=1 must reduce 10.0 damage to 9.0")

	# Survive full duration -> victory unlocks s5
	s4.run_state.elapsed_time = s4.mission_data.duration_sec + 0.5
	await step_physics_frames(3)
	assert_true(CampaignProgress.is_mission_completed("s4"))
	assert_true(CampaignProgress.is_mission_unlocked("s5"), "Completing S4 must unlock S5")
	var result_screen := s4.get("_result_screen") as CanvasLayer
	assert_true(result_screen.visible)

	# Reload S4 and verify NO compounding of perm_s4_gorilla_glass
	s4.queue_free()
	_mounted_nodes.erase(s4)
	await step_process_frames(2)

	var s4_reload := mount_scene("res://missions/s4_son_tra_coast.tscn") as S4SonTraCoastMission
	await step_process_frames(2)
	await _dismiss_dialogue_if_visible(s4_reload)
	assert_almost_eq(s4_reload.run_state.max_hp, 215.0, 0.01, "Reloading S4 must not compound max_hp")
	assert_almost_eq(float(s4_reload.run_state.get_computed_stats()["armor"]), 1.0, 0.01, "Reloading S4 must not compound armor")
