extends TestBase

## Tier 1 Feature Tests — S3 Infinite Horizontal Beach Conversion (8 tests)
## Covers R1–R4 opaque-box contracts:
## - Infinite horizontal scroll + continuous FloorTileMap & no left/right walls
## - Exact 1100px playable Y span ([-550, +550]) + Camera2D limits & vertical reveal
## - Three colliding beach obstacles (chair, swim ring, palm) & removal of old S3 obstacles
## - Upper sidewalk/road with non-colliding moving vehicles & lower ocean with wave shader
## - res://assets/ & .import hygiene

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
	assert_false(get_tree().paused, "S3 must unpause after dismissing startup dialogue")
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
		var test_rect: Rect2 = Rect2(Vector2(x_pos - 100.0, cy - 28.0), Vector2(200.0, 56.0))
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
	var offsets: Array[float] = [0.0, 80.0, -80.0, 160.0, -160.0, 240.0, -240.0, 320.0, -320.0]
	for dx: float in offsets:
		var cx: float = anchor_x + dx
		var blocked: bool = false
		for child: Node in obs_root.get_children():
			if child is StaticBody2D:
				var sb: StaticBody2D = child as StaticBody2D
				if absf(sb.global_position.y) > PLAYABLE_HALF_Y - 12.0:
					continue
				var r: Rect2 = _get_body_rect(sb)
				if r.position.x <= cx + 24.0 and (r.position.x + r.size.x) >= cx - 24.0:
					blocked = true
					break
		if not blocked:
			return cx
	return anchor_x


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


func _collect_nodes_recursive(root: Node, out_nodes: Array[Node]) -> void:
	if root == null:
		return
	out_nodes.append(root)
	for child: Node in root.get_children():
		_collect_nodes_recursive(child, out_nodes)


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
		if not (child is StaticBody2D):
			continue
		if child.is_in_group("breakables"):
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


func _assert_floor_tiles_around_sam(floor_map: TileMapLayer, sam_x: float, label: String) -> void:
	assert_not_null(floor_map, "World/FloorTileMap must exist")
	if floor_map == null:
		return
	var populated: int = 0
	var checked: int = 0
	for dx: int in range(-4, 5):
		for sample_y: float in [-448.0, 0.0, 448.0]:
			var world_pt: Vector2 = Vector2(sam_x + float(dx) * 64.0, sample_y)
			var cell: Vector2i = floor_map.local_to_map(floor_map.to_local(world_pt))
			checked += 1
			if floor_map.get_cell_source_id(cell) != -1:
				populated += 1
	assert_eq(populated, checked, "%s: FloorTileMap must continuously cover Sam's X=%.1f (got %d/%d)" % [label, sam_x, populated, checked])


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
# 1. Infinite horizontal movement & continuous FloorTileMap
# ==============================================================================

func test_t1_s3_r1_01_infinite_horizontal_scroll_continuous_sand_and_no_side_walls() -> void:
	var s3: Node2D = await _mount_s3_ready()
	if s3 == null:
		return
	var sam: SamPlayer = s3.get("sam") as SamPlayer
	var floor_map: TileMapLayer = s3.get_node_or_null("World/FloorTileMap") as TileMapLayer
	assert_not_null(sam)
	assert_not_null(floor_map)
	if sam == null or floor_map == null:
		return

	var floor_tex_paths: Array[String] = []
	_collect_rendered_textures(floor_map, floor_tex_paths)
	assert_true(floor_tex_paths.any(func(p: String) -> bool: return p.contains("dn_beach_floor_tile")),
		"FloorTileMap must use dn_beach_floor_tile texture")
	_assert_floor_tiles_around_sam(floor_map, 0.0, "Origin")

	# Move continuously right past old +2048 arena boundary to > +2500
	var right_lane_y: float = _find_clear_y_at_x(s3, 2100.0)
	sam.global_position = Vector2(2020.0, right_lane_y)
	await step_physics_frames(3)
	right_lane_y = _find_clear_y_at_x(s3, 2100.0)
	sam.global_position = Vector2(2020.0, right_lane_y)

	InputSim.press_action("move_right")
	for _step: int in range(3):
		_keep_sam_healthy(s3)
		await step_physics_frames(15)
	InputSim.release_action("move_right")
	assert_gt(sam.global_position.x, 2120.0, "Sam must cross past old +2048 right wall without stopping")

	# Probe deeper right at +2900 -> +3000+
	sam.global_position = Vector2(2900.0, _find_clear_y_at_x(s3, 2950.0))
	await step_physics_frames(3)
	sam.global_position.y = _find_clear_y_at_x(s3, 2950.0)
	InputSim.press_action("move_right")
	for _step: int in range(3):
		_keep_sam_healthy(s3)
		await step_physics_frames(15)
	InputSim.release_action("move_right")
	assert_gt(sam.global_position.x, 3000.0, "Sam must continue moving right past +3000px")
	_assert_floor_tiles_around_sam(floor_map, sam.global_position.x, "FarRight")

	# Move continuously left past old -2048 arena boundary to < -3000
	sam.global_position = Vector2(-2020.0, _find_clear_y_at_x(s3, -2100.0))
	await step_physics_frames(3)
	sam.global_position.y = _find_clear_y_at_x(s3, -2100.0)
	InputSim.press_action("move_left")
	for _step: int in range(3):
		_keep_sam_healthy(s3)
		await step_physics_frames(15)
	InputSim.release_action("move_left")
	assert_lt(sam.global_position.x, -2120.0, "Sam must cross past old -2048 left wall without stopping")

	sam.global_position = Vector2(-2900.0, _find_clear_y_at_x(s3, -2950.0))
	await step_physics_frames(3)
	sam.global_position.y = _find_clear_y_at_x(s3, -2950.0)
	InputSim.press_action("move_left")
	for _step: int in range(3):
		_keep_sam_healthy(s3)
		await step_physics_frames(15)
	InputSim.release_action("move_left")
	assert_lt(sam.global_position.x, -3000.0, "Sam must continue moving left past -3000px")
	_assert_floor_tiles_around_sam(floor_map, sam.global_position.x, "FarLeft")


# ==============================================================================
# 2. Exact 1100px playable Y span & Camera2D limits
# ==============================================================================

func test_t1_s3_r1_02_playable_y_span_exactly_1100px_and_camera_limits() -> void:
	var s3: Node2D = await _mount_s3_ready()
	if s3 == null:
		return
	var sam: SamPlayer = s3.get("sam") as SamPlayer
	assert_not_null(sam)
	if sam == null:
		return

	var clear_x: float = _find_clear_x_column(s3, 0.0)
	sam.global_position = Vector2(clear_x, -460.0)
	await step_physics_frames(2)

	InputSim.press_action("move_up")
	for _i: int in range(5):
		_keep_sam_healthy(s3)
		await step_physics_frames(12)
	InputSim.release_action("move_up")
	var y_top_center: float = sam.global_position.y

	sam.global_position = Vector2(clear_x, 460.0)
	await step_physics_frames(2)
	InputSim.press_action("move_down")
	for _i: int in range(5):
		_keep_sam_healthy(s3)
		await step_physics_frames(12)
	InputSim.release_action("move_down")
	var y_bottom_center: float = sam.global_position.y

	assert_gte(y_top_center, -PLAYABLE_HALF_Y - 1.0, "Sam must stop at top edge y=-550 (center ~-538)")
	assert_lte(y_top_center, -530.0, "Sam must be able to reach upper beach edge near y=-538")
	assert_lte(y_bottom_center, PLAYABLE_HALF_Y + 1.0, "Sam must stop at bottom edge y=+550 (center ~+538)")
	assert_gte(y_bottom_center, 530.0, "Sam must be able to reach lower beach edge near y=+538")

	var playable_height: float = (y_bottom_center - y_top_center) + SAM_RADIUS * 2.0
	assert_almost_eq(playable_height, 1100.0, 8.0, "Playable beach vertical corridor must equal 1100px")

	var cam: Camera2D = sam.camera
	assert_not_null(cam, "SamPlayer must expose Camera2D")
	if cam != null:
		assert_lte(cam.limit_left, -1000000, "Camera limit_left must be unbounded for infinite horizontal scroll")
		assert_gte(cam.limit_right, 1000000, "Camera limit_right must be unbounded for infinite horizontal scroll")
		assert_lt(cam.limit_top, -550, "Camera limit_top must exceed -550 to reveal sidewalk/road")
		assert_gt(cam.limit_bottom, 550, "Camera limit_bottom must exceed +550 to reveal ocean")


# ==============================================================================
# 3. Vertical camera reveal at top and bottom edges
# ==============================================================================

func test_t1_s3_r1_03_vertical_camera_reveal_shows_road_at_top_and_ocean_at_bottom() -> void:
	var s3: Node2D = await _mount_s3_ready()
	if s3 == null:
		return
	var sam: SamPlayer = s3.get("sam") as SamPlayer
	assert_not_null(sam)
	if sam == null or sam.camera == null:
		return
	var cam: Camera2D = sam.camera
	var vp_h: float = s3.get_viewport_rect().size.y
	if vp_h < 100.0:
		vp_h = 960.0
	var vis_half_h: float = (vp_h * 0.5) / maxf(cam.zoom.y, 0.01)

	var clear_x: float = _find_clear_x_column(s3, 0.0)
	sam.global_position = Vector2(clear_x, -538.0)
	if cam.has_method("reset_smoothing"):
		cam.reset_smoothing()
	if cam.has_method("force_update_scroll"):
		cam.force_update_scroll()
	await step_process_frames(6)
	await step_physics_frames(4)
	var top_cam_center_y: float = cam.get_screen_center_position().y
	var top_visible_y: float = top_cam_center_y - vis_half_h

	sam.global_position = Vector2(clear_x, 538.0)
	if cam.has_method("reset_smoothing"):
		cam.reset_smoothing()
	if cam.has_method("force_update_scroll"):
		cam.force_update_scroll()
	await step_process_frames(6)
	await step_physics_frames(4)
	var bot_cam_center_y: float = cam.get_screen_center_position().y
	var bot_visible_y: float = bot_cam_center_y + vis_half_h

	assert_lt(top_cam_center_y, -200.0, "Camera screen center must shift upward near top edge")
	assert_lt(top_visible_y, -654.0, "Top edge camera view must reveal sidewalk & road above y=-654")
	assert_gt(bot_cam_center_y, 200.0, "Camera screen center must shift downward near bottom edge")
	assert_gt(bot_visible_y, 650.0, "Bottom edge camera view must reveal ocean below y=+650")


# ==============================================================================
# 4. Three new colliding obstacles (beach chair, swim ring, palm)
# ==============================================================================

func test_t1_s3_r2_01_three_new_beach_obstacles_present_and_block_sam() -> void:
	var s3: Node2D = await _mount_s3_ready()
	if s3 == null:
		return
	var sam: SamPlayer = s3.get("sam") as SamPlayer
	var obs_root: Node = s3.get_node_or_null("World/Obstacles")
	assert_not_null(sam)
	assert_not_null(obs_root)
	if sam == null or obs_root == null:
		return

	var found_chunk_x: Dictionary = {}
	for sample_x: float in [0.0, 512.0, -512.0, 1024.0, -1024.0, 1536.0, -1536.0, 2048.0, -2048.0, 2560.0]:
		sam.global_position = Vector2(sample_x, 0.0)
		_keep_sam_healthy(s3)
		await step_physics_frames(3)
		for token: String in REQUIRED_OBSTACLE_TOKENS:
			if not found_chunk_x.has(token):
				var candidate: StaticBody2D = _find_obstacle_by_token(obs_root, token)
				if candidate != null:
					found_chunk_x[token] = sample_x
		if found_chunk_x.size() == REQUIRED_OBSTACLE_TOKENS.size():
			break

	for token: String in REQUIRED_OBSTACLE_TOKENS:
		assert_true(found_chunk_x.has(token), "S3 World/Obstacles must spawn obstacle with texture '%s'" % token)
		if not found_chunk_x.has(token):
			continue
		sam.global_position = Vector2(float(found_chunk_x[token]), 0.0)
		await step_physics_frames(3)
		var obs: StaticBody2D = _find_obstacle_by_token(obs_root, token)
		assert_not_null(obs, "Obstacle '%s' must exist near Sam" % token)
		if obs == null:
			continue
		var rect: Rect2 = _get_body_rect(obs)
		var start_x: float = rect.position.x - SAM_RADIUS - 10.0
		sam.global_position = Vector2(start_x, obs.global_position.y)
		await step_physics_frames(2)

		InputSim.press_action("move_right")
		for _f: int in range(25):
			_keep_sam_healthy(s3)
			await step_physics_frames(1)
		InputSim.release_action("move_right")

		assert_gt(sam.global_position.x, start_x + 2.0,
			"Sam must advance toward obstacle '%s' before stopping" % token)
		assert_lt(sam.global_position.x, obs.global_position.x,
			"Obstacle '%s' must block Sam's rightward movement on move_and_slide()" % token)
		assert_gt(sam.get_slide_collision_count(), 0,
			"Sam must register slide collision against '%s'" % token)


# ==============================================================================
# 5. Old S3 obstacles & S3-only assets removed
# ==============================================================================

func test_t1_s3_r2_02_old_s3_obstacles_and_assets_removed() -> void:
	var s3: Node2D = await _mount_s3_ready()
	if s3 == null:
		return
	var sam: SamPlayer = s3.get("sam") as SamPlayer
	assert_not_null(sam)
	if sam == null:
		return

	var rendered_paths: Array[String] = []
	for sample_x: float in [-1536.0, 0.0, 1536.0]:
		sam.global_position = Vector2(sample_x, 0.0)
		await step_physics_frames(3)
		_collect_rendered_textures(s3, rendered_paths)

	assert_gt(rendered_paths.size(), 0, "S3 must collect rendered textures before forbidden-asset audit")
	for token: String in FORBIDDEN_S3_TOKENS:
		var has_token: bool = rendered_paths.any(func(p: String) -> bool: return p.contains(token))
		assert_false(has_token, "Old S3 asset '%s' must not be rendered in S3" % token)

	var wall_map: TileMapLayer = s3.get_node_or_null("World/WallTileMap") as TileMapLayer
	if wall_map != null:
		assert_eq(wall_map.get_used_cells().size(), 0, "Old static WallTileMap must have 0 cells in infinite S3")

	var s3_tscn_txt: String = FileAccess.get_file_as_string("res://missions/s3_danang_beach.tscn")
	var s3_gd_txt: String = FileAccess.get_file_as_string("res://missions/s3_danang_beach.gd")
	assert_false(s3_tscn_txt.is_empty(), "s3_danang_beach.tscn must be readable and non-empty")
	assert_false(s3_gd_txt.is_empty(), "s3_danang_beach.gd must be readable and non-empty")
	for token: String in FORBIDDEN_S3_TOKENS:
		assert_false(s3_tscn_txt.contains(token), "s3_danang_beach.tscn must not reference old S3 asset '%s'" % token)
		assert_false(s3_gd_txt.contains(token), "s3_danang_beach.gd must not reference old S3 asset '%s'" % token)

	var asset_files: Array[String] = []
	_collect_files_recursive("res://assets", asset_files, [])
	assert_gt(asset_files.size(), 0, "res://assets must contain files during deleted-asset check")
	for af: String in asset_files:
		assert_false(af.contains("dn_umbrella_prop"), "Deleted S3-only asset dn_umbrella_prop must not exist in assets/: %s" % af)
		assert_false(af.contains("dn_beach_wall_tile"), "Deleted S3-only asset dn_beach_wall_tile must not exist in assets/: %s" % af)


# ==============================================================================
# 6. Upper sidewalk, road & moving non-colliding vehicles
# ==============================================================================

func test_t1_s3_r3_01_upper_sidewalk_road_and_moving_non_colliding_vehicles() -> void:
	var s3: Node2D = await _mount_s3_ready()
	if s3 == null:
		return
	var world: Node = s3.get_node_or_null("World")
	assert_not_null(world)
	if world == null:
		return

	var all_world_nodes: Array[Node] = []
	_collect_nodes_recursive(world, all_world_nodes)

	var upper_visuals: int = 0
	var road_sprites: Array[Sprite2D] = []
	for n: Node in all_world_nodes:
		if not (n is CanvasItem):
			continue
		var ci: CanvasItem = n as CanvasItem
		if not ci.visible:
			continue
		if n is Node2D:
			var n2d: Node2D = n as Node2D
			if n2d.global_position.y < -550.0 and n2d.global_position.y > -1200.0:
				if n is Sprite2D or n is TextureRect or n is Polygon2D or n is ColorRect:
					upper_visuals += 1
				if n is Sprite2D and n2d.global_position.y < -610.0 and n2d.global_position.y > -960.0:
					var spr_road: Sprite2D = n as Sprite2D
					if not spr_road.name.contains("RoadStrip") and not spr_road.name.contains("Sidewalk"):
						road_sprites.append(spr_road)
		elif n is Control:
			var ctrl: Control = n as Control
			if ctrl.position.y < -550.0 and ctrl.position.y > -1200.0:
				upper_visuals += 1

	assert_gt(upper_visuals, 0, "Sidewalk & road visual nodes must exist above y=-550")

	var pos_before: Dictionary = {}
	for spr: Sprite2D in road_sprites:
		pos_before[spr.get_instance_id()] = spr.global_position

	for _f: int in range(6):
		_keep_sam_healthy(s3)
		await step_physics_frames(5)

	var moving_vehicles: Array[Sprite2D] = []
	var space_state: PhysicsDirectSpaceState2D = s3.get_world_2d().direct_space_state
	for spr: Sprite2D in road_sprites:
		if not is_instance_valid(spr):
			continue
		var id: int = spr.get_instance_id()
		if pos_before.has(id):
			var prev: Vector2 = pos_before[id] as Vector2
			if absf(spr.global_position.x - prev.x) > 1.5:
				moving_vehicles.append(spr)
				assert_false(_has_collision_ancestor_or_descendant(spr, world),
					"Moving vehicle %s must not have any CollisionObject2D ancestor or descendant" % spr.name)
				var q := PhysicsPointQueryParameters2D.new()
				q.position = spr.global_position
				q.collision_mask = 0xFFFFFFFF
				q.collide_with_bodies = true
				q.collide_with_areas = true
				var hits: Array[Dictionary] = space_state.intersect_point(q, 8)
				assert_eq(hits.size(), 0, "Vehicle position %s must have zero physics colliders" % str(spr.global_position))

	assert_gte(moving_vehicles.size(), 2, "At least 2 non-colliding vehicles must move continuously along the road")


# ==============================================================================
# 7. Lower ocean & gentle lapping wave animation
# ==============================================================================

func test_t1_s3_r3_02_lower_ocean_and_gentle_wave_animation() -> void:
	var s3: Node2D = await _mount_s3_ready()
	if s3 == null:
		return
	var world: Node = s3.get_node_or_null("World")
	assert_not_null(world)
	if world == null:
		return

	var all_world_nodes: Array[Node] = []
	_collect_nodes_recursive(world, all_world_nodes)

	var ocean_shader_nodes: Array[CanvasItem] = []
	for n: Node in all_world_nodes:
		if not (n is CanvasItem):
			continue
		var ci: CanvasItem = n as CanvasItem
		if not ci.visible or not (ci.material is ShaderMaterial):
			continue
		var in_lower_band: bool = false
		if n is Node2D and (n as Node2D).global_position.y > 540.0:
			in_lower_band = true
		elif n is Control and ((n as Control).position.y + (n as Control).size.y) > 550.0:
			in_lower_band = true
		if in_lower_band:
			ocean_shader_nodes.append(ci)

	assert_gt(ocean_shader_nodes.size(), 0, "Lower ocean region (y > +550) must render with an animated ShaderMaterial")
	if ocean_shader_nodes.is_empty():
		return

	var mat: ShaderMaterial = ocean_shader_nodes[0].material as ShaderMaterial
	assert_not_null(mat.shader, "Ocean ShaderMaterial must have a compiled Shader")
	if mat.shader == null:
		return

	var code: String = mat.shader.code
	var has_time_or_wave_param: bool = code.contains("TIME") or mat.shader.resource_path.contains("beach_waves")
	assert_true(has_time_or_wave_param, "Ocean shader must animate waves over time")

	# Verify shader uniforms & world ocean nodes remain valid across 30 frames
	var phase_before: Variant = mat.get_shader_parameter("wave_phase")
	for _f: int in range(6):
		_keep_sam_healthy(s3)
		await step_physics_frames(5)
	var phase_after: Variant = mat.get_shader_parameter("wave_phase")
	if typeof(phase_before) == TYPE_FLOAT and typeof(phase_after) == TYPE_FLOAT:
		assert_gt(float(phase_after), float(phase_before), "Ocean wave_phase parameter must advance over time")
	else:
		assert_true(code.contains("TIME"), "Ocean shader must advance waves via TIME when wave_phase is unset")
	assert_true(is_instance_valid(ocean_shader_nodes[0]) and ocean_shader_nodes[0].visible)


# ==============================================================================
# 8. Full res://assets/ & .import hygiene check
# ==============================================================================

func test_t1_s3_r4_01_assets_and_imports_hygiene() -> void:
	var asset_files: Array[String] = []
	_collect_files_recursive("res://assets", asset_files, [])
	assert_gt(asset_files.size(), 0, "res://assets must contain project assets")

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
			assert_true(FileAccess.file_exists(base_path), "Orphan .import file without base asset: %s" % af)
			continue
		if af.ends_with("ASSET_MANIFEST.md") or af.ends_with("OFL-Inter-LICENSE.txt") or af.ends_with("Galmuri-LICENSE.txt"):
			continue
		assert_true(FileAccess.file_exists(af + ".import"), "Missing .import sidecar for asset: %s" % af)
		assert_true(corpus.contains(af) or legacy_dynamic_bgm.has(af), "Unreferenced/unused asset in res://assets/: %s" % af)
