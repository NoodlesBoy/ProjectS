class_name S24LairApproachMission
extends MissionControllerBase

## Playable Mission S24: Hang Ổ Của iPhone — Thành Phố Dẫn Vào Hang Ổ
## - Upgraded FAlly alongside Sam.
## - Dual City Mini-Bosses (CityWardenBoss "a" and "b").
## - Victory unlocks perm_s24_galaxy_ai_drone, activates story_flags["galaxy_ai_comms_active"]=true,
##   and introduces GalaxyAiCompanion.

const F_ALLY_SCENE: PackedScene = preload("res://actors/allies/f_ally.tscn")
const GALAXY_AI_SCENE: PackedScene = preload("res://actors/allies/galaxy_ai_companion.tscn")
const CITY_WARDEN_BOSS_SCENE: PackedScene = preload("res://actors/bosses/city_warden_boss.tscn")

const APPROACH_FLOOR_TILE_PATH: String = "res://assets/tiles/ip_lair_floor_tile.png"
const APPROACH_WALL_TILE_PATH: String = "res://assets/tiles/ip_lair_wall_tile.png"
const BARRICADE_PROP_PATH: String = "res://assets/sprites/prop_tunnel_barrier.png"
const PILLAR_PROP_PATH: String = "res://assets/sprites/prop_ip_monolith.png"
const ITEM_GALAXY_S24_PATH: String = "res://assets/sprites/item_galaxy_s24.png"
const ITEM_AI_DRONE_PATH: String = "res://assets/sprites/item_s24_ai_drone.png"

@onready var color_overlay_rect: ColorRect = $ColorFilterLayer/ColorOverlay

var _color_shader_mat: ShaderMaterial = null
var _f_ally: FAlly = null
var _galaxy_ai: GalaxyAiCompanion = null
var _warden_a: CityWardenBoss = null
var _warden_b: CityWardenBoss = null
var _bosses_spawned: bool = false
var _wardens_remaining: int = 0
var _pickup_spawned: bool = false
var _pickup_collected: bool = false
var _pickup_node: GalaxySPickup = null


func _get_mission_id() -> String:
	return "s24"


func _get_bgm_track_id() -> String:
	return "combat_ip_lair"


func _get_floor_tile_path() -> String:
	return APPROACH_FLOOR_TILE_PATH


func _get_wall_tile_path() -> String:
	return APPROACH_WALL_TILE_PATH


func _get_initial_objective_text() -> String:
	return "Đột phá tuyến phố dẫn vào Hang Ổ iPhone cùng F"


func _should_process_spawning() -> bool:
	return not _bosses_spawned and not _pickup_spawned


func _on_mission_setup_visuals() -> void:
	_color_shader_mat = setup_amoled_color_overlay(color_overlay_rect)


func _on_mission_ready() -> void:
	if actors_root != null and sam != null:
		_f_ally = F_ALLY_SCENE.instantiate() as FAlly
		actors_root.add_child(_f_ally)
		_f_ally.global_position = sam.global_position + Vector2(-72.0, -20.0)
		_f_ally.setup(sam, _enemy_grid, run_state, true)
		_f_ally.set_upgraded(true)
	play_dialogue("dlg_s24_lair_approach_intro")


func _build_mission_landmarks() -> void:
	var bar_tex: Texture2D = load(BARRICADE_PROP_PATH) as Texture2D if ResourceLoader.exists(BARRICADE_PROP_PATH) else null
	var pil_tex: Texture2D = load(PILLAR_PROP_PATH) as Texture2D if ResourceLoader.exists(PILLAR_PROP_PATH) else null

	for p: Vector2 in [
		Vector2(-520.0, -360.0), Vector2(520.0, -360.0),
		Vector2(-520.0, 360.0), Vector2(520.0, 360.0),
		Vector2(-960.0, 0.0), Vector2(960.0, 0.0)
	]:
		_create_landmark_obstacle(p, Vector2(92.0, 76.0), pil_tex, Color(0.22, 0.28, 0.42, 1.0), 1.15)

	for b: Vector2 in [
		Vector2(-320.0, 0.0), Vector2(320.0, 0.0),
		Vector2(0.0, -560.0), Vector2(0.0, 560.0)
	]:
		_create_landmark_obstacle(b, Vector2(124.0, 62.0), bar_tex, Color(0.28, 0.32, 0.40, 1.0), 1.10)

	for bp: Vector2 in [
		Vector2(-740.0, -220.0), Vector2(740.0, 220.0),
		Vector2(-240.0, -380.0), Vector2(240.0, 380.0)
	]:
		_spawn_breakable_prop(bp)


func _check_victory_condition() -> void:
	if _mission_ended or mission_data == null or run_state == null:
		return
	if not _bosses_spawned and run_state.elapsed_time >= mission_data.duration_sec:
		_spawn_city_wardens()


func _spawn_city_wardens() -> void:
	if _bosses_spawned:
		return
	_bosses_spawned = true
	_wardens_remaining = 2

	_warden_a = spawn_campaign_boss(CITY_WARDEN_BOSS_SCENE, _find_safe_spawn_position(), "BOSS: Hộ Vệ Thành Phố A & B", "boss_neo") as CityWardenBoss
	if _warden_a != null:
		_warden_a.set_variant("a")
		_warden_a.hp_changed.connect(_on_warden_hp_changed)
		_warden_a.defeated.connect(_on_warden_defeated)

	var pos_b: Vector2 = _find_safe_spawn_position()
	if _warden_a != null and pos_b.distance_to(_warden_a.global_position) < 220.0:
		pos_b = -_warden_a.global_position
	_warden_b = CITY_WARDEN_BOSS_SCENE.instantiate() as CityWardenBoss
	if _warden_b != null:
		var parent_node: Node = enemies_root if enemies_root != null else self
		parent_node.add_child(_warden_b)
		_warden_b.global_position = pos_b
		_warden_b.setup(sam, effects_root, _arena_playable_half)
		_warden_b.set_variant("b")
		apply_campaign_boss_scaling(_warden_b)
		_warden_b.hp_changed.connect(_on_warden_hp_changed)
		_warden_b.defeated.connect(_on_warden_defeated)
	_on_warden_hp_changed(0.0, 0.0)
	_objective_text = "Đánh bại cả 2 Hộ Vệ Thành Phố để mở khóa Galaxy AI!"


func _on_warden_hp_changed(_cur: float, _max: float) -> void:
	var cur_sum: float = 0.0
	var max_sum: float = 0.0
	for w: CityWardenBoss in [_warden_a, _warden_b]:
		if w != null and is_instance_valid(w):
			max_sum += w.max_hp
			if w.is_alive():
				cur_sum += w.hp
	if _hud != null and _hud.has_method("update_boss_bar"):
		_hud.call("update_boss_bar", cur_sum > 0.0, "BOSS: Hộ Vệ Thành Phố A & B", cur_sum, maxf(1.0, max_sum))


func _on_warden_defeated(world_pos: Vector2) -> void:
	_wardens_remaining = maxi(0, _wardens_remaining - 1)
	if run_state != null:
		run_state.kills += 1
	_on_warden_hp_changed(0.0, 0.0)
	if _wardens_remaining <= 0:
		_warden_a = null
		_warden_b = null
		clear_all_combat_hazards()
		clear_enemies_except()
		if _hud != null and _hud.has_method("update_boss_bar"):
			_hud.call("update_boss_bar", false)
		_spawn_s24_pickup(world_pos)


func _spawn_s24_pickup(pos: Vector2) -> void:
	if _pickup_spawned:
		return
	_pickup_spawned = true
	_pickup_node = spawn_galaxy_pickup(
		ITEM_GALAXY_S24_PATH,
		pos,
		Color(0.28, 0.96, 1.0, 1.0),
		_on_s24_pickup_collected
	)
	_play_sfx_safe("beacon_alert", 0.0)
	_objective_text = "Thu hồi mảnh Galaxy S24 — Thức tỉnh Kỷ Nguyên Galaxy AI!"
	_update_mission_hud()


func _on_s24_pickup_collected() -> void:
	if _mission_ended or _pickup_collected:
		return
	_pickup_collected = true
	var pickup_pos: Vector2 = _pickup_node.global_position if (_pickup_node != null and is_instance_valid(_pickup_node)) else Vector2.ZERO
	_pickup_node = null

	var cp: Node = _get_campaign_progress()
	if cp != null:
		if cp.has_method("set_story_flag"):
			cp.call("set_story_flag", "galaxy_ai_comms_active", true)
		if cp.has_method("claim_permanent_upgrade"):
			var newly: bool = bool(cp.call("claim_permanent_upgrade", "perm_s24_galaxy_ai_drone", "s24_galaxy_ai_drone"))
			if newly:
				_newly_unlocked_perm_id = "perm_s24_galaxy_ai_drone"
	if run_state != null:
		run_state.set_run_story_flag("galaxy_ai_comms_active", true)
	refresh_player_loadout()

	if actors_root != null and sam != null and _galaxy_ai == null:
		_galaxy_ai = GALAXY_AI_SCENE.instantiate() as GalaxyAiCompanion
		actors_root.add_child(_galaxy_ai)
		_galaxy_ai.global_position = sam.global_position + Vector2(46.0, -44.0)
		_galaxy_ai.setup(sam)
		configure_galaxy_ai_companion_visual(_galaxy_ai)
		_galaxy_ai.pulse_comms(Color(0.28, 0.96, 1.0, 1.0))

	show_item_acquire_showcase(
		pickup_pos,
		ITEM_GALAXY_S24_PATH,
		"GALAXY S24 — KỶ NGUYÊN GALAXY AI",
		"Drone Hỗ Trợ Galaxy AI",
		"Mở khóa vũ khí Drone Galaxy AI tự động bắn plasma & đánh dấu điểm yếu (+15% sát thương nhận vào)!",
		Color(0.28, 0.96, 1.0, 1.0),
		func() -> void:
			play_dialogue("dlg_s24_galaxy_ai_unlock", _complete_mission_victory),
		ITEM_AI_DRONE_PATH if ResourceLoader.exists(ITEM_AI_DRONE_PATH) else "",
		"Liên lạc Galaxy AI đã kích hoạt!"
	)


func _update_mission_hud() -> void:
	update_hud_beacon(_pickup_node, "Galaxy S24")
