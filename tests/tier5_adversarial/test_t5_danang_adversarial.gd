extends TestBase

## Tier 5 Adversarial Tests — Da Nang Expansion (S3–S5, S-Beam, DragonBridgeBoss, Modals, Hygiene)
## Covers all 9 white-box adversarial gaps:
##  1. S5 negative boss-before-armor ordering (fresh + replay)
##  2. Modal conflict & ItemAcquireShowcase queueing across S3/S4/S5/S2 (with & without on_done)
##  3. S3 & S4 negative survival without pickup (late collection still runs showcase -> dialogue -> result)
##  4. SBeamWeapon adversarial combat (dist==0, Sam death mid-extra_strikes, >=240° crescent, SpatialGrid multi-weapon)
##  5. DragonBridgeBoss & DragonFireWave adversarial combat (all CombatPhase states, enraged burst, mid-air/telegraph defeat, wall/TileMapLayer/armor collision, small-arena leap clamp)
##  6. S5 Han River camera/spawn containment with camera_zoom_out=0.35 & ResultScreen retry/mission_select flow
##  7. Whole-project assets/ & .exe hygiene
##  8. Modal cancellation on _open_result_screen() (evolved & non-evolved ItemAcquireShowcase + LevelUpModal quiz countdown)
##  9. S5Ip67Armor collected during dlg_s5_dragon_bridge_victory displays queued showcase before ResultScreen

const S2_SCENE: String = "res://missions/s2_rd_center.tscn"
const S3_SCENE: String = "res://missions/s3_danang_beach.tscn"
const S4_SCENE: String = "res://missions/s4_son_tra_coast.tscn"
const S5_SCENE: String = "res://missions/s5_dragon_bridge.tscn"


func _unlock_through(mission_id: String) -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "t5_s1")
	CampaignProgress.complete_mission("s1")
	if mission_id in ["s3", "s4", "s5", "s6"]:
		CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "t5_s2")
		CampaignProgress.complete_mission("s2")
	if mission_id in ["s4", "s5", "s6"]:
		CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "t5_s3")
		CampaignProgress.complete_mission("s3")
	if mission_id in ["s5", "s6"]:
		CampaignProgress.claim_permanent_upgrade("perm_s4_gorilla_glass", "t5_s4")
		CampaignProgress.complete_mission("s4")
	if mission_id == "s6":
		CampaignProgress.claim_permanent_upgrade("perm_s5_ip67", "t5_s5")
		CampaignProgress.complete_mission("s5")


func _dismiss_dialogue_fast(mission: Node) -> void:
	var dlg := mission.get("_dialogue_box") as CanvasLayer
	if dlg != null and dlg.visible:
		dlg.call("_finish_dialogue", false)
		await step_process_frames(2)


func _dismiss_showcase_fast(mission: Node) -> void:
	var sc := mission.get("_item_showcase") as CanvasLayer
	if sc != null and sc.visible:
		sc.call("dismiss")
		await step_process_frames(2)


func _collect_files_recursive(dir_path: String, out_files: Array[String], exclude_dirs: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var item_name: String = dir.get_next()
	while not item_name.is_empty():
		if item_name.begins_with("."):
			item_name = dir.get_next()
			continue
		var full_path: String = dir_path.path_join(item_name)
		if dir.current_is_dir():
			if not exclude_dirs.has(item_name):
				_collect_files_recursive(full_path, out_files, exclude_dirs)
		else:
			out_files.append(full_path)
		item_name = dir.get_next()
	dir.list_dir_end()


# ==============================================================================
# Gap 1: S5 Negative Boss-Before-Armor Ordering (Fresh + Replay)
# ==============================================================================

func test_t5_01_s5_boss_defeat_before_armor_blocked_fresh_and_replay() -> void:
	# --- Part A: Fresh S5 ---
	_unlock_through("s5")
	var s5 := mount_scene(S5_SCENE) as S5DragonBridgeMission
	assert_not_null(s5)
	await step_process_frames(2)
	await _dismiss_dialogue_fast(s5)

	# Spawn boss BEFORE collecting S5Ip67Armor (spawn_dragon_boss auto-spawns armor pickup)
	var boss: DragonBridgeBoss = s5.spawn_dragon_boss()
	assert_not_null(boss)
	await step_process_frames(2)
	await _dismiss_dialogue_fast(s5)

	var armor_pickup := find_node_by_scene_fragment(s5, "s5_ip67_armor") as S5Ip67Armor
	assert_not_null(armor_pickup, "S5Ip67Armor must be spawned on the bridge when boss arrives")

	# Defeat boss before collecting armor
	boss.take_damage(999999.0, Vector2.ZERO)
	await step_process_frames(3)
	await _dismiss_dialogue_fast(s5)
	await step_physics_frames(5)

	assert_false(CampaignProgress.is_mission_completed("s5"), "S5 must NOT complete when boss is defeated before collecting S5Ip67Armor")
	assert_false(CampaignProgress.is_mission_unlocked("s6"), "S6 must NOT unlock before S5Ip67Armor is collected")
	assert_false(CampaignProgress.has_permanent_upgrade("perm_s5_ip67"))
	var res_fresh := s5.get("_result_screen") as CanvasLayer
	assert_not_null(res_fresh)
	assert_false(res_fresh.visible, "ResultScreen must remain hidden until S5Ip67Armor is collected")

	var hud := s5.get("_hud") as CanvasLayer
	var beacon_ind := hud.get_node_or_null("%BeaconIndicator") as Control
	var beacon_txt := hud.get_node_or_null("%BeaconText") as Label
	assert_not_null(beacon_ind)
	assert_not_null(beacon_txt)
	if beacon_ind != null and beacon_txt != null:
		assert_true(beacon_ind.visible, "%BeaconIndicator must stay visible guiding Sam to S5Ip67Armor")
		assert_true(beacon_txt.text.contains("Galaxy S5"))

	# Now collect S5Ip67Armor -> showcase plays -> close showcase -> victory + S6 unlock
	armor_pickup.global_position = s5.sam.global_position
	await step_physics_frames(4)
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s5_ip67"))
	var sc := s5.get("_item_showcase") as CanvasLayer
	assert_true(sc.visible, "ItemAcquireShowcase must play on fresh S5Ip67Armor collection")
	assert_false(res_fresh.visible, "ResultScreen must wait until ItemAcquireShowcase closes")

	await _dismiss_showcase_fast(s5)
	await step_physics_frames(3)
	assert_true(CampaignProgress.is_mission_completed("s5"))
	assert_true(CampaignProgress.is_mission_unlocked("s6"))
	assert_true(res_fresh.visible, "ResultScreen must appear once boss + dialogue + armor + showcase are done")

	s5.queue_free()
	_mounted_nodes.erase(s5)
	await step_process_frames(2)

	# --- Part B: Replay S5 (perm_s5_ip67 already claimed) ---
	var s5_replay := mount_scene(S5_SCENE) as S5DragonBridgeMission
	assert_not_null(s5_replay)
	await step_process_frames(2)
	await _dismiss_dialogue_fast(s5_replay)

	var replay_boss: DragonBridgeBoss = s5_replay.spawn_dragon_boss()
	assert_not_null(replay_boss)
	await step_process_frames(2)
	await _dismiss_dialogue_fast(s5_replay)

	var replay_armor := find_node_by_scene_fragment(s5_replay, "s5_ip67_armor") as S5Ip67Armor
	assert_not_null(replay_armor)
	replay_boss.take_damage(999999.0, Vector2.ZERO)
	await step_process_frames(3)
	await _dismiss_dialogue_fast(s5_replay)
	await step_physics_frames(4)

	var res_replay := s5_replay.get("_result_screen") as CanvasLayer
	assert_false(res_replay.visible, "Replay S5 must also require collecting S5Ip67Armor before victory")
	var r_beacon_ind := (s5_replay.get("_hud") as CanvasLayer).get_node_or_null("%BeaconIndicator") as Control
	assert_not_null(r_beacon_ind)
	if r_beacon_ind != null:
		assert_true(r_beacon_ind.visible)

	replay_armor.global_position = s5_replay.sam.global_position
	await step_physics_frames(4)
	var sc_replay := s5_replay.get("_item_showcase") as CanvasLayer
	assert_true(sc_replay.visible, "ItemAcquireShowcase must also play on replay S5Ip67Armor collection")
	await _dismiss_showcase_fast(s5_replay)
	await step_physics_frames(3)
	assert_true(res_replay.visible, "Replay S5 must complete once S5Ip67Armor is collected")


# ==============================================================================
# Gap 2: Modal Conflict & Showcase Queueing Across S3 / S4 / S5 / S2
# ==============================================================================

func test_t5_02_modal_conflict_showcase_queueing_s3_s4_s5_s2() -> void:
	# 1) S3: LevelUpModal open when S3BeamPickup collected -> queues showcase -> on_done plays dlg_s3_s_beam_unlock
	_unlock_through("s3")
	var s3 := mount_scene(S3_SCENE) as S3DanangBeachMission
	await step_process_frames(2)
	await _dismiss_dialogue_fast(s3)

	s3.call("_on_xp_collected", s3.run_state.xp_to_next)
	await step_process_frames(2)
	var s3_lu := s3.get("_level_up_modal") as CanvasLayer
	var s3_sc := s3.get("_item_showcase") as CanvasLayer
	var s3_dlg := s3.get("_dialogue_box") as CanvasLayer
	assert_true(s3_lu.visible)
	assert_eq(str(s3.get("_active_modal")), "level_up")

	s3.call("_on_s3_beam_collected")
	await step_process_frames(2)
	assert_false(s3_sc.visible, "S3 ItemAcquireShowcase must queue while LevelUpModal is open")
	assert_true(s3_lu.visible)
	assert_eq(str(s3.get("_active_modal")), "level_up")
	assert_true(get_tree().paused)

	pass_samsung_quiz_if_active(s3)
	await step_process_frames(1)
	if s3_lu.visible:
		InputSim.tap_action_event(get_tree(), "choose_1")
		await step_process_frames(2)
	assert_false(s3_lu.visible)
	assert_true(s3_sc.visible, "Queued S3 showcase must flush immediately after LevelUpModal closes")
	assert_eq(str(s3.get("_active_modal")), "item_showcase")
	assert_true(get_tree().paused)

	await _dismiss_showcase_fast(s3)
	assert_true(s3_dlg.visible, "S3 showcase on_done must open dlg_s3_s_beam_unlock")
	assert_eq(str(s3.get("_active_modal")), "dialogue")
	assert_true(get_tree().paused)

	await _dismiss_dialogue_fast(s3)
	assert_eq(str(s3.get("_active_modal")), "")
	assert_false(get_tree().paused)

	s3.queue_free()
	_mounted_nodes.erase(s3)
	await step_process_frames(2)

	# 2) S4: DialogueBox open when S4GorillaHelmet collected -> queues showcase -> on_done plays dlg_s4_helmet_unlock
	_unlock_through("s4")
	var s4 := mount_scene(S4_SCENE) as S4SonTraCoastMission
	await step_process_frames(2)
	var s4_dlg := s4.get("_dialogue_box") as CanvasLayer
	var s4_sc := s4.get("_item_showcase") as CanvasLayer
	assert_true(s4_dlg.visible, "Intro dialogue must be open on S4 start")
	assert_eq(str(s4.get("_active_modal")), "dialogue")

	s4.call("_on_s4_helmet_collected")
	await step_process_frames(2)
	assert_false(s4_sc.visible, "S4 ItemAcquireShowcase must queue while DialogueBox is open")
	assert_true(s4_dlg.visible)
	assert_eq(str(s4.get("_active_modal")), "dialogue")
	assert_true(get_tree().paused)

	await _dismiss_dialogue_fast(s4)
	assert_true(s4_sc.visible, "Queued S4 showcase must open after intro DialogueBox finishes")
	assert_eq(str(s4.get("_active_modal")), "item_showcase")
	assert_true(get_tree().paused)

	await _dismiss_showcase_fast(s4)
	assert_true(s4_dlg.visible, "S4 showcase on_done must open dlg_s4_helmet_unlock")
	assert_eq(str(s4.get("_active_modal")), "dialogue")
	assert_true(get_tree().paused)

	await _dismiss_dialogue_fast(s4)
	assert_eq(str(s4.get("_active_modal")), "")
	assert_false(get_tree().paused)

	s4.queue_free()
	_mounted_nodes.erase(s4)
	await step_process_frames(2)

	# 3) S5: PauseMenu open when S5Ip67Armor collected (on_done = Callable()) -> queues showcase -> closes cleanly
	_unlock_through("s5")
	var s5 := mount_scene(S5_SCENE) as S5DragonBridgeMission
	await step_process_frames(2)
	await _dismiss_dialogue_fast(s5)

	s5.call("_open_pause_menu")
	await step_process_frames(2)
	var s5_pause := s5.get("_pause_menu") as CanvasLayer
	var s5_sc := s5.get("_item_showcase") as CanvasLayer
	assert_true(s5_pause.visible)
	assert_eq(str(s5.get("_active_modal")), "pause")

	s5.call("_on_s5_armor_collected")
	await step_process_frames(2)
	assert_false(s5_sc.visible, "S5 ItemAcquireShowcase must queue while PauseMenu is open")
	assert_true(s5_pause.visible)
	assert_true(get_tree().paused)

	s5.call("_close_pause_menu")
	await step_process_frames(2)
	assert_false(s5_pause.visible)
	assert_true(s5_sc.visible, "Queued S5 showcase must flush when PauseMenu closes")
	assert_eq(str(s5.get("_active_modal")), "item_showcase")
	assert_true(get_tree().paused)

	await _dismiss_showcase_fast(s5)
	assert_false(s5_sc.visible)
	assert_eq(str(s5.get("_active_modal")), "")
	assert_false(get_tree().paused)

	s5.queue_free()
	_mounted_nodes.erase(s5)
	await step_process_frames(2)

	# 4) S2: LevelUpModal open with extra pending level-up -> S2SlimGreaves collected -> showcase -> next LevelUpModal keeps paused=true
	CampaignProgress.new_campaign()
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "t5_s2_s1")
	CampaignProgress.complete_mission("s1")
	var s2 := mount_scene(S2_SCENE) as S2RdCenterMission
	await step_process_frames(2)

	s2.call("_on_xp_collected", 200)
	await step_process_frames(2)
	var s2_lu := s2.get("_level_up_modal") as CanvasLayer
	var s2_sc := s2.get("_item_showcase") as CanvasLayer
	assert_true(s2_lu.visible)
	assert_gt(int(s2.get("_pending_level_ups")), 0, "Expected at least 1 extra queued level up")

	s2.call("_on_greaves_collected")
	await step_process_frames(2)
	assert_false(s2_sc.visible, "S2 showcase must queue behind LevelUpModal")
	assert_true(s2_lu.visible)

	pass_samsung_quiz_if_active(s2)
	await step_process_frames(1)
	if s2_lu.visible:
		InputSim.tap_action_event(get_tree(), "choose_1")
		await step_process_frames(2)
	assert_true(s2_sc.visible, "S2 showcase must appear before remaining level-up modal")
	assert_false(s2_lu.visible)
	assert_true(get_tree().paused)

	await _dismiss_showcase_fast(s2)
	assert_true(s2_lu.visible, "Remaining pending LevelUpModal must open after S2 showcase dismisses")
	assert_eq(str(s2.get("_active_modal")), "level_up")
	assert_true(get_tree().paused, "Tree must remain paused while second LevelUpModal is open")

	# Verify _open_result_screen clears any queued showcase cleanly on defeat
	s2.call("_on_sam_died")
	await step_process_frames(2)
	var s2_res := s2.get("_result_screen") as CanvasLayer
	assert_true(s2_res.visible)
	assert_eq((s2.get("_pending_showcases") as Array).size(), 0)


# ==============================================================================
# Gap 3: S3 & S4 Negative Survival Without Pickup
# ==============================================================================

func test_t5_03_s3_and_s4_negative_survival_without_pickup_and_late_collect() -> void:
	# --- S3 ---
	_unlock_through("s3")
	var s3 := mount_scene(S3_SCENE) as S3DanangBeachMission
	await step_process_frames(2)
	await _dismiss_dialogue_fast(s3)

	s3.sam.global_position = Vector2.ZERO
	s3.run_state.elapsed_time = s3.mission_data.duration_sec + 2.0
	await step_physics_frames(5)

	assert_false(CampaignProgress.is_mission_completed("s3"), "S3 must NOT complete past duration_sec without S3BeamPickup")
	assert_false(CampaignProgress.is_mission_unlocked("s4"), "S4 must NOT unlock without S3BeamPickup")
	var s3_res := s3.get("_result_screen") as CanvasLayer
	assert_false(s3_res.visible)

	var beam_pickup := find_node_by_scene_fragment(s3, "s3_beam_pickup") as S3BeamPickup
	assert_not_null(beam_pickup, "S3BeamPickup must spawn if duration_sec reached first")
	beam_pickup.global_position = s3.sam.global_position
	await step_physics_frames(4)

	var s3_sc := s3.get("_item_showcase") as CanvasLayer
	var s3_dlg := s3.get("_dialogue_box") as CanvasLayer
	assert_true(s3_sc.visible, "Late S3 pickup must still show ItemAcquireShowcase before ResultScreen")
	assert_false(s3_res.visible, "ResultScreen must NOT overlap ItemAcquireShowcase")

	await _dismiss_showcase_fast(s3)
	assert_true(s3_dlg.visible, "dlg_s3_s_beam_unlock must play before ResultScreen")
	assert_false(s3_res.visible, "ResultScreen must NOT overlap unlock dialogue")

	await _dismiss_dialogue_fast(s3)
	await step_physics_frames(3)
	assert_true(CampaignProgress.is_mission_completed("s3"))
	assert_true(CampaignProgress.is_mission_unlocked("s4"))
	assert_true(s3_res.visible, "ResultScreen must show after late pickup showcase + dialogue finish")

	s3.queue_free()
	_mounted_nodes.erase(s3)
	await step_process_frames(2)

	# --- S4 ---
	_unlock_through("s4")
	var s4 := mount_scene(S4_SCENE) as S4SonTraCoastMission
	await step_process_frames(2)
	await _dismiss_dialogue_fast(s4)

	s4.sam.global_position = Vector2.ZERO
	s4.run_state.elapsed_time = s4.mission_data.duration_sec + 2.0
	await step_physics_frames(5)

	assert_false(CampaignProgress.is_mission_completed("s4"), "S4 must NOT complete past duration_sec without S4GorillaHelmet")
	assert_false(CampaignProgress.is_mission_unlocked("s5"), "S5 must NOT unlock without S4GorillaHelmet")
	var s4_res := s4.get("_result_screen") as CanvasLayer
	assert_false(s4_res.visible)

	var helmet_pickup := find_node_by_scene_fragment(s4, "s4_gorilla_helmet") as S4GorillaHelmet
	assert_not_null(helmet_pickup)
	helmet_pickup.global_position = s4.sam.global_position
	await step_physics_frames(4)

	var s4_sc := s4.get("_item_showcase") as CanvasLayer
	var s4_dlg := s4.get("_dialogue_box") as CanvasLayer
	assert_true(s4_sc.visible, "Late S4 pickup must show ItemAcquireShowcase before ResultScreen")
	assert_false(s4_res.visible)

	await _dismiss_showcase_fast(s4)
	assert_true(s4_dlg.visible, "dlg_s4_helmet_unlock must play before ResultScreen")
	assert_false(s4_res.visible)

	await _dismiss_dialogue_fast(s4)
	await step_physics_frames(3)
	assert_true(CampaignProgress.is_mission_completed("s4"))
	assert_true(CampaignProgress.is_mission_unlocked("s5"))
	assert_true(s4_res.visible)


# ==============================================================================
# Gap 4: SBeamWeapon Adversarial Combat
# ==============================================================================

func test_t5_04_s_beam_dist_zero_post_death_cancel_max_arc_and_spatial_grid_boss() -> void:
	_unlock_through("s4") # perm_s3_s_beam unlocked
	var rs := RunState.new()
	rs.reset_for_mission("s3", 504)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.global_position = Vector2.ZERO
	sam.setup(rs, Vector2(1216.0, 576.0))
	sam.crowbar_weapon.attacks_enabled = false
	var s_beam: SBeamWeapon = sam.s_beam_weapon
	assert_not_null(s_beam)
	assert_true(s_beam.attacks_enabled)

	# 1. dist == 0.0 enemy at Sam's exact position
	var crab := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	crab.global_position = Vector2.ZERO
	crab.setup(CampaignCatalog.get_enemy("enemy_danang_crab"), sam)
	s_beam.call("_execute_sweep", Vector2.RIGHT, rs.get_computed_stats())
	assert_true(is_finite(crab.global_position.x) and is_finite(crab.global_position.y))
	assert_false(is_nan(rs.damage_dealt))
	assert_gt(rs.damage_dealt, 0.0)

	# 2. Sam death mid-extra_strikes timer -> 0 post-death sweeps
	var dummy_target := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	dummy_target.global_position = Vector2(60.0, 0.0)
	dummy_target.setup(CampaignCatalog.get_enemy("enemy_danang_golem"), sam)

	rs.temp_modifiers["extra_strikes"] = 3
	sam.invalidate_stats_cache()
	watch_signals(s_beam)
	s_beam.call("_perform_attack_cycle", sam.call("_get_stats"))
	var sweeps_at_death: int = get_signal_emit_count(s_beam, "attack_started")
	assert_eq(sweeps_at_death, 1, "Initial sweep should emit once synchronously")

	sam.take_damage(99999.0)
	assert_true(sam.is_dead)
	await step_physics_frames(32)
	assert_eq(get_signal_emit_count(s_beam, "attack_started"), sweeps_at_death, "Sam death must prevent all queued extra_strikes sweeps")
	clear_signal_watcher()

	# 3. Revive fresh Sam + maxed upg_s_beam_surge (4) + upg_s_beam_arc (4) -> arc >= 240° crescent path
	sam.queue_free()
	_mounted_nodes.erase(sam)
	await step_process_frames(2)

	var rs2 := RunState.new()
	rs2.reset_for_mission("s4", 505)
	for _i: int in range(4):
		rs2.apply_run_upgrade("upg_s_beam_surge")
		rs2.apply_run_upgrade("upg_s_beam_arc")
	var maxed_stats: Dictionary = rs2.get_computed_stats()
	assert_almost_eq(float(maxed_stats["s_beam_arc_bonus_deg"]), 120.0, 0.01)
	# Base arc_deg (135) + 120 = 255 deg (>= 240 deg procedural crescent path)
	var sam2 := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam2.global_position = Vector2.ZERO
	sam2.setup(rs2, Vector2(1216.0, 576.0))
	sam2.crowbar_weapon.attacks_enabled = false
	var sb2: SBeamWeapon = sam2.s_beam_weapon

	# Enemy at 120 deg (behind/side, inside 255 deg half-arc 127.5 deg)
	var rear_golem := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	rear_golem.global_position = Vector2.RIGHT.rotated(deg_to_rad(120.0)) * 90.0
	rear_golem.setup(CampaignCatalog.get_enemy("enemy_danang_golem"), sam2)
	var rear_hp_before: float = rear_golem.hp

	sb2.call("_execute_sweep", Vector2.RIGHT, maxed_stats)
	assert_lt(rear_golem.hp, rear_hp_before, "Maxed upg_s_beam_arc (255 deg) must hit target at 120 deg")
	var found_poly: bool = false
	var found_line: bool = false
	for child: Node in sb2.get_children():
		for sub: Node in child.get_children():
			if sub is Polygon2D:
				found_poly = true
			elif sub is Line2D:
				found_line = true
	assert_true(found_poly and found_line, "arc >= 240 deg must construct procedural Polygon2D + Line2D crescent visual")

	# 4. Simultaneous CrowbarWeapon + SBeamWeapon vs DragonBridgeBoss via SpatialGrid
	var grid := SpatialGrid.new(96.0)
	var boss := mount_scene("res://actors/bosses/dragon_bridge_boss.tscn") as DragonBridgeBoss
	boss.global_position = Vector2(72.0, 0.0)
	boss.setup(sam2, self, Vector2(1216.0, 576.0))
	grid.insert(boss, boss.global_position)
	sam2.set_enemy_grid(grid)
	sam2.crowbar_weapon.attacks_enabled = true
	sb2.attacks_enabled = true

	var boss_hp_before: float = boss.hp
	watch_signals(sam2.crowbar_weapon)
	watch_signals(sb2)
	sam2.crowbar_weapon.call("_execute_sweep", Vector2.RIGHT, maxed_stats)
	sb2.call("_execute_sweep", Vector2.RIGHT, maxed_stats)
	assert_signal_emit_count(sam2.crowbar_weapon, "hit_landed", 1)
	assert_signal_emit_count(sb2, "hit_landed", 1)
	assert_lt(boss.hp, boss_hp_before - 50.0, "Both CrowbarWeapon and SBeamWeapon must damage DragonBridgeBoss via SpatialGrid")


# ==============================================================================
# Gap 5: DragonBridgeBoss & DragonFireWave Adversarial Combat
# ==============================================================================

func test_t5_05_dragon_boss_phases_enrage_mid_action_defeat_wave_collision_and_small_arena() -> void:
	_unlock_through("s5")
	var rs := RunState.new()
	rs.reset_for_mission("s5", 506)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.global_position = Vector2(-110.0, 0.0)
	sam.setup(rs, Vector2(1216.0, 576.0))
	sam.set_attacks_enabled(false)

	var boss := mount_scene("res://actors/bosses/dragon_bridge_boss.tscn") as DragonBridgeBoss
	boss.global_position = Vector2.ZERO
	boss.setup(sam, self, Vector2(1216.0, 576.0))

	# 1. Cycle through all 8 CombatPhase states
	var observed_phases: Dictionary = {}
	for _frame: int in range(520):
		observed_phases[boss.get_combat_phase()] = true
		# Keep Sam alive and near enough for claw slot 0
		rs.hp = rs.max_hp
		sam.global_position = boss.global_position + Vector2(-100.0, 0.0)
		await step_physics_frames(1)
		if observed_phases.size() >= 8:
			break
	for phase_val: int in [
		DragonBridgeBoss.CombatPhase.CHASE,
		DragonBridgeBoss.CombatPhase.TELEGRAPH_CLAW,
		DragonBridgeBoss.CombatPhase.CLAW_STRIKE,
		DragonBridgeBoss.CombatPhase.TELEGRAPH_SLAM,
		DragonBridgeBoss.CombatPhase.LEAP_AIR,
		DragonBridgeBoss.CombatPhase.TELEGRAPH_FIRE_BREATH,
		DragonBridgeBoss.CombatPhase.FIRE_BREATH,
		DragonBridgeBoss.CombatPhase.RECOVER
	]:
		assert_true(observed_phases.has(phase_val), "Missing DragonBridgeBoss CombatPhase %d" % phase_val)

	# 2. Enraged (< 50% HP) radial ember burst on slam + 5-wave fire breath
	boss.take_damage(boss.max_hp * 0.55)
	assert_true(boss.is_enraged())
	for h: Node in get_tree().get_nodes_in_group("combat_hazards"):
		if is_instance_valid(h):
			h.queue_free()
	await step_process_frames(2)

	boss.call("_perform_slam_impact")
	await step_process_frames(1)
	assert_eq(get_tree().get_nodes_in_group("enemy_projectiles").size(), 4, "Enraged slam must emit 4 radial ember DragonFireWaves")

	# Clear and verify enraged 5-wave breath
	for h: Node in get_tree().get_nodes_in_group("combat_hazards"):
		if is_instance_valid(h):
			h.queue_free()
	await step_process_frames(2)
	boss.call("_fire_dragon_breath_fan", Vector2.LEFT)
	await step_process_frames(1)
	assert_eq(get_tree().get_nodes_in_group("enemy_projectiles").size(), 5, "Enraged fire breath must emit 5 DragonFireWaves")

	for h: Node in get_tree().get_nodes_in_group("combat_hazards"):
		if is_instance_valid(h):
			h.queue_free()
	await step_process_frames(2)

	# 3. Boss defeat mid-LEAP_AIR (single defeated emit, collision/airborne cleanup)
	boss.call("_start_leap_slam")
	boss.set("_phase", DragonBridgeBoss.CombatPhase.LEAP_AIR)
	boss.call("_set_collision_airborne", true)
	watch_signals(boss)
	var killed_1: bool = boss.take_damage(99999.0)
	var killed_2: bool = boss.take_damage(99999.0)
	assert_true(killed_1)
	assert_false(killed_2)
	assert_signal_emit_count(boss, "defeated", 1)
	assert_false(boss.is_alive())
	assert_eq(boss.collision_layer, 0)
	assert_eq(boss.collision_mask, 0)
	assert_false(boss.is_in_group("enemies"))

	# 4. Boss defeat mid-TELEGRAPH_FIRE_BREATH (zero post-death hazards spawned)
	var boss2 := mount_scene("res://actors/bosses/dragon_bridge_boss.tscn") as DragonBridgeBoss
	boss2.global_position = Vector2(200.0, 0.0)
	boss2.setup(sam, self, Vector2(1216.0, 576.0))
	boss2.call("_start_fire_breath", Vector2.LEFT)
	boss2.set("_phase_timer", 0.05)
	watch_signals(boss2)
	assert_true(boss2.take_damage(99999.0))
	assert_signal_emit_count(boss2, "defeated", 1)
	await step_physics_frames(10)
	assert_true(get_tree().get_nodes_in_group("enemy_projectiles").is_empty(), "Defeated boss mid-telegraph must spawn 0 fire waves")

	# 5. Small-arena _start_leap_slam() clamping (no inverted clampf bounds)
	var small_boss := mount_scene("res://actors/bosses/dragon_bridge_boss.tscn") as DragonBridgeBoss
	small_boss.global_position = Vector2.ZERO
	small_boss.setup(sam, self, Vector2(40.0, 40.0))
	small_boss.call("_start_leap_slam")
	var lt: Vector2 = small_boss.get("_leap_target_pos") as Vector2
	assert_true(is_finite(lt.x) and is_finite(lt.y))
	assert_gte(lt.x, -64.0)
	assert_lte(lt.x, 64.0)
	assert_gte(lt.y, -64.0)
	assert_lte(lt.y, 64.0)

	# 6. DragonFireWave collision with StaticBody2D, TileMapLayer, and SamPlayer armor mitigation
	var wave_scene := load("res://actors/bosses/dragon_fire_wave.tscn") as PackedScene
	var static_wall := StaticBody2D.new()
	static_wall.collision_layer = 1
	static_wall.collision_mask = 0
	var wall_shape := CollisionShape2D.new()
	var wall_rect := RectangleShape2D.new()
	wall_rect.size = Vector2(64.0, 128.0)
	wall_shape.shape = wall_rect
	static_wall.add_child(wall_shape)
	static_wall.global_position = Vector2(560.0, 0.0)
	mount_node(static_wall)

	var wave_wall := wave_scene.instantiate() as DragonFireWave
	mount_node(wave_wall)
	wave_wall.setup(Vector2(500.0, 0.0), Vector2.RIGHT, 16.0, 350.0)
	await step_physics_frames(20)
	assert_false(is_instance_valid(wave_wall), "DragonFireWave must free on StaticBody2D impact")

	var tml := TileMapLayer.new()
	var ts := TileSet.new()
	ts.tile_size = Vector2i(64, 64)
	ts.add_physics_layer(0)
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)
	var atlas := TileSetAtlasSource.new()
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	atlas.texture = ImageTexture.create_from_image(img)
	atlas.texture_region_size = Vector2i(64, 64)
	ts.add_source(atlas, 0)
	atlas.create_tile(Vector2i(0, 0))
	var td := atlas.get_tile_data(Vector2i(0, 0), 0)
	td.add_collision_polygon(0)
	td.set_collision_polygon_points(0, 0, PackedVector2Array([
		Vector2(-32, -32), Vector2(32, -32), Vector2(32, 32), Vector2(-32, 32)
	]))
	tml.tile_set = ts
	tml.set_cell(Vector2i(0, 0), 0, Vector2i(0, 0))
	tml.global_position = Vector2(960.0, 0.0)
	mount_node(tml)

	var wave_tml := wave_scene.instantiate() as DragonFireWave
	mount_node(wave_tml)
	wave_tml.setup(Vector2(900.0, 0.0), Vector2.RIGHT, 16.0, 350.0)
	await step_physics_frames(20)
	assert_false(is_instance_valid(wave_tml), "DragonFireWave must free on TileMapLayer impact")

	# SamPlayer armor mitigation (perm_s4_gorilla_glass + perm_s5_ip67 => armor = 2.0)
	CampaignProgress.claim_permanent_upgrade("perm_s5_ip67", "t5_wave_s5")
	rs.sync_permanent_upgrades()
	sam.invalidate_stats_cache()
	sam.set("_invuln_timer", 0.0)
	sam.global_position = Vector2(-600.0, 0.0)
	var hp_before: float = rs.hp
	var wave_sam := wave_scene.instantiate() as DragonFireWave
	mount_node(wave_sam)
	wave_sam.setup(Vector2(-630.0, 0.0), Vector2.RIGHT, 16.0, 350.0)
	await step_physics_frames(12)
	assert_false(is_instance_valid(wave_sam), "DragonFireWave must free on hitting SamPlayer")
	assert_almost_eq(hp_before - rs.hp, 14.0, 0.01, "Armor=2.0 must mitigate 16.0 fire wave damage down to 14.0")


# ==============================================================================
# Gap 6: S5 Han River Camera/Spawn Containment & ResultScreen Flow
# ==============================================================================

func test_t5_06_s5_spawn_containment_zoom_out_and_result_screen_transitions() -> void:
	_unlock_through("s5")
	var s5 := mount_scene(S5_SCENE) as S5DragonBridgeMission
	await step_process_frames(2)
	await _dismiss_dialogue_fast(s5)

	# Apply max camera_zoom_out = 0.35 -> camera.zoom = 0.65
	s5.run_state.temp_modifiers["camera_zoom_out"] = 0.35
	s5.sam.invalidate_stats_cache()
	s5.sam.call("_apply_camera_zoom")
	assert_almost_eq(s5.sam.camera.zoom.x, 0.65, 0.01)

	var half: Vector2 = s5.get("_arena_playable_half") as Vector2
	var obstacles: Array = s5.get("_obstacle_rects") as Array
	var test_positions: Array[Vector2] = [
		Vector2.ZERO,
		Vector2(-half.x + 80.0, -half.y + 80.0),
		Vector2(half.x - 80.0, -half.y + 80.0),
		Vector2(-half.x + 80.0, half.y - 80.0),
		Vector2(half.x - 80.0, half.y - 80.0)
	]

	for pos: Vector2 in test_positions:
		s5.sam.global_position = pos
		var vis_rect: Rect2 = s5.call("_get_visible_world_rect") as Rect2
		for _sample: int in range(12):
			var sp: Vector2 = s5.call("_find_safe_spawn_position") as Vector2
			assert_true(absf(sp.x) <= half.x, "Spawn %s must remain horizontally on bridge deck (|x| <= %s), never in Han River" % [str(sp), str(half.x)])
			assert_false(vis_rect.has_point(sp), "Spawn %s must stay outside visible camera rect %s at zoom=0.65" % [str(sp), str(vis_rect)])
			for obs: Rect2 in obstacles:
				assert_false(obs.has_point(sp), "Spawn %s must not land inside obstacle %s" % [str(sp), str(obs)])

	s5.queue_free()
	_mounted_nodes.erase(s5)
	await step_process_frames(2)

	# Verify S3/S4/S5 ResultScreen Retry & MissionSelect transitions
	for mid: String in ["s3", "s4", "s5"]:
		SceneRouter.start_mission(mid)
		await step_process_frames(3)
		var stage: Node = get_tree().current_scene
		assert_not_null(stage)
		await _dismiss_dialogue_fast(stage)
		stage.call("_open_result_screen", true, "")
		await step_process_frames(2)
		var res := stage.get("_result_screen") as CanvasLayer
		assert_true(res.visible)

		var retry_btn := res.get_node("%RetryButton") as Button
		retry_btn.emit_signal("pressed")
		await step_process_frames(3)
		assert_eq(SceneRouter.selected_mission_id, mid)

		var reloaded: Node = get_tree().current_scene
		assert_not_null(reloaded)
		assert_ne(reloaded, stage, "Retry from %s ResultScreen must mount a fresh mission instance" % mid)
		assert_eq(reloaded.scene_file_path, SceneRouter.MISSION_SCENES[mid])
		await _dismiss_dialogue_fast(reloaded)
		assert_false(get_tree().paused, "After dismissing %s intro dialogue post-retry, SceneTree must be unpaused" % mid)
		reloaded.call("_open_result_screen", true, "")
		await step_process_frames(2)
		var res2 := reloaded.get("_result_screen") as CanvasLayer
		var ms_btn := res2.get_node("%MissionSelectButton") as Button
		ms_btn.emit_signal("pressed")
		await step_process_frames(3)
		assert_false(get_tree().paused, "MissionSelect from %s ResultScreen must unpause SceneTree" % mid)
		assert_true(get_tree().current_scene.scene_file_path.ends_with("mission_select.tscn"))

	SceneRouter.selected_mission_id = "s1"


# ==============================================================================
# Gap 7: Whole-Project assets/ & .exe Hygiene
# ==============================================================================

func test_t5_07_assets_hygiene_no_orphans_no_unreferenced_and_zero_exe() -> void:
	var asset_files: Array[String] = []
	_collect_files_recursive("res://assets", asset_files, [])
	var project_files: Array[String] = []
	_collect_files_recursive("res://", project_files, ["addons", "builds", "tests"])
	var corpus: String = FileAccess.get_file_as_string("res://project.godot") + "\n"
	for pf: String in project_files:
		if pf.ends_with(".gd") or pf.ends_with(".tscn") or pf.ends_with(".tres") or pf.ends_with(".cfg") or pf.ends_with(".gdshader"):
			corpus += FileAccess.get_file_as_string(pf) + "\n"

	var legacy_dynamic_bgm: Array[String] = [
		"res://assets/audio/bgm_menu.wav",
		"res://assets/audio/bgm_combat_rd.wav",
		"res://assets/audio/bgm_boss_neo.wav"
	]
	var asset_count: int = 0
	for af: String in asset_files:
		if af.ends_with(".import"):
			var base_path: String = af.substr(0, af.length() - ".import".length())
			assert_true(FileAccess.file_exists(base_path), "Orphan .import detected: %s" % af)
			continue
		if af.ends_with("ASSET_MANIFEST.md") or af.ends_with("OFL-Inter-LICENSE.txt") or af.ends_with("Galmuri-LICENSE.txt"):
			continue
		asset_count += 1
		assert_true(FileAccess.file_exists(af + ".import"), "Missing .import for asset: %s" % af)
		assert_true(corpus.contains(af) or legacy_dynamic_bgm.has(af), "Unreferenced asset in res://assets/: %s" % af)
	assert_gt(asset_count, 0)

	var all_repo_files: Array[String] = []
	_collect_files_recursive("res://", all_repo_files, ["addons", "builds"])
	for f_path: String in all_repo_files:
		assert_false(f_path.to_lower().ends_with(".exe"), "Forbidden .exe in project tree: %s" % f_path)


# ==============================================================================
# Gap 8: Modal Cancellation on _open_result_screen() (Showcase & Quiz Countdown)
# ==============================================================================

func test_t5_08_result_screen_cancels_in_flight_showcase_and_quiz_countdown() -> void:
	# --- Part A: Evolved ItemAcquireShowcase cancelled on Sam death ---
	_unlock_through("s3")
	var s3 := mount_scene(S3_SCENE) as S3DanangBeachMission
	assert_not_null(s3)
	await step_process_frames(2)
	await _dismiss_dialogue_fast(s3)

	s3.call("_on_s3_beam_collected")
	await step_process_frames(2)
	var s3_sc := s3.get("_item_showcase") as CanvasLayer
	var s3_res := s3.get("_result_screen") as CanvasLayer
	assert_true(s3_sc.visible)
	assert_true(bool(s3_sc.call("is_active")))
	assert_false(bool(s3_sc.call("is_evolving")))

	watch_signals(s3_sc)
	s3.sam.set("_invuln_timer", 0.0)
	s3.sam.take_damage(99999.0)
	await step_process_frames(2)

	var s3_retry := s3_res.get_node("%RetryButton") as Button
	assert_true(s3_res.visible)
	assert_false(s3_sc.visible, "Evolved ItemAcquireShowcase must hide when ResultScreen opens")
	assert_false(bool(s3_sc.call("is_active")), "Evolved ItemAcquireShowcase must become inactive on cancel")
	assert_eq(get_signal_emit_count(s3_sc, "finished"), 0, "Silent cancel() must NOT emit finished")
	assert_eq(get_viewport().gui_get_focus_owner(), s3_retry, "ResultScreen RetryButton must hold focus initially")

	await get_tree().create_timer(1.1, true).timeout
	await step_process_frames(2)
	var s3_info_panel := s3_sc.get_node("Root/InfoPanel") as Control
	assert_false(s3_sc.visible)
	assert_false(bool(s3_sc.call("is_active")))
	assert_false(bool(s3_sc.call("is_evolving")), "Evolved showcase must NOT enter evolving state after 1.1s")
	assert_false(s3_info_panel.visible)
	assert_eq(get_signal_emit_count(s3_sc, "finished"), 0)
	assert_eq(get_viewport().gui_get_focus_owner(), s3_retry, "RetryButton must retain focus after 1.1s")
	clear_signal_watcher()

	s3.queue_free()
	_mounted_nodes.erase(s3)
	await step_process_frames(2)

	# --- Part B: Non-evolved ItemAcquireShowcase cancelled on Sam death ---
	CampaignProgress.new_campaign()
	var s1 := mount_s1_active_combat()
	assert_not_null(s1)
	await step_process_frames(2)

	s1.show_item_acquire_showcase(
		Vector2.ZERO,
		"res://assets/sprites/item_crowbar_pickup.png",
		"VŨ KHÍ CHÍNH — R&D CENTER",
		"Xà Beng bảo trì",
		"Vũ khí cận chiến tự động.",
		Color(0.988, 0.855, 0.42, 1.0),
		Callable(),
		""
	)
	await step_process_frames(2)
	var s1_sc := s1.get("_item_showcase") as CanvasLayer
	var s1_res := s1.get("_result_screen") as CanvasLayer
	assert_true(s1_sc.visible)
	assert_true(bool(s1_sc.call("is_active")))

	watch_signals(s1_sc)
	s1.sam.set("_invuln_timer", 0.0)
	s1.sam.take_damage(99999.0)
	await step_process_frames(2)

	var s1_retry := s1_res.get_node("%RetryButton") as Button
	assert_true(s1_res.visible)
	assert_false(s1_sc.visible)
	assert_false(bool(s1_sc.call("is_active")))
	assert_eq(get_viewport().gui_get_focus_owner(), s1_retry)

	await get_tree().create_timer(1.1, true).timeout
	await step_process_frames(2)
	var s1_info_panel := s1_sc.get_node("Root/InfoPanel") as Control
	assert_false(s1_sc.visible)
	assert_false(bool(s1_sc.call("is_active")))
	assert_false(s1_info_panel.visible, "Non-evolved InfoPanel must NOT reveal after ResultScreen")
	assert_eq(get_signal_emit_count(s1_sc, "finished"), 0)
	assert_eq(get_viewport().gui_get_focus_owner(), s1_retry, "RetryButton must retain focus over cancelled non-evolved showcase")
	clear_signal_watcher()

	s1.queue_free()
	_mounted_nodes.erase(s1)
	await step_process_frames(2)

	# --- Part C: LevelUpModal quiz countdown cancelled on Sam death ---
	_unlock_through("s3")
	var s3_quiz := mount_scene(S3_SCENE) as S3DanangBeachMission
	assert_not_null(s3_quiz)
	await step_process_frames(2)
	await _dismiss_dialogue_fast(s3_quiz)

	s3_quiz.call("_on_xp_collected", s3_quiz.run_state.xp_to_next)
	await step_process_frames(2)
	var lu := s3_quiz.get("_level_up_modal") as CanvasLayer
	var res_q := s3_quiz.get("_result_screen") as CanvasLayer
	assert_true(lu.visible)
	assert_true(bool(lu.call("is_in_quiz_phase")), "Expected LevelUpModal to open in quiz phase")

	var q := lu.get("_current_question") as QuizQuestionData
	assert_not_null(q)
	lu.call("answer_quiz", q.correct_index)
	assert_true(lu.is_processing(), "Quiz post-answer countdown should be processing before death")

	watch_signals(lu)
	s3_quiz.sam.set("_invuln_timer", 0.0)
	s3_quiz.sam.take_damage(99999.0)
	await step_process_frames(2)

	var retry_q := res_q.get_node("%RetryButton") as Button
	assert_true(res_q.visible)
	assert_false(lu.visible)
	assert_false(lu.is_processing(), "Cancelled LevelUpModal must stop _process countdown immediately")
	assert_eq(get_viewport().gui_get_focus_owner(), retry_q)

	await get_tree().create_timer(1.1, true).timeout
	await step_process_frames(2)
	var upgrade_view := lu.get_node("%UpgradeView") as Control
	assert_false(lu.visible)
	assert_false(upgrade_view.visible, "Cancelled LevelUpModal must NOT transition to UpgradeView after 1.1s")
	assert_false(lu.is_processing())
	assert_eq(get_signal_emit_count(lu, "upgrade_skipped"), 0, "Silent cancel() must NOT emit upgrade_skipped")
	assert_eq(get_signal_emit_count(lu, "upgrade_selected"), 0, "Silent cancel() must NOT emit upgrade_selected")
	assert_eq(get_viewport().gui_get_focus_owner(), retry_q, "RetryButton must retain GUI focus after 1.1s")


# ==============================================================================
# Gap 9: S5Ip67Armor Collected During Victory Dialogue Shows Showcase First
# ==============================================================================

func test_t5_09_s5_armor_collected_during_victory_dialogue_shows_showcase_before_result() -> void:
	_unlock_through("s5")
	var s5 := mount_scene(S5_SCENE) as S5DragonBridgeMission
	assert_not_null(s5)
	await step_process_frames(2)
	await _dismiss_dialogue_fast(s5)

	var boss: DragonBridgeBoss = s5.spawn_dragon_boss()
	assert_not_null(boss)
	await step_process_frames(2)
	await _dismiss_dialogue_fast(s5)

	var armor_pickup := find_node_by_scene_fragment(s5, "s5_ip67_armor") as S5Ip67Armor
	assert_not_null(armor_pickup)

	# Defeat boss while armor is still uncollected -> opens dlg_s5_dragon_bridge_victory
	boss.take_damage(999999.0, Vector2.ZERO)
	await step_process_frames(3)
	var s5_dlg := s5.get("_dialogue_box") as CanvasLayer
	var s5_sc := s5.get("_item_showcase") as CanvasLayer
	var s5_res := s5.get("_result_screen") as CanvasLayer
	assert_true(s5_dlg.visible, "Victory dialogue must open upon DragonBridgeBoss defeat")
	assert_eq(str(s5.get("_active_modal")), "dialogue")
	assert_false(s5_res.visible)

	# Collect S5Ip67Armor WHILE dlg_s5_dragon_bridge_victory is open
	armor_pickup.call("_on_body_entered", s5.sam)
	await step_process_frames(2)
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s5_ip67"))
	assert_true(bool(s5.get("_armor_collected")))
	assert_false(s5_sc.visible, "Showcase must queue while dlg_s5_dragon_bridge_victory is active")
	assert_eq((s5.get("_pending_showcases") as Array).size(), 1)
	assert_false(s5_res.visible)

	# Finish victory dialogue -> queued Galaxy S5 -> Giáp thân (IP67) showcase MUST display first!
	await _dismiss_dialogue_fast(s5)
	assert_true(s5_sc.visible, "Queued S5 armor showcase must display before ResultScreen after victory dialogue finishes")
	assert_eq(str(s5.get("_active_modal")), "item_showcase")
	var sc_title := s5_sc.get_node("Root/InfoPanel/InfoVBox/TitleLabel") as Label
	assert_true(sc_title.text.contains("Galaxy S5"), "Showcase title must describe Galaxy S5 -> Giáp thân (IP67)")
	assert_false(s5_res.visible, "ResultScreen must wait until queued S5 showcase closes")
	assert_false(CampaignProgress.is_mission_completed("s5"), "S5 must NOT complete while showcase is still open")
	assert_false(CampaignProgress.is_mission_unlocked("s6"), "S6 must NOT unlock while showcase is still open")

	# Dismiss showcase -> S5 completes & ResultScreen opens
	await _dismiss_showcase_fast(s5)
	await step_physics_frames(4)
	assert_false(s5_sc.visible)
	assert_true(CampaignProgress.is_mission_completed("s5"))
	assert_true(CampaignProgress.is_mission_unlocked("s6"))
	assert_true(s5_res.visible, "ResultScreen must open after queued S5 armor showcase closes")
