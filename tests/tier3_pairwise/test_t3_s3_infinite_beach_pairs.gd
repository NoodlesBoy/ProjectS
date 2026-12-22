extends TestBase

## Tier 3 Pairwise Combinatorial Tests — S3 Infinite Horizontal Beach Conversion (7 tests)
## Covers feature pairs across R1–R4:
## 1. Infinite X scroll + FloorTileMap chunks + Camera2D limits
## 2. Exact 1100px Y bounds + vertical camera reveal + distant X (+4000)
## 3. Three new beach obstacles + Sam collision + old S3 removal across [-4000, +4000]
## 4. Upper sidewalk/road traffic + infinite scroll + zero collision at x=0 and x=-3000
## 5. Lower ocean wave animation + AMOLED color filter (0.0 & 1.0)
## 6. Unbounded X enemy spawning/pursuit across ±2048 + offscreen culling
## 7. Reachable S3BeamPickup spawn & SBeamWeapon combat at distant x=-3200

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


func _mount_s3_ready(disable_attacks: bool = true) -> Node2D:
	var s3: Node2D = mount_scene(S3_SCENE) as Node2D
	assert_not_null(s3, "S3 scene must mount cleanly")
	if s3 == null:
		return null
	await step_physics_frames(3)
	await _clear_modals_and_pause(s3)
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


func _find_s_beam_weapon(sam: Node) -> Node:
	if sam == null:
		return null
	var prop: Variant = sam.get("s_beam_weapon")
	if prop is Node:
		return prop as Node
	var by_name: Node = sam.get_node_or_null("SBeamWeapon")
	if by_name != null:
		return by_name
	for child: Node in sam.get_children():
		var sc: Variant = child.get_script()
		if sc is Script and (sc as Script).resource_path.to_lower().contains("s_beam"):
			return child
	return null


# ==============================================================================
# Pair 1: Infinite X scroll + FloorTileMap chunks + Camera2D limits
# ==============================================================================

func test_t3_s3_01_infinite_scroll_x_pairs_with_floor_chunks_and_camera_limits() -> void:
	var s3: Node2D = await _mount_s3_ready()
	if s3 == null:
		return
	var sam: SamPlayer = s3.get("sam") as SamPlayer
	var floor_map: TileMapLayer = s3.get_node_or_null("World/FloorTileMap") as TileMapLayer
	var wall_map: TileMapLayer = s3.get_node_or_null("World/WallTileMap") as TileMapLayer
	assert_not_null(sam)
	assert_not_null(floor_map)
	if sam == null or floor_map == null:
		return

	if sam.camera != null:
		assert_lte(sam.camera.limit_left, -1000000)
		assert_gte(sam.camera.limit_right, 1000000)
	if wall_map != null:
		assert_eq(wall_map.get_used_cells().size(), 0, "WallTileMap must not block horizontal scrolling")

	for target_x: float in [-3000.0, -2048.0, 0.0, 2048.0, 3000.0]:
		sam.global_position = Vector2(target_x - 30.0, 0.0)
		await step_physics_frames(3)
		sam.global_position = Vector2(target_x - 30.0, _find_clear_y_at_x(s3, target_x))
		InputSim.press_action("move_right")
		for _f: int in range(2):
			_keep_sam_healthy(s3)
			await step_physics_frames(12)
		InputSim.release_action("move_right")
		assert_gt(sam.global_position.x, target_x, "Sam must traverse past x=%.0f" % target_x)

		for dx: int in range(-4, 5):
			for sy: float in [-448.0, 0.0, 448.0]:
				var cell: Vector2i = floor_map.local_to_map(floor_map.to_local(Vector2(sam.global_position.x + float(dx) * 64.0, sy)))
				assert_ne(floor_map.get_cell_source_id(cell), -1,
					"FloorTileMap must have sand cell near (%.0f, %.0f)" % [sam.global_position.x, sy])


# ==============================================================================
# Pair 2: Vertical 1100px bounds + Camera2D reveal at distant X (+4000)
# ==============================================================================

func test_t3_s3_02_vertical_y_1100_bounds_pair_with_camera_reveal_and_distant_x() -> void:
	var s3: Node2D = await _mount_s3_ready()
	if s3 == null:
		return
	var sam: SamPlayer = s3.get("sam") as SamPlayer
	assert_not_null(sam)
	if sam == null or sam.camera == null:
		return
	var cam: Camera2D = sam.camera
	assert_lt(cam.limit_top, -550)
	assert_gt(cam.limit_bottom, 550)

	var vp_h: float = s3.get_viewport_rect().size.y
	if vp_h < 100.0:
		vp_h = 960.0
	var vis_half_h: float = (vp_h * 0.5) / maxf(cam.zoom.y, 0.01)

	for anchor_x: float in [0.0, 4000.0]:
		sam.global_position = Vector2(anchor_x, 0.0)
		await step_physics_frames(3)
		var clear_x: float = _find_clear_x_column(s3, anchor_x)

		sam.global_position = Vector2(clear_x, -470.0)
		InputSim.press_action("move_up")
		for _i: int in range(4):
			_keep_sam_healthy(s3)
			await step_physics_frames(12)
		InputSim.release_action("move_up")
		var y_top: float = sam.global_position.y
		if cam.has_method("reset_smoothing"):
			cam.reset_smoothing()
		if cam.has_method("force_update_scroll"):
			cam.force_update_scroll()
		await step_process_frames(4)
		var top_vis_y: float = cam.get_screen_center_position().y - vis_half_h

		sam.global_position = Vector2(clear_x, 470.0)
		InputSim.press_action("move_down")
		for _i: int in range(4):
			_keep_sam_healthy(s3)
			await step_physics_frames(12)
		InputSim.release_action("move_down")
		var y_bot: float = sam.global_position.y
		if cam.has_method("reset_smoothing"):
			cam.reset_smoothing()
		if cam.has_method("force_update_scroll"):
			cam.force_update_scroll()
		await step_process_frames(4)
		var bot_vis_y: float = cam.get_screen_center_position().y + vis_half_h

		assert_almost_eq((y_bot - y_top) + SAM_RADIUS * 2.0, 1100.0, 8.0,
			"Playable Y height must stay 1100px at x=%.0f" % anchor_x)
		assert_lt(top_vis_y, -654.0, "Top edge at x=%.0f must reveal road above y=-654" % anchor_x)
		assert_gt(bot_vis_y, 650.0, "Bottom edge at x=%.0f must reveal ocean below y=+650" % anchor_x)


# ==============================================================================
# Pair 3: Three beach obstacles + Sam collision + old S3 obstacle removal
# ==============================================================================

func test_t3_s3_03_three_beach_obstacles_pair_with_sam_collision_and_old_s3_removal() -> void:
	var s3: Node2D = await _mount_s3_ready()
	if s3 == null:
		return
	var sam: SamPlayer = s3.get("sam") as SamPlayer
	var obs_root: Node = s3.get_node_or_null("World/Obstacles")
	assert_not_null(sam)
	assert_not_null(obs_root)
	if sam == null or obs_root == null:
		return

	var rendered_paths: Array[String] = []
	var seen_chunk_x: Dictionary = {}
	for sample_x: float in [-4000.0, -2500.0, -1024.0, 0.0, 1024.0, 2500.0, 4000.0]:
		sam.global_position = Vector2(sample_x, 0.0)
		_keep_sam_healthy(s3)
		await step_physics_frames(3)
		_collect_rendered_textures(s3, rendered_paths)
		for token: String in REQUIRED_OBSTACLE_TOKENS:
			if not seen_chunk_x.has(token):
				var found: StaticBody2D = _find_obstacle_by_token(obs_root, token)
				if found != null:
					seen_chunk_x[token] = sample_x

	assert_gt(rendered_paths.size(), 0, "Must collect rendered textures across [-4000, +4000]")
	for forbidden: String in FORBIDDEN_S3_TOKENS:
		assert_false(rendered_paths.any(func(p: String) -> bool: return p.contains(forbidden)),
			"Old S3 asset '%s' must not appear across [-4000, +4000]" % forbidden)

	for token: String in REQUIRED_OBSTACLE_TOKENS:
		assert_true(seen_chunk_x.has(token), "Must spawn '%s' across S3 chunks" % token)
		if not seen_chunk_x.has(token):
			continue
		sam.global_position = Vector2(float(seen_chunk_x[token]), 0.0)
		await step_physics_frames(3)
		var obs: StaticBody2D = _find_obstacle_by_token(obs_root, token)
		assert_not_null(obs, "Obstacle '%s' must exist at chunk x=%.0f" % [token, float(seen_chunk_x[token])])
		if obs == null:
			continue
		assert_true((obs.collision_layer & 1) != 0, "Obstacle '%s' must collide on world layer 1" % token)
		var rect: Rect2 = _get_body_rect(obs)
		var start_x: float = rect.position.x - SAM_RADIUS - 10.0
		sam.global_position = Vector2(start_x, obs.global_position.y)
		await step_physics_frames(2)
		InputSim.press_action("move_right")
		for _f: int in range(25):
			_keep_sam_healthy(s3)
			await step_physics_frames(1)
		InputSim.release_action("move_right")
		assert_gt(sam.global_position.x, start_x + 2.0, "Sam must move right into '%s' before stopping" % token)
		assert_lt(sam.global_position.x, obs.global_position.x, "Sam must be blocked by '%s'" % token)
		assert_gt(sam.get_slide_collision_count(), 0, "Sam must register slide collision against '%s'" % token)


# ==============================================================================
# Pair 4: Upper road/traffic + infinite scroll + zero collision at x=0 and x=-3000
# ==============================================================================

func test_t3_s3_04_upper_road_traffic_pairs_with_infinite_scroll_and_zero_collision() -> void:
	var s3: Node2D = await _mount_s3_ready()
	if s3 == null:
		return
	var sam: SamPlayer = s3.get("sam") as SamPlayer
	var world: Node = s3.get_node_or_null("World")
	assert_not_null(sam)
	assert_not_null(world)
	if sam == null or world == null:
		return

	var space_state: PhysicsDirectSpaceState2D = s3.get_world_2d().direct_space_state
	for anchor_x: float in [0.0, -3000.0]:
		sam.global_position = Vector2(anchor_x, -538.0)
		_keep_sam_healthy(s3)
		await step_physics_frames(4)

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

		var moving_count: int = 0
		for spr: Sprite2D in road_sprites:
			if not is_instance_valid(spr):
				continue
			var id: int = spr.get_instance_id()
			if pos_t0.has(id) and absf(spr.global_position.x - (pos_t0[id] as Vector2).x) > 1.5:
				moving_count += 1
				assert_false(_has_collision_ancestor_or_descendant(spr, world))
				var q := PhysicsPointQueryParameters2D.new()
				q.position = spr.global_position
				q.collision_mask = 0xFFFFFFFF
				q.collide_with_bodies = true
				q.collide_with_areas = true
				assert_eq(space_state.intersect_point(q, 4).size(), 0)
		assert_gte(moving_count, 2, "At least 2 moving non-colliding vehicles must appear near x=%.0f" % anchor_x)


# ==============================================================================
# Pair 5: Lower ocean wave animation + AMOLED color filter
# ==============================================================================

func test_t3_s3_05_lower_ocean_wave_animation_pairs_with_amoled_color_shader() -> void:
	for unlocked: bool in [false, true]:
		if unlocked:
			CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "t3_s3_amoled")
		var s3: Node2D = await _mount_s3_ready()
		if s3 == null:
			return

		var overlay: ColorRect = s3.get_node_or_null("ColorFilterLayer/ColorOverlay") as ColorRect
		assert_not_null(overlay)
		if overlay != null and overlay.material is ShaderMaterial:
			var expected_amt: float = 1.0 if unlocked else 0.0
			assert_almost_eq(float((overlay.material as ShaderMaterial).get_shader_parameter("color_amount")), expected_amt, 0.01)

		var world_nodes: Array[Node] = []
		_collect_nodes_recursive(s3.get_node_or_null("World"), world_nodes)
		var ocean_mat: ShaderMaterial = null
		for n: Node in world_nodes:
			if n is CanvasItem and (n as CanvasItem).visible and (n as CanvasItem).material is ShaderMaterial:
				var is_lower: bool = (n is Node2D and (n as Node2D).global_position.y > 540.0) or (n is Control and ((n as Control).position.y + (n as Control).size.y) > 550.0)
				if is_lower:
					ocean_mat = (n as CanvasItem).material as ShaderMaterial
					break
		assert_not_null(ocean_mat, "Ocean ShaderMaterial must exist when AMOLED unlocked=%s" % str(unlocked))
		if ocean_mat != null and ocean_mat.shader != null:
			var p0: Variant = ocean_mat.get_shader_parameter("wave_phase")
			await step_physics_frames(30)
			var p1: Variant = ocean_mat.get_shader_parameter("wave_phase")
			if typeof(p0) == TYPE_FLOAT and typeof(p1) == TYPE_FLOAT:
				assert_gt(float(p1), float(p0))
			else:
				assert_true(ocean_mat.shader.code.contains("TIME"))

		s3.queue_free()
		_mounted_nodes.erase(s3)
		await step_process_frames(2)


# ==============================================================================
# Pair 6: Unbounded X enemy spawning, pursuit across ±2048 & offscreen culling
# ==============================================================================

func test_t3_s3_06_unbounded_x_enemy_spawning_pursuit_and_offscreen_culling() -> void:
	var s3: Node2D = await _mount_s3_ready()
	if s3 == null:
		return
	var rng: RandomNumberGenerator = s3.get("_rng") as RandomNumberGenerator
	if rng != null:
		rng.seed = 30601
	var sam: SamPlayer = s3.get("sam") as SamPlayer
	var enemies_root: Node = s3.get("enemies_root") as Node
	assert_not_null(sam)
	assert_not_null(enemies_root)
	if sam == null or enemies_root == null:
		return

	# Move Sam far past +2048 and let wave spawner create enemies around x=+3500
	sam.global_position = Vector2(3500.0, 0.0)
	for _tick: int in range(90):
		_keep_sam_healthy(s3)
		await step_physics_frames(2)
		if enemies_root.get_child_count() >= 3:
			break

	assert_gt(enemies_root.get_child_count(), 0, "Wave spawner must spawn enemies near Sam at x=+3500")
	var target_sam_pos := Vector2(3500.0, _find_clear_y_at_x(s3, 3500.0))
	var far_right_enemies: int = 0
	var sample_enemy: Node2D = null
	var fallback_enemy: Node2D = null
	for child: Node in enemies_root.get_children():
		if child is Node2D and is_instance_valid(child) and not bool(child.get("_flock_flyby")):
			var eb := child as Node2D
			var ex: float = eb.global_position.x
			if ex > 2200.0:
				far_right_enemies += 1
				if fallback_enemy == null:
					fallback_enemy = eb
				if sample_enemy == null and eb.global_position.distance_to(target_sam_pos) > 80.0:
					sample_enemy = eb
	if sample_enemy == null:
		sample_enemy = fallback_enemy
	assert_gt(far_right_enemies, 0, "Enemies must spawn beyond old +2048 arena boundary near Sam")

	# Confirm pursuit along X without clamping back to +2048
	if sample_enemy != null:
		var start_pos: Vector2 = sample_enemy.global_position
		sam.global_position = target_sam_pos
		var start_dist: float = start_pos.distance_to(sam.global_position)
		for _f: int in range(45):
			_keep_sam_healthy(s3)
			await step_physics_frames(1)
		if is_instance_valid(sample_enemy):
			assert_gt(sample_enemy.global_position.x, 2048.0, "Enemy pursuit must not clamp back inside ±2048")
			assert_gt(sample_enemy.global_position.distance_to(start_pos), 15.0, "Enemy must actively move toward Sam at x=+3500")
			assert_lt(sample_enemy.global_position.distance_to(sam.global_position), start_dist - 10.0, "Enemy must close distance toward Sam beyond +2048")
			assert_ne(sample_enemy.global_position.x, start_pos.x, "Enemy X must advance toward Sam at x=+3500")

	# Move Sam far away to x=-3500 and verify far-offscreen enemies near +3500 are culled/recycled
	sam.global_position = Vector2(-3500.0, 0.0)
	for _f: int in range(6):
		_keep_sam_healthy(s3)
		await step_physics_frames(5)

	var stranded_at_plus_3500: int = 0
	for child: Node in enemies_root.get_children():
		if child is Node2D and is_instance_valid(child):
			var ex: float = (child as Node2D).global_position.x
			if ex > 1500.0:
				stranded_at_plus_3500 += 1
	assert_eq(stranded_at_plus_3500, 0,
		"Enemies left far offscreen near +3500 must be culled/recycled when Sam is at -3500")


# ==============================================================================
# Pair 7: Reachable S3BeamPickup & SBeamWeapon combat at distant x=-3200
# ==============================================================================

func test_t3_s3_07_s3_beam_pickup_and_s_beam_combat_at_distant_x() -> void:
	var s3: Node2D = await _mount_s3_ready(false)
	if s3 == null:
		return
	var sam: SamPlayer = s3.get("sam") as SamPlayer
	var rs: RunState = s3.get("run_state") as RunState
	var md: MissionData = s3.get("mission_data") as MissionData
	var enemies_root: Node = s3.get("enemies_root") as Node
	assert_not_null(sam)
	assert_not_null(rs)
	assert_not_null(enemies_root)
	if sam == null or rs == null or enemies_root == null:
		return

	sam.global_position = Vector2(-3200.0, 0.0)
	await step_physics_frames(3)
	sam.global_position.y = _find_clear_y_at_x(s3, -3200.0)

	var spawn_t: float = md.antenna_spawn_time if md != null else 42.0
	rs.elapsed_time = maxf(rs.elapsed_time, spawn_t + 1.0)
	rs.kills = maxi(rs.kills, 25)
	await step_physics_frames(5)
	await _clear_modals_and_pause(s3)

	var pickup: Node2D = find_node_by_scene_fragment(s3, "s3_beam_pickup") as Node2D
	assert_not_null(pickup, "S3BeamPickup must spawn when threshold is met at distant x=-3200")
	if pickup == null:
		return
	assert_lt(absf(pickup.global_position.x - sam.global_position.x), 2000.0,
		"S3BeamPickup must spawn reachable relative to Sam's distant X (-3200)")
	assert_lte(absf(pickup.global_position.y), PLAYABLE_HALF_Y,
		"S3BeamPickup must spawn inside playable [-550, +550] Y beach band")

	# Collect pickup
	sam.global_position = pickup.global_position + Vector2(-24.0, 0.0)
	await step_physics_frames(2)
	InputSim.press_action("move_right")
	for _i: int in range(15):
		_keep_sam_healthy(s3)
		await step_physics_frames(1)
		if not is_instance_valid(pickup):
			break
	InputSim.release_action("move_right")
	if is_instance_valid(pickup):
		pickup.global_position = sam.global_position
		await step_physics_frames(4)
	await _clear_modals_and_pause(s3)

	assert_true(CampaignProgress.has_permanent_upgrade("perm_s3_s_beam"), "S3BeamPickup must unlock perm_s3_s_beam")
	assert_true(rs.is_weapon_unlocked("weapon_s_beam"), "S-Beam weapon must activate mid-run")

	var s_beam: Node = _find_s_beam_weapon(sam)
	assert_not_null(s_beam, "SamPlayer must expose SBeamWeapon")
	if s_beam == null:
		return
	var cw: Variant = sam.get("crowbar_weapon")
	if cw is Node:
		(cw as Node).set("attacks_enabled", false)

	var crab: EnemyBase = load("res://actors/enemies/enemy_base.tscn").instantiate() as EnemyBase
	enemies_root.add_child(crab)
	crab.global_position = sam.global_position + Vector2(64.0, 0.0)
	var crab_data: EnemyData = CampaignCatalog.get_enemy("enemy_danang_crab")
	assert_not_null(crab_data)
	if crab_data == null:
		return
	crab.setup(crab_data, sam)
	var hp_before: float = crab.hp
	var dmg_before: float = rs.damage_dealt
	s_beam.set("_cooldown_timer", 0.01)
	await step_physics_frames(60)
	assert_true(not is_instance_valid(crab) or not crab.is_alive() or crab.hp < hp_before,
		"SBeamWeapon must damage enemy at distant x=-3200")
	assert_gt(rs.damage_dealt, dmg_before)
