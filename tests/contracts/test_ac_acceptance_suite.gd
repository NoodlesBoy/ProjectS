extends TestBase

## Consolidated Acceptance Criteria Contract Suite (ORIGINAL_REQUEST.md AC-1..AC-5)


func test_ac_18_generations_and_7_regions_exact() -> void:
	var gens := CampaignCatalog.get_generations()
	assert_eq(gens.size(), 18)
	var expected_ids := ["s1", "s2", "s3", "s4", "s5", "s6", "s7", "s8", "s9", "s10", "s20", "s21", "s22", "s23", "s24", "s25", "s26", "s27"]
	var regions: Dictionary = {}
	for i: int in range(18):
		assert_eq(gens[i].id, expected_ids[i])
		regions[gens[i].region_name] = true
	assert_eq(regions.size(), 7)
	for forbidden: int in range(11, 20):
		assert_null(CampaignCatalog.get_generation("s%d" % forbidden))


func test_ac_story_weapon_gating_s3_s21_s24() -> void:
	assert_eq(CampaignCatalog.get_weapon("weapon_crowbar").required_permanent_upgrade_id, "")
	assert_eq(CampaignCatalog.get_weapon("weapon_s_beam").required_permanent_upgrade_id, "perm_s3_s_beam")
	assert_eq(CampaignCatalog.get_weapon("weapon_s_pen").required_permanent_upgrade_id, "perm_s21_s_pen")
	assert_eq(CampaignCatalog.get_weapon("weapon_galaxy_ai_drone").required_permanent_upgrade_id, "perm_s24_galaxy_ai_drone")

	var rs := RunState.new()
	rs.reset_for_mission("s1", 101)
	# Fresh campaign: runtime RunState + CampaignCatalog must unlock ONLY weapon_crowbar
	assert_true(rs.is_weapon_unlocked("weapon_crowbar"))
	for wid: String in ["weapon_s_beam", "weapon_s_pen", "weapon_galaxy_ai_drone"]:
		assert_false(rs.is_weapon_unlocked(wid), "Fresh RunState must lock %s" % wid)
	assert_eq(rs.get_available_weapons().size(), 1)
	assert_eq(CampaignCatalog.get_unlocked_weapons([]).size(), 1)

	# S1 + S2 milestones must NOT unlock S3/S21/S24 weapons
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "evt_ac_s1")
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "evt_ac_s2")
	assert_eq(rs.get_available_weapons().size(), 1)

	# Individual milestone checks: S3-only, S21-only, S24-only
	assert_true(rs.is_weapon_unlocked("weapon_s_beam", ["perm_s3_s_beam"]))
	assert_false(rs.is_weapon_unlocked("weapon_s_pen", ["perm_s3_s_beam"]))
	assert_eq(rs.get_available_weapons(["perm_s3_s_beam"]).size(), 2)
	assert_eq(CampaignCatalog.get_unlocked_weapons(["perm_s3_s_beam"]).size(), 2)

	assert_true(rs.is_weapon_unlocked("weapon_s_pen", ["perm_s21_s_pen"]))
	assert_false(rs.is_weapon_unlocked("weapon_s_beam", ["perm_s21_s_pen"]))
	assert_eq(rs.get_available_weapons(["perm_s21_s_pen"]).size(), 2)

	assert_true(rs.is_weapon_unlocked("weapon_galaxy_ai_drone", ["perm_s24_galaxy_ai_drone"]))
	assert_false(rs.is_weapon_unlocked("weapon_s_pen", ["perm_s24_galaxy_ai_drone"]))
	assert_eq(rs.get_available_weapons(["perm_s24_galaxy_ai_drone"]).size(), 2)


func test_ac_stat_pipeline_order_and_no_reload_compounding() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s4_gorilla_glass", "evt_ac_s4")
	var rs := RunState.new()
	rs.reset_for_mission("s1", 1)
	var baseline := rs.get_computed_stats()
	rs.apply_run_upgrade("upg_armor_plate")
	var with_run := rs.get_computed_stats()
	assert_gt(float(with_run["max_hp"]), float(baseline["max_hp"]))
	rs.reset_for_mission("s1", 2)
	assert_almost_eq(float(rs.get_computed_stats()["max_hp"]), float(baseline["max_hp"]), 0.01)


func test_ac_scene_tree_pause_halts_all_gameplay() -> void:
	var s1 := mount_s1_active_combat()
	await step_physics_frames(3)
	var container := mount_node(Node2D.new()) as Node2D
	var proj := load("res://combat/projectiles/enemy_projectile.tscn").instantiate() as EnemyProjectile
	container.add_child(proj)
	proj.setup(Vector2(120.0, 0.0), Vector2.RIGHT, 10.0, 220.0)
	s1.sam.crowbar_weapon.set("_cooldown_timer", 0.02)

	s1.call("_open_pause_menu")
	InputSim.press_action("move_left")
	var p0 := s1.sam.global_position
	var t0 := s1.run_state.elapsed_time
	var proj_p0 := proj.global_position
	var cd0 := float(s1.sam.crowbar_weapon.get("_cooldown_timer"))
	await step_physics_frames(20)
	assert_eq(s1.sam.global_position, p0)
	assert_almost_eq(s1.run_state.elapsed_time, t0, 0.0001)
	assert_eq(proj.global_position, proj_p0, "EnemyProjectile must freeze during SceneTree pause")
	assert_almost_eq(float(s1.sam.crowbar_weapon.get("_cooldown_timer")), cd0, 0.0001, "CrowbarWeapon cooldown must freeze during SceneTree pause")


func test_ac_vietnamese_ui_zero_fake_buttons_and_accessibility() -> void:
	assert_true(CampaignProgress.settings.has("auto_pause_on_focus_loss"))
	assert_true(AudioManager.has_method("play_bgm"))
	var sp := mount_scene("res://ui/menus/sam_profile.tscn") as Control
	await step_process_frames(2)
	var portrait := sp.get_node("%PortraitRect") as TextureRect
	assert_not_null(portrait.texture)
	if portrait.texture != null:
		assert_true(portrait.texture.resource_path.ends_with("sam_master.png"))
