extends TestBase


func test_main_menu_has_sam_battle_background_art() -> void:
	var mm := mount_scene("res://ui/menus/main_menu.tscn") as Control
	await step_process_frames(2)
	var bg := mm.get_node_or_null("%BackgroundArt") as TextureRect
	assert_not_null(bg, "MainMenu must have BackgroundArt TextureRect")
	assert_not_null(bg.texture, "MainMenu BackgroundArt must load main_menu_bg.png")
	assert_true(bg.texture.resource_path.ends_with("main_menu_bg.png"))


func test_mission_select_fits_portrait_540_without_horizontal_overflow() -> void:
	var ms := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(2)
	assert_lte(ms.get_combined_minimum_size().x, 540.0, "MissionSelect minimum width must fit within 540px portrait")
	var grid := ms.get_node("%MissionGrid") as GridContainer
	assert_eq(grid.get_child_count(), 18, "MissionSelect must display all 18 generations")
	for child: Node in grid.get_children():
		if child is Control:
			var ctrl := child as Control
			assert_lte(ctrl.get_combined_minimum_size().x, 512.0, "Mission card minimum width must fit within 540px portrait")


func test_settings_unlock_all_levels_button_unlocks_all_18_missions() -> void:
	assert_eq(CampaignProgress.unlocked_missions.size(), 1)
	assert_false(CampaignProgress.is_mission_unlocked("s2"))

	var sm := mount_scene("res://ui/menus/settings_menu.tscn") as Control
	await step_process_frames(2)
	var unlock_btn := sm.get_node_or_null("%UnlockAllLevelsButton") as Button
	assert_not_null(unlock_btn, "SettingsMenu must include UnlockAllLevelsButton")
	assert_false(unlock_btn.disabled)

	unlock_btn.pressed.emit()
	await step_process_frames(1)

	assert_eq(CampaignProgress.unlocked_missions.size(), 18, "All 18 generations must be unlocked")
	assert_true(CampaignProgress.is_mission_unlocked("s2"))
	assert_true(CampaignProgress.is_mission_unlocked("s26"))
	assert_true(CampaignProgress.is_mission_unlocked("s27"))
	assert_true(CampaignProgress.is_color_world_unlocked(), "Unlocking all levels must also unlock Super AMOLED world color")
	assert_true(unlock_btn.disabled, "Button disables once all levels are unlocked")
