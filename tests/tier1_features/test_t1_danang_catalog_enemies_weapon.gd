extends TestBase

## Tier 1 Feature Tests (Stage 1 Staged): Features F1, F2, F3
## F1: Da Nang Campaign Catalog, Playability & SceneRouter (5 tests)
## F2: Da Nang Enemies & Assets/Audio (5 tests)
## F3: Gươm S-Beam Weapon, Multi-Weapon Refresh & Upgrades (6 tests)


func _find_s_beam_weapon(sam_node: Node) -> Node:
	if sam_node == null:
		return null
	var direct: Node = sam_node.get_node_or_null("SBeamWeapon")
	if direct != null:
		return direct
	for child: Node in sam_node.get_children():
		if child.name.to_lower().contains("sbeam") or child.name.to_lower().contains("s_beam"):
			return child
		var scr: Variant = child.get_script()
		if scr is Script and (scr as Script).resource_path.contains("s_beam_weapon"):
			return child
	return null


func _count_filled_hud_slots(hud_node: Node) -> int:
	if hud_node == null:
		return 0
	var grid: GridContainer = hud_node.get_node_or_null("%ItemIconsGrid") as GridContainer
	if grid == null:
		return 0
	var count: int = 0
	for child: Node in grid.get_children():
		if child.get_child_count() > 0:
			count += 1
	return count


# --- F1: Da Nang Campaign Catalog, Playability & SceneRouter (5 tests) ---

func test_t1_f1_01_danang_generations_playable_and_upgrades() -> void:
	var expected: Dictionary = {
		"s3": {"index": 3, "code": "S3", "perm": "perm_s3_s_beam", "item": "Gươm S-Beam"},
		"s4": {"index": 4, "code": "S4", "perm": "perm_s4_gorilla_glass", "item": "Mũ bảo hiểm full-face"},
		"s5": {"index": 5, "code": "S5", "perm": "perm_s5_ip67", "item": "Giáp thân"}
	}
	for gen_id: String in ["s3", "s4", "s5"]:
		var spec: Dictionary = expected[gen_id]
		var gen: GenerationData = CampaignCatalog.get_generation(gen_id)
		assert_not_null(gen, "GenerationData '%s' must exist" % gen_id)
		if gen == null:
			continue
		assert_eq(gen.index, int(spec["index"]), "Generation '%s' index mismatch" % gen_id)
		assert_eq(gen.code, str(spec["code"]), "Generation '%s' code mismatch" % gen_id)
		assert_eq(gen.region_name, "Bãi biển / Đà Nẵng", "Generation '%s' must belong to Bãi biển / Đà Nẵng" % gen_id)
		assert_true(gen.is_playable_in_build, "Generation '%s' must be marked playable in build" % gen_id)
		assert_eq(gen.permanent_upgrade_id, str(spec["perm"]), "Permanent upgrade ID mismatch for %s" % gen_id)
		assert_eq(gen.suggested_item, str(spec["item"]), "Suggested item mismatch for %s" % gen_id)

		var perm: PermanentUpgradeData = CampaignCatalog.get_permanent_upgrade(gen.permanent_upgrade_id)
		assert_not_null(perm, "PermanentUpgradeData '%s' must exist" % gen.permanent_upgrade_id)
		if perm != null:
			assert_eq(perm.generation_id, gen_id)
			assert_eq(perm.item_name, str(spec["item"]))


func test_t1_f1_02_danang_missions_loaded_via_catalog() -> void:
	for mid: String in ["s3", "s4", "s5"]:
		var md: MissionData = CampaignCatalog.get_mission(mid)
		assert_not_null(md, "CampaignCatalog.get_mission('%s') must return MissionData" % mid)
		if md == null:
			continue
		assert_eq(md.id, mid)
		assert_eq(md.generation_id, mid)
		assert_eq(md.region_name, "Bãi biển / Đà Nẵng")
		assert_false(md.title.strip_edges().is_empty(), "Mission '%s' title must not be empty" % mid)
		assert_gt(md.duration_sec, 0.0, "Mission '%s' duration_sec must be > 0" % mid)
		assert_gt(md.arena_half_size.x, 0.0, "Mission '%s' arena_half_size.x must be > 0" % mid)
		assert_gt(md.arena_half_size.y, 0.0, "Mission '%s' arena_half_size.y must be > 0" % mid)


func test_t1_f1_03_danang_waves_sorted_and_reference_valid_enemies() -> void:
	var danang_enemy_seen: Dictionary = {}
	for mid: String in ["s3", "s4", "s5"]:
		var waves: Array[WaveData] = CampaignCatalog.get_waves_for_mission(mid)
		assert_false(waves.is_empty(), "Mission '%s' must have WaveData entries" % mid)
		var prev_idx: int = -1
		for w: WaveData in waves:
			assert_eq(w.mission_id, mid)
			assert_gt(w.wave_index, prev_idx, "Waves for '%s' must be strictly sorted by wave_index" % mid)
			prev_idx = w.wave_index
			assert_gt(w.end_time, w.start_time, "Wave %d for '%s' must have end_time > start_time" % [w.wave_index, mid])
			assert_gt(w.spawn_interval, 0.0)
			assert_gt(w.max_active, 0)
			assert_false(w.enemy_weights.is_empty(), "Wave %d for '%s' must define enemy_weights" % [w.wave_index, mid])
			for eid_var: Variant in w.enemy_weights.keys():
				var eid: String = str(eid_var)
				var weight: float = float(w.enemy_weights[eid_var])
				assert_gt(weight, 0.0, "Enemy weight for '%s' in %s wave %d must be > 0" % [eid, mid, w.wave_index])
				var ed: EnemyData = CampaignCatalog.get_enemy(eid)
				assert_not_null(ed, "Wave '%s' references missing EnemyData '%s'" % [mid, eid])
				if eid.begins_with("enemy_danang_"):
					danang_enemy_seen[eid] = true
	assert_gt(danang_enemy_seen.size(), 0, "S3-S5 waves must reference Da Nang enemy archetypes")


func test_t1_f1_04_scene_router_maps_s3_s4_s5_to_existing_scenes() -> void:
	var expected_scenes: Dictionary = {
		"s3": "res://missions/s3_danang_beach.tscn",
		"s4": "res://missions/s4_son_tra_coast.tscn",
		"s5": "res://missions/s5_dragon_bridge.tscn"
	}
	var mission_scenes: Variant = SceneRouter.get("MISSION_SCENES")
	assert_true(mission_scenes is Dictionary, "SceneRouter must expose MISSION_SCENES Dictionary")
	if not (mission_scenes is Dictionary):
		return
	var map_dict: Dictionary = mission_scenes as Dictionary
	for mid: String in ["s3", "s4", "s5"]:
		assert_true(map_dict.has(mid), "SceneRouter.MISSION_SCENES must contain '%s'" % mid)
		var scene_path: String = str(map_dict.get(mid, ""))
		assert_eq(scene_path, str(expected_scenes[mid]), "SceneRouter path mismatch for '%s'" % mid)
		assert_true(ResourceLoader.exists(scene_path), "Mapped scene must exist on disk: %s" % scene_path)
		var packed: PackedScene = ResourceLoader.load(scene_path, "PackedScene") as PackedScene
		assert_not_null(packed, "Mapped scene must load as PackedScene: %s" % scene_path)


func test_t1_f1_05_mission_select_renders_playable_cards_for_s3_to_s5_when_unlocked() -> void:
	CampaignProgress.complete_mission("s1")
	CampaignProgress.complete_mission("s2")
	CampaignProgress.complete_mission("s3")
	CampaignProgress.complete_mission("s4")

	var ms: Control = mount_scene("res://ui/menus/mission_select.tscn") as Control
	assert_not_null(ms)
	if ms == null:
		return
	await step_process_frames(2)

	var grid: GridContainer = ms.get_node_or_null("%MissionGrid") as GridContainer
	assert_not_null(grid)
	if grid == null:
		return
	assert_eq(grid.get_child_count(), 18)
	if grid.get_child_count() < 5:
		return

	for idx: int in [2, 3, 4]:
		var card: Node = grid.get_child(idx)
		var card_txt: String = UiInspector.find_all_text(card)
		assert_true(card_txt.contains("Đà Nẵng"), "Card index %d must display Da Nang region" % idx)
		if idx in [2, 3]:
			assert_true(card_txt.contains("[Đã hoàn thành]"), "Completed Da Nang card %d must display [Đã hoàn thành]" % idx)
			var replay_btn: Button = UiInspector.find_button_by_text_contains(card, "Chơi lại màn")
			assert_not_null(replay_btn, "Completed playable card %d must render Chơi lại màn button" % idx)
			if replay_btn != null:
				assert_false(replay_btn.disabled, "Completed Da Nang card %d button must be enabled" % idx)
		else:
			assert_true(card_txt.contains("[Đã mở khóa]"), "Unlocked Da Nang card %d must display [Đã mở khóa]" % idx)
			var play_btn: Button = UiInspector.find_button_by_text_contains(card, "Chơi màn")
			assert_not_null(play_btn, "Playable unlocked card %d must render Chơi màn button" % idx)
			if play_btn != null:
				assert_false(play_btn.disabled, "Unlocked Da Nang card %d button must be enabled" % idx)


# --- F2: Da Nang Enemies & Assets/Audio (5 tests) ---

func test_t1_f2_01_four_danang_enemies_registered_in_catalog() -> void:
	var ids: Array[String] = [
		"enemy_danang_crab",
		"enemy_danang_skimmer",
		"enemy_danang_golem",
		"enemy_danang_lantern"
	]
	var valid_roles: Array[String] = ["chaser", "runner", "heavy", "ranged"]
	var found_ranged: bool = false
	for eid: String in ids:
		var ed: EnemyData = CampaignCatalog.get_enemy(eid)
		assert_not_null(ed, "EnemyData '%s' must be registered in CampaignCatalog" % eid)
		if ed == null:
			continue
		assert_eq(ed.id, eid)
		assert_false(ed.name.strip_edges().is_empty(), "Enemy '%s' must have a non-empty name" % eid)
		assert_true(valid_roles.has(ed.role), "Enemy '%s' has invalid role '%s'" % [eid, ed.role])
		assert_gt(ed.max_hp, 0.0)
		assert_gt(ed.move_speed, 0.0)
		assert_gt(ed.contact_damage, 0.0)
		assert_gt(ed.xp_value, 0)
		assert_gt(ed.radius, 0.0)
		assert_false(ed.sprite_path.is_empty(), "Enemy '%s' must specify sprite_path" % eid)
		if ed.shoots_projectiles:
			found_ranged = true
	assert_true(found_ranged, "At least one Da Nang enemy (e.g. lantern) must support ranged projectiles")


func test_t1_f2_02_danang_enemy_spritesheets_384x96_4x1_and_import() -> void:
	var ids: Array[String] = [
		"enemy_danang_crab",
		"enemy_danang_skimmer",
		"enemy_danang_golem",
		"enemy_danang_lantern"
	]
	for eid: String in ids:
		var ed: EnemyData = CampaignCatalog.get_enemy(eid)
		assert_not_null(ed, "Missing EnemyData '%s'" % eid)
		if ed == null:
			continue
		assert_true(FileAccess.file_exists(ed.sprite_path), "Spritesheet missing: %s" % ed.sprite_path)
		assert_true(FileAccess.file_exists(ed.sprite_path + ".import"), "Spritesheet .import missing: %s.import" % ed.sprite_path)
		var tex: Texture2D = load(ed.sprite_path) as Texture2D
		assert_not_null(tex, "Failed loading texture: %s" % ed.sprite_path)
		if tex != null:
			assert_eq(tex.get_width(), 1024, "Da Nang sheet '%s' width must be 1024 (4x256 HD)" % eid)
			assert_eq(tex.get_height(), 256, "Da Nang sheet '%s' height must be 256 (1 row HD)" % eid)


func test_t1_f2_03_enemy_base_setup_and_autoslice_for_all_four_danang_archetypes() -> void:
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s3", 11)
	var sam: Node2D = mount_scene("res://actors/sam/sam.tscn") as Node2D
	assert_not_null(sam)
	if sam == null:
		return
	sam.global_position = Vector2.ZERO
	sam.call("setup", rs, Vector2(1024.0, 720.0))

	var ids: Array[String] = [
		"enemy_danang_crab",
		"enemy_danang_skimmer",
		"enemy_danang_golem",
		"enemy_danang_lantern"
	]
	for eid: String in ids:
		var ed: EnemyData = CampaignCatalog.get_enemy(eid)
		assert_not_null(ed)
		if ed == null:
			continue
		var enemy: Node2D = mount_scene("res://actors/enemies/enemy_base.tscn") as Node2D
		assert_not_null(enemy)
		if enemy == null:
			continue
		enemy.global_position = Vector2(260.0, 0.0)
		enemy.call("setup", ed, sam)
		var spr: Sprite2D = enemy.get_node_or_null("Sprite2D") as Sprite2D
		assert_not_null(spr)
		if spr != null:
			assert_true(spr.visible, "EnemyBase Sprite2D must be visible for %s" % eid)
			assert_eq(spr.hframes, 4, "EnemyBase must auto-slice 384x96 into hframes == 4 for %s" % eid)
			assert_eq(spr.vframes, 1, "EnemyBase must keep vframes == 1 for %s" % eid)
		assert_true(bool(enemy.call("is_alive")))
		enemy.queue_free()
		_mounted_nodes.erase(enemy)
		await step_process_frames(2)


func test_t1_f2_04_danang_audio_tiles_props_items_exist_with_import() -> void:
	var audio_paths: Array[String] = [
		"res://assets/audio/bgm_combat_danang.wav",
		"res://assets/audio/bgm_boss_danang.wav"
	]
	for ap: String in audio_paths:
		assert_true(FileAccess.file_exists(ap), "Missing Da Nang BGM: %s" % ap)
		assert_true(FileAccess.file_exists(ap + ".import"), "Missing BGM .import: %s.import" % ap)
		var stream: AudioStream = load(ap) as AudioStream
		assert_not_null(stream, "BGM must load as AudioStream: %s" % ap)

	var texture_paths: Array[String] = [
		"res://assets/tiles/dn_beach_floor_tile.png",
		"res://assets/tiles/dn_beach_sidewalk_tile.png",
		"res://assets/tiles/dn_beach_road_tile.png",
		"res://assets/tiles/dn_beach_sea_tile.png",
		"res://assets/tiles/dn_coast_floor_tile.png",
		"res://assets/tiles/dn_coast_wall_tile.png",
		"res://assets/tiles/dn_bridge_floor_tile.png",
		"res://assets/tiles/dn_bridge_wall_tile.png",
		"res://assets/tiles/dn_han_river_tile.png",
		"res://assets/sprites/dn_palm_prop.png",
		"res://assets/sprites/dn_beach_chair_prop.png",
		"res://assets/sprites/dn_swim_ring_prop.png",
		"res://assets/sprites/dn_vehicle_car.png",
		"res://assets/sprites/dn_vehicle_bus.png",
		"res://assets/sprites/dn_vehicle_moto.png",
		"res://assets/sprites/dn_beach_crate_prop.png",
		"res://assets/sprites/dn_radar_buoy_prop.png",
		"res://assets/sprites/dn_coast_barrier_prop.png",
		"res://assets/sprites/dn_dragon_arch_prop.png",
		"res://assets/sprites/dn_dragon_head_prop.png",
		"res://assets/sprites/dn_bridge_lamp_prop.png",
		"res://assets/sprites/item_galaxy_s3.png",
		"res://assets/sprites/item_s_beam_sword.png",
		"res://assets/sprites/item_galaxy_s4.png",
		"res://assets/sprites/item_s4_helmet.png",
		"res://assets/sprites/item_galaxy_s5.png",
		"res://assets/sprites/item_s5_armor.png",
		"res://assets/sprites/s_beam_slash.png",
		"res://assets/icons/upg_s_beam_surge.png",
		"res://assets/icons/upg_s_beam_arc.png",
		"res://assets/sprites/dragon_bridge_boss_sheet.png",
		"res://assets/sprites/dragon_fire_wave.png"
	]
	for tp: String in texture_paths:
		assert_true(FileAccess.file_exists(tp), "Missing Da Nang texture: %s" % tp)
		assert_true(FileAccess.file_exists(tp + ".import"), "Missing texture .import: %s.import" % tp)
		var tex: Texture2D = load(tp) as Texture2D
		assert_not_null(tex, "Texture must load as Texture2D: %s" % tp)


func test_t1_f2_05_danang_enemy_pooled_spawn_behavior_death_xp_and_reset() -> void:
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s3", 22)
	var sam: Node2D = mount_scene("res://actors/sam/sam.tscn") as Node2D
	assert_not_null(sam)
	if sam == null:
		return
	sam.global_position = Vector2.ZERO
	sam.call("setup", rs, Vector2(1024.0, 720.0))

	# Crab movement & death XP emission
	var crab_data: EnemyData = CampaignCatalog.get_enemy("enemy_danang_crab")
	assert_not_null(crab_data)
	if crab_data == null:
		return
	var crab: Node2D = mount_scene("res://actors/enemies/enemy_base.tscn") as Node2D
	assert_not_null(crab)
	if crab == null:
		return
	crab.global_position = Vector2(200.0, 0.0)
	crab.call("setup", crab_data, sam)
	var start_dist: float = crab.global_position.distance_to(sam.global_position)
	await step_physics_frames(15)
	assert_lt(crab.global_position.distance_to(sam.global_position), start_dist, "Da Nang melee enemy must advance toward Sam")

	watch_signals(crab)
	var killed: bool = bool(crab.call("take_damage", 99999.0, Vector2(120.0, 0.0)))
	assert_true(killed)
	assert_false(bool(crab.call("is_alive")))
	assert_signal_emitted_with_parameters(crab, "died", [crab, crab.global_position, crab_data.xp_value])

	# Pool reset & clean reuse
	crab.call("reset_for_pool")
	assert_false(crab.visible, "reset_for_pool() must hide enemy")
	assert_false(crab.is_in_group("enemies"), "reset_for_pool() must remove from enemies group")
	crab.call("activate")
	crab.call("setup", crab_data, sam)
	assert_true(crab.visible)
	assert_true(bool(crab.call("is_alive")))
	assert_almost_eq(float(crab.get("hp")), crab_data.max_hp, 0.01)

	# Lantern ranged telegraph & projectile emission
	var lantern_data: EnemyData = CampaignCatalog.get_enemy("enemy_danang_lantern")
	assert_not_null(lantern_data)
	if lantern_data != null and lantern_data.shoots_projectiles:
		var lantern: Node2D = mount_scene("res://actors/enemies/enemy_base.tscn") as Node2D
		assert_not_null(lantern)
		if lantern != null:
			lantern.global_position = Vector2(220.0, 0.0)
			lantern.call("setup", lantern_data, sam)
			lantern.set("_fire_timer", 0.01)
			await step_physics_frames(60)
			assert_gt(get_tree().get_nodes_in_group("enemy_projectiles").size(), 0, "Ranged Da Nang lantern must fire projectile")


# --- F3: Gươm S-Beam Weapon, Multi-Weapon Refresh & Upgrades (6 tests) ---

func test_t1_f3_01_weapon_s_beam_locked_before_perm_s3_and_unlocked_after() -> void:
	var w_sbeam: WeaponData = CampaignCatalog.get_weapon("weapon_s_beam")
	assert_not_null(w_sbeam)
	if w_sbeam == null:
		return
	assert_eq(w_sbeam.required_permanent_upgrade_id, "perm_s3_s_beam")
	assert_eq(CampaignCatalog.get_unlocked_weapons([]).size(), 1, "Fresh campaign must unlock only 1 weapon (Crowbar)")
	var unlocked_after: Array[WeaponData] = CampaignCatalog.get_unlocked_weapons(["perm_s3_s_beam"])
	assert_eq(unlocked_after.size(), 2, "Unlocking perm_s3_s_beam must unlock exactly 2 weapons")
	var found_sbeam: bool = false
	for w: WeaponData in unlocked_after:
		if w.id == "weapon_s_beam":
			found_sbeam = true
	assert_true(found_sbeam)

	var rs: RunState = RunState.new()
	rs.reset_for_mission("s3", 5)
	assert_false(rs.is_weapon_unlocked("weapon_s_beam", []))
	assert_true(rs.is_weapon_unlocked("weapon_s_beam", ["perm_s3_s_beam"]))


func test_t1_f3_02_sam_mounts_s_beam_weapon_alongside_crowbar() -> void:
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s3", 6)
	var sam: Node = mount_scene("res://actors/sam/sam.tscn")
	assert_not_null(sam)
	if sam == null:
		return
	sam.call("setup", rs, Vector2(1024.0, 720.0))

	var crowbar: Node = sam.get_node_or_null("CrowbarWeapon")
	var s_beam: Node = _find_s_beam_weapon(sam)
	assert_not_null(crowbar, "SamPlayer must mount CrowbarWeapon")
	assert_not_null(s_beam, "SamPlayer must mount SBeamWeapon alongside CrowbarWeapon")


func test_t1_f3_03_s_beam_inactive_when_locked_and_active_after_refresh_unlocked_weapons() -> void:
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s3", 7)
	var sam: Node2D = mount_scene("res://actors/sam/sam.tscn") as Node2D
	assert_not_null(sam)
	if sam == null:
		return
	sam.global_position = Vector2.ZERO
	sam.call("setup", rs, Vector2(1024.0, 720.0))
	assert_true(sam.has_method("refresh_unlocked_weapons"), "SamPlayer must expose refresh_unlocked_weapons()")

	var crowbar: Node = sam.get_node_or_null("CrowbarWeapon")
	var s_beam: Node = _find_s_beam_weapon(sam)
	assert_not_null(crowbar)
	assert_not_null(s_beam)
	if crowbar == null or s_beam == null:
		return

	# Disable crowbar so we isolate SBeamWeapon combat activation
	crowbar.set("attacks_enabled", false)
	var enemy_data: EnemyData = CampaignCatalog.get_enemy("enemy_danang_golem")
	if enemy_data == null:
		enemy_data = CampaignCatalog.get_enemy("enemy_chassis_heavy")
	assert_not_null(enemy_data)
	if enemy_data == null:
		return
	var enemy: Node2D = mount_scene("res://actors/enemies/enemy_base.tscn") as Node2D
	assert_not_null(enemy)
	if enemy == null:
		return
	enemy.global_position = Vector2(68.0, 0.0)
	enemy.call("setup", enemy_data, sam)
	enemy.set_physics_process(false)
	var hp_locked: float = float(enemy.get("hp"))

	await step_physics_frames(75)
	assert_almost_eq(float(enemy.get("hp")), hp_locked, 0.01, "SBeamWeapon must deal 0 damage while perm_s3_s_beam is locked")

	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_t1_f3_03")
	sam.call("refresh_unlocked_weapons")
	var attacked: bool = false
	for _i: int in range(90):
		await step_physics_frames(1)
		if float(enemy.get("hp")) < hp_locked:
			attacked = true
			break
	assert_true(attacked, "SBeamWeapon must activate immediately after refresh_unlocked_weapons() and hit enemy")


func test_t1_f3_04_s_beam_deals_damage_and_knockback_to_danang_enemy() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_t1_f3_04")
	var rs: RunState = RunState.new()
	rs.reset_for_mission("s3", 8)
	var sam: Node2D = mount_scene("res://actors/sam/sam.tscn") as Node2D
	assert_not_null(sam)
	if sam == null:
		return
	sam.global_position = Vector2.ZERO
	sam.call("setup", rs, Vector2(1024.0, 720.0))

	var crowbar: Node = sam.get_node_or_null("CrowbarWeapon")
	var s_beam: Node = _find_s_beam_weapon(sam)
	assert_not_null(crowbar)
	assert_not_null(s_beam)
	if crowbar == null or s_beam == null:
		return
	crowbar.set("attacks_enabled", false)

	var golem_data: EnemyData = CampaignCatalog.get_enemy("enemy_danang_golem")
	assert_not_null(golem_data)
	if golem_data == null:
		return
	var enemy: Node2D = mount_scene("res://actors/enemies/enemy_base.tscn") as Node2D
	assert_not_null(enemy)
	if enemy == null:
		return
	enemy.global_position = Vector2(72.0, 0.0)
	enemy.call("setup", golem_data, sam)
	var hp_before: float = float(enemy.get("hp"))

	var hit_detected: bool = false
	for _i: int in range(90):
		await step_physics_frames(1)
		if float(enemy.get("hp")) < hp_before:
			hit_detected = true
			break
	assert_true(hit_detected, "SBeamWeapon must deal damage to nearby Da Nang enemy")
	assert_gt(rs.damage_dealt, 0.0, "SBeamWeapon hit must increment RunState.damage_dealt")
	var kb_vel: Variant = enemy.get("_knockback_vel")
	var kb_applied: bool = (kb_vel is Vector2 and (kb_vel as Vector2).length() > 0.0) or enemy.global_position.x > 72.0
	assert_true(kb_applied, "SBeamWeapon hit must apply knockback to target enemy")


func test_t1_f3_05_s_beam_run_upgrades_gated_and_boost_combat_stats() -> void:
	var s_beam_upgs: Array[RunUpgradeData] = []
	for u: RunUpgradeData in CampaignCatalog.get_run_upgrades():
		if u.required_permanent_upgrade_id == "perm_s3_s_beam":
			s_beam_upgs.append(u)
	assert_gte(s_beam_upgs.size(), 2, "CampaignCatalog must define at least 2 S-Beam RunUpgradeData gated by perm_s3_s_beam")
	if s_beam_upgs.size() < 2:
		return

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 42
	var rs_locked: RunState = RunState.new()
	rs_locked.reset_for_mission("s3", 42)
	var locked_choices: Array[RunUpgradeData] = rs_locked.get_valid_upgrade_choices(50, rng, {}, [])
	for c: RunUpgradeData in locked_choices:
		assert_ne(c.required_permanent_upgrade_id, "perm_s3_s_beam", "Locked S-Beam upgrade must not appear without perm_s3_s_beam")

	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_t1_f3_05")
	var rs_unlocked: RunState = RunState.new()
	rs_unlocked.reset_for_mission("s3", 42)
	var unlocked_choices: Array[RunUpgradeData] = rs_unlocked.get_valid_upgrade_choices(50, rng, null, ["perm_s3_s_beam"])
	var found_ids: Array[String] = []
	for c: RunUpgradeData in unlocked_choices:
		if c.required_permanent_upgrade_id == "perm_s3_s_beam":
			found_ids.append(c.id)
	assert_gte(found_ids.size(), 2, "Unlocked S-Beam run upgrades must be offered by RunState")

	var stats_before: Dictionary = rs_unlocked.get_computed_stats()
	for su: RunUpgradeData in s_beam_upgs:
		rs_unlocked.apply_run_upgrade(su.id)
		assert_eq(rs_unlocked.get_upgrade_level(su.id), 1)
	var stats_after: Dictionary = rs_unlocked.get_computed_stats()
	var any_stat_changed: bool = false
	for k: Variant in stats_after.keys():
		var ks: String = str(k)
		if not stats_before.has(ks) or absf(float(stats_after[ks]) - float(stats_before[ks])) > 0.0001:
			any_stat_changed = true
			break
	assert_true(any_stat_changed, "Applying S-Beam RunUpgradeData must modify computed combat stats")


func test_t1_f3_06_game_hud_displays_s_beam_alongside_crowbar_when_active() -> void:
	var hud: CanvasLayer = mount_scene("res://ui/hud/game_hud.tscn") as CanvasLayer
	assert_not_null(hud)
	if hud == null:
		return
	await step_process_frames(1)

	hud.call("update_upgrades", [], ["weapon_crowbar"])
	await step_process_frames(1)
	var baseline_slots: int = _count_filled_hud_slots(hud)
	assert_eq(baseline_slots, 1, "GameHUD must show Crowbar slot by default")

	hud.call("update_upgrades", [], ["weapon_crowbar", "weapon_s_beam"])
	await step_process_frames(1)
	var active_slots: int = _count_filled_hud_slots(hud)
	assert_eq(active_slots, 2, "GameHUD.update_upgrades must render S-Beam slot alongside Crowbar when active")