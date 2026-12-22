extends TestBase

## Tier 1 Feature Tests: REQ-14 (Vietnamese UI), REQ-15 (Audio & Accessibility), REQ-16 (Assets/Pooling/Export)


func test_t1_14_01_main_menu_buttons_wired_and_vietnamese() -> void:
	var mm := mount_scene("res://ui/menus/main_menu.tscn") as Control
	await step_process_frames(2)
	var txt := UiInspector.find_all_text(mm)
	for expected: String in ["Tiếp tục", "Chơi mới", "Chọn màn", "Hồ sơ Sam", "Cài đặt", "Thoát"]:
		assert_true(txt.contains(expected), "Main menu missing Vietnamese button '%s'" % expected)
	var unwired := UiInspector.find_unwired_buttons(mm)
	assert_true(unwired.is_empty(), "Main menu must have zero unwired buttons")


func test_t1_14_02_mission_select_renders_18_cards_in_order() -> void:
	var ms := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(2)
	var grid := ms.get_node("%MissionGrid") as GridContainer
	assert_not_null(grid)
	assert_eq(grid.get_child_count(), 18, "MissionSelect must render all 18 Galaxy S generations")
	var txt := UiInspector.find_all_text(grid)
	assert_true(txt.contains("S1 —"))
	assert_true(txt.contains("S10 —"))
	assert_true(txt.contains("S20 —"))
	assert_true(txt.contains("S26 —"))
	assert_true(txt.contains("S27 —"))
	assert_false(txt.contains("S11") or txt.contains("S19"), "Must never display S11..S19")


func test_t1_14_03_sam_profile_renders_live_stats_and_sam_master_portrait() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "evt_prof_s2")
	var sp := mount_scene("res://ui/menus/sam_profile.tscn") as Control
	await step_process_frames(2)
	var portrait := sp.get_node("%PortraitRect") as TextureRect
	assert_not_null(portrait)
	assert_not_null(portrait.texture, "SamProfile portrait texture must not be null")
	if portrait.texture != null:
		assert_true(portrait.texture.resource_path.ends_with("sam_master.png"), "SamProfile must use sam_master.png")
	var txt := UiInspector.find_all_text(sp)
	assert_true(txt.contains("207 px/s"), "SamProfile must show live computed move_speed with perm_s2_slim_design")


func test_t1_14_04_vietnamese_diacritics_and_font_theme_across_ui() -> void:
	var theme := load("res://ui/theme/game_theme.tres") as Theme
	assert_not_null(theme)
	assert_not_null(theme.default_font, "game_theme.tres must define a Vietnamese-capable default_font")

	for scene_path: String in [
		"res://ui/menus/main_menu.tscn",
		"res://ui/menus/mission_select.tscn",
		"res://ui/menus/sam_profile.tscn",
		"res://ui/menus/settings_menu.tscn"
	]:
		var ctrl := mount_scene(scene_path)
		await step_process_frames(2)
		var all_txt := UiInspector.find_all_text(ctrl)
		assert_true(UiInspector.has_vietnamese_diacritics(all_txt), "UI %s must display Vietnamese with diacritics" % scene_path)


func test_t1_14_05_hud_and_result_screen_display_run_metrics() -> void:
	var hud := mount_scene("res://ui/hud/game_hud.tscn") as CanvasLayer
	hud.call("update_vitals", 75.0, 120.0, 15.0, 35.0, 2)
	hud.call("update_timer", 65.0, 105.0, 2, 14)
	hud.call("update_objective", "Nhặt màn hình Galaxy S1 (Super AMOLED)")
	await step_process_frames(1)
	var hud_txt := UiInspector.find_all_text(hud)
	assert_false(hud_txt.contains("75 / 120"), "HP numbers must not appear on top HUD")
	assert_true(hud_txt.contains("LV 2"))
	assert_true(hud_txt.contains("01:05"))
	assert_true(hud_txt.contains("14"))

	var res := mount_scene("res://ui/hud/result_screen.tscn") as CanvasLayer
	res.call("show_result", true, {"elapsed_sec": 105.0, "kills": 33, "level": 4, "wave": 3}, "Super AMOLED (Galaxy S1 (Super AMOLED))", "Màn 02 — S2")
	await step_process_frames(1)
	var res_txt := UiInspector.find_all_text(res)
	assert_true(res_txt.contains("HOÀN THÀNH"))
	assert_true(res_txt.contains("33"))


func test_t1_15_01_audio_bus_layout_has_master_music_sfx_ui() -> void:
	for bus_name: StringName in [&"Master", &"Music", &"SFX", &"UI"]:
		assert_gte(AudioServer.get_bus_index(bus_name), 0, "AudioServer missing bus '%s'" % bus_name)


func test_t1_15_02_standardized_sfx_keys_registered() -> void:
	var clips_var: Variant = AudioManager.get("_clips")
	assert_true(clips_var is Dictionary, "AudioManager must hold registered SFX clips")
	var clips: Dictionary = clips_var as Dictionary
	var required_keys: Array[String] = [
		"crowbar_swing", "crowbar_hit", "electric_cleave", "enemy_die",
		"player_hurt", "enemy_shoot", "xp_pickup", "level_up",
		"permanent_unlock", "beacon_alert", "ui_click", "ui_hover",
		"victory", "defeat"
	]
	for k: String in required_keys:
		assert_true(clips.has(k), "AudioManager missing standardized SFX key '%s'" % k)
		AudioManager.play_sfx(k)


func test_t1_15_03_play_bgm_routes_to_music_bus() -> void:
	assert_true(AudioManager.has_method("play_bgm"), "AudioManager must expose play_bgm(track_id)")
	AudioManager.call("play_bgm", "menu")
	var bgm_player: Node = AudioManager.get("_bgm_player") as Node
	if bgm_player is AudioStreamPlayer:
		assert_eq((bgm_player as AudioStreamPlayer).bus, &"Music")


func test_t1_15_04_volume_settings_update_audio_server_bus_db_and_persist() -> void:
	CampaignProgress.update_settings({"music_vol": 0.5})
	var idx := AudioServer.get_bus_index(&"Music")
	assert_false(AudioServer.is_bus_mute(idx))
	assert_almost_eq(AudioServer.get_bus_volume_db(idx), linear_to_db(0.5), 0.15)
	var loaded := SaveManager.load_settings()
	assert_almost_eq(float(loaded.get("music_vol", -1.0)), 0.5, 0.01)


func test_t1_15_05_settings_menu_has_all_5_accessibility_toggles_and_persists() -> void:
	var sm := mount_scene("res://ui/menus/settings_menu.tscn") as Control
	await step_process_frames(2)
	var dmg_check := sm.get_node("%ShowDamageCheck") as CheckBox
	var flash_check := sm.get_node("%ReduceFlashCheck") as CheckBox
	var shake_check := sm.get_node("%ReduceShakeCheck") as CheckBox
	var auto_pause_check := sm.get_node("%AutoPauseCheck") as CheckBox
	var font_opt := sm.get_node("%FontScaleOption") as OptionButton
	assert_not_null(dmg_check)
	assert_not_null(flash_check)
	assert_not_null(shake_check)
	assert_not_null(auto_pause_check)
	assert_not_null(font_opt)

	# Toggle all 5 accessibility controls via UI signals
	dmg_check.button_pressed = false
	dmg_check.toggled.emit(false)
	flash_check.button_pressed = true
	flash_check.toggled.emit(true)
	shake_check.button_pressed = true
	shake_check.toggled.emit(true)
	auto_pause_check.button_pressed = false
	auto_pause_check.toggled.emit(false)
	font_opt.select(2) # 1.15
	font_opt.item_selected.emit(2)
	await step_process_frames(2)

	assert_false(bool(CampaignProgress.settings["show_damage_numbers"]))
	assert_true(bool(CampaignProgress.settings["reduce_flash"]))
	assert_true(bool(CampaignProgress.settings["reduce_shake"]))
	assert_false(bool(CampaignProgress.settings["auto_pause_on_focus_loss"]))
	assert_almost_eq(float(CampaignProgress.settings["font_scale"]), 1.15, 0.01)

	# Verify persistence via SaveManager.load_settings()
	var loaded := SaveManager.load_settings()
	assert_false(bool(loaded.get("show_damage_numbers", true)))
	assert_true(bool(loaded.get("reduce_flash", false)))
	assert_true(bool(loaded.get("reduce_shake", false)))
	assert_false(bool(loaded.get("auto_pause_on_focus_loss", true)))
	assert_almost_eq(float(loaded.get("font_scale", 1.0)), 1.15, 0.01)


func test_t1_16_01_sam_visual_assets_load_cleanly() -> void:
	for tex_path: String in [
		"res://assets/sprites/sam_master.png",
		"res://assets/sprites/sam_sheet.png",
		"res://assets/sprites/crowbar_slash.png"
	]:
		assert_true(ResourceLoader.exists(tex_path), "Missing Sam asset: %s" % tex_path)
		var tex := load(tex_path) as Texture2D
		assert_not_null(tex)
		assert_gt(tex.get_width(), 0)
		assert_gt(tex.get_height(), 0)


func test_t1_16_02_zero_vampire_survivors_branding_or_assets() -> void:
	var forbidden := ["vampire_survivors", "poncle", "garlic", "santa_water", "king_bible"]
	for path: String in ["res://project.godot", "res://systems/campaign/campaign_catalog.gd", "res://assets/ASSET_MANIFEST.md"]:
		var txt := FileAccess.get_file_as_string(path).to_lower()
		for term: String in forbidden:
			assert_false(txt.contains(term), "Forbidden VS reference '%s' in %s" % [term, path])


func test_t1_16_03_forge_manifest_and_phase1_sprites_load_cleanly() -> void:
	assert_true(FileAccess.file_exists("res://assets/ASSET_MANIFEST.md"))
	for tex_path: String in [
		"res://assets/sprites/s1_awakening_1.png",
		"res://assets/sprites/s1_awakening_2.png",
		"res://assets/sprites/s1_awakening_3.png",
		"res://assets/sprites/kcc_npc.png",
		"res://assets/sprites/item_galaxy_s1.png",
		"res://assets/sprites/item_crowbar_pickup.png",
		"res://assets/sprites/enemy_chaser.png",
		"res://assets/sprites/enemy_runner.png",
		"res://assets/sprites/enemy_heavy.png",
		"res://assets/sprites/enemy_turret.png",
		"res://assets/sprites/enemy_bullet.png",
		"res://assets/sprites/xp_gem_small.png",
		"res://assets/sprites/xp_gem_large.png",
		"res://assets/tiles/rd_floor_tile.png",
		"res://assets/tiles/rd_wall_tile.png"
	]:
		var tex := load(tex_path) as Texture2D
		assert_not_null(tex, "Failed to load sprite %s" % tex_path)
		assert_gt(tex.get_width(), 0)


func test_t1_16_04_object_pool_and_spatial_grid_contract() -> void:
	if not ContractGuard.require_m4_pooling(self):
		return
	var pool_script := load("res://systems/run/object_pool.gd") as GDScript
	var grid_script := load("res://systems/run/spatial_grid.gd") as GDScript
	assert_not_null(pool_script)
	assert_not_null(grid_script)

	var grid: Object = grid_script.new()
	assert_true(grid.has_method("insert") or grid.has_method("add"))
	assert_true(grid.has_method("query_radius") or grid.has_method("query"))


func test_t1_16_05_windows_export_presets_readiness() -> void:
	if not ContractGuard.require_m4_export(self):
		return
	var cfg := ConfigFile.new()
	var err := cfg.load("res://export_presets.cfg")
	assert_eq(err, OK)
	var has_win := false
	for sec: String in cfg.get_sections():
		if str(cfg.get_value(sec, "platform", "")) == "Windows Desktop":
			has_win = true
	assert_true(has_win, "export_presets.cfg must define Windows Desktop preset")
