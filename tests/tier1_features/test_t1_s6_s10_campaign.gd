extends TestBase

## Milestone M6 — Tier 1 Acceptance & Story Tests for S6–S10 Campaign:
## - S6: MekongFruitBoat + OldManBoatNpc + boat destroy lose condition + perm_s6_curved_display (360 deg + passive HP/range/armor)
## - S7: Tra Su giant tree + guardian swarm + perm_s7_dual_pixel (+12% atk spd, +15% move spd, +4% crit, +0.15s invuln)
## - S8: Thach Dong cave + NeoAlly + camera_zoom_out == 0.14 + Iphone8Boss
## - S9: Scrapyard + headless enemies + perm_s9_dual_aperture
## - S10: Component Market + FAlly rescue + perm_s10_powershare (hp_regen_flat == 1.2, armor_flat == 1.5)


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


func _unlock_through(stage_id: String, tag: String) -> void:
	var seq: Array[String] = CampaignCatalog.GENERATION_SEQUENCE
	var target_idx: int = seq.find(stage_id)
	for i: int in range(target_idx):
		var sid: String = seq[i]
		var gen: GenerationData = CampaignCatalog.get_generation(sid)
		if gen != null and not gen.permanent_upgrade_id.is_empty():
			CampaignProgress.claim_permanent_upgrade(gen.permanent_upgrade_id, "evt_%s_%s" % [tag, sid])
		CampaignProgress.complete_mission(sid, "normal")


func test_t1_s6_mekong_boat_360_passives_and_victory() -> void:
	_unlock_through("s6", "s6_win")
	assert_true(CampaignProgress.is_mission_unlocked("s6"))

	var s6 := mount_scene("res://missions/s6_mekong_floating_market.tscn") as S6MekongFloatingMarketMission
	assert_not_null(s6)
	await step_process_frames(2)

	assert_eq(AudioManager.get_current_bgm_id(), "combat_mekong")
	var dlg_box := s6.get("_dialogue_box") as CanvasLayer
	assert_true(dlg_box.visible, "S6 must open dlg_s6_mekong_intro on start")
	await _dismiss_dialogue_if_visible(s6)
	assert_false(get_tree().paused)

	# Verify MekongFruitBoat & OldManBoatNpc initialized cleanly
	var boat := s6.get("_boat_node") as MekongFruitBoat
	var old_man := s6.get("_old_man_npc") as OldManBoatNpc
	assert_not_null(boat, "S6 must instantiate MekongFruitBoat")
	assert_not_null(old_man, "S6 must instantiate OldManBoatNpc")
	assert_almost_eq(old_man.boat_max_hp, 250.0, 0.01)
	assert_almost_eq(old_man.boat_hp, 250.0, 0.01)

	# Verify boat HP HUD visibility
	var hud := s6.get("_hud") as CanvasLayer
	assert_not_null(hud)
	var boat_panel := hud.find_child("BoatHpPanel", true, false) as Control
	assert_not_null(boat_panel, "BoatHpPanel must exist on S6 HUD")
	assert_true(boat_panel.visible, "BoatHpPanel must be visible on S6 HUD")

	# Verify perm_s6_curved_display Data Contract before unlock
	var perm_s6 := CampaignCatalog.get_permanent_upgrade("perm_s6_curved_display")
	assert_not_null(perm_s6)
	assert_almost_eq(float(perm_s6.stat_modifiers.get("arc_deg_flat", 0.0)), 245.0, 0.01)
	assert_almost_eq(float(perm_s6.stat_modifiers.get("armor_flat", 0.0)), 2.0, 0.01)
	assert_almost_eq(float(perm_s6.stat_modifiers.get("max_hp_flat", 0.0)), 25.0, 0.01)
	assert_almost_eq(float(perm_s6.stat_modifiers.get("range_pct", 0.0)), 0.12, 0.001)
	assert_false(perm_s6.stat_modifiers.has("parry_unlocked"), "perm_s6_curved_display must not grant active parry")

	# Advance to river arrival -> boat docks, dlg_s6_boat_victory opens, Galaxy S6 pickup spawns
	s6.run_state.elapsed_time = s6.mission_data.duration_sec + 0.5
	await step_physics_frames(3)
	assert_true(dlg_box.visible, "dlg_s6_boat_victory must open when boat docks at east bank")
	await _dismiss_dialogue_if_visible(s6)

	var pickup := s6.get("_pickup_node") as GalaxySPickup
	assert_not_null(pickup, "Galaxy S6 pickup must spawn upon river arrival")

	pickup.global_position = s6.sam.global_position
	await step_physics_frames(4)

	assert_true(CampaignProgress.has_permanent_upgrade("perm_s6_curved_display"))
	var stats: Dictionary = s6.run_state.get_computed_stats()
	assert_almost_eq(float(stats.get("arc_bonus_deg", 0.0)), 245.0, 0.01)
	assert_gte(float(stats.get("armor", 0.0)), 2.0)
	assert_gte(float(stats.get("max_hp", 0.0)), 225.0)
	assert_gte(float(stats.get("range_multiplier", 1.0)), 1.12)
	assert_false(stats.has("parry_unlocked"), "StatCalculator must not expose parry_unlocked")

	# Verify 360 deg Crowbar & S-Beam sweep
	var crowbar_arc: float = minf(360.0, s6.sam.crowbar_weapon.weapon_data.arc_deg + float(stats["arc_bonus_deg"]))
	var sbeam_arc: float = minf(360.0, s6.sam.s_beam_weapon.weapon_data.arc_deg + float(stats["arc_bonus_deg"]))
	assert_almost_eq(crowbar_arc, 360.0, 0.01, "Crowbar sweep must become 360 deg with perm_s6_curved_display")
	assert_almost_eq(sbeam_arc, 360.0, 0.01, "S-Beam sweep must become 360 deg with perm_s6_curved_display")

	await _dismiss_showcase_if_visible(s6)
	await _dismiss_dialogue_if_visible(s6)

	assert_true(CampaignProgress.is_mission_completed("s6"))
	assert_true(CampaignProgress.is_mission_unlocked("s7"), "Completing S6 must unlock S7")


func test_t1_s6_boat_destroyed_lose_condition_and_no_active_parry() -> void:
	_unlock_through("s6", "s6_lose")
	var s6 := mount_scene("res://missions/s6_mekong_floating_market.tscn") as S6MekongFloatingMarketMission
	assert_not_null(s6)
	await step_process_frames(2)
	await _dismiss_dialogue_if_visible(s6)

	# Verify active Parry is completely removed even after perm_s6_curved_display is claimed
	CampaignProgress.claim_permanent_upgrade("perm_s6_curved_display", "evt_no_parry_test")
	s6.sam.invalidate_stats_cache()
	assert_false(s6.sam.has_method("trigger_parry"), "Sam must not expose active trigger_parry()")
	assert_false(s6.sam.has_signal("parry_triggered"), "Sam must not expose parry_triggered signal")
	var proj := preload("res://combat/projectiles/enemy_projectile.tscn").instantiate() as EnemyProjectile
	mount_node(proj)
	assert_false(proj.has_method("deflect_by_parry"), "EnemyProjectile must not expose deflect_by_parry()")
	await step_process_frames(2)

	# Destroy boat -> defeat result screen, s7 remains locked
	var old_man := s6.get("_old_man_npc") as OldManBoatNpc
	assert_not_null(old_man)
	old_man.take_boat_damage(999.0)
	await step_process_frames(2)

	assert_almost_eq(old_man.boat_hp, 0.0, 0.01)
	assert_true(bool(s6.get("_mission_ended")), "Boat destruction must end mission")
	var result_screen := s6.get("_result_screen") as CanvasLayer
	assert_true(result_screen.visible, "ResultScreen must appear when boat is destroyed")
	assert_false(CampaignProgress.is_mission_completed("s6"))
	assert_false(CampaignProgress.is_mission_unlocked("s7"))


func test_t1_s7_tra_su_guardian_swarm_and_dual_pixel_passives() -> void:
	_unlock_through("s7", "s7")
	assert_true(CampaignProgress.is_mission_unlocked("s7"))

	var s7 := mount_scene("res://missions/s7_tra_su_forest.tscn") as S7TraSuForestMission
	assert_not_null(s7)
	await step_process_frames(2)
	await _dismiss_dialogue_if_visible(s7)

	# Verify UnusualTreeLandmark & guardians trigger at 72% duration
	s7.run_state.elapsed_time = s7.mission_data.duration_sec * 0.72 + 0.5
	await step_physics_frames(3)
	assert_true(bool(s7.get("_guardians_spawned")), "Tree guardian swarm must spawn beneath giant tree")
	var guardians: Array = s7.get("_guardians")
	assert_gt(guardians.size(), 0)

	# Defeat all 3 tree guardian waves + Queen Bee mini-boss -> treasure chest spawns -> open chest -> S7 pickup + boots spawn
	for _wave_pass: int in range(6):
		s7.set("_tree_wave_timer", 0.0)
		await step_physics_frames(2)
		var cur_guardians: Array = s7.get("_guardians")
		for g: Variant in cur_guardians:
			if g is EnemyBase and is_instance_valid(g) and (g as EnemyBase).is_alive():
				(g as EnemyBase).take_damage(99999.0, Vector2.ZERO)
		await step_physics_frames(3)
		if s7.get("_chest_node") != null or s7.get("_pickup_node") != null:
			break

	if s7.get("_chest_node") != null:
		s7.call("_open_treasure_chest")
		await step_physics_frames(2)

	var pickup := s7.get("_pickup_node") as GalaxySPickup
	assert_not_null(pickup, "Opening S7 treasure chest must spawn S7 pickup")
	pickup.global_position = s7.sam.global_position
	await step_physics_frames(4)

	assert_true(CampaignProgress.has_permanent_upgrade("perm_s7_dual_pixel"))
	var perm_s7 := CampaignCatalog.get_permanent_upgrade("perm_s7_dual_pixel")
	assert_not_null(perm_s7)
	assert_almost_eq(float(perm_s7.stat_modifiers.get("attack_speed_pct", 0.0)), 0.12, 0.001)
	assert_almost_eq(float(perm_s7.stat_modifiers.get("move_speed_pct", 0.0)), 0.15, 0.001)
	assert_almost_eq(float(perm_s7.stat_modifiers.get("crit_chance_pct", 0.0)), 0.04, 0.001)
	assert_almost_eq(float(perm_s7.stat_modifiers.get("invuln_bonus_sec", 0.0)), 0.15, 0.001)
	assert_false(perm_s7.stat_modifiers.has("airdash_unlocked"), "perm_s7_dual_pixel must not grant active airdash")

	var stats: Dictionary = s7.run_state.get_computed_stats()
	assert_false(stats.has("airdash_unlocked"), "StatCalculator must not expose airdash_unlocked")
	assert_gte(float(stats.get("attack_speed", 1.0)), 1.12)
	assert_gte(float(stats.get("move_speed", 185.0)), 185.0 * 1.15 - 0.5)
	assert_gte(float(stats.get("crit_chance", 0.0)), 0.04)
	assert_gte(float(stats.get("invuln_bonus_sec", 0.0)), 0.15)
	assert_false(s7.sam.has_method("trigger_dash"), "Sam must not expose active trigger_dash()")
	assert_false(s7.sam.has_signal("dash_triggered"), "Sam must not expose dash_triggered signal")

	await _dismiss_showcase_if_visible(s7)

	var boots_pickup := s7.get("_boots_pickup_node") as GalaxySPickup
	if boots_pickup != null and is_instance_valid(boots_pickup):
		boots_pickup.global_position = s7.sam.global_position
		await step_physics_frames(4)
		await _dismiss_showcase_if_visible(s7)
		await step_process_frames(2)

	var dlg_box := s7.get("_dialogue_box") as CanvasLayer
	assert_true(dlg_box.visible, "S7 must trigger dlg_s7_kcc_warning after showcase")

	await _dismiss_dialogue_if_visible(s7)
	assert_true(CampaignProgress.is_mission_completed("s7"))
	assert_true(CampaignProgress.is_mission_unlocked("s8"))


func test_t1_s8_thach_dong_neo_ally_fov_zoom_and_iphone8_boss() -> void:
	_unlock_through("s8", "s8")
	var s8 := mount_scene("res://missions/s8_thach_dong_cave.tscn") as S8ThachDongCaveMission
	assert_not_null(s8)
	await step_process_frames(2)
	await _dismiss_dialogue_if_visible(s8)

	var neo_ally := s8.get("_neo_ally") as NeoAlly
	assert_not_null(neo_ally, "S8 must spawn NeoAlly alongside Sam")
	assert_almost_eq(s8.sam.camera.zoom.x, 1.0, 0.01, "Camera zoom starts at 1.0 before KCD FOV expansion")

	# Mid-stage FOV expansion at elapsed_time >= 45.0
	s8.run_state.elapsed_time = 46.0
	await step_physics_frames(3)
	assert_true(bool(s8.get("_fov_expanded")), "KCD FOV expansion must trigger at 45s")
	assert_almost_eq(float(s8.run_state.temp_modifiers.get("camera_zoom_out", 0.0)), 0.14, 0.001)
	assert_almost_eq(s8.sam.camera.zoom.x, 0.86, 0.01, "Camera zoom must expand out by 0.14 (zoom=0.86)")
	await _dismiss_dialogue_if_visible(s8)

	# Boss iPhone 8 at duration_sec
	s8.run_state.elapsed_time = s8.mission_data.duration_sec + 0.5
	await step_physics_frames(3)
	var boss := s8.get("_boss") as Iphone8Boss
	assert_not_null(boss, "S8 must spawn Iphone8Boss at duration_sec")
	await _dismiss_dialogue_if_visible(s8)

	boss.take_damage(999999.0, Vector2.ZERO)
	await step_physics_frames(3)
	var pickup := s8.get("_pickup_node") as GalaxySPickup
	assert_not_null(pickup, "Defeating Iphone8Boss must drop Galaxy S8 pickup")

	pickup.global_position = s8.sam.global_position
	await step_physics_frames(4)
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s8_infinity_display"))
	assert_almost_eq(float(s8.run_state.get_computed_stats().get("camera_zoom_out", 0.0)), 0.14, 0.001)

	await _dismiss_showcase_if_visible(s8)
	await _dismiss_dialogue_if_visible(s8)
	assert_true(CampaignProgress.is_mission_completed("s8"))
	assert_true(CampaignProgress.is_mission_unlocked("s9"))


func test_t1_s9_scrapyard_headless_enemies_and_dual_aperture() -> void:
	_unlock_through("s9", "s9")
	var s9 := mount_scene("res://missions/s9_scrapyard.tscn") as S9ScrapyardMission
	assert_not_null(s9)
	await step_process_frames(2)
	assert_eq(AudioManager.get_current_bgm_id(), "combat_market")
	await _dismiss_dialogue_if_visible(s9)

	# Verify headless scrapper catalog & EnemyBase setup
	var headless_data := CampaignCatalog.get_enemy("enemy_headless_scrapper")
	assert_not_null(headless_data)
	var headless_enemy := s9.spawn_pooled_enemy(headless_data, s9.sam.global_position + Vector2(220.0, 0.0))
	assert_not_null(headless_enemy)
	assert_true(headless_enemy.is_alive())

	# Trigger Scrapyard Crusher Elite at 78% duration
	s9.run_state.elapsed_time = s9.mission_data.duration_sec * 0.78 + 0.5
	await step_physics_frames(3)
	var crusher := s9.get("_crusher") as EnemyBase
	assert_not_null(crusher, "S9 must spawn Scrapyard Crusher Elite")
	assert_true(crusher.is_elite())

	crusher.take_damage(999999.0, Vector2.ZERO)
	await step_physics_frames(4)
	var pickup := s9.get("_pickup_node") as GalaxySPickup
	assert_not_null(pickup, "Defeating Scrapyard Crusher must spawn Galaxy S9 pickup")

	pickup.global_position = s9.sam.global_position
	await step_physics_frames(4)
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s9_dual_aperture"))
	var perm_s9 := CampaignCatalog.get_permanent_upgrade("perm_s9_dual_aperture")
	assert_almost_eq(float(perm_s9.stat_modifiers.get("attack_speed_pct", 0.0)), 0.12, 0.001)
	assert_almost_eq(float(perm_s9.stat_modifiers.get("armor_flat", 0.0)), 1.5, 0.01)

	await _dismiss_showcase_if_visible(s9)
	await _dismiss_dialogue_if_visible(s9)
	assert_true(CampaignProgress.is_mission_completed("s9"))
	assert_true(CampaignProgress.is_mission_unlocked("s10"))


func test_t1_s10_component_market_f_rescue_and_powershare() -> void:
	_unlock_through("s10", "s10")
	var s10 := mount_scene("res://missions/s10_component_market.tscn") as S10ComponentMarketMission
	assert_not_null(s10)
	await step_process_frames(2)
	await _dismiss_dialogue_if_visible(s10)

	var f_ally := s10.get("_f_ally") as FAlly
	assert_not_null(f_ally, "S10 must spawn cornered FAlly")
	assert_false(bool(f_ally.get("_combat_enabled")), "FAlly starts non-combat until rescued")

	# Move Sam close to FAlly to rescue her
	s10.sam.global_position = Vector2(0.0, -400.0)
	await step_physics_frames(3)
	assert_true(bool(s10.get("_f_rescued")), "Approaching F must trigger rescue")
	assert_true(bool(f_ally.get("_combat_enabled")), "Rescued FAlly must join combat immediately")
	await _dismiss_dialogue_if_visible(s10)

	# Advance to S10 pickup
	s10.run_state.elapsed_time = s10.mission_data.duration_sec + 0.5
	await step_physics_frames(3)
	var pickup := s10.get("_pickup_node") as GalaxySPickup
	assert_not_null(pickup, "S10 must spawn Galaxy S10 shop chest pickup")

	pickup.global_position = s10.sam.global_position
	await step_physics_frames(4)
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s10_powershare"))
	var perm_s10 := CampaignCatalog.get_permanent_upgrade("perm_s10_powershare")
	assert_almost_eq(float(perm_s10.stat_modifiers.get("hp_regen_flat", 0.0)), 1.2, 0.01)
	assert_almost_eq(float(perm_s10.stat_modifiers.get("armor_flat", 0.0)), 1.5, 0.01)
	assert_almost_eq(float(s10.run_state.get_computed_stats().get("hp_regen", 0.0)), 1.2 * CampaignScaler.get_player_hp_multiplier("s10"), 0.02)
	assert_eq(s10.sam.get_armor_tier(), "lv2_full", "perm_s10_powershare must complete full LV2 armor")

	await _dismiss_showcase_if_visible(s10)
	await _dismiss_dialogue_if_visible(s10)
	assert_true(CampaignProgress.is_mission_completed("s10"))
	assert_true(CampaignProgress.is_mission_unlocked("s20"), "Completing S10 must unlock S20 (never S11..S19)")
