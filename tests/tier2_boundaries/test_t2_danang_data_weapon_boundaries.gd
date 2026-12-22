extends TestBase

## Tier 2 Boundary & Negative Tests — Da Nang Data, Enemies, S-Beam, Progression & Canon (25 tests)
## Covers Features F1 (5), F2 (5), F3 (5), F7 (5), F8 (5).

const DANANG_ENEMY_IDS: Array[String] = [
	"enemy_danang_crab",
	"enemy_danang_skimmer",
	"enemy_danang_golem",
	"enemy_danang_lantern"
]


func _find_s_beam_weapon(sam: Node) -> Node:
	if sam == null:
		return null
	var prop: Variant = sam.get("s_beam_weapon")
	if prop is Node:
		return prop as Node
	var by_name: Node = sam.get_node_or_null("SBeamWeapon")
	if by_name != null:
		return by_name
	var crowbar_var: Variant = sam.get("crowbar_weapon")
	for child: Node in sam.get_children():
		if child == crowbar_var:
			continue
		var sc: Variant = child.get_script()
		if sc is Script and (sc as Script).resource_path.to_lower().contains("s_beam"):
			return child
		var nm: String = child.name.to_lower()
		if nm.contains("sbeam") or nm.contains("s_beam"):
			return child
	return null


func _disable_crowbar(sam: Node) -> void:
	var cw: Variant = sam.get("crowbar_weapon")
	if cw is Node:
		(cw as Node).set("attacks_enabled", false)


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
	dir.list_dir_end()


# ==============================================================================
# F1 Boundaries — Catalog, Waves, MissionData, Playability & MissionSelect (5)
# ==============================================================================

func test_t2_f1_01_scene_router_rejects_forbidden_and_empty_mission_ids() -> void:
	for bad_id: String in ["s11", "s99", ""]:
		SceneRouter.selected_mission_id = "s1"
		SceneRouter.start_mission(bad_id)
		await step_process_frames(2)
		var cs: Node = get_tree().current_scene
		assert_not_null(cs, "SceneRouter.start_mission('%s') must route safely without crashing" % bad_id)
		if cs != null:
			assert_eq(cs.scene_file_path, SceneRouter.MISSION_SELECT_SCENE, "Invalid mission '%s' must fall back to MissionSelect" % bad_id)
	SceneRouter.selected_mission_id = "s1"


func test_t2_f1_02_catalog_waves_empty_for_invalid_and_sorted_positive_for_s3_to_s5() -> void:
	for bad_id: String in ["", "s11", "s19", "nonexistent_stage"]:
		var bad_waves: Array[WaveData] = CampaignCatalog.get_waves_for_mission(bad_id)
		assert_true(bad_waves.is_empty(), "Invalid mission '%s' must have zero waves" % bad_id)

	for mid: String in ["s3", "s4", "s5"]:
		var waves: Array[WaveData] = CampaignCatalog.get_waves_for_mission(mid)
		assert_false(waves.is_empty(), "Mission '%s' must define waves" % mid)
		if waves.is_empty():
			continue
		var prev_idx: int = -1
		for w: WaveData in waves:
			assert_not_null(w)
			if w == null:
				continue
			assert_eq(w.mission_id, mid)
			assert_gt(w.wave_index, prev_idx, "Waves for '%s' must be strictly sorted by wave_index" % mid)
			prev_idx = w.wave_index
			assert_gt(w.end_time, w.start_time, "Wave %d of '%s' must have positive duration" % [w.wave_index, mid])
			assert_gt(w.spawn_interval, 0.0)
			assert_gt(w.max_active, 0)
			assert_false(w.enemy_weights.is_empty(), "Wave %d of '%s' must have enemy_weights" % [w.wave_index, mid])
			for eid_var: Variant in w.enemy_weights.keys():
				var eid: String = str(eid_var)
				assert_not_null(CampaignCatalog.get_enemy(eid), "Wave enemy '%s' must exist in CampaignCatalog" % eid)


func test_t2_f1_03_danang_mission_data_durations_spawn_times_and_arena_bounds() -> void:
	for mid: String in ["s3", "s4", "s5"]:
		var md: MissionData = CampaignCatalog.get_mission(mid)
		assert_not_null(md, "MissionData '%s' must exist" % mid)
		if md == null:
			continue
		assert_eq(md.id, mid)
		assert_eq(md.generation_id, mid)
		assert_eq(md.region_name, "Bãi biển / Đà Nẵng")
		assert_gt(md.duration_sec, 0.0, "%s duration_sec must be positive" % mid)
		assert_gt(md.antenna_spawn_time, 0.0, "%s antenna_spawn_time must be positive" % mid)
		assert_lte(md.antenna_spawn_time, md.duration_sec, "%s pickup spawn time must not exceed duration" % mid)
		assert_gte(md.arena_half_size.x * 2.0, 540.0, "%s full arena width must be >= 540 viewport" % mid)
		assert_gte(md.arena_half_size.y * 2.0, 960.0, "%s full arena height must be >= 960 viewport" % mid)


func test_t2_f1_04_generation_playability_all_18_generations_true() -> void:
	for gid: String in CampaignCatalog.GENERATION_SEQUENCE:
		var gen: GenerationData = CampaignCatalog.get_generation(gid)
		assert_not_null(gen, "GenerationData '%s' must exist" % gid)
		if gen == null:
			continue
		assert_true(gen.is_playable_in_build, "Generation '%s' must have is_playable_in_build == true" % gid)
		assert_true(gen.is_item_canon, "Generation '%s' must have is_item_canon == true" % gid)


func test_t2_f1_05_mission_select_locks_s3_to_s5_fresh_and_unlocks_sequentially_540px() -> void:
	var ms_fresh: Control = mount_scene("res://ui/menus/mission_select.tscn") as Control
	assert_not_null(ms_fresh)
	if ms_fresh == null:
		return
	await step_process_frames(2)
	assert_lte(ms_fresh.get_combined_minimum_size().x, 540.0, "MissionSelect must fit 540px width")
	var grid_fresh: GridContainer = ms_fresh.get_node("%MissionGrid") as GridContainer
	assert_not_null(grid_fresh)
	if grid_fresh == null:
		return
	assert_eq(grid_fresh.get_child_count(), 18)
	for card_idx: int in [2, 3, 4]:
		var card: Node = grid_fresh.get_child(card_idx)
		if card is Control:
			assert_lte((card as Control).get_combined_minimum_size().x, 512.0)
		var btns: Array[BaseButton] = UiInspector.collect_buttons(card)
		assert_false(btns.is_empty(), "Playable card %d (s%d) must have a Play button" % [card_idx, card_idx + 1])
		for b: BaseButton in btns:
			assert_true(b.disabled, "Card %d must be disabled on fresh save" % card_idx)

	ms_fresh.queue_free()
	_mounted_nodes.erase(ms_fresh)
	await step_process_frames(2)

	CampaignProgress.complete_mission("s1")
	assert_true(CampaignProgress.is_mission_unlocked("s2"))
	assert_false(CampaignProgress.is_mission_unlocked("s3"))

	CampaignProgress.complete_mission("s2")
	assert_true(CampaignProgress.is_mission_unlocked("s3"))
	assert_false(CampaignProgress.is_mission_unlocked("s4"))

	CampaignProgress.complete_mission("s3")
	assert_true(CampaignProgress.is_mission_unlocked("s4"))
	assert_false(CampaignProgress.is_mission_unlocked("s5"))

	CampaignProgress.complete_mission("s4")
	assert_true(CampaignProgress.is_mission_unlocked("s5"))

	var ms_unlocked: Control = mount_scene("res://ui/menus/mission_select.tscn") as Control
	assert_not_null(ms_unlocked)
	if ms_unlocked == null:
		return
	await step_process_frames(2)
	assert_lte(ms_unlocked.get_combined_minimum_size().x, 540.0)
	assert_true(UiInspector.find_zero_size_visible_controls(ms_unlocked).is_empty())
	var grid_unlocked: GridContainer = ms_unlocked.get_node_or_null("%MissionGrid") as GridContainer
	assert_not_null(grid_unlocked)
	if grid_unlocked == null:
		return
	assert_gte(grid_unlocked.get_child_count(), 5)
	if grid_unlocked.get_child_count() < 5:
		return
	for card_idx: int in [0, 1, 2, 3, 4]:
		var card: Node = grid_unlocked.get_child(card_idx)
		var btns: Array[BaseButton] = UiInspector.collect_buttons(card)
		assert_false(btns.is_empty(), "Unlocked playable card %d must have Play button" % card_idx)
		for b: BaseButton in btns:
			assert_false(b.disabled, "Card %d must be enabled once unlocked" % card_idx)


# ==============================================================================
# F2 Boundaries — Da Nang Enemies Damage, Death, Telegraph, Pooling, Art (5)
# ==============================================================================

func test_t2_f2_01_danang_enemies_ignore_zero_negative_and_nan_damage() -> void:
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s3", 201)
	var sam: SamPlayer = mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	assert_not_null(sam)
	if sam == null:
		return
	sam.setup(rs, Vector2(1024.0, 960.0))

	for eid: String in DANANG_ENEMY_IDS:
		var ed: EnemyData = CampaignCatalog.get_enemy(eid)
		assert_not_null(ed, "Missing Da Nang EnemyData '%s'" % eid)
		if ed == null:
			continue
		var enemy: EnemyBase = mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
		assert_not_null(enemy)
		if enemy == null:
			continue
		enemy.global_position = Vector2(180.0, 0.0)
		enemy.setup(ed, sam)
		var hp_before: float = enemy.hp
		assert_false(enemy.take_damage(0.0), "%s must ignore 0.0 damage" % eid)
		assert_almost_eq(enemy.hp, hp_before, 0.001)
		assert_false(enemy.take_damage(-50.0), "%s must ignore -50.0 damage" % eid)
		assert_almost_eq(enemy.hp, hp_before, 0.001)
		assert_false(enemy.take_damage(NAN), "%s must ignore NAN damage" % eid)
		assert_false(is_nan(enemy.hp), "%s HP must never become NaN" % eid)
		assert_almost_eq(enemy.hp, hp_before, 0.001)
		assert_true(enemy.is_alive())
		enemy.queue_free()
		_mounted_nodes.erase(enemy)
	await step_process_frames(2)


func test_t2_f2_02_danang_enemy_overkill_emits_died_once_no_double_xp() -> void:
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s3", 202)
	var sam: SamPlayer = mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	assert_not_null(sam)
	if sam == null:
		return
	sam.setup(rs, Vector2(1024.0, 960.0))

	for eid: String in ["enemy_danang_crab", "enemy_danang_golem"]:
		var ed: EnemyData = CampaignCatalog.get_enemy(eid)
		assert_not_null(ed, "Missing EnemyData '%s'" % eid)
		if ed == null:
			continue
		var enemy: EnemyBase = mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
		assert_not_null(enemy)
		if enemy == null:
			continue
		enemy.global_position = Vector2(200.0, 0.0)
		enemy.setup(ed, sam)
		var died_count: Array[int] = [0]
		var total_xp: Array[int] = [0]
		enemy.died.connect(func(_e: Node2D, _p: Vector2, xp: int) -> void:
			died_count[0] += 1
			total_xp[0] += xp
		)
		assert_true(enemy.take_damage(999999.0))
		assert_false(enemy.take_damage(999999.0))
		assert_false(enemy.take_damage(50.0))
		assert_eq(died_count[0], 1, "%s overkill must emit died exactly once" % eid)
		assert_eq(total_xp[0], ed.xp_value, "%s overkill must yield xp_value once" % eid)
		enemy.queue_free()
		_mounted_nodes.erase(enemy)
	await step_process_frames(2)


func test_t2_f2_03_danang_lantern_cancels_pending_telegraph_on_death_before_firing() -> void:
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s4", 203)
	var sam: SamPlayer = mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	assert_not_null(sam)
	if sam == null:
		return
	sam.global_position = Vector2.ZERO
	sam.setup(rs, Vector2(1024.0, 960.0))
	sam.set_attacks_enabled(false)

	var ed: EnemyData = CampaignCatalog.get_enemy("enemy_danang_lantern")
	assert_not_null(ed, "Missing EnemyData 'enemy_danang_lantern'")
	if ed == null:
		return
	assert_true(ed.shoots_projectiles, "enemy_danang_lantern must shoot projectiles")

	var container: Node2D = mount_node(Node2D.new()) as Node2D
	var lantern: EnemyBase = load("res://actors/enemies/enemy_base.tscn").instantiate() as EnemyBase
	assert_not_null(lantern)
	if lantern == null:
		return
	container.add_child(lantern)
	lantern.global_position = Vector2(220.0, 0.0)
	lantern.setup(ed, sam)
	lantern.set("_fire_timer", 0.01)
	await step_physics_frames(3)
	assert_true(bool(lantern.get("_is_telegraphing")), "Lantern enemy must enter telegraph state before firing")

	var children_before: int = container.get_child_count()
	var proj_before: int = get_tree().get_nodes_in_group("enemy_projectiles").size()
	lantern.take_damage(99999.0)
	await step_physics_frames(45)
	assert_lte(container.get_child_count(), children_before, "Dead lantern must not spawn projectile")
	assert_lte(get_tree().get_nodes_in_group("enemy_projectiles").size(), proj_before, "Dead lantern must not leave active projectile")


func test_t2_f2_04_enemy_pool_exhaustion_and_reuse_clears_stale_velocity_hp_status() -> void:
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s3", 204)
	var sam: SamPlayer = mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	assert_not_null(sam)
	if sam == null:
		return
	sam.setup(rs, Vector2(1024.0, 960.0))

	var golem_data: EnemyData = CampaignCatalog.get_enemy("enemy_danang_golem")
	var crab_data: EnemyData = CampaignCatalog.get_enemy("enemy_danang_crab")
	assert_not_null(golem_data)
	assert_not_null(crab_data)
	if golem_data == null or crab_data == null:
		return

	var parent: Node2D = mount_node(Node2D.new()) as Node2D
	var enemy_packed: PackedScene = load("res://actors/enemies/enemy_base.tscn") as PackedScene
	var pool: ObjectPool = ObjectPool.new(enemy_packed, parent, 2)

	var e1: EnemyBase = pool.acquire() as EnemyBase
	var e2: EnemyBase = pool.acquire() as EnemyBase
	assert_not_null(e1)
	assert_not_null(e2)
	assert_true(pool.is_exhausted())
	assert_null(pool.acquire(), "Pool at max_size=2 must return null when exhausted")

	e1.setup(golem_data, sam)
	e1.take_damage(10.0, Vector2(400.0, -300.0))
	e1.set("_is_telegraphing", true)
	e1.set("_contact_cd", 0.5)
	pool.release(e1)
	assert_false(pool.is_exhausted())

	e1.reset_for_pool()
	assert_eq(e1.get("_knockback_vel"), Vector2.ZERO, "reset_for_pool must clear _knockback_vel")
	assert_false(bool(e1.get("_is_telegraphing")), "reset_for_pool must clear telegraph flag")
	assert_false(bool(e1.get("_is_dead")), "reset_for_pool must clear _is_dead")
	assert_almost_eq(float(e1.get("_contact_cd")), 0.0, 0.001, "reset_for_pool must clear _contact_cd")
	assert_null(e1.enemy_data, "reset_for_pool must clear enemy_data")

	var reused: EnemyBase = pool.acquire() as EnemyBase
	assert_eq(reused, e1, "Pool must reuse released enemy instance")
	reused.setup(crab_data, sam)
	assert_almost_eq(reused.hp, crab_data.max_hp, 0.001, "Reused enemy must reset HP cleanly to new EnemyData")
	assert_true(reused.is_alive())
	assert_eq(reused.get("_knockback_vel"), Vector2.ZERO)
	assert_false(bool(reused.get("_is_telegraphing")))
	pool.clear()
	await step_process_frames(2)


func test_t2_f2_05_all_4_danang_enemy_spritesheets_384x96_with_nonzero_alpha() -> void:
	for eid: String in DANANG_ENEMY_IDS:
		var ed: EnemyData = CampaignCatalog.get_enemy(eid)
		assert_not_null(ed, "Missing EnemyData '%s'" % eid)
		if ed == null:
			continue
		assert_false(ed.sprite_path.is_empty(), "%s sprite_path must not be empty" % eid)
		assert_true(ResourceLoader.exists(ed.sprite_path), "Missing spritesheet '%s' for %s" % [ed.sprite_path, eid])
		if not ResourceLoader.exists(ed.sprite_path):
			continue
		var tex: Texture2D = load(ed.sprite_path) as Texture2D
		assert_not_null(tex)
		if tex == null:
			continue
		assert_eq(tex.get_width(), 1024, "%s spritesheet width must be 1024 (4x1 of 256x256 HD)" % eid)
		assert_eq(tex.get_height(), 256, "%s spritesheet height must be 256 (4x1 of 256x256 HD)" % eid)
		var img: Image = tex.get_image()
		assert_not_null(img)
		if img == null:
			continue
		var fw: int = img.get_width() / 4
		var fh: int = img.get_height()
		for frame_idx: int in range(4):
			var has_opaque: bool = false
			var x_start: int = frame_idx * fw
			for y: int in range(0, fh, 4):
				for x: int in range(x_start, mini(x_start + fw, img.get_width()), 4):
					if img.get_pixel(x, y).a > 0.05:
						has_opaque = true
						break
				if has_opaque:
					break
			assert_true(has_opaque, "%s frame %d must contain nonzero alpha pixels" % [eid, frame_idx])

# ==============================================================================
# F3 Boundaries — SBeamWeapon Gating, Zero Enemies, Upgrade Pool & Clamps (5)
# ==============================================================================

func test_t2_f3_01_s_beam_weapon_does_not_attack_when_locked_or_disabled() -> void:
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s3", 301)
	var sam: SamPlayer = mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	assert_not_null(sam)
	if sam == null:
		return
	sam.global_position = Vector2.ZERO
	sam.setup(rs, Vector2(1024.0, 960.0))
	_disable_crowbar(sam)

	var s_beam: Node = _find_s_beam_weapon(sam)
	assert_not_null(s_beam, "SamPlayer must mount SBeamWeapon")
	if s_beam == null:
		return

	var enemy: EnemyBase = mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	assert_not_null(enemy)
	if enemy == null:
		return
	enemy.global_position = Vector2(64.0, 0.0)
	enemy.setup(CampaignCatalog.get_enemy("enemy_drone_chaser"), sam)
	var hp_before: float = enemy.hp

	s_beam.set("_cooldown_timer", 0.01)
	await step_physics_frames(12)
	assert_almost_eq(enemy.hp, hp_before, 0.001, "SBeamWeapon must NOT deal damage when perm_s3_s_beam is locked")

	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_t2_f3_01")
	if sam.has_method("refresh_unlocked_weapons"):
		sam.call("refresh_unlocked_weapons")
	sam.set_attacks_enabled(false)
	s_beam.set("_cooldown_timer", 0.01)
	await step_physics_frames(12)
	assert_almost_eq(enemy.hp, hp_before, 0.001, "SBeamWeapon must NOT deal damage when attacks_enabled == false")


func test_t2_f3_02_s_beam_weapon_handles_zero_enemies_in_range_cleanly() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_t2_f3_02")
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s3", 302)
	var sam: SamPlayer = mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	assert_not_null(sam)
	if sam == null:
		return
	sam.global_position = Vector2.ZERO
	sam.setup(rs, Vector2(1024.0, 960.0))
	_disable_crowbar(sam)

	var s_beam: Node = _find_s_beam_weapon(sam)
	assert_not_null(s_beam, "SamPlayer must mount SBeamWeapon")
	if s_beam == null:
		return

	s_beam.set("_cooldown_timer", 0.01)
	await step_physics_frames(8)
	assert_almost_eq(rs.damage_dealt, 0.0, 0.001)

	var far_enemy: EnemyBase = mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	assert_not_null(far_enemy)
	if far_enemy == null:
		return
	far_enemy.global_position = Vector2(460.0, 0.0)
	far_enemy.setup(CampaignCatalog.get_enemy("enemy_drone_chaser"), sam)
	var hp_before: float = far_enemy.hp
	s_beam.set("_cooldown_timer", 0.01)
	await step_physics_frames(8)
	assert_almost_eq(far_enemy.hp, hp_before, 0.001, "SBeamWeapon must not hit out-of-range enemy")


func test_t2_f3_03_s_beam_run_upgrades_never_appear_when_perm_s3_locked() -> void:
	var s_beam_upgs: Array[RunUpgradeData] = []
	for u: RunUpgradeData in CampaignCatalog.get_run_upgrades():
		if u.required_permanent_upgrade_id == "perm_s3_s_beam":
			s_beam_upgs.append(u)
	assert_false(s_beam_upgs.is_empty(), "Catalog must include S-Beam RunUpgradeData gated by perm_s3_s_beam")

	var rs: RunState = RunState.new()
	rs.reset_for_mission("s3", 303)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	for seed_val: int in [1, 7, 42, 99, 777]:
		rng.seed = seed_val
		var choices: Array[RunUpgradeData] = rs.get_valid_upgrade_choices(50, rng)
		for c: RunUpgradeData in choices:
			assert_ne(c.required_permanent_upgrade_id, "perm_s3_s_beam", "Locked S-Beam upgrade '%s' must not appear" % c.id)

	for u: RunUpgradeData in s_beam_upgs:
		rs.apply_run_upgrade(u.id)
		assert_eq(rs.get_upgrade_level(u.id), 0, "Applying locked S-Beam upgrade '%s' must be rejected" % u.id)


func test_t2_f3_04_maxed_s_beam_run_upgrades_excluded_from_choices() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_t2_f3_04")
	var s_beam_upgs: Array[RunUpgradeData] = []
	for u: RunUpgradeData in CampaignCatalog.get_run_upgrades():
		if u.required_permanent_upgrade_id == "perm_s3_s_beam":
			s_beam_upgs.append(u)
	assert_false(s_beam_upgs.is_empty(), "Catalog must include S-Beam RunUpgradeData")
	if s_beam_upgs.is_empty():
		return

	var rs: RunState = RunState.new()
	rs.reset_for_mission("s3", 304)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 304
	var initial_choices: Array[RunUpgradeData] = rs.get_valid_upgrade_choices(50, rng)
	var saw_s_beam_initially: bool = false
	for c: RunUpgradeData in initial_choices:
		if c.required_permanent_upgrade_id == "perm_s3_s_beam":
			saw_s_beam_initially = true
			break
	assert_true(saw_s_beam_initially, "Unlocked S-Beam upgrades must appear in pool before being maxed")

	for u: RunUpgradeData in s_beam_upgs:
		for _lvl: int in range(u.max_level):
			rs.apply_run_upgrade(u.id)
		assert_eq(rs.get_upgrade_level(u.id), u.max_level)

	for seed_val: int in [11, 22, 33, 44]:
		rng.seed = seed_val
		var after_choices: Array[RunUpgradeData] = rs.get_valid_upgrade_choices(50, rng)
		for c: RunUpgradeData in after_choices:
			for u: RunUpgradeData in s_beam_upgs:
				assert_ne(c.id, u.id, "Maxed S-Beam upgrade '%s' must be excluded" % u.id)


func test_t2_f3_05_s_beam_cooldown_and_range_clamps_under_extreme_modifiers() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_t2_f3_05")
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s3", 305)
	rs.temp_modifiers = {
		"attack_speed_pct": 50.0,
		"cooldown_reduction_pct": 0.99,
		"range_pct": 20.0,
		"damage_pct": 3.0
	}
	var sam: SamPlayer = mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	assert_not_null(sam)
	if sam == null:
		return
	sam.global_position = Vector2.ZERO
	sam.setup(rs, Vector2(1024.0, 960.0))
	_disable_crowbar(sam)

	var stats: Dictionary = rs.get_computed_stats()
	assert_lte(float(stats["attack_speed"]), 4.0)
	assert_gte(float(stats["cooldown_multiplier"]), 0.28)
	assert_lte(float(stats["range_multiplier"]), 2.5)

	var s_beam: Node = _find_s_beam_weapon(sam)
	assert_not_null(s_beam)
	if s_beam == null:
		return

	var w_data: WeaponData = CampaignCatalog.get_weapon("weapon_s_beam")
	assert_not_null(w_data)
	if w_data == null:
		return
	var out_of_range_enemy: EnemyBase = mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	assert_not_null(out_of_range_enemy)
	if out_of_range_enemy == null:
		return
	out_of_range_enemy.global_position = Vector2(w_data.range_px * 2.5 + 80.0, 0.0)
	out_of_range_enemy.setup(CampaignCatalog.get_enemy("enemy_drone_chaser"), sam)
	var far_hp_before: float = out_of_range_enemy.hp

	s_beam.set("_cooldown_timer", 0.01)
	await step_physics_frames(4)
	var cd_after: Variant = s_beam.get("_cooldown_timer")
	if cd_after != null:
		assert_gt(float(cd_after), 0.0, "SBeamWeapon cooldown must remain strictly positive under extreme haste")
		assert_true(is_finite(float(cd_after)))
	assert_almost_eq(out_of_range_enemy.hp, far_hp_before, 0.001, "SBeamWeapon range clamp must prevent hitting beyond 2.5x range")

	rs.temp_modifiers = {"attack_speed_pct": -0.99, "cooldown_reduction_pct": -5.0, "range_pct": -0.99}
	sam.invalidate_stats_cache()
	var neg_stats: Dictionary = rs.get_computed_stats()
	assert_gte(float(neg_stats["range_multiplier"]), 0.5)
	assert_lte(float(neg_stats["cooldown_multiplier"]), 2.5)
	s_beam.set("_cooldown_timer", 0.01)
	await step_physics_frames(4)


# ==============================================================================
# F7 Boundaries — Claim Dedup, S3 Re-complete, Save Resilience, Stat Clamps (5)
# ==============================================================================

func test_t2_f7_01_claim_permanent_upgrade_rejects_empty_and_duplicates_s3_to_s5() -> void:
	assert_false(CampaignProgress.claim_permanent_upgrade("", "evt_empty_danang"))
	assert_true(CampaignProgress.unlocked_permanent_upgrades.is_empty())

	var pairs: Array[Array] = [
		["perm_s3_s_beam", "s3_beam_pickup"],
		["perm_s4_gorilla_glass", "s4_gorilla_helmet"],
		["perm_s5_ip67", "s5_ip67_armor"]
	]
	for pair: Array in pairs:
		var upg_id: String = str(pair[0])
		var evt_id: String = str(pair[1])
		assert_true(CampaignProgress.claim_permanent_upgrade(upg_id, evt_id), "First claim of %s must succeed" % upg_id)
		assert_false(CampaignProgress.claim_permanent_upgrade(upg_id, evt_id + "_dup_u"), "Duplicate upgrade_id %s must fail" % upg_id)
		assert_false(CampaignProgress.claim_permanent_upgrade("perm_s1_super_amoled", evt_id), "Duplicate reward_event_id %s must fail" % evt_id)

	assert_eq(CampaignProgress.unlocked_permanent_upgrades.size(), 3)
	assert_false(CampaignProgress.has_permanent_upgrade("perm_s1_super_amoled"))


func test_t2_f7_02_completing_already_completed_s3_does_not_corrupt_s4_or_s5() -> void:
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	var next_first: String = CampaignProgress.complete_mission("s3")
	var next_second: String = CampaignProgress.complete_mission("s3")
	assert_eq(next_first, "s4")
	assert_eq(next_second, "s4")
	assert_eq(CampaignProgress.completed_missions.count("s3"), 1)
	assert_eq(CampaignProgress.unlocked_missions.count("s4"), 1)
	assert_false(CampaignProgress.is_mission_completed("s4"))
	assert_false(CampaignProgress.is_mission_unlocked("s5"))


func test_t2_f7_03_save_load_s3_to_s5_with_malformed_and_extra_json_fields_safe() -> void:
	var payload: Dictionary = {
		"save_version": 1,
		"extra_unknown_field": {"nested": [1, 2, 3]},
		"unlocked_missions": ["s1", "s2", "s3", "s11", "s15", 42, null, "s4", "s5"],
		"completed_missions": ["s1", "s12", "s2", "s3", "s4"],
		"claimed_rewards": ["s3_beam_pickup", 99, "s4_gorilla_helmet"],
		"unlocked_permanent_upgrades": ["perm_s3_s_beam", "perm_s4_gorilla_glass"],
		"seen_dialogues": ["dlg_s3_kcc_briefing"],
		"story_flags": {"danang_stage": 4, "extra_flag": true}
	}
	var f: FileAccess = FileAccess.open(SaveManager.get_active_save_path(), FileAccess.WRITE)
	assert_not_null(f)
	if f == null:
		return
	f.store_string(JSON.stringify(payload))
	f.close()

	CampaignProgress.unlocked_missions = ["s1"]
	CampaignProgress.completed_missions = []
	CampaignProgress.unlocked_permanent_upgrades = []
	CampaignProgress.load_from_disk()

	for mid: String in ["s1", "s2", "s3", "s4", "s5"]:
		assert_true(CampaignProgress.is_mission_unlocked(mid), "%s must remain unlocked after load" % mid)
	assert_false(CampaignProgress.is_mission_unlocked("s11"), "Forbidden s11 must be stripped on load")
	assert_false(CampaignProgress.is_mission_unlocked("s15"), "Forbidden s15 must be stripped on load")
	assert_false(CampaignProgress.completed_missions.has("s12"))
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s3_s_beam"))
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s4_gorilla_glass"))
	assert_true(bool(CampaignProgress.get_story_flag("extra_flag", false)))


func test_t2_f7_04_stat_calculator_clamps_gorilla_glass_ip67_and_max_armor_plate() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s4_gorilla_glass", "evt_t2_f7_04_s4")
	CampaignProgress.claim_permanent_upgrade("perm_s5_ip67", "evt_t2_f7_04_s5")

	var rs: RunState = RunState.new()
	rs.reset_for_mission("s5", 704)
	var armor_upg: RunUpgradeData = CampaignCatalog.get_run_upgrade("upg_armor_plate")
	assert_not_null(armor_upg)
	if armor_upg == null:
		return
	for _i: int in range(armor_upg.max_level):
		rs.apply_run_upgrade(armor_upg.id)

	var stats: Dictionary = rs.get_computed_stats()
	assert_gte(float(stats["armor"]), 2.0)
	assert_gte(float(stats["max_hp"]), 135.0)
	for k_var: Variant in stats.keys():
		var v: float = float(stats[k_var])
		assert_false(is_nan(v), "Stat '%s' must not be NaN" % str(k_var))
		assert_true(is_finite(v), "Stat '%s' must be finite" % str(k_var))
		assert_gte(v, 0.0, "Stat '%s' must be non-negative" % str(k_var))

	var perm_mods: Dictionary = CampaignProgress.get_permanent_stat_modifiers()
	var extreme_high: Dictionary = StatCalculator.compute({}, perm_mods, {"armor_flat": 5000.0, "max_hp_flat": 5000.0, "move_speed_pct": 10.0})
	assert_lte(float(extreme_high["move_speed"]), 520.0)
	assert_true(is_finite(float(extreme_high["max_hp"])))
	var extreme_low: Dictionary = StatCalculator.compute({}, perm_mods, {"armor_flat": -500.0, "max_hp_flat": -500.0, "move_speed_flat": -500.0})
	assert_gte(float(extreme_low["max_hp"]), 20.0)
	assert_gte(float(extreme_low["armor"]), 0.0)
	assert_gte(float(extreme_low["move_speed"]), 60.0)


func test_t2_f7_05_run_state_reset_for_s4_clears_s_beam_run_upgrades_preserves_perm() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_t2_f7_05")
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s3", 705)
	for u: RunUpgradeData in CampaignCatalog.get_run_upgrades():
		if u.required_permanent_upgrade_id == "perm_s3_s_beam":
			rs.apply_run_upgrade(u.id)
	rs.apply_run_upgrade("upg_armor_plate")
	rs.kills = 42
	rs.elapsed_time = 88.0

	rs.reset_for_mission("s4", 706)
	assert_eq(rs.mission_id, "s4")
	assert_true(rs.run_upgrade_levels.is_empty(), "reset_for_mission('s4') must clear run-only upgrades")
	assert_eq(rs.kills, 0)
	assert_almost_eq(rs.elapsed_time, 0.0, 0.0001)
	assert_eq(rs.level, 1)
	assert_true(rs.is_weapon_unlocked("weapon_s_beam"), "perm_s3_s_beam weapon unlock must persist across mission reset")
	assert_true(CampaignProgress.has_permanent_upgrade("perm_s3_s_beam"))


# ==============================================================================
# F8 Boundaries — Canon 18-Gen, S6 Lock, 207 px/s, Assets & Zero .exe (5)
# ==============================================================================

func test_t2_f8_01_zero_s11_to_s19_in_catalog_or_data_filenames() -> void:
	for num: int in range(11, 20):
		var forbidden: String = "s%d" % num
		assert_null(CampaignCatalog.get_generation(forbidden))
		assert_null(CampaignCatalog.get_mission(forbidden))
		assert_eq(CampaignCatalog.GENERATION_SEQUENCE.find(forbidden), -1)

	var data_files: Array[String] = []
	_collect_files_recursive("res://data", data_files, [])
	var re: RegEx = RegEx.new()
	re.compile("(^|[^a-z0-9])s1[1-9]([^0-9]|$)")
	for df: String in data_files:
		var lower_name: String = df.get_file().to_lower()
		assert_null(re.search(lower_name), "Forbidden s11..s19 data filename found: %s" % df)


func test_t2_f8_02_s6_remains_locked_after_completing_only_s3_or_s4() -> void:
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	CampaignProgress.complete_mission("s3")
	assert_true(CampaignProgress.is_mission_unlocked("s4"))
	assert_false(CampaignProgress.is_mission_unlocked("s6"), "Completing S3 must NOT unlock S6")

	CampaignProgress.complete_mission("s4")
	assert_true(CampaignProgress.is_mission_unlocked("s5"))
	assert_false(CampaignProgress.is_mission_unlocked("s6"), "Completing S4 must NOT unlock S6")

	CampaignProgress.complete_mission("s5")
	assert_true(CampaignProgress.is_mission_unlocked("s6"), "Only completing S5 unlocks S6")


func test_t2_f8_03_perm_s2_slim_design_yields_exact_207_px_per_sec() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s2_slim_design", "evt_t2_f8_03_s2")
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_t2_f8_03_s3")
	CampaignProgress.claim_permanent_upgrade("perm_s4_gorilla_glass", "evt_t2_f8_03_s4")
	CampaignProgress.claim_permanent_upgrade("perm_s5_ip67", "evt_t2_f8_03_s5")

	var rs: RunState = RunState.new()
	rs.reset_for_mission("s5", 803)
	var computed: Dictionary = rs.get_computed_stats()
	assert_eq(int(roundf(float(computed["move_speed"]))), 207, "perm_s2_slim_design must yield 207 px/s")

	var sam: SamPlayer = mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	assert_not_null(sam)
	if sam == null:
		return
	sam.setup(rs, Vector2(1024.0, 960.0))
	InputSim.press_action("move_right")
	await step_physics_frames(3)
	assert_almost_eq(sam.velocity.x, float(computed["move_speed"]), 0.5)
	InputSim.release_all(get_tree())

	var sp: Control = mount_scene("res://ui/menus/sam_profile.tscn") as Control
	assert_not_null(sp)
	if sp != null:
		await step_process_frames(2)
		assert_true(UiInspector.find_all_text(sp).contains("207 px/s"))


func test_t2_f8_04_zero_orphan_imports_and_zero_unreferenced_assets() -> void:
	var asset_files: Array[String] = []
	_collect_files_recursive("res://assets", asset_files, [])
	assert_false(asset_files.is_empty())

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
			assert_true(FileAccess.file_exists(base_path), "Orphan .import sidecar without asset: %s" % af)
			continue
		if af.ends_with("ASSET_MANIFEST.md") or af.ends_with("OFL-Inter-LICENSE.txt") or af.ends_with("Galmuri-LICENSE.txt"):
			continue
		assert_true(FileAccess.file_exists(af + ".import"), "Asset missing .import sidecar: %s" % af)
		var is_referenced: bool = corpus.contains(af) or legacy_dynamic_bgm.has(af)
		assert_true(is_referenced, "Unreferenced asset in res://assets/: %s" % af)


func test_t2_f8_05_zero_exe_files_in_project_and_export_presets_valid() -> void:
	var all_files: Array[String] = []
	_collect_files_recursive("res://", all_files, ["addons", "builds"])
	for f_path: String in all_files:
		assert_false(f_path.to_lower().ends_with(".exe"), "Forbidden .exe build artifact found: %s" % f_path)
		assert_false(f_path.to_lower().ends_with(".pck"), "Forbidden .pck build artifact found: %s" % f_path)

	assert_true(FileAccess.file_exists("res://export_presets.cfg"))
	var cfg: ConfigFile = ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK, "export_presets.cfg must remain valid")
