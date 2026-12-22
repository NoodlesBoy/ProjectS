class_name S2RdCenterMission
extends MissionControllerBase

## Playable Mission S2: Viện Nghiên Cứu Hà Nội — Chặng 2 & Sảnh Thoát (Boss Neo)
## - Respects perm_s1_super_amoled world color unlock state cleanly.
## - Spawns Giáp chân (perm_s2_slim_design: +12% move speed) via non-RNG milestone.
## - Spawns Boss Neo guarding Sảnh Thoát (Exit Hall) after the wave phase.
## - On Neo HP <= 0: clears all hazards/minions, keeps Neo alive/visible,
##   plays verbatim R2 3-line dialogue (dlg_neo_post_battle), transitions Neo to FRIENDLY_IDLE,
##   unlocks ExitHallGate, records neo_rd_pacified + s2 completion idempotently (even on Skip).

const GREAVES_SCENE: PackedScene = preload("res://world/s2_slim_greaves.tscn")
const EXIT_GATE_SCENE: PackedScene = preload("res://world/exit_hall_gate.tscn")
const NEO_BOSS_SCENE: PackedScene = preload("res://actors/bosses/neo_boss.tscn")

const AMOLED_SHADER_PATH: String = "res://shaders/world_color_amoled.gdshader"
const CONSOLE_PROP_PATH: String = "res://assets/sprites/rd_console_prop.png"
const PILLAR_PROP_PATH: String = "res://assets/sprites/rd_pillar_prop.png"
const SERVER_RACK_PROP_PATH: String = "res://assets/sprites/rd_server_rack_prop.png"
const CRATE_STACK_PROP_PATH: String = "res://assets/sprites/rd_crate_stack_prop.png"
const CRYO_POD_PROP_PATH: String = "res://assets/sprites/rd_cryo_pod_prop.png"
const BARRICADE_PROP_PATH: String = "res://assets/sprites/rd_barricade_prop.png"
const EXIT_FLOOR_TILE_PATH: String = "res://assets/tiles/rd_exit_floor_tile.png"
const EXIT_WALL_TILE_PATH: String = "res://assets/tiles/rd_exit_wall_tile.png"

const GREAVES_KILL_THRESHOLD: int = 24
const EXIT_GATE_POS: Vector2 = Vector2(0.0, -1600.0)

@onready var color_overlay_rect: ColorRect = $ColorFilterLayer/ColorOverlay

var _greaves_spawned: bool = false
var _greaves_collected: bool = false
var _greaves_node: S2SlimGreaves = null
var _exit_gate: ExitHallGate = null
var _neo_boss: NeoBoss = null
var _boss_spawned: bool = false
var _boss_pacified: bool = false
var _pending_post_battle_dialogue: bool = false
var _color_shader_mat: ShaderMaterial = null
var _room_start_kills: int = 0

var _greaves_landmarks: Array[Vector2] = [
	Vector2(-840.0, 520.0),
	Vector2(840.0, 520.0),
	Vector2(-840.0, -360.0),
	Vector2(840.0, -360.0)
]


func _get_mission_id() -> String:
	return "s2"


func _get_bgm_track_id() -> String:
	return "combat_rd"


func _get_waves() -> Array[WaveData]:
	return CampaignCatalog.get_s2_waves()


func _get_initial_objective_text() -> String:
	return "Đẩy lùi máy lỗi, thu hồi Giáp chân và tiến tới Sảnh Thoát"


func _should_process_spawning() -> bool:
	return not _boss_spawned and not _boss_pacified


func _on_mission_setup_visuals() -> void:
	_setup_color_shader()


func _on_mission_ready() -> void:
	_room_start_kills = run_state.kills if run_state != null else 0
	_spawn_exit_hall_gate()


func _build_tiled_arena(half: Vector2, floor_path: String, wall_path: String) -> bool:
	var ok: bool = super._build_tiled_arena(half, floor_path, wall_path)
	if not ok or floor_tile_map == null or wall_tile_map == null:
		return ok

	var ts: TileSet = floor_tile_map.tile_set
	if ts == null:
		return ok

	var exit_floor_tex: Texture2D = load(EXIT_FLOOR_TILE_PATH) as Texture2D if ResourceLoader.exists(EXIT_FLOOR_TILE_PATH) else null
	var exit_wall_tex: Texture2D = load(EXIT_WALL_TILE_PATH) as Texture2D if ResourceLoader.exists(EXIT_WALL_TILE_PATH) else null
	if exit_floor_tex == null or exit_wall_tex == null:
		return ok

	var tex_tile_px: int = maxi(TILE_SIZE_PX, ts.tile_size.x)
	var exit_floor_src := TileSetAtlasSource.new()
	exit_floor_src.texture = exit_floor_tex
	exit_floor_src.texture_region_size = Vector2i(
		mini(tex_tile_px, exit_floor_tex.get_width()),
		mini(tex_tile_px, exit_floor_tex.get_height())
	)
	ts.add_source(exit_floor_src, 2)
	exit_floor_src.create_tile(Vector2i(0, 0))

	var exit_wall_src := TileSetAtlasSource.new()
	exit_wall_src.texture = exit_wall_tex
	exit_wall_src.texture_region_size = Vector2i(
		mini(tex_tile_px, exit_wall_tex.get_width()),
		mini(tex_tile_px, exit_wall_tex.get_height())
	)
	ts.add_source(exit_wall_src, 3)
	exit_wall_src.create_tile(Vector2i(0, 0))
	var exit_wall_data: TileData = exit_wall_src.get_tile_data(Vector2i(0, 0), 0)
	if exit_wall_data != null:
		var hx: float = float(tex_tile_px) * 0.5
		var hy: float = float(tex_tile_px) * 0.5
		exit_wall_data.add_collision_polygon(0)
		exit_wall_data.set_collision_polygon_points(0, 0, PackedVector2Array([
			Vector2(-hx, -hy), Vector2(hx, -hy), Vector2(hx, hy), Vector2(-hx, hy)
		]))

	var rows_half: int = ceili(half.y / float(TILE_SIZE_PX))
	var hall_top_row: int = -rows_half
	var hall_bottom_row: int = mini(hall_top_row + 5, -2)

	# Paint the northern Exit Hall (Sảnh Thoát) chamber floor and security perimeter walls
	for x: int in range(-5, 5):
		for y: int in range(hall_top_row, hall_bottom_row + 1):
			floor_tile_map.set_cell(Vector2i(x, y), 2, Vector2i(0, 0))

	for x: int in range(-6, 6):
		wall_tile_map.set_cell(Vector2i(x, hall_top_row - 1), 3, Vector2i(0, 0))

	for y: int in range(hall_top_row, hall_top_row + 3):
		wall_tile_map.set_cell(Vector2i(-6, y), 3, Vector2i(0, 0))
		wall_tile_map.set_cell(Vector2i(5, y), 3, Vector2i(0, 0))

	# Flanking walls along the northern doorway so Sam cannot bypass ExitHallGate on left/right
	for x: int in [-5, -4, -3, -2, 1, 2, 3, 4]:
		wall_tile_map.set_cell(Vector2i(x, hall_top_row), 3, Vector2i(0, 0))

	var wing_top_px: float = float(hall_top_row * TILE_SIZE_PX) - 24.0
	var wing_h_px: float = float(3 * TILE_SIZE_PX) + 48.0
	_obstacle_rects.append(Rect2(Vector2(-6.0 * float(TILE_SIZE_PX) - 24.0, wing_top_px), Vector2(float(TILE_SIZE_PX) + 48.0, wing_h_px)))
	_obstacle_rects.append(Rect2(Vector2(5.0 * float(TILE_SIZE_PX) - 24.0, wing_top_px), Vector2(float(TILE_SIZE_PX) + 48.0, wing_h_px)))

	var flank_y_px: float = float(hall_top_row * TILE_SIZE_PX)
	var flank_w_px: float = float(4 * TILE_SIZE_PX)
	_obstacle_rects.append(Rect2(Vector2(-5.0 * float(TILE_SIZE_PX) - 24.0, flank_y_px - 24.0), Vector2(flank_w_px + 48.0, float(TILE_SIZE_PX) + 48.0)))
	_obstacle_rects.append(Rect2(Vector2(1.0 * float(TILE_SIZE_PX) - 24.0, flank_y_px - 24.0), Vector2(flank_w_px + 48.0, float(TILE_SIZE_PX) + 48.0)))

	_collision_obstacles.append(Rect2(Vector2(-6.0 * float(TILE_SIZE_PX), float(hall_top_row * TILE_SIZE_PX)), Vector2(float(TILE_SIZE_PX), float(3 * TILE_SIZE_PX))))
	_collision_obstacles.append(Rect2(Vector2(5.0 * float(TILE_SIZE_PX), float(hall_top_row * TILE_SIZE_PX)), Vector2(float(TILE_SIZE_PX), float(3 * TILE_SIZE_PX))))
	_collision_obstacles.append(Rect2(Vector2(-5.0 * float(TILE_SIZE_PX), flank_y_px), Vector2(flank_w_px, float(TILE_SIZE_PX))))
	_collision_obstacles.append(Rect2(Vector2(1.0 * float(TILE_SIZE_PX), flank_y_px), Vector2(flank_w_px, float(TILE_SIZE_PX))))
	return true


func _build_mission_landmarks() -> void:
	# Expanded 4096x3328 R02 R&D Security Corridor & Exit Hall:
	# - Clear central spawn plaza & wide open northern Exit Hall duel arena (y < -1050, |x| < 520)
	# - Multi-layered security barricades, server banks, cryo containment pods, consoles, crates & pillars
	var console_tex: Texture2D = load(CONSOLE_PROP_PATH) as Texture2D if ResourceLoader.exists(CONSOLE_PROP_PATH) else null
	var pillar_tex: Texture2D = load(PILLAR_PROP_PATH) as Texture2D if ResourceLoader.exists(PILLAR_PROP_PATH) else null
	var server_tex: Texture2D = load(SERVER_RACK_PROP_PATH) as Texture2D if ResourceLoader.exists(SERVER_RACK_PROP_PATH) else null
	var crate_tex: Texture2D = load(CRATE_STACK_PROP_PATH) as Texture2D if ResourceLoader.exists(CRATE_STACK_PROP_PATH) else null
	var cryo_tex: Texture2D = load(CRYO_POD_PROP_PATH) as Texture2D if ResourceLoader.exists(CRYO_POD_PROP_PATH) else null
	var barricade_tex: Texture2D = load(BARRICADE_PROP_PATH) as Texture2D if ResourceLoader.exists(BARRICADE_PROP_PATH) else null

	# Reinforced corridor pillars flanking the South -> North approach to Exit Hall
	var pillar_positions: Array[Vector2] = [
		Vector2(-480.0, -360.0), Vector2(480.0, -360.0),
		Vector2(-480.0, 360.0), Vector2(480.0, 360.0),
		Vector2(-640.0, -960.0), Vector2(640.0, -960.0),
		Vector2(-1320.0, 820.0), Vector2(1320.0, 820.0)
	]
	for p: Vector2 in pillar_positions:
		_create_landmark_obstacle(p, Vector2(80.0, 74.0), pillar_tex, Color(0.22, 0.30, 0.42, 1.0), 1.15)

	# Security checkpoints with heavy barricades across the approach
	var barricade_positions: Array[Vector2] = [
		Vector2(-320.0, -760.0), Vector2(320.0, -760.0),
		Vector2(-1080.0, -480.0), Vector2(1080.0, -480.0),
		Vector2(-960.0, 420.0), Vector2(960.0, 420.0),
		Vector2(0.0, 960.0)
	]
	for b: Vector2 in barricade_positions:
		_create_landmark_obstacle(b, Vector2(130.0, 62.0), barricade_tex, Color(0.32, 0.34, 0.36, 1.0), 1.08)

	# Security consoles controlling corridor lockdown
	var console_positions: Array[Vector2] = [
		Vector2(-880.0, 40.0), Vector2(880.0, 40.0),
		Vector2(-1180.0, -1080.0), Vector2(1180.0, -1080.0)
	]
	for c: Vector2 in console_positions:
		_create_landmark_obstacle(c, Vector2(114.0, 66.0), console_tex, Color(0.18, 0.36, 0.50, 1.0), 1.12)

	# Data server racks lining the east/west security vaults
	var server_positions: Array[Vector2] = [
		Vector2(-1560.0, -740.0), Vector2(-1560.0, -160.0), Vector2(-1560.0, 420.0),
		Vector2(1560.0, -740.0), Vector2(1560.0, -160.0), Vector2(1560.0, 420.0)
	]
	for s: Vector2 in server_positions:
		_create_landmark_obstacle(s, Vector2(78.0, 82.0), server_tex, Color(0.16, 0.24, 0.34, 1.0), 1.12)

	# Cryo containment pods in southern/flank research bays
	var cryo_positions: Array[Vector2] = [
		Vector2(-680.0, 1140.0), Vector2(680.0, 1140.0),
		Vector2(-1480.0, -1240.0), Vector2(1480.0, -1240.0)
	]
	for cp: Vector2 in cryo_positions:
		_create_landmark_obstacle(cp, Vector2(72.0, 70.0), cryo_tex, Color(0.18, 0.48, 0.52, 1.0), 1.08)

	# Armored supply crate stacks near the outer corners
	var crate_positions: Array[Vector2] = [
		Vector2(-1620.0, 1180.0), Vector2(1620.0, 1180.0),
		Vector2(-1120.0, 1280.0), Vector2(1120.0, 1280.0)
	]
	for cr: Vector2 in crate_positions:
		_create_landmark_obstacle(cr, Vector2(104.0, 82.0), crate_tex, Color(0.24, 0.28, 0.32, 1.0), 1.10)

	# Destructible glowing energy crates scattered along R02 security corridors (drop 3-4 XP or 8% Max HP crosses)
	var breakable_positions: Array[Vector2] = [
		Vector2(-640.0, -140.0), Vector2(640.0, -140.0),
		Vector2(-640.0, 220.0), Vector2(640.0, 220.0),
		Vector2(-260.0, -560.0), Vector2(260.0, -560.0),
		Vector2(-1240.0, -760.0), Vector2(1240.0, -760.0),
		Vector2(-1240.0, 180.0), Vector2(1240.0, 180.0),
		Vector2(-1780.0, -440.0), Vector2(1780.0, -440.0),
		Vector2(-1780.0, 760.0), Vector2(1780.0, 760.0),
		Vector2(-420.0, 1180.0), Vector2(420.0, 1180.0)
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


func _spawn_exit_hall_gate() -> void:
	if _exit_gate != null and is_instance_valid(_exit_gate):
		return
	var parent_node: Node = pickups_root if pickups_root != null else self
	_exit_gate = EXIT_GATE_SCENE.instantiate() as ExitHallGate
	parent_node.add_child(_exit_gate)
	_exit_gate.global_position = EXIT_GATE_POS
	_exit_gate.entered_exit_hall.connect(_on_exit_gate_entered)
	_obstacle_rects.append(Rect2(EXIT_GATE_POS - Vector2(76.0, 56.0), Vector2(152.0, 112.0)))
	_collision_obstacles.append(Rect2(EXIT_GATE_POS - Vector2(48.0, 24.0), Vector2(96.0, 48.0)))


func _on_mission_physics_process(_delta: float) -> void:
	_check_greaves_trigger()
	_check_boss_neo_trigger()


func _check_greaves_trigger() -> void:
	if _greaves_spawned or mission_data == null or run_state == null:
		return
	var room_kills: int = maxi(0, run_state.kills - _room_start_kills)
	if run_state.elapsed_time >= mission_data.antenna_spawn_time or room_kills >= GREAVES_KILL_THRESHOLD:
		_spawn_greaves()


func _spawn_greaves() -> void:
	_greaves_spawned = true
	var best_pos: Vector2 = _greaves_landmarks[0]
	var best_dist: float = -1.0
	for landmark: Vector2 in _greaves_landmarks:
		var d: float = landmark.distance_to(sam.global_position)
		if d > best_dist:
			best_dist = d
			best_pos = landmark

	_greaves_node = GREAVES_SCENE.instantiate() as S2SlimGreaves
	pickups_root.add_child(_greaves_node)
	_greaves_node.global_position = best_pos
	_greaves_node.collected.connect(_on_greaves_collected)

	_play_sfx_safe("beacon_alert", 0.0)
	if not _boss_spawned:
		_objective_text = "Thu hồi Giáp chân (Thiết kế mỏng) theo chỉ hướng!"


func _on_greaves_collected() -> void:
	var pickup_pos: Vector2 = _greaves_node.global_position if (_greaves_node != null and is_instance_valid(_greaves_node)) else (sam.global_position if sam != null else Vector2.ZERO)
	_greaves_collected = true
	_greaves_node = null

	var cp: Node = _get_campaign_progress()
	var newly_claimed: bool = false
	if cp != null and cp.has_method("claim_permanent_upgrade"):
		newly_claimed = bool(cp.call("claim_permanent_upgrade", "perm_s2_slim_design", "s2_slim_greaves"))

	refresh_player_loadout()
	if sam != null and sam.has_method("_update_health_bar"):
		sam.call("_update_health_bar")

	if newly_claimed:
		_newly_unlocked_perm_id = "perm_s2_slim_design"
		if not _boss_spawned:
			_objective_text = "Thiết kế mỏng đã kích hoạt! Chuẩn bị tiến tới Sảnh Thoát!"
	elif not _boss_spawned:
		_objective_text = "Đã đồng bộ Giáp chân! Đẩy lùi đợt cuối trước Sảnh Thoát!"

	show_item_acquire_showcase(
		pickup_pos,
		"res://assets/sprites/item_galaxy_s2.png",
		"",
		"Galaxy S2",
		"Kế thừa ánh sáng thuở ban đầu, một hình hài thanh mảnh chỉ 8,49 mm xuất hiện. Sở hữu sức mạnh lõi kép, Super AMOLED Plus và đôi mắt 8 MP, nó bước tiếp trên con đường tiến hóa.",
		Color(0.32, 0.94, 0.68, 1.0),
		Callable(),
		"res://assets/sprites/item_greaves_s2.png",
		"Với thiết kế siêu thanh mảnh chỉ 8,49mm. Bạn di chuyển nhanh hơn"
	)


func _check_boss_neo_trigger() -> void:
	if _boss_spawned or mission_data == null or run_state == null:
		return
	if run_state.elapsed_time >= mission_data.duration_sec:
		spawn_boss_neo()


func spawn_boss_neo() -> NeoBoss:
	if _boss_spawned and _neo_boss != null and is_instance_valid(_neo_boss):
		return _neo_boss
	_boss_spawned = true

	var spawn_pos: Vector2 = Vector2(0.0, -440.0)
	if sam != null and is_instance_valid(sam) and sam.global_position.distance_to(spawn_pos) < 240.0:
		spawn_pos = Vector2(0.0, 320.0)

	_neo_boss = NEO_BOSS_SCENE.instantiate() as NeoBoss
	enemies_root.add_child(_neo_boss)
	_neo_boss.global_position = spawn_pos
	_neo_boss.setup(sam, effects_root)
	var diff_cfg: Dictionary = _get_difficulty_config()
	_neo_boss.apply_difficulty_multipliers(
		float(diff_cfg.get("boss_hp_mult", 1.0)),
		float(diff_cfg.get("damage_mult", 1.0))
	)
	_neo_boss.hp_changed.connect(_on_neo_hp_changed)
	_neo_boss.battle_pacified.connect(_on_neo_battle_pacified)

	_play_bgm_safe("boss_neo")
	show_boss_warning("BOSS: NEO — Trấn giữ Sảnh Thoát")
	_objective_text = "Đánh bại Neo đang trấn giữ Sảnh Thoát!"
	if _hud != null and _hud.has_method("update_boss_bar"):
		_hud.call("update_boss_bar", true, "NEO — Trấn giữ Sảnh Thoát", _neo_boss.hp, _neo_boss.max_hp)
	return _neo_boss


func _on_neo_hp_changed(current_hp: float, boss_max_hp: float) -> void:
	if _hud != null and _hud.has_method("update_boss_bar"):
		var label_title: String = "NEO — Đã ngừng chiến" if _boss_pacified else "NEO — Trấn giữ Sảnh Thoát"
		_hud.call("update_boss_bar", true, label_title, current_hp, boss_max_hp)


func _on_neo_battle_pacified() -> void:
	if _mission_ended or _boss_pacified:
		return
	_boss_pacified = true
	clear_all_combat_hazards()
	_clear_non_boss_enemies()

	if _hud != null and _hud.has_method("update_boss_bar") and _neo_boss != null:
		_hud.call("update_boss_bar", true, "NEO — Đã ngừng chiến", 0.0, _neo_boss.max_hp)

	if not _active_modal.is_empty():
		_pending_post_battle_dialogue = true
		return

	play_dialogue("dlg_neo_post_battle", _on_neo_dialogue_finished)


func _on_modal_closed_hook() -> void:
	if _pending_post_battle_dialogue and not _mission_ended and _active_modal.is_empty():
		_pending_post_battle_dialogue = false
		play_dialogue("dlg_neo_post_battle", _on_neo_dialogue_finished)


func _clear_non_boss_enemies() -> void:
	if enemies_root == null:
		return
	for child: Node in enemies_root.get_children():
		if not is_instance_valid(child) or child == _neo_boss:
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


func _on_neo_dialogue_finished() -> void:
	if _neo_boss != null and is_instance_valid(_neo_boss):
		_neo_boss.enter_friendly_idle()
	if _exit_gate != null and is_instance_valid(_exit_gate):
		_exit_gate.unlock_gate()
	if _hud != null and _hud.has_method("update_boss_bar"):
		_hud.call("update_boss_bar", false)

	var cp: Node = _get_campaign_progress()
	if cp != null:
		if cp.has_method("set_story_flag"):
			cp.call("set_story_flag", "neo_rd_pacified", true)
		if cp.has_method("complete_mission"):
			var diff_id: String = run_state.difficulty_id if run_state != null else ""
			cp.call("complete_mission", "s2", diff_id)

	_objective_text = "Đi qua Sảnh Thoát để hoàn thành chặng Viện Nghiên Cứu"


func _on_exit_gate_entered() -> void:
	if _mission_ended or not _boss_pacified:
		return
	_complete_mission_victory()


func _update_mission_hud() -> void:
	if _hud == null or sam == null or not _hud.has_method("update_beacon_indicator"):
		return
	if _boss_pacified and _exit_gate != null and is_instance_valid(_exit_gate) and _exit_gate.is_unlocked():
		var delta_gate: Vector2 = _exit_gate.global_position - sam.global_position
		_hud.call("update_beacon_indicator", true, delta_gate.normalized(), delta_gate.length(), "Sảnh Thoát")
	elif _greaves_node != null and is_instance_valid(_greaves_node):
		var delta_greaves: Vector2 = _greaves_node.global_position - sam.global_position
		_hud.call("update_beacon_indicator", true, delta_greaves.normalized(), delta_greaves.length(), "Galaxy S2")
	else:
		_hud.call("update_beacon_indicator", false, Vector2.RIGHT, 0.0, "")
