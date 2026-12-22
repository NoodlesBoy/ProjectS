extends TestBase

## Milestone 1 Unit Tests:
## - SamPlayer / CrowbarWeapon attacks_enabled gating
## - MissionControllerBase._should_advance_mission_timer() gating
## - AwakeningSplash (layer=20, PROCESS_MODE_ALWAYS, pause preservation, text & dismiss)
## - ObjectivePointer (layer=12, works while GameHUD.visible == false, 8-dir clamping)
## - DialogueBox Vietnamese 152-char alarm fit on 540x960 at font_scale 1.0 & 1.25
## - KccNpc, GalaxyS1Amoled, CrowbarPickup collision, visuals, and single-shot signals
## - M1 generated/imported sprite assets load cleanly with exact dimensions


class StubTimerMission extends MissionControllerBase:
	var allow_timer: bool = false
	var allow_spawn: bool = false

	func _ready() -> void:
		pass

	func _should_advance_mission_timer() -> bool:
		return allow_timer

	func _should_process_spawning() -> bool:
		return allow_spawn


func _spawn_sam_with_run_state(seed_val: int = 101, attacks_initially_enabled: bool = true) -> Array:
	var rs := RunState.new()
	rs.reset_for_mission("s1", seed_val)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	assert_not_null(sam)
	if not attacks_initially_enabled:
		sam.set_attacks_enabled(false)
	sam.global_position = Vector2.ZERO
	sam.setup(rs, Vector2(1024.0, 720.0))
	return [sam, rs]


func _spawn_enemy(enemy_id: String, pos: Vector2, target: Node2D) -> EnemyBase:
	var data := CampaignCatalog.get_enemy(enemy_id)
	assert_not_null(data)
	var enemy := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	assert_not_null(enemy)
	enemy.global_position = pos
	enemy.setup(data, target)
	return enemy


func test_t1_m1_01_sam_and_crowbar_attacks_enabled_hook() -> void:
	var pair_default := _spawn_sam_with_run_state(101, true)
	var sam_default: SamPlayer = pair_default[0]
	assert_true(sam_default.is_attacks_enabled(), "Sam attacks_enabled must default to true")
	assert_true(sam_default.crowbar_weapon.attacks_enabled, "CrowbarWeapon attacks_enabled must default to true")

	var pair := _spawn_sam_with_run_state(102, false)
	var sam: SamPlayer = pair[0]
	assert_false(sam.is_attacks_enabled(), "Disabling attacks before setup() must persist after setup()")
	assert_false(sam.crowbar_weapon.attacks_enabled, "CrowbarWeapon.attacks_enabled must stay false after setup()")

	var enemy := _spawn_enemy("enemy_drone_chaser", Vector2(48.0, 0.0), sam)
	var initial_hp: float = enemy.hp
	sam.crowbar_weapon.set("_cooldown_timer", 0.01)
	await step_physics_frames(8)
	assert_eq(enemy.hp, initial_hp, "Crowbar must not damage enemies while attacks_enabled is false")
	assert_almost_eq(float(sam.crowbar_weapon.get("_cooldown_timer")), 0.01, 0.0001, "Cooldown timer must not advance while attacks_enabled is false")

	sam.set_attacks_enabled(true)
	assert_true(sam.is_attacks_enabled())
	assert_true(sam.crowbar_weapon.attacks_enabled)
	await step_physics_frames(8)
	assert_lt(enemy.hp, initial_hp, "Crowbar must resume attacking after set_attacks_enabled(true)")


func test_t1_m1_02_mission_controller_base_timer_hook() -> void:
	var base_ctrl := MissionControllerBase.new()
	assert_true(bool(base_ctrl.call("_should_advance_mission_timer")), "Base _should_advance_mission_timer() must default to true")
	base_ctrl.free()

	var stub := StubTimerMission.new()
	mount_node(stub)
	var rs := RunState.new()
	rs.reset_for_mission("s1", 202)
	stub.run_state = rs
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	stub.sam = sam
	var w0 := WaveData.new()
	w0.start_time = 0.0
	w0.end_time = 1.0
	var w1 := WaveData.new()
	w1.start_time = 1.0
	w1.end_time = 20.0
	stub._waves = [w0, w1]

	stub.allow_timer = false
	stub._physics_process(0.75)
	stub._physics_process(0.75)
	assert_almost_eq(rs.elapsed_time, 0.0, 0.0001, "elapsed_time must stay 0 when _should_advance_mission_timer() is false")
	assert_eq(rs.wave_index, 0, "wave_index must stay 0 when timer is gated")

	stub.allow_timer = true
	stub._physics_process(1.25)
	assert_almost_eq(rs.elapsed_time, 1.25, 0.0001, "elapsed_time must advance once _should_advance_mission_timer() is true")
	assert_eq(rs.wave_index, 1, "wave_index must update once timer advances")


func test_t1_m1_03_awakening_splash_sequence_pause_and_text() -> void:
	var splash := mount_scene("res://ui/prologue/awakening_splash.tscn") as CanvasLayer
	assert_not_null(splash)
	assert_eq(splash.layer, 20)
	assert_eq(splash.process_mode, Node.PROCESS_MODE_ALWAYS)
	assert_false(splash.visible)

	var finished_count: Array[int] = [0]
	splash.connect("finished", func() -> void: finished_count[0] += 1)

	get_tree().paused = false
	splash.call("start_sequence")
	await step_process_frames(2)
	assert_true(splash.visible)
	assert_true(get_tree().paused, "AwakeningSplash must pause SceneTree while active")
	assert_eq((splash.get_node("%SpeakerLabel") as Label).text, "Sam")
	assert_eq((splash.get_node("%SplashText") as Label).text, "Đây là đâu ? Tôi là ai ?")
	assert_true(UiInspector.find_zero_size_visible_controls(splash).is_empty(), "No zero-size visible controls in AwakeningSplash")
	assert_true(UiInspector.find_unwired_buttons(splash).is_empty(), "ContinueButton must be wired in AwakeningSplash")

	splash.call("dismiss_for_test")
	assert_eq(finished_count[0], 1, "finished signal must emit once on dismiss")
	assert_false(splash.visible)
	assert_false(get_tree().paused, "AwakeningSplash must restore unpaused state")

	# Verify idempotency and prior-pause preservation
	splash.call("dismiss_for_test")
	assert_eq(finished_count[0], 1, "Second dismiss must be a no-op")

	get_tree().paused = true
	splash.call("start_sequence")
	await step_process_frames(1)
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(1)
	assert_eq(finished_count[0], 2, "confirm action must dismiss AwakeningSplash")
	assert_true(get_tree().paused, "AwakeningSplash must preserve prior paused=true state")
	get_tree().paused = false


func _make_portrait_viewport() -> SubViewport:
	var sv := SubViewport.new()
	sv.size = Vector2i(540, 960)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.gui_embed_subwindows = true
	mount_node(sv)
	return sv


func test_t1_m1_04_objective_pointer_works_with_hidden_hud() -> void:
	var sv := _make_portrait_viewport()
	var hud := (load("res://ui/hud/game_hud.tscn") as PackedScene).instantiate() as CanvasLayer
	assert_not_null(hud)
	sv.add_child(hud)
	hud.visible = false

	var pointer := (load("res://ui/hud/objective_pointer.tscn") as PackedScene).instantiate() as CanvasLayer
	assert_not_null(pointer)
	sv.add_child(pointer)
	assert_eq(pointer.layer, 12)
	assert_eq((pointer.get_node("Root") as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_false(bool(pointer.call("is_pointer_active")))

	var dirs: Array[Vector2] = [
		Vector2.RIGHT, Vector2(1.0, 1.0), Vector2.DOWN, Vector2(-1.0, 1.0),
		Vector2.LEFT, Vector2(-1.0, -1.0), Vector2.UP, Vector2(1.0, -1.0)
	]
	for d: Vector2 in dirs:
		pointer.call("update_pointer", true, d, 320.0, "Galaxy S1")
		await step_process_frames(1)
		assert_false(hud.visible, "GameHUD must stay hidden while ObjectivePointer operates")
		assert_true(bool(pointer.call("is_pointer_active")))
		var box := pointer.get_node("%PointerContainer") as Control
		assert_true(box.visible)
		assert_eq((pointer.get_node("%PointerText") as Label).text, "Galaxy S1 (10m)")
		var r: Rect2 = box.get_global_rect()
		assert_gte(r.position.x, 0.0, "Pointer must stay within left 540px bound for dir %s" % str(d))
		assert_lte(r.end.x, 540.0, "Pointer must stay within right 540px bound for dir %s" % str(d))
		assert_gte(r.position.y, 0.0, "Pointer must stay within top 960px bound for dir %s" % str(d))
		assert_lte(r.end.y, 960.0, "Pointer must stay within bottom 960px bound for dir %s" % str(d))

	assert_true(UiInspector.find_zero_size_visible_controls(pointer).is_empty())
	pointer.call("update_pointer", false, Vector2.RIGHT, 0.0, "")
	assert_false(bool(pointer.call("is_pointer_active")))


func test_t1_m1_05_dialogue_box_alarm_line_fits_viewport_at_both_font_scales() -> void:
	var alarm_text: String = "Chết rồi, ta quên chưa tắt báo động của toà nhà này, các Robot bảo vệ đang xác nhận ngươi là kẻ xâm nhập, hãy tìm lấy vũ khí và tự bảo vệ mình đi Sam"
	assert_eq(alarm_text.length(), 149)

	for sc: float in [1.0, 1.25]:
		CampaignProgress.update_settings({"font_scale": sc})
		for can_skip: bool in [true, false]:
			var sv := _make_portrait_viewport()
			var dlg := (load("res://ui/dialogue/dialogue_box.tscn") as PackedScene).instantiate() as CanvasLayer
			assert_not_null(dlg)
			sv.add_child(dlg)
			var lines: Array = [{
				"speaker": "Kiên Cún Con",
				"portrait": "kcc",
				"text": alarm_text
			}]
			dlg.call("start_dialogue", lines, can_skip)
			await step_process_frames(2)
			var text_lbl := dlg.get_node("%DialogueText") as Label
			text_lbl.visible_characters = -1
			await step_process_frames(2)

			assert_true(
				UiInspector.find_zero_size_visible_controls(dlg).is_empty(),
				"Zero-size controls in DialogueBox at scale=%.2f skip=%s" % [sc, str(can_skip)]
			)
			var panel := dlg.get_node("Root/BottomMargin/DialoguePanel") as Control
			var pr: Rect2 = panel.get_global_rect()
			assert_gte(pr.position.x, 0.0, "DialoguePanel left overflow at scale=%.2f skip=%s" % [sc, str(can_skip)])
			assert_lte(pr.end.x, 540.0, "DialoguePanel right overflow (%.1f > 540) at scale=%.2f skip=%s" % [pr.end.x, sc, str(can_skip)])
			assert_gte(pr.position.y, 0.0, "DialoguePanel top overflow at scale=%.2f skip=%s" % [sc, str(can_skip)])
			assert_lte(pr.end.y, 960.0, "DialoguePanel bottom overflow (%.1f > 960) at scale=%.2f skip=%s" % [pr.end.y, sc, str(can_skip)])
			assert_eq(
				text_lbl.get_visible_line_count(),
				text_lbl.get_line_count(),
				"Alarm dialogue lines must not clip vertically at scale=%.2f skip=%s" % [sc, str(can_skip)]
			)

			get_tree().paused = false
			sv.queue_free()
			_mounted_nodes.erase(sv)
			await step_process_frames(1)


func test_t1_m1_06_world_kcc_npc_galaxy_s1_and_crowbar_pickup() -> void:
	var pair := _spawn_sam_with_run_state(303, false)
	var sam: SamPlayer = pair[0]

	# KccNpc
	var kcc := mount_scene("res://world/kcc_npc.tscn") as KccNpc
	assert_not_null(kcc)
	assert_eq(kcc.proximity_area.collision_layer, 64)
	assert_eq(kcc.proximity_area.collision_mask, 2)
	assert_true(kcc.sprite.visible, "KccNpc Sprite2D must be visible when kcc_npc.png exists")
	var kcc_h: float = float(kcc.sprite.texture.get_height()) * kcc.sprite.scale.y
	assert_gte(kcc_h, 48.0)
	assert_lte(kcc_h, 114.0)

	var approach_count: Array[int] = [0]
	kcc.sam_approached.connect(func() -> void: approach_count[0] += 1)
	kcc.global_position = Vector2(500.0, 0.0)
	await step_physics_frames(2)
	assert_eq(approach_count[0], 0)
	assert_false(kcc.has_approached())

	sam.global_position = kcc.global_position
	await step_physics_frames(4)
	assert_eq(approach_count[0], 1, "KccNpc must emit sam_approached once when Sam enters proximity")
	assert_true(kcc.has_approached())
	kcc.trigger_approach()
	assert_eq(approach_count[0], 1, "KccNpc.trigger_approach() must remain idempotent")

	# GalaxyS1Amoled
	var gs1 := mount_scene("res://world/galaxy_s1_amoled.tscn") as GalaxyS1Amoled
	assert_not_null(gs1)
	assert_eq(gs1.collision_layer, 64)
	assert_eq(gs1.collision_mask, 2)
	assert_almost_eq(gs1.sprite.scale.x * float(gs1.sprite.texture.get_width()), 67.2, 0.5)
	assert_true(gs1.sprite.visible)
	var gs1_count: Array[int] = [0]
	gs1.collected.connect(func() -> void: gs1_count[0] += 1)
	gs1.global_position = sam.global_position
	await step_physics_frames(4)
	assert_eq(gs1_count[0], 1, "GalaxyS1Amoled must emit collected once on player overlap")

	# CrowbarPickup
	var cbp := mount_scene("res://world/crowbar_pickup.tscn") as CrowbarPickup
	assert_not_null(cbp)
	assert_eq(cbp.collision_layer, 64)
	assert_eq(cbp.collision_mask, 2)
	assert_almost_eq(cbp.sprite.scale.x * float(cbp.sprite.texture.get_width()), 67.2, 0.5)
	assert_true(cbp.sprite.visible)
	var cbp_count: Array[int] = [0]
	cbp.collected.connect(func() -> void: cbp_count[0] += 1)
	cbp.global_position = sam.global_position
	await step_physics_frames(4)
	assert_eq(cbp_count[0], 1, "CrowbarPickup must emit collected once on player overlap")


func test_t1_m1_07_m1_sprite_assets_load_cleanly() -> void:
	var expected_sizes: Dictionary = {
		"res://assets/sprites/s1_awakening_1.png": Vector2i(540, 960),
		"res://assets/sprites/s1_awakening_2.png": Vector2i(540, 960),
		"res://assets/sprites/s1_awakening_3.png": Vector2i(540, 960),
		"res://assets/sprites/kcc_npc.png": Vector2i(480, 480),
		"res://assets/sprites/item_galaxy_s1.png": Vector2i(192, 192),
		"res://assets/sprites/item_crowbar_pickup.png": Vector2i(192, 192)
	}
	for path: String in expected_sizes.keys():
		assert_true(ResourceLoader.exists(path), "Asset must exist: %s" % path)
		var tex := load(path) as Texture2D
		assert_not_null(tex, "Asset must load as Texture2D: %s" % path)
		assert_eq(Vector2i(tex.get_size()), expected_sizes[path], "Unexpected dimensions for %s" % path)
