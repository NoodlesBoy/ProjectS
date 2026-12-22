extends TestBase

## Tier 1 Feature Tests: REQ-01 (Standalone Project & Clean Import) & REQ-02 (18-Gen Galaxy S Data)


func test_t1_01_01_project_godot_standalone_config() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load("res://project.godot")
	assert_eq(err, OK, "project.godot must load cleanly")
	assert_eq(str(cfg.get_value("application", "config/name", "")), "Chronicles of S")
	assert_eq(str(cfg.get_value("rendering", "renderer/rendering_method", "")), "gl_compatibility")
	var raw_text := FileAccess.get_file_as_string("res://project.godot")
	assert_false(raw_text.contains("../"), "project.godot must not depend on parent directory")


func test_t1_01_02_gitignore_excludes_cache_and_builds() -> void:
	assert_true(FileAccess.file_exists("res://.gitignore"), ".gitignore must exist")
	var txt := FileAccess.get_file_as_string("res://.gitignore")
	assert_true(txt.contains(".godot/"), ".gitignore must ignore .godot/")
	assert_true(txt.contains("builds/"), ".gitignore must ignore builds/")


func test_t1_01_03_core_scenes_load_non_null() -> void:
	var scenes: Array[String] = [
		"res://ui/menus/main_menu.tscn",
		"res://ui/menus/mission_select.tscn",
		"res://ui/menus/sam_profile.tscn",
		"res://ui/menus/settings_menu.tscn",
		"res://missions/s1_rd_center.tscn",
		"res://actors/sam/sam.tscn",
		"res://actors/enemies/enemy_base.tscn",
		"res://ui/prologue/awakening_splash.tscn",
		"res://ui/hud/objective_pointer.tscn",
		"res://world/kcc_npc.tscn",
		"res://world/galaxy_s1_amoled.tscn",
		"res://world/crowbar_pickup.tscn",
		"res://world/xp_gem.tscn",
		"res://ui/dialogue/dialogue_box.tscn",
		"res://ui/hud/game_hud.tscn",
		"res://ui/hud/level_up_modal.tscn",
		"res://ui/hud/permanent_upgrade_modal.tscn",
		"res://ui/hud/pause_menu.tscn",
		"res://ui/hud/result_screen.tscn"
	]
	for p: String in scenes:
		assert_true(ResourceLoader.exists(p), "Scene must exist: %s" % p)
		var loaded := ResourceLoader.load(p, "PackedScene")
		assert_not_null(loaded, "Scene must load as PackedScene: %s" % p)


func test_t1_01_04_autoload_singletons_registered_in_tree() -> void:
	for name: String in ["SaveManager", "CampaignProgress", "SceneRouter", "AudioManager"]:
		var node := get_tree().root.get_node_or_null(name)
		assert_not_null(node, "Autoload singleton '/root/%s' must be registered" % name)


func test_t1_01_05_campaign_catalog_integrity_and_icons() -> void:
	assert_not_null(CampaignCatalog.get_mission("s1"), "S1 MissionData must exist")
	var kcc_meeting := CampaignCatalog.get_dialogue("dlg_s1_kcc_meeting")
	assert_not_null(kcc_meeting, "KCC meeting dialogue must exist")
	assert_true(kcc_meeting.is_canon, "dlg_s1_kcc_meeting must be canon")
	assert_eq(kcc_meeting.lines.size(), 2)
	var kcc_alarm := CampaignCatalog.get_dialogue("dlg_s1_kcc_alarm")
	assert_not_null(kcc_alarm, "KCC alarm dialogue must exist")
	assert_true(kcc_alarm.is_canon, "dlg_s1_kcc_alarm must be canon")
	assert_eq(kcc_alarm.lines.size(), 1)
	assert_not_null(CampaignCatalog.get_dialogue("dlg_neo_post_battle"), "Neo post-battle dialogue must exist")
	assert_gt(CampaignCatalog.get_s1_waves().size(), 0, "S1 waves must be non-empty")
	for upg: RunUpgradeData in CampaignCatalog.get_run_upgrades():
		if not upg.icon_path.is_empty():
			assert_true(ResourceLoader.exists(upg.icon_path), "Upgrade icon missing: %s" % upg.icon_path)
	for enemy: EnemyData in CampaignCatalog.get_all_enemies():
		if not enemy.sprite_path.is_empty():
			assert_true(ResourceLoader.exists(enemy.sprite_path), "Enemy sprite missing: %s" % enemy.sprite_path)


func test_t1_02_01_generations_exact_18_sequence_no_s11_to_s19() -> void:
	var gens := CampaignCatalog.get_generations()
	assert_eq(gens.size(), 18, "Must contain exact 18 Galaxy S generations")
	var expected_ids: Array[String] = [
		"s1", "s2", "s3", "s4", "s5", "s6", "s7", "s8", "s9", "s10",
		"s20", "s21", "s22", "s23", "s24", "s25", "s26", "s27"
	]
	var actual_ids: Array[String] = []
	for g: GenerationData in gens:
		actual_ids.append(g.id)
	assert_eq(actual_ids, expected_ids, "Order must be s1..s10 then s20..s27 with NO s11..s19")


func test_t1_02_02_generation_index_and_codes_match() -> void:
	var gens := CampaignCatalog.get_generations()
	var expected_codes: Array[String] = [
		"S1", "S2", "S3", "S4", "S5", "S6", "S7", "S8", "S9", "S10",
		"S20", "S21", "S22", "S23", "S24", "S25", "S26", "S27"
	]
	assert_eq(gens.size(), expected_codes.size())
	for i: int in range(gens.size()):
		assert_eq(gens[i].index, i + 1, "Generation index must be sequential 1..18")
		assert_eq(gens[i].code, expected_codes[i], "Generation code mismatch at index %d" % (i + 1))


func test_t1_02_03_seven_regions_mapped_accurately() -> void:
	var expected_regions := {
		"s1": "Viện Nghiên Cứu Hà Nội",
		"s2": "Viện Nghiên Cứu Hà Nội",
		"s3": "Bãi biển / Đà Nẵng",
		"s4": "Bãi biển / Đà Nẵng",
		"s5": "Bãi biển / Đà Nẵng",
		"s6": "Miền Tây",
		"s7": "Miền Tây",
		"s8": "Miền Tây",
		"s9": "Chợ điện tử",
		"s10": "Chợ điện tử",
		"s20": "Chợ điện tử",
		"s21": "Thành phố về đêm",
		"s22": "Thành phố về đêm",
		"s23": "Thành phố về đêm",
		"s24": "Hang ổ của iPhone",
		"s25": "Hang ổ của iPhone",
		"s26": "Hang ổ của iPhone",
		"s27": "Phòng boss"
	}
	var unique_regions: Dictionary = {}
	for gen_id: String in expected_regions.keys():
		var g := CampaignCatalog.get_generation(gen_id)
		assert_not_null(g, "Missing generation %s" % gen_id)
		assert_eq(g.region_name, expected_regions[gen_id], "Wrong region for %s" % gen_id)
		unique_regions[g.region_name] = true
	assert_eq(unique_regions.size(), 7, "Must span exact 7 regions")


func test_t1_02_04_next_mission_id_progression_chain() -> void:
	assert_eq(CampaignCatalog.get_next_mission_id("s1"), "s2")
	assert_eq(CampaignCatalog.get_next_mission_id("s2"), "s3")
	assert_eq(CampaignCatalog.get_next_mission_id("s10"), "s20", "Must jump s10 -> s20")
	assert_eq(CampaignCatalog.get_next_mission_id("s20"), "s21")
	assert_eq(CampaignCatalog.get_next_mission_id("s25"), "s26")
	assert_eq(CampaignCatalog.get_next_mission_id("s26"), "s27")
	assert_eq(CampaignCatalog.get_next_mission_id("s27"), "")


func test_t1_02_05_stable_snake_case_ids_never_display_names() -> void:
	var re := RegEx.new()
	re.compile("^[a-z0-9_]+$")
	for g: GenerationData in CampaignCatalog.get_generations():
		assert_not_null(re.search(g.id), "Generation ID must be stable ASCII snake_case: %s" % g.id)
		assert_not_null(re.search(g.permanent_upgrade_id), "Perm ID must be stable ASCII snake_case: %s" % g.permanent_upgrade_id)
	for w: WeaponData in CampaignCatalog.get_all_weapons():
		assert_not_null(re.search(w.id), "Weapon ID must be stable ASCII snake_case: %s" % w.id)
	for u: RunUpgradeData in CampaignCatalog.get_run_upgrades():
		assert_not_null(re.search(u.id), "RunUpgrade ID must be stable ASCII snake_case: %s" % u.id)
	for e: EnemyData in CampaignCatalog.get_all_enemies():
		assert_not_null(re.search(e.id), "Enemy ID must be stable ASCII snake_case: %s" % e.id)
