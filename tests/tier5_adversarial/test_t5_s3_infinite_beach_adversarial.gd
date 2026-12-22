extends TestBase

## Tier 5 Adversarial Hardening Tests — S3 Infinite Horizontal Beach Conversion
## Covers all 6 white-box gaps from gap_report.md:
##  - GAP-S3-01: _unload_chunk() evaluates is_instance_valid() before `is Node` on smashed BreakableProps (0 SCRIPT ERRORs, no leaked chunks/phantom rects)
##  - GAP-S3-02: _cull_far_offscreen_enemies() preserves/relocates Elites within active offscreen band & playable Y without losing EliteChest
##  - GAP-S3-03: EnemyBase.is_alive() false when detached/pooled & zero stale _enemy_grid entries on cull frame
##  - GAP-S3-04: _spawn_chaser_flock(10) clamps Y inside [-550, +550] and spawns outside _get_visible_world_rect() at zoom=0.65
##  - GAP-S3-05: Smashed BreakableProps stay depleted per chunk across unload/reload (no infinite respawn exploit)
##  - GAP-S3-06: Single-frame fposmod traffic wrap on >1920px jumps, symmetric spawn plaza across chunks -1 & 0,
##               extreme X (±50,000) zoom=0.65 spawn/pickup/scenery, 40+ rapid seam thrashes, 100+ chunk traversal, and (1,1) boardwalk exclusion

const S3_SCENE: String = "res://missions/s3_danang_beach.tscn"


func _mount_s3_clean() -> S3DanangBeachMission:
	var s3 := mount_scene(S3_SCENE) as S3DanangBeachMission
	assert_not_null(s3, "S3DanangBeachMission must mount cleanly")
	if s3 == null:
		return null
	await step_physics_frames(3)
	var dlg := s3.get("_dialogue_box") as CanvasLayer
	if dlg != null and dlg.visible:
		dlg.call("_finish_dialogue", false)
		await step_process_frames(2)
	if s3.sam != null:
		s3.sam.set_attacks_enabled(false)
	s3.set("_spawn_timer", 999.0)
	s3.set("_chaser_flock_timer", 999.0)
	# Sync to physics_frame boundary so subsequent single-frame awaits execute 1 full _physics_process tick
	await step_physics_frames(1)
	return s3


# ==============================================================================
# GAP-S3-01 & GAP-S3-05: Smashed Breakables Unload Safely & Do Not Respawn
# ==============================================================================

func test_t5_s3_01_smashed_breakables_unload_cleanly_without_respawn() -> void:
	var s3 := await _mount_s3_clean()
	if s3 == null:
		return

	var active_chunks: Dictionary = s3.get("_active_chunks") as Dictionary
	assert_eq(active_chunks.size(), 7, "Initial active window must hold 7 chunks [-3..+3]")
	assert_true(active_chunks.has(0))

	var chunk0: Dictionary = active_chunks[0] as Dictionary
	var chunk0_breakables: Array = chunk0.get("breakables", []) as Array
	assert_gt(chunk0_breakables.size(), 0, "Chunk 0 must spawn at least 1 BreakableProp")

	for prop_var: Variant in chunk0_breakables:
		assert_true(is_instance_valid(prop_var))
		var prop := prop_var as BreakableProp
		assert_true(prop.take_damage(9999.0), "BreakableProp must shatter under lethal damage")
	await step_process_frames(3)

	for prop_var: Variant in chunk0_breakables:
		assert_false(is_instance_valid(prop_var), "Smashed BreakableProp must be freed after queue_free()")

	# Walk >= 4 chunks right (+2560), then >= 10 chunks left (-2560), then back to 0
	s3.sam.global_position = Vector2(2560.0, 0.0)
	await step_physics_frames(4)
	assert_eq(active_chunks.size(), 7, "Active chunk count must stay 7 at x=+2560 after smashing chunk 0 breakables")
	assert_false(active_chunks.has(0), "Chunk 0 must be cleanly erased from _active_chunks")

	# Confirm no phantom collision obstacle rects from chunk 0 remain
	var col_obs: Array = s3.get("_collision_obstacles") as Array
	for r_var: Variant in col_obs:
		var r: Rect2 = r_var as Rect2
		assert_false(r.position.x >= 0.0 and r.end.x <= 512.0,
			"Unloaded chunk 0 obstacle rect %s must not linger in _collision_obstacles" % str(r))

	# Verify FloorTileMap updated to +2560 and cleared at 0
	assert_ne(s3.floor_tile_map.get_cell_source_id(Vector2i(40, 0)), -1, "Floor tiles must exist at x=+2560")
	assert_eq(s3.floor_tile_map.get_cell_source_id(Vector2i(0, 0)), -1, "Unloaded chunk 0 floor tiles must be erased")

	s3.sam.global_position = Vector2(-2560.0, 0.0)
	await step_physics_frames(4)
	assert_eq(active_chunks.size(), 7, "Active chunk count must stay 7 at x=-2560")
	assert_ne(s3.floor_tile_map.get_cell_source_id(Vector2i(-40, 0)), -1, "Floor tiles must exist at x=-2560")

	s3.sam.global_position = Vector2(0.0, 0.0)
	await step_physics_frames(4)
	assert_eq(active_chunks.size(), 7, "Active chunk count must stay 7 upon returning to x=0")
	assert_true(active_chunks.has(0))
	assert_ne(s3.floor_tile_map.get_cell_source_id(Vector2i(0, 0)), -1, "Floor tiles must reload at x=0")

	# GAP-S3-05: Smashed breakables in chunk 0 must NOT respawn on reload
	var chunk0_reloaded: Dictionary = active_chunks[0] as Dictionary
	var reloaded_breakables: Array = chunk0_reloaded.get("breakables", []) as Array
	assert_eq(reloaded_breakables.size(), 0, "Smashed breakables in chunk 0 must remain depleted after unload/reload")
	for node: Node in get_tree().get_nodes_in_group("breakables"):
		if is_instance_valid(node) and node is Node2D:
			var bx: float = (node as Node2D).global_position.x
			assert_false(bx >= 0.0 and bx < 512.0, "No respawned BreakableProp may exist inside depleted chunk 0")

	# Partial smash test: smash only 1 crate in a 2-crate chunk, verify the unbroken crate returns while smashed one does not
	var partial_cx: int = -999
	for cx_offset: int in range(1, 20):
		s3.sam.global_position = Vector2(float(cx_offset) * 512.0 + 256.0, 0.0)
		await step_physics_frames(2)
		if active_chunks.has(cx_offset):
			var cdata: Dictionary = active_chunks[cx_offset] as Dictionary
			var brks: Array = cdata.get("breakables", []) as Array
			if brks.size() == 2:
				partial_cx = cx_offset
				(brks[0] as BreakableProp).take_damage(9999.0)
				await step_process_frames(3)
				break
	assert_ne(partial_cx, -999, "Expected to find a 2-breakable chunk for partial depletion test")
	if partial_cx != -999:
		s3.sam.global_position = Vector2(float(partial_cx + 8) * 512.0, 0.0)
		await step_physics_frames(3)
		assert_false(active_chunks.has(partial_cx))
		s3.sam.global_position = Vector2(float(partial_cx) * 512.0 + 256.0, 0.0)
		await step_physics_frames(3)
		var reloaded_partial: Array = (active_chunks[partial_cx] as Dictionary).get("breakables", []) as Array
		assert_eq(reloaded_partial.size(), 1, "Only the unsmashed crate should reload in partial_cx")


# ==============================================================================
# GAP-S3-02: Elite Survival / Relocation Across >1350px Horizontal Travel
# ==============================================================================

func test_t5_s3_02_elite_relocates_instead_of_culling_across_far_travel() -> void:
	var s3 := await _mount_s3_clean()
	if s3 == null:
		return

	var golem_data: EnemyData = CampaignCatalog.get_enemy("enemy_danang_golem")
	assert_not_null(golem_data)
	var elite: EnemyBase = s3.spawn_pooled_enemy(golem_data, Vector2(400.0, 0.0))
	assert_not_null(elite)
	elite.set_elite(true)
	assert_true(elite.is_elite())
	s3.set("_elites_spawned_count", int(s3.get("_max_elites_per_map")))

	elite.take_damage(15.0, Vector2.ZERO)
	var hp_before_travel: float = elite.hp
	assert_gt(hp_before_travel, 0.0)

	# Travel > 1350px away (Sam at +2000 while elite was at +400 -> distance 1600px)
	s3.sam.global_position = Vector2(2000.0, 0.0)
	s3.sam.velocity = Vector2(210.0, 0.0)
	await step_physics_frames(3)

	assert_true(is_instance_valid(elite), "Elite must NOT be freed when Sam travels >1350px")
	assert_true(elite.is_inside_tree(), "Elite must remain in SceneTree after far travel")
	assert_true(elite.is_alive(), "Elite must remain alive after relocation")
	assert_true(elite.is_elite(), "Elite flag must remain intact after relocation")
	assert_almost_eq(elite.hp, hp_before_travel, 0.01, "Relocated Elite must preserve current HP")
	assert_lte(absf(elite.global_position.x - s3.sam.global_position.x), 1350.0,
		"Relocated Elite must be brought within active offscreen band near Sam")
	assert_lte(absf(elite.global_position.y), 502.0,
		"Relocated Elite Y must remain inside playable beach bounds")

	var vis_rect: Rect2 = s3.call("_get_visible_world_rect") as Rect2
	assert_false(vis_rect.has_point(elite.global_position), "Relocated Elite should appear outside visible camera rect")

	# Killing the relocated Elite must still drop EliteChest
	var pickups_before: int = s3.pickups_root.get_child_count()
	elite.take_damage(999999.0, Vector2.ZERO)
	await step_process_frames(2)
	var found_chest: Node = find_node_by_scene_fragment(s3, "elite_chest")
	assert_not_null(found_chest, "Killing relocated Elite must still spawn EliteChest")
	assert_gt(s3.pickups_root.get_child_count(), pickups_before)


# ==============================================================================
# GAP-S3-03: Pooled Enemy is_alive() == false & Clean Same-Frame _enemy_grid
# ==============================================================================

func test_t5_s3_03_pooled_enemy_is_alive_false_and_clean_same_frame_grid() -> void:
	var s3 := await _mount_s3_clean()
	if s3 == null:
		return

	var crab_data: EnemyData = CampaignCatalog.get_enemy("enemy_danang_crab")
	assert_not_null(crab_data)
	var crab: EnemyBase = s3.spawn_pooled_enemy(crab_data, Vector2(1450.0, 0.0))
	assert_not_null(crab)
	assert_true(crab.is_alive(), "Active in-tree EnemyBase must report is_alive() == true")

	# Step 1 physics frame: pre-grid culling runs before _rebuild_enemy_grid()
	await step_physics_frames(1)

	assert_false(crab.is_inside_tree(), "Far-offscreen normal enemy at x=1450 must be released to pool")
	assert_false(crab.is_alive(), "Detached pooled EnemyBase must report is_alive() == false")
	assert_false(crab.take_damage(50.0), "Detached pooled EnemyBase must reject take_damage()")

	var grid: SpatialGrid = s3.get("_enemy_grid") as SpatialGrid
	assert_not_null(grid)
	var near_culled: Array = grid.query_radius(Vector2(1450.0, 0.0), 400.0)
	assert_false(near_culled.has(crab), "Culled enemy must NOT remain in _enemy_grid on the cull physics frame")
	for item: Variant in grid.query_radius(Vector2.ZERO, 20000.0):
		assert_false(item is EnemyBase, "No EnemyBase should remain in _enemy_grid after culling the sole enemy")
		assert_true(item is Node and (item as Node).is_inside_tree(), "Every remaining _enemy_grid entry must be inside SceneTree")

	# Direct release_to_pool() + reacquire check
	var crab2: EnemyBase = s3.spawn_pooled_enemy(crab_data, Vector2(300.0, 0.0))
	assert_true(crab2.is_alive())
	crab2.release_to_pool()
	assert_false(crab2.is_inside_tree())
	assert_false(crab2.is_alive(), "Directly released pooled enemy must immediately report is_alive() == false")


# ==============================================================================
# GAP-S3-04: _spawn_chaser_flock Y-Containment & Off-Screen X at Zoom Out 0.35
# ==============================================================================

func test_t5_s3_04_chaser_flock_y_bounds_and_offscreen_at_zoom_out() -> void:
	var s3 := await _mount_s3_clean()
	if s3 == null:
		return

	s3.run_state.temp_modifiers["camera_zoom_out"] = 0.35
	s3.sam.invalidate_stats_cache()
	s3.sam.call("_apply_camera_zoom")
	assert_almost_eq(s3.sam.camera.zoom.x, 0.65, 0.01)

	for test_pos: Vector2 in [Vector2(0.0, -538.0), Vector2(3000.0, 538.0), Vector2(-3000.0, -538.0)]:
		for c: Node in s3.enemies_root.get_children():
			if c is EnemyBase:
				(c as EnemyBase).release_to_pool()
		await step_process_frames(1)

		s3.sam.global_position = test_pos
		await step_physics_frames(2)
		var vis_rect: Rect2 = s3.call("_get_visible_world_rect") as Rect2

		s3.call("_spawn_chaser_flock", 10)
		var spawned_flock: Array[EnemyBase] = []
		for c: Node in s3.enemies_root.get_children():
			if c is EnemyBase and is_instance_valid(c):
				spawned_flock.append(c as EnemyBase)
		assert_eq(spawned_flock.size(), 10, "Flock at %s must spawn all 10 drones" % str(test_pos))

		for drone: EnemyBase in spawned_flock:
			assert_lte(absf(drone.global_position.y), 550.0,
				"Flock drone Y=%.2f at Sam=%s must stay inside [-550, +550]" % [drone.global_position.y, str(test_pos)])
			assert_false(vis_rect.has_point(drone.global_position),
				"Flock drone %s must spawn outside visible rect %s at zoom=0.65" % [str(drone.global_position), str(vis_rect)])


# ==============================================================================
# GAP-S3-06 (Part 1 & 2): Single-Frame Traffic Wrap & Symmetric Spawn Plaza
# ==============================================================================

func test_t5_s3_05_single_frame_traffic_wrap_and_symmetric_spawn_plaza() -> void:
	var s3 := await _mount_s3_clean()
	if s3 == null:
		return

	# Check symmetric spawn plaza around (0,0) across both chunk -1 and chunk 0
	var obs_root: Node = s3.get_node_or_null("World/Obstacles")
	assert_not_null(obs_root)
	for child: Node in obs_root.get_children():
		if child is StaticBody2D:
			var sb := child as StaticBody2D
			if sb.name == "TopBeachBoundary" or sb.name == "BottomBeachBoundary":
				continue
			if sb.is_in_group("breakables"):
				assert_false(absf(sb.global_position.x) < 240.0 and absf(sb.global_position.y) < 150.0,
					"Breakable at %s violates symmetric spawn plaza" % str(sb.global_position))
			else:
				assert_false(absf(sb.global_position.x) < 260.0 and absf(sb.global_position.y) < 160.0,
					"Obstacle at %s violates symmetric spawn plaza across chunks -1 and 0" % str(sb.global_position))

	# Single-frame traffic wrap on large >1920px teleport jumps
	var vehicles: Array = s3.get("_traffic_vehicles") as Array
	assert_gt(vehicles.size(), 0)
	for jump_x: float in [3500.0, -8500.0, 50000.0, -50000.0]:
		s3.sam.global_position = Vector2(jump_x, 0.0)
		await step_physics_frames(1)
		for v_var: Variant in vehicles:
			var v: Dictionary = v_var as Dictionary
			var spr := v.get("sprite") as Sprite2D
			assert_not_null(spr)
			assert_lte(absf(spr.position.x - jump_x), S3DanangBeachMission.TRAFFIC_WRAP_HALF_X + 25.0,
				"Vehicle %s must wrap into visible road band in 1 physics frame after jump to x=%.0f" % [spr.name, jump_x])


# ==============================================================================
# GAP-S3-06 (Part 3): Extreme X Zoom-Out Spawning/Pickup, Seam Thrashing & Boardwalk Exclusion
# ==============================================================================

func test_t5_s3_06_extreme_x_zoom_out_seam_thrashing_leak_and_boardwalk() -> void:
	var s3 := await _mount_s3_clean()
	if s3 == null:
		return

	s3.run_state.temp_modifiers["camera_zoom_out"] = 0.35
	s3.sam.invalidate_stats_cache()
	s3.sam.call("_apply_camera_zoom")
	assert_almost_eq(s3.sam.camera.zoom.x, 0.65, 0.01)

	var road_strip := s3.get("_road_strip") as Sprite2D
	var sidewalk_strip := s3.get("_sidewalk_strip") as Sprite2D
	var ocean_shore := s3.get("_ocean_shore_sprite") as Sprite2D
	assert_not_null(road_strip)
	assert_not_null(sidewalk_strip)
	assert_not_null(ocean_shore)

	for extreme_pos: Vector2 in [Vector2(50000.0, -538.0), Vector2(-50000.0, 538.0)]:
		s3.sam.global_position = extreme_pos
		await step_physics_frames(3)
		var vis_rect: Rect2 = s3.call("_get_visible_world_rect") as Rect2
		var obs_rects: Array = s3.get("_obstacle_rects") as Array

		assert_almost_eq(road_strip.global_position.x, extreme_pos.x, 1.0)
		assert_almost_eq(sidewalk_strip.global_position.x, extreme_pos.x, 1.0)
		assert_almost_eq(ocean_shore.global_position.x, extreme_pos.x, 1.0)

		for _i: int in range(30):
			var sp: Vector2 = s3.call("_find_safe_spawn_position") as Vector2
			assert_lte(absf(sp.y), 550.0, "Extreme X spawn %s must remain inside [-550, +550]" % str(sp))
			assert_false(vis_rect.has_point(sp), "Extreme X spawn %s must stay outside vis_rect at zoom=0.65" % str(sp))
			for obs: Rect2 in obs_rects:
				assert_false(obs.has_point(sp), "Extreme X spawn %s must not overlap obstacle %s" % [str(sp), str(obs)])

	# Trigger S3BeamPickup at x = -50000
	s3.run_state.elapsed_time = s3.mission_data.antenna_spawn_time + 1.0
	await step_physics_frames(2)
	var beam := find_node_by_scene_fragment(s3, "s3_beam_pickup") as S3BeamPickup
	assert_not_null(beam, "S3BeamPickup must spawn near x=-50000")
	if beam != null:
		assert_lt(absf(beam.global_position.x - (-50000.0)), 1000.0)
		assert_lte(absf(beam.global_position.y), 550.0)

	# Rapid chunk-seam thrashing (44 crossings across 0.0 and -512.0 seams)
	s3.sam.global_position = Vector2.ZERO
	await step_physics_frames(2)
	for step_i: int in range(22):
		s3.sam.global_position = Vector2(-0.1 if (step_i % 2 == 0) else 0.1, 0.0)
		await step_physics_frames(1)
	for step_j: int in range(22):
		s3.sam.global_position = Vector2(-512.1 if (step_j % 2 == 0) else -511.9, 0.0)
		await step_physics_frames(1)

	# 100+ chunk traversal (0 -> +105 chunks) & verify EnemyBase._obstacle_rects reference stays synced
	var crab := s3.spawn_pooled_enemy(CampaignCatalog.get_enemy("enemy_danang_crab"), Vector2(200.0, 0.0))
	assert_not_null(crab)
	assert_eq(crab.get("_obstacle_rects"), s3.get("_collision_obstacles"))
	# Cross chunk 1 boundary while crab remains within cull distance so chunk load/unload mutates _collision_obstacles in-place
	s3.sam.global_position = Vector2(600.0, 0.0)
	await step_physics_frames(2)
	assert_true(crab.is_inside_tree())
	assert_eq(crab.get("_obstacle_rects"), s3.get("_collision_obstacles"),
		"EnemyBase._obstacle_rects typed array must stay synchronized in-place across chunk updates")

	for cx_step: int in range(0, 106, 2):
		s3.sam.global_position = Vector2(float(cx_step) * 512.0 + 128.0, 0.0)
		await step_physics_frames(1)
	await step_process_frames(3)

	var active_chunks: Dictionary = s3.get("_active_chunks") as Dictionary
	assert_eq(active_chunks.size(), 7, "100+ chunk traversal must keep exactly 7 active chunks")
	assert_lte(s3.obstacles_root.get_child_count(), 49,
		"World/Obstacles child count must remain bounded to 7 active chunks * max 7 nodes/chunk (no node leaks across 100+ chunk traversal)")

	# Verify zero (1,1) boardwalk tiles placed in any active chunk on FloorTileMap
	var boardwalk_count: int = 0
	for cell: Vector2i in s3.floor_tile_map.get_used_cells():
		if s3.floor_tile_map.get_cell_atlas_coords(cell) == Vector2i(1, 1):
			boardwalk_count += 1
	assert_eq(boardwalk_count, 0, "Boardwalk tile (1,1) must never appear in S3 beach FloorTileMap")
