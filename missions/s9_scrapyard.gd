class_name S9ScrapyardMission
extends MissionControllerBase

## Playable Mission S9: Chợ Điện Tử — Bãi Phế Liệu
## - Industrial scrapyard maze with headless enemies & Scrapyard Crusher Elite.
## - Victory awards perm_s9_dual_aperture & Eo 2 / 2 kiếm LV2 hip armor.

const SCRAPYARD_FLOOR_TILE_PATH: String = "res://assets/tiles/scrapyard_floor_tile.png"
const SCRAPYARD_WALL_TILE_PATH: String = "res://assets/tiles/scrapyard_wall_tile.png"
const SCRAP_PILE_PROP_PATH: String = "res://assets/sprites/prop_scrap_pile.png"
const CRUSHED_CAR_PROP_PATH: String = "res://assets/sprites/prop_crushed_car.png"
const CRATE_STACK_PROP_PATH: String = "res://assets/sprites/rd_crate_stack_prop.png"
const ITEM_GALAXY_S9_PATH: String = "res://assets/sprites/item_galaxy_s9.png"
const ITEM_S9_HIP_BLADES_PATH: String = "res://assets/sprites/item_s9_hip_blades.png"

@onready var color_overlay_rect: ColorRect = $ColorFilterLayer/ColorOverlay

var _color_shader_mat: ShaderMaterial = null
var _crusher_spawned: bool = false
var _crusher_defeated: bool = false
var _crusher: EnemyBase = null
var _pickup_spawned: bool = false
var _pickup_collected: bool = false
var _pickup_node: GalaxySPickup = null


func _get_mission_id() -> String:
	return "s9"


func _get_bgm_track_id() -> String:
	return "combat_market"


func _get_floor_tile_path() -> String:
	return SCRAPYARD_FLOOR_TILE_PATH


func _get_wall_tile_path() -> String:
	return SCRAPYARD_WALL_TILE_PATH


func _get_initial_objective_text() -> String:
	return "Càn quét lũ người máy không đầu tại Bãi Phế Liệu"


func _should_process_spawning() -> bool:
	return not _pickup_spawned


func _on_mission_setup_visuals() -> void:
	_color_shader_mat = setup_amoled_color_overlay(color_overlay_rect)


func _on_mission_ready() -> void:
	play_dialogue("dlg_s9_scrapyard_intro")


func _build_mission_landmarks() -> void:
	var pile_tex: Texture2D = load(SCRAP_PILE_PROP_PATH) as Texture2D if ResourceLoader.exists(SCRAP_PILE_PROP_PATH) else null
	var car_tex: Texture2D = load(CRUSHED_CAR_PROP_PATH) as Texture2D if ResourceLoader.exists(CRUSHED_CAR_PROP_PATH) else null
	var crate_tex: Texture2D = load(CRATE_STACK_PROP_PATH) as Texture2D if ResourceLoader.exists(CRATE_STACK_PROP_PATH) else null

	# Scrapyard maze lanes with wide >= 260px kiting gaps
	for p: Vector2 in [
		Vector2(-460.0, -320.0), Vector2(460.0, -320.0),
		Vector2(-460.0, 320.0), Vector2(460.0, 320.0)
	]:
		_create_landmark_obstacle(p, Vector2(112.0, 80.0), pile_tex if pile_tex != null else crate_tex, Color(0.34, 0.30, 0.28, 1.0), 1.25)

	for cp: Vector2 in [
		Vector2(-880.0, -560.0), Vector2(880.0, -560.0),
		Vector2(-880.0, 560.0), Vector2(880.0, 560.0)
	]:
		_create_landmark_obstacle(cp, Vector2(138.0, 74.0), car_tex if car_tex != null else crate_tex, Color(0.38, 0.32, 0.30, 1.0), 1.15)

	for c: Vector2 in [
		Vector2(-840.0, 0.0), Vector2(840.0, 0.0),
		Vector2(0.0, -640.0), Vector2(0.0, 640.0)
	]:
		_create_landmark_obstacle(c, Vector2(104.0, 78.0), crate_tex, Color(0.28, 0.30, 0.36, 1.0), 1.15)

	for bp: Vector2 in [
		Vector2(-260.0, -180.0), Vector2(260.0, 180.0),
		Vector2(-680.0, 220.0), Vector2(680.0, -220.0),
		Vector2(0.0, 420.0), Vector2(0.0, -420.0)
	]:
		_spawn_breakable_prop(bp)


func _on_mission_physics_process(_delta: float) -> void:
	if _crusher_spawned and not _crusher_defeated:
		if _crusher == null or not is_instance_valid(_crusher) or not _crusher.is_alive():
			_crusher_defeated = true
			if _hud != null and _hud.has_method("update_boss_bar"):
				_hud.call("update_boss_bar", false)
			_spawn_s9_pickup()
		elif _hud != null and _hud.has_method("update_boss_bar"):
			_hud.call("update_boss_bar", true, "TINH ANH: Cỗ Máy Hàn Nghiền Phế Liệu", _crusher.hp, _crusher.max_hp)


func _check_victory_condition() -> void:
	if _mission_ended or mission_data == null or run_state == null:
		return
	if not _crusher_spawned and run_state.elapsed_time >= mission_data.duration_sec * 0.78:
		_spawn_scrapyard_crusher()


func _spawn_scrapyard_crusher() -> void:
	_crusher_spawned = true
	var data: EnemyData = CampaignCatalog.get_enemy("enemy_arc_welder")
	if data == null:
		_crusher_defeated = true
		_spawn_s9_pickup()
		return
	_crusher = spawn_pooled_enemy(data, _find_safe_spawn_position())
	if _crusher != null:
		_crusher.set_elite(true)
		show_boss_warning("TINH ANH: Cỗ Máy Hàn Nghiền Phế Liệu")
		_objective_text = "Phá hủy Cỗ Máy Hàn Nghiền Phế Liệu để thu hồi Galaxy S9!"
		if _hud != null and _hud.has_method("update_boss_bar"):
			_hud.call("update_boss_bar", true, "TINH ANH: Cỗ Máy Hàn Nghiền Phế Liệu", _crusher.hp, _crusher.max_hp)
	else:
		_crusher_defeated = true
		_spawn_s9_pickup()


func _spawn_s9_pickup() -> void:
	if _pickup_spawned:
		return
	_pickup_spawned = true
	clear_all_combat_hazards()
	clear_enemies_except()
	var desired: Vector2 = sam.global_position + Vector2(180.0, 0.0) if sam != null else Vector2(180.0, 0.0)
	var pos: Vector2 = find_safe_pickup_position(desired)
	_pickup_node = spawn_galaxy_pickup(
		ITEM_GALAXY_S9_PATH,
		pos,
		Color(0.58, 0.76, 1.0, 1.0),
		_on_s9_pickup_collected
	)
	_play_sfx_safe("beacon_alert", 0.0)
	_objective_text = "Thu hồi Galaxy S9 & Giáp Eo 2 / 2 kiếm!"
	_update_mission_hud()


func _on_s9_pickup_collected() -> void:
	if _mission_ended or _pickup_collected:
		return
	_pickup_collected = true
	var pickup_pos: Vector2 = _pickup_node.global_position if (_pickup_node != null and is_instance_valid(_pickup_node)) else Vector2.ZERO
	_pickup_node = null

	var cp: Node = _get_campaign_progress()
	var newly_claimed: bool = false
	if cp != null and cp.has_method("claim_permanent_upgrade"):
		newly_claimed = bool(cp.call("claim_permanent_upgrade", "perm_s9_dual_aperture", "s9_dual_aperture"))
	if newly_claimed:
		_newly_unlocked_perm_id = "perm_s9_dual_aperture"
	refresh_player_loadout()

	show_item_acquire_showcase(
		pickup_pos,
		ITEM_GALAXY_S9_PATH,
		"GALAXY S9 — KHẨU ĐỘ KÉP",
		"Galaxy S9 & Eo 2 / 2 kiếm",
		"Tăng +12% tốc độ tấn công toàn bộ vũ khí và +1.5 giáp hông!",
		Color(0.58, 0.76, 1.0, 1.0),
		func() -> void:
			play_dialogue("dlg_s9_victory", _complete_mission_victory),
		ITEM_S9_HIP_BLADES_PATH if ResourceLoader.exists(ITEM_S9_HIP_BLADES_PATH) else "",
		"Đã trang bị giáp hông LV2!"
	)


func _update_mission_hud() -> void:
	update_hud_beacon(_pickup_node, "Galaxy S9")
