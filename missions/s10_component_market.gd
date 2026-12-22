class_name S10ComponentMarketMission
extends MissionControllerBase

## Playable Mission S10: Chợ Điện Tử — Chợ Linh Kiện
## - Sam meets cornered FAlly surrounded by rogue merchants.
## - Clearing ambush / approaching F rescues her (dlg_s10_f_rescue -> F joins fight!).
## - Shop chest / Galaxy S10 awards perm_s10_powershare (completing full Sam LV2 armor!).

const F_ALLY_SCENE: PackedScene = preload("res://actors/allies/f_ally.tscn")

const MARKET_FLOOR_TILE_PATH: String = "res://assets/tiles/market_floor_tile.png"
const MARKET_WALL_TILE_PATH: String = "res://assets/tiles/market_wall_tile.png"
const MARKET_STALL_PROP_PATH: String = "res://assets/sprites/prop_market_stall.png"
const PARTS_CRATE_PROP_PATH: String = "res://assets/sprites/prop_parts_crate.png"
const CONSOLE_PROP_PATH: String = "res://assets/sprites/rd_console_prop.png"
const ITEM_GALAXY_S10_PATH: String = "res://assets/sprites/item_galaxy_s10.png"
const ITEM_S10_GAUNTLETS_PATH: String = "res://assets/sprites/item_s10_gauntlets.png"

@onready var color_overlay_rect: ColorRect = $ColorFilterLayer/ColorOverlay

var _color_shader_mat: ShaderMaterial = null
var _f_ally: FAlly = null
var _f_rescued: bool = false
var _f_corner_pos: Vector2 = Vector2(0.0, -440.0)
var _enforcers_spawned: bool = false
var _pickup_spawned: bool = false
var _pickup_collected: bool = false
var _pickup_node: GalaxySPickup = null


func _get_mission_id() -> String:
	return "s10"


func _get_bgm_track_id() -> String:
	return "combat_market"


func _get_floor_tile_path() -> String:
	return MARKET_FLOOR_TILE_PATH


func _get_wall_tile_path() -> String:
	return MARKET_WALL_TILE_PATH


func _get_initial_objective_text() -> String:
	return "Mở đường vào cuối dãy sạp giải cứu F khỏi bọn thương nhân!"


func _should_process_spawning() -> bool:
	return not _pickup_spawned


func _on_mission_setup_visuals() -> void:
	_color_shader_mat = setup_amoled_color_overlay(color_overlay_rect)


func _on_mission_ready() -> void:
	if actors_root != null and sam != null:
		_f_ally = F_ALLY_SCENE.instantiate() as FAlly
		actors_root.add_child(_f_ally)
		_f_ally.global_position = _f_corner_pos
		_f_ally.setup(sam, _enemy_grid, run_state, false)
		_f_ally.set_combat_enabled(false)
	_spawn_cornering_merchants()
	play_dialogue("dlg_s10_market_intro")


func _spawn_cornering_merchants() -> void:
	var merch_data: EnemyData = CampaignCatalog.get_enemy("enemy_rogue_merchant")
	if merch_data == null:
		return
	for off: Vector2 in [
		Vector2(-110.0, 70.0), Vector2(110.0, 70.0),
		Vector2(-130.0, -60.0), Vector2(130.0, -60.0)
	]:
		spawn_pooled_enemy(merch_data, _f_corner_pos + off)


func _build_mission_landmarks() -> void:
	var stall_tex: Texture2D = load(MARKET_STALL_PROP_PATH) as Texture2D if ResourceLoader.exists(MARKET_STALL_PROP_PATH) else null
	var crate_tex: Texture2D = load(PARTS_CRATE_PROP_PATH) as Texture2D if ResourceLoader.exists(PARTS_CRATE_PROP_PATH) else null
	var console_tex: Texture2D = load(CONSOLE_PROP_PATH) as Texture2D if ResourceLoader.exists(CONSOLE_PROP_PATH) else null

	for p: Vector2 in [
		Vector2(-480.0, -320.0), Vector2(480.0, -320.0),
		Vector2(-480.0, 260.0), Vector2(480.0, 260.0)
	]:
		_create_landmark_obstacle(p, Vector2(124.0, 72.0), stall_tex if stall_tex != null else console_tex, Color(0.20, 0.34, 0.48, 1.0), 1.18)

	for cp: Vector2 in [
		Vector2(-880.0, -140.0), Vector2(880.0, -140.0),
		Vector2(-880.0, 480.0), Vector2(880.0, 480.0)
	]:
		_create_landmark_obstacle(cp, Vector2(78.0, 72.0), crate_tex if crate_tex != null else console_tex, Color(0.26, 0.36, 0.48, 1.0), 1.12)

	for bp: Vector2 in [
		Vector2(-240.0, -220.0), Vector2(240.0, -220.0),
		Vector2(-660.0, 60.0), Vector2(660.0, 60.0),
		Vector2(0.0, 460.0)
	]:
		_spawn_breakable_prop(bp)


func _on_mission_physics_process(_delta: float) -> void:
	if not _f_rescued and sam != null and run_state != null:
		var dist_to_f: float = sam.global_position.distance_to(_f_corner_pos)
		if dist_to_f <= 220.0 or run_state.kills >= 12 or run_state.elapsed_time >= 26.0:
			_rescue_f()


func _rescue_f() -> void:
	if _f_rescued:
		return
	_f_rescued = true
	if _f_ally != null and is_instance_valid(_f_ally):
		_f_ally.set_combat_enabled(true)
	_objective_text = "Đã giải cứu F! Cùng nhau đẩy lùi đội vệ sĩ chợ đen!"
	play_dialogue("dlg_s10_f_rescue")


func _check_victory_condition() -> void:
	if _mission_ended or mission_data == null or run_state == null:
		return
	if not _enforcers_spawned and run_state.elapsed_time >= mission_data.duration_sec * 0.72:
		_enforcers_spawned = true
		var enf_data: EnemyData = CampaignCatalog.get_enemy("enemy_market_enforcer")
		if enf_data != null:
			for _i: int in range(2):
				var e: EnemyBase = spawn_pooled_enemy(enf_data, _find_safe_spawn_position())
				if e != null:
					e.set_elite(true)
	if not _pickup_spawned and run_state.elapsed_time >= mission_data.duration_sec:
		if not _f_rescued:
			_rescue_f()
		_spawn_s10_pickup()


func _spawn_s10_pickup() -> void:
	if _pickup_spawned:
		return
	_pickup_spawned = true
	clear_all_combat_hazards()
	clear_enemies_except()
	_pickup_node = spawn_galaxy_pickup(
		ITEM_GALAXY_S10_PATH,
		Vector2(0.0, -320.0),
		Color(0.98, 0.42, 0.78, 1.0),
		_on_s10_pickup_collected
	)
	_play_sfx_safe("beacon_alert", 0.0)
	_objective_text = "Mở rương tiệm linh kiện — Thu hồi Galaxy S10!"
	_update_mission_hud()


func _on_s10_pickup_collected() -> void:
	if _mission_ended or _pickup_collected:
		return
	_pickup_collected = true
	var pickup_pos: Vector2 = _pickup_node.global_position if (_pickup_node != null and is_instance_valid(_pickup_node)) else Vector2.ZERO
	_pickup_node = null

	var cp: Node = _get_campaign_progress()
	var newly_claimed: bool = false
	if cp != null and cp.has_method("claim_permanent_upgrade"):
		newly_claimed = bool(cp.call("claim_permanent_upgrade", "perm_s10_powershare", "s10_powershare"))
	if newly_claimed:
		_newly_unlocked_perm_id = "perm_s10_powershare"
	refresh_player_loadout()

	show_item_acquire_showcase(
		pickup_pos,
		ITEM_GALAXY_S10_PATH,
		"GALAXY S10 — WIRELESS POWER SHARE",
		"Galaxy S10 & Giáp Tay LV2",
		"Hồi máu tự động (+1.2 HP/s), +1.5 giáp và hoàn thiện toàn bộ giáp LV2!",
		Color(0.98, 0.42, 0.78, 1.0),
		func() -> void:
			play_dialogue("dlg_s10_victory", _complete_mission_victory),
		ITEM_S10_GAUNTLETS_PATH if ResourceLoader.exists(ITEM_S10_GAUNTLETS_PATH) else "",
		"Hoàn thiện bộ giáp LV2!"
	)


func _update_mission_hud() -> void:
	if _pickup_node != null and is_instance_valid(_pickup_node):
		update_hud_beacon(_pickup_node, "Galaxy S10")
	elif not _f_rescued and _f_ally != null and is_instance_valid(_f_ally):
		update_hud_beacon(_f_ally, "Giải cứu F")
	else:
		update_hud_beacon(null, "")
