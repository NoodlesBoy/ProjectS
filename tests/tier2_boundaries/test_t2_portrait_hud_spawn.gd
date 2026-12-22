extends TestBase

const HUD_SCENE: PackedScene = preload("res://ui/hud/game_hud.tscn")


func test_portrait_viewport_configured() -> void:
	var w: int = int(ProjectSettings.get_setting("display/window/size/viewport_width", 0))
	var h: int = int(ProjectSettings.get_setting("display/window/size/viewport_height", 0))
	assert_eq(w, 1080, "Viewport width should be 1080 (portrait)")
	assert_eq(h, 1920, "Viewport height should be 1920 (portrait)")
	assert_lt(w, h, "Game must run in portrait orientation")


func test_hud_matches_portrait_reference_layout() -> void:
	var hud: CanvasLayer = HUD_SCENE.instantiate() as CanvasLayer
	add_child_autofree(hud)
	await get_tree().process_frame

	assert_null(hud.get_node_or_null("%HpBar"), "HP bar must not be on top HUD")
	assert_null(hud.get_node_or_null("%HpLabel"), "HP numbers must not be on top HUD")

	var lvl_lbl: Label = hud.get_node("%LevelLabel") as Label
	assert_not_null(lvl_lbl)
	assert_eq(lvl_lbl.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER, "Level text centered in XP bar")
	assert_eq(lvl_lbl.vertical_alignment, VERTICAL_ALIGNMENT_CENTER)

	hud.call("update_vitals", 60.0, 100.0, 20.0, 50.0, 3)
	assert_eq(lvl_lbl.text, "LV 3")

	hud.call("update_timer", 52.0, 105.0, 1, 20, 7)
	var timer_lbl: Label = hud.get_node("%TimerLabel") as Label
	var gold_lbl: Label = hud.get_node("%GoldLabel") as Label
	var kills_lbl: Label = hud.get_node("%KillsLabel") as Label
	assert_eq(timer_lbl.text, "00:52")
	assert_eq(gold_lbl.text, "7")
	assert_eq(kills_lbl.text, "20")

	var grid: GridContainer = hud.get_node("%ItemIconsGrid") as GridContainer
	assert_not_null(grid)
	hud.call("update_upgrades", [
		{"id": "upg_crowbar_force", "name": "Force", "icon_path": "res://assets/icons/upg_damage.png", "level": 2}
	])
	assert_gte(grid.get_child_count(), 6, "Icon grid displays collected items & slots")


func test_sam_underfoot_health_bar_has_no_numbers_and_scales() -> void:
	var s1: S1RdCenterMission = mount_s1_active_combat()
	await get_tree().process_frame

	var hb: Node2D = s1.sam.get_node_or_null("HealthBar") as Node2D
	assert_not_null(hb, "Sam must have an under-foot HealthBar")
	assert_gt(hb.position.y, 0.0, "HealthBar must sit below Sam's feet")
	for child: Node in hb.get_children():
		assert_false(child is Label, "Under-foot health bar must not display numbers")

	var fill: ColorRect = hb.get_node("Fill") as ColorRect
	var full_w: float = fill.size.x
	s1.run_state.hp = s1.run_state.max_hp * 0.5
	s1.sam.call("_update_health_bar")
	assert_almost_eq(fill.size.x, full_w * 0.5, 0.5, "HealthBar width scales with HP ratio")


func test_enemies_never_spawn_inside_visible_camera_rect() -> void:
	var s1: S1RdCenterMission = mount_s1_active_combat()
	await get_tree().process_frame

	var test_positions: Array[Vector2] = [
		Vector2.ZERO,
		Vector2(650.0, 0.0),
		Vector2(-650.0, -400.0),
		Vector2(600.0, 420.0)
	]
	for sam_pos: Vector2 in test_positions:
		s1.sam.global_position = sam_pos
		var vis_rect: Rect2 = s1.call("_get_visible_world_rect") as Rect2
		for _i: int in range(25):
			var sp: Vector2 = s1.call("_find_safe_spawn_position") as Vector2
			assert_false(vis_rect.has_point(sp), "Enemy spawn %s must be outside visible rect %s" % [str(sp), str(vis_rect)])
