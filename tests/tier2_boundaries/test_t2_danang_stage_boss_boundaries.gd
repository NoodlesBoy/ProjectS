extends TestBase

## Tier 2 Boundary & Negative Tests — Da Nang Stages S3–S5 & Dragon Bridge Boss (16 tests)
## Covers Features F4 (5), F5 (5), F6 (6).

const S3_SCENE: String = "res://missions/s3_danang_beach.tscn"
const S4_SCENE: String = "res://missions/s4_son_tra_coast.tscn"
const S5_SCENE: String = "res://missions/s5_dragon_bridge.tscn"
const S3_PICKUP_SCENE: String = "res://world/s3_beam_pickup.tscn"
const S4_HELMET_SCENE: String = "res://world/s4_gorilla_helmet.tscn"
const S5_ARMOR_SCENE: String = "res://world/s5_ip67_armor.tscn"
const DRAGON_BOSS_SCENE: String = "res://actors/bosses/dragon_bridge_boss.tscn"
const DRAGON_WAVE_SCENE: String = "res://actors/bosses/dragon_fire_wave.tscn"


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


# ==============================================================================
# F4 Boundaries — Stage S3 (Bãi biển Mỹ Khê) & S3BeamPickup (5)
# ==============================================================================

func test_t2_f4_01_s3_beam_pickup_double_overlap_idempotent() -> void:
	var pickup: Area2D = mount_scene(S3_PICKUP_SCENE) as Area2D
	assert_not_null(pickup, "Missing S3BeamPickup scene")
	if pickup == null:
		return
	assert_true(pickup.has_signal("collected"), "S3BeamPickup must expose collected signal")

	var rs: RunState = RunState.new()
	rs.reset_for_mission("s3", 401)
	var sam: SamPlayer = mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	assert_not_null(sam)
	if sam == null:
		return
	sam.global_position = Vector2.ZERO
	sam.setup(rs, Vector2(1024.0, 960.0))

	var collected_count: Array[int] = [0]
	pickup.connect("collected", func() -> void: collected_count[0] += 1)
	pickup.global_position = sam.global_position
	await step_physics_frames(4)
	if is_instance_valid(pickup):
		pickup.global_position = sam.global_position + Vector2(200.0, 0.0)
		await step_physics_frames(2)
		if is_instance_valid(pickup):
			pickup.global_position = sam.global_position
			await step_physics_frames(4)
	assert_eq(collected_count[0], 1, "S3BeamPickup double overlap must emit collected exactly once")
	assert_true(CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "s3_beam_pickup"))
	assert_false(CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "s3_beam_pickup"))
	assert_eq(CampaignProgress.unlocked_permanent_upgrades.count("perm_s3_s_beam"), 1)


func test_t2_f4_02_s3_replay_when_s_beam_unlocked_no_relock_or_duplicate_reward() -> void:
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	CampaignProgress.complete_mission("s3")
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "s3_beam_pickup")
	var rewards_before: int = CampaignProgress.claimed_rewards.size()
	var perms_before: int = CampaignProgress.unlocked_permanent_upgrades.size()

	var s3: Node = mount_scene(S3_SCENE)
	assert_not_null(s3)
	if s3 == null:
		return
	await step_physics_frames(3)
	await _clear_active_modals_for_combat(s3)

	assert_true(CampaignProgress.has_permanent_upgrade("perm_s3_s_beam"))
	var rs: RunState = s3.get("run_state") as RunState
	assert_not_null(rs)
	if rs != null:
		assert_true(rs.is_weapon_unlocked("weapon_s_beam"), "Replaying S3 must keep Gươm S-Beam unlocked")

	var pickup: Node2D = await _ensure_stage_pickup(s3, "s3_beam_pickup")
	if pickup != null and is_instance_valid(pickup):
		var sam_node: Node2D = s3.get("sam") as Node2D
		if sam_node != null:
			pickup.global_position = sam_node.global_position
			await step_physics_frames(4)
			await _clear_active_modals_for_combat(s3)

	assert_true(CampaignProgress.has_permanent_upgrade("perm_s3_s_beam"), "S3 replay must never re-lock perm_s3_s_beam")
	assert_eq(CampaignProgress.claimed_rewards.size(), rewards_before)
	assert_eq(CampaignProgress.unlocked_permanent_upgrades.size(), perms_before)


func test_t2_f4_03_s3_sam_defeat_cleans_up_without_unlocking_s4() -> void:
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	var s3: Node = mount_scene(S3_SCENE)
	assert_not_null(s3)
	if s3 == null:
		return
	await step_physics_frames(3)
	await _clear_active_modals_for_combat(s3)

	var sam_node: SamPlayer = s3.get("sam") as SamPlayer
	assert_not_null(sam_node)
	if sam_node == null:
		return
	sam_node.take_damage(9999.0)
	await step_process_frames(3)

	assert_true(sam_node.is_dead)
	assert_eq(str(s3.get("_active_modal")), "result")
	var res: CanvasLayer = s3.get("_result_screen") as CanvasLayer
	assert_not_null(res)
	if res != null:
		assert_true(res.visible, "ResultScreen must open on S3 defeat")
	assert_false(CampaignProgress.is_mission_completed("s3"))
	assert_false(CampaignProgress.is_mission_unlocked("s4"), "S3 defeat must NOT unlock S4")


func test_t2_f4_04_s3_enemies_never_spawn_inside_visible_camera_rect() -> void:
	var s3: Node = mount_scene(S3_SCENE)
	assert_not_null(s3)
	if s3 == null:
		return
	await step_physics_frames(3)
	await _clear_active_modals_for_combat(s3)

	var sam_node: Node2D = s3.get("sam") as Node2D
	assert_not_null(sam_node)
	if sam_node == null:
		return
	var half_var: Variant = s3.get("_arena_playable_half")
	var half: Vector2 = half_var as Vector2 if half_var is Vector2 else Vector2(1024.0, 960.0)

	var test_positions: Array[Vector2] = [
		Vector2.ZERO,
		Vector2(half.x * 0.5, 0.0),
		Vector2(-half.x * 0.5, -half.y * 0.4),
		Vector2(half.x * 0.4, half.y * 0.4)
	]
	for sam_pos: Vector2 in test_positions:
		sam_node.global_position = sam_pos
		var vis_rect: Rect2 = s3.call("_get_visible_world_rect") as Rect2
		for _i: int in range(20):
			var sp: Vector2 = s3.call("_find_safe_spawn_position") as Vector2
			assert_false(vis_rect.has_point(sp), "S3 spawn %s must not be inside visible rect %s" % [str(sp), str(vis_rect)])
			assert_gte(sp.distance_to(sam_pos), MissionControllerBase.MIN_SPAWN_DIST_FROM_SAM)


func test_t2_f4_05_s3_dialogue_empty_and_rapid_confirm_no_combat_softlock() -> void:
	var s3: Node = mount_scene(S3_SCENE)
	assert_not_null(s3)
	if s3 == null:
		return
	await step_physics_frames(3)
	await _clear_active_modals_for_combat(s3)

	var dlg_box: CanvasLayer = s3.get("_dialogue_box") as CanvasLayer
	assert_not_null(dlg_box)
	if dlg_box == null:
		return
	var empty_lines: Array[Dictionary] = []
	dlg_box.call("start_dialogue", empty_lines, true)
	await step_process_frames(2)
	assert_false(dlg_box.visible)
	assert_false(get_tree().paused, "Empty DialogueBox must not leave S3 paused")

	# Rapid confirm during a dialogue must complete cleanly and resume combat timer
	var lines: Array[Dictionary] = [
		{"speaker": "Kiên Cún Con", "text": "Kiểm tra nhanh hội thoại S3 Mỹ Khê."}
	]
	dlg_box.call("start_dialogue", lines, true)
	await step_process_frames(1)
	for _tap: int in range(6):
		if not dlg_box.visible:
			break
		InputSim.tap_action_event(get_tree(), "confirm")
		await step_process_frames(1)
	assert_false(dlg_box.visible)
	assert_false(get_tree().paused)
	assert_eq(str(s3.get("_active_modal")), "")

	var rs: RunState = s3.get("run_state") as RunState
	var t0: float = rs.elapsed_time
	await step_physics_frames(6)
	assert_gt(rs.elapsed_time, t0, "S3 combat timer must continue advancing after dialogue confirm")

# ==============================================================================
# F5 Boundaries — Stage S4 (Bán đảo Sơn Trà) & S4GorillaHelmet (5)
# ==============================================================================

func test_t2_f5_01_s4_gorilla_helmet_double_collect_idempotent() -> void:
	var helmet: Area2D = mount_scene(S4_HELMET_SCENE) as Area2D
	assert_not_null(helmet, "Missing S4GorillaHelmet scene")
	if helmet == null:
		return
	assert_true(helmet.has_signal("collected"), "S4GorillaHelmet must expose collected signal")

	var rs: RunState = RunState.new()
	rs.reset_for_mission("s4", 501)
	var sam: SamPlayer = mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	assert_not_null(sam)
	if sam == null:
		return
	sam.global_position = Vector2.ZERO
	sam.setup(rs, Vector2(1024.0, 960.0))

	var collected_count: Array[int] = [0]
	helmet.connect("collected", func() -> void: collected_count[0] += 1)
	helmet.global_position = sam.global_position
	await step_physics_frames(4)
	if is_instance_valid(helmet):
		helmet.global_position = sam.global_position + Vector2(200.0, 0.0)
		await step_physics_frames(2)
		if is_instance_valid(helmet):
			helmet.global_position = sam.global_position
			await step_physics_frames(4)
	assert_eq(collected_count[0], 1, "S4GorillaHelmet double collect must emit collected once")

	assert_true(CampaignProgress.claim_permanent_upgrade("perm_s4_gorilla_glass", "s4_gorilla_helmet"))
	assert_false(CampaignProgress.claim_permanent_upgrade("perm_s4_gorilla_glass", "s4_gorilla_helmet"))
	var computed: Dictionary = StatCalculator.compute({}, CampaignProgress.get_permanent_stat_modifiers(), {})
	assert_almost_eq(float(computed["armor"]), 1.0, 0.01)
	assert_almost_eq(float(computed["max_hp"]), 215.0, 0.01)


func test_t2_f5_02_s4_sam_defeat_does_not_unlock_s5_or_grant_perm_s4() -> void:
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	CampaignProgress.complete_mission("s3")
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "s3_beam_pickup")

	var s4: Node = mount_scene(S4_SCENE)
	assert_not_null(s4)
	if s4 == null:
		return
	await step_physics_frames(3)
	await _clear_active_modals_for_combat(s4)

	var sam_node: SamPlayer = s4.get("sam") as SamPlayer
	assert_not_null(sam_node)
	if sam_node == null:
		return
	sam_node.take_damage(9999.0)
	await step_process_frames(3)

	assert_false(CampaignProgress.has_permanent_upgrade("perm_s4_gorilla_glass"))
	assert_false(CampaignProgress.is_mission_completed("s4"))
	assert_false(CampaignProgress.is_mission_unlocked("s5"))
	var res: CanvasLayer = s4.get("_result_screen") as CanvasLayer
	assert_not_null(res)
	if res != null:
		assert_true(res.visible)


func test_t2_f5_03_s4_arena_wall_containment_keeps_sam_inside_edges_and_corners() -> void:
	var s4: Node = mount_scene(S4_SCENE)
	assert_not_null(s4)
	if s4 == null:
		return
	await step_physics_frames(3)
	await _clear_active_modals_for_combat(s4)

	var sam_node: SamPlayer = s4.get("sam") as SamPlayer
	assert_not_null(sam_node)
	if sam_node == null:
		return
	var half_var: Variant = s4.get("_arena_playable_half")
	var half: Vector2 = half_var as Vector2 if half_var is Vector2 else Vector2(1024.0, 960.0)

	sam_node.global_position = Vector2(-half.x + 18.0, -half.y + 18.0)
	InputSim.press_action("move_left")
	InputSim.press_action("move_up")
	await step_physics_frames(15)
	InputSim.release_all(get_tree())
	assert_gte(sam_node.global_position.x, -half.x - 2.0)
	assert_gte(sam_node.global_position.y, -half.y - 2.0)
	assert_false(is_nan(sam_node.velocity.x))

	sam_node.global_position = Vector2(half.x - 18.0, half.y - 18.0)
	InputSim.press_action("move_right")
	InputSim.press_action("move_down")
	await step_physics_frames(15)
	InputSim.release_all(get_tree())
	assert_lte(sam_node.global_position.x, half.x + 2.0)
	assert_lte(sam_node.global_position.y, half.y + 2.0)
	assert_false(is_nan(sam_node.velocity.y))


func test_t2_f5_04_s4_replay_with_perm_s4_claimed_does_not_compound_hp_or_armor() -> void:
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	CampaignProgress.complete_mission("s3")
	CampaignProgress.complete_mission("s4")
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "s3_beam_pickup")
	CampaignProgress.claim_permanent_upgrade("perm_s4_gorilla_glass", "s4_gorilla_helmet")

	var s4_first: Node = mount_scene(S4_SCENE)
	assert_not_null(s4_first)
	if s4_first == null:
		return
	await step_physics_frames(3)
	await _clear_active_modals_for_combat(s4_first)

	var rs1: RunState = s4_first.get("run_state") as RunState
	assert_not_null(rs1)
	if rs1 == null:
		return
	var stats1: Dictionary = rs1.get_computed_stats()
	assert_almost_eq(float(stats1["armor"]), 1.0, 0.01)
	assert_almost_eq(float(stats1["max_hp"]), 215.0, 0.01)

	var helmet: Node2D = await _ensure_stage_pickup(s4_first, "s4_gorilla_helmet")
	if helmet != null and is_instance_valid(helmet):
		var sam1: Node2D = s4_first.get("sam") as Node2D
		if sam1 != null:
			helmet.global_position = sam1.global_position
			await step_physics_frames(4)
			await _clear_active_modals_for_combat(s4_first)

	s4_first.queue_free()
	_mounted_nodes.erase(s4_first)
	await step_process_frames(2)

	var s4_replay: Node = mount_scene(S4_SCENE)
	assert_not_null(s4_replay)
	if s4_replay == null:
		return
	await step_physics_frames(3)
	var rs2: RunState = s4_replay.get("run_state") as RunState
	var stats2: Dictionary = rs2.get_computed_stats()
	assert_almost_eq(float(stats2["armor"]), 1.0, 0.01, "S4 replay must not compound armor")
	assert_almost_eq(float(stats2["max_hp"]), 215.0, 0.01, "S4 replay must not compound max_hp")
	assert_eq(CampaignProgress.unlocked_permanent_upgrades.count("perm_s4_gorilla_glass"), 1)


func test_t2_f5_05_s4_hud_and_result_screen_zero_unwired_or_zero_size_at_font_scales() -> void:
	for sc: float in [0.9, 1.0, 1.15]:
		CampaignProgress.update_settings({"font_scale": sc})
		var s4: Node = mount_scene(S4_SCENE)
		assert_not_null(s4)
		if s4 == null:
			return
		await step_process_frames(3)
		await _clear_active_modals_for_combat(s4)

		var hud: CanvasLayer = s4.get("_hud") as CanvasLayer
		assert_not_null(hud)
		if hud != null and hud.visible:
			assert_true(UiInspector.find_unwired_buttons(hud).is_empty(), "Unwired button in S4 HUD at font_scale=%.2f" % sc)
			assert_true(UiInspector.find_zero_size_visible_controls(hud).is_empty(), "Zero-size control in S4 HUD at font_scale=%.2f" % sc)

		var sam_node: SamPlayer = s4.get("sam") as SamPlayer
		if sam_node != null:
			sam_node.take_damage(9999.0)
			await step_process_frames(3)
		var res: CanvasLayer = s4.get("_result_screen") as CanvasLayer
		assert_not_null(res)
		if res != null:
			assert_true(res.visible)
			assert_true(UiInspector.find_unwired_buttons(res).is_empty(), "Unwired button in S4 ResultScreen at font_scale=%.2f" % sc)
			assert_true(UiInspector.find_zero_size_visible_controls(res).is_empty(), "Zero-size control in S4 ResultScreen at font_scale=%.2f" % sc)

		get_tree().paused = false
		s4.queue_free()
		_mounted_nodes.erase(s4)
		await step_process_frames(2)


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


# ==============================================================================
# F6 Boundaries — Stage S5 (Cầu Rồng Đà Nẵng), IP67 Armor & DragonBridgeBoss (6)
# ==============================================================================

func test_t2_f6_01_dragon_bridge_boss_rejects_zero_negative_and_nan_damage() -> void:
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s5", 601)
	var sam: SamPlayer = mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	assert_not_null(sam)
	if sam == null:
		return
	sam.setup(rs, Vector2(1024.0, 960.0))

	var effects_root: Node2D = mount_node(Node2D.new()) as Node2D
	var boss: Node = mount_scene(DRAGON_BOSS_SCENE)
	assert_not_null(boss, "Missing DragonBridgeBoss scene")
	if boss == null:
		return
	_call_boss_setup(boss, sam, effects_root)
	assert_true(bool(boss.call("is_alive")))
	var hp_before: float = float(boss.get("hp"))
	assert_gt(hp_before, 0.0)

	assert_false(bool(boss.call("take_damage", 0.0, Vector2.ZERO)))
	assert_almost_eq(float(boss.get("hp")), hp_before, 0.001)
	assert_false(bool(boss.call("take_damage", -100.0, Vector2.ZERO)))
	assert_almost_eq(float(boss.get("hp")), hp_before, 0.001)
	assert_false(bool(boss.call("take_damage", NAN, Vector2.ZERO)))
	assert_false(is_nan(float(boss.get("hp"))), "DragonBridgeBoss HP must never become NaN")
	assert_almost_eq(float(boss.get("hp")), hp_before, 0.001)
	assert_true(bool(boss.call("is_alive")))


func test_t2_f6_02_dragon_bridge_boss_post_defeat_damage_does_not_reemit_defeated() -> void:
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s5", 602)
	var sam: SamPlayer = mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	assert_not_null(sam)
	if sam == null:
		return
	sam.setup(rs, Vector2(1024.0, 960.0))

	var effects_root: Node2D = mount_node(Node2D.new()) as Node2D
	var boss: Node = mount_scene(DRAGON_BOSS_SCENE)
	assert_not_null(boss)
	if boss == null:
		return
	_call_boss_setup(boss, sam, effects_root)
	watch_signals(boss)

	boss.call("take_damage", 999999.0, Vector2.ZERO)
	assert_false(bool(boss.call("is_alive")), "DragonBridgeBoss must not remain alive after lethal damage")
	assert_signal_emit_count(boss, "defeated", 1, "Lethal damage must emit defeated once")

	if is_instance_valid(boss):
		boss.call("take_damage", 500.0, Vector2.ZERO)
		assert_signal_emit_count(boss, "defeated", 1, "Post-defeat damage must NOT re-emit defeated")

	if is_instance_valid(boss):
		boss.queue_free()
	_mounted_nodes.erase(boss)
	if is_instance_valid(effects_root):
		effects_root.queue_free()
	_mounted_nodes.erase(effects_root)
	sam.queue_free()
	_mounted_nodes.erase(sam)
	await step_process_frames(2)

	# Also verify inside live S5 mission that double lethal hit in same frame does not double-complete S5
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	CampaignProgress.complete_mission("s3")
	CampaignProgress.complete_mission("s4")
	var s5: Node = mount_scene(S5_SCENE)
	assert_not_null(s5)
	if s5 == null:
		return
	await step_physics_frames(3)
	await _clear_active_modals_for_combat(s5)
	var armor_pickup: Node2D = await _ensure_stage_pickup(s5, "s5_ip67_armor")
	assert_not_null(armor_pickup, "S5 must spawn S5Ip67Armor")
	var s5_sam: Node2D = s5.get("sam") as Node2D
	if armor_pickup != null and s5_sam != null:
		armor_pickup.global_position = s5_sam.global_position
		await step_physics_frames(4)
		await _clear_active_modals_for_combat(s5)
	var s5_boss: Node = await _ensure_dragon_boss(s5)
	assert_not_null(s5_boss)
	if s5_boss == null:
		return
	s5_boss.call("take_damage", 999999.0, Vector2.ZERO)
	if is_instance_valid(s5_boss):
		s5_boss.call("take_damage", 999999.0, Vector2.ZERO)
	await step_process_frames(3)
	await _clear_active_modals_for_combat(s5)
	assert_eq(CampaignProgress.completed_missions.count("s5"), 1)


func test_t2_f6_03_s5_ip67_armor_double_collect_idempotent() -> void:
	var armor: Area2D = mount_scene(S5_ARMOR_SCENE) as Area2D
	assert_not_null(armor, "Missing S5Ip67Armor scene")
	if armor == null:
		return
	assert_true(armor.has_signal("collected"), "S5Ip67Armor must expose collected signal")

	var rs: RunState = RunState.new()
	rs.reset_for_mission("s5", 603)
	var sam: SamPlayer = mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	assert_not_null(sam)
	if sam == null:
		return
	sam.global_position = Vector2.ZERO
	sam.setup(rs, Vector2(1024.0, 960.0))

	var collected_count: Array[int] = [0]
	armor.connect("collected", func() -> void: collected_count[0] += 1)
	armor.global_position = sam.global_position
	await step_physics_frames(4)
	if is_instance_valid(armor):
		armor.global_position = sam.global_position + Vector2(200.0, 0.0)
		await step_physics_frames(2)
		if is_instance_valid(armor):
			armor.global_position = sam.global_position
			await step_physics_frames(4)
	assert_eq(collected_count[0], 1, "S5Ip67Armor double collect must emit collected once")

	assert_true(CampaignProgress.claim_permanent_upgrade("perm_s5_ip67", "s5_ip67_armor"))
	assert_false(CampaignProgress.claim_permanent_upgrade("perm_s5_ip67", "s5_ip67_armor"))
	var computed: Dictionary = StatCalculator.compute({}, CampaignProgress.get_permanent_stat_modifiers(), {})
	assert_almost_eq(float(computed["armor"]), 1.0, 0.01)
	assert_almost_eq(float(computed["max_hp"]), 220.0, 0.01)


func test_t2_f6_04_s5_sam_defeat_before_or_during_boss_does_not_unlock_s6() -> void:
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	CampaignProgress.complete_mission("s3")
	CampaignProgress.complete_mission("s4")

	var s5: Node = mount_scene(S5_SCENE)
	assert_not_null(s5)
	if s5 == null:
		return
	await step_physics_frames(3)
	await _clear_active_modals_for_combat(s5)

	var boss: Node = await _ensure_dragon_boss(s5)
	assert_not_null(boss, "S5 must spawn DragonBridgeBoss")

	var sam_node: SamPlayer = s5.get("sam") as SamPlayer
	assert_not_null(sam_node)
	if sam_node == null:
		return
	sam_node.take_damage(9999.0)
	await step_process_frames(3)

	assert_false(CampaignProgress.is_mission_completed("s5"))
	assert_false(CampaignProgress.is_mission_unlocked("s6"), "S5 defeat during boss must NOT unlock S6")
	var res: CanvasLayer = s5.get("_result_screen") as CanvasLayer
	assert_not_null(res)
	if res != null:
		assert_true(res.visible)


func _setup_wave_node(wave: Node) -> void:
	if wave == null or not wave.has_method("setup"):
		return
	var arg_count: int = 0
	for m: Dictionary in wave.get_method_list():
		if str(m.get("name", "")) == "setup":
			var args: Array = m.get("args", []) as Array
			arg_count = args.size()
			break
	if arg_count >= 4:
		wave.call("setup", Vector2(120.0, 0.0), Vector2.LEFT, 15.0, 220.0)
	elif arg_count == 3:
		wave.call("setup", Vector2(120.0, 0.0), Vector2.LEFT, 15.0)
	elif arg_count == 2:
		wave.call("setup", Vector2(120.0, 0.0), Vector2.LEFT)
	elif arg_count == 1:
		wave.call("setup", Vector2(120.0, 0.0))
	else:
		wave.call("setup")


func test_t2_f6_05_s5_dragon_bridge_boss_defeat_clears_all_hazards_and_projectiles() -> void:
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	CampaignProgress.complete_mission("s3")
	CampaignProgress.complete_mission("s4")

	var s5: Node = mount_scene(S5_SCENE)
	assert_not_null(s5)
	if s5 == null:
		return
	await step_physics_frames(3)
	await _clear_active_modals_for_combat(s5)

	var boss: Node = await _ensure_dragon_boss(s5)
	assert_not_null(boss)
	if boss == null:
		return

	var effects_root: Node = s5.get("effects_root") as Node
	var parent_fx: Node = effects_root if effects_root != null else s5
	var fire_wave: Node = load(DRAGON_WAVE_SCENE).instantiate()
	assert_not_null(fire_wave)
	if fire_wave != null:
		parent_fx.add_child(fire_wave)
		_setup_wave_node(fire_wave)

	var proj: EnemyProjectile = load("res://combat/projectiles/enemy_projectile.tscn").instantiate() as EnemyProjectile
	parent_fx.add_child(proj)
	proj.setup(Vector2(140.0, 0.0), Vector2.LEFT, 12.0, 220.0)
	await step_physics_frames(2)

	assert_gt(get_tree().get_nodes_in_group("enemy_projectiles").size(), 0)
	assert_gt(get_tree().get_nodes_in_group("combat_hazards").size() + get_tree().get_nodes_in_group("enemy_projectiles").size(), 1)

	boss.call("take_damage", 999999.0, Vector2.ZERO)
	await step_process_frames(3)
	assert_true(get_tree().get_nodes_in_group("combat_hazards").is_empty(), "DragonBridgeBoss defeat must clear all combat_hazards")
	assert_true(get_tree().get_nodes_in_group("enemy_projectiles").is_empty(), "DragonBridgeBoss defeat must clear all enemy_projectiles")


func test_t2_f6_06_s5_cau_rong_landmarks_boss_sheet_384x192_and_fire_wave_load() -> void:
	var boss_tex: Texture2D = load("res://assets/sprites/dragon_bridge_boss_sheet.png") as Texture2D
	assert_not_null(boss_tex, "Missing dragon_bridge_boss_sheet.png")
	if boss_tex != null:
		assert_eq(boss_tex.get_width(), 768, "DragonBridgeBoss sheet must be 768px wide (4x2 of 192x192)")
		assert_eq(boss_tex.get_height(), 384, "DragonBridgeBoss sheet must be 384px tall (4x2 of 192x192)")
		var img: Image = boss_tex.get_image()
		assert_not_null(img)
		if img != null:
			var has_alpha: bool = false
			for y: int in range(0, 384, 6):
				for x: int in range(0, 768, 6):
					if img.get_pixel(x, y).a > 0.05:
						has_alpha = true
						break
				if has_alpha:
					break
			assert_true(has_alpha, "DragonBridgeBoss spritesheet must have nonzero alpha pixels")

	for tex_path: String in [
		"res://assets/sprites/dragon_fire_wave.png",
		"res://assets/sprites/dn_dragon_arch_prop.png",
		"res://assets/sprites/dn_dragon_head_prop.png",
		"res://assets/tiles/dn_bridge_floor_tile.png",
		"res://assets/tiles/dn_bridge_wall_tile.png",
		"res://assets/tiles/dn_han_river_tile.png"
	]:
		assert_true(ResourceLoader.exists(tex_path), "Missing S5 asset: %s" % tex_path)
		var t: Texture2D = load(tex_path) as Texture2D
		assert_not_null(t, "Failed to load S5 texture: %s" % tex_path)
		if t != null:
			assert_gt(t.get_width(), 0)
			assert_gt(t.get_height(), 0)

	var wave_packed: PackedScene = load(DRAGON_WAVE_SCENE) as PackedScene
	assert_not_null(wave_packed, "Missing dragon_fire_wave.tscn")
	if wave_packed != null:
		var wave_inst: Node = mount_node(wave_packed.instantiate())
		assert_not_null(wave_inst)
		if wave_inst != null:
			_setup_wave_node(wave_inst)
			assert_true(wave_inst.is_in_group("combat_hazards") or wave_inst.is_in_group("enemy_projectiles"), "dragon_fire_wave must join combat_hazards or enemy_projectiles")

	var s5: Node = mount_scene(S5_SCENE)
	assert_not_null(s5, "Missing s5_dragon_bridge.tscn")
	if s5 == null:
		return
	await step_physics_frames(2)

	var found_paths: Array[String] = []
	_collect_texture_paths_in_tree(s5, found_paths)
	var joined_paths: String = "\n".join(found_paths)
	assert_true(joined_paths.contains("dn_bridge_floor_tile"), "S5 must mount Cầu Rồng deck floor tile")
	assert_true(joined_paths.contains("dn_dragon_arch_prop") or joined_paths.contains("dn_dragon_head_prop"), "S5 must mount Cầu Rồng Dragon Arch/Head landmarks")
	assert_true(joined_paths.contains("dn_han_river_tile"), "S5 must mount Han River water border tiles/sprites")
