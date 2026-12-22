extends TestBase

## Tier 1 Feature Tests (Stage 1 Staged): Features F4, F5, F6, F7, F8
## F4: Stage S3 Bãi biển Mỹ Khê (5 tests)
## F5: Stage S4 Bán đảo Sơn Trà (5 tests)
## F6: Stage S5 Cầu Rồng Đà Nẵng & DragonBridgeBoss (6 tests)
## F7: Da Nang Progression Chain, Deduplication & Save Continuity (5 tests)
## F8: Canon 18-Gen, S1-S2 Continuity, Zero .exe & Da Nang Asset Hygiene (5 tests)


func _dismiss_any_open_modals(mission: Node) -> void:
	if mission == null:
		return
	for _step: int in range(16):
		var handled: bool = false
		var sc: CanvasLayer = mission.get("_item_showcase") as CanvasLayer
		if sc != null and sc.visible:
			dismiss_item_showcase_if_active(mission)
			await step_process_frames(2)
			handled = true
		var dlg: CanvasLayer = mission.get("_dialogue_box") as CanvasLayer
		if dlg != null and dlg.visible:
			await advance_neo_dialogue_with_confirm(dlg)
			await step_process_frames(2)
			handled = true
		var pm: CanvasLayer = mission.get("_perm_modal") as CanvasLayer
		if pm != null and pm.visible:
			InputSim.tap_action_event(get_tree(), "confirm")
			await step_process_frames(2)
			handled = true
		var lum: CanvasLayer = mission.get("_level_up_modal") as CanvasLayer
		if lum != null and lum.visible:
			pass_samsung_quiz_if_active(mission)
			InputSim.tap_action_event(get_tree(), "choose_1")
			await step_process_frames(2)
			handled = true
		if not handled:
			break


func _find_or_trigger_pickup(mission: Node, fragment: String) -> Node2D:
	var found: Node2D = find_node_by_scene_fragment(mission, fragment) as Node2D
	if found != null:
		return found
	var rs: RunState = mission.get("run_state") as RunState
	var md: MissionData = mission.get("mission_data") as MissionData
	if rs != null:
		var spawn_t: float = md.antenna_spawn_time if md != null else 30.0
		rs.elapsed_time = maxf(rs.elapsed_time, spawn_t + 1.0)
		rs.kills = maxi(rs.kills, 35)
		await step_physics_frames(5)
		found = find_node_by_scene_fragment(mission, fragment) as Node2D
	return found


func _find_boss_in_mission(mission: Node) -> Node:
	if mission == null:
		return null
	var enemies_root: Node = mission.get_node_or_null("World/Enemies")
	if enemies_root == null:
		return null
	for child: Node in enemies_root.get_children():
		if is_instance_valid(child) and (child.has_signal("defeated") or child.scene_file_path.contains("boss")):
			return child
	return null


func _drive_mission_to_victory(mission: Node, pickup_fragment: String) -> void:
	await _dismiss_any_open_modals(mission)
	if not pickup_fragment.is_empty():
		var pickup: Node2D = await _find_or_trigger_pickup(mission, pickup_fragment)
		var sam_node: Node2D = mission.get("sam") as Node2D
		if pickup != null and sam_node != null:
			sam_node.global_position = pickup.global_position
			await step_physics_frames(4)
			await _dismiss_any_open_modals(mission)

	var rs: RunState = mission.get("run_state") as RunState
	var md: MissionData = mission.get("mission_data") as MissionData
	if rs != null and md != null:
		rs.elapsed_time = maxf(rs.elapsed_time, md.duration_sec + 1.0)
	await step_physics_frames(6)
	await _dismiss_any_open_modals(mission)

	var boss: Node = _find_boss_in_mission(mission)
	if boss != null and is_instance_valid(boss) and boss.has_method("take_damage"):
		boss.call("take_damage", 999999.0, Vector2.ZERO)
		await step_physics_frames(6)
		await _dismiss_any_open_modals(mission)

	var gate: Node = find_node_with_method(mission, "is_unlocked")
	if gate != null and bool(gate.call("is_unlocked")):
		var sam_node2: Node2D = mission.get("sam") as Node2D
		if sam_node2 != null and gate is Node2D:
			sam_node2.global_position = (gate as Node2D).global_position
			await step_physics_frames(4)
			await _dismiss_any_open_modals(mission)


func _collect_rendered_texture_paths(root: Node, out_paths: Array[String]) -> void:
	if root == null:
		return
	if root is Sprite2D:
		var sp: Sprite2D = root as Sprite2D
		if sp.texture != null and not sp.texture.resource_path.is_empty():
			out_paths.append(sp.texture.resource_path)
	elif root is TextureRect:
		var tr: TextureRect = root as TextureRect
		if tr.texture != null and not tr.texture.resource_path.is_empty():
			out_paths.append(tr.texture.resource_path)
	elif root is TileMapLayer:
		var tml: TileMapLayer = root as TileMapLayer
		if tml.tile_set != null:
			for i: int in range(tml.tile_set.get_source_count()):
				var src_id: int = tml.tile_set.get_source_id(i)
				var src: TileSetSource = tml.tile_set.get_source(src_id)
				if src is TileSetAtlasSource:
					var atlas: TileSetAtlasSource = src as TileSetAtlasSource
					if atlas.texture != null and not atlas.texture.resource_path.is_empty():
						out_paths.append(atlas.texture.resource_path)
	for child: Node in root.get_children():
		_collect_rendered_texture_paths(child, out_paths)


func _get_dialogue_paths_with_prefix(prefix_fragment: String) -> Array[String]:
	var matched: Array[String] = []
	for p: String in CampaignCatalog.DIALOGUE_RESOURCE_PATHS:
		if p.contains(prefix_fragment):
			matched.append(p)
	return matched


func _collect_files_recursive(dir_path: String, out_files: Array[String], exclude_tests: bool = true) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while not fname.is_empty():
		if fname.begins_with("."):
			fname = dir.get_next()
			continue
		var full: String = dir_path.path_join(fname)
		if dir.current_is_dir():
			var skip: bool = (fname == "addons" or fname == "builds" or (exclude_tests and fname == "tests"))
			if not skip:
				_collect_files_recursive(full, out_files, exclude_tests)
		else:
			out_files.append(full)
		fname = dir.get_next()
	dir.list_dir_end()


func _is_danang_asset_path(asset_path: String) -> bool:
	var fname: String = asset_path.get_file()
	if fname.begins_with("dn_") or fname.begins_with("enemy_danang_") or fname.begins_with("dragon_"):
		return true
	if fname.begins_with("s_beam_") or fname.begins_with("upg_s_beam_"):
		return true
	if fname.contains("_danang"):
		return true
	for exact_name: String in [
		"item_galaxy_s3.png", "item_s_beam_sword.png",
		"item_galaxy_s4.png", "item_s4_helmet.png",
		"item_galaxy_s5.png", "item_s5_armor.png"
	]:
		if fname == exact_name:
			return true
	return false


func _call_boss_setup(boss: Node, sam_node: Node, effects_parent: Node) -> void:
	if boss == null or not boss.has_method("setup"):
		return
	var arg_count: int = 2
	for m: Dictionary in boss.get_method_list():
		if str(m.get("name", "")) == "setup":
			var args: Variant = m.get("args", [])
			if args is Array:
				arg_count = (args as Array).size()
			break
	if arg_count <= 1:
		boss.call("setup", sam_node)
	else:
		boss.call("setup", sam_node, effects_parent)


# --- F4: Stage S3 — Bãi biển Mỹ Khê (5 tests) ---

func test_t1_f4_01_s3_mounts_cleanly_with_danang_bgm_and_beach_tiles() -> void:
	var s3: Node = mount_scene("res://missions/s3_danang_beach.tscn")
	assert_not_null(s3, "s3_danang_beach.tscn must instantiate cleanly")
	if s3 == null:
		return
	await step_physics_frames(2)

	var sam_node: Node = s3.get("sam") as Node
	assert_not_null(sam_node, "S3 must spawn SamPlayer")
	assert_eq(AudioManager.get_current_bgm_id(), "combat_danang", "S3 must play combat_danang BGM")

	var floor_map: TileMapLayer = s3.get_node_or_null("World/FloorTileMap") as TileMapLayer
	assert_not_null(floor_map)
	if floor_map != null:
		assert_gt(floor_map.get_used_cells().size(), 0, "S3 FloorTileMap must populate cells")
	var tex_paths: Array[String] = []
	_collect_rendered_texture_paths(s3, tex_paths)
	var has_beach_floor: bool = false
	for tp: String in tex_paths:
		if tp.contains("dn_beach_"):
			has_beach_floor = true
			break
	assert_true(has_beach_floor, "S3 must render dn_beach_* tiles/textures")


func test_t1_f4_02_s3_waves_spawn_danang_enemies_outside_camera() -> void:
	var s3: Node = mount_scene("res://missions/s3_danang_beach.tscn")
	assert_not_null(s3)
	if s3 == null:
		return
	await step_physics_frames(2)
	await _dismiss_any_open_modals(s3)

	var enemies_root: Node = s3.get_node_or_null("World/Enemies")
	assert_not_null(enemies_root)
	if enemies_root == null:
		return

	for _i: int in range(100):
		await step_physics_frames(1)
		if enemies_root.get_child_count() > 0:
			break
	assert_gt(enemies_root.get_child_count(), 0, "S3 waves must spawn enemies during combat")

	var sam_node: Node2D = s3.get("sam") as Node2D
	assert_not_null(sam_node)
	if sam_node == null:
		return
	var vis_rect: Rect2 = s3.call("_get_visible_world_rect") as Rect2
	for _k: int in range(8):
		var pos: Vector2 = s3.call("_find_safe_spawn_position") as Vector2
		assert_gte(pos.distance_to(sam_node.global_position), 280.0, "S3 spawn position must keep safe distance from Sam")
		assert_false(vis_rect.has_point(pos), "S3 spawn position must be outside visible camera rect")


func test_t1_f4_03_s3_kcc_comms_dialogue_loads_and_advances_cleanly() -> void:
	var paths: Array[String] = _get_dialogue_paths_with_prefix("dlg_s3_")
	assert_gt(paths.size(), 0, "CampaignCatalog must register at least one dlg_s3_* DialogueData")
	if paths.is_empty():
		return

	var dlg_box: CanvasLayer = mount_scene("res://ui/dialogue/dialogue_box.tscn") as CanvasLayer
	assert_not_null(dlg_box)
	if dlg_box == null:
		return
	watch_signals(dlg_box)

	for p: String in paths:
		var res: DialogueData = load(p) as DialogueData
		assert_not_null(res, "Failed loading S3 dialogue: %s" % p)
		if res == null:
			continue
		var catalog_res: DialogueData = CampaignCatalog.get_dialogue(res.id)
		assert_not_null(catalog_res, "CampaignCatalog.get_dialogue('%s') must return DialogueData" % res.id)
		assert_gt(res.lines.size(), 0, "Dialogue '%s' must have non-empty lines" % res.id)

		dlg_box.call("start_dialogue", res, false)
		await step_process_frames(2)
		assert_true(dlg_box.visible)
		assert_true(get_tree().paused)
		await advance_neo_dialogue_with_confirm(dlg_box)
		assert_false(dlg_box.visible)
		assert_false(get_tree().paused)
		assert_signal_emitted(dlg_box, "dialogue_finished")


func test_t1_f4_04_s3_beam_pickup_triggers_showcase_unlocks_perm_and_activates_s_beam() -> void:
	var s3: Node = mount_scene("res://missions/s3_danang_beach.tscn")
	assert_not_null(s3)
	if s3 == null:
		return
	await step_physics_frames(2)
	await _dismiss_any_open_modals(s3)

	assert_false(CampaignProgress.has_permanent_upgrade("perm_s3_s_beam"))
	var pickup: Node2D = await _find_or_trigger_pickup(s3, "s3_beam_pickup")
	assert_not_null(pickup, "S3 must spawn S3BeamPickup (s3_beam_pickup)")
	if pickup == null:
		return

	var sam_node: Node2D = s3.get("sam") as Node2D
	assert_not_null(sam_node)
	if sam_node == null:
		return
	sam_node.global_position = pickup.global_position
	await step_physics_frames(4)

	var showcase: CanvasLayer = s3.get("_item_showcase") as CanvasLayer
	assert_not_null(showcase)
	if showcase != null:
		assert_true(showcase.visible or CampaignProgress.has_permanent_upgrade("perm_s3_s_beam"), "S3BeamPickup must trigger ItemAcquireShowcase or unlock")
	await _dismiss_any_open_modals(s3)

	assert_true(CampaignProgress.has_permanent_upgrade("perm_s3_s_beam"), "S3BeamPickup must unlock perm_s3_s_beam")
	var rs: RunState = s3.get("run_state") as RunState
	assert_not_null(rs)
	if rs != null:
		assert_true(rs.is_weapon_unlocked("weapon_s_beam"), "RunState must immediately unlock weapon_s_beam mid-run")
	var s_beam: Node = sam_node.get_node_or_null("SBeamWeapon")
	assert_not_null(s_beam, "SamPlayer must mount SBeamWeapon")
	if s_beam != null:
		assert_true(bool(s_beam.get("attacks_enabled")), "SBeamWeapon must be active immediately after S3BeamPickup")


func test_t1_f4_05_s3_victory_completes_s3_and_unlocks_s4() -> void:
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	var s3: Node = mount_scene("res://missions/s3_danang_beach.tscn")
	assert_not_null(s3)
	if s3 == null:
		return
	await step_physics_frames(2)

	await _drive_mission_to_victory(s3, "s3_beam_pickup")
	assert_true(CampaignProgress.is_mission_completed("s3"), "S3 victory must mark s3 completed")
	assert_true(CampaignProgress.is_mission_unlocked("s4"), "S3 victory must unlock s4")
	var result_screen: CanvasLayer = s3.get("_result_screen") as CanvasLayer
	assert_not_null(result_screen)
	if result_screen != null:
		assert_true(result_screen.visible, "S3 victory must open ResultScreen")


# --- F5: Stage S4 — Bán đảo Sơn Trà (5 tests) ---

func test_t1_f5_01_s4_mounts_cleanly_with_son_tra_coastal_tiles_and_props() -> void:
	var s4: Node = mount_scene("res://missions/s4_son_tra_coast.tscn")
	assert_not_null(s4, "s4_son_tra_coast.tscn must instantiate cleanly")
	if s4 == null:
		return
	await step_physics_frames(2)

	assert_not_null(s4.get("sam"), "S4 must spawn SamPlayer")
	assert_eq(AudioManager.get_current_bgm_id(), "combat_danang", "S4 must play combat_danang BGM")
	var obstacles: Node = s4.get_node_or_null("World/Obstacles")
	assert_not_null(obstacles)
	if obstacles != null:
		assert_gt(obstacles.get_child_count(), 0, "S4 must place coastal landmark props/obstacles")

	var tex_paths: Array[String] = []
	_collect_rendered_texture_paths(s4, tex_paths)
	var has_coast_tex: bool = false
	for tp: String in tex_paths:
		if tp.contains("dn_coast_"):
			has_coast_tex = true
			break
	assert_true(has_coast_tex, "S4 must render dn_coast_* tiles/textures")


func test_t1_f5_02_s4_waves_spawn_escalated_danang_enemies() -> void:
	var s3_waves: Array[WaveData] = CampaignCatalog.get_waves_for_mission("s3")
	var s4_waves: Array[WaveData] = CampaignCatalog.get_waves_for_mission("s4")
	assert_false(s3_waves.is_empty())
	assert_false(s4_waves.is_empty())
	var s3_peak_active: int = 0
	for w: WaveData in s3_waves:
		s3_peak_active = maxi(s3_peak_active, w.max_active)
	var s4_peak_active: int = 0
	for w: WaveData in s4_waves:
		s4_peak_active = maxi(s4_peak_active, w.max_active)
	assert_gte(s4_peak_active, s3_peak_active, "S4 wave intensity must match or exceed S3")

	var s4: Node = mount_scene("res://missions/s4_son_tra_coast.tscn")
	assert_not_null(s4)
	if s4 == null:
		return
	await step_physics_frames(2)
	await _dismiss_any_open_modals(s4)

	var enemies_root: Node = s4.get_node_or_null("World/Enemies")
	assert_not_null(enemies_root)
	if enemies_root == null:
		return
	for _i: int in range(100):
		await step_physics_frames(1)
		if enemies_root.get_child_count() > 0:
			break
	assert_gt(enemies_root.get_child_count(), 0, "S4 must spawn Da Nang enemies")


func test_t1_f5_03_s4_dialogue_loads_and_advances_cleanly() -> void:
	var paths: Array[String] = _get_dialogue_paths_with_prefix("dlg_s4_")
	assert_gt(paths.size(), 0, "CampaignCatalog must register at least one dlg_s4_* DialogueData")
	if paths.is_empty():
		return

	var dlg_box: CanvasLayer = mount_scene("res://ui/dialogue/dialogue_box.tscn") as CanvasLayer
	assert_not_null(dlg_box)
	if dlg_box == null:
		return
	watch_signals(dlg_box)

	for p: String in paths:
		var res: DialogueData = load(p) as DialogueData
		assert_not_null(res, "Failed loading S4 dialogue: %s" % p)
		if res == null:
			continue
		assert_not_null(CampaignCatalog.get_dialogue(res.id))
		assert_gt(res.lines.size(), 0)
		dlg_box.call("start_dialogue", res, false)
		await step_process_frames(2)
		assert_true(dlg_box.visible)
		await advance_neo_dialogue_with_confirm(dlg_box)
		assert_false(dlg_box.visible)
		assert_false(get_tree().paused)
		assert_signal_emitted(dlg_box, "dialogue_finished")


func test_t1_f5_04_s4_gorilla_helmet_triggers_showcase_and_live_armor_hp_refresh() -> void:
	var s4: Node = mount_scene("res://missions/s4_son_tra_coast.tscn")
	assert_not_null(s4)
	if s4 == null:
		return
	await step_physics_frames(2)
	await _dismiss_any_open_modals(s4)

	var rs: RunState = s4.get("run_state") as RunState
	var sam_node: Node2D = s4.get("sam") as Node2D
	assert_not_null(rs)
	assert_not_null(sam_node)
	if rs == null or sam_node == null:
		return

	var stats_before: Dictionary = rs.get_computed_stats()
	var armor_before: float = float(stats_before["armor"])
	var max_hp_before: float = float(stats_before["max_hp"])

	var helmet: Node2D = await _find_or_trigger_pickup(s4, "s4_gorilla_helmet")
	assert_not_null(helmet, "S4 must spawn S4GorillaHelmet (s4_gorilla_helmet)")
	if helmet == null:
		return
	sam_node.global_position = helmet.global_position
	await step_physics_frames(4)

	var showcase: CanvasLayer = s4.get("_item_showcase") as CanvasLayer
	if showcase != null:
		assert_true(showcase.visible or CampaignProgress.has_permanent_upgrade("perm_s4_gorilla_glass"))
	await _dismiss_any_open_modals(s4)

	assert_true(CampaignProgress.has_permanent_upgrade("perm_s4_gorilla_glass"), "S4GorillaHelmet must unlock perm_s4_gorilla_glass")
	var stats_after: Dictionary = rs.get_computed_stats()
	assert_almost_eq(float(stats_after["armor"]), armor_before + 1.0, 0.01, "perm_s4_gorilla_glass must add +1 armor")
	assert_almost_eq(float(stats_after["max_hp"]), max_hp_before + 15.0, 0.01, "perm_s4_gorilla_glass must add +15 max_hp")
	assert_almost_eq(rs.max_hp, max_hp_before + 15.0, 0.01, "Live RunState.max_hp must refresh after S4GorillaHelmet")


func test_t1_f5_05_s4_victory_completes_s4_and_unlocks_s5() -> void:
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	CampaignProgress.complete_mission("s3")
	var s4: Node = mount_scene("res://missions/s4_son_tra_coast.tscn")
	assert_not_null(s4)
	if s4 == null:
		return
	await step_physics_frames(2)

	await _drive_mission_to_victory(s4, "s4_gorilla_helmet")
	assert_true(CampaignProgress.is_mission_completed("s4"), "S4 victory must mark s4 completed")
	assert_true(CampaignProgress.is_mission_unlocked("s5"), "S4 victory must unlock s5")
	var result_screen: CanvasLayer = s4.get("_result_screen") as CanvasLayer
	assert_not_null(result_screen)
	if result_screen != null:
		assert_true(result_screen.visible, "S4 victory must open ResultScreen")

# --- F6: Stage S5 — Cầu Rồng Đà Nẵng & DragonBridgeBoss (6 tests) ---

func test_t1_f6_01_s5_mounts_cleanly_with_dragon_bridge_landmarks_and_han_river() -> void:
	var s5: Node = mount_scene("res://missions/s5_dragon_bridge.tscn")
	assert_not_null(s5, "s5_dragon_bridge.tscn must instantiate cleanly")
	if s5 == null:
		return
	await step_physics_frames(2)

	assert_not_null(s5.get("sam"), "S5 must spawn SamPlayer")
	var tex_paths: Array[String] = []
	_collect_rendered_texture_paths(s5, tex_paths)

	var joined: String = "|".join(tex_paths)
	assert_true(joined.contains("dn_bridge_floor_tile.png"), "S5 must render Cầu Rồng bridge deck floor tile")
	assert_true(joined.contains("dn_bridge_wall_tile.png"), "S5 must render Cầu Rồng bridge parapet wall tile")
	assert_true(joined.contains("dn_han_river_tile.png"), "S5 must render Han River water tile border")
	assert_true(joined.contains("dn_dragon_arch_prop.png"), "S5 must render Cầu Rồng Dragon Arch landmark")
	assert_true(joined.contains("dn_dragon_head_prop.png"), "S5 must render Cầu Rồng Dragon Head landmark")


func test_t1_f6_02_s5_ip67_armor_triggers_showcase_and_live_armor_hp_refresh() -> void:
	var s5: Node = mount_scene("res://missions/s5_dragon_bridge.tscn")
	assert_not_null(s5)
	if s5 == null:
		return
	await step_physics_frames(2)
	await _dismiss_any_open_modals(s5)

	var rs: RunState = s5.get("run_state") as RunState
	var sam_node: Node2D = s5.get("sam") as Node2D
	assert_not_null(rs)
	assert_not_null(sam_node)
	if rs == null or sam_node == null:
		return

	var stats_before: Dictionary = rs.get_computed_stats()
	var armor_before: float = float(stats_before["armor"])
	var max_hp_before: float = float(stats_before["max_hp"])

	var armor_pickup: Node2D = await _find_or_trigger_pickup(s5, "s5_ip67_armor")
	assert_not_null(armor_pickup, "S5 must spawn S5Ip67Armor (s5_ip67_armor)")
	if armor_pickup == null:
		return
	sam_node.global_position = armor_pickup.global_position
	await step_physics_frames(4)

	var showcase: CanvasLayer = s5.get("_item_showcase") as CanvasLayer
	if showcase != null:
		assert_true(showcase.visible or CampaignProgress.has_permanent_upgrade("perm_s5_ip67"))
	await _dismiss_any_open_modals(s5)

	assert_true(CampaignProgress.has_permanent_upgrade("perm_s5_ip67"), "S5Ip67Armor must unlock perm_s5_ip67")
	var stats_after: Dictionary = rs.get_computed_stats()
	assert_almost_eq(float(stats_after["armor"]), armor_before + 1.0, 0.01, "perm_s5_ip67 must add +1 armor")
	assert_almost_eq(float(stats_after["max_hp"]), max_hp_before + 20.0, 0.01, "perm_s5_ip67 must add +20 max_hp")
	assert_almost_eq(rs.max_hp, max_hp_before + 20.0, 0.01, "Live RunState.max_hp must refresh after S5Ip67Armor")


func test_t1_f6_03_dragon_bridge_boss_contract_and_spritesheet_4x2() -> void:
	var boss: Node = mount_scene("res://actors/bosses/dragon_bridge_boss.tscn")
	assert_not_null(boss, "dragon_bridge_boss.tscn must load and instantiate")
	if boss == null:
		return
	await step_process_frames(1)

	assert_true(boss.has_method("is_alive"), "DragonBridgeBoss must implement is_alive()")
	assert_true(boss.has_method("take_damage"), "DragonBridgeBoss must implement take_damage()")
	assert_true(boss.has_signal("hp_changed"), "DragonBridgeBoss must expose hp_changed signal")
	assert_true(boss.has_signal("defeated"), "DragonBridgeBoss must expose defeated signal")
	var cr_val: Variant = boss.get("collision_radius")
	assert_not_null(cr_val, "DragonBridgeBoss must expose collision_radius")
	if cr_val != null:
		assert_gt(float(cr_val), 0.0)
	assert_true(bool(boss.call("is_alive")))

	var spr: Sprite2D = boss.get_node_or_null("Sprite2D") as Sprite2D
	assert_not_null(spr, "DragonBridgeBoss must have Sprite2D")
	if spr != null:
		assert_not_null(spr.texture, "DragonBridgeBoss Sprite2D must load dragon_bridge_boss_sheet.png")
		if spr.texture != null:
			assert_eq(spr.texture.get_width(), 768)
			assert_eq(spr.texture.get_height(), 384)
		assert_eq(spr.hframes, 4, "DragonBridgeBoss Sprite2D must use hframes == 4")
		assert_eq(spr.vframes, 2, "DragonBridgeBoss Sprite2D must use vframes == 2")


func test_t1_f6_04_dragon_bridge_boss_telegraphed_attacks_and_fire_wave() -> void:
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s5", 99)
	var sam: Node2D = mount_scene("res://actors/sam/sam.tscn") as Node2D
	assert_not_null(sam)
	if sam == null:
		return
	sam.global_position = Vector2(0.0, 260.0)
	sam.call("setup", rs, Vector2(1024.0, 720.0))

	var effects_root: Node2D = mount_node(Node2D.new()) as Node2D
	var boss: Node2D = mount_scene("res://actors/bosses/dragon_bridge_boss.tscn") as Node2D
	assert_not_null(boss)
	if boss == null:
		return
	boss.global_position = Vector2(0.0, -140.0)
	_call_boss_setup(boss, sam, effects_root)

	var saw_hazard_or_proj: bool = false
	for _i: int in range(360):
		await step_physics_frames(1)
		var hazards: Array = get_tree().get_nodes_in_group("combat_hazards")
		var projs: Array = get_tree().get_nodes_in_group("enemy_projectiles")
		var wave_node: Node = find_node_by_scene_fragment(effects_root, "dragon_fire_wave")
		if wave_node == null:
			wave_node = find_node_by_scene_fragment(get_tree().root, "dragon_fire_wave")
		if not hazards.is_empty() or not projs.is_empty() or wave_node != null:
			saw_hazard_or_proj = true
			break
	assert_true(saw_hazard_or_proj, "DragonBridgeBoss must execute telegraphed attacks spawning dragon_fire_wave / combat_hazards / enemy_projectiles")


func test_t1_f6_05_defeating_dragon_bridge_boss_clears_hazards_and_triggers_s5_victory() -> void:
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	CampaignProgress.complete_mission("s3")
	CampaignProgress.complete_mission("s4")

	var s5: Node = mount_scene("res://missions/s5_dragon_bridge.tscn")
	assert_not_null(s5)
	if s5 == null:
		return
	await step_physics_frames(2)
	await _dismiss_any_open_modals(s5)

	var armor_pickup: Node2D = await _find_or_trigger_pickup(s5, "s5_ip67_armor")
	assert_not_null(armor_pickup, "S5 must spawn S5Ip67Armor before victory")
	var sam_node: Node2D = s5.get("sam") as Node2D
	if armor_pickup != null and sam_node != null:
		sam_node.global_position = armor_pickup.global_position
		await step_physics_frames(4)
		await _dismiss_any_open_modals(s5)

	var rs: RunState = s5.get("run_state") as RunState
	var md: MissionData = s5.get("mission_data") as MissionData
	if rs != null and md != null:
		rs.elapsed_time = maxf(rs.elapsed_time, md.duration_sec + 1.0)
	await step_physics_frames(6)
	await _dismiss_any_open_modals(s5)

	var boss: Node = _find_boss_in_mission(s5)
	assert_not_null(boss, "S5 must spawn DragonBridgeBoss at end of wave phase")
	if boss == null:
		return

	var effects_root: Node = s5.get_node_or_null("World/Effects")
	if effects_root != null and ResourceLoader.exists("res://actors/bosses/dragon_fire_wave.tscn"):
		var wave_scene: PackedScene = load("res://actors/bosses/dragon_fire_wave.tscn") as PackedScene
		if wave_scene != null:
			var wave_inst: Node = wave_scene.instantiate()
			effects_root.add_child(wave_inst)
			if not wave_inst.is_in_group("combat_hazards"):
				wave_inst.add_to_group("combat_hazards")
	elif effects_root != null and ResourceLoader.exists("res://combat/projectiles/enemy_projectile.tscn"):
		var proj_scene: PackedScene = load("res://combat/projectiles/enemy_projectile.tscn") as PackedScene
		if proj_scene != null:
			var proj_inst: Node = proj_scene.instantiate()
			effects_root.add_child(proj_inst)
			proj_inst.call("setup", Vector2(120.0, 0.0), Vector2.LEFT)

	boss.call("take_damage", 999999.0, Vector2.ZERO)
	await step_physics_frames(6)
	await _dismiss_any_open_modals(s5)

	assert_true(get_tree().get_nodes_in_group("combat_hazards").is_empty(), "Defeating DragonBridgeBoss must clear all combat_hazards")
	assert_true(get_tree().get_nodes_in_group("enemy_projectiles").is_empty(), "Defeating DragonBridgeBoss must clear all enemy_projectiles")
	assert_true(CampaignProgress.is_mission_completed("s5"), "Defeating DragonBridgeBoss must complete s5")
	var result_screen: CanvasLayer = s5.get("_result_screen") as CanvasLayer
	assert_not_null(result_screen)
	if result_screen != null:
		assert_true(result_screen.visible, "Defeating DragonBridgeBoss must open ResultScreen")


func test_t1_f6_06_s5_victory_unlocks_s6() -> void:
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	CampaignProgress.complete_mission("s3")
	CampaignProgress.complete_mission("s4")

	var s5: Node = mount_scene("res://missions/s5_dragon_bridge.tscn")
	assert_not_null(s5)
	if s5 == null:
		return
	await step_physics_frames(2)

	await _drive_mission_to_victory(s5, "s5_ip67_armor")
	assert_true(CampaignProgress.is_mission_completed("s5"))
	assert_true(CampaignProgress.is_mission_unlocked("s6"), "S5 victory must unlock s6 (Miền Tây)")
	var result_screen: CanvasLayer = s5.get("_result_screen") as CanvasLayer
	if result_screen != null and result_screen.visible:
		var txt: String = UiInspector.find_all_text(result_screen)
		assert_true(txt.contains("S6") or txt.contains("Miền Tây"), "S5 ResultScreen must show S6 as next unlocked mission")


# --- F7: Progression Chain, Deduplication & Persistence (5 tests) ---

func test_t1_f7_01_sequential_unlock_chain_s2_to_s3_to_s4_to_s5_to_s6() -> void:
	assert_eq(CampaignProgress.unlocked_missions, ["s1"])
	assert_eq(CampaignProgress.complete_mission("s1"), "s2")
	assert_true(CampaignProgress.is_mission_unlocked("s2"))
	assert_false(CampaignProgress.is_mission_unlocked("s3"))

	assert_eq(CampaignProgress.complete_mission("s2"), "s3")
	assert_true(CampaignProgress.is_mission_unlocked("s3"))
	assert_false(CampaignProgress.is_mission_unlocked("s4"))

	assert_eq(CampaignProgress.complete_mission("s3"), "s4")
	assert_true(CampaignProgress.is_mission_unlocked("s4"))
	assert_false(CampaignProgress.is_mission_unlocked("s5"))

	assert_eq(CampaignProgress.complete_mission("s4"), "s5")
	assert_true(CampaignProgress.is_mission_unlocked("s5"))
	assert_false(CampaignProgress.is_mission_unlocked("s6"))

	assert_eq(CampaignProgress.complete_mission("s5"), "s6")
	assert_true(CampaignProgress.is_mission_unlocked("s6"))


func test_t1_f7_02_claim_permanent_upgrade_deduplication_s3_s4_s5() -> void:
	var cases: Array[Array] = [
		["perm_s3_s_beam", "evt_dedup_s3"],
		["perm_s4_gorilla_glass", "evt_dedup_s4"],
		["perm_s5_ip67", "evt_dedup_s5"]
	]
	for item: Array in cases:
		var uid: String = str(item[0])
		var evt: String = str(item[1])
		assert_true(CampaignProgress.claim_permanent_upgrade(uid, evt), "First claim of %s must succeed" % uid)
		assert_false(CampaignProgress.claim_permanent_upgrade(uid, evt + "_alt"), "Duplicate upgrade_id %s must be rejected" % uid)
		assert_false(CampaignProgress.claim_permanent_upgrade(uid + "_alt", evt), "Duplicate reward_event_id %s must be rejected" % evt)
		assert_eq(CampaignProgress.unlocked_permanent_upgrades.count(uid), 1)


func test_t1_f7_03_reload_non_compounding_stat_calculator_and_save_roundtrip() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_rc_s3")
	CampaignProgress.claim_permanent_upgrade("perm_s4_gorilla_glass", "evt_rc_s4")
	CampaignProgress.claim_permanent_upgrade("perm_s5_ip67", "evt_rc_s5")
	CampaignProgress.save_to_disk()

	var rs1: RunState = RunState.new()
	rs1.reset_for_mission("s5", 1)
	var stats1: Dictionary = rs1.get_computed_stats()
	assert_almost_eq(float(stats1["max_hp"]), 235.0, 0.01)
	assert_almost_eq(float(stats1["armor"]), 2.0, 0.01)

	CampaignProgress.unlocked_permanent_upgrades.clear()
	CampaignProgress.claimed_rewards.clear()
	CampaignProgress.load_from_disk()

	var rs2: RunState = RunState.new()
	rs2.reset_for_mission("s5", 2)
	var stats2: Dictionary = rs2.get_computed_stats()
	assert_almost_eq(float(stats2["max_hp"]), 235.0, 0.01, "Reload must not compound S4+S5 max_hp")
	assert_almost_eq(float(stats2["armor"]), 2.0, 0.01, "Reload must not compound S4+S5 armor")


func test_t1_f7_04_save_manager_persistence_preserves_s3_s5_completion_and_upgrades() -> void:
	for mid: String in ["s1", "s2", "s3", "s4", "s5"]:
		CampaignProgress.complete_mission(mid)
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_persist_s3")
	CampaignProgress.claim_permanent_upgrade("perm_s4_gorilla_glass", "evt_persist_s4")
	CampaignProgress.claim_permanent_upgrade("perm_s5_ip67", "evt_persist_s5")
	CampaignProgress.save_to_disk()

	var raw_save: Dictionary = SaveManager.load_save()
	assert_false(raw_save.is_empty())
	var raw_completed: Variant = raw_save.get("completed_missions", [])
	assert_true(raw_completed is Array)
	if raw_completed is Array:
		for mid: String in ["s3", "s4", "s5"]:
			assert_true((raw_completed as Array).has(mid))

	CampaignProgress.unlocked_missions = ["s1"]
	CampaignProgress.completed_missions = []
	CampaignProgress.unlocked_permanent_upgrades = []
	CampaignProgress.load_from_disk()

	for mid: String in ["s3", "s4", "s5"]:
		assert_true(CampaignProgress.is_mission_completed(mid))
	assert_true(CampaignProgress.is_mission_unlocked("s6"))
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s3_s_beam"))
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s4_gorilla_glass"))
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s5_ip67"))


func test_t1_f7_05_replaying_s3_s5_keeps_claimed_upgrades_without_duplicate_rewards() -> void:
	for mid: String in ["s1", "s2", "s3", "s4", "s5"]:
		CampaignProgress.complete_mission(mid)
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_rep_s3")
	CampaignProgress.claim_permanent_upgrade("perm_s4_gorilla_glass", "evt_rep_s4")
	CampaignProgress.claim_permanent_upgrade("perm_s5_ip67", "evt_rep_s5")

	var rewards_before: int = CampaignProgress.claimed_rewards.size()
	var perms_before: int = CampaignProgress.unlocked_permanent_upgrades.size()
	var completed_before: int = CampaignProgress.completed_missions.size()

	for pair: Array in [
		["res://missions/s3_danang_beach.tscn", "s3_beam_pickup"],
		["res://missions/s4_son_tra_coast.tscn", "s4_gorilla_helmet"],
		["res://missions/s5_dragon_bridge.tscn", "s5_ip67_armor"]
	]:
		var scene_path: String = str(pair[0])
		var pickup_frag: String = str(pair[1])
		var m: Node = mount_scene(scene_path)
		assert_not_null(m)
		if m == null:
			continue
		await step_physics_frames(2)
		await _drive_mission_to_victory(m, pickup_frag)
		get_tree().paused = false
		m.queue_free()
		_mounted_nodes.erase(m)
		await step_process_frames(2)

	assert_eq(CampaignProgress.claimed_rewards.size(), rewards_before, "Replaying S3-S5 must not duplicate claimed_rewards")
	assert_eq(CampaignProgress.unlocked_permanent_upgrades.size(), perms_before, "Replaying S3-S5 must not duplicate permanent upgrades")
	assert_eq(CampaignProgress.completed_missions.size(), completed_before, "Replaying S3-S5 must not duplicate completed_missions")


# --- F8: Canon Preservation, Zero .exe & Da Nang Asset Hygiene (5 tests) ---

func test_t1_f8_01_canon_18_gen_sequence_and_zero_s11_to_s19() -> void:
	var expected_ids: Array[String] = [
		"s1", "s2", "s3", "s4", "s5", "s6", "s7", "s8", "s9", "s10",
		"s20", "s21", "s22", "s23", "s24", "s25", "s26", "s27"
	]
	assert_eq(CampaignCatalog.GENERATION_SEQUENCE, expected_ids)
	var gens: Array[GenerationData] = CampaignCatalog.get_generations()
	assert_eq(gens.size(), 18)
	for i: int in range(18):
		assert_eq(gens[i].id, expected_ids[i])
	for forbidden: int in range(11, 20):
		assert_null(CampaignCatalog.get_generation("s%d" % forbidden), "s11..s19 must NEVER exist")


func test_t1_f8_02_s1_and_s2_missions_still_mount_and_preserve_canon() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "evt_f8_s2")
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s2", 1)
	var speed: float = float(rs.get_computed_stats()["move_speed"])
	assert_eq(int(roundf(speed)), 207, "perm_s2_slim_design must preserve 207 px/s")

	var neo_dlg: DialogueData = CampaignCatalog.get_dialogue("dlg_neo_post_battle")
	assert_not_null(neo_dlg)
	if neo_dlg != null:
		assert_eq(neo_dlg.lines.size(), 3, "Boss Neo post-battle dialogue must retain exact 3 lines")

	var s1: Node = mount_s1_active_combat()
	assert_not_null(s1, "S1 must still mount cleanly")
	if s1 != null:
		assert_not_null(s1.get("sam"))
		s1.queue_free()
		_mounted_nodes.erase(s1)
		await step_process_frames(2)

	var s2: Node = mount_scene("res://missions/s2_rd_center.tscn")
	assert_not_null(s2, "S2 must still mount cleanly")
	if s2 != null:
		await step_physics_frames(2)
		assert_not_null(s2.get("sam"))
		assert_not_null(find_node_with_method(s2, "is_unlocked"), "S2 must retain ExitHallGate")


func test_t1_f8_03_zero_exe_files_in_project_source_dirs() -> void:
	var root_dir: DirAccess = DirAccess.open("res://")
	assert_not_null(root_dir)
	if root_dir != null:
		root_dir.list_dir_begin()
		var item: String = root_dir.get_next()
		while not item.is_empty():
			if not root_dir.current_is_dir():
				assert_false(item.to_lower().ends_with(".exe"), "No .exe allowed in res:// root: %s" % item)
			item = root_dir.get_next()
		root_dir.list_dir_end()

	for subdir: String in [
		"res://tests", "res://assets", "res://missions",
		"res://actors", "res://systems", "res://combat",
		"res://data", "res://ui", "res://world", "res://shaders"
	]:
		var files: Array[String] = []
		_collect_files_recursive(subdir, files, false)
		for f: String in files:
			assert_false(f.to_lower().ends_with(".exe"), "No .exe allowed in %s: %s" % [subdir, f])


func test_t1_f8_04_all_danang_assets_have_import_and_zero_orphan_imports() -> void:
	var asset_files: Array[String] = []
	_collect_files_recursive("res://assets", asset_files, false)
	assert_gt(asset_files.size(), 0)

	var danang_count: int = 0
	for af: String in asset_files:
		if af.ends_with(".import"):
			var base_path: String = af.substr(0, af.length() - ".import".length())
			assert_true(FileAccess.file_exists(base_path), "Orphan .import sidecar without source asset: %s" % af)
			continue
		if _is_danang_asset_path(af):
			danang_count += 1
			assert_true(FileAccess.file_exists(af + ".import"), "Da Nang asset missing .import sidecar: %s" % af)
	assert_gt(danang_count, 0, "Expected Da Nang assets under res://assets/")


func test_t1_f8_05_all_danang_assets_referenced_in_non_test_project_files() -> void:
	var asset_files: Array[String] = []
	_collect_files_recursive("res://assets", asset_files, false)

	var project_files: Array[String] = []
	_collect_files_recursive("res://", project_files, true)
	var corpus: String = FileAccess.get_file_as_string("res://project.godot") + "\n"
	for pf: String in project_files:
		if pf.ends_with(".gd") or pf.ends_with(".tscn") or pf.ends_with(".tres") or pf.ends_with(".cfg") or pf.ends_with(".gdshader"):
			corpus += FileAccess.get_file_as_string(pf) + "\n"

	var danang_checked: int = 0
	for af: String in asset_files:
		if af.ends_with(".import"):
			continue
		if _is_danang_asset_path(af):
			danang_checked += 1
			assert_true(corpus.contains(af), "Da Nang asset must be referenced in non-test project files: %s" % af)
	assert_gt(danang_checked, 0, "Expected Da Nang assets to audit")