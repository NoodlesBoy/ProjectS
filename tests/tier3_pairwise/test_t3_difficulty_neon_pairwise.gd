extends TestBase

## Tier 3 Cross-Feature Pairwise Combinations (10 tests)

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


func test_t3_db_01_difficulty_x_s1_to_s2_hatch_carry_over() -> void:
	var ms := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(2)
	ms.call("select_difficulty", "hard")
	assert_eq(str(SceneRouter.call("get_selected_difficulty")), "hard")
	ms.queue_free()
	_mounted_nodes.erase(ms)
	await step_process_frames(2)

	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.run_state.apply_run_upgrade("upg_crowbar_force")
	s1.run_state.add_xp(s1.run_state.xp_to_next)
	assert_gte(s1.run_state.level, 2)
	var expected_level: int = s1.run_state.level

	s1.run_state.elapsed_time = s1.mission_data.duration_sec + 0.5
	await step_physics_frames(2)
	var htc: HtcM7Boss = s1.get("_htc_m7_boss") as HtcM7Boss
	assert_not_null(htc)
	if htc != null:
		assert_almost_eq(htc.max_hp, 1456.0, 0.2, "S1 HTC M7 HP on Hard must be 1040 * 1.4 = 1456")
		htc.take_damage(99999.0)
		await step_physics_frames(3)
	assert_eq(CampaignProgress.call("get_cleared_difficulties", "s1"), ["hard"])

	var carried: RunState = s1.run_state
	s1.queue_free()
	_mounted_nodes.erase(s1)
	await step_process_frames(2)

	SceneRouter.transition_to_chained_mission("s2", carried)
	await step_process_frames(3)
	var s2 := get_tree().current_scene as S2RdCenterMission
	assert_not_null(s2)
	if s2 != null:
		assert_eq(str(s2.run_state.get("difficulty_id")), "hard", "S2 must preserve 'hard' across S1->S2 hatch")
		assert_eq(s2.run_state.level, expected_level)
		var neo: NeoBoss = s2.spawn_boss_neo()
		assert_not_null(neo)
		if neo != null:
			assert_almost_eq(neo.max_hp, 3528.0, 0.2, "S2 Neo Boss HP on Hard must be 2520 * 1.4 = 3528")


func test_t3_db_02_difficulty_x_neural_overclock_xp() -> void:
	# Easy (1.15x) + Neural Overclock lv3 (+30% = 1.3x) -> 10 * 1.15 * 1.3 = 14.95
	var rs_easy := RunState.new()
	rs_easy.call("reset_for_mission", "s1", 1, "easy")
	for _i: int in range(3):
		rs_easy.apply_run_upgrade("upg_neural_overclock")
	rs_easy.add_xp(10)
	assert_eq(rs_easy.xp, 14, "10 * 1.15 * 1.3 = 14.95 -> first pickup grants 14 XP")
	rs_easy.add_xp(10)
	assert_eq(rs_easy.xp, 29, "Second pickup carries 0.95 remainder -> 14.95 + 0.95 = 15.9 -> total 29 XP")

	# Hard (1.2x) + Neural Overclock lv5 (+50% = 1.5x) -> 10 * 1.2 * 1.5 = 18
	var rs_hard := RunState.new()
	rs_hard.call("reset_for_mission", "s1", 2, "hard")
	for _i: int in range(5):
		rs_hard.apply_run_upgrade("upg_neural_overclock")
	rs_hard.add_xp(10)
	assert_eq(rs_hard.xp, 18)

	# Nightmare (1.4x) + Neural Overclock lv5 (+50% = 1.5x) -> 10 * 1.4 * 1.5 = 21
	var rs_nm := RunState.new()
	rs_nm.call("reset_for_mission", "s1", 3, "nightmare")
	for _i: int in range(5):
		rs_nm.apply_run_upgrade("upg_neural_overclock")
	rs_nm.add_xp(10)
	assert_eq(rs_nm.xp, 21)


func test_t3_db_03_difficulty_x_curse_multiplier_signal_beacon() -> void:
	SceneRouter.call("set_selected_difficulty", "nightmare")
	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	s1.sam.set_attacks_enabled(false)
	s1.run_state.apply_run_upgrade("upg_signal_beacon")
	s1.run_state.apply_run_upgrade("upg_signal_beacon")

	var turret_data: EnemyData = CampaignCatalog.get_enemy("enemy_turret_probe")
	var enemy: EnemyBase = s1.spawn_pooled_enemy(turret_data, s1.sam.global_position + Vector2(600.0, 0.0))
	assert_not_null(enemy)
	if enemy != null:
		assert_almost_eq(enemy.max_hp, 42.0 * 1.8 * 1.2, 0.25, "Nightmare 1.8x * Curse 1.2x must stack multiplicatively")
		var start_pos: Vector2 = enemy.global_position
		await step_physics_frames(12)
		var speed_obs: float = start_pos.distance_to(enemy.global_position) / (12.0 / 60.0)
		assert_almost_eq(speed_obs, 70.0 * 1.25 * 1.2, 5.0, "Nightmare 1.25x * Curse 1.2x speed must stack cleanly")

	# Verify wave density cap scales above Nightmare-only (38) up to ceili(18 * 1.4 * 1.5 * 1.2) = 46
	for _step: int in range(55):
		s1.set("_spawn_timer", 0.001)
		await step_physics_frames(2)
		s1.run_state.hp = s1.run_state.max_hp
	var active_count: int = 0
	for child: Node in s1.enemies_root.get_children():
		if child is EnemyBase and (child as EnemyBase).is_alive() and (child as CanvasItem).visible:
			active_count += 1
	assert_gt(active_count, 38, "Curse 1.2x + Nightmare 1.5x must exceed Nightmare-only cap (38)")
	assert_lte(active_count, 46, "Wave cap must not exceed ceili(18 * 1.4 * 1.5 * 1.2) = 46")


func test_t3_db_04_difficulty_x_retry_and_pause_restart() -> void:
	SceneRouter.call("set_selected_difficulty", "hard")
	SceneRouter.start_mission("s1")
	await step_process_frames(3)
	var s1 := get_tree().current_scene as S1RdCenterMission
	assert_not_null(s1)
	if s1 == null:
		return
	s1.call("skip_prologue_for_combat")
	await step_physics_frames(2)
	assert_eq(str(s1.run_state.get("difficulty_id")), "hard")

	s1.run_state.apply_run_upgrade("upg_crowbar_force")
	s1.sam.take_damage(40.0)
	s1.call("_open_pause_menu")
	await step_process_frames(2)
	var pm := s1.get("_pause_menu") as CanvasLayer
	assert_not_null(pm)
	(pm.get_node("%RestartButton") as Button).pressed.emit()
	await step_process_frames(3)

	assert_eq(str(SceneRouter.call("get_selected_difficulty")), "hard", "Pause restart must retain 'hard'")
	var s1_paused_retry := get_tree().current_scene as S1RdCenterMission
	assert_not_null(s1_paused_retry)
	if s1_paused_retry == null:
		return
	assert_eq(str(s1_paused_retry.run_state.get("difficulty_id")), "hard")
	assert_eq(s1_paused_retry.run_state.level, 1)
	assert_almost_eq(s1_paused_retry.run_state.hp, s1_paused_retry.run_state.max_hp, 0.1)

	# Now trigger defeat -> ResultScreen retry
	s1_paused_retry.call("skip_prologue_for_combat")
	await step_physics_frames(2)
	s1_paused_retry.sam.take_damage(99999.0)
	await step_process_frames(3)
	var res := s1_paused_retry.get("_result_screen") as CanvasLayer
	assert_not_null(res)
	assert_true(res.visible)
	(res.get_node("%RetryButton") as Button).pressed.emit()
	await step_process_frames(3)

	assert_eq(str(SceneRouter.call("get_selected_difficulty")), "hard", "ResultScreen retry must retain 'hard'")
	var s1_defeat_retry := get_tree().current_scene as S1RdCenterMission
	assert_not_null(s1_defeat_retry)
	if s1_defeat_retry != null:
		assert_eq(str(s1_defeat_retry.run_state.get("difficulty_id")), "hard")
		assert_eq(s1_defeat_retry.run_state.level, 1)
		assert_almost_eq(s1_defeat_retry.run_state.hp, s1_defeat_retry.run_state.max_hp, 0.1)


func test_t3_db_05_difficulty_x_mission_select_unlock_complete_state() -> void:
	# Baseline uncleared card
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
	var ms := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(2)
	var grid := ms.get_node("%MissionGrid") as GridContainer
	var card_s1 := grid.get_child(0)
	var card_s2 := grid.get_child(1)

	var s1_txt: String = UiInspector.find_all_text(card_s1)
	assert_true(s1_txt.contains("[Đã hoàn thành]"))
	assert_true(s1_txt.contains("Chơi lại màn"))
	assert_ne(_card_badge_tier_signature(card_s1, "nightmare"), str(base_sigs["nightmare"]), "S1 nightmare badge must change visual/text state")
	for u: String in ["easy", "normal", "hard"]:
		assert_eq(_card_badge_tier_signature(card_s1, u), str(base_sigs[u]), "S1 '%s' badge must remain uncleared" % u)

	var s2_txt: String = UiInspector.find_all_text(card_s2)
	assert_true(s2_txt.contains("[Đã mở khóa]"))
	assert_true(s2_txt.contains("Chơi màn"))
	for d2: String in ["easy", "normal", "hard", "nightmare"]:
		assert_eq(_card_badge_tier_signature(card_s2, d2), str(base_sigs[d2]), "Unlocked unplayed S2 '%s' badge must be uncleared" % d2)


func test_t3_db_06_badge_persistence_x_unlock_all_missions() -> void:
	CampaignProgress.call("complete_mission", "s1", "easy")
	var sm := mount_scene("res://ui/menus/settings_menu.tscn") as Control
	await step_process_frames(2)
	(sm.get_node("%UnlockAllLevelsButton") as Button).pressed.emit()
	await step_process_frames(1)
	sm.queue_free()
	_mounted_nodes.erase(sm)
	await step_process_frames(2)

	CampaignProgress.unlocked_missions = ["s1"]
	CampaignProgress.set("completed_difficulties", {})
	CampaignProgress.load_from_disk()

	assert_eq(CampaignProgress.unlocked_missions.size(), 18)
	assert_eq(CampaignProgress.call("get_cleared_difficulties", "s1"), ["easy"])
	for gen: GenerationData in CampaignCatalog.get_generations():
		if gen.id != "s1":
			assert_true((CampaignProgress.call("get_cleared_difficulties", gen.id) as Array).is_empty(), "Unlocking all levels must NOT auto-grant badges on %s" % gen.id)

	var ms := mount_scene("res://ui/menus/mission_select.tscn") as Control
	await step_process_frames(2)
	assert_eq((ms.get_node("%MissionGrid") as GridContainer).get_child_count(), 18)


func test_t3_db_07_neon_frame_x_font_scale_115_across_5_menus() -> void:
	CampaignProgress.update_settings({"font_scale": 1.15})
	var menu_paths: Array[String] = [
		"res://ui/menus/main_menu.tscn",
		"res://ui/menus/mission_select.tscn",
		"res://ui/menus/sam_profile.tscn",
		"res://ui/menus/settings_menu.tscn",
		"res://ui/hud/pause_menu.tscn"
	]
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
		assert_true(_has_cyberpunk_frame_style(ui), "%s missing cyberpunk frame at font_scale=1.15" % path)
		assert_true(UiInspector.find_unwired_buttons(ui).is_empty(), "%s unwired buttons at font_scale=1.15" % path)
		assert_true(UiInspector.find_zero_size_visible_controls(ui).is_empty(), "%s zero-size controls at font_scale=1.15" % path)
		if ui is Control:
			assert_lte((ui as Control).get_combined_minimum_size().x, 540.0, "%s width > 540 at font_scale=1.15" % path)
		ui.queue_free()
		_mounted_nodes.erase(ui)
		await step_process_frames(2)


func test_t3_db_08_difficulty_x_boss_hazards_and_enrage() -> void:
	for cfg: Array in [["easy", 0.75], ["nightmare", 1.6]]:
		var diff_id: String = str(cfg[0])
		var mult: float = float(cfg[1])
		SceneRouter.call("set_selected_difficulty", diff_id)

		var rs := RunState.new()
		rs.call("reset_for_mission", "s1", 10, diff_id)
		var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
		sam.global_position = Vector2.ZERO
		sam.setup(rs, Vector2(1024, 720))
		sam.set_attacks_enabled(false)
		var fx := mount_node(Node2D.new()) as Node2D

		var dcfg: Dictionary = SceneRouter.get_difficulty_config(diff_id)
		var boss_hp_mult: float = float(dcfg.get("boss_hp_mult", 1.0))
		var dmg_mult: float = float(dcfg.get("damage_mult", 1.0))

		var htc := mount_scene("res://actors/bosses/htc_m7_boss.tscn") as HtcM7Boss
		htc.setup(sam, fx, Vector2(960, 700))
		htc.global_position = Vector2(500.0, 500.0)
		htc.set_physics_process(false)
		htc.apply_difficulty_multipliers(boss_hp_mult, dmg_mult)
		assert_almost_eq(htc.shockwave_damage, 18.0 * mult, 0.1, "HtcM7 shockwave_damage on %s" % diff_id)

		var neo := mount_scene("res://actors/bosses/neo_boss.tscn") as NeoBoss
		neo.setup(sam, fx)
		neo.global_position = Vector2(-500.0, 500.0)
		neo.set_physics_process(false)
		neo.apply_difficulty_multipliers(boss_hp_mult, dmg_mult)
		assert_almost_eq(neo.wave_damage, 15.0 * mult, 0.1, "Neo wave_damage on %s" % diff_id)

		var dragon := mount_scene("res://actors/bosses/dragon_bridge_boss.tscn") as DragonBridgeBoss
		dragon.setup(sam, fx, Vector2(1216, 576))
		dragon.global_position = Vector2(0.0, -500.0)
		dragon.apply_difficulty_multipliers(boss_hp_mult, dmg_mult)
		assert_almost_eq(dragon.fire_wave_damage, 16.0 * mult, 0.1, "Dragon fire_wave_damage on %s" % diff_id)

		# Verify DragonFireWave hits Sam for scaled damage without boss contact overlap
		sam.set("_invuln_timer", 0.0)
		rs.hp = rs.max_hp
		var hp_before: float = rs.hp
		dragon.set_physics_process(false)
		dragon.global_position = Vector2(-110.0, 0.0)
		dragon.call("_fire_dragon_breath_fan", Vector2.RIGHT)
		await step_physics_frames(15)
		assert_almost_eq(hp_before - rs.hp, 16.0 * mult, 0.2, "DragonFireWave impact damage on Sam (%s)" % diff_id)

		if diff_id == "nightmare":
			assert_almost_eq(dragon.max_hp, 1440.0, 0.2)
			dragon.take_damage(690.0) # hp = 750 > 720
			assert_false(dragon.is_enraged(), "Nightmare Dragon must NOT enrage at 750 / 1440 HP")
			dragon.take_damage(50.0) # hp = 700 <= 720
			assert_true(dragon.is_enraged(), "Nightmare Dragon MUST enrage at 700 / 1440 HP")

		for n: Node in [htc, neo, dragon, fx, sam]:
			if is_instance_valid(n):
				n.queue_free()
				_mounted_nodes.erase(n)
		for g: String in ["enemy_projectiles", "combat_hazards"]:
			for h: Node in get_tree().get_nodes_in_group(g):
				if is_instance_valid(h):
					h.queue_free()
		await step_process_frames(2)


func test_t3_db_09_difficulty_x_permanent_upgrades_amoled_and_greaves() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "evt_t3_09_amoled")
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "evt_t3_09_greaves")
	SceneRouter.call("set_selected_difficulty", "nightmare")

	var s1 := mount_s1_active_combat()
	await step_physics_frames(2)
	var mat1 := s1.color_overlay_rect.material as ShaderMaterial
	assert_almost_eq(float(mat1.get_shader_parameter("color_amount")), 1.0, 0.02)
	assert_almost_eq(float(s1.run_state.get_computed_stats()["move_speed"]), 185.0 * 1.12, 0.2)
	var e1: EnemyBase = s1.spawn_pooled_enemy(CampaignCatalog.get_enemy("enemy_turret_probe"), Vector2(500.0, 0.0))
	assert_almost_eq(e1.max_hp, 42.0 * 1.8, 0.1)
	s1.queue_free()
	_mounted_nodes.erase(s1)
	await step_process_frames(2)

	var s2 := mount_scene("res://missions/s2_rd_center.tscn") as S2RdCenterMission
	await step_physics_frames(2)
	assert_almost_eq(float(s2.run_state.get_computed_stats()["move_speed"]), 185.0 * 1.12, 0.2)
	var neo: NeoBoss = s2.spawn_boss_neo()
	assert_almost_eq(neo.max_hp, 5040.0, 0.2)


func test_t3_db_10_v1_save_migration_x_new_difficulty_clear() -> void:
	var path: String = SaveManager.get_active_save_path()
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"save_version":1,"unlocked_missions":["s1","s2"],"completed_missions":["s1"]}')
	f.close()

	CampaignProgress.load_from_disk()
	assert_true((CampaignProgress.call("get_cleared_difficulties", "s1") as Array).is_empty(), "Legacy v1 s1 clear must not fabricate badges")
	CampaignProgress.call("complete_mission", "s2", "hard")

	CampaignProgress.unlocked_missions = ["s1"]
	CampaignProgress.completed_missions = []
	CampaignProgress.set("completed_difficulties", {})
	CampaignProgress.load_from_disk()

	assert_eq(int(SaveManager.load_save().get("save_version", 0)), 1)
	assert_true(CampaignProgress.is_mission_completed("s1"))
	assert_true((CampaignProgress.call("get_cleared_difficulties", "s1") as Array).is_empty())
	assert_eq(CampaignProgress.call("get_cleared_difficulties", "s2"), ["hard"])
	assert_true(CampaignProgress.is_mission_unlocked("s3"))
