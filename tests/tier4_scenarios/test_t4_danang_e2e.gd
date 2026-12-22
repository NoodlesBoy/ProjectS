extends TestBase

## Tier 4 End-to-End Scenarios — Da Nang Expansion (S3–S5 & Cầu Rồng Đà Nẵng) (7 tests)

const S3_SCENE: String = "res://missions/s3_danang_beach.tscn"
const S4_SCENE: String = "res://missions/s4_son_tra_coast.tscn"
const S5_SCENE: String = "res://missions/s5_dragon_bridge.tscn"

const R2_LINE_1_NEO: String = "Người cũng mạnh đấy ! Đúng là thời thế loạn lạc, kẻ mạnh như vậy mà phải đi ăn trộm, ăn cắp để kiếm ăn."
const R2_LINE_2_SAM: String = "Ta nhắc lại lần nữa, ta không phải kẻ trộm, những đồ này là ta nhặt được và Kiên Cún Con đồng ý cho ta."
const R2_LINE_3_NEO: String = "Ồ...Hoá ra ngươi là người quen của Kiên Cún Con, anh em 1 nhà cả. Ta nóng vội rồi, cậu đi qua đi"


func _find_s_beam_weapon(sam: Node) -> Node:
	if sam == null:
		return null
	var prop: Variant = sam.get("s_beam_weapon")
	if prop is Node:
		return prop as Node
	var by_name: Node = sam.get_node_or_null("SBeamWeapon")
	if by_name != null:
		return by_name
	var crowbar_var: Variant = sam.get("crowbar_weapon")
	for child: Node in sam.get_children():
		if child == crowbar_var:
			continue
		var sc: Variant = child.get_script()
		if sc is Script and (sc as Script).resource_path.to_lower().contains("s_beam"):
			return child
		var nm: String = child.name.to_lower()
		if nm.contains("sbeam") or nm.contains("s_beam"):
			return child
	return null


func _disable_crowbar(sam: Node) -> void:
	var cw: Variant = sam.get("crowbar_weapon")
	if cw is Node:
		(cw as Node).set("attacks_enabled", false)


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


func _find_stage_pickup(mission: Node, fragment: String) -> Node2D:
	if mission == null:
		return null
	var found: Node = find_node_by_scene_fragment(mission, fragment)
	if found is Node2D:
		return found as Node2D
	var pickups_root: Node = mission.get("pickups_root") as Node
	if pickups_root != null:
		for child: Node in pickups_root.get_children():
			if child is Node2D and child.has_signal("collected"):
				var sp: String = child.scene_file_path
				if not sp.contains("xp_gem") and not sp.contains("health_pickup"):
					return child as Node2D
	return null


func _ensure_stage_pickup(mission: Node, fragment: String) -> Node2D:
	var p: Node2D = _find_stage_pickup(mission, fragment)
	if p != null:
		return p
	var rs: Variant = mission.get("run_state")
	var md: Variant = mission.get("mission_data")
	if rs is RunState:
		var spawn_t: float = float(md.get("antenna_spawn_time")) if md != null else 35.0
		(rs as RunState).elapsed_time = maxf((rs as RunState).elapsed_time, spawn_t + 1.0)
		(rs as RunState).kills = maxi((rs as RunState).kills, 40)
		await step_physics_frames(4)
		await _clear_active_modals_for_combat(mission)
		p = _find_stage_pickup(mission, fragment)
	return p


func _find_dragon_boss(mission: Node) -> Node:
	if mission == null:
		return null
	var direct: Variant = mission.get("_dragon_boss")
	if direct is Node and is_instance_valid(direct):
		return direct as Node
	var by_frag: Node = find_node_by_scene_fragment(mission, "dragon_bridge_boss")
	if by_frag != null:
		return by_frag
	var enemies_root: Node = mission.get("enemies_root") as Node
	if enemies_root != null:
		for child: Node in enemies_root.get_children():
			if is_instance_valid(child) and child.has_signal("defeated") and child.has_method("is_alive"):
				return child
	return null


func _ensure_dragon_boss(mission: Node) -> Node:
	var boss: Node = _find_dragon_boss(mission)
	if boss != null:
		return boss
	var rs: Variant = mission.get("run_state")
	var md: Variant = mission.get("mission_data")
	if rs is RunState:
		var dur: float = float(md.get("duration_sec")) if md != null else 105.0
		(rs as RunState).elapsed_time = maxf((rs as RunState).elapsed_time, dur + 1.0)
		await step_physics_frames(4)
		await _clear_active_modals_for_combat(mission)
		await step_physics_frames(2)
		boss = _find_dragon_boss(mission)
	return boss


func _complete_combat_stage(mission: Node, mission_id: String) -> void:
	var rs: Variant = mission.get("run_state")
	var md: Variant = mission.get("mission_data")
	if rs is RunState:
		var dur: float = float(md.get("duration_sec")) if md != null else 105.0
		(rs as RunState).elapsed_time = maxf((rs as RunState).elapsed_time, dur + 1.0)
	await step_physics_frames(6)
	await _clear_active_modals_for_combat(mission)

	for _attempt: int in range(10):
		if CampaignProgress.is_mission_completed(mission_id):
			break
		var boss: Node = _find_dragon_boss(mission)
		if boss != null and is_instance_valid(boss) and boss.has_method("take_damage"):
			boss.call("take_damage", 999999.0, Vector2.ZERO)
		var enemies_root: Node = mission.get("enemies_root") as Node
		if enemies_root != null:
			for child: Node in enemies_root.get_children():
				if is_instance_valid(child) and child.has_method("take_damage") and child.has_method("is_alive"):
					if bool(child.call("is_alive")):
						child.call("take_damage", 999999.0, Vector2.ZERO)
		await step_physics_frames(4)
		await _clear_active_modals_for_combat(mission)


func _collect_texture_paths_in_tree(node: Node, out_paths: Array[String]) -> void:
	if node == null:
		return
	if node is Sprite2D:
		var spr: Sprite2D = node as Sprite2D
		if spr.texture != null and not spr.texture.resource_path.is_empty():
			out_paths.append(spr.texture.resource_path)
	elif node is TextureRect:
		var tr: TextureRect = node as TextureRect
		if tr.texture != null and not tr.texture.resource_path.is_empty():
			out_paths.append(tr.texture.resource_path)
	elif node is TileMapLayer:
		var tml: TileMapLayer = node as TileMapLayer
		if tml.tile_set != null:
			for i: int in range(tml.tile_set.get_source_count()):
				var sid: int = tml.tile_set.get_source_id(i)
				var src: TileSetSource = tml.tile_set.get_source(sid)
				if src is TileSetAtlasSource:
					var atlas: TileSetAtlasSource = src as TileSetAtlasSource
					if atlas.texture != null and not atlas.texture.resource_path.is_empty():
						out_paths.append(atlas.texture.resource_path)
	for child: Node in node.get_children():
		_collect_texture_paths_in_tree(child, out_paths)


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


# ==============================================================================
# Scenario 1: Fresh S3 Mỹ Khê Playthrough -> S-Beam Unlock & Combat -> Unlocks S4
# ==============================================================================

func test_t4_dn_01_s3_my_khe_fresh_playthrough_unlocks_s_beam_and_s4() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "s1_galaxy_s1_super_amoled")
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "s2_slim_greaves")
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	assert_true(CampaignProgress.is_mission_unlocked("s3"))
	assert_false(CampaignProgress.has_permanent_upgrade("perm_s3_s_beam"))

	SceneRouter.start_mission("s3")
	await step_process_frames(3)
	SceneRouter.selected_mission_id = "s1"

	var s3: Node = get_tree().current_scene
	assert_not_null(s3, "SceneRouter.start_mission('s3') must load S3")
	if s3 == null:
		return
	assert_eq(s3.scene_file_path, S3_SCENE)
	assert_false(AudioManager.get_current_bgm_id().is_empty(), "S3 must start Da Nang combat BGM")

	# Advance KCC briefing/dialogue if present on S3 start or via KccNpc
	var kcc: Node2D = find_node_by_scene_fragment(s3, "kcc_npc") as Node2D
	if kcc != null and kcc.has_method("trigger_approach"):
		kcc.call("trigger_approach")
		await step_process_frames(2)
	await _clear_active_modals_for_combat(s3)

	var rs: RunState = s3.get("run_state") as RunState
	var sam: SamPlayer = s3.get("sam") as SamPlayer
	assert_not_null(rs)
	assert_not_null(sam)
	if rs == null or sam == null:
		return
	assert_false(rs.is_weapon_unlocked("weapon_s_beam"), "S-Beam must start locked before S3BeamPickup")

	# Let wave spawning produce Da Nang enemies
	var enemies_root: Node = s3.get("enemies_root") as Node
	for _tick: int in range(100):
		if enemies_root != null and enemies_root.get_child_count() > 0:
			break
		await step_physics_frames(2)
	assert_not_null(enemies_root)
	if enemies_root != null:
		assert_gt(enemies_root.get_child_count(), 0, "S3 waves must spawn Da Nang enemies")

	# Spawn & collect S3BeamPickup (perm_s3_s_beam / Gươm S-Beam)
	var pickup: Node2D = await _ensure_stage_pickup(s3, "s3_beam_pickup")
	assert_not_null(pickup, "S3 must spawn S3BeamPickup")
	if pickup == null:
		return
	pickup.global_position = sam.global_position
	await step_physics_frames(4)
	await _clear_active_modals_for_combat(s3)

	assert_true(CampaignProgress.has_permanent_upgrade("perm_s3_s_beam"), "Collecting S3BeamPickup must unlock perm_s3_s_beam")
	assert_true(rs.is_weapon_unlocked("weapon_s_beam"), "Gươm S-Beam must activate immediately mid-run")

	# Verify SBeamWeapon damages/kills an enemy mid-run without Crowbar interference
	var s_beam: Node = _find_s_beam_weapon(sam)
	assert_not_null(s_beam, "SamPlayer must expose active SBeamWeapon")
	if s_beam == null:
		return
	assert_true(bool(s_beam.get("attacks_enabled")), "SBeamWeapon must enable attacks once perm_s3_s_beam is claimed")
	_disable_crowbar(sam)

	var target_enemy: EnemyBase = load("res://actors/enemies/enemy_base.tscn").instantiate() as EnemyBase
	enemies_root.add_child(target_enemy)
	target_enemy.global_position = sam.global_position + Vector2(68.0, 0.0)
	var crab_data: EnemyData = CampaignCatalog.get_enemy("enemy_danang_crab")
	assert_not_null(crab_data)
	if crab_data == null:
		return
	target_enemy.setup(crab_data, sam)
	var dmg_before: float = rs.damage_dealt
	var enemy_hp_before: float = target_enemy.hp
	s_beam.set("_cooldown_timer", 0.01)
	await step_physics_frames(60)
	assert_true(not is_instance_valid(target_enemy) or not target_enemy.is_alive() or target_enemy.hp < enemy_hp_before, "SBeamWeapon must damage/kill Da Nang enemy mid-run")
	assert_gt(rs.damage_dealt, dmg_before)

	# Complete S3 victory -> ResultScreen & S4 unlocked
	await _complete_combat_stage(s3, "s3")
	assert_true(CampaignProgress.is_mission_completed("s3"))
	assert_true(CampaignProgress.is_mission_unlocked("s4"), "Completing S3 must unlock S4")
	var res: CanvasLayer = s3.get("_result_screen") as CanvasLayer
	assert_not_null(res)
	if res != null:
		assert_true(res.visible, "ResultScreen must display on S3 victory")

# ==============================================================================
# Scenario 2: S4 Sơn Trà Playthrough -> Gorilla Helmet Refresh -> Unlocks S5
# ==============================================================================

func test_t4_dn_02_s4_son_tra_playthrough_helmet_refresh_and_s5_unlock() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "s1_galaxy_s1_super_amoled")
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "s2_slim_greaves")
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "s3_beam_pickup")
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	CampaignProgress.complete_mission("s3")
	assert_true(CampaignProgress.is_mission_unlocked("s4"))

	SceneRouter.start_mission("s4")
	await step_process_frames(3)
	SceneRouter.selected_mission_id = "s1"

	var s4: Node = get_tree().current_scene
	assert_not_null(s4, "SceneRouter.start_mission('s4') must load S4")
	if s4 == null:
		return
	assert_eq(s4.scene_file_path, S4_SCENE)
	await _clear_active_modals_for_combat(s4)

	var rs: RunState = s4.get("run_state") as RunState
	var sam: SamPlayer = s4.get("sam") as SamPlayer
	assert_not_null(rs)
	assert_not_null(sam)
	if rs == null or sam == null:
		return

	# Gươm S-Beam must be active from mission start in S4
	assert_true(rs.is_weapon_unlocked("weapon_s_beam"))
	var s_beam: Node = _find_s_beam_weapon(sam)
	assert_not_null(s_beam)
	if s_beam != null:
		assert_true(bool(s_beam.get("attacks_enabled")), "SBeamWeapon must start active in S4")

	# Verify Da Nang waves spawn enemies in S4
	var enemies_root: Node = s4.get("enemies_root") as Node
	for _tick: int in range(100):
		if enemies_root != null and enemies_root.get_child_count() > 0:
			break
		await step_physics_frames(2)
	if enemies_root != null:
		assert_gt(enemies_root.get_child_count(), 0, "S4 waves must spawn Da Nang enemies")

	var stats_before: Dictionary = rs.get_computed_stats()
	var armor_before: float = float(stats_before["armor"])
	var max_hp_before: float = float(stats_before["max_hp"])

	# Collect S4GorillaHelmet (perm_s4_gorilla_glass / Mũ bảo hiểm full-face)
	var helmet: Node2D = await _ensure_stage_pickup(s4, "s4_gorilla_helmet")
	assert_not_null(helmet, "S4 must spawn S4GorillaHelmet")
	if helmet == null:
		return
	helmet.global_position = sam.global_position
	await step_physics_frames(4)
	await _clear_active_modals_for_combat(s4)

	assert_true(CampaignProgress.has_permanent_upgrade("perm_s4_gorilla_glass"))
	var stats_after: Dictionary = rs.get_computed_stats()
	assert_gte(float(stats_after["armor"]), armor_before + 1.0, "S4 helmet must immediately add +1 armor")
	assert_gte(float(stats_after["max_hp"]), max_hp_before + 15.0, "S4 helmet must immediately add +15 max_hp")

	await _complete_combat_stage(s4, "s4")
	assert_true(CampaignProgress.is_mission_completed("s4"))
	assert_true(CampaignProgress.is_mission_unlocked("s5"), "Completing S4 must unlock S5")
	var res: CanvasLayer = s4.get("_result_screen") as CanvasLayer
	assert_not_null(res)
	if res != null:
		assert_true(res.visible)


# ==============================================================================
# Scenario 3: S5 Cầu Rồng Đà Nẵng -> IP67 Armor -> DragonBridgeBoss -> Unlocks S6
# ==============================================================================

func test_t4_dn_03_s5_dragon_bridge_landmarks_ip67_boss_defeat_unlocks_s6() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "s1_galaxy_s1_super_amoled")
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "s2_slim_greaves")
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "s3_beam_pickup")
	CampaignProgress.claim_permanent_upgrade("perm_s4_gorilla_glass", "s4_gorilla_helmet")
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	CampaignProgress.complete_mission("s3")
	CampaignProgress.complete_mission("s4")

	SceneRouter.start_mission("s5")
	await step_process_frames(3)
	SceneRouter.selected_mission_id = "s1"

	var s5: Node = get_tree().current_scene
	assert_not_null(s5, "SceneRouter.start_mission('s5') must load S5")
	if s5 == null:
		return
	assert_eq(s5.scene_file_path, S5_SCENE)
	assert_false(AudioManager.get_current_bgm_id().is_empty(), "S5 must play Da Nang BGM")

	# Verify Cầu Rồng Đà Nẵng visual landmarks (bridge deck, Han River, Dragon Arch & Head)
	var tex_paths: Array[String] = []
	_collect_texture_paths_in_tree(s5, tex_paths)
	var joined: String = "\n".join(tex_paths)
	assert_true(joined.contains("dn_bridge_floor_tile"), "S5 must display Cầu Rồng bridge deck")
	assert_true(joined.contains("dn_han_river_tile"), "S5 must display Han River border")
	assert_true(joined.contains("dn_dragon_arch_prop") or joined.contains("dn_dragon_head_prop"), "S5 must display Dragon Arch/Head landmarks")

	await _clear_active_modals_for_combat(s5)
	var rs: RunState = s5.get("run_state") as RunState
	var sam: SamPlayer = s5.get("sam") as SamPlayer
	assert_not_null(rs)
	assert_not_null(sam)
	if rs == null or sam == null:
		return

	# Collect S5Ip67Armor (perm_s5_ip67 / Giáp thân)
	var armor_pickup: Node2D = await _ensure_stage_pickup(s5, "s5_ip67_armor")
	assert_not_null(armor_pickup, "S5 must spawn S5Ip67Armor")
	if armor_pickup == null:
		return
	armor_pickup.global_position = sam.global_position
	await step_physics_frames(4)
	await _clear_active_modals_for_combat(s5)

	assert_true(CampaignProgress.has_permanent_upgrade("perm_s5_ip67"))
	var stats_s5: Dictionary = rs.get_computed_stats()
	assert_gte(float(stats_s5["armor"]), 2.0)
	assert_gte(float(stats_s5["max_hp"]), 135.0)

	# Spawn DragonBridgeBoss and verify telegraphed actions + combat + defeat
	var boss: Node = await _ensure_dragon_boss(s5)
	assert_not_null(boss, "S5 must spawn DragonBridgeBoss")
	if boss == null:
		return
	watch_signals(boss)
	assert_true(bool(boss.call("is_alive")))

	# Let DragonBridgeBoss run physics ticks to cycle telegraphed attacks
	await step_physics_frames(90)
	assert_true(is_instance_valid(boss) and bool(boss.call("is_alive")))

	boss.call("take_damage", 50.0, Vector2.ZERO)
	assert_signal_emitted(boss, "hp_changed")
	assert_true(bool(boss.call("is_alive")))

	boss.call("take_damage", 999999.0, Vector2.ZERO)
	assert_signal_emitted(boss, "defeated")
	await step_process_frames(4)
	assert_true(get_tree().get_nodes_in_group("combat_hazards").is_empty(), "S5 boss defeat must clear combat_hazards")
	assert_true(get_tree().get_nodes_in_group("enemy_projectiles").is_empty(), "S5 boss defeat must clear enemy_projectiles")

	await _clear_active_modals_for_combat(s5)
	assert_true(CampaignProgress.is_mission_completed("s5"))
	assert_true(CampaignProgress.is_mission_unlocked("s6"), "Defeating DragonBridgeBoss in S5 must unlock S6")
	var res: CanvasLayer = s5.get("_result_screen") as CanvasLayer
	assert_not_null(res)
	if res != null:
		assert_true(res.visible)


# ==============================================================================
# Scenario 4: Full Campaign Progression S2 -> S3 -> S4 -> S5 -> S6 + Persistence
# ==============================================================================

func test_t4_dn_04_full_campaign_progression_s2_to_s6_save_persistence() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "s1_galaxy_s1_super_amoled")
	CampaignProgress.complete_mission("s1")

	var steps: Array[Array] = [
		["s2", "s3", "perm_s2_slim_design", "s2_slim_greaves", 2],
		["s3", "s4", "perm_s3_s_beam", "s3_beam_pickup", 3],
		["s4", "s5", "perm_s4_gorilla_glass", "s4_gorilla_helmet", 4],
		["s5", "s6", "perm_s5_ip67", "s5_ip67_armor", 5]
	]

	for step: Array in steps:
		var cur_stage: String = str(step[0])
		var next_stage: String = str(step[1])
		var perm_id: String = str(step[2])
		var evt_id: String = str(step[3])
		var next_card_idx: int = int(step[4])

		assert_true(CampaignProgress.claim_permanent_upgrade(perm_id, evt_id))
		var returned_next: String = CampaignProgress.complete_mission(cur_stage)
		assert_eq(returned_next, next_stage)

		# Simulate full restart from disk
		CampaignProgress.unlocked_missions = ["s1"]
		CampaignProgress.completed_missions = []
		CampaignProgress.claimed_rewards = []
		CampaignProgress.unlocked_permanent_upgrades = []
		CampaignProgress.load_from_disk()

		var raw_save: Dictionary = SaveManager.load_save()
		assert_eq(int(raw_save.get("save_version", 0)), SaveManager.SAVE_VERSION)
		assert_true(CampaignProgress.is_mission_completed(cur_stage))
		assert_true(CampaignProgress.is_mission_unlocked(next_stage))
		assert_true(CampaignProgress.has_permanent_upgrade(perm_id))

		var ms: Control = mount_scene("res://ui/menus/mission_select.tscn") as Control
		assert_not_null(ms)
		if ms == null:
			return
		await step_process_frames(2)
		var grid: GridContainer = ms.get_node_or_null("%MissionGrid") as GridContainer
		assert_not_null(grid)
		if grid == null:
			return
		assert_gt(grid.get_child_count(), next_card_idx)
		if grid.get_child_count() <= next_card_idx:
			return
		var next_card: Node = grid.get_child(next_card_idx)
		assert_not_null(next_card)
		if next_card == null:
			return
		var card_text: String = UiInspector.find_all_text(next_card)
		assert_true(card_text.contains("[Đã mở khóa]"), "Card %s must show unlocked status after %s" % [next_stage, cur_stage])
		assert_true(CampaignCatalog.get_generation(next_stage).is_playable_in_build, "Generation %s must be playable in build" % next_stage)
		var btns: Array[BaseButton] = UiInspector.collect_buttons(next_card)
		assert_false(btns.is_empty())
		for b: BaseButton in btns:
			assert_false(b.disabled, "Unlocked card %s button must be enabled" % next_stage)

		ms.queue_free()
		_mounted_nodes.erase(ms)
		await step_process_frames(2)


# ==============================================================================
# Scenario 5: S3–S5 Replay Idempotence & Non-Compounding Stats
# ==============================================================================

func test_t4_dn_05_s3_to_s5_replay_idempotence_and_no_stat_compounding() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "s1_galaxy_s1_super_amoled")
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "s2_slim_greaves")
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "s3_beam_pickup")
	CampaignProgress.claim_permanent_upgrade("perm_s4_gorilla_glass", "s4_gorilla_helmet")
	CampaignProgress.claim_permanent_upgrade("perm_s5_ip67", "s5_ip67_armor")
	for mid: String in ["s1", "s2", "s3", "s4", "s5"]:
		CampaignProgress.complete_mission(mid)

	var rewards_before: int = CampaignProgress.claimed_rewards.size()
	var perms_before: int = CampaignProgress.unlocked_permanent_upgrades.size()

	var stage_configs: Array[Array] = [
		[S3_SCENE, "s3", "s3_beam_pickup"],
		[S4_SCENE, "s4", "s4_gorilla_helmet"],
		[S5_SCENE, "s5", "s5_ip67_armor"]
	]
	for cfg: Array in stage_configs:
		var scene_path: String = str(cfg[0])
		var mid: String = str(cfg[1])
		var pickup_frag: String = str(cfg[2])

		var stage: Node = mount_scene(scene_path)
		assert_not_null(stage)
		if stage == null:
			return
		await step_physics_frames(3)
		await _clear_active_modals_for_combat(stage)

		var rs: RunState = stage.get("run_state") as RunState
		assert_true(rs.is_weapon_unlocked("weapon_s_beam"))
		var stats: Dictionary = rs.get_computed_stats()
		assert_almost_eq(float(stats["move_speed"]), 185.0 * 1.12, 0.1)
		assert_almost_eq(float(stats["armor"]), 2.0, 0.01)
		assert_almost_eq(float(stats["max_hp"]), 235.0, 0.01)

		var p: Node2D = await _ensure_stage_pickup(stage, pickup_frag)
		if p != null and is_instance_valid(p):
			var sam_node: Node2D = stage.get("sam") as Node2D
			if sam_node != null:
				p.global_position = sam_node.global_position
				await step_physics_frames(4)
				await _clear_active_modals_for_combat(stage)

		await _complete_combat_stage(stage, mid)
		get_tree().paused = false
		stage.queue_free()
		_mounted_nodes.erase(stage)
		await step_process_frames(2)

	# Reload from disk and verify exact idempotence
	CampaignProgress.unlocked_permanent_upgrades = []
	CampaignProgress.claimed_rewards = []
	CampaignProgress.load_from_disk()
	assert_eq(CampaignProgress.claimed_rewards.size(), rewards_before)
	assert_eq(CampaignProgress.unlocked_permanent_upgrades.size(), perms_before)
	for mid: String in ["s3", "s4", "s5"]:
		assert_eq(CampaignProgress.completed_missions.count(mid), 1)
	var final_stats: Dictionary = StatCalculator.compute({}, CampaignProgress.get_permanent_stat_modifiers(), {})
	assert_almost_eq(float(final_stats["move_speed"]), 185.0 * 1.12, 0.1)
	assert_almost_eq(float(final_stats["armor"]), 2.0, 0.01)
	assert_almost_eq(float(final_stats["max_hp"]), 235.0, 0.01)


# ==============================================================================
# Scenario 6: Canon 18-Gen & S1–S2 Preservation Regression
# ==============================================================================

func test_t4_dn_06_canon_18_gen_and_s1_s2_preservation() -> void:
	var cat_errors: Array[String] = CampaignCatalog.validate_catalog()
	assert_true(cat_errors.is_empty(), "Catalog validation failed: %s" % str(cat_errors))
	var gens: Array[GenerationData] = CampaignCatalog.get_generations()
	assert_eq(gens.size(), 18)
	var expected_seq: Array[String] = ["s1", "s2", "s3", "s4", "s5", "s6", "s7", "s8", "s9", "s10", "s20", "s21", "s22", "s23", "s24", "s25", "s26", "s27"]
	for i: int in range(18):
		assert_eq(gens[i].id, expected_seq[i])
	for f_num: int in range(11, 20):
		assert_null(CampaignCatalog.get_generation("s%d" % f_num))

	# Verify S1 Awakening Prologue -> Galaxy S1 -> Crowbar -> AMOLED color reveal
	var s1: S1RdCenterMission = mount_scene("res://missions/s1_rd_center.tscn") as S1RdCenterMission
	assert_not_null(s1)
	if s1 == null:
		return
	await step_process_frames(2)
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(2)
	var kcc: Node2D = find_node_by_scene_fragment(s1, "kcc_npc") as Node2D
	assert_not_null(kcc)
	if kcc != null:
		kcc.call("trigger_approach")
		await step_process_frames(2)
		await advance_neo_dialogue_with_confirm(s1.get("_dialogue_box") as CanvasLayer)
	var gs1: Node2D = s1.get("_galaxy_s1_node") as Node2D
	assert_not_null(gs1)
	if gs1 != null:
		gs1.global_position = s1.sam.global_position
		await step_physics_frames(4)
		dismiss_item_showcase_if_active(s1)
		await step_process_frames(2)
		await advance_neo_dialogue_with_confirm(s1.get("_dialogue_box") as CanvasLayer)
	assert_true(CampaignProgress.is_color_world_unlocked())
	var cb: Node2D = s1.get("_crowbar_node") as Node2D
	assert_not_null(cb)
	if cb != null:
		cb.global_position = s1.sam.global_position
		await step_physics_frames(4)
		dismiss_item_showcase_if_active(s1)
		await step_process_frames(2)
	assert_true(s1.sam.is_attacks_enabled())
	CampaignProgress.complete_mission("s1")
	s1.queue_free()
	_mounted_nodes.erase(s1)
	await step_process_frames(2)

	# Verify S2 Greaves (207 px/s), Neo non-lethal pacification + verbatim 3 lines + ExitHallGate
	var s2: Node = mount_scene("res://missions/s2_rd_center.tscn")
	assert_not_null(s2)
	if s2 == null:
		return
	await step_physics_frames(2)
	assert_true(await collect_s2_greaves_in_mission(s2))
	assert_eq(int(roundf(float((s2.get("run_state") as RunState).get_computed_stats()["move_speed"]))), 207)

	var neo: Node = await ensure_s2_boss_neo(s2)
	var gate: Node = find_node_with_method(s2, "is_unlocked")
	assert_not_null(neo)
	assert_not_null(gate)
	if neo == null or gate == null:
		return
	neo.call("take_damage", 999999.0, Vector2.ZERO)
	await step_process_frames(2)
	assert_true(is_instance_valid(neo) and not neo.is_queued_for_deletion())
	assert_false(bool(neo.call("is_hostile")))

	var dlg_box: CanvasLayer = s2.get("_dialogue_box") as CanvasLayer
	assert_true(dlg_box.visible)
	var txt_lbl: Label = dlg_box.get_node("%DialogueText") as Label
	assert_eq(txt_lbl.text, R2_LINE_1_NEO)
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(1)
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(2)
	assert_eq(txt_lbl.text, R2_LINE_2_SAM)
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(1)
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(2)
	assert_eq(txt_lbl.text, R2_LINE_3_NEO)
	await advance_neo_dialogue_with_confirm(dlg_box)

	assert_true(bool(gate.call("is_unlocked")))
	(s2.get("sam") as Node2D).global_position = (gate as Node2D).global_position
	await step_physics_frames(4)
	assert_true(CampaignProgress.is_mission_completed("s2"))


# ==============================================================================
# Scenario 7: Da Nang Vietnamese UI, Asset Hygiene & Zero .exe Audit
# ==============================================================================

func test_t4_dn_07_danang_vietnamese_ui_assets_hygiene_and_no_exe() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "s2_slim_greaves")
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "s3_beam_pickup")
	CampaignProgress.claim_permanent_upgrade("perm_s4_gorilla_glass", "s4_gorilla_helmet")
	CampaignProgress.claim_permanent_upgrade("perm_s5_ip67", "s5_ip67_armor")
	for mid: String in ["s1", "s2", "s3", "s4", "s5"]:
		CampaignProgress.complete_mission(mid)

	# 1. MissionSelect & SamProfile Vietnamese diacritics + zero unwired/zero-size controls
	for menu_path: String in ["res://ui/menus/mission_select.tscn", "res://ui/menus/sam_profile.tscn"]:
		var ui: Control = mount_scene(menu_path) as Control
		assert_not_null(ui)
		if ui == null:
			continue
		await step_process_frames(2)
		var txt: String = UiInspector.find_all_text(ui)
		assert_true(UiInspector.has_vietnamese_diacritics(txt), "Missing Vietnamese diacritics in %s" % menu_path)
		assert_true(UiInspector.find_unwired_buttons(ui).is_empty(), "Unwired button in %s" % menu_path)
		assert_true(UiInspector.find_zero_size_visible_controls(ui).is_empty(), "Zero-size control in %s" % menu_path)
		if menu_path.ends_with("mission_select.tscn"):
			assert_true(txt.contains("Bãi biển / Đà Nẵng"))
			assert_false(txt.contains("S11") or txt.contains("S19"))
		else:
			assert_true(txt.contains("207 px/s"))
		ui.queue_free()
		_mounted_nodes.erase(ui)
		await step_process_frames(2)

	# 2. S3–S5 HUD & ResultScreen UI check
	for scene_path: String in [S3_SCENE, S4_SCENE, S5_SCENE]:
		var stage: Node = mount_scene(scene_path)
		assert_not_null(stage)
		if stage == null:
			continue
		await step_process_frames(3)
		await _clear_active_modals_for_combat(stage)
		var hud: CanvasLayer = stage.get("_hud") as CanvasLayer
		assert_not_null(hud)
		if hud != null and hud.visible:
			assert_true(UiInspector.has_vietnamese_diacritics(UiInspector.find_all_text(hud)))
			assert_true(UiInspector.find_unwired_buttons(hud).is_empty())
			assert_true(UiInspector.find_zero_size_visible_controls(hud).is_empty())
		var sam_node: SamPlayer = stage.get("sam") as SamPlayer
		if sam_node != null:
			sam_node.take_damage(9999.0)
			await step_process_frames(3)
		var res: CanvasLayer = stage.get("_result_screen") as CanvasLayer
		assert_not_null(res)
		if res != null and res.visible:
			assert_true(UiInspector.has_vietnamese_diacritics(UiInspector.find_all_text(res)))
			assert_true(UiInspector.find_unwired_buttons(res).is_empty())
			assert_true(UiInspector.find_zero_size_visible_controls(res).is_empty())
		get_tree().paused = false
		stage.queue_free()
		_mounted_nodes.erase(stage)
		await step_process_frames(2)

	# 3. Full assets/ hygiene check (every file has .import & non-test reference, zero orphan .import)
	var asset_files: Array[String] = []
	_collect_files_recursive("res://assets", asset_files, [])
	var project_files: Array[String] = []
	_collect_files_recursive("res://", project_files, ["addons", "builds", "tests"])
	var corpus: String = FileAccess.get_file_as_string("res://project.godot") + "\n"
	for pf: String in project_files:
		if pf.ends_with(".gd") or pf.ends_with(".tscn") or pf.ends_with(".tres") or pf.ends_with(".cfg") or pf.ends_with(".gdshader"):
			corpus += FileAccess.get_file_as_string(pf) + "\n"
	var legacy_dynamic_bgm: Array[String] = [
		"res://assets/audio/bgm_menu.wav",
		"res://assets/audio/bgm_combat_rd.wav",
		"res://assets/audio/bgm_boss_neo.wav"
	]
	for af: String in asset_files:
		if af.ends_with(".import"):
			var base_path: String = af.substr(0, af.length() - ".import".length())
			assert_true(FileAccess.file_exists(base_path), "Orphan .import: %s" % af)
			continue
		if af.ends_with("ASSET_MANIFEST.md") or af.ends_with("OFL-Inter-LICENSE.txt") or af.ends_with("Galmuri-LICENSE.txt"):
			continue
		assert_true(FileAccess.file_exists(af + ".import"), "Missing .import for: %s" % af)
		assert_true(corpus.contains(af) or legacy_dynamic_bgm.has(af), "Unreferenced asset: %s" % af)

	# 4. Zero .exe/.pck files in res:// root, code, tests, assets, missions
	var all_files: Array[String] = []
	_collect_files_recursive("res://", all_files, ["addons", "builds"])
	for f_path: String in all_files:
		assert_false(f_path.to_lower().ends_with(".exe"), "Forbidden .exe file in project: %s" % f_path)
