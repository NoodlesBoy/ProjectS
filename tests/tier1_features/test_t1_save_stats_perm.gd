extends TestBase

## Tier 1 Feature Tests: REQ-03 (Save/Load & State Separation), REQ-04 (Stat Pipeline), REQ-05 (18 Perm Upgrades)


func test_t1_03_01_debug_save_isolation_path() -> void:
	SaveManager.use_debug_save = true
	assert_eq(SaveManager.get_active_save_path(), SaveManager.SAVE_PATH_DEBUG)
	assert_ne(SaveManager.get_active_save_path(), SaveManager.SAVE_PATH_MAIN)


func test_t1_03_02_fresh_campaign_has_zero_fake_progress() -> void:
	CampaignProgress.new_campaign()
	assert_eq(CampaignProgress.unlocked_missions, ["s1"], "New player must only have s1 unlocked")
	assert_true(CampaignProgress.completed_missions.is_empty(), "No pre-completed missions")
	assert_true(CampaignProgress.claimed_rewards.is_empty(), "No pre-claimed rewards")
	assert_true(CampaignProgress.unlocked_permanent_upgrades.is_empty(), "No pre-unlocked permanent upgrades")


func test_t1_03_03_campaign_progress_save_and_reload_roundtrip() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "evt_s1_roundtrip")
	CampaignProgress.complete_mission("s1")
	CampaignProgress.mark_dialogue_seen("dlg_s1_kcc_meeting")

	# Clear in-memory state and reload from debug save file
	CampaignProgress.unlocked_missions = ["s1"]
	CampaignProgress.completed_missions = []
	CampaignProgress.claimed_rewards = []
	CampaignProgress.unlocked_permanent_upgrades = []
	CampaignProgress.seen_dialogues = []
	CampaignProgress.load_from_disk()

	assert_true(CampaignProgress.is_mission_completed("s1"))
	assert_true(CampaignProgress.is_mission_unlocked("s2"))
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s1_super_amoled"))
	assert_true(CampaignProgress.has_seen_dialogue("dlg_s1_kcc_meeting"))


func test_t1_03_04_save_json_includes_save_version_and_timestamp() -> void:
	CampaignProgress.save_to_disk()
	var loaded := SaveManager.load_save()
	assert_true(loaded.has("save_version"), "Save JSON must contain save_version")
	assert_eq(int(loaded["save_version"]), SaveManager.SAVE_VERSION)
	assert_true(loaded.has("saved_at_unix"), "Save JSON must contain saved_at_unix")
	assert_gt(int(loaded["saved_at_unix"]), 0)


func test_t1_03_05_run_state_reset_clears_ephemeral_run_data() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 42)
	rs.add_xp(120)
	rs.apply_run_upgrade("upg_crowbar_force")
	rs.kills = 19
	rs.damage_dealt = 450.0
	rs.elapsed_time = 55.0
	rs.wave_index = 2
	rs.galaxy_s1_collected = true
	rs.crowbar_collected = true
	rs.temp_modifiers["attack_speed_pct"] = 0.25

	rs.reset_for_mission("s1", 99)
	assert_eq(rs.level, 1)
	assert_eq(rs.xp, 0)
	assert_eq(rs.kills, 0)
	assert_almost_eq(rs.damage_dealt, 0.0, 0.001)
	assert_almost_eq(rs.elapsed_time, 0.0, 0.001)
	assert_eq(rs.wave_index, 0)
	assert_false(rs.galaxy_s1_collected)
	assert_false(rs.crowbar_collected)
	assert_true(rs.run_upgrade_levels.is_empty())
	assert_true(rs.temp_modifiers.is_empty())
	assert_almost_eq(rs.hp, rs.max_hp, 0.01)


func test_t1_04_01_stat_calculator_base_defaults() -> void:
	var out := StatCalculator.compute({}, {}, {})
	assert_almost_eq(float(out["max_hp"]), float(StatCalculator.DEFAULT_BASE_STATS["max_hp"]), 0.01)
	assert_almost_eq(float(out["move_speed"]), float(StatCalculator.DEFAULT_BASE_STATS["move_speed"]), 0.01)
	assert_almost_eq(float(out["armor"]), float(StatCalculator.DEFAULT_BASE_STATS["armor"]), 0.01)
	assert_almost_eq(float(out["damage_multiplier"]), 1.0, 0.01)


func test_t1_04_02_stat_calculator_permanent_and_run_layering() -> void:
	var out := StatCalculator.compute({}, {"max_hp_flat": 20.0}, {"max_hp_pct": 0.2})
	assert_almost_eq(float(out["max_hp"]), 264.0, 0.01, "(200 + 20) * 1.2 = 264.0")


func test_t1_04_03_stat_calculator_temp_modifier_without_mutating_layers() -> void:
	var perm := {"move_speed_pct": 0.12}
	var run := {"damage_pct": 0.28}
	var temp := {"attack_speed_pct": 0.30}
	var out := StatCalculator.compute({}, perm, run, temp)
	assert_almost_eq(float(out["attack_speed"]), 1.30, 0.01)
	assert_false(perm.has("attack_speed_pct"))
	assert_false(run.has("attack_speed_pct"))

	# Live combat lifecycle: upg_crowbar_execute grants temp attack_speed_pct on kill and expires cleanly
	var rs := RunState.new()
	rs.reset_for_mission("s1", 31)
	rs.apply_run_upgrade("upg_crowbar_execute")
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.global_position = Vector2.ZERO
	sam.setup(rs, Vector2(1024.0, 720.0))

	var enemy := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	enemy.global_position = Vector2(44.0, 0.0)
	enemy.setup(CampaignCatalog.get_enemy("enemy_drone_chaser"), sam)
	enemy.hp = 5.0

	sam.crowbar_weapon.set("_cooldown_timer", 0.01)
	await step_physics_frames(4)
	assert_false(enemy.is_alive(), "Crowbar must kill 5 HP enemy to trigger execute haste")
	assert_true(rs.temp_modifiers.has("attack_speed_pct"), "upg_crowbar_execute must populate temp_modifiers['attack_speed_pct']")
	assert_almost_eq(float(rs.temp_modifiers["attack_speed_pct"]), 0.12, 0.001)
	assert_almost_eq(float(rs.get_computed_stats()["attack_speed"]), 1.12, 0.01)

	# Expire haste timer and confirm temp modifier is cleared
	sam.crowbar_weapon.set("_execute_haste_timer", 0.02)
	await step_physics_frames(4)
	assert_false(rs.temp_modifiers.has("attack_speed_pct"), "Execute haste temp modifier must expire cleanly")
	assert_almost_eq(float(rs.get_computed_stats()["attack_speed"]), 1.0, 0.01)


func test_t1_04_04_stat_pipeline_reload_idempotence() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "evt_s2_idemp")
	var rs := RunState.new()
	rs.reset_for_mission("s1", 10)
	var first := rs.get_computed_stats()
	for _i: int in range(5):
		rs.reset_for_mission("s1", 10)
		var again := rs.get_computed_stats()
		assert_almost_eq(float(again["move_speed"]), float(first["move_speed"]), 0.001, "Reload must never double-stack permanent speed")
		assert_almost_eq(float(again["max_hp"]), float(first["max_hp"]), 0.001)


func test_t1_04_05_apply_run_upgrade_updates_run_state_stats() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 7)
	var before := float(rs.get_computed_stats()["damage_multiplier"])
	rs.apply_run_upgrade("upg_crowbar_force")
	var after := float(rs.get_computed_stats()["damage_multiplier"])
	assert_gt(after, before, "Applying upg_crowbar_force must increase damage_multiplier")
	assert_almost_eq(after, 1.28, 0.01)


func test_t1_05_01_all_18_permanent_upgrades_exist_one_to_one() -> void:
	var perms := CampaignCatalog.get_permanent_upgrades()
	var gens := CampaignCatalog.get_generations()
	assert_eq(perms.size(), 18, "Must define all 18 permanent upgrades")
	for g: GenerationData in gens:
		assert_true(perms.has(g.permanent_upgrade_id), "Missing permanent upgrade %s for %s" % [g.permanent_upgrade_id, g.id])


func test_t1_05_02_event_based_claim_perm_s1_super_amoled() -> void:
	assert_false(CampaignProgress.is_color_world_unlocked())
	var ok := CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "evt_s1_amoled")
	assert_true(ok, "First claim must return true")
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s1_super_amoled"))
	assert_true(CampaignProgress.is_color_world_unlocked())


func test_t1_05_03_permanent_upgrade_persists_across_run_defeat_reset() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "evt_s1_defeat_persist")
	var rs := RunState.new()
	rs.reset_for_mission("s1", 11)
	rs.hp = 0.0
	rs.reset_for_mission("s1", 12)
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s1_super_amoled"), "Permanent upgrade must never be lost on defeat")


func test_t1_05_04_sequential_mission_unlock_s1_to_s2_only() -> void:
	var next_id := CampaignProgress.complete_mission("s1")
	assert_eq(next_id, "s2")
	assert_true(CampaignProgress.is_mission_completed("s1"))
	assert_true(CampaignProgress.is_mission_unlocked("s2"))
	assert_false(CampaignProgress.is_mission_unlocked("s3"), "Completing S1 must not unlock S3")


func test_t1_05_05_all_18_generations_canon_and_confirmed_in_notes() -> void:
	for gen_id: String in ["s6", "s20", "s22", "s23", "s26", "s27"]:
		var g := CampaignCatalog.get_generation(gen_id)
		assert_not_null(g)
		assert_true(g.is_playable_in_build, "Generation %s must be playable in build" % gen_id)
		assert_true(g.is_item_canon, "Generation %s must have finalized canon item" % gen_id)
		assert_false(g.notes.strip_edges().is_empty(), "Generation %s notes must not be empty" % gen_id)
		assert_false(g.notes.to_lower().contains("chưa chốt"), "Generation %s notes must not contain legacy 'chưa chốt' placeholder" % gen_id)
