extends TestBase

## Tier 5 Adversarial Probes — S6–S27 Campaign, Scaling, Sam Combat/Evolution, & Anti-Soft-Lock
## Covers:
##  1. CampaignScaler boundary, unknown/empty IDs, all 18 canonical IDs, S1–S5 1.0x invariant,
##     strict monotonicity (stage_tier 6..18 & perm power score 0..17), caps (<=160, >=0.14).
##  2. EnemyBase pooled reuse non-compounding, order-independence of curse vs campaign multipliers,
##     _campaign_hp_mult never clamped to 2.5x, and invalid multiplier guards.
##  3. SamPlayer S6/S7 passive stats & zero active dash/parry across InputMap/HUD/TouchJoystick/Audio,
##     is_boss_attack filtering (Privacy Display vs Titanium Shield vs regular hits),
##     and EnemyProjectile pool reset of is_boss_projectile.
##  4. SamPlayer live mid-run refresh_visual_loadout() across lv1->lv2_s6->lv2_s7->lv2_s9->lv2_full->lv3
##     and crowbar->s_beam->s_pen with zero WeaponVisualSprite overlap on lv1+crowbar.
##  5. S6–S27 Mission Integrity & Anti-Soft-Lock Probes:
##     - S6 single MekongFruitBoat & single OldManBoatNpc (no duplicate landmark spawns).
##     - S9, S21 & S25 pickup/chip obstacle clearance (_is_point_in_obstacle == false near obstacles).
##     - S20LockedChest pre-S22 locked, post-S22 unlocked, replay idempotency.
##     - S22->S1 Return Ceremony isolation (completes s22 without corrupting s1 or spawning HTC M7)
##       and SceneRouter flag reset on go_to_main_menu() / start_mission("s1").
##     - S25 first-clear 65% HP vs replay 100% HP, <=60% asymmetric boss HP chip drop & non-lethal
##       pacify_and_restore() even on replay after neo_memory_chip_held is true.
##     - GameHUD EN/KO localization on update_boss_bar(), update_beacon_indicator(), update_skill_pips().
##  6. Additional edge cases: S27 boss multi-phase & boss-damage tagging, SPenWeapon 4th-shot/combo,
##     GalaxyAiDroneWeapon vulnerability mark expiry/cleanup, and SaveManager legacy pre-S27 load.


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


func _dismiss_chest_modal_fast(mission: Node) -> void:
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
			CampaignProgress.claim_permanent_upgrade(gen.permanent_upgrade_id, "t5_adv_%s_%s" % [tag, sid])
		CampaignProgress.complete_mission(sid, "normal")


func _get_all_perm_ids() -> Array[String]:
	var out: Array[String] = []
	for gen: GenerationData in CampaignCatalog.get_generations():
		if not gen.permanent_upgrade_id.is_empty():
			out.append(gen.permanent_upgrade_id)
	return out


func _collect_nodes_of_script(root: Node, target_script: Script, out: Array[Node]) -> void:
	if root == null:
		return
	if root.get_script() == target_script:
		out.append(root)
	for child: Node in root.get_children():
		_collect_nodes_of_script(child, target_script, out)


# ==============================================================================
# 1. CampaignScaler & EnemyBase Stress / Boundary Probes
# ==============================================================================

func test_t5_01_campaign_scaler_unknown_empty_and_s1_s5_invariant() -> void:
	var all_perms: Array[String] = _get_all_perm_ids()

	# Unknown / empty / forbidden s11..s19 IDs fall back safely to tier 1 & 1.0x
	for bad_id: String in ["", "unknown_stage", "s0", "s11", "s15", "s19", "s28", "S27"]:
		assert_eq(CampaignScaler.get_stage_tier(bad_id), 1, "Invalid mission '%s' must default to tier 1" % bad_id)
		assert_almost_eq(CampaignScaler.get_enemy_hp_multiplier(bad_id, all_perms), 1.0, 0.0001)
		assert_almost_eq(CampaignScaler.get_boss_hp_multiplier(bad_id, all_perms), 1.0, 0.0001)
		assert_almost_eq(CampaignScaler.get_enemy_damage_multiplier(bad_id, all_perms), 1.0, 0.0001)
		assert_almost_eq(CampaignScaler.get_spawn_rate_multiplier(bad_id, all_perms), 1.0, 0.0001)

	# All 18 canonical IDs map to exact stage_tier 1..18
	var expected: Array[String] = [
		"s1", "s2", "s3", "s4", "s5", "s6", "s7", "s8", "s9", "s10",
		"s20", "s21", "s22", "s23", "s24", "s25", "s26", "s27"
	]
	assert_eq(CampaignCatalog.GENERATION_SEQUENCE.size(), 18)
	for idx: int in range(expected.size()):
		assert_eq(CampaignScaler.get_stage_tier(expected[idx]), idx + 1)

	# Power score: 0 perms, duplicates + unknown, and max p=17.0
	var empty_perms: Array[String] = []
	assert_almost_eq(CampaignScaler.compute_upgrade_power_score(empty_perms), 0.0, 0.0001)
	var dup_perms: Array[String] = ["perm_s3_s_beam", "perm_s3_s_beam", "perm_unknown_xyz", "perm_s23_nightography"]
	assert_almost_eq(CampaignScaler.compute_upgrade_power_score(dup_perms), 2.0, 0.0001, "Duplicates & unknown perm IDs must not inflate power score")
	assert_almost_eq(CampaignScaler.compute_upgrade_power_score(all_perms), 17.0, 0.0001, "All 18-stage perm weights must sum to exact 17.0")

	# S1-S5 1.0x invariant holds across 0, mid, and max p=17.0
	var mid_perms: Array[String] = ["perm_s2_slim_design", "perm_s3_s_beam", "perm_s6_curved_display", "perm_s10_powershare"]
	for s_early: String in ["s1", "s2", "s3", "s4", "s5"]:
		for subset: Array[String] in [empty_perms, mid_perms, all_perms]:
			assert_almost_eq(CampaignScaler.get_enemy_hp_multiplier(s_early, subset), 1.0, 0.0001)
			assert_almost_eq(CampaignScaler.get_boss_hp_multiplier(s_early, subset), 1.0, 0.0001)
			assert_almost_eq(CampaignScaler.get_enemy_damage_multiplier(s_early, subset), 1.0, 0.0001)
			assert_almost_eq(CampaignScaler.get_spawn_rate_multiplier(s_early, subset), 1.0, 0.0001)


func test_t5_02_campaign_scaler_strict_monotonicity_and_caps() -> void:
	var zero_perms: Array[String] = []
	var mid_perms: Array[String] = ["perm_s2_slim_design", "perm_s3_s_beam", "perm_s6_curved_display", "perm_s9_dual_aperture", "perm_s20_120hz"]
	var max_perms: Array[String] = _get_all_perm_ids()
	var late_ids: Array[String] = ["s6", "s7", "s8", "s9", "s10", "s20", "s21", "s22", "s23", "s24", "s25", "s26", "s27"]

	for subset: Array[String] in [zero_perms, mid_perms, max_perms]:
		var prev_ehp: float = 1.0
		var prev_bhp: float = 1.0
		var prev_dmg: float = 1.0
		var prev_spw: float = 1.0
		for sid: String in late_ids:
			var ehp: float = CampaignScaler.get_enemy_hp_multiplier(sid, subset)
			var bhp: float = CampaignScaler.get_boss_hp_multiplier(sid, subset)
			var dmg: float = CampaignScaler.get_enemy_damage_multiplier(sid, subset)
			var spw: float = CampaignScaler.get_spawn_rate_multiplier(sid, subset)
			assert_gt(ehp, prev_ehp, "enemy_hp_mult must increase strictly at %s" % sid)
			assert_gt(bhp, prev_bhp, "boss_hp_mult must increase strictly at %s" % sid)
			assert_gte(dmg, prev_dmg)
			assert_lte(dmg, 7.50, "enemy_dmg_mult must stay <= 7.50")
			assert_gte(spw, prev_spw)
			assert_lte(spw, 2.85, "spawn_rate_mult must stay <= 2.85")
			prev_ehp = ehp
			prev_bhp = bhp
			prev_dmg = dmg
			prev_spw = spw

	# Strict monotonicity across p = 0 < mid < max at every late stage
	for sid: String in late_ids:
		assert_gt(CampaignScaler.get_enemy_hp_multiplier(sid, mid_perms), CampaignScaler.get_enemy_hp_multiplier(sid, zero_perms))
		assert_gt(CampaignScaler.get_enemy_hp_multiplier(sid, max_perms), CampaignScaler.get_enemy_hp_multiplier(sid, mid_perms))
		assert_gt(CampaignScaler.get_boss_hp_multiplier(sid, mid_perms), CampaignScaler.get_boss_hp_multiplier(sid, zero_perms))
		assert_gt(CampaignScaler.get_boss_hp_multiplier(sid, max_perms), CampaignScaler.get_boss_hp_multiplier(sid, mid_perms))

	# Cap stress probes
	assert_lte(CampaignScaler.get_max_active_cap(999, 5.0, 5.0, "s27", max_perms), 160, "max_active_cap must clamp to <= 160")
	assert_eq(CampaignScaler.get_max_active_cap(999, 5.0, 5.0, "s27", max_perms), 160)
	assert_gte(CampaignScaler.get_max_active_cap(0, 0.0, -5.0, "s6", zero_perms), 1)
	assert_gte(CampaignScaler.get_spawn_interval(0.01, 5.0, 5.0, "s27", max_perms), 0.14, "spawn_interval must clamp >= 0.14")
	assert_almost_eq(CampaignScaler.get_spawn_interval(0.01, 5.0, 5.0, "s27", max_perms), 0.14, 0.0001)
	assert_gte(CampaignScaler.get_spawn_interval(-1.0, 0.0, 0.0, "s1", zero_perms), 0.14)


func test_t5_03_enemy_base_pooling_non_compounding_and_order_independence() -> void:
	var pool_root := Node2D.new()
	mount_node(pool_root)
	var enemy_scene: PackedScene = load("res://actors/enemies/enemy_base.tscn") as PackedScene
	var pool := ObjectPool.new(enemy_scene, pool_root, 0)
	pool.prewarm(2)

	var data := CampaignCatalog.get_enemy("enemy_ip_sentinel")
	assert_not_null(data)

	# Order A: diff -> campaign (8.7x > 2.5x) -> curse (2.2x)
	var e1 := pool.acquire() as EnemyBase
	e1.setup(data, null)
	e1.apply_difficulty_multipliers(1.8, 1.25, 1.6)
	e1.apply_campaign_multipliers(8.7, 1.6)
	e1.apply_curse_multiplier(2.2)

	# Order B: curse (2.2x) -> campaign (8.7x) -> diff
	var e2 := pool.acquire() as EnemyBase
	e2.setup(data, null)
	e2.apply_curse_multiplier(2.2)
	e2.apply_campaign_multipliers(8.7, 1.6)
	e2.apply_difficulty_multipliers(1.8, 1.25, 1.6)

	var expected_hp: float = data.max_hp * 2.2 * 1.8 * 8.7
	assert_almost_eq(float(e1.get("_campaign_hp_mult")), 8.7, 0.0001, "_campaign_hp_mult must NEVER be clamped to 2.5x")
	assert_almost_eq(e1.max_hp, expected_hp, 0.05)
	assert_almost_eq(e1.max_hp, e2.max_hp, 0.01, "Curse & campaign multiplier order must be commutative")
	assert_almost_eq(float(e1.get("_campaign_dmg_mult")), float(e2.get("_campaign_dmg_mult")), 0.0001)

	# Invalid multiplier guards
	e2.apply_campaign_multipliers(NAN, -3.0)
	assert_almost_eq(float(e2.get("_campaign_hp_mult")), 1.0, 0.0001)
	assert_almost_eq(float(e2.get("_campaign_dmg_mult")), 1.0, 0.0001)
	e2.apply_campaign_multipliers(INF, 0.0)
	assert_almost_eq(float(e2.get("_campaign_hp_mult")), 1.0, 0.0001)

	# Repeated pool release/re-acquire must NOT compound multipliers or vulnerability marks
	e1.apply_vulnerability_mark(1.15, 4.0)
	for _cycle: int in range(5):
		pool.release(e1)
		assert_almost_eq(float(e1.get("_campaign_hp_mult")), 1.0, 0.0001)
		assert_almost_eq(float(e1.get("_campaign_dmg_mult")), 1.0, 0.0001)
		assert_almost_eq(float(e1.get("_vulnerability_mult")), 1.0, 0.0001)
		e1 = pool.acquire() as EnemyBase
		e1.setup(data, null)
		assert_almost_eq(e1.max_hp, data.max_hp, 0.01, "Pooled enemy max_hp must reset cleanly without compounding")
		assert_almost_eq(float(e1.get("_campaign_hp_mult")), 1.0, 0.0001)
		assert_almost_eq(float(e1.get("_hp_mult")), 1.0, 0.0001)
		assert_almost_eq(float(e1.get("_diff_hp_mult")), 1.0, 0.0001)
	pool.clear()


# ==============================================================================
# 2. SamPlayer Combat & Evolution Edge Cases
# ==============================================================================

func test_t5_04_sam_s6_s7_passives_and_zero_active_dash_parry() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s6_curved_display", "t5_passive_s6")
	CampaignProgress.claim_permanent_upgrade("perm_s7_dual_pixel", "t5_passive_s7")

	var rs := RunState.new()
	rs.reset_for_mission("s8", 5001)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.setup(rs, Vector2(900.0, 600.0))
	sam.set_attacks_enabled(false)

	var stats: Dictionary = sam._get_stats()
	assert_false(stats.has("parry_unlocked"), "StatCalculator must not expose parry_unlocked")
	assert_false(stats.has("airdash_unlocked"), "StatCalculator must not expose airdash_unlocked")
	assert_almost_eq(float(stats.get("arc_bonus_deg", 0.0)), 245.0, 0.01)
	assert_almost_eq(float(stats.get("armor", 0.0)), 2.0, 0.01)
	assert_almost_eq(float(stats.get("max_hp", 0.0)), 225.0 * CampaignScaler.get_player_hp_multiplier("s8"), 0.05)
	assert_almost_eq(float(stats.get("range_multiplier", 0.0)), 1.12, 0.001)
	assert_almost_eq(float(stats.get("attack_speed", 0.0)), 1.12, 0.001)
	assert_almost_eq(float(stats.get("move_speed", 0.0)), 185.0 * 1.15, 0.05)
	assert_almost_eq(float(stats.get("crit_chance", 0.0)), 0.04, 0.001)
	assert_almost_eq(float(stats.get("invuln_bonus_sec", 0.0)), 0.15, 0.001)

	assert_false(sam.has_method("trigger_dash"))
	assert_false(sam.has_method("trigger_parry"))
	assert_false(sam.has_signal("dash_triggered"))
	assert_false(sam.has_signal("parry_triggered"))
	assert_false(InputMap.has_action("dash"))
	assert_false(InputMap.has_action("parry"))

	var skill_states: Dictionary = sam.get_defense_skill_states()
	assert_false(skill_states.has("parry_unlocked"))
	assert_false(skill_states.has("airdash_unlocked"))
	assert_false(skill_states.has("dash_cd"))
	assert_false(skill_states.has("parry_cd"))

	var clips: Variant = AudioManager.get("_clips")
	assert_true(clips is Dictionary)
	assert_false((clips as Dictionary).has("airdash"), "AudioManager must remove active airdash clip")
	assert_true((clips as Dictionary).has("parry_deflect"), "AudioManager must preserve parry_deflect for Titanium Shield")

	var joy := TouchJoystick.new()
	mount_node(joy)
	assert_false(joy.has_signal("dash_pressed"))
	assert_false(joy.has_signal("parry_pressed"))
	assert_false(joy.has_method("update_skill_states"))
	assert_null(joy.find_child("ParryTouchButton", true, false))
	assert_null(joy.find_child("DashTouchButton", true, false))


func test_t5_05_sam_boss_attack_filtering_phase_buffer_and_titanium_shield() -> void:
	# Isolate Titanium Shield + S26 Phase Buffer (Bộ Đệm Pha Ngắn)
	CampaignProgress.claim_permanent_upgrade("perm_s25_titanium_shield", "t5_ti")
	CampaignProgress.claim_permanent_upgrade("perm_s26_privacy_display", "t5_priv")

	var rs := RunState.new()
	rs.reset_for_mission("s26", 5002)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.setup(rs, Vector2(900.0, 600.0))
	sam.set_attacks_enabled(false)

	var armor: float = float(sam._get_stats().get("armor", 0.0))
	assert_almost_eq(armor, 3.0, 0.01)
	assert_almost_eq(float(sam._get_stats().get("invuln_bonus_sec", 0.0)), 0.45, 0.01)

	# 1. Non-boss attack (is_boss_attack=false) must NOT trigger Titanium Shield, and sets 1.00s Phase Buffer i-frames
	var hp_0: float = rs.hp
	sam.take_damage(30.0, Vector2.ZERO, false)
	assert_almost_eq(hp_0 - rs.hp, maxf(1.0, 30.0 - armor), 0.05, "Regular hit must bypass Titanium Shield")
	assert_almost_eq(float(sam.get("_invuln_timer")), 1.00, 0.02, "S26 Phase Buffer must set 1.00s i-frames")
	assert_almost_eq(float(sam.get("_titanium_shield_cd")), 0.0, 0.001)

	# 2. Follow-up boss hit during Phase Buffer i-frames deals 0 damage and does not consume Titanium Shield
	var hp_1: float = rs.hp
	sam.take_damage(100.0, Vector2.ZERO, true)
	assert_almost_eq(rs.hp, hp_1, 0.001, "Boss hit during Phase Buffer i-frames must deal 0 damage")
	assert_almost_eq(float(sam.get("_titanium_shield_cd")), 0.0, 0.001)

	# 3. Once i-frames expire, boss hit triggers Titanium Shield (50% before armor, 5.0s CD) + 1.00s Phase Buffer i-frames
	sam.set("_invuln_timer", 0.0)
	sam.take_damage(100.0, Vector2.ZERO, true)
	var expected_ti_dmg: float = maxf(1.0, 100.0 * 0.50 - armor)
	assert_almost_eq(hp_1 - rs.hp, expected_ti_dmg, 0.05, "Titanium Shield must halve boss hit before armor")
	assert_almost_eq(float(sam.get("_titanium_shield_cd")), 5.0, 0.001)
	assert_almost_eq(float(sam.get("_invuln_timer")), 1.00, 0.02)

	# 4. Next boss hit while Titanium is on CD (after i-frames expire) deals full unmitigated boss hit minus armor
	var hp_2: float = rs.hp
	sam.set("_invuln_timer", 0.0)
	sam.take_damage(100.0, Vector2.ZERO, true)
	assert_almost_eq(hp_2 - rs.hp, maxf(1.0, 100.0 - armor), 0.05, "Boss hit while Titanium Shield is on CD must deal full boss damage minus armor")

	# 6. EnemyProjectile pool recycling must clear is_boss_projectile
	var proj := preload("res://combat/projectiles/enemy_projectile.tscn").instantiate() as EnemyProjectile
	mount_node(proj)
	proj.setup(Vector2.ZERO, Vector2.RIGHT, 20.0, 200.0, true)
	assert_true(proj.is_boss_projectile)
	proj.deactivate()
	assert_false(proj.is_boss_projectile, "EnemyProjectile.deactivate() must reset is_boss_projectile")
	proj.activate()
	assert_false(proj.is_boss_projectile, "EnemyProjectile.activate() must reset is_boss_projectile")


func test_t5_06_sam_live_midrun_visual_loadout_and_weapon_non_overlap() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s6", 5003)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.setup(rs, Vector2(900.0, 600.0))
	sam.set_attacks_enabled(false)

	# Base LV1 + Crowbar: legacy baked sheet + WeaponVisualSprite hidden (zero overlap)
	assert_eq(sam.get_armor_tier(), "lv1")
	assert_eq(sam.get_held_weapon_visual(), "crowbar")
	assert_eq(sam.sprite.texture.resource_path, SamPlayer.SAM_SHEET_PATH)
	assert_false(sam.weapon_visual_sprite.visible, "WeaponVisualSprite must be hidden on lv1 + crowbar")

	# Live mid-run armor progression via permanent_upgrade_unlocked signal
	var armor_steps: Array[Array] = [
		["perm_s6_curved_display", "lv2_s6", SamPlayer.ARMOR_SHEET_PATHS["lv2_s6"]],
		["perm_s7_dual_pixel", "lv2_s7", SamPlayer.ARMOR_SHEET_PATHS["lv2_s7"]],
		["perm_s9_dual_aperture", "lv2_s9", SamPlayer.ARMOR_SHEET_PATHS["lv2_s9"]],
		["perm_s10_powershare", "lv2_full", SamPlayer.ARMOR_SHEET_PATHS["lv2_full"]],
		["perm_s22_armor_combo", "lv3", SamPlayer.ARMOR_SHEET_PATHS["lv3"]]
	]
	for step: Array in armor_steps:
		var perm_id: String = str(step[0])
		var expected_tier: String = str(step[1])
		var expected_sheet: String = str(step[2])
		CampaignProgress.claim_permanent_upgrade(perm_id, "t5_vis_%s" % perm_id)
		await step_process_frames(2)
		assert_eq(sam.get_armor_tier(), expected_tier)
		assert_eq(sam.sprite.texture.resource_path, expected_sheet, "Armor sheet must live-update for %s" % expected_tier)
		assert_true(sam.weapon_visual_sprite.visible, "WeaponVisualSprite must render separate held weapon on %s" % expected_tier)
		assert_eq(sam.weapon_visual_sprite.texture.resource_path, SamPlayer.HELD_WEAPON_SHEET_PATHS["crowbar"])

	# Live mid-run weapon progression: crowbar -> s_beam -> s_pen
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "t5_vis_s_beam")
	await step_process_frames(2)
	assert_eq(sam.get_held_weapon_visual(), "s_beam")
	assert_eq(sam.weapon_visual_sprite.texture.resource_path, SamPlayer.HELD_WEAPON_SHEET_PATHS["s_beam"])

	CampaignProgress.claim_permanent_upgrade("perm_s21_s_pen", "t5_vis_s_pen")
	await step_process_frames(2)
	assert_eq(sam.get_held_weapon_visual(), "s_pen")
	assert_eq(sam.weapon_visual_sprite.texture.resource_path, SamPlayer.HELD_WEAPON_SHEET_PATHS["s_pen"])

	# Verify frame, flip_h, scale, offset sync on transient attack animation, then revert to s_pen
	sam.call("_trigger_attack_animation", Vector2.LEFT, "s_beam")
	assert_eq(sam.get_held_weapon_visual(), "s_beam")
	assert_true(sam.sprite.flip_h)
	assert_eq(sam.weapon_visual_sprite.flip_h, sam.sprite.flip_h)
	assert_eq(sam.weapon_visual_sprite.frame, sam.sprite.frame)
	assert_eq(sam.weapon_visual_sprite.scale, sam.sprite.scale)
	assert_eq(sam.weapon_visual_sprite.offset, sam.sprite.offset)
	await step_physics_frames(30)
	assert_eq(sam.get_held_weapon_visual(), "s_pen", "Transient attack override must revert to s_pen after 0.44s")
	assert_eq(sam.weapon_visual_sprite.texture.resource_path, SamPlayer.HELD_WEAPON_SHEET_PATHS["s_pen"])


# ==============================================================================
# 3. S6–S27 Mission Integrity & Anti-Soft-Lock Probes
# ==============================================================================

func test_t5_07_s6_single_boat_and_old_man_no_duplicate_landmarks() -> void:
	_unlock_through("s6", "t5_s6_dup")
	var s6 := mount_scene("res://missions/s6_mekong_floating_market.tscn") as S6MekongFloatingMarketMission
	assert_not_null(s6)
	await step_process_frames(2)
	await _dismiss_dialogue_fast(s6)

	var boats: Array[Node] = []
	var old_men: Array[Node] = []
	_collect_nodes_of_script(s6, MekongFruitBoat, boats)
	_collect_nodes_of_script(s6, OldManBoatNpc, old_men)

	assert_eq(boats.size(), 1, "S6 must instantiate EXACTLY 1 MekongFruitBoat (no duplicate _build_mission_landmarks() spawn)")
	assert_eq(old_men.size(), 1, "S6 must instantiate EXACTLY 1 OldManBoatNpc (no duplicate _build_mission_landmarks() spawn)")


func test_t5_08_s9_and_s21_pickup_obstacle_clearance_anti_softlock() -> void:
	# S9 Scrapyard: Sam standing 180px left of scrap pile obstacle at (-460, -320)
	_unlock_through("s9", "t5_s9_obs")
	var s9 := mount_scene("res://missions/s9_scrapyard.tscn") as S9ScrapyardMission
	assert_not_null(s9)
	await step_process_frames(2)
	await _dismiss_dialogue_fast(s9)

	s9.sam.global_position = Vector2(-640.0, -320.0)
	s9.call("_spawn_s9_pickup")
	var s9_pickup := s9.get("_pickup_node") as GalaxySPickup
	assert_not_null(s9_pickup)
	assert_false(
		bool(s9.call("_is_point_in_obstacle", s9_pickup.global_position)),
		"S9 GalaxySPickup spawned at %s inside an obstacle when Sam stood near (-640, -320)" % str(s9_pickup.global_position)
	)

	s9.queue_free()
	_mounted_nodes.erase(s9)
	await step_process_frames(2)

	# S21 Bitexco Tunnel: Sam standing 180px left of tunnel barrier obstacle at (360, -240)
	_unlock_through("s21", "t5_s21_obs")
	var s21 := mount_scene("res://missions/s21_bitexco_tunnel.tscn") as S21BitexcoTunnelMission
	assert_not_null(s21)
	await step_process_frames(2)
	await _dismiss_dialogue_fast(s21)

	s21.sam.global_position = Vector2(180.0, -240.0)
	s21.call("_spawn_s21_pickup")
	var s21_pickup := s21.get("_pickup_node") as GalaxySPickup
	assert_not_null(s21_pickup)
	assert_false(
		bool(s21.call("_is_point_in_obstacle", s21_pickup.global_position)),
		"S21 GalaxySPickup spawned at %s inside a tunnel barrier when Sam stood near (180, -240)" % str(s21_pickup.global_position)
	)

	s21.queue_free()
	_mounted_nodes.erase(s21)
	await step_process_frames(2)

	# S25 Old R&D Return: Sam standing at (-580, -300) so + (120, -40) lands at Cryo Pod (-460, -340)
	_unlock_through("s25", "t5_s25_obs")
	var s25 := mount_scene("res://missions/s25_old_rd_return.tscn") as S25OldRdReturnMission
	assert_not_null(s25)
	await step_process_frames(2)
	await _dismiss_dialogue_fast(s25)

	s25.sam.global_position = Vector2(-580.0, -300.0)
	s25.call("_spawn_neo_memory_chip")
	var s25_chip := s25.get("_chip_node") as NeoMemoryChip
	assert_not_null(s25_chip)
	assert_false(
		bool(s25.call("_is_point_in_obstacle", s25_chip.global_position)),
		"S25 NeoMemoryChip spawned at %s inside a Cryo Pod obstacle when Sam stood near (-580, -300)" % str(s25_chip.global_position)
	)


func test_t5_09_s20_locked_chest_pre_post_s22_and_replay_idempotency() -> void:
	_unlock_through("s20", "t5_s20_chest")

	# 1. Pre-S22: chest stays locked
	var s20 := mount_scene("res://missions/s20_abandoned_lab.tscn") as S20AbandonedLabMission
	assert_not_null(s20)
	await step_process_frames(2)
	await _dismiss_dialogue_fast(s20)

	var chest_pre := s20.get("_hidden_chest") as S20LockedChest
	assert_not_null(chest_pre)
	assert_false(chest_pre.is_unlocked())
	s20.sam.global_position = chest_pre.global_position
	await step_physics_frames(4)
	assert_false(bool(CampaignProgress.get_story_flag("s20_hidden_chest_opened", false)))
	await _dismiss_dialogue_fast(s20)

	s20.queue_free()
	_mounted_nodes.erase(s20)
	await step_process_frames(2)

	# 2. Post-S22: chest unlocks once and sets s20_hidden_chest_opened
	CampaignProgress.claim_permanent_upgrade("perm_s22_armor_combo", "t5_s20_s22_unlock")
	var s20_post := mount_scene("res://missions/s20_abandoned_lab.tscn") as S20AbandonedLabMission
	assert_not_null(s20_post)
	await step_process_frames(2)
	await _dismiss_dialogue_fast(s20_post)

	var chest_post := s20_post.get("_hidden_chest") as S20LockedChest
	assert_not_null(chest_post)
	assert_true(chest_post.is_unlocked())
	var chest_pos: Vector2 = chest_post.global_position
	var gold_pre: int = s20_post.run_state.gold
	s20_post.sam.global_position = chest_pos
	await step_physics_frames(4)
	assert_true(bool(CampaignProgress.get_story_flag("s20_hidden_chest_opened", false)))
	assert_eq(s20_post.run_state.gold, gold_pre + 150)
	await _dismiss_chest_modal_fast(s20_post)

	s20_post.queue_free()
	_mounted_nodes.erase(s20_post)
	await step_process_frames(2)

	# 3. Replay after s20_hidden_chest_opened == true: chest must be inert (idempotent)
	var s20_replay := mount_scene("res://missions/s20_abandoned_lab.tscn") as S20AbandonedLabMission
	assert_not_null(s20_replay)
	await step_process_frames(2)
	await _dismiss_dialogue_fast(s20_replay)

	var chest_re := s20_replay.get("_hidden_chest") as S20LockedChest
	assert_not_null(chest_re)
	assert_false(chest_re.visible, "Already-opened S20LockedChest must stay hidden on replay")
	assert_false(chest_re.monitoring, "Already-opened S20LockedChest must disable monitoring on replay")
	var gold_re: int = s20_replay.run_state.gold
	s20_replay.run_state.hp = 50.0
	s20_replay.sam.global_position = chest_pos
	await step_physics_frames(4)
	assert_eq(s20_replay.run_state.gold, gold_re, "Replay must NOT double-grant S20 hidden chest gold")
	assert_almost_eq(s20_replay.run_state.hp, 50.0, 0.01, "Replay must NOT re-trigger S20 chest heal")


func test_t5_10_s22_to_s1_return_ceremony_isolation_and_router_reset() -> void:
	# Leave "s1" NOT completed to prove S22->S1 return ceremony completes ONLY "s22"
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "t5_cer_s1")
	CampaignProgress.unlock_all_missions()
	assert_false(CampaignProgress.is_mission_completed("s1"))
	assert_false(CampaignProgress.is_mission_completed("s22"))

	var carried := RunState.new()
	carried.reset_for_mission("s22", 5010)
	carried.hp = 35.0
	SceneRouter.pending_carried_run_state = carried
	SceneRouter.pending_s1_return_ceremony = true
	SceneRouter.return_ceremony_source_mission = "s22"

	var s1_ceremony := mount_scene("res://missions/s1_rd_center.tscn") as S1RdCenterMission
	assert_not_null(s1_ceremony)
	await step_process_frames(2)

	assert_false(SceneRouter.pending_s1_return_ceremony, "S1 must consume pending_s1_return_ceremony flag")
	assert_true(bool(s1_ceremony.get("_return_ceremony_mode")))
	assert_false(s1_ceremony._should_process_spawning())
	assert_false(s1_ceremony._should_advance_mission_timer())
	assert_null(find_node_by_scene_fragment(s1_ceremony, "htc_m7_boss"), "Return ceremony must never spawn HTC M7")
	assert_eq(s1_ceremony.sam.get_armor_tier(), "lv3")
	assert_almost_eq(s1_ceremony.run_state.hp, s1_ceremony.run_state.max_hp, 0.01)

	await _dismiss_dialogue_fast(s1_ceremony)
	assert_true(CampaignProgress.is_mission_completed("s22"), "Return ceremony must complete s22")
	assert_false(CampaignProgress.is_mission_completed("s1"), "Return ceremony must NOT falsely mark s1 completed")
	assert_true(CampaignProgress.is_mission_unlocked("s23"))

	s1_ceremony.queue_free()
	_mounted_nodes.erase(s1_ceremony)
	await step_process_frames(2)

	# Verify SceneRouter reset paths clear pending_s1_return_ceremony cleanly
	SceneRouter.pending_s1_return_ceremony = true
	SceneRouter.return_ceremony_source_mission = "s22"
	SceneRouter.go_to_main_menu()
	assert_false(SceneRouter.pending_s1_return_ceremony, "go_to_main_menu() must clear pending_s1_return_ceremony")
	assert_eq(SceneRouter.return_ceremony_source_mission, "")
	await step_process_frames(2)

	SceneRouter.pending_s1_return_ceremony = true
	SceneRouter.return_ceremony_source_mission = "s22"
	SceneRouter.start_mission("s1")
	assert_false(SceneRouter.pending_s1_return_ceremony, "start_mission('s1') must clear pending_s1_return_ceremony")
	assert_eq(SceneRouter.return_ceremony_source_mission, "")
	await step_process_frames(2)


func test_t5_11_s25_first_clear_vs_replay_and_chip_drop_after_flag() -> void:
	_unlock_through("s25", "t5_s25")
	CampaignProgress.set_story_flag("neo_memory_chip_held", true)

	# 1. First clear: injured 65% HP
	var s25 := mount_scene("res://missions/s25_old_rd_return.tscn") as S25OldRdReturnMission
	assert_not_null(s25)
	await step_process_frames(2)
	assert_almost_eq(s25.run_state.hp, s25.run_state.max_hp * 0.65, 0.5, "First S25 run must start Sam injured at 65% HP")
	await _dismiss_dialogue_fast(s25)
	s25.queue_free()
	_mounted_nodes.erase(s25)
	await step_process_frames(2)

	# 2. Mark s25 completed, keep neo_memory_chip_held=true, then replay
	CampaignProgress.complete_mission("s25", "normal")
	var s25_re := mount_scene("res://missions/s25_old_rd_return.tscn") as S25OldRdReturnMission
	assert_not_null(s25_re)
	await step_process_frames(2)
	assert_almost_eq(s25_re.run_state.hp, s25_re.run_state.max_hp, 0.5, "S25 replay must start Sam at 100% HP")
	await _dismiss_dialogue_fast(s25_re)

	# Spawn bosses & deal asymmetric overkill only to Neo -> combined HP <= 60% -> chip MUST still drop
	s25_re.run_state.elapsed_time = s25_re.mission_data.duration_sec + 0.5
	await step_physics_frames(3)
	var neo_b := s25_re.get("_neo_boss") as NeoS25Boss
	var kcd_b := s25_re.get("_kcd_boss") as KcdEnragedBoss
	assert_not_null(neo_b)
	assert_not_null(kcd_b)
	await _dismiss_dialogue_fast(s25_re)

	# Non-lethal floor keeps Neo at 5% HP; KCD at 100% -> combined (0.05*1800 + 2000) / 3800 = 55% <= 60%
	neo_b.take_damage(neo_b.max_hp * 2.0, Vector2.ZERO)
	assert_gt(neo_b.hp, 0.0, "NeoS25Boss non-lethal clamp must prevent 0 HP death")
	await step_physics_frames(4)

	var chip := s25_re.get("_chip_node") as NeoMemoryChip
	assert_not_null(chip, "NeoMemoryChip must drop at <=60% combined HP even on S25 replay after neo_memory_chip_held")
	chip.global_position = s25_re.sam.global_position
	await step_physics_frames(4)

	assert_true(is_instance_valid(neo_b))
	assert_true(is_instance_valid(kcd_b))
	assert_false(neo_b.is_alive())
	assert_false(kcd_b.is_alive())
	assert_true(bool(neo_b.get("_pacified")))
	assert_true(bool(kcd_b.get("_pacified")))


func test_t5_12_game_hud_en_ko_localization() -> void:
	var l10n := get_node_or_null("/root/L10n")
	assert_not_null(l10n)

	for lang: String in ["en", "ko"]:
		l10n.set("test_language_override", lang)
		l10n.call("set_language", lang)

		var hud := mount_scene("res://ui/hud/game_hud.tscn") as CanvasLayer
		assert_not_null(hud)
		await step_process_frames(2)

		var boss_key: String = "TRÙM CUỐI: iPhone Duo / iPhone 18 Pro Max"
		var expected_boss: String = str(l10n.call("t", boss_key))
		assert_ne(expected_boss, boss_key, "Expected '%s' translation for %s" % [lang, boss_key])
		hud.call("update_boss_bar", true, boss_key, 1800.0, 3600.0)
		var boss_lbl := hud.get_node("%BossNameLabel") as Label
		assert_eq(boss_lbl.text, expected_boss, "GameHUD.update_boss_bar() must translate boss name in '%s' mode" % lang)

		var beacon_key: String = "Phòng tiếp theo"
		var expected_beacon: String = str(l10n.call("t", beacon_key))
		assert_ne(expected_beacon, beacon_key)
		hud.call("update_beacon_indicator", true, Vector2.RIGHT, 320.0, beacon_key)
		var beacon_lbl := hud.get_node("%BeaconText") as Label
		assert_true(
			beacon_lbl.text.contains(expected_beacon),
			"GameHUD.update_beacon_indicator() rendered '%s' instead of translated '%s' in '%s' mode" % [beacon_lbl.text, expected_beacon, lang]
		)

		hud.call("update_skill_pips", {
			"titanium_unlocked": true, "titanium_cd": 0.0
		})
		var pips_box := hud.get_node_or_null("Root/DefenseSkillPips") as HBoxContainer
		assert_not_null(pips_box)
		assert_null(pips_box.get_node_or_null("SkillPip_parry"))
		assert_null(pips_box.get_node_or_null("SkillPip_dash"))
		assert_null(pips_box.get_node_or_null("SkillPip_privacy"))
		assert_null(pips_box.get_node_or_null("SkillPip_titanium"))
		assert_false(pips_box.visible, "DefenseSkillPips must stay hidden when Titan HUD pip is removed")

		hud.queue_free()
		_mounted_nodes.erase(hud)
		await step_process_frames(2)

	l10n.set("test_language_override", "vi")


# ==============================================================================
# 4. Additional Independent Edge-Case Probes
# ==============================================================================

func test_t5_13_s27_boss_phase_transitions_illusions_and_boss_damage_tag() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s27", 5013)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.setup(rs, Vector2(900.0, 600.0))
	sam.set_attacks_enabled(false)

	var effects := Node2D.new()
	mount_node(effects)

	var boss := mount_scene("res://actors/bosses/iphone_18_pro_max_boss.tscn") as Iphone18ProMaxBoss
	boss.setup(sam, effects, Vector2(960.0, 720.0))
	boss.apply_campaign_multipliers(4.0, 1.5)
	assert_almost_eq(boss.max_hp, 3600.0 * 4.0, 0.5)
	assert_eq(int(boss.get("_current_phase")), 1)

	var phases: Array[int] = []
	boss.phase_changed.connect(func(p: int) -> void: phases.append(p))

	# Drop to 60% HP -> Phase 2 + 2 Duo illusions
	boss.take_damage(boss.max_hp * 0.40, Vector2.ZERO)
	assert_eq(int(boss.get("_current_phase")), 2)
	assert_eq((boss.get("_illusions") as Array).size(), 2)

	# Drop to 25% HP -> Phase 3
	boss.take_damage(boss.max_hp * 0.35, Vector2.ZERO)
	assert_eq(int(boss.get("_current_phase")), 3)
	assert_eq(phases, [2, 3])

	# Verify boss projectile carries is_boss_projectile = true and triggers Titanium Shield + S26 Phase Buffer
	CampaignProgress.claim_permanent_upgrade("perm_s25_titanium_shield", "t5_s27_ti")
	CampaignProgress.claim_permanent_upgrade("perm_s26_privacy_display", "t5_s27_priv")
	sam.invalidate_stats_cache()
	boss.call("_spawn_boss_projectile", sam.global_position + Vector2(80.0, 0.0), Vector2.LEFT, 30.0, 260.0)
	var projs: Array[Node] = get_tree().get_nodes_in_group("enemy_projectiles")
	assert_gt(projs.size(), 0)
	var bp := projs[0] as EnemyProjectile
	assert_true(bp.is_boss_projectile, "Iphone18ProMaxBoss projectiles must set is_boss_projectile = true")

	var hp_before: float = rs.hp
	bp.call("_on_body_entered", sam)
	assert_lt(rs.hp, hp_before, "Boss projectile must deal Titanium-halved damage and trigger Phase Buffer")
	assert_gt(float(sam.get("_titanium_shield_cd")), 0.0, "Boss projectile must trigger Sam's Titanium Shield")
	assert_almost_eq(float(sam.get("_invuln_timer")), 1.00, 0.02, "Boss projectile must trigger S26 Phase Buffer i-frames")


func test_t5_14_s_pen_4th_shot_s22_combo_and_drone_vulnerability_cleanup() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s21_s_pen", "t5_spen_21")
	CampaignProgress.claim_permanent_upgrade("perm_s24_galaxy_ai_drone", "t5_drone_24")

	var rs := RunState.new()
	rs.reset_for_mission("s24", 5014)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.global_position = Vector2.ZERO
	sam.setup(rs, Vector2(900.0, 600.0))
	sam.set_attacks_enabled(true)

	# 1. Verify S-Pen 4th shot finisher & pierce=5 vs pierce=3
	var stats: Dictionary = sam._get_stats()
	for _c: int in range(4):
		sam.s_pen_weapon.call("_perform_attack_cycle", stats)
	var bolts: Array = sam.s_pen_weapon.get("_bolts")
	assert_eq(bolts.size(), 4)
	assert_eq(int((bolts[0] as Dictionary)["pierce"]), 3)
	assert_false(bool((bolts[0] as Dictionary)["finisher"]))
	assert_eq(int((bolts[3] as Dictionary)["pierce"]), 5)
	assert_true(bool((bolts[3] as Dictionary)["finisher"]))

	# 2. Unlock S22 Combo Shot -> 3rd cycle fires 3-shot burst fan
	CampaignProgress.claim_permanent_upgrade("perm_s22_armor_combo", "t5_spen_22")
	rs.sync_permanent_upgrades()
	sam.invalidate_stats_cache()
	sam.s_pen_weapon.setup(sam, rs)
	var combo_stats: Dictionary = sam._get_stats()
	for _c2: int in range(3):
		sam.s_pen_weapon.call("_perform_attack_cycle", combo_stats)
	var c_bolts: Array = sam.s_pen_weapon.get("_bolts")
	assert_eq(c_bolts.size(), 5)

	# 3. GalaxyAiDroneWeapon vulnerability mark expires cleanly after duration
	var data := CampaignCatalog.get_enemy("enemy_ip_sentinel")
	var enemy := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	enemy.global_position = Vector2(95.0, 0.0)
	enemy.setup(data, sam)
	enemy.max_hp = 5000.0
	enemy.hp = 5000.0

	sam.galaxy_ai_drone_weapon.set("_cooldown_timer", 0.01)
	await step_physics_frames(20)
	assert_almost_eq(float(enemy.get("_vulnerability_mult")), 1.15, 0.001)

	# Simulate mark expiry via _vulnerability_timer -> physics step resets _vulnerability_mult to 1.0
	enemy.set("_vulnerability_timer", 0.01)
	await step_physics_frames(3)
	assert_almost_eq(float(enemy.get("_vulnerability_mult")), 1.0, 0.001, "Vulnerability mark must reset to 1.0 after expiry")


func test_t5_15_save_manager_legacy_pre_s27_save_backward_compat() -> void:
	# Write a legacy pre-S27 save missing story_flags & completed_difficulties, plus stale s11
	var legacy_payload: Dictionary = {
		"save_version": 1,
		"unlocked_missions": ["s1", "s2", "s3", "s4", "s5", "s6", "s11"],
		"completed_missions": ["s1", "s2", "s3", "s4", "s5", "s11"],
		"claimed_rewards": ["s1_amoled_antenna", "s2_slim_design", "s3_s_beam", "s4_gorilla_glass", "s5_ip67"],
		"unlocked_permanent_upgrades": [
			"perm_s1_super_amoled", "perm_s2_slim_design", "perm_s3_s_beam", "perm_s4_gorilla_glass", "perm_s5_ip67"
		],
		"seen_dialogues": ["dlg_s1_kcc_meeting"]
	}
	assert_true(SaveManager.write_save(legacy_payload))
	CampaignProgress.load_from_disk()

	assert_true(CampaignProgress.is_mission_unlocked("s6"), "Legacy save with s6 unlocked must load s6 as unlocked")
	assert_false(CampaignProgress.is_mission_unlocked("s11"), "Invalid s11 must be sanitized away")
	assert_false(CampaignProgress.is_mission_completed("s11"))
	assert_eq(CampaignProgress.story_flags, {})
	assert_eq(CampaignProgress.completed_difficulties, {})

	# Also test save_version = 0 migration fallback
	var v0_path: String = SaveManager.get_active_save_path()
	var f := FileAccess.open(v0_path, FileAccess.WRITE)
	assert_not_null(f)
	f.store_string(JSON.stringify({"unlocked_missions": ["s1", "s2"], "completed_missions": ["s1"]}))
	f.close()
	var loaded_v0: Dictionary = SaveManager.load_save()
	assert_eq(int(loaded_v0.get("save_version", 0)), SaveManager.SAVE_VERSION)
	assert_true((loaded_v0.get("unlocked_missions", []) as Array).has("s2"))
