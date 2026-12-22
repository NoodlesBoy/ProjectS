class_name S4SonTraCoastMission
extends MissionControllerBase

## Playable Mission S4: Bán đảo Sơn Trà (Đà Nẵng)
## - Features coastal stone road tiles, radar buoys, and coastal defense barriers.
## - Spawns Galaxy S4 pickup (perm_s4_gorilla_glass -> Mũ bảo hiểm full-face: +1 armor, +15 max HP).
## - Victory requires surviving mission_data.duration_sec AND collecting Galaxy S4 -> unlocks s5.

const S4_PICKUP_SCENE: PackedScene = preload("res://world/s4_gorilla_helmet.tscn")

const AMOLED_SHADER_PATH: String = "res://shaders/world_color_amoled.gdshader"
const COAST_FLOOR_TILE_PATH: String = "res://assets/tiles/dn_coast_floor_tile.png"
const COAST_WALL_TILE_PATH: String = "res://assets/tiles/dn_coast_wall_tile.png"
const RADAR_BUOY_PROP_PATH: String = "res://assets/sprites/dn_radar_buoy_prop.png"
const COAST_BARRIER_PROP_PATH: String = "res://assets/sprites/dn_coast_barrier_prop.png"
const PALM_PROP_PATH: String = "res://assets/sprites/dn_palm_prop.png"
const BEACH_CRATE_PROP_PATH: String = "res://assets/sprites/dn_beach_crate_prop.png"
const ITEM_GALAXY_S4_PATH: String = "res://assets/sprites/item_galaxy_s4.png"
const ITEM_S4_HELMET_PATH: String = "res://assets/sprites/item_s4_helmet.png"

const HELMET_KILL_THRESHOLD: int = 24

@onready var color_overlay_rect: ColorRect = $ColorFilterLayer/ColorOverlay

var _helmet_spawned: bool = false
var _helmet_collected: bool = false
var _helmet_node: S4GorillaHelmet = null
var _color_shader_mat: ShaderMaterial = null

var _helmet_landmarks: Array[Vector2] = [
	Vector2(-860.0, -560.0),
	Vector2(860.0, -560.0),
	Vector2(-860.0, 560.0),
	Vector2(860.0, 560.0)
]


func _get_mission_id() -> String:
	return "s4"


func _get_bgm_track_id() -> String:
	return "combat_danang"


func _get_floor_tile_path() -> String:
	return COAST_FLOOR_TILE_PATH


func _get_wall_tile_path() -> String:
	return COAST_WALL_TILE_PATH


func _get_waves() -> Array[WaveData]:
	return CampaignCatalog.get_s4_waves()


func _get_initial_objective_text() -> String:
	return "Vượt tuyến phòng thủ Bán đảo Sơn Trà và thu hồi Galaxy S4"


func _on_mission_setup_visuals() -> void:
	_setup_color_shader()


func _on_mission_ready() -> void:
	if sam != null:
		var pl: Node = sam.get_node_or_null("NeoPointLight")
		if pl is PointLight2D:
			(pl as PointLight2D).energy = 0.0
	play_dialogue("dlg_s4_son_tra_intro")


func _build_mission_landmarks() -> void:
	var buoy_tex: Texture2D = load(RADAR_BUOY_PROP_PATH) as Texture2D if ResourceLoader.exists(RADAR_BUOY_PROP_PATH) else null
	var barrier_tex: Texture2D = load(COAST_BARRIER_PROP_PATH) as Texture2D if ResourceLoader.exists(COAST_BARRIER_PROP_PATH) else null
	var palm_tex: Texture2D = load(PALM_PROP_PATH) as Texture2D if ResourceLoader.exists(PALM_PROP_PATH) else null
	var crate_tex: Texture2D = load(BEACH_CRATE_PROP_PATH) as Texture2D if ResourceLoader.exists(BEACH_CRATE_PROP_PATH) else null

	# Coastal radar buoys jamming communications across Sơn Trà peninsula
	var buoy_positions: Array[Vector2] = [
		Vector2(-520.0, -380.0), Vector2(520.0, -380.0),
		Vector2(-520.0, 380.0), Vector2(520.0, 380.0),
		Vector2(-1340.0, -780.0), Vector2(1340.0, -780.0),
		Vector2(-1340.0, 780.0), Vector2(1340.0, 780.0)
	]
	for b: Vector2 in buoy_positions:
		_create_landmark_obstacle(b, Vector2(74.0, 76.0), buoy_tex, Color(0.86, 0.34, 0.24, 1.0), 1.15)

	# Concrete coastal defense barriers along main Sơn Trà ridge lanes
	var barrier_positions: Array[Vector2] = [
		Vector2(-980.0, 0.0), Vector2(980.0, 0.0),
		Vector2(0.0, -860.0), Vector2(0.0, 860.0),
		Vector2(-1080.0, -1040.0), Vector2(1080.0, -1040.0),
		Vector2(-1080.0, 1040.0), Vector2(1080.0, 1040.0)
	]
	for br: Vector2 in barrier_positions:
		_create_landmark_obstacle(br, Vector2(120.0, 66.0), barrier_tex, Color(0.46, 0.50, 0.54, 1.0), 1.12)

	# Coastal palms along outer cliffside
	var palm_positions: Array[Vector2] = [
		Vector2(-1620.0, -440.0), Vector2(1620.0, -440.0),
		Vector2(-1620.0, 440.0), Vector2(1620.0, 440.0)
	]
	for p: Vector2 in palm_positions:
		_create_landmark_obstacle(p, Vector2(76.0, 72.0), palm_tex, Color(0.18, 0.54, 0.28, 1.0), 2.25)

	# Supply crates near perimeter defensive pockets
	var crate_positions: Array[Vector2] = [
		Vector2(-680.0, -1180.0), Vector2(680.0, -1180.0),
		Vector2(-680.0, 1180.0), Vector2(680.0, 1180.0)
	]
	for cr: Vector2 in crate_positions:
		_create_landmark_obstacle(cr, Vector2(92.0, 78.0), crate_tex, Color(0.58, 0.46, 0.30, 1.0), 1.10)

	# Breakable energy crates scattered along Sơn Trà roads
	var breakable_positions: Array[Vector2] = [
		Vector2(-660.0, -160.0), Vector2(660.0, 160.0),
		Vector2(-280.0, -600.0), Vector2(280.0, 600.0),
		Vector2(-1200.0, -440.0), Vector2(1200.0, -440.0),
		Vector2(-1200.0, 440.0), Vector2(1200.0, 440.0),
		Vector2(-1760.0, 0.0), Vector2(1760.0, 0.0),
		Vector2(-480.0, -1240.0), Vector2(480.0, 1240.0)
	]
	for bp: Vector2 in breakable_positions:
		_spawn_breakable_prop(bp)


func _setup_color_shader() -> void:
	if color_overlay_rect == null:
		return
	var cp: Node = _get_campaign_progress()
	var unlocked: bool = cp != null and cp.has_method("is_color_world_unlocked") and bool(cp.call("is_color_world_unlocked"))
	if ResourceLoader.exists(AMOLED_SHADER_PATH):
		var sh := load(AMOLED_SHADER_PATH) as Shader
		if sh != null:
			_color_shader_mat = ShaderMaterial.new()
			_color_shader_mat.shader = sh
			_color_shader_mat.set_shader_parameter("color_amount", 1.0 if unlocked else 0.0)
			color_overlay_rect.material = _color_shader_mat
			color_overlay_rect.visible = not unlocked
			return
	color_overlay_rect.visible = false


func _on_mission_physics_process(_delta: float) -> void:
	_check_helmet_pickup_trigger()


func _check_helmet_pickup_trigger() -> void:
	if _helmet_spawned or mission_data == null or run_state == null:
		return
	if run_state.elapsed_time >= mission_data.antenna_spawn_time or run_state.kills >= HELMET_KILL_THRESHOLD:
		_spawn_helmet_pickup()


func _spawn_helmet_pickup() -> void:
	if _helmet_spawned:
		return
	_helmet_spawned = true
	var sam_pos: Vector2 = sam.global_position if (sam != null and is_instance_valid(sam)) else Vector2.ZERO
	var best_pos: Vector2 = _helmet_landmarks[0]
	var best_dist: float = -1.0
	for landmark: Vector2 in _helmet_landmarks:
		if _is_point_in_obstacle(landmark):
			continue
		var d: float = landmark.distance_to(sam_pos)
		if d > best_dist:
			best_dist = d
			best_pos = landmark

	_helmet_node = S4_PICKUP_SCENE.instantiate() as S4GorillaHelmet
	var parent_node: Node = pickups_root if pickups_root != null else self
	parent_node.add_child(_helmet_node)
	_helmet_node.global_position = best_pos
	_helmet_node.collected.connect(_on_s4_helmet_collected)

	_play_sfx_safe("beacon_alert", 0.0)
	_objective_text = "Thu hồi Galaxy S4 theo chỉ hướng!"
	_update_mission_hud()


func _on_s4_helmet_collected() -> void:
	if _mission_ended or _helmet_collected:
		return
	var pickup_pos: Vector2 = _helmet_node.global_position if (_helmet_node != null and is_instance_valid(_helmet_node)) else (sam.global_position if sam != null else Vector2.ZERO)
	_helmet_collected = true
	_helmet_node = null

	var cp: Node = _get_campaign_progress()
	var newly_claimed: bool = false
	if cp != null and cp.has_method("claim_permanent_upgrade"):
		newly_claimed = bool(cp.call("claim_permanent_upgrade", "perm_s4_gorilla_glass", "s4_gorilla_helmet"))

	refresh_player_loadout()
	if sam != null and sam.has_method("_update_health_bar"):
		sam.call("_update_health_bar")

	if newly_claimed:
		_newly_unlocked_perm_id = "perm_s4_gorilla_glass"
		_objective_text = "Mũ bảo hiểm full-face đã kích hoạt! Sống sót hết đợt tấn công!"
	else:
		_objective_text = "Mũ bảo hiểm full-face đã đồng bộ! Sống sót hết đợt tấn công!"

	var on_done: Callable = (func() -> void: play_dialogue("dlg_s4_helmet_unlock")) if newly_claimed else Callable()
	show_item_acquire_showcase(
		pickup_pos,
		ITEM_GALAXY_S4_PATH,
		"",
		"Galaxy S4",
		"Kính cường lực Galaxy S4 đã tiến hóa thành Mũ bảo hiểm full-face! Tăng vĩnh viễn giáp (+1) và HP tối đa (+15) cho Sam.",
		Color(0.45, 0.88, 1.0, 1.0),
		on_done,
		ITEM_S4_HELMET_PATH,
		"Bền bỉ cùng kính cường lực Corning Gorilla Glass 3. Bạn được tăng giáp"
	)


func _check_victory_condition() -> void:
	if _mission_ended or mission_data == null or run_state == null:
		return
	if run_state.elapsed_time >= mission_data.duration_sec:
		if not _helmet_spawned:
			_spawn_helmet_pickup()
		if _helmet_collected and _active_modal.is_empty() and _pending_showcases.is_empty() and _pending_dialogue_id.is_empty():
			clear_all_combat_hazards()
			_clear_remaining_enemies()
			_complete_mission_victory()
		elif not _helmet_collected:
			_objective_text = "Nhặt Galaxy S4 để hoàn thành màn S4!"


func _clear_remaining_enemies() -> void:
	if enemies_root == null:
		return
	for child: Node in enemies_root.get_children():
		if not is_instance_valid(child):
			continue
		child.set_physics_process(false)
		if child.is_in_group("enemies"):
			child.remove_from_group("enemies")
		if child is CollisionObject2D:
			(child as CollisionObject2D).collision_layer = 0
			(child as CollisionObject2D).collision_mask = 0
		if child.has_method("is_pooled") and bool(child.call("is_pooled")):
			child.call("release_to_pool")
		else:
			child.queue_free()


func _update_mission_hud() -> void:
	if _hud == null or sam == null or not _hud.has_method("update_beacon_indicator"):
		return
	if _helmet_node != null and is_instance_valid(_helmet_node):
		var delta_helmet: Vector2 = _helmet_node.global_position - sam.global_position
		_hud.call("update_beacon_indicator", true, delta_helmet.normalized(), delta_helmet.length(), "Galaxy S4")
	else:
		_hud.call("update_beacon_indicator", false, Vector2.RIGHT, 0.0, "")
