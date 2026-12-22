extends TestBase

## Tier 1 Feature Coverage — Unified Neon Frame Menu Redesign, Display Aspect & Asset Hygiene (F7) (6 tests)

const CYBER_FRAME_PATH: String = "res://assets/ui/quiz_cyberpunk_frame.png"
const MAIN_MENU_BG_PATH: String = "res://assets/ui/main_menu_bg.png"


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


func _has_cyberpunk_frame_style(root: Node) -> bool:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is PanelContainer or n is Panel:
			var ctrl := n as Control
			var sb: StyleBox = ctrl.get_theme_stylebox("panel")
			if sb is StyleBoxTexture:
				var sbt := sb as StyleBoxTexture
				if sbt.texture != null and sbt.texture.resource_path == CYBER_FRAME_PATH:
					if sbt.texture_margin_left > 0.0 and sbt.texture_margin_top > 0.0 and sbt.texture_margin_right > 0.0 and sbt.texture_margin_bottom > 0.0:
						return true
		elif n is NinePatchRect:
			var np := n as NinePatchRect
			if np.texture != null and np.texture.resource_path == CYBER_FRAME_PATH:
				return true
		for child: Node in n.get_children():
			stack.append(child)
	return false


func _collect_files_recursive(dir_path: String, out_files: Array[String], exclude_dirs: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var item_name: String = dir.get_next()
	while not item_name.is_empty():
		if item_name.begins_with("."):
			item_name = dir.get_next()
			continue
		var full_path: String = dir_path.path_join(item_name)
		if dir.current_is_dir():
			if not exclude_dirs.has(item_name):
				_collect_files_recursive(full_path, out_files, exclude_dirs)
		else:
			out_files.append(full_path)
		item_name = dir.get_next()
	dir.list_dir_end()


func test_t1_neon_01_all_5_menus_use_quiz_cyberpunk_frame() -> void:
	var menu_paths: Array[String] = [
		"res://ui/menus/main_menu.tscn",
		"res://ui/menus/mission_select.tscn",
		"res://ui/menus/sam_profile.tscn",
		"res://ui/menus/settings_menu.tscn",
		"res://ui/hud/pause_menu.tscn"
	]
	for path: String in menu_paths:
		var ui := mount_scene(path)
		assert_not_null(ui, "Failed to mount %s" % path)
		if ui == null:
			continue
		if path.ends_with("pause_menu.tscn"):
			var empty_run: Array[Dictionary] = []
			var empty_perm: Array[String] = []
			ui.call("open_pause", empty_run, empty_perm, "")
		await step_process_frames(2)
		assert_true(_has_cyberpunk_frame_style(ui), "Menu '%s' must use quiz_cyberpunk_frame.png StyleBoxTexture" % path)
		ui.queue_free()
		_mounted_nodes.erase(ui)
		await step_process_frames(2)


func test_t1_neon_02_main_menu_retains_main_menu_bg_and_required_contracts() -> void:
	var mm := mount_scene("res://ui/menus/main_menu.tscn") as Control
	await step_process_frames(2)

	var bg := mm.get_node_or_null("%BackgroundArt") as TextureRect
	assert_not_null(bg, "MainMenu must retain %BackgroundArt")
	if bg != null:
		assert_not_null(bg.texture)
		if bg.texture != null:
			assert_eq(bg.texture.resource_path, MAIN_MENU_BG_PATH)
		assert_true(bg.visible, "MainMenu %BackgroundArt must be visible")

	for node_name: String in ["%ContinueButton", "%NewGameButton", "%ConfirmNewGameOverlay", "%CancelNewGameButton", "%ConfirmNewGameButton"]:
		assert_not_null(mm.get_node_or_null(node_name), "MainMenu missing required node %s" % node_name)

	var txt: String = UiInspector.find_all_text(mm)
	for label_txt: String in ["Tiếp tục", "Chơi mới", "Chọn màn", "Hồ sơ Sam", "Cài đặt", "Thoát"]:
		assert_true(txt.contains(label_txt), "MainMenu missing required Vietnamese label '%s'" % label_txt)
	assert_true(UiInspector.find_unwired_buttons(mm).is_empty(), "MainMenu must have zero unwired buttons")


func test_t1_neon_03_sam_profile_neon_frame_and_contracts() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "evt_t1_neon_03")
	var sp := mount_scene("res://ui/menus/sam_profile.tscn") as Control
	await step_process_frames(2)

	assert_true(_has_cyberpunk_frame_style(sp), "SamProfile must use quiz_cyberpunk_frame.png")
	var portrait := sp.get_node_or_null("%PortraitRect") as TextureRect
	assert_not_null(portrait, "SamProfile must expose %PortraitRect")
	if portrait != null:
		assert_not_null(portrait.texture, "SamProfile %PortraitRect must load sam_master.png")
		if portrait.texture != null:
			assert_true(portrait.texture.resource_path.ends_with("sam_master.png"))

	var txt: String = UiInspector.find_all_text(sp)
	assert_true(txt.contains("207 px/s"), "SamProfile must show upgraded move speed '207 px/s'")
	assert_true(txt.contains("Đã mở") or txt.contains("Giáp chân") or txt.contains("Unlocked") or txt.contains("Greaves") or txt.contains("Slim"), "SamProfile must reflect unlocked permanent upgrade")
	assert_true(UiInspector.has_vietnamese_diacritics(txt))
	assert_true(UiInspector.find_unwired_buttons(sp).is_empty(), "SamProfile must have zero unwired buttons")


func test_t1_neon_04_settings_menu_neon_frame_and_contracts() -> void:
	var sm := mount_scene("res://ui/menus/settings_menu.tscn") as Control
	await step_process_frames(2)

	assert_true(_has_cyberpunk_frame_style(sm), "SettingsMenu must use quiz_cyberpunk_frame.png")
	for node_name: String in [
		"%ShowDamageCheck",
		"%ReduceFlashCheck",
		"%ReduceShakeCheck",
		"%AutoPauseCheck",
		"%FontScaleOption",
		"%UnlockAllLevelsButton",
		"%BackButton"
	]:
		assert_not_null(sm.get_node_or_null(node_name), "SettingsMenu missing required control %s" % node_name)

	assert_true(UiInspector.find_unwired_buttons(sm).is_empty(), "SettingsMenu must have zero unwired buttons")
	assert_true(UiInspector.has_vietnamese_diacritics(UiInspector.find_all_text(sm)))


func test_t1_neon_05_pause_menu_neon_frame_and_contracts() -> void:
	var pm := mount_scene("res://ui/hud/pause_menu.tscn") as CanvasLayer
	var run_upgs: Array[Dictionary] = [{"id": "upg_crowbar_force", "name": "Lực Xà Beng", "level": 2}]
	var perm_upgs: Array[String] = ["perm_s1_super_amoled"]
	pm.call("open_pause", run_upgs, perm_upgs, "Mất tiêu điểm")
	await step_process_frames(2)

	assert_true(pm.visible, "open_pause() must make PauseMenu visible")
	assert_true(_has_cyberpunk_frame_style(pm), "PauseMenu must use quiz_cyberpunk_frame.png")

	var resume_btn := pm.get_node_or_null("%ResumeButton") as Button
	var dmg_check := pm.get_node_or_null("%PauseShowDamageCheck") as CheckBox
	var reason_lbl := pm.get_node_or_null("%ReasonLabel") as Label
	var settings_btn := pm.get_node_or_null("%SettingsToggleButton") as Button
	var inline_panel := pm.get_node_or_null("%InlineSettingsPanel") as Control
	assert_not_null(resume_btn)
	assert_not_null(dmg_check)
	assert_not_null(reason_lbl)
	assert_not_null(settings_btn)
	assert_not_null(inline_panel)
	if reason_lbl != null:
		assert_true(reason_lbl.visible)
		assert_eq(reason_lbl.text, "Mất tiêu điểm")
	if inline_panel != null and settings_btn != null:
		assert_false(inline_panel.visible)
		settings_btn.pressed.emit()
		await step_process_frames(2)
		assert_true(inline_panel.visible, "%SettingsToggleButton must toggle %InlineSettingsPanel visible")
		assert_true(dmg_check.is_visible_in_tree())

	assert_true(UiInspector.find_unwired_buttons(pm).is_empty(), "PauseMenu must have zero unwired buttons")
	pm.call("close_pause")
	await step_process_frames(1)
	assert_false(pm.visible, "close_pause() must hide PauseMenu")


func test_t1_neon_06_project_display_aspect_keep_and_zero_unused_assets() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://project.godot"), OK)
	assert_eq(int(cfg.get_value("display", "window/size/viewport_width", 0)), 1080)
	assert_eq(int(cfg.get_value("display", "window/size/viewport_height", 0)), 1920)
	assert_eq(str(cfg.get_value("display", "window/stretch/mode", "")), "canvas_items")
	assert_eq(str(cfg.get_value("display", "window/stretch/aspect", "")), "keep", "project.godot must explicitly configure window/stretch/aspect='keep'")
	assert_eq(str(ProjectSettings.get_setting("display/window/stretch/aspect", "")), "keep")

	var asset_files: Array[String] = []
	_collect_files_recursive("res://assets", asset_files, [])
	var project_files: Array[String] = []
	_collect_files_recursive("res://", project_files, ["addons", "builds", "tests"])
	var corpus: String = FileAccess.get_file_as_string("res://project.godot") + "\n"
	for pf: String in project_files:
		if pf.ends_with(".gd") or pf.ends_with(".tscn") or pf.ends_with(".tres") or pf.ends_with(".cfg") or pf.ends_with(".gdshader"):
			corpus += FileAccess.get_file_as_string(pf) + "\n"

	for af: String in asset_files:
		if af.ends_with(".import"):
			var base_path: String = af.substr(0, af.length() - ".import".length())
			assert_true(FileAccess.file_exists(base_path), "Orphan .import file in assets: %s" % af)
			continue
		if af.ends_with("ASSET_MANIFEST.md") or af.ends_with("OFL-Inter-LICENSE.txt") or af.ends_with("Galmuri-LICENSE.txt"):
			continue
		assert_true(FileAccess.file_exists(af + ".import"), "Missing .import for asset: %s" % af)
		assert_true(corpus.contains(af), "Unused asset in res://assets/: %s" % af)
