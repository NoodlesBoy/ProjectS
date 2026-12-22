extends "res://tests/helpers/test_base.gd"


func test_enemies_always_spawn_outside_visible_viewport_across_stages() -> void:
	var stage_paths: Array[String] = [
		"res://missions/s1_rd_center.tscn",
		"res://missions/s3_danang_beach.tscn",
		"res://missions/s5_dragon_bridge.tscn",
		"res://missions/s6_mekong_floating_market.tscn",
		"res://missions/s7_tra_su_forest.tscn",
		"res://missions/s8_thach_dong_cave.tscn",
		"res://missions/s23_ben_thanh_night.tscn",
		"res://missions/s27_liveevent_unpacked.tscn",
	]
	for sp: String in stage_paths:
		var mission := mount_scene(sp) as MissionControllerBase
		assert_not_null(mission, "Failed to mount %s" % sp)
		await step_physics_frames(2)
		var vis_rect: Rect2 = mission._get_visible_world_rect()
		for _i: int in range(16):
			var pos: Vector2 = mission._find_safe_spawn_position()
			assert_false(
				vis_rect.has_point(pos),
				"Stage %s spawned inside visible viewport %s at %s" % [sp, str(vis_rect), str(pos)]
			)
		mission.queue_free()
		await step_physics_frames(2)
