extends TestBase

## Tier 2 Boundary & Corner Cases — Clear Badges Persistence (F5) & MissionSelect UI (F6) (10 tests)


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


func _write_raw_save(payload: String) -> void:
	var path: String = SaveManager.get_active_save_path()
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(payload)
		f.close()


func test_t2_db_01_v1_save_without_completed_difficulties_loads_cleanly() -> void:
	_write_raw_save('{"save_version":1,"unlocked_missions":["s1","s2"],"completed_missions":["s1"]}')
	CampaignProgress.load_from_disk()
	assert_true(CampaignProgress.is_mission_unlocked("s2"), "Legacy v1 save must preserve unlocked s2")
	assert_true(CampaignProgress.is_mission_completed("s1"), "Legacy v1 save must preserve completed s1")
	var dict_val: Variant = CampaignProgress.get("completed_difficulties")
	assert_true(dict_val is Dictionary and (dict_val as Dictionary).is_empty(), "Missing completed_difficulties in v1 save must default to {}")
	assert_false(bool(CampaignProgress.call("is_difficulty_cleared", "s1", "normal")), "Legacy clear must not fabricate 'normal' badge")


func test_t2_db_02_corrupt_empty_and_future_save_version_rejected() -> void:
	var bad_payloads: Array[String] = [
		"{corrupt",
		"",
		"[1, 2]",
		'{"save_version":999,"completed_difficulties":{"s1":["nightmare"]}}'
	]
	for raw: String in bad_payloads:
		CampaignProgress.call("complete_mission", "s1", "easy")
		_write_raw_save(raw)
		var loaded: Dictionary = SaveManager.load_save()
		consume_json_parse_engine_error()
		assert_true(loaded.is_empty(), "Malformed/future save '%s' must return {}" % raw)

		CampaignProgress.load_from_disk()
		consume_json_parse_engine_error()
		var dict_val: Variant = CampaignProgress.get("completed_difficulties")
		assert_true(dict_val is Dictionary and (dict_val as Dictionary).is_empty(), "Invalid save '%s' must reset completed_difficulties to {}" % raw)
		assert_false(bool(CampaignProgress.call("is_difficulty_cleared", "s1", "nightmare")))


func test_t2_db_03_sanitizes_invalid_mission_and_difficulty_ids_on_load() -> void:
	_write_raw_save('{"save_version":1,"unlocked_missions":["s1"],"completed_difficulties":{"s1":["easy","godmode","easy"],"s15":["hard"],"bogus":["normal"]}}')
	CampaignProgress.load_from_disk()
	var dict_val: Dictionary = CampaignProgress.get("completed_difficulties") as Dictionary
	assert_eq(dict_val.keys(), ["s1"], "Invalid mission IDs ('s15', 'bogus') must be stripped on load")
	assert_eq(CampaignProgress.call("get_cleared_difficulties", "s1"), ["easy"], "Invalid/duplicate difficulty IDs must be sanitized")
	assert_false(bool(CampaignProgress.call("is_difficulty_cleared", "s15", "hard")))


func test_t2_db_04_duplicate_clear_same_difficulty_idempotent_and_s27_boundary() -> void:
	CampaignProgress.call("complete_mission", "s1", "hard")
	CampaignProgress.call("complete_mission", "s1", "hard")
	var s1_diffs: Array = CampaignProgress.call("get_cleared_difficulties", "s1") as Array
	assert_eq(s1_diffs.count("hard"), 1, "Re-clearing same difficulty must be idempotent")
	assert_eq(s1_diffs.size(), 1)

	var next_after_s26: String = str(CampaignProgress.call("complete_mission", "s26", "normal"))
	assert_eq(next_after_s26, "s27", "s26 must unlock s27")
	assert_true(CampaignProgress.is_mission_unlocked("s27"))

	var next_after_s27: String = str(CampaignProgress.call("complete_mission", "s27", "nightmare"))
	assert_eq(next_after_s27, "", "s27 has no next mission")
	assert_eq(CampaignProgress.call("get_cleared_difficulties", "s27"), ["nightmare"])
	assert_false(CampaignProgress.unlocked_missions.has(""), "Completing s27 must never append '' to unlocked_missions")


func test_t2_db_05_non_string_or_malformed_completed_difficulties_in_json_safe() -> void:
	_write_raw_save('{"save_version":1,"completed_difficulties":"not_a_dict"}')
	CampaignProgress.load_from_disk()
	assert_eq(get_errors().size(), 0, "String completed_difficulties must not emit script errors")
	var dict_a: Dictionary = CampaignProgress.get("completed_difficulties") as Dictionary
	assert_true(dict_a.is_empty(), "Non-dictionary completed_difficulties must default to {}")

	_write_raw_save('{"save_version":1,"completed_difficulties":{"s1":123,"s2":[null,123,"hard"]}}')
	CampaignProgress.load_from_disk()
	assert_eq(get_errors().size(), 0, "Malformed per-mission badge entry must not emit script errors")
	assert_true((CampaignProgress.call("get_cleared_difficulties", "s1") as Array).is_empty())
	assert_eq(CampaignProgress.call("get_cleared_difficulties", "s2"), ["hard"])


func test_t2_db_06_mission_select_card_width_le_512_root_le_540_at_font_scale_115() -> void:
	CampaignProgress.update_settings({"font_scale": 1.15})
	CampaignProgress.unlock_all_missions()
	for diff_id: String in ["easy", "normal", "hard", "nightmare"]:
		CampaignProgress.call("complete_mission", "s1", diff_id)

	var ms := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(3)
	assert_lte(ms.get_combined_minimum_size().x, 540.0, "MissionSelect minimum width must fit <= 540px at font_scale=1.15")

	var grid := ms.get_node("%MissionGrid") as GridContainer
	assert_eq(grid.get_child_count(), 18)
	for i: int in range(grid.get_child_count()):
		var card := grid.get_child(i) as Control
		assert_not_null(card)
		if card != null:
			assert_lte(card.get_combined_minimum_size().x, 512.0, "Card %d min width must be <= 512px at font_scale=1.15" % i)
			assert_lte(card.size.x, 512.0, "Card %d rendered width must be <= 512px at font_scale=1.15" % i)
	assert_true(UiInspector.find_zero_size_visible_controls(ms).is_empty(), "No zero-size visible controls at font_scale=1.15")


func test_t2_db_07_mission_select_invalid_select_difficulty_coerces_to_normal() -> void:
	var ms := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(2)
	ms.call("select_difficulty", "invalid_tier")
	await step_process_frames(1)
	assert_eq(str(ms.call("get_selected_difficulty")), "normal", "Invalid select_difficulty must coerce to 'normal'")
	assert_eq(str(SceneRouter.call("get_selected_difficulty")), "normal")


func test_t2_db_08_mission_select_locked_s2_to_s27_cards_no_badges_crash() -> void:
	var ms := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(2)
	var grid := ms.get_node("%MissionGrid") as GridContainer
	assert_eq(grid.get_child_count(), 18)
	if grid.get_child_count() < 18:
		return

	for idx: int in range(1, 18):
		var card := grid.get_child(idx)
		var txt: String = UiInspector.find_all_text(card)
		assert_true(txt.contains("[Chưa mở khóa]") or txt.contains("TRÙM CUỐI"), "Locked card %d must display locked or final boss notice" % idx)
		for btn: BaseButton in UiInspector.collect_buttons(card):
			if btn is Button and (btn as Button).text.contains("Chơi"):
				assert_true(btn.disabled, "Locked stage button on card %d must be disabled" % idx)
	assert_true((CampaignProgress.call("get_cleared_difficulties", "s2") as Array).is_empty())


func test_t2_db_09_mission_select_respects_preselected_scene_router_difficulty() -> void:
	SceneRouter.call("set_selected_difficulty", "nightmare")
	var ms := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(2)
	assert_eq(str(ms.call("get_selected_difficulty")), "nightmare", "MissionSelect must initialize from SceneRouter's selected_difficulty")
	assert_eq(str(SceneRouter.call("get_selected_difficulty")), "nightmare")


func test_t2_db_10_mission_select_never_renders_s11_to_s19() -> void:
	CampaignProgress.unlock_all_missions()
	var ms := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(2)
	var grid := ms.get_node("%MissionGrid") as GridContainer
	assert_eq(grid.get_child_count(), 18)
	var txt: String = UiInspector.find_all_text(grid)
	for num: int in range(11, 20):
		assert_false(txt.contains("S%d" % num), "Forbidden S%d must not appear in MissionGrid" % num)
		assert_false(txt.contains("s%d" % num), "Forbidden s%d must not appear in MissionGrid" % num)
