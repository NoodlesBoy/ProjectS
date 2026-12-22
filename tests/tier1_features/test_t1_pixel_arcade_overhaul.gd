extends TestBase

## Tier 1 Feature Coverage — Pixel Arcade Visual Overhaul & EN/VI/KO Typography (M5)

const GALMURI_FONT_PATH: String = "res://assets/fonts/Galmuri11.ttf"
const MAIN_MENU_SCENE: String = "res://ui/menus/main_menu.tscn"
const MISSION_SELECT_SCENE: String = "res://ui/menus/mission_select.tscn"
const GAME_HUD_SCENE: String = "res://ui/hud/game_hud.tscn"
const BOSS_WARNING_SCENE: String = "res://ui/hud/boss_warning_overlay.tscn"


func before_each() -> void:
	super.before_each()
	if has_node("/root/L10n"):
		L10n.test_language_override = ""
		L10n.set_language("vi")


func after_each() -> void:
	if has_node("/root/L10n"):
		L10n.test_language_override = "vi"
	await super.after_each()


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


func _assert_text_glyphs_supported(font: Font, text_val: String, ctx: String) -> void:
	for i: int in range(text_val.length()):
		var cp: int = text_val.unicode_at(i)
		if cp < 32:
			continue
		assert_true(font.has_char(cp), "Missing glyph U+%04X ('%s') in Galmuri11 for %s: '%s'" % [cp, text_val[i], ctx, text_val])


func test_pixel_arcade_project_and_typography_config() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://project.godot"), OK)
	assert_eq(int(cfg.get_value("display", "window/size/viewport_width", 0)), 1080)
	assert_eq(int(cfg.get_value("display", "window/size/viewport_height", 0)), 1920)
	assert_eq(str(cfg.get_value("display", "window/stretch/mode", "")), "canvas_items")
	assert_eq(str(ProjectSettings.get_setting("display/window/stretch/aspect", "")), "keep")
	assert_almost_eq(float(cfg.get_value("display", "window/stretch/scale", 0.0)), 2.0, 0.01)
	assert_eq(int(cfg.get_value("rendering", "textures/canvas_textures/default_texture_filter", -1)), 0)

	for tres_path: String in [
		"res://ui/theme/vietnamese_font.tres",
		"res://ui/theme/font_subhead.tres",
		"res://ui/theme/font_head.tres"
	]:
		var raw: String = FileAccess.get_file_as_string(tres_path)
		assert_true(raw.contains(GALMURI_FONT_PATH), "%s must reference Galmuri11.ttf" % tres_path)
	var theme_raw: String = FileAccess.get_file_as_string("res://ui/theme/game_theme.tres")
	assert_true(theme_raw.contains("res://ui/theme/vietnamese_font.tres"), "game_theme.tres must use vietnamese_font.tres")

	var ui_files: Array[String] = []
	_collect_files_recursive("res://ui", ui_files, [])
	for uf: String in ui_files:
		if uf.ends_with(".tscn"):
			var scene_raw: String = FileAccess.get_file_as_string(uf)
			assert_false(scene_raw.contains("Inter-Regular.otf"), "Scene '%s' must not reference Inter-Regular.otf directly" % uf)

	var bw_src: String = FileAccess.get_file_as_string("res://ui/hud/boss_warning_overlay.gd")
	assert_true(bw_src.contains("UiTypography.FONT_HEAD"), "BossWarningOverlay must use UiTypography.FONT_HEAD")
	assert_false(bw_src.contains("ThemeDB.fallback_font"), "BossWarningOverlay must not use ThemeDB.fallback_font")

	var bw := mount_scene(BOSS_WARNING_SCENE) as CanvasLayer
	assert_not_null(bw)
	bw.call("trigger_warning", "HTC M7")
	await step_process_frames(2)
	assert_true(bw.visible)
	assert_eq(get_errors().size(), 0)


func test_main_menu_pixel_arcade_layout_and_non_destructive_sfx_toggle() -> void:
	SaveManager.delete_save()
	CampaignProgress.update_settings({"sfx_vol": 0.72, "sfx_muted": false})
	var mm := mount_scene(MAIN_MENU_SCENE) as Control
	await step_process_frames(3)

	var title_1 := mm.get_node_or_null("%TitleLine1") as Label
	var hero_s := mm.get_node_or_null("%HeroSLabel") as Label
	var credit_pill := mm.find_child("ArcadeCreditPill", true, false) as Control
	var edition_pill := mm.find_child("EditionPillCenter", true, false) as Control
	var status_lbl := mm.get_node_or_null("%StatusLabel") as Control
	var sfx_pill := mm.get_node_or_null("%SfxTogglePill") as Button
	var lang_btn := mm.find_child("LanguageFlagButton", true, false) as Button
	var new_btn := mm.get_node_or_null("%NewGameButton") as Button

	assert_not_null(title_1)
	assert_not_null(hero_s)
	assert_not_null(credit_pill)
	assert_not_null(sfx_pill)
	assert_not_null(lang_btn)
	assert_not_null(new_btn)

	if title_1 != null and hero_s != null:
		assert_true(title_1.is_visible_in_tree())
		assert_true(hero_s.is_visible_in_tree())
		assert_eq(title_1.text, "CHRONICLES OF")
		assert_eq(hero_s.text, "S")
	if credit_pill != null:
		assert_false(credit_pill.visible, "ArcadeCreditPill must be hidden on clean Main Menu")
	if edition_pill != null:
		assert_false(edition_pill.visible, "EditionPillCenter must be hidden on clean Main Menu")
	if status_lbl != null:
		assert_false(status_lbl.visible, "StatusLabel must be hidden on clean Main Menu")
	if lang_btn != null:
		assert_true(lang_btn.is_visible_in_tree())
	# Verify Kick Off 36-strip wipe & pixel burst API on SceneRouter
	assert_eq(SceneRouter.WIPE_STRIPS, 36, "SceneRouter wipe must use 36 horizontal strips (3x density)")
	SceneRouter.spawn_ui_burst(Vector2(270.0, 480.0))
	SceneRouter.start_wipe_preview("in", 0.55)
	assert_true(SceneRouter.is_wipe_active())
	SceneRouter.clear_wipe_preview()
	assert_false(SceneRouter.is_wipe_active())
	# Verify clicking New Game with no save opens Difficulty selector modal cleanly
	if new_btn != null:
		var confirm_ov := mm.get_node_or_null("%ConfirmNewGameOverlay") as Control
		var cancel_ov := mm.get_node_or_null("%CancelNewGameButton") as Button
		var hard_diff_btn := mm.find_child("NewGameDiff_hard", true, false) as Button
		assert_not_null(confirm_ov)
		assert_not_null(hard_diff_btn, "New Game overlay must provide difficulty selection buttons")
		new_btn.pressed.emit()
		await step_process_frames(2)
		assert_true(confirm_ov.visible, "NewGameButton must open difficulty selection modal even without existing save")
		if hard_diff_btn != null:
			hard_diff_btn.pressed.emit()
			await step_process_frames(1)
			assert_eq(SceneRouter.get_selected_difficulty(), "hard", "Selecting Hard in New Game modal must update SceneRouter difficulty")
		if cancel_ov != null:
			cancel_ov.pressed.emit()
			await step_process_frames(1)
			assert_false(confirm_ov.visible)
		SceneRouter.set_selected_difficulty(SceneRouter.DEFAULT_DIFFICULTY)
	if new_btn != null:
		var cta_sb: StyleBox = new_btn.get_theme_stylebox("normal")
		assert_true(cta_sb is StyleBoxTexture, "Primary CTA must use glossy pixel StyleBoxTexture")
		if cta_sb is StyleBoxTexture:
			assert_not_null((cta_sb as StyleBoxTexture).texture)

	# Non-destructive sfx_muted toggling
	assert_false(CampaignProgress.is_sfx_muted())
	sfx_pill.pressed.emit()
	await step_process_frames(2)
	assert_true(CampaignProgress.is_sfx_muted(), "SfxTogglePill must toggle sfx_muted = true")
	assert_almost_eq(float(CampaignProgress.settings.get("sfx_vol", 0.0)), 0.72, 0.01, "sfx_muted must not overwrite sfx_vol")

	sfx_pill.pressed.emit()
	await step_process_frames(2)
	assert_false(CampaignProgress.is_sfx_muted(), "SfxTogglePill must toggle sfx_muted = false")
	assert_almost_eq(float(CampaignProgress.settings.get("sfx_vol", 0.0)), 0.72, 0.01, "sfx_muted must preserve sfx_vol")


func test_stage_select_horizontal_cards_launch_and_locked_non_launch() -> void:
	# 1. Fresh save: s2..s10, s20..s27 must be disabled and non-launchable
	var ms_locked := mount_scene(MISSION_SELECT_SCENE) as Control
	await step_process_frames(3)
	var overlay_locked := ms_locked.get_node_or_null("DifficultySelectOverlay") as Control
	assert_not_null(overlay_locked, "DifficultySelectOverlay must be constructed")
	assert_false(overlay_locked.visible)
	for locked_id: String in ["s2", "s3", "s4", "s5", "s6", "s7", "s8", "s9", "s10", "s20", "s21", "s22", "s23", "s24", "s25", "s26", "s27"]:
		var locked_btn := ms_locked.find_child("PlayButton_%s" % locked_id, true, false) as Button
		assert_not_null(locked_btn, "Missing PlayButton_%s" % locked_id)
		if locked_btn != null:
			assert_true(locked_btn.disabled, "PlayButton_%s must be disabled when locked" % locked_id)
			locked_btn.pressed.emit()
			await step_process_frames(1)
			assert_false(overlay_locked.visible, "Locked stage %s must not open DifficultySelectOverlay" % locked_id)
			assert_null(get_tree().current_scene, "Locked stage %s must not launch scene" % locked_id)
	ms_locked.queue_free()
	_mounted_nodes.erase(ms_locked)
	await step_process_frames(2)

	# 2. Unlock all 18 stages -> horizontal 18-card grid, all playable stages open DifficultySelectOverlay
	CampaignProgress.unlock_all_missions()
	var ms := mount_scene(MISSION_SELECT_SCENE) as Control
	await step_process_frames(3)

	var scroll := ms.get_node_or_null("%MissionScroll") as ScrollContainer
	var grid := ms.get_node_or_null("%MissionGrid") as GridContainer
	assert_not_null(scroll)
	assert_not_null(grid)
	assert_eq(grid.columns, 18, "MissionGrid must arrange all 18 stages horizontally")
	assert_eq(grid.get_child_count(), 18)
	assert_ne(scroll.horizontal_scroll_mode, ScrollContainer.SCROLL_MODE_DISABLED)
	assert_eq(scroll.vertical_scroll_mode, ScrollContainer.SCROLL_MODE_DISABLED)

	var overlay := ms.get_node_or_null("DifficultySelectOverlay") as Control
	assert_not_null(overlay, "DifficultySelectOverlay must be constructed")
	assert_false(overlay.visible)

	# All 18 stages s1..s10, s20..s27 are playable and enabled once unlocked
	for playable_id: String in CampaignCatalog.GENERATION_SEQUENCE:
		var play_btn := ms.find_child("PlayButton_%s" % playable_id, true, false) as Button
		assert_not_null(play_btn, "Missing PlayButton_%s" % playable_id)
		if play_btn != null:
			assert_false(play_btn.disabled, "PlayButton_%s must be enabled when unlocked" % playable_id)
	for sample_id: String in ["s1", "s2", "s3", "s4", "s5", "s6", "s27"]:
		var sample_btn := ms.find_child("PlayButton_%s" % sample_id, true, false) as Button
		if sample_btn != null:
			sample_btn.pressed.emit()
			await step_process_frames(1)
			assert_true(overlay.visible, "PlayButton_%s must open DifficultySelectOverlay" % sample_id)
			var cancel_btn := ms.find_child("ModalCancelButton", true, false) as Button
			assert_not_null(cancel_btn)
			cancel_btn.pressed.emit()
			await step_process_frames(1)
			assert_false(overlay.visible)

	# Launch S3 on Hard via DifficultySelectOverlay
	var s3_play := ms.find_child("PlayButton_s3", true, false) as Button
	s3_play.pressed.emit()
	await step_process_frames(1)
	var hard_btn := ms.find_child("ModalDiff_hard", true, false) as Button
	var start_btn := ms.find_child("ModalStartButton", true, false) as Button
	assert_not_null(hard_btn)
	assert_not_null(start_btn)
	hard_btn.pressed.emit()
	await step_process_frames(1)
	start_btn.pressed.emit()
	await step_process_frames(3)

	var launched := get_tree().current_scene as S3DanangBeachMission
	assert_not_null(launched, "ModalStartButton must launch S3DanangBeachMission")
	if launched != null:
		assert_eq(launched.run_state.difficulty_id, "hard")


func test_i18n_en_vi_ko_glyphs_and_no_clipping_across_ui() -> void:
	var galmuri := load(GALMURI_FONT_PATH) as FontFile
	assert_not_null(galmuri, "Galmuri11.ttf must load as FontFile")

	CampaignProgress.unlock_all_missions()
	CampaignProgress.complete_mission("s1", "normal")

	for lang: String in ["en", "vi", "ko"]:
		L10n.test_language_override = ""
		L10n.set_language(lang)
		CampaignProgress.update_settings({"font_scale": 1.0})

		# 1. MainMenu
		var mm := mount_scene(MAIN_MENU_SCENE) as Control
		await step_process_frames(3)
		for lbl: Label in UiInspector.collect_labels(mm):
			if lbl.is_visible_in_tree() and not lbl.text.is_empty():
				_assert_text_glyphs_supported(galmuri, lbl.text, "MainMenu(%s)/%s" % [lang, lbl.name])
				var r: Rect2 = lbl.get_global_rect()
				assert_gte(r.position.x, -0.5, "MainMenu(%s) %s left < 0" % [lang, lbl.name])
				assert_lte(r.end.x, 540.5, "MainMenu(%s) %s right > 540.5" % [lang, lbl.name])
				assert_lte(r.end.y, 960.5, "MainMenu(%s) %s bottom > 960.5" % [lang, lbl.name])
				if lbl.autowrap_mode == TextServer.AUTOWRAP_OFF and lbl.size.x > 0.0:
					assert_lte(lbl.get_combined_minimum_size().x, lbl.size.x + 1.0, "MainMenu(%s) %s clipped" % [lang, lbl.name])
		for btn: BaseButton in UiInspector.collect_buttons(mm):
			if btn is Button and btn.is_visible_in_tree() and not (btn as Button).text.is_empty():
				var b := btn as Button
				_assert_text_glyphs_supported(galmuri, b.text, "MainMenu(%s)/%s" % [lang, b.name])
				var br: Rect2 = b.get_global_rect()
				assert_lte(br.end.x, 540.5, "MainMenu(%s) btn %s right > 540.5" % [lang, b.name])
				assert_lte(br.end.y, 960.5, "MainMenu(%s) btn %s bottom > 960.5" % [lang, b.name])
		mm.queue_free()
		_mounted_nodes.erase(mm)
		await step_process_frames(2)

		# 2. MissionSelect + DifficultySelectOverlay
		var ms := mount_scene(MISSION_SELECT_SCENE) as Control
		await step_process_frames(3)
		var scroll := ms.get_node("%MissionScroll") as ScrollContainer
		var grid := ms.get_node("%MissionGrid") as GridContainer
		for lbl: Label in UiInspector.collect_labels(ms):
			if lbl.is_visible_in_tree() and not lbl.text.is_empty():
				_assert_text_glyphs_supported(galmuri, lbl.text, "MissionSelect(%s)/%s" % [lang, lbl.name])
				if not scroll.is_ancestor_of(lbl):
					var lr: Rect2 = lbl.get_global_rect()
					assert_gte(lr.position.x, -0.5, "MissionSelect(%s) %s left < 0" % [lang, lbl.name])
					assert_lte(lr.end.x, 540.5, "MissionSelect(%s) %s right > 540.5" % [lang, lbl.name])
					assert_lte(lr.end.y, 960.5, "MissionSelect(%s) %s bottom > 960.5" % [lang, lbl.name])
		for card_node: Node in grid.get_children():
			var card := card_node as Control
			var cr: Rect2 = card.get_global_rect()
			for clbl: Label in UiInspector.collect_labels(card):
				if clbl.is_visible_in_tree():
					assert_lte(clbl.get_global_rect().end.x, cr.end.x + 1.5, "Card(%s/%s) label '%s' overflowed card" % [lang, card.name, clbl.text])
			for bname: String in ["BadgeEasy", "BadgeNormal", "BadgeHard", "BadgeNightmare"]:
				var pill := card.find_child(bname, true, false) as Control
				if pill != null:
					var blbl := pill.find_child("BadgeLabel", true, false) as Label
					if blbl != null:
						assert_lte(blbl.get_combined_minimum_size().x, pill.size.x + 1.0, "Badge(%s/%s/%s) clipped" % [lang, card.name, bname])

		# Open DifficultySelectOverlay and inspect all labels/buttons inside
		var s1_play := ms.find_child("PlayButton_s1", true, false) as Button
		s1_play.pressed.emit()
		await step_process_frames(2)
		var overlay := ms.get_node("DifficultySelectOverlay") as Control
		assert_true(overlay.visible)
		for dlbl: Label in UiInspector.collect_labels(overlay):
			if dlbl.is_visible_in_tree() and not dlbl.text.is_empty():
				_assert_text_glyphs_supported(galmuri, dlbl.text, "DiffPopup(%s)/%s" % [lang, dlbl.name])
				var dr: Rect2 = dlbl.get_global_rect()
				assert_gte(dr.position.x, -0.5)
				assert_lte(dr.end.x, 540.5)
				assert_lte(dr.end.y, 960.5)
		for dbtn: BaseButton in UiInspector.collect_buttons(overlay):
			if dbtn is Button and dbtn.is_visible_in_tree() and not (dbtn as Button).text.is_empty():
				var db := dbtn as Button
				_assert_text_glyphs_supported(galmuri, db.text, "DiffPopup(%s)/%s" % [lang, db.name])
				var dbr: Rect2 = db.get_global_rect()
				assert_lte(dbr.end.x, 540.5)
				assert_lte(dbr.end.y, 960.5)
		ms.queue_free()
		_mounted_nodes.erase(ms)
		await step_process_frames(2)

		# 3. GameHUD
		var hud := mount_scene(GAME_HUD_SCENE) as CanvasLayer
		await step_process_frames(2)
		hud.call("update_vitals", 75.0, 100.0, 40.0, 100.0, 4)
		hud.call("update_timer", 65.0, 180.0, 2, 42, 15)
		hud.call("update_objective", "Đẩy lùi dị vật Bãi biển Mỹ Khê và thu hồi Galaxy S3")
		hud.call("update_boss_bar", true, "HTC M7", 450.0, 1000.0)
		hud.call("update_beacon_indicator", true, Vector2.RIGHT, 320.0, "Galaxy S3")
		await step_process_frames(2)
		for hlbl: Label in UiInspector.collect_labels(hud):
			if hlbl.is_visible_in_tree() and not hlbl.text.is_empty():
				_assert_text_glyphs_supported(galmuri, hlbl.text, "GameHUD(%s)/%s" % [lang, hlbl.name])
				var hr: Rect2 = hlbl.get_global_rect()
				assert_gte(hr.position.x, -0.5, "GameHUD(%s) %s left < 0" % [lang, hlbl.name])
				assert_lte(hr.end.x, 540.5, "GameHUD(%s) %s right > 540.5" % [lang, hlbl.name])
				assert_lte(hr.end.y, 960.5, "GameHUD(%s) %s bottom > 960.5" % [lang, hlbl.name])
				if hlbl.autowrap_mode == TextServer.AUTOWRAP_OFF and hlbl.size.x > 0.0:
					assert_lte(hlbl.get_combined_minimum_size().x, hlbl.size.x + 1.0, "GameHUD(%s) %s clipped" % [lang, hlbl.name])
		hud.queue_free()
		_mounted_nodes.erase(hud)
		await step_process_frames(2)


func test_gate2_result_screen_awakening_splash_and_diff_popup_bounds() -> void:
	# 1. ResultScreen resolves perm_s1_super_amoled to localized name (not raw ID)
	for lang: String in ["en", "vi", "ko"]:
		L10n.test_language_override = ""
		L10n.set_language(lang)
		var res := mount_scene("res://ui/hud/result_screen.tscn") as CanvasLayer
		assert_not_null(res)
		res.call("show_result", true, {"elapsed_sec": 125.0, "kills": 84, "level": 7, "wave": 3}, "perm_s1_super_amoled", "s2")
		await step_process_frames(2)
		var perm_lbl := res.get_node_or_null("%PermUnlockLabel") as Label
		assert_not_null(perm_lbl)
		if perm_lbl != null:
			assert_false(perm_lbl.text.contains("perm_s1_super_amoled"), "ResultScreen(%s) must resolve perm ID instead of showing raw 'perm_s1_super_amoled'" % lang)
			assert_true(perm_lbl.text.contains("Super AMOLED") or perm_lbl.text.contains("AMOLED"), "ResultScreen(%s) must display localized upgrade name" % lang)
		res.queue_free()
		_mounted_nodes.erase(res)
		await step_process_frames(1)

	# 2. AwakeningSplash translates SPEAKER_TEXT and OPENING_TEXT in EN and KO
	for lang: String in ["en", "ko"]:
		L10n.test_language_override = ""
		L10n.set_language(lang)
		var splash := mount_scene("res://ui/prologue/awakening_splash.tscn") as CanvasLayer
		assert_not_null(splash)
		splash.call("start_sequence")
		await step_process_frames(2)
		var spk := splash.get_node_or_null("%SpeakerLabel") as Label
		var txt := splash.get_node_or_null("%SplashText") as Label
		assert_not_null(spk)
		assert_not_null(txt)
		if txt != null:
			assert_ne(txt.text, "Đây là đâu ? Tôi là ai ?", "AwakeningSplash(%s) must translate OPENING_TEXT" % lang)
			assert_false(txt.text.is_empty())
		if spk != null:
			assert_eq(spk.text, L10n.t("Sam"))
		splash.call("dismiss_for_test")
		get_tree().paused = false
		splash.queue_free()
		_mounted_nodes.erase(splash)
		await step_process_frames(1)

	# 3. DifficultySelectOverlay's DifficultyModalPanel fits comfortably in EN at font_scale=1.15
	L10n.test_language_override = ""
	L10n.set_language("en")
	CampaignProgress.update_settings({"font_scale": 1.15})
	CampaignProgress.unlock_all_missions()
	var ms := mount_scene(MISSION_SELECT_SCENE) as Control
	await step_process_frames(3)
	var s1_play := ms.find_child("PlayButton_s1", true, false) as Button
	assert_not_null(s1_play)
	s1_play.pressed.emit()
	await step_process_frames(2)
	var modal_panel := ms.find_child("DifficultyModalPanel", true, false) as Control
	assert_not_null(modal_panel)
	if modal_panel != null:
		assert_true(modal_panel.is_visible_in_tree())
		assert_lte(modal_panel.size.x, 520.0, "DifficultyModalPanel width must be <= 520.0 in EN at font_scale=1.15")
		assert_lte(modal_panel.get_global_rect().end.x, 540.0, "DifficultyModalPanel right edge must be <= 540.0 in EN at font_scale=1.15")
	ms.queue_free()
	_mounted_nodes.erase(ms)
	await step_process_frames(2)
