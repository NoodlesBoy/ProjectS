extends TestBase

## Tier 2 Boundary & Corner Cases — Unified Neon Menus, 540x960 Bounds & 9-Patch Safety (F7) (6 tests)

const CYBER_FRAME_PATH: String = "res://assets/ui/quiz_cyberpunk_frame.png"


func before_each() -> void:
	super.before_each()
	_reset_scene_router_state()


func after_each() -> void:
	_reset_scene_router_state()
	await super.after_each()


func _reset_scene_router_state() -> void:
	if SceneRouter.has_method("set_selected_difficulty"):
		SceneRouter.call("set_selected_difficulty", "normal")
	else:
		SceneRouter.set("selected_difficulty", "normal")
	SceneRouter.selected_mission_id = "s1"
	SceneRouter.pending_carried_run_state = null


func _assert_cyberpunk_9patch_not_crushed(root: Node, label_ctx: String) -> void:
	var found_any: bool = false
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Control and (n as Control).is_visible_in_tree():
			var ctrl := n as Control
			if n is PanelContainer or n is Panel:
				var sb: StyleBox = ctrl.get_theme_stylebox("panel")
				if sb is StyleBoxTexture:
					var sbt := sb as StyleBoxTexture
					if sbt.texture != null and sbt.texture.resource_path == CYBER_FRAME_PATH:
						found_any = true
						assert_lte(
							sbt.texture_margin_left + sbt.texture_margin_right,
							ctrl.size.x + 0.5,
							"%s (%s): horizontal 9-patch margins exceed panel width %.1f" % [label_ctx, ctrl.name, ctrl.size.x]
						)
						assert_lte(
							sbt.texture_margin_top + sbt.texture_margin_bottom,
							ctrl.size.y + 0.5,
							"%s (%s): vertical 9-patch margins exceed panel height %.1f" % [label_ctx, ctrl.name, ctrl.size.y]
						)
			elif n is NinePatchRect:
				var np := n as NinePatchRect
				if np.texture != null and np.texture.resource_path == CYBER_FRAME_PATH:
					found_any = true
					assert_lte(float(np.patch_margin_left + np.patch_margin_right), ctrl.size.x + 0.5, "%s NinePatchRect X margins crushed" % label_ctx)
					assert_lte(float(np.patch_margin_top + np.patch_margin_bottom), ctrl.size.y + 0.5, "%s NinePatchRect Y margins crushed" % label_ctx)
		for child: Node in n.get_children():
			stack.append(child)
	assert_true(found_any, "%s must have at least one visible quiz_cyberpunk_frame.png panel" % label_ctx)


func _find_visible_panel_ancestor(ctrl: Control) -> PanelContainer:
	var cur: Node = ctrl
	while cur != null:
		if cur is PanelContainer and (cur as Control).is_visible_in_tree():
			if cur.name == "MainPanel" or cur.get_parent() is CenterContainer:
				return cur as PanelContainer
		cur = cur.get_parent()
	return null


func test_t2_neon_01_all_5_menus_non_zero_and_width_le_540_at_font_scale_09_10_115() -> void:
	var menu_paths: Array[String] = [
		"res://ui/menus/main_menu.tscn",
		"res://ui/menus/mission_select.tscn",
		"res://ui/menus/sam_profile.tscn",
		"res://ui/menus/settings_menu.tscn",
		"res://ui/hud/pause_menu.tscn"
	]
	for sc: float in [0.9, 1.0, 1.15]:
		CampaignProgress.update_settings({"font_scale": sc})
		for path: String in menu_paths:
			var ui := mount_scene(path)
			assert_not_null(ui)
			if ui == null:
				continue
			if path.ends_with("pause_menu.tscn"):
				var empty_run: Array[Dictionary] = []
				var empty_perm: Array[String] = []
				ui.call("open_pause", empty_run, empty_perm, "Mất tiêu điểm")
			await step_process_frames(3)
			var bad: Array[Control] = UiInspector.find_zero_size_visible_controls(ui)
			assert_true(bad.is_empty(), "Zero-size visible controls in %s at font_scale=%.2f" % [path, sc])
			if ui is Control:
				assert_lte((ui as Control).get_combined_minimum_size().x, 540.0, "%s min width <= 540 at font_scale=%.2f" % [path, sc])
			else:
				var resume_btn := ui.get_node_or_null("%ResumeButton") as Control
				assert_not_null(resume_btn)
				if resume_btn != null:
					var main_panel: PanelContainer = _find_visible_panel_ancestor(resume_btn)
					assert_not_null(main_panel)
					if main_panel != null:
						assert_lte(main_panel.get_combined_minimum_size().x, 540.0, "PauseMenu MainPanel min width <= 540 at font_scale=%.2f" % sc)
			ui.queue_free()
			_mounted_nodes.erase(ui)
			await step_process_frames(2)


func test_t2_neon_02_short_neon_panels_do_not_crush_9patch_margins() -> void:
	CampaignProgress.call("complete_mission", "s1", "normal")

	# 1. MainMenu (both main panel and ConfirmNewGameOverlay panel)
	var mm := mount_scene("res://ui/menus/main_menu.tscn") as Control
	await step_process_frames(2)
	(mm.get_node("%NewGameButton") as Button).pressed.emit()
	await step_process_frames(2)
	_assert_cyberpunk_9patch_not_crushed(mm, "MainMenu+ConfirmOverlay")
	mm.queue_free()
	_mounted_nodes.erase(mm)
	await step_process_frames(2)

	# 2. MissionSelect, SamProfile, SettingsMenu
	for path: String in [
		"res://ui/menus/mission_select.tscn",
		"res://ui/menus/sam_profile.tscn",
		"res://ui/menus/settings_menu.tscn"
	]:
		var ui := mount_scene(path)
		await step_process_frames(2)
		_assert_cyberpunk_9patch_not_crushed(ui, path)
		ui.queue_free()
		_mounted_nodes.erase(ui)
		await step_process_frames(2)

	# 3. PauseMenu with InlineSettingsPanel visible
	var pm := mount_scene("res://ui/hud/pause_menu.tscn") as CanvasLayer
	var empty_run: Array[Dictionary] = []
	var empty_perm: Array[String] = []
	pm.call("open_pause", empty_run, empty_perm, "Mất tiêu điểm")
	await step_process_frames(2)
	(pm.get_node("%SettingsToggleButton") as Button).pressed.emit()
	await step_process_frames(2)
	_assert_cyberpunk_9patch_not_crushed(pm, "PauseMenu+InlineSettings")
	pm.queue_free()
	_mounted_nodes.erase(pm)
	await step_process_frames(2)


func test_t2_neon_03_settings_menu_autopause_and_font_row_no_clip_at_115() -> void:
	CampaignProgress.update_settings({"font_scale": 1.15})
	var sm := mount_scene("res://ui/menus/settings_menu.tscn") as Control
	await step_process_frames(3)
	assert_lte(sm.get_combined_minimum_size().x, 540.0)

	for node_name: String in ["%AutoPauseCheck", "%FontScaleOption", "%MasterValue", "%BackButton", "%UnlockAllLevelsButton"]:
		var ctrl := sm.get_node_or_null(node_name) as Control
		assert_not_null(ctrl, "Missing %s in SettingsMenu" % node_name)
		if ctrl != null:
			var r: Rect2 = ctrl.get_global_rect()
			assert_gte(r.position.x, 0.0, "%s left edge >= 0 at font_scale=1.15" % node_name)
			assert_lte(r.end.x, 540.0 + 0.5, "%s right edge %.1f <= 540 at font_scale=1.15" % [node_name, r.end.x])


func test_t2_neon_04_sam_profile_headers_wrap_and_scroll_usable_at_115() -> void:
	var perm_keys: Array = CampaignCatalog.get_permanent_upgrades().keys()
	var claimed_count: int = 0
	for k: Variant in perm_keys:
		if claimed_count >= 6:
			break
		CampaignProgress.claim_permanent_upgrade(str(k), "evt_t2_neon_04_%d" % claimed_count)
		claimed_count += 1

	CampaignProgress.update_settings({"font_scale": 1.15})
	var sp := mount_scene("res://ui/menus/sam_profile.tscn") as Control
	await step_process_frames(3)
	assert_lte(sp.get_combined_minimum_size().x, 540.0)

	for lbl: Label in UiInspector.collect_labels(sp):
		if lbl.is_visible_in_tree():
			var lr: Rect2 = lbl.get_global_rect()
			assert_gte(lr.position.x, 0.0)
			assert_lte(lr.end.x, 540.0 + 0.5, "SamProfile label '%s' overflowed 540px: %.1f" % [lbl.text, lr.end.x])

	var perm_list := sp.get_node_or_null("%PermanentUpgradeList") as Control
	assert_not_null(perm_list)
	if perm_list != null:
		var scroll := perm_list.get_parent() as ScrollContainer
		assert_not_null(scroll, "%PermanentUpgradeList must sit inside a ScrollContainer")
		if scroll != null:
			var sr: Rect2 = scroll.get_global_rect()
			assert_lte(sr.end.x, 540.0 + 0.5)
			assert_gte(scroll.size.y, 120.0, "SamProfile upgrade ScrollContainer height %.1f must stay usable (>=120px)" % scroll.size.y)


func test_t2_neon_05_pause_menu_crowded_upgrades_and_inline_settings_fit_540x960_at_115() -> void:
	CampaignProgress.update_settings({"font_scale": 1.15})
	var pm := mount_scene("res://ui/hud/pause_menu.tscn") as CanvasLayer

	var run_upgs: Array[Dictionary] = []
	var catalog_runs: Array[RunUpgradeData] = CampaignCatalog.get_run_upgrades()
	for i: int in range(mini(8, catalog_runs.size())):
		run_upgs.append({"id": catalog_runs[i].id, "name": catalog_runs[i].name, "level": (i % 3) + 1})

	var perm_upgs: Array[String] = []
	for k: Variant in CampaignCatalog.get_permanent_upgrades().keys():
		if perm_upgs.size() >= 6:
			break
		perm_upgs.append(str(k))

	pm.call("open_pause", run_upgs, perm_upgs, "Trò chơi tự động tạm dừng khi cửa sổ mất tiêu điểm.")
	await step_process_frames(2)

	var settings_btn := pm.get_node("%SettingsToggleButton") as Button
	settings_btn.pressed.emit()
	await step_process_frames(3)

	var inline_panel := pm.get_node("%InlineSettingsPanel") as Control
	assert_true(inline_panel.visible)
	assert_true(UiInspector.find_zero_size_visible_controls(pm).is_empty(), "Crowded PauseMenu must have zero-size controls empty")

	var resume_btn := pm.get_node("%ResumeButton") as Button
	assert_true(resume_btn.is_visible_in_tree())
	assert_false(resume_btn.disabled)

	var main_panel: PanelContainer = _find_visible_panel_ancestor(resume_btn)
	assert_not_null(main_panel, "PauseMenu must wrap content in a visible MainPanel")
	if main_panel != null:
		var r: Rect2 = main_panel.get_global_rect()
		assert_gte(r.position.x, 0.0, "PauseMenu MainPanel left >= 0")
		assert_lte(r.end.x, 540.0 + 0.5, "PauseMenu MainPanel right %.1f <= 540" % r.end.x)
		assert_gte(r.position.y, 0.0, "PauseMenu MainPanel top >= 0")
		assert_lte(r.end.y, 960.0 + 0.5, "PauseMenu MainPanel bottom %.1f <= 960" % r.end.y)


func test_t2_neon_06_main_menu_confirm_overlay_bounds_and_escape_close() -> void:
	CampaignProgress.call("complete_mission", "s1", "normal")
	CampaignProgress.update_settings({"font_scale": 1.15})

	var mm := mount_scene("res://ui/menus/main_menu.tscn") as Control
	await step_process_frames(2)
	var new_btn := mm.get_node("%NewGameButton") as Button
	var overlay := mm.get_node("%ConfirmNewGameOverlay") as Control
	var cancel_btn := mm.get_node("%CancelNewGameButton") as Button
	var confirm_btn := mm.get_node("%ConfirmNewGameButton") as Button

	new_btn.pressed.emit()
	await step_process_frames(2)
	assert_true(overlay.visible, "%ConfirmNewGameOverlay must open when save exists")
	assert_true(UiInspector.find_zero_size_visible_controls(mm).is_empty())

	for ctrl: Control in [cancel_btn, confirm_btn, _find_visible_panel_ancestor(cancel_btn)]:
		assert_not_null(ctrl)
		if ctrl != null:
			var r: Rect2 = ctrl.get_global_rect()
			assert_gte(r.position.x, 0.0)
			assert_lte(r.end.x, 540.0 + 0.5, "Confirm overlay control %s overflowed 540px: %.1f" % [ctrl.name, r.end.x])
			assert_gte(r.position.y, 0.0)
			assert_lte(r.end.y, 960.0 + 0.5)

	InputSim.tap_action_event(get_tree(), "pause_game")
	await step_process_frames(2)
	assert_false(overlay.visible, "Pressing pause_game (Esc) must close %ConfirmNewGameOverlay")
