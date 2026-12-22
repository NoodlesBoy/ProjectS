extends TestBase

## Tier 1 Feature Coverage — Clear Badges Persistence (F5) & MissionSelect Difficulty/Badges UI (F6) (10 tests)

const DIFF_LABELS: Dictionary = {
	"easy": "Dễ",
	"normal": "Bình Thường",
	"hard": "Khó",
	"nightmare": "Ác Mộng"
}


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


func _is_descendant_of(node: Node, ancestor: Node) -> bool:
	if node == null or ancestor == null:
		return false
	var cur: Node = node.get_parent()
	while cur != null:
		if cur == ancestor:
			return true
		cur = cur.get_parent()
	return false


func _find_difficulty_buttons(ms: Control) -> Dictionary:
	var grid: Node = ms.get_node_or_null("%MissionGrid")
	var found: Dictionary = {}
	for btn: BaseButton in UiInspector.collect_buttons(ms):
		if grid != null and _is_descendant_of(btn, grid):
			continue
		if not (btn is Button):
			continue
		var txt: String = (btn as Button).text.to_lower()
		if txt.contains("bình thường"):
			found["normal"] = btn
		elif txt.contains("ác mộng"):
			found["nightmare"] = btn
		elif txt.contains("khó"):
			found["hard"] = btn
		elif txt.contains("dễ"):
			found["easy"] = btn
	return found


func _clear_active_modals_for_combat(mission: Node) -> void:
	if mission == null:
		return
	for _i: int in range(30):
		var modal_name: String = str(mission.get("_active_modal"))
		if modal_name == "result":
			break
		var dlg: CanvasLayer = mission.get("_dialogue_box") as CanvasLayer
		if dlg != null and dlg.visible:
			InputSim.tap_action_event(get_tree(), "confirm")
			await step_process_frames(2)
			continue
		var sc: CanvasLayer = mission.get("_item_showcase") as CanvasLayer
		if sc != null and sc.visible:
			dismiss_item_showcase_if_active(mission)
			await step_process_frames(2)
			continue
		var pm: CanvasLayer = mission.get("_perm_modal") as CanvasLayer
		if pm != null and pm.visible:
			InputSim.tap_action_event(get_tree(), "confirm")
			await step_process_frames(2)
			continue
		if get_tree().paused and not modal_name.is_empty():
			InputSim.tap_action_event(get_tree(), "confirm")
			await step_process_frames(2)
			continue
		break


func _control_visual_signature(ctrl: Control) -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append("mod=%s" % str(ctrl.modulate))
	parts.append("smod=%s" % str(ctrl.self_modulate))
	parts.append("tip=%s" % ctrl.tooltip_text)
	if ctrl is Label:
		var lbl := ctrl as Label
		parts.append("txt=%s" % lbl.text)
		parts.append("fc=%s" % str(lbl.get_theme_color("font_color")))
	elif ctrl is Button:
		var btn := ctrl as Button
		parts.append("txt=%s" % btn.text)
		parts.append("fc=%s" % str(btn.get_theme_color("font_color")))
	elif ctrl is TextureRect:
		var tr := ctrl as TextureRect
		var tex_path: String = tr.texture.resource_path if tr.texture != null else ""
		parts.append("tex=%s" % tex_path)
	if ctrl is PanelContainer or ctrl is Panel:
		var sb: StyleBox = ctrl.get_theme_stylebox("panel")
		if sb is StyleBoxFlat:
			var sbf := sb as StyleBoxFlat
			parts.append("bg=%s;bc=%s" % [str(sbf.bg_color), str(sbf.border_color)])
		elif sb is StyleBoxTexture:
			var sbt := sb as StyleBoxTexture
			var sb_tex: String = sbt.texture.resource_path if sbt.texture != null else ""
			parts.append("sbtex=%s;mod=%s" % [sb_tex, str(sbt.modulate_color)])
	return "|".join(parts)


const BADGE_NODE_NAMES: Dictionary = {
	"easy": "BadgeEasy",
	"normal": "BadgeNormal",
	"hard": "BadgeHard",
	"nightmare": "BadgeNightmare"
}


func _find_badge_pill(card: Node, diff_id: String) -> Control:
	var target_name: String = str(BADGE_NODE_NAMES.get(diff_id, ""))
	if target_name.is_empty() or card == null:
		return null
	var badge_row: Node = card.find_child("BadgeRow", true, false)
	if badge_row != null:
		var direct: Control = badge_row.get_node_or_null(target_name) as Control
		if direct != null:
			return direct
	var stack: Array[Node] = [card]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Control and n != card and n.name == target_name:
			return n as Control
		for c: Node in n.get_children():
			stack.append(c)
	return null


func _card_badge_tier_signature(card: Node, diff_id: String) -> String:
	var pill: Control = _find_badge_pill(card, diff_id)
	if pill == null:
		return ""
	var sigs: PackedStringArray = PackedStringArray()
	sigs.append(_control_visual_signature(pill))
	for c: Node in pill.get_children():
		if c is Control:
			sigs.append(_control_visual_signature(c as Control))
	return ";;".join(sigs)


func test_t1_db_01_complete_mission_awards_only_exact_difficulty_badge() -> void:
	var next_id: String = str(CampaignProgress.call("complete_mission", "s1", "hard"))
	assert_eq(next_id, "s2", "Completing S1 must return next mission 's2'")
	assert_true(bool(CampaignProgress.call("is_difficulty_cleared", "s1", "hard")), "Exact cleared difficulty 'hard' must be marked cleared")
	assert_false(bool(CampaignProgress.call("is_difficulty_cleared", "s1", "easy")), "Clearing 'hard' must NOT auto-grant 'easy'")
	assert_false(bool(CampaignProgress.call("is_difficulty_cleared", "s1", "normal")), "Clearing 'hard' must NOT auto-grant 'normal'")
	assert_false(bool(CampaignProgress.call("is_difficulty_cleared", "s1", "nightmare")), "Clearing 'hard' must NOT auto-grant 'nightmare'")

	var cleared: Array = CampaignProgress.call("get_cleared_difficulties", "s1") as Array
	assert_eq(cleared, ["hard"], "get_cleared_difficulties('s1') must equal ['hard']")
	assert_true(CampaignProgress.is_mission_completed("s1"))
	assert_true(CampaignProgress.is_mission_unlocked("s2"))
	assert_true((CampaignProgress.call("get_cleared_difficulties", "s2") as Array).is_empty(), "Unlocked but unplayed 's2' must have 0 badges")


func test_t1_db_02_complete_mission_empty_diff_uses_scene_router() -> void:
	SceneRouter.call("set_selected_difficulty", "nightmare")
	CampaignProgress.complete_mission("s1")
	assert_true(bool(CampaignProgress.call("is_difficulty_cleared", "s1", "nightmare")), "complete_mission('s1') with omitted difficulty must resolve from SceneRouter")
	assert_eq(CampaignProgress.call("get_cleared_difficulties", "s1"), ["nightmare"])
	assert_false(bool(CampaignProgress.call("is_difficulty_cleared", "s1", "normal")))


func test_t1_db_03_badge_persistence_roundtrip_save_manager() -> void:
	CampaignProgress.call("complete_mission", "s1", "easy")
	CampaignProgress.call("complete_mission", "s1", "nightmare")
	CampaignProgress.call("complete_mission", "s2", "normal")

	# Simulate full restart: wipe in-memory campaign fields before load_from_disk()
	CampaignProgress.unlocked_missions = ["s1"]
	CampaignProgress.completed_missions = []
	CampaignProgress.set("completed_difficulties", {})
	CampaignProgress.load_from_disk()

	var raw_save: Dictionary = SaveManager.load_save()
	assert_eq(int(raw_save.get("save_version", 0)), 1, "SAVE_VERSION must stay 1")
	assert_true(bool(CampaignProgress.call("is_difficulty_cleared", "s1", "easy")))
	assert_true(bool(CampaignProgress.call("is_difficulty_cleared", "s1", "nightmare")))
	assert_false(bool(CampaignProgress.call("is_difficulty_cleared", "s1", "normal")))
	assert_false(bool(CampaignProgress.call("is_difficulty_cleared", "s1", "hard")))
	assert_true(bool(CampaignProgress.call("is_difficulty_cleared", "s2", "normal")))
	assert_false(bool(CampaignProgress.call("is_difficulty_cleared", "s2", "easy")))


func test_t1_db_04_all_three_clear_sites_award_exact_badge() -> void:
	# (a) S1 clear site: S1RdCenterMission._on_htc_m7_defeated under "easy"
	SceneRouter.call("set_selected_difficulty", "easy")
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.run_state.elapsed_time = s1.mission_data.duration_sec + 0.5
	await step_physics_frames(2)
	var htc: HtcM7Boss = s1.get("_htc_m7_boss") as HtcM7Boss
	assert_not_null(htc, "HTC M7 boss must spawn in S1")
	if htc != null:
		htc.take_damage(99999.0)
		await step_physics_frames(3)
	assert_eq(CampaignProgress.call("get_cleared_difficulties", "s1"), ["easy"], "S1 clear site must record exact 'easy' difficulty")
	get_tree().paused = false
	s1.queue_free()
	_mounted_nodes.erase(s1)
	await step_process_frames(2)

	# (b) S2 clear site: S2RdCenterMission._on_neo_dialogue_finished under "hard"
	SceneRouter.call("set_selected_difficulty", "hard")
	var s2 := mount_scene("res://missions/s2_rd_center.tscn")
	await step_physics_frames(2)
	var neo: Node = await ensure_s2_boss_neo(s2)
	assert_not_null(neo, "Boss Neo must spawn in S2")
	if neo != null:
		neo.call("take_damage", 999999.0, Vector2.ZERO)
		await step_process_frames(2)
		await advance_neo_dialogue_with_confirm(s2.get("_dialogue_box") as CanvasLayer)
	assert_eq(CampaignProgress.call("get_cleared_difficulties", "s2"), ["hard"], "S2 clear site must record exact 'hard' difficulty")
	get_tree().paused = false
	s2.queue_free()
	_mounted_nodes.erase(s2)
	await step_process_frames(2)

	# (c) S3 clear site: MissionControllerBase._complete_mission_victory under "nightmare"
	SceneRouter.call("set_selected_difficulty", "nightmare")
	var s3 := mount_scene("res://missions/s3_danang_beach.tscn")
	await step_process_frames(3)
	await _clear_active_modals_for_combat(s3)
	var rs3: RunState = s3.get("run_state") as RunState
	var md3: MissionData = s3.get("mission_data") as MissionData
	var sam3: Node2D = s3.get("sam") as Node2D
	assert_not_null(rs3)
	assert_not_null(sam3)
	if rs3 != null and sam3 != null:
		var dur3: float = md3.duration_sec if md3 != null else 142.5
		rs3.elapsed_time = maxf(rs3.elapsed_time, dur3 + 1.0)
		rs3.kills = maxi(rs3.kills, 30)
		await step_physics_frames(4)
		await _clear_active_modals_for_combat(s3)
		var pickup: Node2D = find_node_by_scene_fragment(s3, "s3_beam_pickup") as Node2D
		assert_not_null(pickup, "S3BeamPickup must spawn in S3")
		if pickup != null:
			pickup.global_position = sam3.global_position
			await step_physics_frames(4)
			await _clear_active_modals_for_combat(s3)
		await step_physics_frames(4)
		await _clear_active_modals_for_combat(s3)
	assert_eq(CampaignProgress.call("get_cleared_difficulties", "s3"), ["nightmare"], "S3 clear site (_complete_mission_victory) must record exact 'nightmare' difficulty")


func test_t1_db_05_new_campaign_clears_all_difficulty_badges() -> void:
	CampaignProgress.call("complete_mission", "s1", "hard")
	assert_true(bool(CampaignProgress.call("is_difficulty_cleared", "s1", "hard")))
	CampaignProgress.new_campaign()
	CampaignProgress.load_from_disk()
	var dict_val: Variant = CampaignProgress.get("completed_difficulties")
	assert_true(dict_val is Dictionary and (dict_val as Dictionary).is_empty(), "new_campaign() must clear completed_difficulties")
	assert_false(bool(CampaignProgress.call("is_difficulty_cleared", "s1", "hard")))


func test_t1_db_06_mission_select_renders_4_unlocked_difficulty_buttons_default_normal() -> void:
	var ms := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(2)
	assert_eq(str(ms.call("get_selected_difficulty")), "normal", "MissionSelect must default to 'normal'")
	assert_eq(str(SceneRouter.call("get_selected_difficulty")), "normal", "SceneRouter must default to 'normal'")

	ms.call("_on_play_mission", "s1")
	await step_process_frames(2)
	for diff_id: String in ["easy", "normal", "hard", "nightmare"]:
		var btn := ms.find_child("ModalDiff_%s" % diff_id, true, false) as Button
		assert_not_null(btn, "MissionSelect difficulty popup must expose button for '%s'" % diff_id)
		if btn != null:
			assert_true(btn.is_visible_in_tree(), "Difficulty button '%s' must be visible in popup" % diff_id)
			assert_false(btn.disabled, "Difficulty button '%s' must be unlocked from the start" % diff_id)
			assert_not_null(btn.icon, "Difficulty button '%s' must display medal/trophy icon" % diff_id)
			assert_gt(btn.size.x, 0.0)
			assert_gt(btn.size.y, 0.0)


func test_t1_db_07_mission_select_select_difficulty_updates_scene_router() -> void:
	var ms := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(2)
	var btns: Dictionary = _find_difficulty_buttons(ms)

	for diff_id: String in ["easy", "normal", "hard", "nightmare"]:
		assert_true(btns.has(diff_id), "Missing button for %s" % diff_id)
		if btns.has(diff_id):
			var btn := btns[diff_id] as Button
			btn.pressed.emit()
			await step_process_frames(1)
			assert_eq(str(ms.call("get_selected_difficulty")), diff_id, "Pressing button must select '%s'" % diff_id)
			assert_eq(str(SceneRouter.call("get_selected_difficulty")), diff_id, "Pressing button must sync SceneRouter to '%s'" % diff_id)

	ms.call("select_difficulty", "hard")
	await step_process_frames(1)
	assert_eq(str(ms.call("get_selected_difficulty")), "hard")
	assert_eq(str(SceneRouter.call("get_selected_difficulty")), "hard")
	assert_true(UiInspector.find_all_text(ms).contains("Khó"), "MissionSelect UI text should reflect selected difficulty 'Khó'")


func test_t1_db_08_mission_select_displays_4_badges_per_playable_card() -> void:
	# Snapshot baseline uncleared S1 card first
	var ms_base := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(2)
	var grid_base := ms_base.get_node("%MissionGrid") as GridContainer
	var base_s1_sigs: Dictionary = {}
	for diff_id: String in ["easy", "normal", "hard", "nightmare"]:
		base_s1_sigs[diff_id] = _card_badge_tier_signature(grid_base.get_child(0), diff_id)
		assert_false(str(base_s1_sigs[diff_id]).is_empty(), "Playable card S1 must display badge indicator for '%s'" % diff_id)
	ms_base.queue_free()
	_mounted_nodes.erase(ms_base)
	await step_process_frames(2)

	# Clear S1 on "hard" (unlocking S2), and S2 on "easy"
	CampaignProgress.call("complete_mission", "s1", "hard")
	CampaignProgress.call("complete_mission", "s2", "easy")

	var ms := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(2)
	var grid := ms.get_node("%MissionGrid") as GridContainer
	var card_s1 := grid.get_child(0)
	var card_s2 := grid.get_child(1)

	# Card S1: hard changed from uncleared baseline; easy/normal/nightmare remain unchanged
	var s1_hard_sig: String = _card_badge_tier_signature(card_s1, "hard")
	assert_ne(s1_hard_sig, str(base_s1_sigs["hard"]), "S1 'hard' badge indicator must visually/textually update when cleared")
	for uncleared_id: String in ["easy", "normal", "nightmare"]:
		assert_eq(_card_badge_tier_signature(card_s1, uncleared_id), str(base_s1_sigs[uncleared_id]), "S1 '%s' badge must remain uncleared" % uncleared_id)

	# Card S2: all 4 badges exist; easy changed vs baseline while normal/hard/nightmare match uncleared state
	var s2_easy_sig: String = _card_badge_tier_signature(card_s2, "easy")
	assert_false(s2_easy_sig.is_empty(), "Playable card S2 must display badge indicator for 'easy'")
	assert_ne(s2_easy_sig, str(base_s1_sigs["easy"]), "S2 'easy' badge indicator must reflect cleared state")
	for uncleared_id2: String in ["normal", "hard", "nightmare"]:
		assert_eq(_card_badge_tier_signature(card_s2, uncleared_id2), str(base_s1_sigs[uncleared_id2]), "S2 '%s' badge must remain uncleared" % uncleared_id2)

	var s1_txt: String = UiInspector.find_all_text(card_s1)
	var s2_txt: String = UiInspector.find_all_text(card_s2)
	assert_true(s1_txt.contains("[Đã hoàn thành]") and s1_txt.contains("Chơi lại màn"))
	assert_true(s2_txt.contains("[Đã hoàn thành]") and s2_txt.contains("Chơi lại màn"))


func test_t1_db_09_mission_select_retains_18_cards_and_vietnamese_contracts() -> void:
	CampaignProgress.call("complete_mission", "s1", "normal")
	var ms := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(2)
	var grid := ms.get_node("%MissionGrid") as GridContainer
	assert_eq(grid.get_child_count(), 18, "MissionSelect must render all 18 Galaxy S generations")

	var txt: String = UiInspector.find_all_text(ms)
	assert_true(txt.contains("S1 —"))
	assert_true(txt.contains("S10 —"))
	assert_true(txt.contains("S20 —"))
	assert_true(txt.contains("S26 —"))
	assert_true(txt.contains("S27 —"))
	assert_true(txt.contains("[Đã hoàn thành]"))
	assert_true(txt.contains("[Đã mở khóa]"))
	assert_true(txt.contains("Chơi lại màn"))
	assert_true(txt.contains("Chơi màn"))
	for num: int in range(11, 20):
		assert_false(txt.contains("S%d" % num), "Forbidden S%d must never appear in MissionSelect" % num)


func test_t1_db_10_mission_select_back_button_and_play_button_wired() -> void:
	var ms := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(2)
	var back_btn := ms.get_node_or_null("%BackButton") as Button
	assert_not_null(back_btn, "MissionSelect must include %BackButton")
	if back_btn != null:
		assert_false(back_btn.get_signal_connection_list("pressed").is_empty(), "%BackButton must be wired")
	assert_true(UiInspector.find_unwired_buttons(ms).is_empty(), "Every button in MissionSelect must be wired")
