extends TestBase

## Milestone M6 — Tier 1 Tests for Sam Evolution, Held Weapons, SPenWeapon,
## GalaxyAiDroneWeapon, F & Neo Visuals, and SamProfile Portrait Compatibility.


func test_sam_get_armor_tier_progression_and_override() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s6", 3001)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.setup(rs, Vector2(900.0, 600.0))

	assert_eq(sam.get_armor_tier(), "lv1")

	CampaignProgress.claim_permanent_upgrade("perm_s6_curved_display", "evt_evo_s6")
	sam.invalidate_stats_cache()
	assert_eq(sam.get_armor_tier(), "lv2_s6")

	CampaignProgress.claim_permanent_upgrade("perm_s7_dual_pixel", "evt_evo_s7")
	sam.invalidate_stats_cache()
	assert_eq(sam.get_armor_tier(), "lv2_s7")

	CampaignProgress.claim_permanent_upgrade("perm_s8_infinity_display", "evt_evo_s8")
	sam.invalidate_stats_cache()
	assert_eq(sam.get_armor_tier(), "lv2_s8")

	CampaignProgress.claim_permanent_upgrade("perm_s9_dual_aperture", "evt_evo_s9")
	sam.invalidate_stats_cache()
	assert_eq(sam.get_armor_tier(), "lv2_s9")

	CampaignProgress.claim_permanent_upgrade("perm_s10_powershare", "evt_evo_s10")
	sam.invalidate_stats_cache()
	assert_eq(sam.get_armor_tier(), "lv2_full")

	CampaignProgress.claim_permanent_upgrade("perm_s22_armor_combo", "evt_evo_s22")
	sam.invalidate_stats_cache()
	assert_eq(sam.get_armor_tier(), "lv3")

	# Story flag sam_lv3_equipped also grants lv3 even without perm_s22_armor_combo
	CampaignProgress.new_campaign()
	CampaignProgress.set_story_flag("sam_lv3_equipped", true)
	sam.invalidate_stats_cache()
	assert_eq(sam.get_armor_tier(), "lv3")

	sam.test_armor_tier_override = "lv2_s7"
	assert_eq(sam.get_armor_tier(), "lv2_s7")
	sam.test_armor_tier_override = ""


func test_sam_get_held_weapon_visual_priority_and_transient_override() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 3002)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.setup(rs, Vector2(900.0, 600.0))

	assert_eq(sam.get_held_weapon_visual(), "crowbar")

	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_w_s3")
	rs.sync_permanent_upgrades()
	sam.refresh_unlocked_weapons()
	assert_eq(sam.get_held_weapon_visual(), "s_beam")

	CampaignProgress.claim_permanent_upgrade("perm_s21_s_pen", "evt_w_s21")
	rs.sync_permanent_upgrades()
	sam.refresh_unlocked_weapons()
	assert_eq(sam.get_held_weapon_visual(), "s_pen", "Idle/Run held weapon priority must be s_pen > s_beam > crowbar")

	# Transient attack override while swinging Crowbar -> reverts to s_pen after 0.44s
	sam.call("_trigger_attack_animation", Vector2.RIGHT, "crowbar")
	assert_eq(sam.get_held_weapon_visual(), "crowbar", "Transient attack override must show firing weapon")
	sam.set("_attack_weapon_visual_timer", 0.0)
	sam.set("_attack_weapon_visual_override", "")
	assert_eq(sam.get_held_weapon_visual(), "s_pen")


func test_sam_weapon_visual_sprite_non_overlap_and_live_refresh() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 3003)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.setup(rs, Vector2(900.0, 600.0))

	# 1. LV1 + Crowbar uses legacy sam_sheet.png with WeaponVisualSprite hidden (no double weapon)
	assert_eq(sam.sprite.texture.resource_path, SamPlayer.SAM_SHEET_PATH)
	assert_false(sam.weapon_visual_sprite.visible, "WeaponVisualSprite must be hidden for lv1 + crowbar")

	# 2. LV1 + S-Beam switches to unarmed LV1 sheet & shows WeaponVisualSprite
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_vis_s3")
	await step_process_frames(2)
	assert_eq(sam.sprite.texture.resource_path, SamPlayer.ARMOR_SHEET_PATHS["lv1"])
	var s_beam_overlay: String = SamPlayer.HELD_WEAPON_SHEET_PATHS["s_beam"]
	assert_true(ResourceLoader.exists(s_beam_overlay), "Missing M2 held weapon asset: %s" % s_beam_overlay)
	assert_true(sam.weapon_visual_sprite.visible, "WeaponVisualSprite must be visible for lv1 + s_beam")
	assert_eq(sam.weapon_visual_sprite.texture.resource_path, s_beam_overlay)

	# 3. Live mid-run refresh_visual_loadout() on permanent_upgrade_unlocked signal
	CampaignProgress.claim_permanent_upgrade("perm_s6_curved_display", "evt_vis_s6")
	await step_process_frames(2)
	assert_eq(sam.get_armor_tier(), "lv2_s6")
	assert_eq(sam.sprite.texture.resource_path, SamPlayer.ARMOR_SHEET_PATHS["lv2_s6"])

	CampaignProgress.claim_permanent_upgrade("perm_s22_armor_combo", "evt_vis_s22")
	await step_process_frames(2)
	assert_eq(sam.get_armor_tier(), "lv3")
	assert_eq(sam.sprite.texture.resource_path, SamPlayer.ARMOR_SHEET_PATHS["lv3"])


func test_s_pen_weapon_fourth_shot_finisher_and_s22_combo_shot() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s21", 3004)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.global_position = Vector2.ZERO
	sam.setup(rs, Vector2(900.0, 600.0))
	sam.set_attacks_enabled(true)

	# Locked before perm_s21_s_pen
	assert_false(sam.s_pen_weapon.attacks_enabled)

	# Unlock S-Pen -> fires bolts and triggers telekinetic slash finisher every 4th shot
	CampaignProgress.claim_permanent_upgrade("perm_s21_s_pen", "evt_spen_21")
	rs.sync_permanent_upgrades()
	sam.refresh_unlocked_weapons()
	assert_true(sam.s_pen_weapon.attacks_enabled)

	var enemy_data := CampaignCatalog.get_enemy("enemy_tunnel_ambusher")
	var enemy := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	enemy.global_position = Vector2(180.0, 0.0)
	enemy.setup(enemy_data, sam)
	enemy.max_hp = 5000.0
	enemy.hp = 5000.0

	var stats: Dictionary = sam._get_stats()
	for cycle: int in range(1, 5):
		sam.s_pen_weapon.call("_perform_attack_cycle", stats)
	var bolts: Array = sam.s_pen_weapon.get("_bolts")
	var slashes: Array = sam.s_pen_weapon.get("_slash_waves")
	assert_eq(bolts.size(), 4, "4 standard S-Pen cycles must emit 4 bolts")
	assert_true(bool((bolts[3] as Dictionary).get("finisher", false)), "4th S-Pen shot must be telekinetic finisher")
	assert_gte(slashes.size(), 1, "4th S-Pen shot must emit telekinetic slash wave")

	# Unlock S22 Combo Shot -> every 3rd cycle fires 3-shot burst fan
	CampaignProgress.claim_permanent_upgrade("perm_s22_armor_combo", "evt_spen_22")
	rs.sync_permanent_upgrades()
	sam.invalidate_stats_cache()
	sam.s_pen_weapon.setup(sam, rs)
	var combo_stats: Dictionary = sam._get_stats()
	assert_gt(float(combo_stats.get("combo_shot_unlocked", 0.0)), 0.0)

	# Cycle 1 -> 1 bolt, Cycle 2 -> 1 bolt, Cycle 3 -> 3-bolt fan = 5 total
	for _c: int in range(3):
		sam.s_pen_weapon.call("_perform_attack_cycle", combo_stats)
	var combo_bolts: Array = sam.s_pen_weapon.get("_bolts")
	assert_eq(combo_bolts.size(), 5, "S22 Combo Shot must fire 3-shot fan on every 3rd attack cycle (1+1+3=5)")


func test_galaxy_ai_drone_weapon_vulnerability_mark_and_damage() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s24_galaxy_ai_drone", "evt_drone_24")
	var rs := RunState.new()
	rs.reset_for_mission("s24", 3005)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	sam.global_position = Vector2.ZERO
	sam.setup(rs, Vector2(900.0, 600.0))
	sam.set_attacks_enabled(true)
	assert_true(sam.galaxy_ai_drone_weapon.attacks_enabled)

	var enemy_data := CampaignCatalog.get_enemy("enemy_ip_sentinel")
	var high_hp_enemy := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	high_hp_enemy.global_position = Vector2(90.0, 0.0)
	high_hp_enemy.setup(enemy_data, sam)
	high_hp_enemy.max_hp = 5000.0
	high_hp_enemy.hp = 5000.0

	var drone: GalaxyAiDroneWeapon = sam.galaxy_ai_drone_weapon
	drone.set("_cooldown_timer", 0.01)
	await step_physics_frames(20)

	assert_lt(high_hp_enemy.hp, 5000.0, "GalaxyAiDroneWeapon must fire & hit high-HP target")
	assert_almost_eq(float(high_hp_enemy.get("_vulnerability_mult")), 1.15, 0.001, "Drone must apply +15% vulnerability mark")

	# Subsequent direct hit reflects 1.15x vulnerability multiplier
	var hp_mid: float = high_hp_enemy.hp
	high_hp_enemy.take_damage(100.0, Vector2.ZERO)
	assert_almost_eq(hp_mid - high_hp_enemy.hp, 115.0, 0.2, "Vulnerability mark must amplify incoming damage by +15%")


func test_f_neo_allies_and_sam_profile_portrait_compatibility() -> void:
	# 1. FAlly base vs S23 upgraded
	var f_ally := mount_scene("res://actors/allies/f_ally.tscn") as FAlly
	assert_not_null(f_ally)
	assert_true(ResourceLoader.exists(FAlly.SHEET_PATH), "Missing FAlly asset: %s" % FAlly.SHEET_PATH)
	assert_not_null(f_ally.sprite.texture)
	assert_eq(f_ally.sprite.texture.resource_path, FAlly.SHEET_PATH)
	assert_eq(f_ally.sprite.hframes, 4)
	assert_eq(f_ally.sprite.vframes, 3)

	f_ally.set_upgraded(true)
	assert_true(ResourceLoader.exists(FAlly.UPGRADED_SHEET_PATH), "Missing FAlly upgraded asset: %s" % FAlly.UPGRADED_SHEET_PATH)
	assert_not_null(f_ally.sprite.texture)
	assert_eq(f_ally.sprite.texture.resource_path, FAlly.UPGRADED_SHEET_PATH)
	assert_eq(f_ally.sprite.hframes, 4)
	assert_eq(f_ally.sprite.vframes, 3)

	# 2. NeoAlly & NeoS25Boss red-eye -> restored cyan sheet
	var neo_ally := mount_scene("res://actors/allies/neo_ally.tscn") as NeoAlly
	assert_not_null(neo_ally)
	assert_eq(neo_ally.sprite.texture.resource_path, NeoAlly.SHEET_PATH)
	assert_eq(neo_ally.sprite.hframes, 4)
	assert_eq(neo_ally.sprite.vframes, 3)

	var neo_s25 := mount_scene("res://actors/bosses/neo_s25_boss.tscn") as NeoS25Boss
	assert_not_null(neo_s25)
	assert_true(ResourceLoader.exists(NeoS25Boss.CORRUPTED_SHEET_PATH), "Missing NeoS25 corrupted asset: %s" % NeoS25Boss.CORRUPTED_SHEET_PATH)
	assert_not_null(neo_s25.sprite.texture)
	assert_eq(neo_s25.sprite.texture.resource_path, NeoS25Boss.CORRUPTED_SHEET_PATH)
	neo_s25.pacify_and_restore()
	assert_not_null(neo_s25.sprite.texture)
	assert_eq(neo_s25.sprite.texture.resource_path, NeoS25Boss.RESTORED_SHEET_PATH)

	# 3. SamProfile LV1 compatibility (sam_master.png), LV2, and LV3 + 4 weapons
	var prof_lv1 := mount_scene("res://ui/menus/sam_profile.tscn") as Control
	await step_process_frames(2)
	var portrait1 := prof_lv1.get_node("%PortraitRect") as TextureRect
	assert_not_null(portrait1)
	assert_eq(portrait1.texture.resource_path, "res://assets/sprites/sam_master.png", "SamProfile LV1 must retain sam_master.png")
	prof_lv1.queue_free()
	_mounted_nodes.erase(prof_lv1)
	await step_process_frames(2)

	CampaignProgress.claim_permanent_upgrade("perm_s6_curved_display", "evt_prof_s6")
	var prof_lv2 := mount_scene("res://ui/menus/sam_profile.tscn") as Control
	await step_process_frames(2)
	var portrait2 := prof_lv2.get_node("%PortraitRect") as TextureRect
	assert_eq(portrait2.texture.resource_path, "res://assets/sprites/sam_lv2_portrait.png")
	prof_lv2.queue_free()
	_mounted_nodes.erase(prof_lv2)
	await step_process_frames(2)

	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_prof_s3")
	CampaignProgress.claim_permanent_upgrade("perm_s21_s_pen", "evt_prof_s21")
	CampaignProgress.claim_permanent_upgrade("perm_s22_armor_combo", "evt_prof_s22")
	CampaignProgress.claim_permanent_upgrade("perm_s24_galaxy_ai_drone", "evt_prof_s24")
	var prof_lv3 := mount_scene("res://ui/menus/sam_profile.tscn") as Control
	await step_process_frames(2)
	var portrait3 := prof_lv3.get_node("%PortraitRect") as TextureRect
	assert_eq(portrait3.texture.resource_path, "res://assets/sprites/sam_lv3_portrait.png")
	var stats_text: String = UiInspector.find_all_text(prof_lv3.get_node("%StatsList"))
	assert_true(stats_text.contains("Xà Beng"))
	assert_true(stats_text.contains("Gươm S-Beam"))
	assert_true(stats_text.contains("Súng S-Pen"))
	assert_true(stats_text.contains("Drone Galaxy AI"))
