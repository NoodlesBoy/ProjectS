extends TestBase

## Tier 4 Real-World E2E Scenarios — S3 Infinite Horizontal Beach Conversion (5 tests)
## 1. Full S3 mission run: walk > +3000px (inspect sidewalk/traffic), return < -3000px (shoreline/waves)
## 2. Extended S3 combat & progression: cross ±2048, collect S3BeamPickup, survive to victory (s4 unlocked)
## 3. Extreme traversal x=-8000 to +8000: bounds, obstacles, FloorTileMap, traffic & ocean continuity
## 4. Hard difficulty infinite beach run at x=+3000: scaled spawns, obstacle protection & defeat isolation
## 5. S3 replay reward idempotency + full res://assets/ zero-unused & .import audit

const S3_SCENE: String = "res://missions/s3_danang_beach.tscn"
const PLAYABLE_HALF_Y: float = 550.0
const SAM_RADIUS: float = 12.0

const REQUIRED_OBSTACLE_TOKENS: Array[String] = [
	"dn_beach_chair_prop",
	"dn_swim_ring_prop",
	"dn_palm_prop"
]

const FORBIDDEN_S3_TOKENS: Array[String] = [
	"dn_umbrella_prop",
	"dn_beach_wall_tile",
	"dn_beach_crate_prop"
]


func _clear_active_modals(mission: Node) -> void:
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
		var lum: CanvasLayer = mission.get("_level_up_modal") as CanvasLayer
		if lum != null and lum.visible:
			pass_samsung_quiz_if_active(mission)
			InputSim.tap_action_event(get_tree(), "choose_1")
			await step_process_frames(2)
			continue
		if get_tree().paused and not modal_name.is_empty():
			InputSim.tap_action_event(get_tree(), "confirm")
			await step_process_frames(2)
			continue
		break


func _start_s3_via_router(disable_attacks: bool = true) -> Node:
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	SceneRouter.start_mission("s3")
	await step_process_frames(3)
	SceneRouter.selected_mission_id = "s1"

	var s3: Node = get_tree().current_scene
	assert_not_null(s3, "SceneRouter.start_mission('s3') must load S3")
	if s3 == null:
		return null
	assert_eq(s3.scene_file_path, S3_SCENE)
	await step_physics_frames(2)
	await _clear_active_modals(s3)
	assert_false(get_tree().paused, "S3 must unpause after startup dialogue")
	if disable_attacks:
		var sam: SamPlayer = s3.get("sam") as SamPlayer
		if sam != null and sam.has_method("set_attacks_enabled"):
			sam.call("set_attacks_enabled", false)
	return s3


func _keep_sam_healthy(s3: Node) -> void:
	var rs: RunState = s3.get("run_state") as RunState
	if rs != null:
		rs.hp = rs.max_hp


func _get_body_rect(body: StaticBody2D) -> Rect2:
	var half: Vector2 = Vector2(28.0, 28.0)
	for child: Node in body.get_children():
		if child is CollisionShape2D:
			var cs: CollisionShape2D = child as CollisionShape2D
			if cs.shape is RectangleShape2D:
				half = (cs.shape as RectangleShape2D).size * 0.5
			elif cs.shape is CircleShape2D:
				var r: float = (cs.shape as CircleShape2D).radius
				half = Vector2(r, r)
			break
	return Rect2(body.global_position - half, half * 2.0)


func _find_clear_y_at_x(s3: Node, x_pos: float) -> float:
	var obs_root: Node = s3.get_node_or_null("World/Obstacles")
	var candidate_ys: Array[float] = [0.0, -140.0, 140.0, -280.0, 280.0, -400.0, 400.0, -70.0, 70.0]
	if obs_root == null:
		return 0.0
	for cy: float in candidate_ys:
		var test_rect: Rect2 = Rect2(Vector2(x_pos - 60.0, cy - 28.0), Vector2(120.0, 56.0))
		var blocked: bool = false
		for child: Node in obs_root.get_children():
			if child is StaticBody2D:
				var sb: StaticBody2D = child as StaticBody2D
				if absf(sb.global_position.y) > PLAYABLE_HALF_Y + 4.0:
					continue
				if _get_body_rect(sb).intersects(test_rect):
					blocked = true
					break
		if not blocked:
			return cy
	return 0.0


func _find_clear_x_column(s3: Node, anchor_x: float) -> float:
	var obs_root: Node = s3.get_node_or_null("World/Obstacles")
	if obs_root == null:
		return anchor_x
	for dx: float in [0.0, 96.0, -96.0, 192.0, -192.0, 288.0, -288.0]:
		var cx: float = anchor_x + dx
		var blocked: bool = false
		for child: Node in obs_root.get_children():
			if child is StaticBody2D:
				var sb: StaticBody2D = child as StaticBody2D
				if absf(sb.global_position.y) > PLAYABLE_HALF_Y - 12.0:
					continue
				var r: Rect2 = _get_body_rect(sb)
				if r.position.x <= cx + 28.0 and (r.position.x + r.size.x) >= cx - 28.0:
					blocked = true
					break
		if not blocked:
			return cx
	return anchor_x


func _collect_nodes_recursive(root: Node, out_nodes: Array[Node]) -> void:
	if root == null:
		return
	out_nodes.append(root)
	for child: Node in root.get_children():
		_collect_nodes_recursive(child, out_nodes)


func _collect_rendered_textures(root: Node, out_paths: Array[String]) -> void:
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
				var sid: int = tml.tile_set.get_source_id(i)
				var src: TileSetSource = tml.tile_set.get_source(sid)
				if src is TileSetAtlasSource:
					var atlas: TileSetAtlasSource = src as TileSetAtlasSource
					if atlas.texture != null and not atlas.texture.resource_path.is_empty():
						out_paths.append(atlas.texture.resource_path)
	for child: Node in root.get_children():
		_collect_rendered_textures(child, out_paths)


func _has_collision_ancestor_or_descendant(node: Node, stop_ancestor: Node) -> bool:
	var cur: Node = node.get_parent()
	while cur != null and cur != stop_ancestor:
		if cur is CollisionObject2D:
			return true
		cur = cur.get_parent()
	var sub: Array[Node] = []
	_collect_nodes_recursive(node, sub)
	for n: Node in sub:
		if n is CollisionObject2D:
			return true
	return false


func _find_obstacle_by_token(obs_root: Node, token: String) -> StaticBody2D:
	if obs_root == null:
		return null
	for child: Node in obs_root.get_children():
		if not (child is StaticBody2D) or child.is_in_group("breakables"):
			continue
		var sb: StaticBody2D = child as StaticBody2D
		if absf(sb.global_position.y) > PLAYABLE_HALF_Y:
			continue
		var nodes: Array[Node] = []
		_collect_nodes_recursive(sb, nodes)
		for n: Node in nodes:
			if n is Sprite2D:
				var spr: Sprite2D = n as Sprite2D
				if spr.texture != null and spr.texture.resource_path.contains(token):
					return sb
	return null


func _assert_floor_tiles_at(floor_map: TileMapLayer, center_x: float, label: String) -> void:
	for dx: int in range(-4, 5):
		for sy: float in [-448.0, 0.0, 448.0]:
			var cell: Vector2i = floor_map.local_to_map(floor_map.to_local(Vector2(center_x + float(dx) * 64.0, sy)))
			assert_ne(floor_map.get_cell_source_id(cell), -1,
				"%s: FloorTileMap missing sand cell near x=%.0f" % [label, center_x])


func _assert_traffic_moving_near(s3: Node2D, world: Node, label: String) -> void:
	var all_nodes: Array[Node] = []
	_collect_nodes_recursive(world, all_nodes)
	var road_sprites: Array[Sprite2D] = []
	var pos_t0: Dictionary = {}
	for n: Node in all_nodes:
		if n is Sprite2D:
			var spr: Sprite2D = n as Sprite2D
			if spr.visible and spr.global_position.y < -610.0 and spr.global_position.y > -960.0 and not spr.name.contains("RoadStrip") and not spr.name.contains("Sidewalk"):
				road_sprites.append(spr)
				pos_t0[spr.get_instance_id()] = spr.global_position
	for _f: int in range(6):
		_keep_sam_healthy(s3)
		await step_physics_frames(5)
	var moving: int = 0
	for spr: Sprite2D in road_sprites:
		if is_instance_valid(spr) and pos_t0.has(spr.get_instance_id()):
			if absf(spr.global_position.x - (pos_t0[spr.get_instance_id()] as Vector2).x) > 1.5:
				moving += 1
				assert_false(_has_collision_ancestor_or_descendant(spr, world), "%s: Vehicle must have no collider" % label)
	assert_gte(moving, 2, "%s: At least 2 moving vehicles must be active on road" % label)


func _assert_ocean_shader_present(s3: Node2D, world: Node, label: String) -> void:
	var all_nodes: Array[Node] = []
	_collect_nodes_recursive(world, all_nodes)
	var found: ShaderMaterial = null
	for n: Node in all_nodes:
		if n is CanvasItem and (n as CanvasItem).visible and (n as CanvasItem).material is ShaderMaterial:
			var is_lower: bool = (n is Node2D and (n as Node2D).global_position.y > 540.0) or (n is Control and ((n as Control).position.y + (n as Control).size.y) > 550.0)
			if is_lower:
				found = (n as CanvasItem).material as ShaderMaterial
				break
	assert_not_null(found, "%s: Ocean ShaderMaterial must be present below y=+550" % label)
	if found != null:
		assert_not_null(found.shader, "%s: Ocean shader must be compiled" % label)
		if found.shader != null:
			var p0: Variant = found.get_shader_parameter("wave_phase")
			for _f: int in range(4):
				_keep_sam_healthy(s3)
				await step_physics_frames(5)
			var p1: Variant = found.get_shader_parameter("wave_phase")
			if typeof(p0) == TYPE_FLOAT and typeof(p1) == TYPE_FLOAT:
				assert_gt(float(p1), float(p0), "%s: Ocean wave_phase must advance over time" % label)
			else:
				assert_true(found.shader.code.contains("TIME"), "%s: Ocean shader must animate waves via TIME" % label)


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


# ==============================================================================
# Scenario 1: Full S3 walk (> +3000px road/traffic -> < -3000px shoreline/waves)
# ==============================================================================

func test_t4_s3_01_full_s3_mission_walk_right_left_road_traffic_and_ocean_waves() -> void:
	var s3: Node2D = await _start_s3_via_router() as Node2D
	if s3 == null:
		return
	assert_false(AudioManager.get_current_bgm_id().is_empty(), "S3 must play combat BGM")
	var sam: SamPlayer = s3.get("sam") as SamPlayer
	var floor_map: TileMapLayer = s3.get_node_or_null("World/FloorTileMap") as TileMapLayer
	var obs_root: Node = s3.get_node_or_null("World/Obstacles")
	var world: Node = s3.get_node_or_null("World")
	assert_not_null(sam)
	assert_not_null(floor_map)
	assert_not_null(obs_root)
	assert_not_null(world)
	if sam == null or floor_map == null or obs_root == null or world == null:
		return

	var seen_tokens: Dictionary = {}
	# Walk far right through +1500 -> +2048 -> +3050 using real InputSim runs
	for wp_x: float in [1500.0, 2020.0, 2950.0]:
		sam.global_position = Vector2(wp_x, 0.0)
		await step_physics_frames(3)
		sam.global_position.y = _find_clear_y_at_x(s3, wp_x + 80.0)
		InputSim.press_action("move_right")
		for _f: int in range(3):
			_keep_sam_healthy(s3)
			await step_physics_frames(15)
		InputSim.release_action("move_right")
		for token: String in REQUIRED_OBSTACLE_TOKENS:
			if _find_obstacle_by_token(obs_root, token) != null:
				seen_tokens[token] = true

	assert_gt(sam.global_position.x, 3000.0, "Sam must walk past +3000px")
	_assert_floor_tiles_at(floor_map, sam.global_position.x, "WalkRight>3000")

	# Move up to top beach edge to inspect sidewalk/road & traffic
	var top_col_x: float = _find_clear_x_column(s3, sam.global_position.x)
	sam.global_position = Vector2(top_col_x, -470.0)
	InputSim.press_action("move_up")
	for _i: int in range(4):
		_keep_sam_healthy(s3)
		await step_physics_frames(12)
	InputSim.release_action("move_up")
	assert_gte(sam.global_position.y, -PLAYABLE_HALF_Y - 1.0)
	assert_lte(sam.global_position.y, -530.0)
	if sam.camera != null:
		if sam.camera.has_method("reset_smoothing"):
			sam.camera.reset_smoothing()
		if sam.camera.has_method("force_update_scroll"):
			sam.camera.force_update_scroll()
		await step_process_frames(4)
		var vis_top: float = sam.camera.get_screen_center_position().y - 480.0 / maxf(sam.camera.zoom.y, 0.01)
		assert_lt(vis_top, -654.0, "Camera at top edge > +3000 must reveal road")
	await _assert_traffic_moving_near(s3, world, "WalkRight>3000")

	# Walk back left past -2048 to < -3000
	for wp_x: float in [-1500.0, -2020.0, -2950.0]:
		sam.global_position = Vector2(wp_x, 0.0)
		await step_physics_frames(3)
		sam.global_position.y = _find_clear_y_at_x(s3, wp_x - 80.0)
		InputSim.press_action("move_left")
		for _f: int in range(3):
			_keep_sam_healthy(s3)
			await step_physics_frames(15)
		InputSim.release_action("move_left")
		for token: String in REQUIRED_OBSTACLE_TOKENS:
			if _find_obstacle_by_token(obs_root, token) != null:
				seen_tokens[token] = true

	assert_lt(sam.global_position.x, -3000.0, "Sam must walk past -3000px")
	_assert_floor_tiles_at(floor_map, sam.global_position.x, "WalkLeft<-3000")

	# Descend to shoreline at y=+538 and verify ocean + wave shader
	var bot_col_x: float = _find_clear_x_column(s3, sam.global_position.x)
	sam.global_position = Vector2(bot_col_x, 470.0)
	InputSim.press_action("move_down")
	for _i: int in range(4):
		_keep_sam_healthy(s3)
		await step_physics_frames(12)
	InputSim.release_action("move_down")
	assert_lte(sam.global_position.y, PLAYABLE_HALF_Y + 1.0)
	assert_gte(sam.global_position.y, 530.0)
	if sam.camera != null:
		if sam.camera.has_method("reset_smoothing"):
			sam.camera.reset_smoothing()
		if sam.camera.has_method("force_update_scroll"):
			sam.camera.force_update_scroll()
		await step_process_frames(4)
		var vis_bot: float = sam.camera.get_screen_center_position().y + 480.0 / maxf(sam.camera.zoom.y, 0.01)
		assert_gt(vis_bot, 650.0, "Camera at bottom edge < -3000 must reveal ocean")
	await _assert_ocean_shader_present(s3, world, "WalkLeft<-3000")

	for token: String in REQUIRED_OBSTACLE_TOKENS:
		assert_true(seen_tokens.has(token), "All 3 beach obstacles must appear along full walk: missing %s" % token)


# ==============================================================================
# Scenario 2: Combat across ±2048 + S3BeamPickup + survival victory unlocks S4
# ==============================================================================

func test_t4_s3_02_extended_combat_across_2048_beam_pickup_and_victory_unlocks_s4() -> void:
	var s3: Node2D = await _start_s3_via_router(false) as Node2D
	if s3 == null:
		return
	var rng: RandomNumberGenerator = s3.get("_rng") as RandomNumberGenerator
	if rng != null:
		rng.seed = 40201
	var sam: SamPlayer = s3.get("sam") as SamPlayer
	var rs: RunState = s3.get("run_state") as RunState
	var md: MissionData = s3.get("mission_data") as MissionData
	var enemies_root: Node = s3.get("enemies_root") as Node
	assert_not_null(sam)
	assert_not_null(rs)
	assert_not_null(enemies_root)
	if sam == null or rs == null or enemies_root == null:
		return

	# Cross -2048 boundary during active combat
	sam.global_position = Vector2(-2020.0, 0.0)
	await step_physics_frames(3)
	sam.global_position.y = _find_clear_y_at_x(s3, -2100.0)
	InputSim.press_action("move_left")
	for _i: int in range(3):
		_keep_sam_healthy(s3)
		await step_physics_frames(15)
	InputSim.release_action("move_left")
	assert_lt(sam.global_position.x, -2100.0, "Sam must cross -2048 in active combat")

	var has_left_unbounded: bool = false
	var seen_enemy_ids: Dictionary = {}
	for _tick: int in range(150):
		_keep_sam_healthy(s3)
		if get_tree().paused:
			await _clear_active_modals(s3)
		await step_physics_frames(2)
		for child: Node in enemies_root.get_children():
			if child is Node2D and is_instance_valid(child) and not bool(child.get("_flock_flyby")):
				var cid: int = child.get_instance_id()
				if seen_enemy_ids.has(cid) and (child as Node2D).global_position.x < -2048.0:
					has_left_unbounded = true
					break
				seen_enemy_ids[cid] = true
		if has_left_unbounded:
			break
	assert_gt(enemies_root.get_child_count(), 0, "Wave enemies must spawn around Sam beyond -2048")
	assert_true(has_left_unbounded, "At least one enemy must occupy x < -2048.0 when Sam is at x < -2100")

	# Trigger & collect S3BeamPickup near distant x
	var spawn_t: float = md.antenna_spawn_time if md != null else 42.0
	rs.elapsed_time = maxf(rs.elapsed_time, spawn_t + 1.0)
	rs.kills = maxi(rs.kills, 25)
	await step_physics_frames(5)
	await _clear_active_modals(s3)

	var pickup: Node2D = find_node_by_scene_fragment(s3, "s3_beam_pickup") as Node2D
	assert_not_null(pickup, "S3BeamPickup must spawn")
	if pickup == null:
		return
	assert_lt(absf(pickup.global_position.x - sam.global_position.x), 2000.0,
		"S3BeamPickup must spawn near Sam's distant combat X")
	pickup.global_position = sam.global_position
	await step_physics_frames(4)
	await _clear_active_modals(s3)

	assert_true(CampaignProgress.has_permanent_upgrade("perm_s3_s_beam"))
	assert_true(rs.is_weapon_unlocked("weapon_s_beam"))

	# Survive to mission duration -> S3 victory & S4 unlocked
	var dur: float = md.duration_sec if md != null else 142.5
	rs.elapsed_time = maxf(rs.elapsed_time, dur + 1.0)
	await step_physics_frames(6)
	await _clear_active_modals(s3)

	assert_true(CampaignProgress.is_mission_completed("s3"), "Completing S3 must mark s3 completed")
	assert_true(CampaignProgress.is_mission_unlocked("s4"), "Completing S3 must unlock s4")
	var res: CanvasLayer = s3.get("_result_screen") as CanvasLayer
	assert_not_null(res)
	if res != null:
		assert_true(res.visible, "ResultScreen must appear on S3 victory")


# ==============================================================================
# Scenario 3: Extreme horizontal traversal (-8000 to +8000) across all zones
# ==============================================================================

func test_t4_s3_03_extreme_horizontal_traversal_minus_8000_to_plus_8000_all_zones() -> void:
	var s3: Node2D = await _start_s3_via_router() as Node2D
	if s3 == null:
		return
	var sam: SamPlayer = s3.get("sam") as SamPlayer
	var floor_map: TileMapLayer = s3.get_node_or_null("World/FloorTileMap") as TileMapLayer
	var world: Node = s3.get_node_or_null("World")
	assert_not_null(sam)
	assert_not_null(floor_map)
	assert_not_null(world)
	if sam == null or floor_map == null or world == null:
		return

	for cp_x: float in [-8000.0, -4000.0, -2048.0, 0.0, 2048.0, 4000.0, 8000.0]:
		sam.global_position = Vector2(cp_x, 0.0)
		await step_physics_frames(4)
		sam.global_position.y = _find_clear_y_at_x(s3, cp_x)
		var action: String = "move_left" if cp_x < 0.0 else "move_right"
		var x_before: float = sam.global_position.x
		InputSim.press_action(action)
		await step_physics_frames(18)
		InputSim.release_action(action)
		assert_gt(absf(sam.global_position.x - x_before), 25.0,
			"Sam must move via InputSim at extreme checkpoint x=%.0f" % cp_x)
		_assert_floor_tiles_at(floor_map, sam.global_position.x, "ExtremeX=%.0f" % cp_x)

	# Verify bounds, traffic & ocean continuity at both -8000 and +8000
	for end_x: float in [-8000.0, 8000.0]:
		sam.global_position = Vector2(end_x, 0.0)
		await step_physics_frames(4)
		var clear_x: float = _find_clear_x_column(s3, end_x)
		sam.global_position = Vector2(clear_x, -480.0)
		InputSim.press_action("move_up")
		for _i: int in range(4):
			_keep_sam_healthy(s3)
			await step_physics_frames(12)
		InputSim.release_action("move_up")
		var y_top: float = sam.global_position.y

		sam.global_position = Vector2(clear_x, 480.0)
		InputSim.press_action("move_down")
		for _i: int in range(4):
			_keep_sam_healthy(s3)
			await step_physics_frames(12)
		InputSim.release_action("move_down")
		var y_bot: float = sam.global_position.y

		assert_almost_eq((y_bot - y_top) + SAM_RADIUS * 2.0, 1100.0, 8.0,
			"1100px playable Y span must hold at x=%.0f" % end_x)
		await _assert_traffic_moving_near(s3, world, "ExtremeX=%.0f" % end_x)
		await _assert_ocean_shader_present(s3, world, "ExtremeX=%.0f" % end_x)


# ==============================================================================
# Scenario 4: Hard difficulty combat at x=+3000 & defeat isolation
# ==============================================================================

func test_t4_s3_04_hard_difficulty_combat_at_plus_3000_and_defeat_isolation() -> void:
	if SceneRouter.has_method("set_selected_difficulty"):
		SceneRouter.call("set_selected_difficulty", "hard")
	else:
		SceneRouter.set("selected_difficulty", "hard")

	var s3: Node2D = await _start_s3_via_router(false) as Node2D
	if s3 == null:
		return
	var sam: SamPlayer = s3.get("sam") as SamPlayer
	var obs_root: Node = s3.get_node_or_null("World/Obstacles")
	var enemies_root: Node = s3.get_node_or_null("World/Enemies") as Node
	assert_not_null(sam)
	assert_not_null(obs_root)
	assert_not_null(enemies_root)
	if sam == null or obs_root == null or enemies_root == null:
		return

	sam.global_position = Vector2(3000.0, 0.0)
	for _tick: int in range(90):
		_keep_sam_healthy(s3)
		await step_physics_frames(2)
		if enemies_root.get_child_count() > 0:
			break
	assert_gt(enemies_root.get_child_count(), 0, "Hard difficulty waves must spawn enemies at x=+3000")
	await step_physics_frames(10)
	var has_unclamped_enemy: bool = false
	for child: Node in enemies_root.get_children():
		if child is Node2D and is_instance_valid(child) and (child as Node2D).global_position.x > 2200.0:
			has_unclamped_enemy = true
			break
	assert_true(has_unclamped_enemy, "Enemies at x=+3000 must remain unbounded beyond +2048")

	# Verify an obstacle near +3000 still blocks Sam
	await _clear_active_modals(s3)
	var obs: StaticBody2D = null
	for child: Node in obs_root.get_children():
		if child is StaticBody2D and not child.is_in_group("breakables"):
			var sb: StaticBody2D = child as StaticBody2D
			if sb.global_position.x > 2500.0 and absf(sb.global_position.y) <= PLAYABLE_HALF_Y:
				obs = sb
				break
	assert_not_null(obs, "Must find a colliding beach obstacle near +3000 (x > 2500.0)")
	if obs != null:
		var rect: Rect2 = _get_body_rect(obs)
		var start_x: float = rect.position.x - SAM_RADIUS - 10.0
		sam.global_position = Vector2(start_x, obs.global_position.y)
		await step_physics_frames(2)
		assert_lt(sam.global_position.x, obs.global_position.x, "Sam must start left of obstacle center")
		InputSim.press_action("move_right")
		var active_frames: int = 0
		var guard: int = 0
		while active_frames < 25 and guard < 60:
			guard += 1
			if get_tree().paused:
				await _clear_active_modals(s3)
			_keep_sam_healthy(s3)
			await step_physics_frames(1)
			if not get_tree().paused:
				active_frames += 1
		InputSim.release_action("move_right")
		assert_gt(sam.global_position.x, start_x + 2.0, "Sam must advance toward obstacle near +3000 before collision")
		assert_lt(sam.global_position.x, obs.global_position.x, "Obstacles at +3000 must still block Sam")
		assert_gt(sam.get_slide_collision_count(), 0, "Sam must register slide collision against obstacle near +3000")

	# Lethal damage -> defeat isolation (s4 remains locked, perm_s3_s_beam remains locked)
	await _clear_active_modals(s3)
	sam.set("_invuln_timer", 0.0)
	sam.take_damage(99999.0)
	assert_true(sam.is_dead, "Sam must die immediately after lethal damage with invulnerability cleared")
	await step_process_frames(4)
	var res: CanvasLayer = s3.get("_result_screen") as CanvasLayer
	assert_not_null(res)
	if res != null:
		assert_true(res.visible, "ResultScreen must open on hard-mode defeat")
	assert_false(CampaignProgress.is_mission_completed("s3"), "Defeat must not mark S3 completed")
	assert_false(CampaignProgress.is_mission_unlocked("s4"), "Defeat must keep S4 locked")
	assert_false(CampaignProgress.has_permanent_upgrade("perm_s3_s_beam"), "Defeat must not grant S3 permanent reward")


# ==============================================================================
# Scenario 5: S3 replay idempotency + full res://assets/ hygiene audit
# ==============================================================================

func test_t4_s3_05_s3_replay_idempotency_and_full_assets_hygiene_audit() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "s1_galaxy_s1_super_amoled")
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "s2_slim_greaves")
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "s3_galaxy_s3_s_beam")
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	CampaignProgress.complete_mission("s3")
	var rewards_before: int = CampaignProgress.claimed_rewards.size()

	var s3: Node2D = await _start_s3_via_router(false) as Node2D
	if s3 == null:
		return
	var sam: SamPlayer = s3.get("sam") as SamPlayer
	var rs: RunState = s3.get("run_state") as RunState
	var md: MissionData = s3.get("mission_data") as MissionData
	assert_not_null(sam)
	assert_not_null(rs)
	if sam == null or rs == null:
		return

	# Replay traversal left/right + second pickup collection must stay idempotent
	sam.global_position = Vector2(2600.0, _find_clear_y_at_x(s3, 2600.0))
	await step_physics_frames(3)
	sam.global_position = Vector2(-2600.0, _find_clear_y_at_x(s3, -2600.0))
	await step_physics_frames(3)

	var spawn_t: float = md.antenna_spawn_time if md != null else 42.0
	rs.elapsed_time = maxf(rs.elapsed_time, spawn_t + 1.0)
	rs.kills = maxi(rs.kills, 25)
	await step_physics_frames(5)
	await _clear_active_modals(s3)
	var pickup: Node2D = find_node_by_scene_fragment(s3, "s3_beam_pickup") as Node2D
	assert_not_null(pickup, "S3BeamPickup must spawn on replay")
	if pickup != null:
		pickup.global_position = sam.global_position
		await step_physics_frames(4)
	await _clear_active_modals(s3)

	assert_eq(CampaignProgress.claimed_rewards.size(), rewards_before,
		"Replaying S3 and re-collecting S3BeamPickup must not duplicate claimed_rewards")

	# Verify old S3 assets are absent from live S3 tree & check full res://assets/ hygiene
	var rendered_s3: Array[String] = []
	_collect_rendered_textures(s3, rendered_s3)
	assert_gt(rendered_s3.size(), 0, "S3 replay must render textures before forbidden-asset check")
	for forbidden: String in FORBIDDEN_S3_TOKENS:
		assert_false(rendered_s3.any(func(p: String) -> bool: return p.contains(forbidden)),
			"Old S3 asset '%s' must not be rendered on S3 replay" % forbidden)

	var asset_files: Array[String] = []
	_collect_files_recursive("res://assets", asset_files, [])
	assert_gt(asset_files.size(), 0, "res://assets must be non-empty during full asset audit")
	var project_files: Array[String] = []
	_collect_files_recursive("res://", project_files, ["addons", "builds", "tests"])
	assert_gt(project_files.size(), 0, "Project file scan must be non-empty")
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
