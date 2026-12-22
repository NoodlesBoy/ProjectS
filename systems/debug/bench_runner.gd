extends Node

## Native windowed benchmark harness for CHRONICLES OF S.
## Measures normal S1/S2 wave pacing and 500-active-enemy stress load with
## wall-clock frame times, RenderingServer CPU/GPU timing, draw calls,
## ObjectPool reuse metrics, and zero-orphan cleanup verification.
##
## Run windowed:
##   Godot.exe --path . --windowed --resolution 1280x720 res://systems/debug/bench_runner.tscn -- --mode=all --duration=8.0

const S1_SCENE_PATH: String = "res://missions/s1_rd_center.tscn"
const S2_SCENE_PATH: String = "res://missions/s2_rd_center.tscn"
const DEFAULT_OUT_PATH: String = "res://.agent_out/bench/bench_report.json"

var _mode: String = "all"
var _duration_sec: float = 8.0
var _warmup_frames: int = 45
var _target_enemies: int = 500
var _target_gems: int = 150
var _out_path: String = DEFAULT_OUT_PATH

var _rng := RandomNumberGenerator.new()
var _vp_rid: RID


func _ready() -> void:
	_parse_args()
	_rng.seed = 20261201
	process_mode = Node.PROCESS_MODE_ALWAYS
	_vp_rid = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_vp_rid, true)

	# Defer coroutine so scene tree is fully initialized
	call_deferred("_run_benchmarks")


func _parse_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--mode="):
			_mode = arg.substr("--mode=".length()).strip_edges()
		elif arg.begins_with("--duration="):
			_duration_sec = maxf(1.0, float(arg.substr("--duration=".length())))
		elif arg.begins_with("--warmup="):
			_warmup_frames = maxi(5, int(arg.substr("--warmup=".length())))
		elif arg.begins_with("--enemies="):
			_target_enemies = maxi(10, int(arg.substr("--enemies=".length())))
		elif arg.begins_with("--gems="):
			_target_gems = maxi(0, int(arg.substr("--gems=".length())))
		elif arg.begins_with("--out="):
			_out_path = arg.substr("--out=".length()).strip_edges()


func _run_benchmarks() -> void:
	var save_mgr: Node = get_node_or_null("/root/SaveManager")
	var cp: Node = get_node_or_null("/root/CampaignProgress")
	var prev_debug_save: bool = false
	if save_mgr != null:
		prev_debug_save = bool(save_mgr.get("use_debug_save"))
		save_mgr.set("use_debug_save", true)

	# Isolate in-memory state so user save is never touched and S1 intro doesn't stall
	var prev_seen: Variant = null
	var prev_perms: Variant = null
	if cp != null:
		var seen: Variant = cp.get("seen_dialogues")
		if seen is Array:
			prev_seen = (seen as Array).duplicate()
			for dlg_id: String in ["dlg_s1_kcc_meeting", "dlg_s1_kcc_alarm"]:
				if not (seen as Array).has(dlg_id):
					(seen as Array).append(dlg_id)
		var perms: Variant = cp.get("unlocked_permanent_upgrades")
		if perms is Array:
			prev_perms = (perms as Array).duplicate()

	var scenarios_to_run: Array[String] = []
	match _mode:
		"s1_normal":
			scenarios_to_run = ["s1_normal"]
		"s2_normal":
			scenarios_to_run = ["s2_normal"]
		"stress_500":
			scenarios_to_run = ["stress_500"]
		_:
			scenarios_to_run = ["s1_normal", "s2_normal", "stress_500"]

	var results: Dictionary = {
		"environment": _collect_environment_info(),
		"config": {
			"mode": _mode,
			"duration_sec": _duration_sec,
			"warmup_frames": _warmup_frames,
			"target_enemies": _target_enemies,
			"target_gems": _target_gems,
			"is_headless": DisplayServer.get_name() == "headless",
		},
		"scenarios": {}
	}

	for scenario_name: String in scenarios_to_run:
		var scenario_res: Dictionary = await _run_scenario(scenario_name)
		(results["scenarios"] as Dictionary)[scenario_name] = scenario_res

	RenderingServer.viewport_set_measure_render_time(_vp_rid, false)

	# Restore in-memory state
	if cp != null:
		if prev_seen is Array:
			cp.set("seen_dialogues", prev_seen)
		if prev_perms is Array:
			cp.set("unlocked_permanent_upgrades", prev_perms)
	if save_mgr != null:
		save_mgr.set("use_debug_save", prev_debug_save)

	_stop_audio_for_exit()
	await get_tree().process_frame

	results["orphan_count_end"] = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	_write_report(results)
	print("BENCH_RESULT ", JSON.stringify(results))
	get_tree().quit(0)


func _stop_audio_for_exit() -> void:
	var audio_mgr: Node = get_node_or_null("/root/AudioManager")
	if audio_mgr == null:
		return
	if audio_mgr.has_method("stop_bgm"):
		audio_mgr.call("stop_bgm")
	for child: Node in audio_mgr.get_children():
		if child is AudioStreamPlayer:
			var player := child as AudioStreamPlayer
			if player.playing:
				player.stop()
			player.stream = null


func _collect_environment_info() -> Dictionary:
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	return {
		"godot_version": str(Engine.get_version_info().get("string", "")),
		"os_name": OS.get_name(),
		"processor_name": OS.get_processor_name(),
		"processor_count": OS.get_processor_count(),
		"display_driver": DisplayServer.get_name(),
		"adapter_name": RenderingServer.get_video_adapter_name(),
		"adapter_vendor": RenderingServer.get_video_adapter_vendor(),
		"renderer_project_setting": str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")),
		"renderer_active": RenderingServer.get_current_rendering_method(),
		"max_fps": Engine.max_fps,
		"vsync_mode": DisplayServer.window_get_vsync_mode(),
		"viewport_width": int(vp_size.x),
		"viewport_height": int(vp_size.y),
	}


func _run_scenario(scenario_name: String) -> Dictionary:
	var scene_path: String = S2_SCENE_PATH if scenario_name == "s2_normal" else S1_SCENE_PATH
	var packed := load(scene_path) as PackedScene
	if packed == null:
		return {"error": "Failed to load %s" % scene_path}

	var cp: Node = get_node_or_null("/root/CampaignProgress")
	if cp != null:
		var perms: Variant = cp.get("unlocked_permanent_upgrades")
		if perms is Array and not (perms as Array).has("perm_s1_super_amoled"):
			(perms as Array).append("perm_s1_super_amoled")

	var mission := packed.instantiate() as MissionControllerBase
	add_child(mission)
	await get_tree().process_frame
	await get_tree().process_frame

	_configure_scenario_mission(mission, scenario_name)

	# Warmup frames
	for f: int in range(_warmup_frames):
		_drive_benchmark_step(mission, scenario_name, f)
		await get_tree().process_frame

	# Measurement loop using wall-clock microseconds
	var frame_ms_samples: Array[float] = []
	var cpu_ms_samples: Array[float] = []
	var gpu_ms_samples: Array[float] = []
	var enemy_counts: Array[int] = []
	var draw_calls_samples: Array[int] = []
	var objects_samples: Array[int] = []
	var physics2d_max: int = 0
	var node_count_max: int = 0

	var start_us: int = Time.get_ticks_usec()
	var prev_us: int = start_us
	var end_target_us: int = start_us + int(_duration_sec * 1_000_000.0)
	var step_idx: int = _warmup_frames

	while Time.get_ticks_usec() < end_target_us:
		_drive_benchmark_step(mission, scenario_name, step_idx)
		step_idx += 1
		await get_tree().process_frame

		var now_us: int = Time.get_ticks_usec()
		var dt_ms: float = float(now_us - prev_us) / 1000.0
		prev_us = now_us
		frame_ms_samples.append(dt_ms)

		cpu_ms_samples.append(RenderingServer.viewport_get_measured_render_time_cpu(_vp_rid))
		gpu_ms_samples.append(RenderingServer.viewport_get_measured_render_time_gpu(_vp_rid))

		var cur_enemies: int = mission.enemies_root.get_child_count() if mission.enemies_root != null else 0
		enemy_counts.append(cur_enemies)
		draw_calls_samples.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		objects_samples.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
		physics2d_max = maxi(physics2d_max, int(Performance.get_monitor(Performance.PHYSICS_2D_ACTIVE_OBJECTS)))
		node_count_max = maxi(node_count_max, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))

	var actual_wall_sec: float = float(Time.get_ticks_usec() - start_us) / 1_000_000.0
	_release_movement_inputs()

	var pool_stats: Dictionary = mission.get_pool_stats()

	# Clean teardown
	remove_child(mission)
	mission.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame

	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var frame_stats: Dictionary = _summarize_floats(frame_ms_samples)
	var cpu_stats: Dictionary = _summarize_floats(cpu_ms_samples)
	var gpu_stats: Dictionary = _summarize_floats(gpu_ms_samples)
	var enemy_stats: Dictionary = _summarize_ints(enemy_counts)
	var draw_stats: Dictionary = _summarize_ints(draw_calls_samples)
	var obj_stats: Dictionary = _summarize_ints(objects_samples)

	var frame_count: int = frame_ms_samples.size()
	var mean_fps: float = (float(frame_count) / actual_wall_sec) if actual_wall_sec > 0.0 else 0.0

	return {
		"frames": frame_count,
		"duration_sec": snappedf(actual_wall_sec, 0.001),
		"max_fps": Engine.max_fps,
		"vsync_mode": DisplayServer.window_get_vsync_mode(),
		"mean_fps": snappedf(mean_fps, 0.01),
		"mean_frame_ms": snappedf(float(frame_stats["mean"]), 0.001),
		"p50_frame_ms": snappedf(float(frame_stats["p50"]), 0.001),
		"p95_frame_ms": snappedf(float(frame_stats["p95"]), 0.001),
		"p99_frame_ms": snappedf(float(frame_stats["p99"]), 0.001),
		"max_frame_ms": snappedf(float(frame_stats["max"]), 0.001),
		"render_cpu_ms_mean": snappedf(float(cpu_stats["mean"]), 0.001),
		"render_cpu_ms_p95": snappedf(float(cpu_stats["p95"]), 0.001),
		"render_gpu_ms_mean": snappedf(float(gpu_stats["mean"]), 0.001),
		"render_gpu_ms_p95": snappedf(float(gpu_stats["p95"]), 0.001),
		"enemy_count_min": int(enemy_stats["min"]),
		"enemy_count_mean": snappedf(float(enemy_stats["mean"]), 0.01),
		"enemy_count_max": int(enemy_stats["max"]),
		"draw_calls_mean": snappedf(float(draw_stats["mean"]), 0.01),
		"draw_calls_max": int(draw_stats["max"]),
		"objects_drawn_mean": snappedf(float(obj_stats["mean"]), 0.01),
		"physics2d_active_max": physics2d_max,
		"node_count_max": node_count_max,
		"orphan_count_after_cleanup": orphans_after,
		"pool_stats": pool_stats,
	}


func _configure_scenario_mission(mission: MissionControllerBase, scenario_name: String) -> void:
	if mission == null or mission.run_state == null:
		return

	# Skip S1 awakening prologue cleanly if applicable
	if mission.has_method("skip_prologue_for_combat"):
		mission.call("skip_prologue_for_combat")

	# Ensure any initial dialogue is dismissed cleanly
	if mission._active_modal == "dialogue" and mission._dialogue_box != null:
		if mission._dialogue_box.has_method("_finish_dialogue"):
			mission._dialogue_box.call("_finish_dialogue", true)
	get_tree().paused = false

	# Keep Sam alive across benchmark runs
	mission.run_state.max_hp = 99999.0
	mission.run_state.hp = 99999.0
	if mission.sam != null:
		mission.sam.invalidate_stats_cache()

	if scenario_name == "s1_normal":
		# Peak normal Wave 3 (max_active=34) with realistic mid-run upgrades
		mission.run_state.elapsed_time = 72.0
		mission.run_state.apply_run_upgrade("upg_crowbar_tempo")
		mission.run_state.apply_run_upgrade("upg_crowbar_force")
		mission.run_state.max_hp = 99999.0
		mission.run_state.hp = 99999.0
		# Seed wave 3 enemies up to wave cap immediately so warmup doesn't wait 25s
		_top_up_normal_wave_enemies(mission, 24)
	elif scenario_name == "s2_normal":
		mission.run_state.elapsed_time = 46.0
		mission.run_state.apply_run_upgrade("upg_crowbar_tempo")
		mission.run_state.apply_run_upgrade("upg_crowbar_arc")
		mission.run_state.max_hp = 99999.0
		mission.run_state.hp = 99999.0
		_top_up_normal_wave_enemies(mission, 24)
	elif scenario_name == "stress_500":
		# Suppress normal wave cap/boss progression during 500-enemy stress run
		mission._waves.clear()
		mission.run_state.elapsed_time = 10.0
		mission.run_state.apply_run_upgrade("upg_crowbar_tempo")
		mission.run_state.apply_run_upgrade("upg_crowbar_tempo")
		mission.run_state.apply_run_upgrade("upg_crowbar_arc")
		mission.run_state.apply_run_upgrade("upg_crowbar_arc")
		mission.run_state.apply_run_upgrade("upg_crowbar_cleave")
		mission.run_state.apply_run_upgrade("upg_crowbar_double")
		mission.run_state.apply_run_upgrade("upg_magnet_coil")
		mission.run_state.max_hp = 99999.0
		mission.run_state.hp = 99999.0
		if mission.sam != null:
			mission.sam.invalidate_stats_cache()

		if mission._enemy_pool != null:
			mission._enemy_pool.prewarm(_target_enemies)
		if mission._xp_gem_pool != null:
			mission._xp_gem_pool.prewarm(_target_gems)

		_top_up_stress_enemies(mission, _target_enemies)
		_spawn_stress_gems(mission, _target_gems)


func _drive_benchmark_step(mission: MissionControllerBase, scenario_name: String, step_idx: int) -> void:
	if mission == null:
		return

	# Auto-resolve any level-up or permanent modals so benchmark runs continuously
	if mission._active_modal == "level_up":
		var choices: Array[RunUpgradeData] = mission.run_state.get_valid_upgrade_choices(1, _rng)
		var pick_id: String = choices[0].id if not choices.is_empty() else "upg_crowbar_force"
		if mission._level_up_modal != null:
			mission._level_up_modal.visible = false
		mission._on_level_up_upgrade_selected(pick_id)
	elif mission._active_modal == "permanent":
		if mission._perm_modal != null:
			mission._perm_modal.visible = false
		mission._on_perm_modal_closed()
	elif mission._active_modal == "dialogue":
		if mission._dialogue_box != null and mission._dialogue_box.has_method("_finish_dialogue"):
			mission._dialogue_box.call("_finish_dialogue", true)

	if get_tree().paused:
		get_tree().paused = false

	# Keep Sam HP healthy and avoid S2 Boss Neo trigger ending stress/normal loop early
	if mission.run_state != null:
		mission.run_state.hp = mission.run_state.max_hp
		if scenario_name == "s2_normal" and mission.run_state.elapsed_time > 68.0:
			mission.run_state.elapsed_time = 46.0
		elif scenario_name == "s1_normal" and mission.run_state.elapsed_time > 98.0:
			mission.run_state.elapsed_time = 72.0

	# Drive kiting movement via Input actions around center
	_drive_kiting_input(mission, step_idx)

	if scenario_name == "stress_500":
		var cur: int = mission.enemies_root.get_child_count() if mission.enemies_root != null else 0
		if cur < _target_enemies:
			_top_up_stress_enemies(mission, _target_enemies - cur)


func _drive_kiting_input(mission: MissionControllerBase, step_idx: int) -> void:
	var sam_pos: Vector2 = mission.sam.global_position if mission.sam != null else Vector2.ZERO
	var angle: float = float(step_idx) * 0.035
	var desired_target: Vector2 = Vector2(cos(angle) * 260.0, sin(angle * 0.7) * 180.0)
	var delta_vec: Vector2 = desired_target - sam_pos

	_release_movement_inputs()
	if delta_vec.x > 24.0:
		Input.action_press("move_right")
	elif delta_vec.x < -24.0:
		Input.action_press("move_left")
	if delta_vec.y > 24.0:
		Input.action_press("move_down")
	elif delta_vec.y < -24.0:
		Input.action_press("move_up")


func _release_movement_inputs() -> void:
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("move_up")
	Input.action_release("move_down")


func _top_up_normal_wave_enemies(mission: MissionControllerBase, count: int) -> void:
	var data: EnemyData = CampaignCatalog.get_enemy("enemy_drone_chaser")
	if data == null:
		return
	for _i: int in range(count):
		var pos: Vector2 = mission._find_safe_spawn_position()
		mission.spawn_pooled_enemy(data, pos)


func _top_up_stress_enemies(mission: MissionControllerBase, count: int) -> void:
	if count <= 0 or mission.sam == null:
		return
	var enemy_types: Array[EnemyData] = [
		CampaignCatalog.get_enemy("enemy_drone_chaser"),
		CampaignCatalog.get_enemy("enemy_spark_runner"),
		CampaignCatalog.get_enemy("enemy_chassis_heavy"),
		CampaignCatalog.get_enemy("enemy_turret_probe"),
	]
	var sam_pos: Vector2 = mission.sam.global_position
	var half: Vector2 = mission._arena_playable_half - Vector2(48.0, 48.0)

	for i: int in range(count):
		var roll: float = _rng.randf()
		var data: EnemyData
		if roll < 0.55:
			data = enemy_types[0]
		elif roll < 0.80:
			data = enemy_types[1]
		elif roll < 0.90:
			data = enemy_types[2]
		else:
			data = enemy_types[3]
		if data == null:
			data = enemy_types[0]
		if data == null:
			continue

		var ang: float = _rng.randf_range(0.0, TAU)
		var dist: float = _rng.randf_range(260.0, 640.0)
		var pos: Vector2 = sam_pos + Vector2(cos(ang), sin(ang)) * dist
		pos.x = clampf(pos.x, -half.x, half.x)
		pos.y = clampf(pos.y, -half.y, half.y)
		mission.spawn_pooled_enemy(data, pos)


func _spawn_stress_gems(mission: MissionControllerBase, count: int) -> void:
	if count <= 0 or mission.sam == null or mission.pickups_root == null:
		return
	var half: Vector2 = mission._arena_playable_half - Vector2(64.0, 64.0)
	var sam_pos: Vector2 = mission.sam.global_position
	for i: int in range(count):
		var ang: float = _rng.randf_range(0.0, TAU)
		var dist: float = _rng.randf_range(140.0, 560.0)
		var pos: Vector2 = sam_pos + Vector2(cos(ang), sin(ang)) * dist
		pos.x = clampf(pos.x, -half.x, half.x)
		pos.y = clampf(pos.y, -half.y, half.y)

		var gem: XpGem = null
		if mission._xp_gem_pool != null:
			gem = mission._xp_gem_pool.acquire() as XpGem
		else:
			gem = MissionControllerBase.XP_GEM_SCENE.instantiate() as XpGem
			mission.pickups_root.add_child(gem)
		if gem == null:
			continue
		gem.global_position = pos
		gem.set_external_magnet(true)
		gem.setup(pos, 10 if (i % 5 != 0) else 25, mission.sam)
		if not gem.collected.is_connected(mission._on_xp_collected):
			gem.collected.connect(mission._on_xp_collected)
		if not gem.magnetized.is_connected(mission._on_xp_gem_magnetized):
			gem.magnetized.connect(mission._on_xp_gem_magnetized)
		if mission._gem_grid != null:
			mission._gem_grid.insert(gem, pos)


func _summarize_floats(values: Array[float]) -> Dictionary:
	if values.is_empty():
		return {"mean": 0.0, "p50": 0.0, "p95": 0.0, "p99": 0.0, "max": 0.0}
	var sorted: Array[float] = values.duplicate()
	sorted.sort()
	var total: float = 0.0
	for v: float in sorted:
		total += v
	var n: int = sorted.size()
	var p50_idx: int = clampi(int(floorf(0.50 * float(n - 1))), 0, n - 1)
	var p95_idx: int = clampi(int(floorf(0.95 * float(n - 1))), 0, n - 1)
	var p99_idx: int = clampi(int(floorf(0.99 * float(n - 1))), 0, n - 1)
	return {
		"mean": total / float(n),
		"p50": sorted[p50_idx],
		"p95": sorted[p95_idx],
		"p99": sorted[p99_idx],
		"max": sorted[n - 1],
	}


func _summarize_ints(values: Array[int]) -> Dictionary:
	if values.is_empty():
		return {"min": 0, "mean": 0.0, "max": 0}
	var mn: int = values[0]
	var mx: int = values[0]
	var total: int = 0
	for v: int in values:
		if v < mn:
			mn = v
		if v > mx:
			mx = v
		total += v
	return {
		"min": mn,
		"mean": float(total) / float(values.size()),
		"max": mx,
	}


func _write_report(results: Dictionary) -> void:
	var abs_out: String = ProjectSettings.globalize_path(_out_path) if _out_path.begins_with("res://") or _out_path.begins_with("user://") else _out_path
	var dir_path: String = abs_out.get_base_dir()
	if not dir_path.is_empty():
		DirAccess.make_dir_recursive_absolute(dir_path)
	var agent_out_gdignore: String = ProjectSettings.globalize_path("res://.agent_out/.gdignore")
	if not FileAccess.file_exists(agent_out_gdignore):
		DirAccess.make_dir_recursive_absolute(agent_out_gdignore.get_base_dir())
		var gi := FileAccess.open(agent_out_gdignore, FileAccess.WRITE)
		if gi != null:
			gi.store_string("")
			gi.close()

	var f := FileAccess.open(abs_out, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(results, "\t"))
		f.close()
