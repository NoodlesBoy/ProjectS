extends TestBase

## Tier 5 Adversarial Tests: ObjectPool, SpatialGrid, AudioManager


func _make_dummy_scene() -> PackedScene:
	var packed := PackedScene.new()
	var proto := Node2D.new()
	proto.name = "PoolItem"
	packed.pack(proto)
	proto.free()
	return packed


func test_t5_01_object_pool_max_size_external_free_allows_reacquire() -> void:
	var parent := mount_node(Node2D.new()) as Node2D
	var pool := ObjectPool.new(_make_dummy_scene(), parent, 2)

	var n1 := pool.acquire()
	var n2 := pool.acquire()
	assert_not_null(n1)
	assert_not_null(n2)
	assert_true(pool.is_exhausted())
	assert_null(pool.acquire(), "Pool at max_size=2 must return null when exhausted")

	# Externally free one active node -> pool must purge freed ref and allow reacquire
	n1.free()
	assert_false(pool.is_exhausted())
	assert_eq(pool.get_active_count(), 1)

	var n3 := pool.acquire()
	assert_not_null(n3, "Pool must allow acquiring replacement after external free()")
	assert_true(is_instance_valid(n3))
	assert_eq(pool.get_total_count(), 2)
	pool.clear()


func test_t5_02_object_pool_same_frame_queue_free_and_release_hygiene() -> void:
	var parent := mount_node(Node2D.new()) as Node2D
	var pool := ObjectPool.new(_make_dummy_scene(), parent, 4)

	var n1 := pool.acquire()
	assert_not_null(n1)
	n1.queue_free()
	# Same-frame release of a node already queued for deletion
	var released: bool = pool.release(n1)
	assert_false(released, "release() should reject / not re-pool a queued-for-deletion node")

	var raw_inactive: Array = pool.get("_inactive")
	assert_eq(raw_inactive.size(), 0, "release() must not append is_queued_for_deletion() node to _inactive")
	assert_eq(pool.get_active_count(), 0, "Queued-for-deletion node must be removed from active list")
	assert_eq(pool.get_inactive_count(), 0, "Queued-for-deletion node must NOT remain in inactive pool")

	# Verify next acquire instantiates a healthy node (not the dying one)
	var n2 := pool.acquire()
	assert_not_null(n2)
	assert_true(is_instance_valid(n2))
	assert_false(n2.is_queued_for_deletion())
	pool.clear()
	await step_process_frames(2)


func test_t5_03_object_pool_release_all_with_freed_and_invalid_entries() -> void:
	var parent := mount_node(Node2D.new()) as Node2D
	var pool := ObjectPool.new(_make_dummy_scene(), parent, 4)

	var n1 := pool.acquire()
	var n2 := pool.acquire()
	var n3 := pool.acquire()
	n2.free()
	n3.queue_free()

	# Invalid release arguments must be safe no-ops returning false
	assert_false(pool.release(null))
	assert_false(pool.release(RefCounted.new()))
	var unowned := Node2D.new()
	assert_false(pool.release(unowned))
	unowned.free()

	pool.release_all()
	assert_eq(pool.get_active_count(), 0)
	assert_eq(pool.get_inactive_count(), 1, "Only valid non-queued node n1 should remain in _inactive")
	assert_true(is_instance_valid(n1))
	pool.clear()
	await step_process_frames(2)


func test_t5_04_object_pool_clear_detaches_and_frees_all_without_orphans() -> void:
	var parent := mount_node(Node2D.new()) as Node2D
	var pool := ObjectPool.new(_make_dummy_scene(), parent, 0)
	pool.prewarm(5)
	var a1 := pool.acquire()
	var a2 := pool.acquire()
	pool.release(a1)
	assert_true(is_instance_valid(a2))

	pool.clear()
	await step_process_frames(2)
	assert_eq(pool.get_active_count(), 0)
	assert_eq(pool.get_inactive_count(), 0)
	assert_eq(pool.get_total_count(), 0)
	assert_eq(parent.get_child_count(), 0)


func test_t5_05_spatial_grid_nan_inf_and_nonpositive_inputs() -> void:
	var g_nan := SpatialGrid.new(NAN)
	assert_almost_eq(float(g_nan.get("_cell_size")), 96.0, 0.01)
	var g_neg := SpatialGrid.new(-50.0)
	assert_gte(float(g_neg.get("_cell_size")), 16.0)

	var grid := SpatialGrid.new(96.0)
	var valid := Node2D.new()
	valid.position = Vector2(20.0, 20.0)
	grid.insert(valid)

	# Non-finite inserts must be rejected silently
	var bad := Node2D.new()
	grid.insert(bad, Vector2(NAN, 0.0))
	grid.insert(bad, Vector2(INF, -INF))
	assert_eq(grid.get_item_count(), 1)
	bad.free()

	# Hostile queries must return empty / null / Vector2.ZERO
	assert_true(grid.query_radius(Vector2(NAN, 0.0), 100.0).is_empty())
	assert_true(grid.query_radius(Vector2(INF, 0.0), 100.0).is_empty())
	assert_true(grid.query_radius(Vector2.ZERO, NAN).is_empty())
	assert_true(grid.query_radius(Vector2.ZERO, INF).is_empty())
	assert_true(grid.query_radius(Vector2.ZERO, -INF).is_empty())
	assert_true(grid.query_radius(Vector2.ZERO, 0.0).is_empty())
	assert_null(grid.query_nearest(Vector2(NAN, 0.0), 100.0))
	assert_null(grid.query_nearest(Vector2.ZERO, NAN))
	assert_null(grid.query_nearest(Vector2.ZERO, INF))
	assert_null(grid.query_nearest(Vector2.ZERO, 0.0))
	assert_eq(grid.compute_separation(Vector2(20.0, 20.0), 64.0, 24.0, null, 0), Vector2.ZERO)
	assert_eq(grid.compute_separation(Vector2(20.0, 20.0), 64.0, 24.0, null, -3), Vector2.ZERO)
	assert_eq(grid.compute_separation(Vector2(20.0, 20.0), 64.0, 0.0, null, 8), Vector2.ZERO)
	assert_eq(grid.compute_separation(Vector2(20.0, 20.0), 64.0, -5.0, null, 8), Vector2.ZERO)
	assert_eq(grid.compute_separation(Vector2(NAN, 0.0), 64.0, 24.0, null, 8), Vector2.ZERO)
	assert_eq(grid.compute_separation(Vector2(20.0, 20.0), INF, 24.0, null, 8), Vector2.ZERO)
	assert_eq(grid.compute_separation(Vector2(20.0, 20.0), 64.0, NAN, null, 8), Vector2.ZERO)

	valid.free()


func test_t5_06_spatial_grid_freed_node2d_and_freed_exclude() -> void:
	var grid := SpatialGrid.new(96.0)
	var n1 := Node2D.new()
	n1.position = Vector2(10.0, 10.0)
	var n2 := Node2D.new()
	n2.position = Vector2(15.0, 10.0)
	var n_freed := Node2D.new()
	n_freed.position = Vector2(12.0, 10.0)

	grid.insert(n1)
	grid.insert(n2)
	grid.insert(n_freed)
	n_freed.free()

	var found := grid.query_radius(Vector2(10.0, 10.0), 30.0)
	assert_eq(found.size(), 2)
	assert_true(found.has(n1))
	assert_true(found.has(n2))

	var nearest: Variant = grid.query_nearest(Vector2(11.0, 10.0), 30.0)
	assert_eq(nearest, n1)

	# Freed exclude must not error or crash
	var freed_excl := Node2D.new()
	freed_excl.free()
	var sep := grid.compute_separation(Vector2(10.0, 10.0), 64.0, 32.0, freed_excl, 8)
	assert_ne(sep, Vector2.ZERO)
	assert_true(is_finite(sep.x) and is_finite(sep.y))

	n1.free()
	n2.free()


func test_t5_07_audio_manager_polyphony_caps_and_45ms_xp_throttle() -> void:
	var sfx_pool: Array = AudioManager.get("_sfx_pool")
	var ui_pool: Array = AudioManager.get("_ui_pool")
	assert_eq(sfx_pool.size(), 8)
	assert_eq(ui_pool.size(), 2)

	# First xp_pickup and enemy_die after reset must NOT be dropped even if ticks_msec is small
	assert_lt(int(AudioManager.get("_last_xp_play_ms")), 0, "AudioManager should initialize _last_xp_play_ms < 0 so early startup XP pickup is not dropped")
	assert_lt(int(AudioManager.get("_last_enemy_die_ms")), 0, "AudioManager should initialize _last_enemy_die_ms < 0 so early startup enemy_die is not dropped")
	for p: AudioStreamPlayer in sfx_pool:
		p.stop()
	AudioManager.set("_last_xp_play_ms", -1000)
	AudioManager.play_sfx("xp_pickup")
	var playing_first := 0
	for p: AudioStreamPlayer in sfx_pool:
		if p.playing:
			playing_first += 1
	assert_eq(playing_first, 1, "First xp_pickup must play")

	# Subsequent calls within 45ms must be throttled
	for _i: int in range(15):
		AudioManager.play_sfx("xp_pickup")
	var playing_after_spam := 0
	for p: AudioStreamPlayer in sfx_pool:
		if p.playing:
			playing_after_spam += 1
	assert_eq(playing_after_spam, 1, "Rapid xp_pickup within 45ms must be throttled to 1 voice")

	# Polyphony cap test across 32 SFX and 12 UI calls
	for _i: int in range(32):
		AudioManager.play_sfx("crowbar_swing")
	for _i: int in range(12):
		AudioManager.play_ui("ui_click")
	assert_eq(sfx_pool.size(), 8)
	assert_eq(ui_pool.size(), 2)


func test_t5_08_audio_manager_volume_boundaries_and_nan_safety() -> void:
	var sfx_idx := AudioServer.get_bus_index(&"SFX")
	var ui_idx := AudioServer.get_bus_index(&"UI")
	assert_gte(sfx_idx, 0)
	assert_gte(ui_idx, 0)

	# NAN must not set bus volume_db to NaN
	AudioManager.apply_volume_settings({"master_vol": 1.0, "music_vol": 0.5, "sfx_vol": NAN, "ui_vol": -2.0})
	assert_false(is_nan(AudioServer.get_bus_volume_db(sfx_idx)), "NAN volume must be sanitized, never written as NaN dB")
	assert_true(AudioServer.is_bus_mute(ui_idx), "Negative volume must clamp to 0 and mute bus")

	# 0.001 threshold mutes; > 0.001 unmutes
	AudioManager.apply_volume_settings({"sfx_vol": 0.001, "ui_vol": 2.5})
	assert_true(AudioServer.is_bus_mute(sfx_idx))
	assert_false(AudioServer.is_bus_mute(ui_idx))
	assert_almost_eq(AudioServer.get_bus_volume_db(ui_idx), 0.0, 0.1)


func test_t5_09_audio_manager_multi_track_bgm_switch_and_stop() -> void:
	for track: String in ["menu", "combat_rd", "boss_neo", "menu"]:
		AudioManager.play_bgm(track)
		assert_eq(AudioManager.get_current_bgm_id(), track)
		var bgm_p: AudioStreamPlayer = AudioManager.get("_bgm_player") as AudioStreamPlayer
		assert_not_null(bgm_p)
		assert_eq(bgm_p.bus, &"Music")
		assert_true(bgm_p.playing)
	AudioManager.stop_bgm()
	assert_eq(AudioManager.get_current_bgm_id(), "")
