extends TestBase

## Tier 4 Real-World Application Scenarios — Difficulty, Badges & Unified Neon Menus E2E (6 tests)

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
		parts.append("txt=%s;fc=%s" % [lbl.text, str(lbl.get_theme_color("font_color"))])
	elif ctrl is Button:
		var btn := ctrl as Button
		parts.append("txt=%s;fc=%s" % [btn.text, str(btn.get_theme_color("font_color"))])
	if ctrl is PanelContainer or ctrl is Panel:
		var sb: StyleBox = ctrl.get_theme_stylebox("panel")
		if sb is StyleBoxFlat:
			var sbf := sb as StyleBoxFlat
			parts.append("bg=%s;bc=%s" % [str(sbf.bg_color), str(sbf.border_color)])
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


func _has_cyberpunk_frame_style(root: Node) -> bool:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is PanelContainer or n is Panel:
			var sb: StyleBox = (n as Control).get_theme_stylebox("panel")
			if sb is StyleBoxTexture:
				var sbt := sb as StyleBoxTexture
				if sbt.texture != null and sbt.texture.resource_path == CYBER_FRAME_PATH:
					if sbt.texture_margin_left > 0.0 and sbt.texture_margin_top > 0.0:
						return true
		elif n is NinePatchRect:
			var np := n as NinePatchRect
			if np.texture != null and np.texture.resource_path == CYBER_FRAME_PATH:
				return true
		for c: Node in n.get_children():
			stack.append(c)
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


func _simulate_elites_over_stage(mission: Node, duration_sec: float) -> int:
	var rs: RunState = mission.get("run_state") as RunState
	var sam_node: SamPlayer = mission.get("sam") as SamPlayer
	var enemies_root: Node = mission.get("enemies_root") as Node
	if rs == null or sam_node == null or enemies_root == null:
		return 0
	sam_node.set_attacks_enabled(false)
	mission.set("_chaser_flock_timer", 99999.0)

	var seen_elite_ids: Dictionary = {}
	var t: float = 0.0
	var step_dt: float = 0.2
	var end_t: float = maxf(25.0, duration_sec - 1.5)
	while t < end_t:
		rs.elapsed_time = t
		rs.hp = rs.max_hp
		mission.call("_update_wave_index")
		mission.call("_process_spawning", step_dt)
		var non_elites: Array[EnemyBase] = []
		for child: Node in enemies_root.get_children():
			if child is EnemyBase and is_instance_valid(child):
				var eb: EnemyBase = child as EnemyBase
				if eb.is_elite():
					seen_elite_ids[eb.get_instance_id()] = true
				else:
					non_elites.append(eb)
		if enemies_root.get_child_count() >= 10:
			for eb: EnemyBase in non_elites:
				if eb.has_method("release_to_pool"):
					eb.call("release_to_pool")
				else:
					eb.queue_free()
		t += step_dt

	await step_process_frames(1)
	return seen_elite_ids.size()


func test_t4_db_01_full_s1_to_s2_hatch_to_badge_persistence_e2e() -> void:
	# Snapshot uncleared S1 baseline badge state
	var ms_base := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(2)
	var base_card := (ms_base.get_node("%MissionGrid") as GridContainer).get_child(0)
	var base_sigs: Dictionary = {}
	for d: String in ["easy", "normal", "hard", "nightmare"]:
		base_sigs[d] = _card_badge_tier_signature(base_card, d)
	ms_base.call("select_difficulty", "hard")
	assert_eq(str(SceneRouter.call("get_selected_difficulty")), "hard")
	ms_base.queue_free()
	_mounted_nodes.erase(ms_base)
	await step_process_frames(2)

	# 2. S1 combat -> HTC M7 -> clear S1 Hard -> top hatch
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.run_state.add_xp(s1.run_state.xp_to_next)
	s1.run_state.elapsed_time = s1.mission_data.duration_sec + 0.5
	await step_physics_frames(2)
	var htc: HtcM7Boss = s1.get("_htc_m7_boss") as HtcM7Boss
	assert_not_null(htc)
	if htc != null:
		assert_almost_eq(htc.max_hp, 1456.0, 0.2)
		htc.take_damage(99999.0)
		await step_physics_frames(3)
	assert_true(bool(CampaignProgress.call("is_difficulty_cleared", "s1", "hard")))
	assert_false(bool(CampaignProgress.call("is_difficulty_cleared", "s1", "normal")))

	var hatch: ExitHallGate = s1.get("_top_hatch") as ExitHallGate
	assert_not_null(hatch)
	assert_true(hatch.is_unlocked())
	s1.sam.global_position = hatch.global_position
	await step_physics_frames(4)
	await step_process_frames(3)
	if is_instance_valid(s1):
		s1.queue_free()
		_mounted_nodes.erase(s1)
		await step_process_frames(2)

	# 3. Chained S2 -> Neo Boss -> ExitHallGate -> clear S2 Hard
	var s2 := get_tree().current_scene as S2RdCenterMission
	assert_not_null(s2, "Top hatch must chain directly into S2")
	if s2 == null:
		return
	assert_eq(str(s2.run_state.get("difficulty_id")), "hard")
	var neo := await ensure_s2_boss_neo(s2)
	assert_not_null(neo)
	if neo != null:
		assert_almost_eq(float(neo.get("max_hp")), 3528.0, 0.2)
		neo.call("take_damage", 999999.0, Vector2.ZERO)
		await step_process_frames(2)
		await advance_neo_dialogue_with_confirm(s2.get("_dialogue_box") as CanvasLayer)
	var gate: Node = find_node_with_method(s2, "is_unlocked")
	assert_not_null(gate)
	if gate != null:
		assert_true(bool(gate.call("is_unlocked")))
		(s2.get("sam") as Node2D).global_position = (gate as Node2D).global_position
		await step_physics_frames(4)
	assert_true(bool(CampaignProgress.call("is_difficulty_cleared", "s2", "hard")))
	assert_true(CampaignProgress.is_mission_unlocked("s3"))

	get_tree().unload_current_scene()
	get_tree().paused = false
	await step_process_frames(2)

	# 5. Simulate restart & inspect MissionSelect cards
	CampaignProgress.unlocked_missions = ["s1"]
	CampaignProgress.completed_missions = []
	CampaignProgress.set("completed_difficulties", {})
	CampaignProgress.load_from_disk()

	var ms := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(2)
	var grid := ms.get_node("%MissionGrid") as GridContainer
	for idx: int in [0, 1]:
		var card := grid.get_child(idx)
		assert_ne(_card_badge_tier_signature(card, "hard"), str(base_sigs["hard"]))
		for u: String in ["easy", "normal", "nightmare"]:
			assert_eq(_card_badge_tier_signature(card, u), str(base_sigs[u]))


func test_t4_db_02_nightmare_combat_boss_elite_damage_xp_e2e() -> void:
	SceneRouter.call("set_selected_difficulty", "nightmare")

	# 1. S1 Nightmare: enemy HP, projectile dmg, XP gem, elites 3..4, HTC M7 HP
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.sam.set_attacks_enabled(false)

	var probe: EnemyBase = s1.spawn_pooled_enemy(CampaignCatalog.get_enemy("enemy_turret_probe"), s1.sam.global_position + Vector2(60.0, 0.0))
	assert_almost_eq(probe.max_hp, 75.6, 0.2, "S1 turret probe Nightmare HP == 42 * 1.8 = 75.6")
	var hp_before: float = s1.run_state.hp
	probe.call("_fire_projectile", Vector2.LEFT)
	await step_physics_frames(15)
	assert_almost_eq(hp_before - s1.run_state.hp, 16.0, 0.2, "Nightmare turret probe projectile damage == 10 * 1.6 = 16.0")
	probe.release_to_pool()

	var xp_before: int = s1.run_state.xp
	var gem := mount_scene("res://world/xp_gem.tscn") as XpGem
	gem.setup(s1.sam.global_position, 10, s1.sam)
	if not gem.collected.is_connected(s1._on_xp_collected):
		gem.collected.connect(s1._on_xp_collected)
	await step_physics_frames(6)
	assert_eq(s1.run_state.xp - xp_before, 14, "Nightmare XP gem 10 must grant 14 XP")

	var s1_elites: int = await _simulate_elites_over_stage(s1, s1.mission_data.duration_sec)
	assert_gte(s1_elites, 3, "S1 Nightmare elites >= 3")
	assert_lte(s1_elites, 4, "S1 Nightmare elites <= 4")

	s1.run_state.elapsed_time = s1.mission_data.duration_sec + 1.0
	await step_physics_frames(2)
	var htc: HtcM7Boss = s1.get("_htc_m7_boss") as HtcM7Boss
	assert_not_null(htc)
	if htc != null:
		assert_almost_eq(htc.max_hp, 2080.0, 0.2)
	s1.queue_free()
	_mounted_nodes.erase(s1)
	await step_process_frames(2)

	# 2. S2 (112.5s) Nightmare: Neo HP & 3..4 elites
	var s2 := mount_scene("res://missions/s2_rd_center.tscn") as S2RdCenterMission
	await step_physics_frames(2)
	var s2_elites: int = await _simulate_elites_over_stage(s2, s2.mission_data.duration_sec)
	assert_gte(s2_elites, 3, "S2 Nightmare (112.5s) must spawn >= 3 elites")
	assert_lte(s2_elites, 4, "S2 Nightmare (112.5s) must spawn <= 4 elites")
	var neo: NeoBoss = s2.spawn_boss_neo()
	assert_almost_eq(neo.max_hp, 5040.0, 0.2)
	s2.queue_free()
	_mounted_nodes.erase(s2)
	await step_process_frames(2)

	# 3. S5 Nightmare: Dragon Bridge HP, enrage & fire wave damage
	var s5 := mount_scene("res://missions/s5_dragon_bridge.tscn")
	await step_process_frames(3)
	await _clear_active_modals_for_combat(s5)
	var rs5: RunState = s5.get("run_state") as RunState
	var sam5: SamPlayer = s5.get("sam") as SamPlayer
	rs5.elapsed_time = (s5.get("mission_data") as MissionData).duration_sec + 1.0
	await step_physics_frames(4)
	await _clear_active_modals_for_combat(s5)
	var dragon := s5.get("_dragon_boss") as DragonBridgeBoss
	assert_not_null(dragon)
	if dragon != null:
		assert_almost_eq(dragon.max_hp, 1440.0, 0.2)
		assert_almost_eq(dragon.fire_wave_damage, 25.6, 0.2)
		dragon.take_damage(730.0) # hp = 710 <= 720
		assert_true(dragon.is_enraged())
		var hp5_before: float = rs5.hp
		dragon.set_physics_process(false)
		dragon.global_position = sam5.global_position + Vector2(-110.0, 0.0)
		dragon.call("_fire_dragon_breath_fan", Vector2.RIGHT)
		await step_physics_frames(15)
		assert_almost_eq(hp5_before - rs5.hp, 25.6, 0.3)


func test_t4_db_03_multi_difficulty_campaign_no_cross_granting_e2e() -> void:
	var ms_base := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(2)
	var base_card := (ms_base.get_node("%MissionGrid") as GridContainer).get_child(0)
	var base_sigs: Dictionary = {}
	for d: String in ["easy", "normal", "hard", "nightmare"]:
		base_sigs[d] = _card_badge_tier_signature(base_card, d)
	ms_base.queue_free()
	_mounted_nodes.erase(ms_base)
	await step_process_frames(2)

	CampaignProgress.call("complete_mission", "s1", "nightmare")
	assert_eq(CampaignProgress.call("get_cleared_difficulties", "s1"), ["nightmare"])
	CampaignProgress.call("complete_mission", "s1", "easy")
	var s1_cleared: Array = CampaignProgress.call("get_cleared_difficulties", "s1") as Array
	assert_true(s1_cleared.has("nightmare") and s1_cleared.has("easy"))
	assert_false(s1_cleared.has("normal") or s1_cleared.has("hard"))

	CampaignProgress.call("complete_mission", "s3", "normal")
	CampaignProgress.call("complete_mission", "s5", "hard")

	CampaignProgress.set("completed_difficulties", {})
	CampaignProgress.load_from_disk()

	var ms := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(2)
	var grid := ms.get_node("%MissionGrid") as GridContainer
	var expected_map: Dictionary = {
		0: ["nightmare", "easy"],
		1: [],
		2: ["normal"],
		4: ["hard"]
	}
	for idx: int in expected_map.keys():
		var card := grid.get_child(idx)
		var expected_tiers: Array = expected_map[idx] as Array
		for d: String in ["easy", "normal", "hard", "nightmare"]:
			var sig: String = _card_badge_tier_signature(card, d)
			if expected_tiers.has(d):
				assert_ne(sig, str(base_sigs[d]), "Card idx %d must show '%s' cleared" % [idx, d])
			else:
				assert_eq(sig, str(base_sigs[d]), "Card idx %d must NOT auto-grant '%s'" % [idx, d])


func test_t4_db_04_five_menus_neon_540x960_and_zero_unused_assets_e2e() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://project.godot"), OK)
	assert_eq(int(cfg.get_value("display", "window/size/viewport_width", 0)), 1080)
	assert_eq(int(cfg.get_value("display", "window/size/viewport_height", 0)), 1920)
	assert_eq(str(cfg.get_value("display", "window/stretch/mode", "")), "canvas_items")
	assert_eq(str(cfg.get_value("display", "window/stretch/aspect", "")), "keep")

	CampaignProgress.call("complete_mission", "s1", "normal")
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
				await step_process_frames(2)
				(ui.get_node("%SettingsToggleButton") as Button).pressed.emit()
			elif path.ends_with("main_menu.tscn"):
				await step_process_frames(2)
				var bg := ui.get_node("%BackgroundArt") as TextureRect
				assert_eq(bg.texture.resource_path, MAIN_MENU_BG_PATH)
				(ui.get_node("%NewGameButton") as Button).pressed.emit()
			await step_process_frames(3)

			assert_true(_has_cyberpunk_frame_style(ui), "%s missing quiz_cyberpunk_frame.png at %.2f" % [path, sc])
			assert_true(UiInspector.has_vietnamese_diacritics(UiInspector.find_all_text(ui)))
			assert_true(UiInspector.find_unwired_buttons(ui).is_empty(), "%s unwired buttons at %.2f" % [path, sc])
			assert_true(UiInspector.find_zero_size_visible_controls(ui).is_empty(), "%s zero-size controls at %.2f" % [path, sc])
			if ui is Control:
				assert_lte((ui as Control).get_combined_minimum_size().x, 540.0)
				assert_lte((ui as Control).get_global_rect().end.x, 540.5)
			else:
				var main_panel: PanelContainer = ui.get_node_or_null("%MainPanel") as PanelContainer
				if main_panel == null:
					var p_stack: Array[Node] = [ui]
					while not p_stack.is_empty():
						var pn: Node = p_stack.pop_back()
						if pn is PanelContainer:
							main_panel = pn as PanelContainer
							break
						for pc: Node in pn.get_children():
							p_stack.append(pc)
				assert_not_null(main_panel, "%s (%s) must expose a PanelContainer main panel" % [path, str(sc)])
				if main_panel != null:
					var panel_rect: Rect2 = main_panel.get_global_rect()
					assert_gte(panel_rect.position.x, 0.0, "%s MainPanel left >= 0 at %.2f" % [path, sc])
					assert_lte(panel_rect.end.x, 540.5, "%s MainPanel right <= 540.5 at %.2f" % [path, sc])
					assert_gte(panel_rect.position.y, 0.0, "%s MainPanel top >= 0 at %.2f" % [path, sc])
					assert_lte(panel_rect.end.y, 960.5, "%s MainPanel bottom <= 960.5 at %.2f" % [path, sc])

			ui.queue_free()
			_mounted_nodes.erase(ui)
			await step_process_frames(2)

	# Full assets/ hygiene & zero .exe audit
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
			assert_true(FileAccess.file_exists(base_path), "Orphan .import: %s" % af)
			continue
		if af.ends_with("ASSET_MANIFEST.md") or af.ends_with("OFL-Inter-LICENSE.txt") or af.ends_with("Galmuri-LICENSE.txt"):
			continue
		assert_true(FileAccess.file_exists(af + ".import"), "Missing .import for: %s" % af)
		assert_true(corpus.contains(af), "Unused asset in res://assets/: %s" % af)

	var all_files: Array[String] = []
	_collect_files_recursive("res://", all_files, ["addons", "builds"])
	for f_path: String in all_files:
		assert_false(f_path.to_lower().ends_with(".exe"), "Forbidden .exe file: %s" % f_path)


func test_t4_db_05_confirm_new_game_wipes_badges_preserves_settings_e2e() -> void:
	CampaignProgress.call("complete_mission", "s1", "hard")
	CampaignProgress.call("complete_mission", "s2", "nightmare")
	CampaignProgress.update_settings({"font_scale": 1.15, "music_vol": 0.45, "reduce_shake": true})

	var mm := mount_scene("res://ui/menus/main_menu.tscn") as Control
	await step_process_frames(2)
	var new_btn := mm.get_node("%NewGameButton") as Button
	var overlay := mm.get_node("%ConfirmNewGameOverlay") as Control
	var cancel_btn := mm.get_node("%CancelNewGameButton") as Button
	var confirm_btn := mm.get_node("%ConfirmNewGameButton") as Button

	new_btn.pressed.emit()
	await step_process_frames(2)
	assert_true(overlay.visible)
	cancel_btn.pressed.emit()
	await step_process_frames(2)
	assert_false(overlay.visible)
	assert_true(bool(CampaignProgress.call("is_difficulty_cleared", "s1", "hard")))
	assert_true(bool(CampaignProgress.call("is_difficulty_cleared", "s2", "nightmare")))

	new_btn.pressed.emit()
	await step_process_frames(2)
	confirm_btn.pressed.emit()
	await step_process_frames(3)
	mm.queue_free()
	_mounted_nodes.erase(mm)
	get_tree().unload_current_scene()
	get_tree().paused = false
	await step_process_frames(2)

	CampaignProgress.load_from_disk()
	assert_true((CampaignProgress.get("completed_difficulties") as Dictionary).is_empty())
	assert_true(CampaignProgress.completed_missions.is_empty())
	assert_eq(CampaignProgress.unlocked_missions, ["s1"])
	assert_almost_eq(float(CampaignProgress.settings["font_scale"]), 1.15, 0.01)
	assert_almost_eq(float(CampaignProgress.settings["music_vol"]), 0.45, 0.01)
	assert_true(bool(CampaignProgress.settings["reduce_shake"]))


func test_t4_db_06_all_clear_sites_s1_s2_s3_s4_s5_persist_selected_difficulty() -> void:
	# 1. S1 (_on_htc_m7_defeated) -> "easy"
	SceneRouter.call("set_selected_difficulty", "easy")
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.run_state.elapsed_time = s1.mission_data.duration_sec + 0.5
	await step_physics_frames(2)
	(s1.get("_htc_m7_boss") as HtcM7Boss).take_damage(99999.0)
	await step_physics_frames(3)
	assert_eq(CampaignProgress.call("get_cleared_difficulties", "s1"), ["easy"])
	s1.queue_free()
	_mounted_nodes.erase(s1)
	get_tree().paused = false
	await step_process_frames(2)

	# 2. S2 (_on_neo_dialogue_finished) -> "normal"
	SceneRouter.call("set_selected_difficulty", "normal")
	var s2 := mount_scene("res://missions/s2_rd_center.tscn")
	await step_physics_frames(2)
	var neo: Node = await ensure_s2_boss_neo(s2)
	neo.call("take_damage", 999999.0, Vector2.ZERO)
	await step_process_frames(2)
	await advance_neo_dialogue_with_confirm(s2.get("_dialogue_box") as CanvasLayer)
	assert_eq(CampaignProgress.call("get_cleared_difficulties", "s2"), ["normal"])
	s2.queue_free()
	_mounted_nodes.erase(s2)
	get_tree().paused = false
	await step_process_frames(2)

	# 3. S3 (_complete_mission_victory) -> "hard"
	SceneRouter.call("set_selected_difficulty", "hard")
	var s3 := mount_scene("res://missions/s3_danang_beach.tscn")
	await step_process_frames(3)
	await _clear_active_modals_for_combat(s3)
	(s3.get("run_state") as RunState).elapsed_time = (s3.get("mission_data") as MissionData).duration_sec + 1.0
	(s3.get("run_state") as RunState).kills = 35
	await step_physics_frames(4)
	await _clear_active_modals_for_combat(s3)
	var p3: Node2D = find_node_by_scene_fragment(s3, "s3_beam_pickup") as Node2D
	p3.global_position = (s3.get("sam") as Node2D).global_position
	await step_physics_frames(4)
	await _clear_active_modals_for_combat(s3)
	await step_physics_frames(4)
	assert_eq(CampaignProgress.call("get_cleared_difficulties", "s3"), ["hard"])
	s3.queue_free()
	_mounted_nodes.erase(s3)
	get_tree().paused = false
	await step_process_frames(2)

	# 4. S4 (_complete_mission_victory) -> "nightmare"
	SceneRouter.call("set_selected_difficulty", "nightmare")
	var s4 := mount_scene("res://missions/s4_son_tra_coast.tscn")
	await step_process_frames(3)
	await _clear_active_modals_for_combat(s4)
	(s4.get("run_state") as RunState).elapsed_time = (s4.get("mission_data") as MissionData).duration_sec + 1.0
	(s4.get("run_state") as RunState).kills = 40
	await step_physics_frames(4)
	await _clear_active_modals_for_combat(s4)
	var p4: Node2D = find_node_by_scene_fragment(s4, "s4_gorilla_helmet") as Node2D
	p4.global_position = (s4.get("sam") as Node2D).global_position
	await step_physics_frames(4)
	await _clear_active_modals_for_combat(s4)
	await step_physics_frames(4)
	assert_eq(CampaignProgress.call("get_cleared_difficulties", "s4"), ["nightmare"])
	s4.queue_free()
	_mounted_nodes.erase(s4)
	get_tree().paused = false
	await step_process_frames(2)

	# 5. S5 (_complete_mission_victory) -> "hard"
	SceneRouter.call("set_selected_difficulty", "hard")
	var s5 := mount_scene("res://missions/s5_dragon_bridge.tscn")
	await step_process_frames(3)
	await _clear_active_modals_for_combat(s5)
	(s5.get("run_state") as RunState).elapsed_time = (s5.get("mission_data") as MissionData).duration_sec + 1.0
	(s5.get("run_state") as RunState).kills = 40
	await step_physics_frames(4)
	await _clear_active_modals_for_combat(s5)
	var p5: Node2D = find_node_by_scene_fragment(s5, "s5_ip67_armor") as Node2D
	p5.global_position = (s5.get("sam") as Node2D).global_position
	await step_physics_frames(4)
	await _clear_active_modals_for_combat(s5)
	var dragon := s5.get("_dragon_boss") as DragonBridgeBoss
	if dragon != null:
		dragon.take_damage(999999.0)
	await step_physics_frames(4)
	await _clear_active_modals_for_combat(s5)
	await step_physics_frames(4)
	assert_eq(CampaignProgress.call("get_cleared_difficulties", "s5"), ["hard"])
	var res5 := s5.get("_result_screen") as CanvasLayer
	assert_not_null(res5)
	if res5 != null:
		assert_true(res5.visible)

	# Disk reload check
	CampaignProgress.set("completed_difficulties", {})
	CampaignProgress.load_from_disk()
	assert_eq(CampaignProgress.call("get_cleared_difficulties", "s1"), ["easy"])
	assert_eq(CampaignProgress.call("get_cleared_difficulties", "s2"), ["normal"])
	assert_eq(CampaignProgress.call("get_cleared_difficulties", "s3"), ["hard"])
	assert_eq(CampaignProgress.call("get_cleared_difficulties", "s4"), ["nightmare"])
	assert_eq(CampaignProgress.call("get_cleared_difficulties", "s5"), ["hard"])
