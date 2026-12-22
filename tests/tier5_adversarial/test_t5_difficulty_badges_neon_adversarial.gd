extends TestBase

## Tier 5 Adversarial Regression & Hardening Suite — Difficulty, Clear Badges & Neon Menus
## Covers all 4 Challenger-confirmed bug regressions + all 5 Tier-5 coverage gap clusters:
##  Bug 1 + Gap 1: HtcM7Boss take_damage(NAN/INF) no-softlock; all 3 boss attack damages, enraged burst, setup() reset, invalid mult guards
##  Gap 2: _flock_flyby contact damage scaling, ObjectPool elite+fallback reuse, all 4 Da Nang enemies under difficulty scaling
##  Gap 3: S1->S2 carry-over (s_beam/interval/max_active/_xp_fraction), S2 defeat->Retry reset, S1 alarm caps & 0 premature elites, S2 112.5s multi-seed elites
##  Bug 2 + Gap 4: complete_mission invalid/empty ID rejection, save corruption types/versions/non-string keys
##  Bug 3/4 + Gap 5: MainMenu ConfirmNewGameOverlay focus trap, MissionSelect follow_focus/badges/live signal/disconnect,
##                   PauseMenu live gameplay first-open & Esc toggle (0.9/1.0/1.15), SettingsMenu DPITexture & live font switch, SamProfile 18 perms @ 1.15

const S2_SCENE: String = "res://missions/s2_rd_center.tscn"
const S5_SCENE: String = "res://missions/s5_dragon_bridge.tscn"


func _clear_modals_for_combat(mission: Node) -> void:
	if mission == null:
		return
	for _i: int in range(30):
		var modal_name: String = str(mission.get("_active_modal"))
		if modal_name == "result":
			break
		var dlg: CanvasLayer = mission.get("_dialogue_box") as CanvasLayer
		if dlg != null and dlg.visible:
			InputSim.tap_action_event(get_tree(), "confirm")
			await step_process_frames(2)
			continue
		var sc: CanvasLayer = mission.get("_item_showcase") as CanvasLayer
		if sc != null and sc.visible:
			dismiss_item_showcase_if_active(mission)
			await step_process_frames(2)
			continue
		var pm: CanvasLayer = mission.get("_perm_modal") as CanvasLayer
		if pm != null and pm.visible:
			InputSim.tap_action_event(get_tree(), "confirm")
			await step_process_frames(2)
			continue
		if get_tree().paused and not modal_name.is_empty():
			InputSim.tap_action_event(get_tree(), "confirm")
			await step_process_frames(2)
			continue
		break


func _free_node_clean(node: Node) -> void:
	get_tree().paused = false
	for g: String in ["enemy_projectiles", "combat_hazards"]:
		for h: Node in get_tree().get_nodes_in_group(g):
			if is_instance_valid(h):
				if h.get_parent() != null:
					h.get_parent().remove_child(h)
				h.queue_free()
	if node != null and is_instance_valid(node):
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.queue_free()
	_mounted_nodes.erase(node)
	await step_process_frames(2)


func _write_raw_save(payload: String) -> void:
	var path: String = SaveManager.get_active_save_path()
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(payload)
		f.close()


func _unlock_all_18_perms() -> void:
	var idx: int = 0
	for k: Variant in CampaignCatalog.get_permanent_upgrades().keys():
		CampaignProgress.claim_permanent_upgrade(str(k), "t5_perm_%d" % idx)
		idx += 1


# ==============================================================================
# Bug 1 + Cluster 1: Boss Attack Scaling, NAN/INF Guards & setup() Reset
# ==============================================================================

func test_t5_dbn_01_htc_m7_nan_inf_damage_guard_and_no_softlock() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 101, "nightmare")
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.setup(rs, Vector2(960.0, 700.0))
	sam.set_attacks_enabled(false)
	var fx := mount_node(Node2D.new()) as Node2D

	var htc := mount_scene("res://actors/bosses/htc_m7_boss.tscn") as HtcM7Boss
	htc.setup(sam, fx, Vector2(960.0, 700.0))
	htc.set_physics_process(false)
	htc.apply_difficulty_multipliers(2.0, 1.6)
	assert_almost_eq(htc.hp, 2080.0, 0.1)

	# Bug 1 regression: NAN and INF must be ignored without corrupting hp or instant-killing
	var res_nan: bool = htc.take_damage(NAN, Vector2(NAN, INF))
	assert_false(res_nan, "HtcM7Boss.take_damage(NAN) must return false")
	assert_false(is_nan(htc.hp), "HtcM7Boss.hp must never become NaN")
	assert_almost_eq(htc.hp, 2080.0, 0.1, "HtcM7Boss.hp must be preserved after NAN hit")
	assert_true(htc.is_alive(), "HtcM7Boss must remain alive after NAN hit")

	var res_inf: bool = htc.take_damage(INF)
	assert_false(res_inf, "HtcM7Boss.take_damage(INF) must return false")
	assert_almost_eq(htc.hp, 2080.0, 0.1, "HtcM7Boss.hp must be preserved after INF hit")
	assert_true(htc.is_alive(), "HtcM7Boss must remain alive after INF hit")

	var res_neg_inf: bool = htc.take_damage(-INF)
	assert_false(res_neg_inf)
	assert_almost_eq(htc.hp, 2080.0, 0.1)

	# Subsequent valid lethal damage must still kill cleanly (no softlock!)
	var res_kill: bool = htc.take_damage(999999.0)
	assert_true(res_kill, "HtcM7Boss must die cleanly after prior NAN/INF hits")
	assert_false(htc.is_alive())
	assert_almost_eq(htc.hp, 0.0, 0.01)


func test_t5_dbn_02_all_3_bosses_attack_scaling_enraged_burst_and_setup_reset() -> void:
	for cfg: Array in [["easy", 0.75, 0.75], ["nightmare", 2.0, 1.6]]:
		var diff_id: String = str(cfg[0])
		var boss_hp_mult: float = float(cfg[1])
		var dmg_mult: float = float(cfg[2])

		var rs := RunState.new()
		rs.reset_for_mission("s1", 202, diff_id)
		var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
		sam.global_position = Vector2.ZERO
		sam.setup(rs, Vector2(1216.0, 700.0))
		sam.set_attacks_enabled(false)
		var fx := mount_node(Node2D.new()) as Node2D

		# --- 1. HtcM7Boss: punch_damage, slam_damage, charge_damage + setup() reset ---
		var htc := mount_scene("res://actors/bosses/htc_m7_boss.tscn") as HtcM7Boss
		htc.setup(sam, fx, Vector2(960.0, 700.0))
		htc.set_physics_process(false)
		htc.apply_difficulty_multipliers(boss_hp_mult, dmg_mult)
		assert_almost_eq(htc.punch_damage, 22.0 * dmg_mult, 0.05)
		assert_almost_eq(htc.slam_damage, 24.0 * dmg_mult, 0.05)
		assert_almost_eq(htc.charge_damage, 24.0 * dmg_mult, 0.05)

		# Live punch strike
		htc.global_position = Vector2(-60.0, 0.0)
		htc.set("_aim_dir", Vector2.RIGHT)
		sam.set("_invuln_timer", 0.0)
		rs.hp = rs.max_hp
		var hp_b: float = rs.hp
		htc.call("_perform_punch_strike")
		assert_almost_eq(hp_b - rs.hp, 22.0 * dmg_mult, 0.05, "HtcM7 punch_damage delta on %s" % diff_id)

		# Live slam core impact
		htc.global_position = Vector2(-20.0, 0.0)
		sam.set("_invuln_timer", 0.0)
		rs.hp = rs.max_hp
		hp_b = rs.hp
		htc.call("_perform_slam_impact")
		assert_almost_eq(hp_b - rs.hp, 24.0 * dmg_mult, 0.05, "HtcM7 slam_damage delta on %s" % diff_id)

		# Live charge hit
		htc.global_position = Vector2(-20.0, 0.0)
		htc.set("_attack_hit_dealt", false)
		sam.set("_invuln_timer", 0.0)
		rs.hp = rs.max_hp
		hp_b = rs.hp
		htc.call("_check_charge_hit")
		assert_almost_eq(hp_b - rs.hp, 24.0 * dmg_mult, 0.05, "HtcM7 charge_damage delta on %s" % diff_id)

		# setup() reset
		htc.setup(sam, fx, Vector2(960.0, 700.0))
		assert_almost_eq(htc.max_hp, 1040.0, 0.05)
		assert_almost_eq(htc.contact_damage, 14.0, 0.05)
		assert_almost_eq(htc.punch_damage, 22.0, 0.05)
		assert_almost_eq(htc.slam_damage, 24.0, 0.05)
		assert_almost_eq(htc.shockwave_damage, 18.0, 0.05)
		assert_almost_eq(htc.charge_damage, 24.0, 0.05)

		# --- 2. NeoBoss: dash_damage + setup() reset ---
		var neo := mount_scene("res://actors/bosses/neo_boss.tscn") as NeoBoss
		neo.setup(sam, fx)
		neo.set_physics_process(false)
		neo.apply_difficulty_multipliers(boss_hp_mult, dmg_mult)
		assert_almost_eq(neo.dash_damage, 18.0 * dmg_mult, 0.05)

		neo.set("_combat_phase", NeoBoss.CombatPhase.DASHING)
		neo.set("_dash_hit_dealt", false)
		sam.set("_invuln_timer", 0.0)
		rs.hp = rs.max_hp
		hp_b = rs.hp
		neo.call("_on_hitbox_body_entered", sam)
		assert_almost_eq(hp_b - rs.hp, 18.0 * dmg_mult, 0.05, "NeoBoss dash_damage delta on %s" % diff_id)

		neo.setup(sam, fx)
		assert_almost_eq(neo.max_hp, 2520.0, 0.05)
		assert_almost_eq(neo.contact_damage, 12.0, 0.05)
		assert_almost_eq(neo.dash_damage, 18.0, 0.05)
		assert_almost_eq(neo.wave_damage, 15.0, 0.05)

		# --- 3. DragonBridgeBoss: claw_damage, slam_damage, enraged 4-wave ember burst + setup() reset ---
		var dragon := mount_scene("res://actors/bosses/dragon_bridge_boss.tscn") as DragonBridgeBoss
		dragon.setup(sam, fx, Vector2(1216.0, 576.0))
		dragon.set_physics_process(false)
		dragon.apply_difficulty_multipliers(boss_hp_mult, dmg_mult)
		assert_almost_eq(dragon.claw_damage, 20.0 * dmg_mult, 0.05)
		assert_almost_eq(dragon.slam_damage, 24.0 * dmg_mult, 0.05)

		dragon.global_position = Vector2(-60.0, 0.0)
		dragon.set("_aim_dir", Vector2.RIGHT)
		sam.set("_invuln_timer", 0.0)
		rs.hp = rs.max_hp
		hp_b = rs.hp
		dragon.call("_perform_claw_strike")
		assert_almost_eq(hp_b - rs.hp, 20.0 * dmg_mult, 0.05, "DragonBridgeBoss claw_damage delta on %s" % diff_id)

		# Unenraged slam (0 burst waves)
		for h: Node in get_tree().get_nodes_in_group("combat_hazards"):
			if is_instance_valid(h):
				h.queue_free()
		await step_process_frames(1)
		dragon.global_position = Vector2(-20.0, 0.0)
		sam.set("_invuln_timer", 0.0)
		rs.hp = rs.max_hp
		hp_b = rs.hp
		dragon.call("_perform_slam_impact")
		assert_almost_eq(hp_b - rs.hp, 24.0 * dmg_mult, 0.05, "DragonBridgeBoss slam_damage delta on %s" % diff_id)
		assert_eq(get_tree().get_nodes_in_group("enemy_projectiles").size(), 0, "Unenraged slam emits 0 burst waves")

		# Enrage below 50% HP -> slam emits 4 radial DragonFireWaves scaled by damage_mult
		dragon.take_damage(dragon.max_hp * 0.60)
		assert_true(dragon.is_enraged())
		dragon.global_position = Vector2(-120.0, -120.0)
		dragon.call("_perform_slam_impact")
		var burst_waves: Array[Node] = get_tree().get_nodes_in_group("enemy_projectiles")
		assert_eq(burst_waves.size(), 4, "Enraged DragonBridgeBoss slam must emit 4 radial ember waves on %s" % diff_id)
		for w: Node in burst_waves:
			assert_almost_eq(float(w.get("damage")), 16.0 * dmg_mult, 0.05, "Enraged slam burst wave damage on %s" % diff_id)

		dragon.setup(sam, fx, Vector2(1216.0, 576.0))
		assert_almost_eq(dragon.max_hp, 720.0, 0.05)
		assert_almost_eq(dragon.contact_damage, 15.0, 0.05)
		assert_almost_eq(dragon.claw_damage, 20.0, 0.05)
		assert_almost_eq(dragon.slam_damage, 24.0, 0.05)
		assert_almost_eq(dragon.fire_wave_damage, 16.0, 0.05)

		for n: Node in [htc, neo, dragon, fx, sam]:
			await _free_node_clean(n)


func test_t5_dbn_03_invalid_difficulty_and_curse_multipliers_guarded() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 203, "normal")
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.setup(rs, Vector2(960.0, 700.0))
	sam.set_attacks_enabled(false)

	var turret_data: EnemyData = CampaignCatalog.get_enemy("enemy_turret_probe")
	var enemy := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	enemy.setup(turret_data, sam)
	for bad_pair: Array in [[NAN, INF, -2.0], [0.0, -1.0, NAN], [-INF, 0.0, INF]]:
		enemy.apply_difficulty_multipliers(float(bad_pair[0]), float(bad_pair[1]), float(bad_pair[2]))
		assert_almost_eq(enemy.max_hp, turret_data.max_hp, 0.05, "Invalid EnemyBase multipliers must coerce to 1.0")
		assert_true(is_finite(enemy.hp) and not is_nan(enemy.hp))
		assert_almost_eq(float(enemy.get("_diff_speed_mult")), 1.0, 0.001)
		assert_almost_eq(float(enemy.get("_diff_damage_mult")), 1.0, 0.001)
	enemy.apply_curse_multiplier(NAN)
	assert_almost_eq(enemy.max_hp, turret_data.max_hp, 0.05, "NAN curse multiplier must coerce to 1.0")
	enemy.apply_curse_multiplier(-5.0)
	assert_almost_eq(enemy.max_hp, turret_data.max_hp, 0.05, "Negative curse multiplier must coerce to 1.0")

	var htc := mount_scene("res://actors/bosses/htc_m7_boss.tscn") as HtcM7Boss
	htc.setup(sam, self)
	htc.apply_difficulty_multipliers(NAN, -1.0)
	assert_almost_eq(htc.max_hp, 1040.0, 0.05)
	assert_almost_eq(htc.punch_damage, 22.0, 0.05)

	var neo := mount_scene("res://actors/bosses/neo_boss.tscn") as NeoBoss
	neo.setup(sam, self)
	neo.apply_difficulty_multipliers(INF, 0.0)
	assert_almost_eq(neo.max_hp, 2520.0, 0.05)
	assert_almost_eq(neo.dash_damage, 18.0, 0.05)

	var dragon := mount_scene("res://actors/bosses/dragon_bridge_boss.tscn") as DragonBridgeBoss
	dragon.setup(sam, self)
	dragon.apply_difficulty_multipliers(-INF, NAN)
	assert_almost_eq(dragon.max_hp, 720.0, 0.05)
	assert_almost_eq(dragon.claw_damage, 20.0, 0.05)


# ==============================================================================
# Cluster 2: Enemy & Pool Edge Cases
# ==============================================================================

func test_t5_dbn_04_flock_flyby_contact_damage_and_danang_enemies_scale() -> void:
	# Part A: _flock_flyby contact damage scaling (enemy_drone_chaser contact_damage = 11.0)
	for cfg: Array in [["easy", 0.75], ["nightmare", 1.6]]:
		var diff_id: String = str(cfg[0])
		var dmg_mult: float = float(cfg[1])
		SceneRouter.set_selected_difficulty(diff_id)
		var s1 := mount_s1_active_combat()
		await step_physics_frames(2)
		s1.sam.set_attacks_enabled(false)
		s1.set("_spawn_timer", 999.0)
		s1.set("_chaser_flock_timer", 999.0)
		s1.sam.global_position = Vector2.ZERO
		s1.sam.set("_invuln_timer", 0.0)

		var chaser_data: EnemyData = CampaignCatalog.get_enemy("enemy_drone_chaser")
		var flocker := s1.spawn_pooled_enemy(chaser_data, Vector2(4.0, 0.0))
		flocker.start_flock_flyby(Vector2.RIGHT, 195.0, 6.0)
		var hp_before: float = s1.run_state.hp
		await step_physics_frames(2)
		assert_almost_eq(hp_before - s1.run_state.hp, chaser_data.contact_damage * dmg_mult, 0.05, "Flock flyby contact damage on %s" % diff_id)
		await _free_node_clean(s1)

	# Part B: All 4 Da Nang enemy .tres assets under Easy & Nightmare scaling
	var danang_ids: Array[String] = [
		"enemy_danang_crab",
		"enemy_danang_skimmer",
		"enemy_danang_golem",
		"enemy_danang_lantern"
	]
	for cfg: Array in [["easy", 0.75, 0.9, 0.75], ["nightmare", 1.8, 1.25, 1.6]]:
		var diff_id: String = str(cfg[0])
		var hp_m: float = float(cfg[1])
		var spd_m: float = float(cfg[2])
		var dmg_m: float = float(cfg[3])
		SceneRouter.set_selected_difficulty(diff_id)
		var s1 := mount_s1_active_combat()
		await step_physics_frames(2)
		s1.sam.set_attacks_enabled(false)
		s1.set("_spawn_timer", 999.0)
		s1.set("_chaser_flock_timer", 999.0)

		for eid: String in danang_ids:
			var edata: EnemyData = CampaignCatalog.get_enemy(eid)
			assert_not_null(edata, "Missing Da Nang enemy %s" % eid)
			var e := s1.spawn_pooled_enemy(edata, Vector2(500.0, 0.0))
			assert_almost_eq(e.max_hp, edata.max_hp * hp_m, 0.1, "%s max_hp on %s" % [eid, diff_id])
			assert_almost_eq(float(e.get("_diff_speed_mult")), spd_m, 0.001, "%s speed_mult on %s" % [eid, diff_id])
			assert_almost_eq(float(e.get("_diff_damage_mult")), dmg_m, 0.001, "%s damage_mult on %s" % [eid, diff_id])
			e.release_to_pool()
			await step_process_frames(1)

		await _free_node_clean(s1)


func test_t5_dbn_05_enemy_pool_reuse_after_elite_with_fallback_visual() -> void:
	SceneRouter.set_selected_difficulty("nightmare")
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.sam.set_attacks_enabled(false)
	s1.set("_spawn_timer", 999.0)
	s1.set("_chaser_flock_timer", 999.0)

	var fallback_data := EnemyData.new()
	fallback_data.id = "enemy_t5_fallback"
	fallback_data.role = "chaser"
	fallback_data.max_hp = 50.0
	fallback_data.move_speed = 90.0
	fallback_data.contact_damage = 10.0
	fallback_data.radius = 16.0
	fallback_data.sprite_path = ""

	var elite := s1.spawn_pooled_enemy(fallback_data, Vector2(360.0, 0.0))
	assert_not_null(elite)
	elite.set_elite(true)
	await step_process_frames(2)
	assert_true(elite.is_elite())
	assert_true(elite.fallback_visual.visible)
	assert_almost_eq(elite.fallback_visual.scale.x, 2.0, 0.01)
	assert_almost_eq(elite.collision_radius, 16.0 * 1.65, 0.05)
	assert_almost_eq(elite.max_hp, 50.0 * 1.8 * 4.0, 0.1)

	elite.release_to_pool()
	await step_process_frames(2)

	# Re-acquire across pool: drain until we get a clean reset (or directly verify every re-acquired fallback enemy)
	var reused := s1.spawn_pooled_enemy(fallback_data, Vector2(360.0, 0.0))
	assert_not_null(reused)
	assert_false(reused.is_elite(), "Reused pooled enemy must reset _is_elite = false")
	assert_true(reused.fallback_visual.visible)
	assert_almost_eq(reused.fallback_visual.scale.x, 1.0, 0.01, "Reused fallback_visual scale must reset to 1.0")
	assert_almost_eq(reused.fallback_visual.scale.y, 1.0, 0.01)
	assert_almost_eq(reused.collision_radius, 16.0, 0.05, "Reused collision_radius must reset to base radius")
	assert_almost_eq(reused.max_hp, 50.0 * 1.8, 0.1, "Reused max_hp must equal 50 * 1.8 = 90 (no leftover 4x elite)")


# ==============================================================================
# Cluster 3: S1->S2 Carry-Over, Failure/Retry, S1 Alarm & S2 Elite Pacing
# ==============================================================================

func test_t5_dbn_06_s1_to_s2_carry_over_and_s2_defeat_retry_reset() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "t5_s1_amoled")
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "t5_s3_beam")
	SceneRouter.set_selected_difficulty("hard")

	SceneRouter.start_mission("s1")
	await step_process_frames(3)
	var s1 := get_tree().current_scene as S1RdCenterMission
	assert_not_null(s1)
	if s1 == null:
		return

	# Hard XP mult = 1.2 -> add_xp(1) yields xp=1, _xp_fraction=0.2
	s1.run_state.add_xp(1)
	assert_almost_eq(float(s1.run_state.get("_xp_fraction")), 0.2, 0.001)
	assert_true(s1.run_state.active_weapon_ids.has("weapon_s_beam"))

	s1.run_state.elapsed_time = s1.mission_data.duration_sec + 0.5
	await step_physics_frames(2)
	var htc := s1.get("_htc_m7_boss") as HtcM7Boss
	assert_not_null(htc)
	htc.take_damage(999999.0)
	await step_physics_frames(3)
	assert_eq(CampaignProgress.get_cleared_difficulties("s1"), ["hard"])

	var hatch := s1.get("_top_hatch") as ExitHallGate
	assert_not_null(hatch)
	assert_true(hatch.is_unlocked())
	s1.sam.global_position = hatch.global_position
	await step_physics_frames(4)
	await step_process_frames(3)

	var s2 := get_tree().current_scene as S2RdCenterMission
	assert_not_null(s2, "Hatch must transition to S2")
	if s2 == null:
		return
	assert_eq(s2.run_state.difficulty_id, "hard")
	assert_true(s2.run_state.active_weapon_ids.has("weapon_s_beam"), "S1->S2 must preserve weapon_s_beam")
	assert_almost_eq(s2.run_state.carried_spawn_interval, 0.85, 0.001, "S1->S2 must carry S1 wave 3 spawn_interval=0.85")
	assert_eq(s2.run_state.carried_max_active, 34, "S1->S2 must carry S1 wave 3 max_active=34")
	assert_almost_eq(float(s2.run_state.get("_xp_fraction")), 0.2, 0.001, "S1->S2 must preserve _xp_fraction")

	# Defeat Sam in S2 -> must NOT award S2 badge, must preserve S1 badge
	s2.sam.set("_invuln_timer", 0.0)
	s2.sam.take_damage(999999.0)
	await step_process_frames(3)
	var res := s2.get("_result_screen") as CanvasLayer
	assert_not_null(res)
	assert_true(res.visible, "Defeat ResultScreen must open on S2 death")
	assert_false(CampaignProgress.is_difficulty_cleared("s2", "hard"), "S2 defeat must NOT award S2 badge")
	assert_eq(CampaignProgress.get_cleared_difficulties("s1"), ["hard"], "S2 defeat must preserve S1 badge")

	# Click Retry -> fresh S2 must clear carried_* & _xp_fraction while preserving difficulty_id
	var retry_btn := res.get_node("%RetryButton") as Button
	retry_btn.pressed.emit()
	await step_process_frames(3)
	var s2_retry := get_tree().current_scene as S2RdCenterMission
	assert_not_null(s2_retry)
	if s2_retry != null:
		assert_eq(s2_retry.run_state.difficulty_id, "hard", "S2 Retry must preserve selected_difficulty 'hard'")
		assert_almost_eq(s2_retry.run_state.carried_spawn_interval, 0.0, 0.001, "S2 Retry must reset carried_spawn_interval")
		assert_eq(s2_retry.run_state.carried_max_active, 0, "S2 Retry must reset carried_max_active")
		assert_almost_eq(float(s2_retry.run_state.get("_xp_fraction")), 0.0, 0.001, "S2 Retry must reset _xp_fraction")
		assert_eq(s2_retry.run_state.level, 1)
		assert_eq(CampaignProgress.get_cleared_difficulties("s1"), ["hard"])
		assert_true(CampaignProgress.get_cleared_difficulties("s2").is_empty())


func test_t5_dbn_07_s1_alarm_phase_caps_and_zero_premature_elites() -> void:
	var expected_caps: Dictionary = {
		"easy": 22,
		"normal": 26,
		"hard": 32,
		"nightmare": 38
	}
	for diff_id: String in expected_caps.keys():
		SceneRouter.set_selected_difficulty(diff_id)
		var s1 := mount_scene("res://missions/s1_rd_center.tscn") as S1RdCenterMission
		await step_process_frames(2)
		# Dismiss splash and force ALARM_FIND_CROWBAR state cleanly
		var splash: Node = s1.get("_awakening_splash") as Node
		if splash != null and is_instance_valid(splash):
			splash.set("_is_active", false)
			var tw: Variant = splash.get("_anim_tween")
			if tw is Tween and (tw as Tween).is_valid():
				(tw as Tween).kill()
			splash.queue_free()
			s1.set("_awakening_splash", null)
		s1.set("_active_modal", "")
		get_tree().paused = false
		s1.set("_prologue_state", S1RdCenterMission.PrologueState.ALARM_FIND_CROWBAR)
		s1.sam.set_attacks_enabled(false)
		s1.set("_chaser_flock_timer", 99999.0)
		s1.run_state.elapsed_time = 0.0

		for _step: int in range(400):
			s1.call("_process_spawning", 0.1)

		assert_eq(s1.enemies_root.get_child_count(), int(expected_caps[diff_id]), "S1 alarm phase cap mismatch on %s" % diff_id)
		for child: Node in s1.enemies_root.get_children():
			if child is EnemyBase:
				assert_false((child as EnemyBase).is_elite(), "S1 alarm phase must spawn 0 premature elites on %s" % diff_id)
		await _free_node_clean(s1)


func test_t5_dbn_08_s2_112_5s_elite_counts_across_multiple_seeds_with_carried_s1_interval() -> void:
	for seed_val: int in [101, 202, 303, 404]:
		SceneRouter.set_selected_difficulty("nightmare")
		var s2 := mount_scene(S2_SCENE) as S2RdCenterMission
		await step_physics_frames(2)
		s2.run_state.rng_seed = seed_val
		(s2.get("_rng") as RandomNumberGenerator).seed = seed_val
		s2.run_state.carried_spawn_interval = 0.85
		s2.run_state.carried_max_active = 34
		s2.sam.set_attacks_enabled(false)
		s2.set("_chaser_flock_timer", 99999.0)

		var seen_elites: Dictionary = {}
		var t: float = 0.0
		var step_dt: float = 0.2
		while t < 112.0:
			s2.run_state.elapsed_time = t
			s2.call("_update_wave_index")
			s2.call("_process_spawning", step_dt)
			var non_elites: Array[EnemyBase] = []
			for child: Node in s2.enemies_root.get_children():
				if child is EnemyBase and is_instance_valid(child):
					var eb: EnemyBase = child as EnemyBase
					if eb.is_elite():
						seen_elites[eb.get_instance_id()] = true
					else:
						non_elites.append(eb)
			if s2.enemies_root.get_child_count() >= 10:
				for eb: EnemyBase in non_elites:
					eb.release_to_pool()
			t += step_dt

		assert_gte(seen_elites.size(), 3, "S2 (112.5s) Nightmare seed=%d with carried S1 interval must spawn >= 3 elites" % seed_val)
		assert_lte(seen_elites.size(), 4, "S2 (112.5s) Nightmare seed=%d with carried S1 interval must spawn <= 4 elites" % seed_val)
		await _free_node_clean(s2)


# ==============================================================================
# Bug 2 + Cluster 4: Save Corruption & Invalid complete_mission Edge Cases
# ==============================================================================

func test_t5_dbn_09_complete_mission_rejects_invalid_and_empty_ids() -> void:
	for bad_id: String in ["invalid_stage_99", "", "s11", "s19", "boss_neo"]:
		var ret: String = CampaignProgress.complete_mission(bad_id, "hard")
		assert_eq(ret, "", "complete_mission('%s') must return ''" % bad_id)
		assert_false(CampaignProgress.completed_missions.has(bad_id), "complete_mission('%s') must not pollute completed_missions" % bad_id)
		assert_false(CampaignProgress.completed_difficulties.has(bad_id), "complete_mission('%s') must not pollute completed_difficulties" % bad_id)
	assert_true(CampaignProgress.completed_missions.is_empty(), "completed_missions must stay empty after invalid mission IDs")
	assert_eq(CampaignProgress.unlocked_missions, ["s1"], "unlocked_missions must stay ['s1']")


func test_t5_dbn_10_save_corruption_types_versions_and_non_string_keys() -> void:
	# 1. completed_difficulties as Array, null, bool, int
	for bad_val: String in ["[]", "null", "true", "42"]:
		_write_raw_save('{"save_version":1,"unlocked_missions":["s1"],"completed_difficulties":%s}' % bad_val)
		CampaignProgress.load_from_disk()
		assert_eq(get_errors().size(), 0, "Corrupt completed_difficulties=%s must not emit script errors" % bad_val)
		assert_true(CampaignProgress.completed_difficulties.is_empty())

	# 2. Unsorted / mixed-type arrays (checked before save_version warnings)
	_write_raw_save('{"save_version":1,"completed_difficulties":{"s1":["nightmare",123,null,"easy","nightmare","bad"]}}')
	CampaignProgress.load_from_disk()
	assert_eq(get_errors().size(), 0)
	assert_eq(CampaignProgress.get_cleared_difficulties("s1"), ["easy", "nightmare"], "Must sort canonically and strip non-strings/dupes")

	# 3. Non-string dictionary keys passed directly to _sanitize_completed_difficulties
	var sanitized: Dictionary = CampaignProgress.call("_sanitize_completed_difficulties", {
		123: ["hard"],
		null: ["easy"],
		"s1": ["nightmare", "easy"],
		"s15": ["hard"]
	}) as Dictionary
	assert_eq(sanitized.keys(), ["s1"])
	assert_eq(sanitized["s1"], ["easy", "nightmare"])
	assert_eq(get_errors().size(), 0)

	# 4. save_version: 1.5 (rejected > 1), 0 & -3 (migrated safely to 1)
	_write_raw_save('{"save_version":1.5,"unlocked_missions":["s1","s2"],"completed_difficulties":{"s1":["hard"]}}')
	assert_true(SaveManager.load_save().is_empty(), "save_version=1.5 > 1 must be rejected cleanly")

	for old_ver: String in ["0", "-3"]:
		_write_raw_save('{"save_version":%s,"unlocked_missions":["s1","s2"],"completed_difficulties":{"s1":["hard"]}}' % old_ver)
		var loaded: Dictionary = SaveManager.load_save()
		assert_eq(int(loaded.get("save_version", -1)), 1, "save_version=%s must migrate safely to 1" % old_ver)
		CampaignProgress.load_from_disk()
		assert_eq(CampaignProgress.get_cleared_difficulties("s1"), ["hard"])


# ==============================================================================
# Bug 3 & Bug 4 + Cluster 5: UI Edge Cases & Focus Containment
# ==============================================================================

func test_t5_dbn_11_main_menu_confirm_overlay_focus_containment() -> void:
	CampaignProgress.complete_mission("s1", "normal")
	var mm := mount_scene("res://ui/menus/main_menu.tscn") as Control
	await step_process_frames(2)

	var new_btn := mm.get_node("%NewGameButton") as Button
	var continue_btn := mm.get_node("%ContinueButton") as Button
	var overlay := mm.get_node("%ConfirmNewGameOverlay") as Control
	var cancel_btn := mm.get_node("%CancelNewGameButton") as Button
	var confirm_btn := mm.get_node("%ConfirmNewGameButton") as Button

	new_btn.pressed.emit()
	await step_process_frames(2)
	assert_true(overlay.visible)
	assert_eq(get_viewport().gui_get_focus_owner(), cancel_btn, "Opening overlay must focus CancelNewGameButton")
	assert_eq(continue_btn.focus_mode, Control.FOCUS_NONE, "Background buttons must be unfocusable while ConfirmNewGameOverlay is open")

	for action_name: String in ["ui_down", "ui_up", "ui_left", "ui_right", "ui_focus_next", "ui_focus_prev"]:
		InputSim.tap_action_event(get_tree(), action_name)
		await step_process_frames(1)
		var owner: Control = get_viewport().gui_get_focus_owner()
		assert_true(
			owner == cancel_btn or owner == confirm_btn,
			"Action '%s' must not escape ConfirmNewGameOverlay (got focus=%s)" % [action_name, owner.name if owner != null else "null"]
		)

	cancel_btn.pressed.emit()
	await step_process_frames(2)
	assert_false(overlay.visible)
	assert_eq(continue_btn.focus_mode, Control.FOCUS_ALL, "Closing overlay must restore background button focus_mode")


func test_t5_dbn_12_mission_select_follow_focus_badges_live_signal_and_disconnect() -> void:
	CampaignProgress.unlock_all_missions()
	for diff_id: String in ["easy", "normal", "hard", "nightmare"]:
		CampaignProgress.complete_mission("s1", diff_id)

	var ms := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(3)
	var scroll := ms.get_node("%MissionScroll") as ScrollContainer
	assert_not_null(scroll)
	assert_true(scroll.follow_focus, "MissionScroll.follow_focus must be true")

	var play_btns: Array = ms.get("_play_buttons") as Array
	assert_eq(play_btns.size(), 18)
	var s5_play := play_btns[4] as Button
	s5_play.grab_focus()
	await step_process_frames(3)
	assert_lte(s5_play.get_global_rect().end.y, scroll.get_global_rect().end.y + 1.0, "Focused S5 PlayButton must be scrolled inside MissionScroll viewport")
	var grid_for_scroll := ms.get_node("%MissionGrid") as GridContainer
	scroll.ensure_control_visible(grid_for_scroll.get_child(grid_for_scroll.get_child_count() - 1) as Control)
	await step_process_frames(2)
	assert_gt(scroll.scroll_horizontal, 0, "Ensuring right-most generation card visible must scroll MissionScroll horizontally")

	# Verify focus_neighbor_* loop
	var back_btn := ms.get_node("%BackButton") as Button
	assert_false(back_btn.focus_neighbor_bottom.is_empty())
	assert_false(s5_play.focus_neighbor_bottom.is_empty())

	# Verify BadgeEasy..BadgeNightmare label min width <= pill width across 0.9 / 1.0 / 1.15
	for sc: float in [0.9, 1.0, 1.15]:
		CampaignProgress.update_settings({"font_scale": sc})
		await step_process_frames(2)
		var grid := ms.get_node("%MissionGrid") as GridContainer
		var s1_card := grid.get_child(0)
		for b_name: String in ["BadgeEasy", "BadgeNormal", "BadgeHard", "BadgeNightmare"]:
			var pill := s1_card.find_child(b_name, true, false) as Control
			assert_not_null(pill)
			var lbl := pill.find_child("BadgeLabel", true, false) as Label
			assert_not_null(lbl)
			assert_lte(lbl.get_combined_minimum_size().x, pill.size.x + 0.5, "%s label clipped inside pill at font_scale=%.2f" % [b_name, sc])

	# Live progress_changed rebuilds cards while mounted
	var grid_live := ms.get_node("%MissionGrid") as GridContainer
	var s2_hard_before: Color = (grid_live.get_child(1).find_child("BadgeHard", true, false).find_child("BadgeLabel", true, false) as Label).get_theme_color("font_color")
	CampaignProgress.complete_mission("s2", "hard")
	await step_process_frames(2)
	var s2_hard_after: Color = (grid_live.get_child(1).find_child("BadgeHard", true, false).find_child("BadgeLabel", true, false) as Label).get_theme_color("font_color")
	assert_ne(s2_hard_after, s2_hard_before, "Live progress_changed must update S2 BadgeHard while MissionSelect is mounted")

	# _exit_tree() disconnect verification
	var cb := Callable(ms, "_on_progress_changed")
	assert_true(CampaignProgress.progress_changed.is_connected(cb))
	await _free_node_clean(ms)
	assert_false(CampaignProgress.progress_changed.is_connected(cb), "MissionSelect._exit_tree() must disconnect progress_changed")


func test_t5_dbn_13_pause_menu_live_gameplay_first_open_09_10_115_and_esc_toggle() -> void:
	_unlock_all_18_perms()
	for sc: float in [0.9, 1.0, 1.15]:
		CampaignProgress.update_settings({"font_scale": sc})
		var s1 := mount_s1_active_combat()
		await step_physics_frames(2)
		var catalog_runs: Array[RunUpgradeData] = CampaignCatalog.get_run_upgrades()
		for i: int in range(mini(8, catalog_runs.size())):
			s1.run_state.apply_run_upgrade(catalog_runs[i].id)

		# Live gameplay first-open via Esc (pause_game) without prior warmup
		InputSim.tap_action_event(get_tree(), "pause_game")
		await step_process_frames(3)
		var pm := s1.get("_pause_menu") as CanvasLayer
		assert_not_null(pm)
		assert_true(pm.visible, "PauseMenu must open on live Esc at font_scale=%.2f" % sc)
		assert_true(get_tree().paused)

		var body_scroll := pm.get_node("%BodyScroll") as ScrollContainer
		assert_true(body_scroll.follow_focus, "PauseMenu BodyScroll.follow_focus must be true")

		(pm.get_node("%SettingsToggleButton") as Button).pressed.emit()
		await step_process_frames(3)
		var shake_chk := pm.get_node("%PauseReduceShakeCheck") as CheckBox
		var unchecked_icon: Texture2D = shake_chk.get_theme_icon("unchecked")
		assert_not_null(unchecked_icon)
		assert_gt(unchecked_icon.get_width(), 0)
		assert_gt(unchecked_icon.get_height(), 0)

		shake_chk.grab_focus()
		await step_process_frames(3)
		assert_lte(shake_chk.get_global_rect().end.y, body_scroll.get_global_rect().end.y + 1.0, "Focused PauseReduceShakeCheck must auto-scroll into BodyScroll at %.2f" % sc)

		var main_panel := pm.get_node("%MainPanel") as PanelContainer
		var r: Rect2 = main_panel.get_global_rect()
		assert_lte(r.end.x, 540.5, "PauseMenu MainPanel right <= 540 at %.2f" % sc)
		assert_lte(r.end.y, 960.5, "PauseMenu MainPanel bottom <= 960 at %.2f" % sc)
		assert_true(UiInspector.find_zero_size_visible_controls(pm).is_empty())

		# Esc toggle closes PauseMenu and resumes gameplay
		InputSim.tap_action_event(get_tree(), "pause_game")
		await step_process_frames(2)
		assert_false(pm.visible, "Second Esc must close PauseMenu at %.2f" % sc)
		assert_false(get_tree().paused, "Second Esc must unpause SceneTree at %.2f" % sc)
		await _free_node_clean(s1)


func test_t5_dbn_14_settings_menu_dpitexture_scroll_live_font_switch_and_sam_profile_18_perms() -> void:
	# 1. SettingsMenu DPITexture, follow_focus, and live 0.9 <-> 1.15 switching
	var sm := mount_scene("res://ui/menus/settings_menu.tscn") as Control
	await step_process_frames(3)
	var scroll := sm.get_node("MarginContainer/VBox/CenterPanel/ScrollContainer") as ScrollContainer
	assert_not_null(scroll)
	assert_true(scroll.follow_focus, "SettingsMenu ScrollContainer.follow_focus must be true")

	for chk_path: String in ["%ShowDamageCheck", "%ReduceFlashCheck", "%ReduceShakeCheck", "%AutoPauseCheck"]:
		var chk := sm.get_node(chk_path) as CheckBox
		var icon_tex: Texture2D = chk.get_theme_icon("unchecked")
		assert_not_null(icon_tex, "%s unchecked icon must exist" % chk_path)
		assert_gt(icon_tex.get_width(), 0)
		assert_gt(icon_tex.get_height(), 0)

	var font_opt := sm.get_node("%FontScaleOption") as OptionButton
	font_opt.select(0)
	font_opt.item_selected.emit(0)
	await step_process_frames(2)
	assert_almost_eq(CampaignProgress.get_font_scale(), 0.9, 0.01)

	font_opt.select(2)
	font_opt.item_selected.emit(2)
	await step_process_frames(2)
	assert_almost_eq(CampaignProgress.get_font_scale(), 1.15, 0.01)

	font_opt.select(0)
	font_opt.item_selected.emit(0)
	await step_process_frames(2)
	assert_almost_eq(CampaignProgress.get_font_scale(), 0.9, 0.01)

	font_opt.select(2)
	font_opt.item_selected.emit(2)
	await step_process_frames(2)
	assert_almost_eq(CampaignProgress.get_font_scale(), 1.15, 0.01)
	assert_lte(sm.get_combined_minimum_size().x, 540.0)
	await _free_node_clean(sm)

	# 2. SamProfile at font_scale=1.15 with all 18 permanent upgrades unlocked
	_unlock_all_18_perms()
	CampaignProgress.update_settings({"font_scale": 1.15})
	var sp := mount_scene("res://ui/menus/sam_profile.tscn") as Control
	await step_process_frames(3)
	assert_lte(sp.get_combined_minimum_size().x, 540.0)
	var perm_list := sp.get_node("%PermanentUpgradeList") as VBoxContainer
	assert_eq(perm_list.get_child_count(), 18, "SamProfile must render all 18 unlocked permanent upgrade cards")
	for lbl: Label in UiInspector.collect_labels(sp):
		if lbl.is_visible_in_tree():
			assert_lte(lbl.get_global_rect().end.x, 540.5, "SamProfile label overflowed 540px: %s" % lbl.text)
	assert_true(UiInspector.find_zero_size_visible_controls(sp).is_empty())
