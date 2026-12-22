extends TestBase

## Tier 2 Boundary & Negative Tests — S3 Infinite Horizontal Beach Conversion (7 tests)
## Covers extreme coordinates, chunk recycling footprint, diagonal wall-slide at y=±550,
## anti-tunneling against all 3 obstacle types, traffic wrap-around & zero collision,
## ocean shader + AMOLED filter compatibility, and zero false colliders in road/ocean zones.

const S3_SCENE: String = "res://missions/s3_danang_beach.tscn"
const PLAYABLE_HALF_Y: float = 550.0
const SAM_RADIUS: float = 12.0

const REQUIRED_OBSTACLE_TOKENS: Array[String] = [
	"dn_beach_chair_prop",
	"dn_swim_ring_prop",
	"dn_palm_prop"
]


func _clear_modals_and_pause(mission: Node) -> void:
	if mission == null:
		return
	for _i: int in range(25):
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


func _mount_s3_ready() -> Node2D:
	var s3: Node2D = mount_scene(S3_SCENE) as Node2D
	assert_not_null(s3, "S3 scene must mount cleanly")
	if s3 == null:
		return null
	await step_physics_frames(3)
	await _clear_modals_and_pause(s3)
	assert_false(get_tree().paused, "S3 must unpause after startup intro")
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


func _find_clear_y_across_x_band(s3: Node, x_min: float, x_max: float) -> float:
	var obs_root: Node = s3.get_node_or_null("World/Obstacles")
	var candidate_ys: Array[float] = [0.0, -140.0, 140.0, -280.0, 280.0, -400.0, 400.0, -70.0, 70.0]
	if obs_root == null:
		return 0.0
	for cy: float in candidate_ys:
		var band_rect: Rect2 = Rect2(Vector2(x_min, cy - 26.0), Vector2(x_max - x_min, 52.0))
		var blocked: bool = false
		for child: Node in obs_root.get_children():
			if child is StaticBody2D:
				var sb: StaticBody2D = child as StaticBody2D
				if absf(sb.global_position.y) > PLAYABLE_HALF_Y + 4.0:
					continue
				if _get_body_rect(sb).intersects(band_rect):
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


func _count_populated_floor_cells_near_x(floor_map: TileMapLayer, center_x: float) -> int:
	var count: int = 0
	for dx: int in range(-3, 4):
		for sample_y: float in [-448.0, 0.0, 448.0]:
			var cell: Vector2i = floor_map.local_to_map(floor_map.to_local(Vector2(center_x + float(dx) * 64.0, sample_y)))
			if floor_map.get_cell_source_id(cell) != -1:
				count += 1
	return count


# ==============================================================================
# 1. Crossing former ±2048 walls & reaching ±5000 without stall
# ==============================================================================

func test_t2_s3_r1_01_crossing_former_2048_walls_and_reaching_5000_no_stall() -> void:
	var s3: Node2D = await _mount_s3_ready()
	if s3 == null:
		return
	var sam: SamPlayer = s3.get("sam") as SamPlayer
	var floor_map: TileMapLayer = s3.get_node_or_null("World/FloorTileMap") as TileMapLayer
	assert_not_null(sam)
	assert_not_null(floor_map)
	if sam == null or floor_map == null:
		return

	# Cross +2048 smoothly
	sam.global_position = Vector2(2015.0, 0.0)
	await step_physics_frames(3)
	sam.global_position.y = _find_clear_y_across_x_band(s3, 1990.0, 2220.0)
	InputSim.press_action("move_right")
	for _i: int in range(3):
		_keep_sam_healthy(s3)
		await step_physics_frames(12)
	var vx_right: float = sam.velocity.x
	InputSim.release_action("move_right")
	assert_gt(sam.global_position.x, 2070.0, "Sam must cross +2048 boundary cleanly")
	assert_gt(vx_right, 50.0, "Sam velocity.x must stay positive crossing +2048")
	assert_false(is_nan(vx_right), "Sam velocity.x must not be NaN")

	# Cross -2048 smoothly
	sam.global_position = Vector2(-2015.0, 0.0)
	await step_physics_frames(3)
	sam.global_position.y = _find_clear_y_across_x_band(s3, -2220.0, -1990.0)
	InputSim.press_action("move_left")
	for _i: int in range(3):
		_keep_sam_healthy(s3)
		await step_physics_frames(12)
	var vx_left: float = sam.velocity.x
	InputSim.release_action("move_left")
	assert_lt(sam.global_position.x, -2070.0, "Sam must cross -2048 boundary cleanly")
	assert_lt(vx_left, -50.0, "Sam velocity.x must stay negative crossing -2048")
	assert_false(is_nan(vx_left))

	# Verify extreme ±5000 floor coverage & free motion
	for extreme_x: float in [-5000.0, 5000.0]:
		sam.global_position = Vector2(extreme_x, 0.0)
		await step_physics_frames(4)
		sam.global_position.y = _find_clear_y_across_x_band(s3, extreme_x - 100.0, extreme_x + 100.0)
		var action: String = "move_left" if extreme_x < 0.0 else "move_right"
		var start_x: float = sam.global_position.x
		InputSim.press_action(action)
		await step_physics_frames(15)
		InputSim.release_action(action)
		assert_gt(absf(sam.global_position.x - start_x), 20.0, "Sam must move freely at extreme x=%.0f" % extreme_x)
		assert_eq(_count_populated_floor_cells_near_x(floor_map, sam.global_position.x), 21,
			"FloorTileMap must be fully populated around extreme x=%.0f" % extreme_x)


# ==============================================================================
# 2. Chunk window recycles floor & obstacles with bounded footprint
# ==============================================================================

func test_t2_s3_r1_02_chunk_window_recycles_floor_and_obstacles_with_bounded_footprint() -> void:
	var s3: Node2D = await _mount_s3_ready()
	if s3 == null:
		return
	var sam: SamPlayer = s3.get("sam") as SamPlayer
	var floor_map: TileMapLayer = s3.get_node_or_null("World/FloorTileMap") as TileMapLayer
	var obs_root: Node = s3.get_node_or_null("World/Obstacles")
	assert_not_null(sam)
	assert_not_null(floor_map)
	assert_not_null(obs_root)
	if sam == null or floor_map == null or obs_root == null:
		return

	var initial_cells: int = floor_map.get_used_cells().size()
	var initial_obs: int = obs_root.get_child_count()
	assert_gt(initial_cells, 0)

	sam.global_position = Vector2(4096.0, 0.0)
	_keep_sam_healthy(s3)
	await step_physics_frames(4)
	assert_eq(_count_populated_floor_cells_near_x(floor_map, 4096.0), 21, "Sand cells must populate around x=+4096")

	sam.global_position = Vector2(-4096.0, 0.0)
	_keep_sam_healthy(s3)
	await step_physics_frames(4)
	assert_eq(_count_populated_floor_cells_near_x(floor_map, -4096.0), 21, "Sand cells must populate around x=-4096")

	var origin_cell: Vector2i = floor_map.local_to_map(floor_map.to_local(Vector2.ZERO))
	assert_eq(floor_map.get_cell_source_id(origin_cell), -1,
		"Distant x=0 floor cells must be recycled when Sam is at x=-4096")
	assert_lte(floor_map.get_used_cells().size(), maxi(initial_cells * 2, initial_cells + 128),
		"FloorTileMap cell count must remain bounded across chunk recycling")
	assert_lte(obs_root.get_child_count(), maxi(initial_obs * 2, initial_obs + 48),
		"World/Obstacles child count must remain bounded across chunk recycling")


# ==============================================================================
# 3. Diagonal wall-slide against y=±550 barriers at extreme X
# ==============================================================================

func test_t2_s3_r1_03_diagonal_wall_slide_at_y_550_edges_at_extreme_x() -> void:
	var s3: Node2D = await _mount_s3_ready()
	if s3 == null:
		return
	var sam: SamPlayer = s3.get("sam") as SamPlayer
	assert_not_null(sam)
	if sam == null:
		return

	# Top-left diagonal push at x=-3600
	sam.global_position = Vector2(-3600.0, -520.0)
	await step_physics_frames(3)
	var top_x: float = _find_clear_x_column(s3, -3600.0)
	sam.global_position = Vector2(top_x, -520.0)
	await step_physics_frames(2)

	InputSim.press_action("move_up")
	InputSim.press_action("move_left")
	for _i: int in range(3):
		_keep_sam_healthy(s3)
		await step_physics_frames(10)
	InputSim.release_action("move_up")
	InputSim.release_action("move_left")

	assert_gte(sam.global_position.y, -PLAYABLE_HALF_Y - 1.0, "Top barrier must hold under diagonal push at x=-3600")
	assert_lt(sam.global_position.x, top_x - 30.0, "Sam must slide left smoothly along top barrier at x=-3600")
	assert_false(is_nan(sam.velocity.x) or is_nan(sam.velocity.y))

	# Bottom-right diagonal push at x=+3600
	sam.global_position = Vector2(3600.0, 520.0)
	await step_physics_frames(3)
	var bot_x: float = _find_clear_x_column(s3, 3600.0)
	sam.global_position = Vector2(bot_x, 520.0)
	await step_physics_frames(2)

	InputSim.press_action("move_down")
	InputSim.press_action("move_right")
	for _i: int in range(3):
		_keep_sam_healthy(s3)
		await step_physics_frames(10)
	InputSim.release_action("move_down")
	InputSim.release_action("move_right")

	assert_lte(sam.global_position.y, PLAYABLE_HALF_Y + 1.0, "Bottom barrier must hold under diagonal push at x=+3600")
	assert_gt(sam.global_position.x, bot_x + 30.0, "Sam must slide right smoothly along bottom barrier at x=+3600")
	assert_false(is_nan(sam.velocity.x) or is_nan(sam.velocity.y))


# ==============================================================================
# 4. Clear (0, 0) spawn & anti-tunneling multi-frame push against all 3 obstacles
# ==============================================================================

func test_t2_s3_r2_01_clear_origin_spawn_and_anti_tunneling_against_all_three_obstacles() -> void:
	var s3: Node2D = await _mount_s3_ready()
	if s3 == null:
		return
	var sam: SamPlayer = s3.get("sam") as SamPlayer
	var obs_root: Node = s3.get_node_or_null("World/Obstacles")
	assert_not_null(sam)
	assert_not_null(obs_root)
	if sam == null or obs_root == null:
		return

	# Origin (0,0) spawn area must be unobstructed
	var origin_zone: Rect2 = Rect2(Vector2(-32.0, -32.0), Vector2(64.0, 64.0))
	for child: Node in obs_root.get_children():
		if child is StaticBody2D:
			assert_false(_get_body_rect(child as StaticBody2D).intersects(origin_zone),
				"Spawn origin (0,0) must remain unobstructed by obstacles")

	var tested_count: int = 0
	for token: String in REQUIRED_OBSTACLE_TOKENS:
		var obs: StaticBody2D = null
		for sample_x: float in [0.0, 512.0, -512.0, 1024.0, -1024.0, 1536.0, -1536.0, 2048.0]:
			sam.global_position = Vector2(sample_x, 0.0)
			await step_physics_frames(3)
			obs = _find_obstacle_by_token(obs_root, token)
			if obs != null:
				break
		assert_not_null(obs, "Must locate obstacle '%s' for anti-tunneling check" % token)
		if obs == null:
			continue
		tested_count += 1
		var rect: Rect2 = _get_body_rect(obs)
		var cardinal_pushes: Array[Dictionary] = [
			{"action": "move_right", "start": Vector2(rect.position.x - SAM_RADIUS - 8.0, obs.global_position.y), "axis": "x", "sign": 1.0},
			{"action": "move_left", "start": Vector2(rect.position.x + rect.size.x + SAM_RADIUS + 8.0, obs.global_position.y), "axis": "x", "sign": -1.0},
			{"action": "move_down", "start": Vector2(obs.global_position.x, rect.position.y - SAM_RADIUS - 8.0), "axis": "y", "sign": 1.0},
			{"action": "move_up", "start": Vector2(obs.global_position.x, rect.position.y + rect.size.y + SAM_RADIUS + 8.0), "axis": "y", "sign": -1.0}
		]
		for push: Dictionary in cardinal_pushes:
			var action_name: String = str(push["action"])
			var start_pos: Vector2 = push["start"] as Vector2
			var axis: String = str(push["axis"])
			var dir_sign: float = float(push["sign"])
			sam.global_position = start_pos
			await step_physics_frames(2)

			InputSim.press_action(action_name)
			for _f: int in range(30):
				_keep_sam_healthy(s3)
				await step_physics_frames(1)
			InputSim.release_action(action_name)

			if axis == "x":
				if dir_sign > 0.0:
					assert_gt(sam.global_position.x, start_pos.x + 2.0,
						"Sam must move right into '%s' before stopping" % token)
					assert_lt(sam.global_position.x, obs.global_position.x,
						"Sam must not tunnel right through '%s'" % token)
				else:
					assert_lt(sam.global_position.x, start_pos.x - 2.0,
						"Sam must move left into '%s' before stopping" % token)
					assert_gt(sam.global_position.x, obs.global_position.x,
						"Sam must not tunnel left through '%s'" % token)
			else:
				if dir_sign > 0.0:
					assert_gt(sam.global_position.y, start_pos.y + 2.0,
						"Sam must move down into '%s' before stopping" % token)
					assert_lt(sam.global_position.y, obs.global_position.y,
						"Sam must not tunnel down through '%s'" % token)
				else:
					assert_lt(sam.global_position.y, start_pos.y - 2.0,
						"Sam must move up into '%s' before stopping" % token)
					assert_gt(sam.global_position.y, obs.global_position.y,
						"Sam must not tunnel up through '%s'" % token)
			assert_gt(sam.get_slide_collision_count(), 0,
				"Sam must register slide collision against '%s' (%s)" % [token, action_name])
			assert_false(is_nan(sam.global_position.x) or is_nan(sam.global_position.y))

	assert_eq(tested_count, 3, "All 3 obstacle types must pass anti-tunneling collision")


# ==============================================================================
# 5. Traffic wraps continuously across scroll & never collides with Sam
# ==============================================================================

func test_t2_s3_r3_01_traffic_scrolls_and_wraps_with_zero_collision_beneath_vehicles() -> void:
	var s3: Node2D = await _mount_s3_ready()
	if s3 == null:
		return
	var sam: SamPlayer = s3.get("sam") as SamPlayer
	var rs: RunState = s3.get("run_state") as RunState
	var world: Node = s3.get_node_or_null("World")
	assert_not_null(sam)
	assert_not_null(rs)
	assert_not_null(world)
	if sam == null or rs == null or world == null:
		return

	var all_nodes: Array[Node] = []
	_collect_nodes_recursive(world, all_nodes)
	var road_sprites: Array[Sprite2D] = []
	var initial_pos: Dictionary = {}
	for n: Node in all_nodes:
		if n is Sprite2D:
			var spr: Sprite2D = n as Sprite2D
			if spr.visible and spr.global_position.y < -610.0 and spr.global_position.y > -960.0 and not spr.name.contains("RoadStrip") and not spr.name.contains("Sidewalk"):
				road_sprites.append(spr)
				initial_pos[spr.get_instance_id()] = spr.global_position

	for _f: int in range(12):
		_keep_sam_healthy(s3)
		await step_physics_frames(10)

	var moving_vehicles: Array[Sprite2D] = []
	for spr: Sprite2D in road_sprites:
		if not is_instance_valid(spr):
			continue
		var id: int = spr.get_instance_id()
		if initial_pos.has(id):
			var prev: Vector2 = initial_pos[id] as Vector2
			if absf(spr.global_position.x - prev.x) > 10.0:
				moving_vehicles.append(spr)
				assert_lt(spr.global_position.y, -600.0)
				assert_gt(spr.global_position.y, -960.0)
				assert_false(is_nan(spr.global_position.x) or is_nan(spr.global_position.y))

	assert_gte(moving_vehicles.size(), 2, "At least 2 vehicles must move >10px over 120 frames")
	if moving_vehicles.is_empty():
		return

	# Teleport Sam far right to +4000 and verify vehicles wrap/follow Sam's visible road window
	sam.global_position = Vector2(4000.0, -538.0)
	_keep_sam_healthy(s3)
	await step_physics_frames(5)
	var near_count: int = 0
	for v: Sprite2D in moving_vehicles:
		if is_instance_valid(v) and absf(v.global_position.x - sam.global_position.x) < 1600.0:
			near_count += 1
	assert_gt(near_count, 0, "Moving vehicles must wrap/stay visible around Sam at x=+4000")

	# Place Sam directly beneath a passing vehicle's X at top playable edge and confirm zero damage
	var target_v: Sprite2D = moving_vehicles[0]
	rs.hp = rs.max_hp
	sam.global_position = Vector2(target_v.global_position.x, -538.0)
	for _f: int in range(6):
		await step_physics_frames(5)
	assert_false(sam.is_dead, "Sam must never die from overhead traffic")
	assert_almost_eq(rs.hp, rs.max_hp, 0.01, "Vehicles must deal zero collision damage to Sam")


# ==============================================================================
# 6. Ocean wave shader progression & AMOLED color filter compatibility
# ==============================================================================

func test_t2_s3_r3_02_ocean_wave_shader_progression_and_amoled_filter_compatibility() -> void:
	# Pass 1: AMOLED locked (color_amount = 0.0)
	assert_false(CampaignProgress.is_color_world_unlocked())
	var s3_mono: Node2D = await _mount_s3_ready()
	if s3_mono == null:
		return

	var overlay_mono: ColorRect = s3_mono.get_node_or_null("ColorFilterLayer/ColorOverlay") as ColorRect
	assert_not_null(overlay_mono)
	if overlay_mono != null and overlay_mono.material is ShaderMaterial:
		var omat: ShaderMaterial = overlay_mono.material as ShaderMaterial
		assert_almost_eq(float(omat.get_shader_parameter("color_amount")), 0.0, 0.01)
	var filter_layer: CanvasLayer = s3_mono.get_node_or_null("ColorFilterLayer") as CanvasLayer
	if filter_layer != null:
		assert_eq(filter_layer.layer, 5, "ColorFilterLayer must render above world ocean & road layers")

	var world_nodes: Array[Node] = []
	_collect_nodes_recursive(s3_mono.get_node_or_null("World"), world_nodes)
	var ocean_mat: ShaderMaterial = null
	for n: Node in world_nodes:
		if n is CanvasItem and (n as CanvasItem).material is ShaderMaterial:
			var is_lower: bool = (n is Node2D and (n as Node2D).global_position.y > 540.0) or (n is Control and ((n as Control).position.y + (n as Control).size.y) > 550.0)
			if is_lower:
				ocean_mat = (n as CanvasItem).material as ShaderMaterial
				break
	assert_not_null(ocean_mat, "Lower ocean must expose a ShaderMaterial")
	if ocean_mat != null and ocean_mat.shader != null:
		var p0: Variant = ocean_mat.get_shader_parameter("wave_phase")
		for _f: int in range(9):
			_keep_sam_healthy(s3_mono)
			await step_physics_frames(5)
		var p1: Variant = ocean_mat.get_shader_parameter("wave_phase")
		if typeof(p0) == TYPE_FLOAT and typeof(p1) == TYPE_FLOAT:
			assert_gt(float(p1), float(p0), "Ocean wave_phase must advance monotonically")
		else:
			assert_true(ocean_mat.shader.code.contains("TIME"), "Ocean shader must advance waves via TIME")

	s3_mono.queue_free()
	_mounted_nodes.erase(s3_mono)
	await step_process_frames(2)

	# Pass 2: AMOLED unlocked (color_amount = 1.0)
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "t2_s3_amoled")
	assert_true(CampaignProgress.is_color_world_unlocked())
	var s3_color: Node2D = await _mount_s3_ready()
	if s3_color == null:
		return
	var overlay_color: ColorRect = s3_color.get_node_or_null("ColorFilterLayer/ColorOverlay") as ColorRect
	assert_not_null(overlay_color)
	if overlay_color != null and overlay_color.material is ShaderMaterial:
		var omat2: ShaderMaterial = overlay_color.material as ShaderMaterial
		assert_almost_eq(float(omat2.get_shader_parameter("color_amount")), 1.0, 0.01)


# ==============================================================================
# 7. Zero false colliders inside road/vehicle and ocean zones
# ==============================================================================

func test_t2_s3_r3_03_zero_false_colliders_in_road_vehicles_and_ocean_zones() -> void:
	var s3: Node2D = await _mount_s3_ready()
	if s3 == null:
		return
	var sam: SamPlayer = s3.get("sam") as SamPlayer
	assert_not_null(sam)
	if sam == null:
		return

	var space_state: PhysicsDirectSpaceState2D = s3.get_world_2d().direct_space_state
	for sample_x: float in [-3000.0, 0.0, 3000.0]:
		sam.global_position = Vector2(sample_x, 0.0)
		await step_physics_frames(3)
		for road_y: float in [-760.0, -700.0]:
			var rq := PhysicsPointQueryParameters2D.new()
			rq.position = Vector2(sample_x, road_y)
			rq.collision_mask = 0xFFFFFFFF
			rq.collide_with_bodies = true
			rq.collide_with_areas = true
			assert_eq(space_state.intersect_point(rq, 4).size(), 0,
				"Road lane (%.0f, %.0f) must have 0 physics colliders" % [sample_x, road_y])
		for ocean_y: float in [660.0, 760.0, 860.0]:
			var oq := PhysicsPointQueryParameters2D.new()
			oq.position = Vector2(sample_x, ocean_y)
			oq.collision_mask = 0xFFFFFFFF
			oq.collide_with_bodies = true
			oq.collide_with_areas = true
			assert_eq(space_state.intersect_point(oq, 4).size(), 0,
				"Ocean zone (%.0f, %.0f) must have 0 physics colliders" % [sample_x, ocean_y])
