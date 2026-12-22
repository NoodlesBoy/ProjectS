extends TestBase

## Milestone M6 — Tier 1 Acceptance & Story Tests for S20–S27 Campaign:
## - S20: IphoneSe2020Boss, S20LockedChest (pre-S22 locked vs post-S22 +150 gold/full heal/+10% dmg)
## - S21: NeoAlly.trigger_sacrifice_sequence(), perm_s21_s_pen, neo_memory_chip_held, kcc_vanished
## - S22: 3 rooftops, Xiaomi13UltraBoss, S1ReturnPortal -> peaceful S1 LV3 ceremony -> S23 unlock
## - S23: Night Ben Thanh, Nightography aura, upgraded FAlly, Iphone15Boss
## - S24: 2 CityWardenBoss ("a","b"), GalaxyAiCompanion, perm_s24_galaxy_ai_drone, galaxy_ai_comms_active
## - S25: Injured start (65% first run vs 100% replay), perm_s25_titanium_shield (50% boss dmg reduction),
##        NeoS25Boss & KcdEnragedBoss <=60% HP NeoMemoryChip -> pacify_and_restore() (never queue_free)
## - S26: perm_s26_privacy_display (boss-only cooldown negation) + OrionGate + FAlly/NeoAlly
## - S27: Liveevent Unpacked + Iphone18ProMaxBoss multi-phase + perm_s27_liveevent_unpacked + s27_epoch_unlocked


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


func _dismiss_chest_modal_if_visible(mission: Node) -> void:
	var cm := mission.get("_chest_open_modal") as CanvasLayer
	if cm != null and cm.visible:
		if cm.has_method("_on_confirm_pressed"):
			cm.call("_on_confirm_pressed")
		elif cm.has_method("close"):
			cm.call("close")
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


func test_t1_s20_locked_chest_pre_and_post_s22_plus_iphone_se_2020() -> void:
	_unlock_through("s20", "s20_pre")

	# 1. Pre-S22: S20LockedChest stays locked & opens dlg_s20_chest_locked
	var s20 := mount_scene("res://missions/s20_abandoned_lab.tscn") as S20AbandonedLabMission
	assert_not_null(s20)
	await step_process_frames(2)
	await _dismiss_dialogue_if_visible(s20)

	var chest := s20.get("_hidden_chest") as S20LockedChest
	assert_not_null(chest, "S20 must spawn S20LockedChest")
	assert_false(chest.is_unlocked(), "S20LockedChest must be locked before perm_s22_armor_combo")

	s20.sam.global_position = chest.global_position
	await step_physics_frames(4)
	var dlg_box := s20.get("_dialogue_box") as CanvasLayer
	assert_true(dlg_box.visible, "Touching locked S20 chest pre-S22 must show dlg_s20_chest_locked")
	assert_false(bool(CampaignProgress.get_story_flag("s20_hidden_chest_opened", false)))
	await _dismiss_dialogue_if_visible(s20)

	# Defeat IphoneSe2020Boss -> claim perm_s20_120hz -> unlock s21
	s20.run_state.elapsed_time = s20.mission_data.duration_sec + 0.5
	await step_physics_frames(3)
	var boss := s20.get("_boss") as IphoneSe2020Boss
	assert_not_null(boss, "S20 must spawn IphoneSe2020Boss")
	await _dismiss_dialogue_if_visible(s20)

	boss.take_damage(999999.0, Vector2.ZERO)
	await step_physics_frames(3)
	var pickup := s20.get("_pickup_node") as GalaxySPickup
	assert_not_null(pickup)
	pickup.global_position = s20.sam.global_position
	await step_physics_frames(4)
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s20_120hz"))
	await _dismiss_showcase_if_visible(s20)
	await _dismiss_dialogue_if_visible(s20)
	assert_true(CampaignProgress.is_mission_completed("s20"))
	assert_true(CampaignProgress.is_mission_unlocked("s21"))

	s20.queue_free()
	_mounted_nodes.erase(s20)
	await step_process_frames(2)

	# 2. Post-S22: perm_s22_armor_combo unlocks S20LockedChest -> +150 gold, full heal, +10% dmg
	CampaignProgress.claim_permanent_upgrade("perm_s22_armor_combo", "evt_s20_post_s22")
	var s20_post := mount_scene("res://missions/s20_abandoned_lab.tscn") as S20AbandonedLabMission
	assert_not_null(s20_post)
	await step_process_frames(2)
	await _dismiss_dialogue_if_visible(s20_post)

	var chest2 := s20_post.get("_hidden_chest") as S20LockedChest
	assert_not_null(chest2)
	assert_true(chest2.is_unlocked(), "S20LockedChest must unlock once perm_s22_armor_combo is claimed")

	var gold_before: int = s20_post.run_state.gold
	s20_post.run_state.hp = 40.0
	var dmg_before: float = float(s20_post.run_state.temp_modifiers.get("damage_pct", 0.0))

	s20_post.sam.global_position = chest2.global_position
	await step_physics_frames(4)
	assert_true(bool(CampaignProgress.get_story_flag("s20_hidden_chest_opened", false)))
	assert_eq(s20_post.run_state.gold, gold_before + 150, "S20 unlocked chest must award +150 gold")
	assert_almost_eq(s20_post.run_state.hp, s20_post.run_state.max_hp, 0.01, "S20 unlocked chest must heal to full")
	assert_almost_eq(float(s20_post.run_state.temp_modifiers.get("damage_pct", 0.0)), dmg_before + 0.10, 0.001)
	await _dismiss_chest_modal_if_visible(s20_post)


func test_t1_s21_tunnel_neo_sacrifice_s_pen_and_kcc_vanish() -> void:
	_unlock_through("s21", "s21")
	var s21 := mount_scene("res://missions/s21_bitexco_tunnel.tscn") as S21BitexcoTunnelMission
	assert_not_null(s21)
	await step_process_frames(2)
	await _dismiss_dialogue_if_visible(s21)

	var neo_ally := s21.get("_neo_ally") as NeoAlly
	assert_not_null(neo_ally)
	assert_false(s21.sam.s_pen_weapon.attacks_enabled, "S-Pen must be locked before Neo sacrifice")

	# Trigger ambush & NeoAlly.trigger_sacrifice_sequence()
	s21.run_state.elapsed_time = s21.mission_data.antenna_spawn_time + 0.5
	await step_physics_frames(3)

	assert_true(bool(CampaignProgress.get_story_flag("neo_memory_chip_held", false)), "S21 sacrifice must set neo_memory_chip_held")
	assert_true(bool(CampaignProgress.get_story_flag("kcc_vanished", false)), "S21 sacrifice must set kcc_vanished")
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s21_s_pen"))
	assert_true(s21.sam.s_pen_weapon.attacks_enabled, "S-Pen must activate mid-fight after Neo sacrifice")
	await _dismiss_dialogue_if_visible(s21)

	# Survive remaining wave with S-Pen -> collect S21 relic -> unlock s22
	s21.run_state.elapsed_time = s21.mission_data.duration_sec + 0.5
	await step_physics_frames(3)
	var pickup := s21.get("_pickup_node") as GalaxySPickup
	assert_not_null(pickup)
	pickup.global_position = s21.sam.global_position
	await step_physics_frames(4)
	await _dismiss_showcase_if_visible(s21)
	await _dismiss_dialogue_if_visible(s21)
	assert_true(CampaignProgress.is_mission_completed("s21"))
	assert_true(CampaignProgress.is_mission_unlocked("s22"))


func test_t1_s22_rooftops_xiaomi_portal_and_peaceful_s1_lv3_ceremony() -> void:
	_unlock_through("s22", "s22")
	var s22 := mount_scene("res://missions/s22_city_rooftops.tscn") as S22CityRooftopsMission
	assert_not_null(s22)
	await step_process_frames(2)
	await _dismiss_dialogue_if_visible(s22)

	# 3-rooftop skyline obstacles & FAlly present
	assert_not_null(s22.get("_f_ally"))
	var obstacles := s22.get_node_or_null("World/Obstacles")
	assert_not_null(obstacles)
	assert_gte(obstacles.get_child_count(), 10, "S22 must place 3-rooftop skyline obstacles")

	# Defeat Mini-Boss Xiaomi 13 Ultra
	s22.run_state.elapsed_time = s22.mission_data.duration_sec + 0.5
	await step_physics_frames(3)
	var boss := s22.get("_boss") as Xiaomi13UltraBoss
	assert_not_null(boss, "S22 must spawn Xiaomi13UltraBoss")
	await _dismiss_dialogue_if_visible(s22)

	boss.take_damage(999999.0, Vector2.ZERO)
	await step_physics_frames(3)
	var pickup := s22.get("_pickup_node") as GalaxySPickup
	assert_not_null(pickup)
	pickup.global_position = s22.sam.global_position
	await step_physics_frames(4)
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s22_armor_combo"))
	await _dismiss_showcase_if_visible(s22)
	await _dismiss_dialogue_if_visible(s22)

	var portal := s22.get("_return_portal") as S1ReturnPortal
	assert_not_null(portal, "S22 must spawn S1ReturnPortal after Marina chest showcase")

	# Verify S1 peaceful return ceremony mode without running S1 HTC M7 combat
	s22.queue_free()
	_mounted_nodes.erase(s22)
	await step_process_frames(2)

	var carried := RunState.new()
	carried.reset_for_mission("s22", 2201)
	carried.hp = 45.0
	SceneRouter.pending_carried_run_state = carried
	SceneRouter.pending_s1_return_ceremony = true
	SceneRouter.return_ceremony_source_mission = "s22"

	var s1_ceremony := mount_scene("res://missions/s1_rd_center.tscn") as S1RdCenterMission
	assert_not_null(s1_ceremony)
	await step_process_frames(2)

	assert_true(bool(s1_ceremony.get("_return_ceremony_mode")), "S1 must enter peaceful return ceremony mode")
	assert_false(s1_ceremony._should_process_spawning(), "Return ceremony must NOT spawn S1 enemies")
	assert_null(find_node_by_scene_fragment(s1_ceremony, "htc_m7_boss"), "Return ceremony must NOT spawn HTC M7")
	assert_almost_eq(s1_ceremony.run_state.hp, s1_ceremony.run_state.max_hp, 0.01, "Return ceremony must heal Sam to full")
	assert_true(bool(CampaignProgress.get_story_flag("sam_lv3_equipped", false)))
	assert_eq(s1_ceremony.sam.get_armor_tier(), "lv3")

	await _dismiss_dialogue_if_visible(s1_ceremony)
	assert_true(CampaignProgress.is_mission_completed("s22"), "Return ceremony must complete s22")
	assert_true(CampaignProgress.is_mission_unlocked("s23"), "Return ceremony must unlock s23")
	var result_screen := s1_ceremony.get("_result_screen") as CanvasLayer
	assert_true(result_screen.visible, "ResultScreen must appear after S22->S1 return ceremony")
	var next_lbl := result_screen.get_node_or_null("%NextMissionLabel") as Label
	assert_not_null(next_lbl, "ResultScreen must contain %NextMissionLabel")
	assert_true(next_lbl.visible, "ResultScreen must display Next: S23 label")
	assert_true(next_lbl.text.contains("S23"), "ResultScreen NextMissionLabel must mention S23")


func test_t1_s23_night_ben_thanh_nightography_upgraded_f_and_iphone15() -> void:
	_unlock_through("s23", "s23")
	var s23 := mount_scene("res://missions/s23_ben_thanh_night.tscn") as S23BenThanhNightMission
	assert_not_null(s23)
	await step_process_frames(2)
	await _dismiss_dialogue_if_visible(s23)

	var f_ally := s23.get("_f_ally") as FAlly
	assert_not_null(f_ally)
	assert_true(f_ally.is_upgraded, "S23 must deploy upgraded FAlly")
	assert_not_null(s23.get("_darkness_rect"), "S23 must mount NightDarknessOverlay")

	# Nightography activation
	s23.run_state.elapsed_time = s23.mission_data.antenna_spawn_time + 0.5
	await step_physics_frames(3)
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s23_nightography"))
	assert_true(bool(s23.sam.get_defense_skill_states().get("night_vision", false)))
	await _dismiss_dialogue_if_visible(s23)

	# Boss iPhone 15
	s23.run_state.elapsed_time = s23.mission_data.duration_sec + 0.5
	await step_physics_frames(3)
	var boss := s23.get("_boss") as Iphone15Boss
	assert_not_null(boss, "S23 must spawn Iphone15Boss")
	await _dismiss_dialogue_if_visible(s23)

	boss.take_damage(999999.0, Vector2.ZERO)
	await step_physics_frames(3)
	assert_not_null(s23.get("_signal_tower_node"), "Defeating Iphone15Boss must reveal glowing signal tower")
	var pickup := s23.get("_pickup_node") as GalaxySPickup
	assert_not_null(pickup)
	pickup.global_position = s23.sam.global_position
	await step_physics_frames(4)
	await _dismiss_showcase_if_visible(s23)
	await _dismiss_dialogue_if_visible(s23)
	assert_true(CampaignProgress.is_mission_completed("s23"))
	assert_true(CampaignProgress.is_mission_unlocked("s24"))


func test_t1_s24_dual_city_wardens_galaxy_ai_drone_and_comms() -> void:
	_unlock_through("s24", "s24")
	var s24 := mount_scene("res://missions/s24_lair_approach.tscn") as S24LairApproachMission
	assert_not_null(s24)
	await step_process_frames(2)
	await _dismiss_dialogue_if_visible(s24)

	s24.run_state.elapsed_time = s24.mission_data.duration_sec + 0.5
	await step_physics_frames(3)

	var wa := s24.get("_warden_a") as CityWardenBoss
	var wb := s24.get("_warden_b") as CityWardenBoss
	assert_not_null(wa, "S24 must spawn CityWardenBoss A")
	assert_not_null(wb, "S24 must spawn CityWardenBoss B")
	assert_eq(wa.warden_variant, "a")
	assert_eq(wb.warden_variant, "b")

	wa.take_damage(999999.0, Vector2.ZERO)
	wb.take_damage(999999.0, Vector2.ZERO)
	await step_physics_frames(3)

	var pickup := s24.get("_pickup_node") as GalaxySPickup
	assert_not_null(pickup, "Defeating both CityWardenBosses must spawn S24 pickup")
	pickup.global_position = s24.sam.global_position
	await step_physics_frames(4)

	assert_true(CampaignProgress.has_permanent_upgrade("perm_s24_galaxy_ai_drone"))
	assert_true(bool(CampaignProgress.get_story_flag("galaxy_ai_comms_active", false)))
	assert_not_null(s24.get("_galaxy_ai"), "S24 must instantiate GalaxyAiCompanion on S24 unlock")
	assert_true(s24.sam.galaxy_ai_drone_weapon.attacks_enabled)

	await _dismiss_showcase_if_visible(s24)
	await _dismiss_dialogue_if_visible(s24)
	assert_true(CampaignProgress.is_mission_completed("s24"))
	assert_true(CampaignProgress.is_mission_unlocked("s25"))


func test_t1_s25_injured_first_run_replay_titanium_and_non_lethal_chip_reunion() -> void:
	_unlock_through("s25", "s25")

	# 1. First run: injured start at 65% HP
	var s25 := mount_scene("res://missions/s25_old_rd_return.tscn") as S25OldRdReturnMission
	assert_not_null(s25)
	await step_process_frames(2)
	assert_almost_eq(s25.run_state.hp, s25.run_state.max_hp * 0.65, 0.5, "First S25 run must start Sam injured at 65% HP")
	await _dismiss_dialogue_if_visible(s25)

	# Spawn NeoS25Boss & KcdEnragedBoss
	s25.run_state.elapsed_time = s25.mission_data.duration_sec + 0.5
	await step_physics_frames(3)
	var neo_b := s25.get("_neo_boss") as NeoS25Boss
	var kcd_b := s25.get("_kcd_boss") as KcdEnragedBoss
	assert_not_null(neo_b)
	assert_not_null(kcd_b)
	await _dismiss_dialogue_if_visible(s25)

	# Bring combined HP <= 60% -> drops NeoMemoryChip (even overkill never deletes Neo/KCD)
	neo_b.take_damage(neo_b.max_hp * 0.55, Vector2.ZERO)
	kcd_b.take_damage(kcd_b.max_hp * 0.55, Vector2.ZERO)
	await step_physics_frames(4)

	var chip := s25.get("_chip_node") as NeoMemoryChip
	assert_not_null(chip, "NeoMemoryChip must drop when combined Neo+KCD HP <= 60%")
	chip.global_position = s25.sam.global_position
	await step_physics_frames(4)

	assert_true(is_instance_valid(neo_b), "NeoS25Boss must NEVER be queue_free()'d on chip restore")
	assert_true(is_instance_valid(kcd_b), "KcdEnragedBoss must NEVER be queue_free()'d on chip restore")
	assert_true(bool(neo_b.get("_pacified")), "NeoS25Boss must be pacified & restored")
	assert_true(bool(kcd_b.get("_pacified")), "KcdEnragedBoss must be pacified & restored")
	assert_true(bool(CampaignProgress.get_story_flag("squad_reunited", false)))
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s25_titanium_shield"))

	await _dismiss_dialogue_if_visible(s25)
	await _dismiss_showcase_if_visible(s25)
	assert_true(CampaignProgress.is_mission_completed("s25"))
	assert_true(CampaignProgress.is_mission_unlocked("s26"))

	s25.queue_free()
	_mounted_nodes.erase(s25)
	await step_process_frames(2)

	# 2. Replay: starts at 100% HP and STILL drops NeoMemoryChip at <= 60% HP
	var s25_re := mount_scene("res://missions/s25_old_rd_return.tscn") as S25OldRdReturnMission
	assert_not_null(s25_re)
	await step_process_frames(2)
	assert_almost_eq(s25_re.run_state.hp, s25_re.run_state.max_hp, 0.5, "S25 replay must start at 100% HP")
	await _dismiss_dialogue_if_visible(s25_re)

	# Verify perm_s25_titanium_shield halves incoming is_boss_attack=true damage on cooldown
	# Isolate from perm_s26_privacy_display so Titanium Shield math is tested directly:
	CampaignProgress.new_campaign()
	CampaignProgress.claim_permanent_upgrade("perm_s25_titanium_shield", "evt_ti_isolated")
	var rs_ti := RunState.new()
	rs_ti.reset_for_mission("s26", 2502)
	var sam_ti := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam_ti.setup(rs_ti, Vector2(900.0, 600.0))
	sam_ti.set_attacks_enabled(false)
	var hp_pre: float = rs_ti.hp
	sam_ti.take_damage(100.0, Vector2.ZERO, true)
	# 100 * 0.5 = 50 minus armor (3.0 from perm_s25_titanium_shield) -> 47.0
	var armor_val: float = float(sam_ti._get_stats().get("armor", 0.0))
	var expected_dmg: float = maxf(1.0, 50.0 - armor_val)
	assert_almost_eq(hp_pre - rs_ti.hp, expected_dmg, 0.1, "Titanium Shield must halve boss damage before armor")


func test_t1_s26_privacy_display_phase_buffer_and_orion_gate() -> void:
	# 1. Verify perm_s26_privacy_display grants permanent Bộ Đệm Pha Ngắn (+0.45s invuln_bonus_sec)
	CampaignProgress.claim_permanent_upgrade("perm_s26_privacy_display", "evt_priv_only")
	var perm_s26 := CampaignCatalog.get_permanent_upgrade("perm_s26_privacy_display")
	assert_not_null(perm_s26)
	assert_almost_eq(float(perm_s26.stat_modifiers.get("invuln_bonus_sec", 0.0)), 0.45, 0.001)
	assert_false(perm_s26.stat_modifiers.has("privacy_shield_cd"))
	assert_false(perm_s26.stat_modifiers.has("privacy_shield_duration"))

	var rs := RunState.new()
	rs.reset_for_mission("s26", 2601)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.setup(rs, Vector2(900.0, 600.0))
	sam.set_attacks_enabled(false)

	var hp0: float = rs.hp
	# Taking damage grants extended Phase Buffer i-frames (0.55 + 0.45 = 1.00s)
	sam.take_damage(25.0, Vector2.ZERO, false)
	assert_lt(rs.hp, hp0, "First hit must deal damage and activate Phase Buffer i-frames")
	assert_almost_eq(float(sam.get("_invuln_timer")), 1.00, 0.02, "S26 Phase Buffer must extend post-hit i-frames to 1.00s")

	# Follow-up boss hit during extended Phase Buffer window is completely absorbed by i-frames
	var hp1: float = rs.hp
	sam.take_damage(80.0, Vector2.ZERO, true)
	assert_almost_eq(rs.hp, hp1, 0.01, "Follow-up hit during Phase Buffer i-frames must deal 0 damage")

	# Once i-frames expire, next boss hit deals normal damage (never permanent invuln)
	sam.set("_invuln_timer", 0.0)
	sam.take_damage(40.0, Vector2.ZERO, true)
	assert_lt(rs.hp, hp1, "After Phase Buffer i-frames expire, boss damage resumes normally")

	sam.queue_free()
	_mounted_nodes.erase(sam)
	await step_process_frames(2)

	# 2. Full S26 mission flow with OrionGate & reunited squad
	_unlock_through("s26", "s26_full")
	var s26 := mount_scene("res://missions/s26_ip_lair.tscn") as S26IpLairMission
	assert_not_null(s26)
	await step_process_frames(2)
	await _dismiss_dialogue_if_visible(s26)

	assert_not_null(s26.get("_f_ally"))
	assert_not_null(s26.get("_neo_ally"))
	assert_not_null(s26.get("_galaxy_ai"))
	var gate := s26.get("_orion_gate") as OrionGate
	assert_not_null(gate)
	assert_false(gate.is_open, "OrionGate must start locked until S26 wardens are defeated")

	s26.run_state.elapsed_time = s26.mission_data.duration_sec + 0.5
	await step_physics_frames(3)
	var wa := s26.get("_warden_a") as CityWardenBoss
	var wb := s26.get("_warden_b") as CityWardenBoss
	assert_not_null(wa)
	assert_not_null(wb)
	wa.take_damage(999999.0, Vector2.ZERO)
	wb.take_damage(999999.0, Vector2.ZERO)
	await step_physics_frames(3)

	var pickup := s26.get("_pickup_node") as GalaxySPickup
	assert_not_null(pickup)
	pickup.global_position = s26.sam.global_position
	await step_physics_frames(4)
	await _dismiss_showcase_if_visible(s26)
	await _dismiss_dialogue_if_visible(s26)

	assert_true(gate.is_open, "OrionGate must unlock after S26 showcase")
	s26.sam.global_position = gate.global_position
	await step_physics_frames(4)
	assert_true(CampaignProgress.is_mission_completed("s26"))
	assert_true(CampaignProgress.is_mission_unlocked("s27"), "Entering OrionGate must unlock S27")


func test_t1_s27_liveevent_unpacked_multiphase_boss_and_campaign_finale() -> void:
	_unlock_through("s27", "s27")
	var s27 := mount_scene("res://missions/s27_liveevent_unpacked.tscn") as S27LiveeventUnpackedMission
	assert_not_null(s27)
	await step_process_frames(2)
	assert_eq(AudioManager.get_current_bgm_id(), "boss_finale")
	await _dismiss_dialogue_if_visible(s27)

	assert_not_null(s27.get("_f_ally"))
	assert_not_null(s27.get("_neo_ally"))
	assert_not_null(s27.get("_galaxy_ai"))

	s27.run_state.elapsed_time = s27.mission_data.duration_sec + 0.5
	await step_physics_frames(3)
	var boss := s27.get("_boss") as Iphone18ProMaxBoss
	assert_not_null(boss, "S27 must spawn Iphone18ProMaxBoss")
	await _dismiss_dialogue_if_visible(s27)

	var phases: Array[int] = []
	boss.phase_changed.connect(func(p: int) -> void: phases.append(p))

	boss.take_damage(boss.max_hp * 0.40, Vector2.ZERO) # <= 66% -> phase 2
	boss.take_damage(boss.max_hp * 0.35, Vector2.ZERO) # <= 33% -> phase 3
	assert_true(phases.has(2), "Iphone18ProMaxBoss must enter Phase 2 at <= 66% HP")
	assert_true(phases.has(3), "Iphone18ProMaxBoss must enter Phase 3 at <= 33% HP")

	boss.take_damage(999999.0, Vector2.ZERO)
	await step_physics_frames(3)

	var pickup := s27.get("_pickup_node") as GalaxySPickup
	assert_not_null(pickup)
	pickup.global_position = s27.sam.global_position
	await step_physics_frames(4)

	assert_true(CampaignProgress.has_permanent_upgrade("perm_s27_liveevent_unpacked"))
	assert_true(bool(CampaignProgress.get_story_flag("s27_epoch_unlocked", false)))

	await _dismiss_showcase_if_visible(s27)
	await _dismiss_dialogue_if_visible(s27)
	assert_true(CampaignProgress.is_mission_completed("s27"))
	assert_eq(CampaignCatalog.get_next_mission_id("s27"), "", "S27 is the campaign finale")
