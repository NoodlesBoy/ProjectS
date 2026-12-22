extends SceneTree

## Reproducible 10x Stress Benchmark for Chronicles of S:
## Mounts S5 Dragon Bridge, spawns 300 enemies + 60 EnemyProjectiles + Boss
## + unlocks all 6 evolved weapons in PixelFX mode, steps 180 frames, and prints
## avg / p95 / p99 CPU frame_ms, active PointLight2D count, total nodes, and orphan nodes.

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var save_mgr: Node = root.get_node_or_null("SaveManager")
	if save_mgr != null:
		save_mgr.set("use_debug_save", true)
	var cp: Node = root.get_node_or_null("CampaignProgress")
	if cp != null and cp.has_method("update_settings"):
		cp.call("update_settings", {"vfx_style": "pixelfx", "reduce_flash": false, "reduce_shake": false})

	var s5_scene := load("res://missions/s5_dragon_bridge.tscn") as PackedScene
	var s5 := s5_scene.instantiate()
	root.add_child(s5)
	await process_frame
	await process_frame

	# Dismiss any opening dialogue
	var dlg: Node = s5.get("_dialogue_box")
	if dlg != null and dlg.has_method("_finish_dialogue"):
		dlg.call("_finish_dialogue", true)
	paused = false

	# Max out all 6 evolved weapons + S-Beam on Sam's RunState
	var rs: RunState = s5.get("run_state") as RunState
	var sam: SamPlayer = s5.get("sam") as SamPlayer
	if rs != null:
		rs.unlock_weapon("weapon_s_beam")
		for upg_id: String in [
			"run_upg_orbit_chips", "run_upg_emp_aura", "run_upg_ricochet_beam",
			"run_upg_thermal_core", "run_upg_plasma_axe", "run_upg_signal_pillar",
			"run_upg_laser_knife", "run_upg_arc_lightning"
		]:
			rs.run_upgrade_levels[upg_id] = 5
		for ult_id: String in [
			"ult_orbit_chips", "ult_emp_aura", "ult_ricochet_beam",
			"ult_thermal_core", "ult_plasma_axe", "ult_signal_pillar",
			"ult_laser_knife", "ult_arc_lightning"
		]:
			if rs.has_method("evolve_weapon"):
				rs.call("evolve_weapon", ult_id)
	if sam != null:
		sam.refresh_unlocked_weapons()
		sam.invalidate_stats_cache()
		sam.set_touch_move_input(Vector2(0.7, -0.7))

	# Spawn 300 enemies in a ring around Sam
	var chaser: EnemyData = CampaignCatalog.get_enemy("enemy_drone_chaser")
	var enemies_root: Node = s5.get("enemies_root") as Node
	var enemy_pool: ObjectPool = s5.get("_enemy_pool") as ObjectPool
	var enemy_grid: SpatialGrid = s5.get("_enemy_grid") as SpatialGrid
	for i: int in range(300):
		var ang: float = TAU * float(i) / 300.0
		var dist: float = 130.0 + float(i % 7) * 32.0
		var e: EnemyBase = enemy_pool.acquire() as EnemyBase if enemy_pool != null else null
		if e != null:
			e.global_position = sam.global_position + Vector2(cos(ang), sin(ang)) * dist
			e.set_enemy_grid(enemy_grid)
			e.setup(chaser, sam)

	# Spawn 60 enemy projectiles
	var proj_pool: ObjectPool = s5.get("_projectile_pool") as ObjectPool
	for i: int in range(60):
		var ang: float = TAU * float(i) / 60.0
		var p: EnemyProjectile = proj_pool.acquire() as EnemyProjectile if proj_pool != null else null
		if p != null:
			p.setup(sam.global_position + Vector2(cos(ang), sin(ang)) * 220.0, Vector2(-cos(ang), -sin(ang)), 8.0, 180.0)

	# Spawn Boss
	if s5.has_method("spawn_dragon_boss"):
		s5.call("spawn_dragon_boss")
		if dlg != null and dlg.has_method("_finish_dialogue"):
			dlg.call("_finish_dialogue", true)
	paused = false

	# Warmup 20 frames
	for _w: int in range(20):
		await physics_frame

	# Measure 120 frames (both process + physics)
	var samples_ms: Array[float] = []
	var max_lights: int = 0
	var max_nodes: int = 0
	for _f: int in range(120):
		var t0: int = Time.get_ticks_usec()
		await physics_frame
		await process_frame
		var dt_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
		samples_ms.append(dt_ms)
		if _f == 60:
			max_lights = _count_type(s5, "PointLight2D")
			max_nodes = _count_nodes(s5)

	samples_ms.sort()
	var sum_ms: float = 0.0
	for v: float in samples_ms:
		sum_ms += v
	var avg_ms: float = sum_ms / maxf(1.0, float(samples_ms.size()))
	var p95_ms: float = samples_ms[int(samples_ms.size() * 0.95)]
	var p99_ms: float = samples_ms[int(samples_ms.size() * 0.99)]
	var proc_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var phys_ms: float = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	print("BENCH_RESULT avg_frame_ms=%.3f p95_ms=%.3f p99_ms=%.3f proc_ms=%.3f phys_ms=%.3f draw_calls=%d point_lights=%d scene_nodes=%d orphans=%d" % [
		avg_ms, p95_ms, p99_ms, proc_ms, phys_ms, draw_calls, max_lights, max_nodes, orphans
	])

	s5.queue_free()
	await process_frame
	await process_frame
	quit(0)


func _count_type(node: Node, cls_name: String) -> int:
	var c: int = 1 if node.get_class() == cls_name else 0
	for ch: Node in node.get_children():
		c += _count_type(ch, cls_name)
	return c


func _count_nodes(node: Node) -> int:
	var c: int = 1
	for ch: Node in node.get_children():
		c += _count_nodes(ch)
	return c
