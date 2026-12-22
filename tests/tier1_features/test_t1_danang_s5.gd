extends TestBase

## Milestone 4 + Vertical Cầu Rồng Tests: Playable S5 Cầu Rồng Đà Nẵng (bounded vertical deck,
## side sidewalks/railings/Han River, two-lane road + crossable central median, telegraphed
## one-way vehicle hazards), S5Ip67Armor, DragonBridgeBoss, DragonFireWave, SceneRouter["s5"], and s5 -> s6 unlock.


func _dismiss_dialogue_if_visible(mission: Node) -> void:
	var dlg_box := mission.get("_dialogue_box") as CanvasLayer
	if dlg_box != null and dlg_box.visible:
		dlg_box.call("_finish_dialogue", false)
		await step_process_frames(2)


func _dismiss_showcase_if_visible(mission: Node) -> void:
	var sc := mission.get("_item_showcase") as CanvasLayer
	if sc != null and sc.visible:
		sc.call("dismiss")
		await step_process_frames(2)


func _unlock_up_to_s5(tag: String) -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", "evt_%s_s1" % tag)
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "evt_%s_s2" % tag)
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_%s_s3" % tag)
	CampaignProgress.claim_permanent_upgrade("perm_s4_gorilla_glass", "evt_%s_s4" % tag)
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	CampaignProgress.complete_mission("s3")
	CampaignProgress.complete_mission("s4")


func test_t1_s5_dragon_bridge_stage_landmarks_han_river_and_intro() -> void:
	_unlock_up_to_s5("t1_s5_stage")
	assert_true(CampaignProgress.is_mission_unlocked("s5"))

	var s5 := mount_scene("res://missions/s5_dragon_bridge.tscn") as S5DragonBridgeMission
	assert_not_null(s5)
	await step_process_frames(2)

	assert_eq(AudioManager.get_current_bgm_id(), "combat_danang")
	var dlg_box := s5.get("_dialogue_box") as CanvasLayer
	assert_true(dlg_box.visible, "S5 must open dlg_s5_dragon_bridge_intro on start")
	assert_true(UiInspector.find_all_text(dlg_box).contains("[Đề xuất tạm]"))
	await _dismiss_dialogue_if_visible(s5)
	assert_false(get_tree().paused)

	# Verify infinite vertical Cầu Rồng dimensions (y > x) synced with mission_data
	assert_true(s5._is_infinite_vertical(), "S5 must be infinite vertical scroll")
	assert_gt(s5._arena_playable_half.y, s5._arena_playable_half.x, "S5 playable bounds must be vertical (y > x)")
	assert_almost_eq(s5._arena_playable_half.x, 448.0, 0.1)
	assert_eq(s5._arena_playable_half, s5.mission_data.arena_half_size)

	# Verify camera limits expose left/right sidewalks, railings, and Han River + unbounded vertical span
	assert_lt(s5.sam.camera.limit_left, -int(s5._arena_playable_half.x))
	assert_gt(s5.sam.camera.limit_right, int(s5._arena_playable_half.x))
	assert_eq(s5.sam.camera.limit_left, -768)
	assert_eq(s5.sam.camera.limit_right, 768)
	assert_eq(s5.sam.camera.limit_top, -10000000)
	assert_eq(s5.sam.camera.limit_bottom, 10000000)

	# Verify vertical bridge deck + left/right railings + left/right Han River TileSet cells
	var floor_map := s5.get_node("World/FloorTileMap") as TileMapLayer
	var wall_map := s5.get_node("World/WallTileMap") as TileMapLayer
	assert_not_null(floor_map)
	assert_not_null(wall_map)
	assert_not_null(floor_map.tile_set.get_source(0), "Bridge floor TileSet source 0 must exist")
	assert_not_null(floor_map.tile_set.get_source(2), "Han River TileSet source 2 must exist")
	assert_eq(floor_map.get_cell_source_id(Vector2i(0, 0)), 0, "Center deck must use bridge floor tile")
	assert_eq(floor_map.get_cell_source_id(Vector2i(0, -12)), 0, "North vertical bridge deck must use bridge floor tile")
	assert_eq(floor_map.get_cell_source_id(Vector2i(0, 12)), 0, "South vertical bridge deck must use bridge floor tile")
	assert_eq(floor_map.get_cell_source_id(Vector2i(-10, 0)), 2, "Left side beyond railing must paint Han River water")
	assert_eq(floor_map.get_cell_source_id(Vector2i(10, 0)), 2, "Right side beyond railing must paint Han River water")
	assert_eq(wall_map.get_cell_source_id(Vector2i(-8, 0)), 1, "Left bridge edge must have railing wall tile")
	assert_eq(wall_map.get_cell_source_id(Vector2i(7, 0)), 1, "Right bridge edge must have railing wall tile")

	# Verify procedural two-lane road, sidewalks & undulating dragon arch overlay
	var deck_overlay := s5.get_node_or_null("World/BridgeDeckOverlay") as Node2D
	assert_not_null(deck_overlay, "BridgeDeckOverlay must render two-lane road, sidewalks & median")
	assert_eq(deck_overlay.z_index, -9)
	var dragon_overlay := s5.get_node_or_null("World/DragonArchOverlay") as Node2D
	assert_not_null(dragon_overlay, "DragonArchOverlay must render undulating golden dragon arch")
	assert_eq(dragon_overlay.z_index, 4)

	# Verify Cầu Rồng landmarks (Dragon Head, Dragon Arch, Bridge Lamp), pier touchdown vs high-arch crossings
	var obstacles := s5.get_node("World/Obstacles")
	var found_paths: Dictionary = {}
	for child: Node in obstacles.get_children():
		for sub: Node in child.get_children():
			if sub is Sprite2D and (sub as Sprite2D).texture != null:
				found_paths[(sub as Sprite2D).texture.resource_path] = true
	assert_true(found_paths.has("res://assets/sprites/dn_dragon_head_prop.png"), "Dragon Head landmark must be placed in S5")
	assert_true(found_paths.has("res://assets/sprites/dn_dragon_arch_prop.png"), "Dragon Arch landmark must be placed in S5")
	assert_true(found_paths.has("res://assets/sprites/dn_bridge_lamp_prop.png"), "Bridge Lamp landmark must be placed in S5")
	assert_false(s5._is_point_in_obstacle(Vector2.ZERO), "Center spawn (0, 0) under raised dragon arch must remain clear")
	assert_false(s5._is_point_in_obstacle(Vector2(-426.0, 160.0)), "Left sidewalk BridgeLamp must be decorative-only and not block movement")
	assert_false(s5._is_point_in_obstacle(Vector2(426.0, 160.0)), "Right sidewalk BridgeLamp must be decorative-only and not block movement")
	assert_true(s5._is_point_in_obstacle(Vector2(0.0, 360.0)), "Dragon touchdown pier at y=360 must block movement")
	for cy: float in [-720.0, 0.0, 720.0]:
		assert_false(s5._is_point_in_obstacle(Vector2(0.0, cy)), "High dragon arch crossing (0, %s) must stay walkable" % str(cy))
	for lane_x: float in [-304.0, -136.0, 136.0, 304.0]:
		for ly: float in [-1000.0, -500.0, 0.0, 500.0, 1000.0]:
			assert_false(s5._is_point_in_obstacle(Vector2(lane_x, ly)), "Road sub-lane (%s, %s) must remain unobstructed" % [str(lane_x), str(ly)])
	for lm: Vector2 in s5._armor_landmarks:
		assert_lte(absf(lm.x), s5._arena_playable_half.x - 40.0, "Armor landmark must fit inside vertical bridge width")
		assert_false(s5._is_point_in_obstacle(lm), "Armor landmark %s must not sit inside an obstacle" % str(lm))
	for vpath: String in [
		"res://assets/sprites/dn_s5_moto.png",
		"res://assets/sprites/dn_s5_car.png",
		"res://assets/sprites/dn_s5_bus.png",
		"res://assets/tiles/dn_s5_sidewalk_tile.png",
		"res://assets/tiles/dn_s5_road_tile.png",
		"res://assets/tiles/dn_s5_median_tile.png",
		"res://assets/sprites/dn_s5_dragon_body_arch.png"
	]:
		assert_true(ResourceLoader.exists(vpath), "Missing S5 sprite/tile asset: %s" % vpath)
	assert_not_null(s5.get_node_or_null("World/HanRiverFlowLeft"), "Animated Han River left strip must exist")
	assert_not_null(s5.get_node_or_null("World/HanRiverFlowRight"), "Animated Han River right strip must exist")


func test_t1_s5_periodic_vehicle_telegraph_and_one_way_lane_directions() -> void:
	_unlock_up_to_s5("t1_s5_traffic_dir")
	var s5 := mount_scene("res://missions/s5_dragon_bridge.tscn") as S5DragonBridgeMission
	assert_not_null(s5)
	await step_process_frames(2)
	await _dismiss_dialogue_if_visible(s5)

	s5.set("_spawn_timer", 999.0)
	s5.set("_chaser_flock_timer", 999.0)
	assert_eq(get_tree().get_nodes_in_group("bridge_vehicles").size(), 0, "No vehicles should spawn on frame 1")
	assert_eq(get_tree().get_nodes_in_group("bridge_vehicle_telegraphs").size(), 0, "No telegraphs should spawn on frame 1")

	# Trigger periodic lane timers naturally
	s5.set("_left_lane_timer", 0.02)
	s5.set("_right_lane_timer", 0.02)
	await step_physics_frames(4)

	var telegraphs := get_tree().get_nodes_in_group("bridge_vehicle_telegraphs")
	assert_eq(telegraphs.size(), 2, "Both left and right lanes must display telegraph warnings before vehicles enter")
	for tg: Node in telegraphs:
		assert_true(tg.is_in_group("combat_hazards"), "Telegraphs must join combat_hazards for cleanup")
	assert_eq(get_tree().get_nodes_in_group("bridge_vehicles").size(), 0, "Vehicles must wait for telegraph warning before entering")

	# Step past DEFAULT_TELEGRAPH_SEC (1.15s @ 60fps = ~69 frames -> step 78 frames)
	await step_physics_frames(78)

	var vehicles := get_tree().get_nodes_in_group("bridge_vehicles")
	assert_eq(vehicles.size(), 2, "Both telegraphs must transition into active vehicles")
	assert_eq(get_tree().get_nodes_in_group("enemy_projectiles").size(), 0, "Traffic vehicles must NOT join enemy_projectiles")

	var left_veh: S5TrafficVehicle = null
	var right_veh: S5TrafficVehicle = null
	for n: Node in vehicles:
		var v := n as S5TrafficVehicle
		assert_not_null(v)
		assert_true(v.is_in_group("combat_hazards"))
		assert_gt(absf(v.global_position.x), 52.0, "Vehicles must stay in lanes outside central median")
		if v.lane == S5DragonBridgeMission.LANE_LEFT:
			left_veh = v
		elif v.lane == S5DragonBridgeMission.LANE_RIGHT:
			right_veh = v

	assert_not_null(left_veh, "Left lane vehicle must spawn")
	assert_not_null(right_veh, "Right lane vehicle must spawn")
	assert_lt(left_veh.global_position.x, -52.0)
	assert_gt(right_veh.global_position.x, 52.0)
	assert_gt(left_veh.velocity.y, 0.0, "Left lane traffic must move downward (+Y)")
	assert_lt(right_veh.velocity.y, 0.0, "Right lane traffic must move upward (-Y)")

	var left_y0: float = left_veh.global_position.y
	var right_y0: float = right_veh.global_position.y
	await step_physics_frames(12)
	assert_gt(left_veh.global_position.y, left_y0 + 20.0, "Left lane vehicle must advance downward (+Y)")
	assert_lt(right_veh.global_position.y, right_y0 - 20.0, "Right lane vehicle must advance upward (-Y)")


func test_t1_s5_vehicle_collision_damages_sam_and_hazards_clear_cleanly() -> void:
	_unlock_up_to_s5("t1_s5_traffic_hit")
	var s5 := mount_scene("res://missions/s5_dragon_bridge.tscn") as S5DragonBridgeMission
	assert_not_null(s5)
	await step_process_frames(2)
	await _dismiss_dialogue_if_visible(s5)

	s5.sam.set_attacks_enabled(false)
	s5.set("_spawn_timer", 999.0)
	s5.set("_chaser_flock_timer", 999.0)
	s5.set_traffic_spawning_enabled(false)

	var tg := s5.spawn_bridge_vehicle_with_telegraph(S5DragonBridgeMission.LANE_LEFT, 0, "car", 0.25)
	assert_not_null(tg)
	await step_physics_frames(20)

	var vehicles := get_tree().get_nodes_in_group("bridge_vehicles")
	assert_eq(vehicles.size(), 1, "Telegraphed car must spawn after telegraph completes")
	var car := vehicles[0] as S5TrafficVehicle
	assert_not_null(car)

	# Place Sam directly in the car's downward path
	s5.sam.set("_invuln_timer", 0.0)
	s5.sam.global_position = Vector2(car.global_position.x, car.global_position.y + 44.0)
	var hp_before: float = s5.run_state.hp
	for _i: int in range(30):
		await step_physics_frames(1)
		if s5.run_state.hp < hp_before:
			break
	assert_lt(s5.run_state.hp, hp_before, "Colliding with an active bridge vehicle must damage Sam")

	# Also spawn a pending telegraph and verify clear_all_combat_hazards() removes both vehicles and telegraphs
	var extra_tg := s5.spawn_bridge_vehicle_with_telegraph(S5DragonBridgeMission.LANE_RIGHT, 1, "bus", 2.0)
	assert_not_null(extra_tg)
	assert_gte(get_tree().get_nodes_in_group("combat_hazards").size(), 2)
	s5.clear_all_combat_hazards()
	await step_process_frames(2)
	assert_eq(get_tree().get_nodes_in_group("bridge_vehicles").size(), 0)
	assert_eq(get_tree().get_nodes_in_group("bridge_vehicle_telegraphs").size(), 0)
	assert_eq(get_tree().get_nodes_in_group("combat_hazards").size(), 0)


func test_t1_s5_ip67_armor_pickup_live_stats_no_compound_and_showcase() -> void:
	_unlock_up_to_s5("t1_s5_armor")
	var s5 := mount_scene("res://missions/s5_dragon_bridge.tscn") as S5DragonBridgeMission
	assert_not_null(s5)
	await step_process_frames(2)
	await _dismiss_dialogue_if_visible(s5)

	# S4 (+15 max_hp, +1 armor) already claimed -> baseline 215 max_hp, 1.0 armor
	assert_almost_eq(s5.run_state.max_hp, 215.0, 0.01)
	assert_almost_eq(float(s5.run_state.get_computed_stats()["armor"]), 1.0, 0.01)

	# Trigger S5Ip67Armor spawn at antenna_spawn_time
	s5.run_state.elapsed_time = s5.mission_data.antenna_spawn_time + 0.5
	await step_physics_frames(3)
	var armor_pickup := find_node_by_scene_fragment(s5, "s5_ip67_armor") as S5Ip67Armor
	assert_not_null(armor_pickup, "S5Ip67Armor must spawn after antenna_spawn_time")

	var hud := s5.get("_hud") as CanvasLayer
	var beacon_ind := hud.get_node_or_null("%BeaconIndicator") as Control
	var beacon_txt := hud.get_node_or_null("%BeaconText") as Label
	assert_not_null(beacon_ind)
	assert_not_null(beacon_txt)
	assert_true(beacon_ind.visible, "HUD beacon must guide Sam to Galaxy S5 pickup")
	assert_true(beacon_txt.text.contains("Galaxy S5"))

	# Collect S5Ip67Armor
	armor_pickup.global_position = s5.sam.global_position
	await step_physics_frames(4)

	assert_true(CampaignProgress.has_permanent_upgrade("perm_s5_ip67"), "S5 pickup must claim perm_s5_ip67")
	assert_almost_eq(s5.run_state.max_hp, 235.0, 0.01, "S5 armor must raise live max_hp by +20 (215 -> 235)")
	assert_almost_eq(s5.run_state.hp, 235.0, 0.01, "S5 armor must grant +20 live HP gain")
	assert_almost_eq(float(s5.run_state.get_computed_stats()["armor"]), 2.0, 0.01, "S5 armor must raise live armor to 2.0")

	var sc := s5.get("_item_showcase") as CanvasLayer
	assert_true(sc.visible, "ItemAcquireShowcase must play on first S5Ip67Armor collection")
	await _dismiss_showcase_if_visible(s5)
	assert_false(get_tree().paused)

	# Verify live armor mitigation (armor=2 reduces 10.0 damage to 8.0)
	s5.sam.take_damage(10.0)
	assert_almost_eq(s5.run_state.hp, 227.0, 0.01, "Armor=2 must reduce 10.0 damage to 8.0")

	# Reload S5 and verify ZERO compounding of perm_s5_ip67
	s5.queue_free()
	_mounted_nodes.erase(s5)
	await step_process_frames(2)

	var s5_reload := mount_scene("res://missions/s5_dragon_bridge.tscn") as S5DragonBridgeMission
	await step_process_frames(2)
	await _dismiss_dialogue_if_visible(s5_reload)
	assert_almost_eq(s5_reload.run_state.max_hp, 235.0, 0.01, "Reloading S5 must not compound max_hp")
	assert_almost_eq(float(s5_reload.run_state.get_computed_stats()["armor"]), 2.0, 0.01, "Reloading S5 must not compound armor")


func test_t1_dragon_bridge_boss_4x2_nan_guard_phases_and_fire_wave_hazards() -> void:
	_unlock_up_to_s5("t1_boss_unit")
	var s5 := mount_scene("res://missions/s5_dragon_bridge.tscn") as S5DragonBridgeMission
	assert_not_null(s5)
	await step_process_frames(2)
	await _dismiss_dialogue_if_visible(s5)

	var boss := s5.spawn_dragon_boss()
	assert_not_null(boss)
	await _dismiss_dialogue_if_visible(s5)

	assert_true(boss.is_alive())
	assert_true(boss.sprite.visible, "DragonBridgeBoss Sprite2D must be visible")
	assert_eq(boss.sprite.hframes, 4, "384x192 boss sheet must use 4 hframes")
	assert_eq(boss.sprite.vframes, 2, "384x192 boss sheet must use 2 vframes")
	assert_gt(boss.collision_radius, 40.0)

	# NaN / Inf / non-positive damage guard
	var start_hp: float = boss.hp
	assert_false(boss.take_damage(NAN))
	assert_false(boss.take_damage(INF))
	assert_false(boss.take_damage(-25.0))
	assert_almost_eq(boss.hp, start_hp, 0.01, "Invalid damage values must not mutate DragonBridgeBoss HP")

	# Verify Sam's SBeamWeapon & CrowbarWeapon can hit DragonBridgeBoss via SpatialGrid
	boss.global_position = s5.sam.global_position + Vector2(96.0, 0.0)
	s5.sam.facing_dir = Vector2.RIGHT
	s5.sam.s_beam_weapon._cooldown_timer = 0.0
	await step_physics_frames(4)
	assert_lt(boss.hp, start_hp, "Sam's weapons must damage DragonBridgeBoss through SpatialGrid")

	# Drop below 50% HP -> Enraged Phase 2 fires 5 DragonFireWave hazards
	boss.take_damage(boss.max_hp * 0.55)
	assert_true(boss.is_enraged(), "DragonBridgeBoss must enter Phase 2 below 50% HP")
	boss._fire_dragon_breath_fan(Vector2.LEFT)
	await step_process_frames(1)

	var waves := get_tree().get_nodes_in_group("enemy_projectiles")
	assert_eq(waves.size(), 5, "Enraged fire breath must spawn 5 DragonFireWave projectiles")
	for w: Node in waves:
		assert_true(w is DragonFireWave)
		assert_true(w.is_in_group("combat_hazards"))

	# Verify clear_all_combat_hazards() removes all DragonFireWave projectiles
	s5.clear_all_combat_hazards()
	await step_process_frames(2)
	assert_eq(get_tree().get_nodes_in_group("enemy_projectiles").size(), 0)
	assert_eq(get_tree().get_nodes_in_group("combat_hazards").size(), 0)


func test_t1_s5_boss_defeat_victory_dialogue_unlocks_s6_and_router() -> void:
	_unlock_up_to_s5("t1_s5_victory")
	assert_false(CampaignProgress.is_mission_unlocked("s6"), "s6 must remain locked before completing s5")

	var s5 := mount_scene("res://missions/s5_dragon_bridge.tscn") as S5DragonBridgeMission
	assert_not_null(s5)
	await step_process_frames(2)
	await _dismiss_dialogue_if_visible(s5)

	# Spawn & collect S5Ip67Armor first
	s5.run_state.elapsed_time = s5.mission_data.antenna_spawn_time + 0.5
	await step_physics_frames(3)
	var armor_pickup := find_node_by_scene_fragment(s5, "s5_ip67_armor") as S5Ip67Armor
	assert_not_null(armor_pickup)
	armor_pickup.global_position = s5.sam.global_position
	await step_physics_frames(4)
	await _dismiss_showcase_if_visible(s5)

	# Advance past duration_sec -> DragonBridgeBoss spawns automatically
	s5.run_state.elapsed_time = s5.mission_data.duration_sec + 0.5
	await step_physics_frames(3)

	var boss := find_node_by_scene_fragment(s5, "dragon_bridge_boss") as DragonBridgeBoss
	assert_not_null(boss, "DragonBridgeBoss must spawn at duration_sec")
	assert_eq(AudioManager.get_current_bgm_id(), "boss_danang", "Boss phase must switch BGM to boss_danang")

	var hud := s5.get("_hud") as CanvasLayer
	var boss_panel := hud.get_node("%BossPanel") as Control
	assert_true(boss_panel.visible, "HUD BossPanel must become visible on DragonBridgeBoss spawn")

	var dlg_box := s5.get("_dialogue_box") as CanvasLayer
	assert_true(dlg_box.visible, "dlg_s5_dragon_bridge_boss must open on boss spawn")
	await _dismiss_dialogue_if_visible(s5)

	# Spawn a fire wave hazard and defeat the boss -> hazards cleared, boss bar hidden, victory dialogue -> s6 unlocked
	boss._fire_dragon_breath_fan(Vector2.LEFT)
	await step_process_frames(1)
	assert_gt(get_tree().get_nodes_in_group("combat_hazards").size(), 0)

	var died: bool = boss.take_damage(9999.0)
	assert_true(died, "Fatal damage must return true")
	await step_process_frames(3)

	assert_eq(get_tree().get_nodes_in_group("combat_hazards").size(), 0, "Defeating DragonBridgeBoss must clear all fire wave hazards")
	assert_false(boss_panel.visible, "HUD BossPanel must hide after DragonBridgeBoss defeat")
	assert_true(dlg_box.visible, "dlg_s5_dragon_bridge_victory must open after boss defeat")
	await _dismiss_dialogue_if_visible(s5)
	await step_process_frames(2)

	assert_true(CampaignProgress.is_mission_completed("s5"), "Completing S5 must mark s5 completed")
	assert_true(CampaignProgress.is_mission_unlocked("s6"), "Completing S5 must unlock s6 (Miền Tây)")
	var result_screen := s5.get("_result_screen") as CanvasLayer
	assert_true(result_screen.visible, "ResultScreen must appear after S5 victory dialogue")

	# Verify SceneRouter maps s5 cleanly
	assert_eq(SceneRouter.MISSION_SCENES.get("s5", ""), "res://missions/s5_dragon_bridge.tscn")
