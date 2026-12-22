class_name S22CityRooftopsMission
extends MissionControllerBase

## Playable Mission S22: Thành Phố Về Đêm — Nóc Tòa Nhà Bitexco, Marina, Landmark
## - 3-rooftop horizontal traversal (Bitexco West -> Marina Center -> Landmark East).
## - FAlly fights alongside Sam.
## - Mini-Boss Xiaomi 13 Ultra spawns at duration_sec on Marina rooftop.
## - Defeating Xiaomi spawns Marina chest/pickup (perm_s22_armor_combo) & S1ReturnPortal.
## - Entering S1ReturnPortal sets SceneRouter.pending_s1_return_ceremony = true & warps to S1!

const F_ALLY_SCENE: PackedScene = preload("res://actors/allies/f_ally.tscn")
const XIAOMI_BOSS_SCENE: PackedScene = preload("res://actors/bosses/xiaomi_13_ultra_boss.tscn")
const RETURN_PORTAL_SCENE: PackedScene = preload("res://world/s1_return_portal.tscn")

const ROOFTOP_FLOOR_TILE_PATH: String = "res://assets/tiles/rooftop_floor_tile.png"
const ROOFTOP_WALL_TILE_PATH: String = "res://assets/tiles/rooftop_wall_tile.png"
const BITEXCO_HELIPAD_PROP_PATH: String = "res://assets/sprites/prop_bitexco_helipad.png"
const ROOFTOP_AC_PROP_PATH: String = "res://assets/sprites/prop_rooftop_ac_unit.png"
const HELIPAD_BEACON_PROP_PATH: String = "res://assets/sprites/prop_rooftop_helipad_beacon.png"
const ITEM_GALAXY_S22_PATH: String = "res://assets/sprites/item_galaxy_s22.png"
const ITEM_LV3_ARMOR_PATH: String = "res://assets/sprites/item_s22_lv3_armor.png"

@onready var color_overlay_rect: ColorRect = $ColorFilterLayer/ColorOverlay

var _color_shader_mat: ShaderMaterial = null
var _f_ally: FAlly = null
var _boss: Xiaomi13UltraBoss = null
var _boss_spawned: bool = false
var _boss_defeated: bool = false
var _pickup_spawned: bool = false
var _pickup_collected: bool = false
var _pickup_node: GalaxySPickup = null
var _return_portal: S1ReturnPortal = null
var _warping_to_s1: bool = false


func _get_mission_id() -> String:
	return "s22"


func _get_bgm_track_id() -> String:
	return "combat_night_city"


func _get_floor_tile_path() -> String:
	return ROOFTOP_FLOOR_TILE_PATH


func _get_wall_tile_path() -> String:
	return ROOFTOP_WALL_TILE_PATH


func _get_initial_objective_text() -> String:
	return "Truy tìm KCC qua 3 nóc tòa nhà Bitexco, Marina, Landmark"


func _should_process_spawning() -> bool:
	return not _boss_spawned and not _boss_defeated


func _on_mission_setup_visuals() -> void:
	_color_shader_mat = setup_amoled_color_overlay(color_overlay_rect)


func _on_mission_ready() -> void:
	if actors_root != null and sam != null:
		_f_ally = F_ALLY_SCENE.instantiate() as FAlly
		actors_root.add_child(_f_ally)
		_f_ally.global_position = sam.global_position + Vector2(-68.0, -20.0)
		_f_ally.setup(sam, _enemy_grid, run_state, false)
	play_dialogue("dlg_s22_rooftops_intro")


func _build_mission_landmarks() -> void:
	var heli_tex: Texture2D = load(BITEXCO_HELIPAD_PROP_PATH) as Texture2D if ResourceLoader.exists(BITEXCO_HELIPAD_PROP_PATH) else null
	var ac_tex: Texture2D = load(ROOFTOP_AC_PROP_PATH) as Texture2D if ResourceLoader.exists(ROOFTOP_AC_PROP_PATH) else null
	var beacon_tex: Texture2D = load(HELIPAD_BEACON_PROP_PATH) as Texture2D if ResourceLoader.exists(HELIPAD_BEACON_PROP_PATH) else null

	# 3-rooftop skyline dividers (Bitexco: -1200, Marina: 0, Landmark: +1200) with wide rooftop catwalks
	for p: Vector2 in [
		Vector2(-700.0, -440.0), Vector2(-700.0, 440.0),
		Vector2(700.0, -440.0), Vector2(700.0, 440.0)
	]:
		_create_landmark_obstacle(p, Vector2(106.0, 72.0), ac_tex, Color(0.28, 0.34, 0.44, 1.0), 1.15)

	for h_pos: Vector2 in [Vector2(-1280.0, 0.0), Vector2(1280.0, 0.0)]:
		_create_landmark_obstacle(h_pos, Vector2(96.0, 96.0), heli_tex, Color(0.24, 0.38, 0.56, 1.0), 1.45)

	for c: Vector2 in [
		Vector2(-320.0, -340.0), Vector2(320.0, -340.0),
		Vector2(-320.0, 340.0), Vector2(320.0, 340.0)
	]:
		_create_landmark_obstacle(c, Vector2(82.0, 74.0), beacon_tex, Color(0.20, 0.36, 0.52, 1.0), 1.20)

	for bp: Vector2 in [
		Vector2(-1060.0, -240.0), Vector2(-1060.0, 240.0),
		Vector2(0.0, -420.0), Vector2(0.0, 420.0),
		Vector2(1060.0, -240.0), Vector2(1060.0, 240.0)
	]:
		_spawn_breakable_prop(bp)


func _check_victory_condition() -> void:
	if _mission_ended or mission_data == null or run_state == null:
		return
	if not _boss_spawned and run_state.elapsed_time >= mission_data.duration_sec:
		_spawn_xiaomi_boss()


func _spawn_xiaomi_boss() -> void:
	if _boss_spawned:
		return
	_boss_spawned = true
	_boss = spawn_campaign_boss(XIAOMI_BOSS_SCENE, _find_safe_spawn_position(), "BOSS: Xiaomi 13 Ultra", "boss_neo") as Xiaomi13UltraBoss
	if _boss != null:
		_boss.hp_changed.connect(_on_boss_hp_changed)
		_boss.defeated.connect(_on_boss_defeated)
	_objective_text = "Đánh bại Xiaomi 13 Ultra trên sân thượng Marina!"
	play_dialogue("dlg_s22_xiaomi_boss")


func _on_boss_hp_changed(cur_hp: float, max_hp_val: float) -> void:
	if _hud != null and _hud.has_method("update_boss_bar"):
		_hud.call("update_boss_bar", cur_hp > 0.0, "BOSS: Xiaomi 13 Ultra", cur_hp, max_hp_val)


func _on_boss_defeated(world_pos: Vector2) -> void:
	_boss = null
	_boss_defeated = true
	clear_all_combat_hazards()
	clear_enemies_except()
	if _hud != null and _hud.has_method("update_boss_bar"):
		_hud.call("update_boss_bar", false)
	if run_state != null:
		run_state.kills += 1
	_spawn_marina_chest_pickup(world_pos)


func _spawn_marina_chest_pickup(pos: Vector2) -> void:
	if _pickup_spawned:
		return
	_pickup_spawned = true
	_pickup_node = spawn_galaxy_pickup(
		ITEM_GALAXY_S22_PATH,
		pos,
		Color(1.0, 0.84, 0.30, 1.0),
		_on_s22_pickup_collected
	)
	_play_sfx_safe("beacon_alert", 0.0)
	_objective_text = "Mở rương sân thượng Marina — Thu hồi Galaxy S22 & Giáp 3!"
	_update_mission_hud()


func _on_s22_pickup_collected() -> void:
	if _mission_ended or _pickup_collected:
		return
	_pickup_collected = true
	var pickup_pos: Vector2 = _pickup_node.global_position if (_pickup_node != null and is_instance_valid(_pickup_node)) else Vector2.ZERO
	_pickup_node = null

	var cp: Node = _get_campaign_progress()
	if cp != null and cp.has_method("claim_permanent_upgrade"):
		var newly: bool = bool(cp.call("claim_permanent_upgrade", "perm_s22_armor_combo", "s22_lv3_armor"))
		if newly:
			_newly_unlocked_perm_id = "perm_s22_armor_combo"
	refresh_player_loadout()

	show_item_acquire_showcase(
		pickup_pos,
		ITEM_GALAXY_S22_PATH,
		"GALAXY S22 — GIÁP 3 & COMBO BẮN",
		"Bản Thiết Kế Giáp 3",
		"+3.0 giáp, +12% sát thương và chuỗi Combo Bắn S-Pen! Bước qua cổng về S1 để kích hoạt Giáp 3!",
		Color(1.0, 0.84, 0.30, 1.0),
		func() -> void:
			_spawn_s1_return_portal()
			play_dialogue("dlg_s22_portal_s1"),
		ITEM_LV3_ARMOR_PATH if ResourceLoader.exists(ITEM_LV3_ARMOR_PATH) else "",
		"Cổng dịch chuyển về S1 đã mở!"
	)


func _spawn_s1_return_portal() -> void:
	if _return_portal != null and is_instance_valid(_return_portal):
		return
	var parent_node: Node = pickups_root if pickups_root != null else self
	_return_portal = RETURN_PORTAL_SCENE.instantiate() as S1ReturnPortal
	parent_node.add_child(_return_portal)
	var p_pos: Vector2 = Vector2(0.0, -240.0)
	if sam != null and sam.global_position.distance_to(p_pos) < 150.0:
		p_pos = Vector2(0.0, 240.0)
	_return_portal.global_position = p_pos
	_return_portal.entered.connect(_on_return_portal_entered)
	_objective_text = "Bước qua cổng dịch chuyển quay về Viện Nghiên Cứu S1!"
	_update_mission_hud()


func _on_return_portal_entered() -> void:
	if _mission_ended or _warping_to_s1:
		return
	_warping_to_s1 = true
	var sr: Node = _get_scene_router()
	if sr != null:
		sr.set("pending_s1_return_ceremony", true)
		sr.set("return_ceremony_source_mission", "s22")
		sr.set("pending_newly_unlocked_perm_id", _newly_unlocked_perm_id)
		if sr.has_method("transition_to_chained_mission"):
			sr.call("transition_to_chained_mission", "s1", run_state)
			return
	_complete_mission_victory()


func _update_mission_hud() -> void:
	if _return_portal != null and is_instance_valid(_return_portal):
		update_hud_beacon(_return_portal, "Cổng về S1")
	else:
		update_hud_beacon(_pickup_node, "Galaxy S22")
