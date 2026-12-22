class_name MissionControllerBase
extends Node2D

## Shared base controller for playable missions (S1, future S2, etc.).
## Handles TileMapLayer arena construction, Sam spawning, wave spawning,
## XP & multi-level queue, DialogueBox integration, focus-loss auto-pause,
## modal stacking (preserving scene CanvasLayer.layer values), and hazard cleanup.

const SAM_SCENE: PackedScene = preload("res://actors/sam/sam.tscn")
const ENEMY_SCENE: PackedScene = preload("res://actors/enemies/enemy_base.tscn")
const XP_GEM_SCENE: PackedScene = preload("res://world/xp_gem.tscn")
const ENEMY_PROJECTILE_SCENE: PackedScene = preload("res://combat/projectiles/enemy_projectile.tscn")
const BREAKABLE_PROP_SCENE: PackedScene = preload("res://world/breakable_prop.tscn")
const HEALTH_PICKUP_SCENE: PackedScene = preload("res://world/health_pickup.tscn")
const ELITE_CHEST_SCENE: PackedScene = preload("res://world/elite_chest.tscn")
const CHEST_OPEN_MODAL_SCENE: PackedScene = preload("res://ui/hud/chest_open_modal.tscn")
const BOSS_WARNING_OVERLAY_SCENE: PackedScene = preload("res://ui/hud/boss_warning_overlay.tscn")
const GALAXY_S_PICKUP_SCENE: PackedScene = preload("res://world/galaxy_s_pickup.tscn")
const AMOLED_COLOR_SHADER_PATH: String = "res://shaders/world_color_amoled.gdshader"

const HUD_SCENE_PATH: String = "res://ui/hud/game_hud.tscn"
const LEVEL_UP_SCENE_PATH: String = "res://ui/hud/level_up_modal.tscn"
const PERM_MODAL_SCENE_PATH: String = "res://ui/hud/permanent_upgrade_modal.tscn"
const PAUSE_MENU_SCENE_PATH: String = "res://ui/hud/pause_menu.tscn"
const RESULT_SCREEN_SCENE_PATH: String = "res://ui/hud/result_screen.tscn"
const DIALOGUE_BOX_SCENE_PATH: String = "res://ui/dialogue/dialogue_box.tscn"
const ITEM_SHOWCASE_SCENE_PATH: String = "res://ui/hud/item_acquire_showcase.tscn"
const DAMAGE_NUMBER_SCENE_PATH: String = "res://combat/effects/damage_number.tscn"
const HIT_SPARK_SCENE_PATH: String = "res://combat/effects/hit_spark.tscn"

const MIN_SPAWN_DIST_FROM_SAM: float = 280.0
const SPAWN_OFFSCREEN_MARGIN: float = 56.0
const SPAWN_BAND_DEPTH: float = 200.0
const TILE_SIZE_PX: int = 64

var floor_tile_map: TileMapLayer = null
var wall_tile_map: TileMapLayer = null
var floor_layer: Node2D = null
var obstacles_root: Node2D = null
var enemies_root: Node2D = null
var pickups_root: Node2D = null
var effects_root: Node2D = null
var _hit_sparks_root: Node2D = null
var _damage_numbers_root: Node2D = null
var actors_root: Node2D = null
var ui_layer: CanvasLayer = null
var modal_layer: CanvasLayer = null

var mission_data: MissionData = null
var run_state: RunState = null
var sam: SamPlayer = null

var _rng := RandomNumberGenerator.new()
var _waves: Array[WaveData] = []
var _spawn_timer: float = 0.7
var _chaser_flock_timer: float = 24.0
var _elite_spawn_timer: float = 26.0
var _elites_spawned_count: int = 0
var _max_elites_per_map: int = 2
var _chest_open_modal: ChestOpenModal = null
var _boss_warning_overlay: BossWarningOverlay = null
var _newly_unlocked_perm_id: String = ""
var _objective_text: String = ""
var _mission_ended: bool = false
var _active_modal: String = "" # "", "level_up", "permanent", "pause", "result", "dialogue", "item_showcase"
var _pending_level_ups: int = 0
var _pending_dialogue_id: String = ""
var _pending_dialogue_cb: Callable = Callable()
var _pending_dialogue_callback: Callable = Callable()
var _pending_perm_gen_id: String = ""
var _pending_perm_id: String = ""
var _arena_playable_half: Vector2 = Vector2(1024.0, 768.0)
var _infinite_horizontal: bool = false
var _infinite_vertical: bool = false

var _obstacle_rects: Array[Rect2] = []
var _collision_obstacles: Array[Rect2] = []
var _hud: Node = null
var _touch_joystick: TouchJoystick = null
var _level_up_modal: Node = null
var _perm_modal: Node = null
var _pause_menu: Node = null
var _result_screen: Node = null
var _dialogue_box: Node = null
var _item_showcase: Node = null
var _pending_showcase_cb: Callable = Callable()
var _pending_showcases: Array[Dictionary] = []
var _damage_number_scene: PackedScene = null
var _hit_spark_scene: PackedScene = null

var _enemy_pool: ObjectPool = null
var _xp_gem_pool: ObjectPool = null
var _projectile_pool: ObjectPool = null
var _damage_number_pool: ObjectPool = null
var _hit_spark_pool: ObjectPool = null
var _enemy_grid: SpatialGrid = null
var _gem_grid: SpatialGrid = null
var _gem_grid_dirty: bool = false
var _breakables: Array[Node2D] = []

var _hud_last_hp: float = -1.0
var _hud_last_max_hp: float = -1.0
var _hud_last_xp: int = -1
var _hud_last_xp_next: int = -1
var _hud_last_level: int = -1
var _hud_last_sec: int = -1
var _hud_last_wave: int = -1
var _hud_last_kills: int = -1
var _hud_last_gold: int = -1
var _hud_last_objective: String = ""
var _hud_last_upgrades_hash: int = -1
var _hud_upg_last_level: int = -1
var _hud_last_upg_count: int = -1
var _hud_last_evo_count: int = -1
var _hud_tick_counter: int = 0
var _gem_grid_tick_counter: int = 0
var _hud_force_dirty: bool = true


func _ready() -> void:
	if get_tree() != null:
		get_tree().paused = false
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_resolve_scene_nodes()
	if enemies_root != null:
		enemies_root.y_sort_enabled = false

	var m_id: String = _get_mission_id()
	mission_data = CampaignCatalog.get_mission(m_id)
	_waves = _get_waves()

	var sr: Node = get_node_or_null("/root/SceneRouter")
	var carried: RunState = null
	if sr != null and sr.has_method("consume_carried_run_state"):
		carried = sr.call("consume_carried_run_state") as RunState
	if carried != null:
		run_state = carried
		run_state.continue_into_mission(m_id)
	else:
		run_state = RunState.new()
		run_state.reset_for_mission(m_id)
	_rng.seed = run_state.rng_seed
	var diff_cfg: Dictionary = _get_difficulty_config()
	var min_elites: int = maxi(0, int(diff_cfg.get("min_elites", 1)))
	var max_elites: int = maxi(min_elites, int(diff_cfg.get("max_elites", 2)))
	_elites_spawned_count = 0
	_max_elites_per_map = _rng.randi_range(min_elites, max_elites)
	_elite_spawn_timer = _roll_elite_spawn_timer(true)

	if ResourceLoader.exists(DAMAGE_NUMBER_SCENE_PATH):
		_damage_number_scene = load(DAMAGE_NUMBER_SCENE_PATH) as PackedScene
	if ResourceLoader.exists(HIT_SPARK_SCENE_PATH):
		_hit_spark_scene = load(HIT_SPARK_SCENE_PATH) as PackedScene

	_init_pools_and_grids()
	for pfx_id: String in PixelFxLibrary.SPECS.keys():
		PixelFxLibrary.get_texture(pfx_id)
	NeoTitanLighting.get_radial_light_texture()
	_infinite_horizontal = _is_infinite_horizontal()
	_infinite_vertical = _is_infinite_vertical()
	_build_arena()
	var world_node: Node = get_node_or_null("World")
	var light_parent: Node = world_node if world_node != null else self
	if light_parent.get_node_or_null("NeoTitanLighting") == null:
		light_parent.add_child(NeoTitanLighting.new())
	_on_mission_setup_visuals()
	_spawn_sam()
	_setup_ui()

	_objective_text = _get_initial_objective_text()
	_hud_force_dirty = true
	_update_hud()
	var cp: Node = _get_campaign_progress()
	if cp != null and cp.has_signal("permanent_upgrade_unlocked"):
		if not cp.is_connected("permanent_upgrade_unlocked", _on_permanent_upgrade_unlocked):
			cp.connect("permanent_upgrade_unlocked", _on_permanent_upgrade_unlocked)
	_play_bgm_safe(_get_bgm_track_id())
	_on_mission_ready()
	_sync_initial_breakables()


func _sync_initial_breakables() -> void:
	var tree := get_tree()
	if tree == null:
		return
	for b: Node in tree.get_nodes_in_group("breakables"):
		if b is Node2D and is_instance_valid(b) and not _breakables.has(b as Node2D):
			_breakables.append(b as Node2D)


func _exit_tree() -> void:
	_breakables.clear()
	NeoTitanLighting.reset_hit_stop()
	if _enemy_pool != null:
		_enemy_pool.clear()
		_enemy_pool = null
	if _xp_gem_pool != null:
		_xp_gem_pool.clear()
		_xp_gem_pool = null
	if _projectile_pool != null:
		_projectile_pool.clear()
		_projectile_pool = null
	if _damage_number_pool != null:
		_damage_number_pool.clear()
		_damage_number_pool = null
	if _hit_spark_pool != null:
		_hit_spark_pool.clear()
		_hit_spark_pool = null
	if _enemy_grid != null:
		_enemy_grid.clear()
		_enemy_grid = null
	if _gem_grid != null:
		_gem_grid.clear()
		_gem_grid = null


func _init_pools_and_grids() -> void:
	_enemy_grid = SpatialGrid.new(96.0)
	_gem_grid = SpatialGrid.new(96.0)

	_enemy_pool = ObjectPool.new(ENEMY_SCENE, enemies_root, 0)
	_enemy_pool.prewarm(32)

	_xp_gem_pool = ObjectPool.new(XP_GEM_SCENE, pickups_root, 0)
	_xp_gem_pool.prewarm(48)

	_projectile_pool = ObjectPool.new(ENEMY_PROJECTILE_SCENE, effects_root, 0)
	_projectile_pool.prewarm(32)

	if effects_root != null:
		_hit_sparks_root = Node2D.new()
		_hit_sparks_root.name = "HitSparksLayer"
		_hit_sparks_root.z_index = 12
		effects_root.add_child(_hit_sparks_root)

		_damage_numbers_root = Node2D.new()
		_damage_numbers_root.name = "DamageNumbersLayer"
		_damage_numbers_root.z_index = 16
		effects_root.add_child(_damage_numbers_root)

	if _damage_number_scene != null:
		var dmg_parent: Node = _damage_numbers_root if _damage_numbers_root != null else effects_root
		_damage_number_pool = ObjectPool.new(_damage_number_scene, dmg_parent, 72)
		_damage_number_pool.prewarm(24)

	if _hit_spark_scene != null:
		var spark_parent: Node = _hit_sparks_root if _hit_sparks_root != null else effects_root
		_hit_spark_pool = ObjectPool.new(_hit_spark_scene, spark_parent, 48)
		_hit_spark_pool.prewarm(24)


func get_pool_stats() -> Dictionary:
	return {
		"enemy": _enemy_pool.get_stats() if _enemy_pool != null else {},
		"xp_gem": _xp_gem_pool.get_stats() if _xp_gem_pool != null else {},
		"projectile": _projectile_pool.get_stats() if _projectile_pool != null else {},
		"damage_number": _damage_number_pool.get_stats() if _damage_number_pool != null else {},
		"hit_spark": _hit_spark_pool.get_stats() if _hit_spark_pool != null else {},
	}


func _resolve_scene_nodes() -> void:
	floor_tile_map = get_node_or_null("World/FloorTileMap") as TileMapLayer
	wall_tile_map = get_node_or_null("World/WallTileMap") as TileMapLayer
	floor_layer = get_node_or_null("World/FloorLayer") as Node2D
	obstacles_root = get_node_or_null("World/Obstacles") as Node2D
	enemies_root = get_node_or_null("World/Enemies") as Node2D
	pickups_root = get_node_or_null("World/Pickups") as Node2D
	effects_root = get_node_or_null("World/Effects") as Node2D
	actors_root = get_node_or_null("World/Actors") as Node2D
	ui_layer = get_node_or_null("UILayer") as CanvasLayer
	modal_layer = get_node_or_null("ModalLayer") as CanvasLayer


# --- Virtual hooks for subclasses ---

func _get_mission_id() -> String:
	return "s1"


func _get_bgm_track_id() -> String:
	var m_id: String = _get_mission_id()
	match m_id:
		"s3", "s4", "s5":
			return "combat_danang"
		"s6", "s7", "s8":
			return "combat_mekong"
		"s9", "s10", "s20":
			return "combat_market"
		"s21", "s22", "s23":
			return "combat_night_city"
		"s24", "s25", "s26":
			return "combat_ip_lair"
		"s27":
			return "boss_finale"
		_:
			return "combat_rd"


func _get_waves() -> Array[WaveData]:
	return CampaignCatalog.get_waves_for_mission(_get_mission_id())


func _get_floor_tile_path() -> String:
	return "res://assets/tiles/rd_floor_tile.png"


func _get_wall_tile_path() -> String:
	return "res://assets/tiles/rd_wall_tile.png"


func _build_mission_landmarks() -> void:
	pass


func _is_infinite_horizontal() -> bool:
	return false


func _is_infinite_vertical() -> bool:
	return false


func _apply_camera_limits() -> void:
	pass


func _on_mission_setup_visuals() -> void:
	pass


func _on_mission_ready() -> void:
	pass


func _on_mission_pre_grid_physics(_delta: float) -> void:
	pass


func _on_mission_physics_process(_delta: float) -> void:
	pass


func _should_process_spawning() -> bool:
	return true


func _should_advance_mission_timer() -> bool:
	return true


func _check_victory_condition() -> void:
	pass


func _get_initial_objective_text() -> String:
	return "Sống sót tại Viện Nghiên Cứu Hà Nội"


func _update_mission_hud() -> void:
	pass


# --- Input & lifecycle ---

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		var cp: Node = _get_campaign_progress()
		var auto_pause: bool = true
		if cp != null:
			var cp_settings: Variant = cp.get("settings")
			if cp_settings is Dictionary:
				var raw_ap: Variant = (cp_settings as Dictionary).get("auto_pause_on_focus_loss", true)
				if typeof(raw_ap) == TYPE_BOOL:
					auto_pause = raw_ap as bool
		if auto_pause:
			if not _mission_ended and _active_modal.is_empty() and not get_tree().paused:
				_open_pause_menu("Trò chơi tự động tạm dừng khi cửa sổ mất tiêu điểm.")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		if _mission_ended:
			return
		if _active_modal == "pause":
			_close_pause_menu()
			get_viewport().set_input_as_handled()
		elif _active_modal.is_empty():
			_open_pause_menu()
			get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if _mission_ended or run_state == null or sam == null:
		return

	_on_mission_pre_grid_physics(delta)
	_rebuild_enemy_grid()
	_gem_grid_tick_counter += 1
	if _gem_grid_dirty and (_gem_grid_tick_counter % 30) == 0:
		_rebuild_gem_grid()

	if _should_advance_mission_timer():
		run_state.elapsed_time += delta
		_update_wave_index()
	if _should_process_spawning():
		_process_spawning(delta)
	_on_mission_physics_process(delta)
	_check_victory_condition()
	_update_hud()


func _rebuild_enemy_grid() -> void:
	if _enemy_grid == null or enemies_root == null:
		return
	_enemy_grid.clear()
	var child_count: int = enemies_root.get_child_count()
	for i: int in range(child_count):
		var child: Node = enemies_root.get_child(i)
		if not (child is Node2D) or not is_instance_valid(child):
			continue
		if child is EnemyBase:
			var eb := child as EnemyBase
			if not eb._is_dead and eb.enemy_data != null:
				_enemy_grid.insert(eb, eb.global_position)
		else:
			if child.has_method("is_alive") and not bool(child.call("is_alive")):
				continue
			var n2d := child as Node2D
			_enemy_grid.insert(n2d, n2d.global_position)
	var write_idx: int = 0
	for i: int in range(_breakables.size()):
		var b: Node2D = _breakables[i]
		if not is_instance_valid(b) or not b.is_inside_tree():
			continue
		if b is BreakableProp:
			if not (b as BreakableProp).is_alive():
				continue
		elif b.has_method("is_alive") and not bool(b.call("is_alive")):
			continue
		_breakables[write_idx] = b
		write_idx += 1
		_enemy_grid.insert(b, b.global_position)
	if write_idx < _breakables.size():
		_breakables.resize(write_idx)


func _rebuild_gem_grid() -> void:
	_gem_grid_dirty = false
	if _gem_grid == null or pickups_root == null:
		return
	_gem_grid.clear()
	var child_count: int = pickups_root.get_child_count()
	for i: int in range(child_count):
		var child: Node = pickups_root.get_child(i)
		if child is XpGem and is_instance_valid(child):
			var gem := child as XpGem
			if not gem.is_collected() and not gem.is_magnetized():
				_gem_grid.insert(gem, gem.global_position)


# --- Arena & TileMapLayer construction ---

func _build_arena() -> void:
	var half: Vector2 = mission_data.arena_half_size if mission_data != null else Vector2(1024.0, 720.0)
	var built_tiled: bool = _build_tiled_arena(half, _get_floor_tile_path(), _get_wall_tile_path())
	if not built_tiled:
		_arena_playable_half = half
		_build_fallback_floor(half)
		var full: Vector2 = half * 2.0
		var wall_t: float = 48.0
		_create_wall(Vector2(0.0, -half.y - wall_t * 0.5), Vector2(full.x + wall_t * 2.0, wall_t))
		_create_wall(Vector2(0.0, half.y + wall_t * 0.5), Vector2(full.x + wall_t * 2.0, wall_t))
		_create_wall(Vector2(-half.x - wall_t * 0.5, 0.0), Vector2(wall_t, full.y))
		_create_wall(Vector2(half.x + wall_t * 0.5, 0.0), Vector2(wall_t, full.y))

	_build_mission_landmarks()


func _build_tiled_arena(half: Vector2, floor_path: String, wall_path: String) -> bool:
	if floor_tile_map == null or wall_tile_map == null:
		return false

	var resolved_floor_path: String = floor_path if (not floor_path.is_empty() and ResourceLoader.exists(floor_path)) else "res://assets/tiles/rd_floor_tile.png"
	var resolved_wall_path: String = wall_path if (not wall_path.is_empty() and ResourceLoader.exists(wall_path)) else "res://assets/tiles/rd_wall_tile.png"
	var floor_tex: Texture2D = load(resolved_floor_path) as Texture2D if ResourceLoader.exists(resolved_floor_path) else null
	var wall_tex: Texture2D = load(resolved_wall_path) as Texture2D if ResourceLoader.exists(resolved_wall_path) else null
	if floor_tex == null or wall_tex == null:
		return false

	var tile_mult: int = 4 if floor_tex.get_width() >= 256 else 1
	var tex_tile_px: int = TILE_SIZE_PX * tile_mult
	var tile_sz: Vector2i = Vector2i(tex_tile_px, tex_tile_px)
	var ts := TileSet.new()
	ts.tile_size = tile_sz
	ts.add_physics_layer(0)
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)

	var floor_src := TileSetAtlasSource.new()
	floor_src.texture = floor_tex
	var floor_tile_w: int = mini(tex_tile_px, floor_tex.get_width())
	var floor_tile_h: int = mini(tex_tile_px, floor_tex.get_height())
	floor_src.texture_region_size = Vector2i(floor_tile_w, floor_tile_h)
	ts.add_source(floor_src, 0)
	var atlas_cols: int = maxi(1, floor_tex.get_width() / maxi(1, floor_tile_w))
	var atlas_rows: int = maxi(1, floor_tex.get_height() / maxi(1, floor_tile_h))
	for gy: int in range(atlas_rows):
		for gx: int in range(atlas_cols):
			floor_src.create_tile(Vector2i(gx, gy))

	var wall_src := TileSetAtlasSource.new()
	wall_src.texture = wall_tex
	wall_src.texture_region_size = Vector2i(
		mini(tex_tile_px, wall_tex.get_width()),
		mini(tex_tile_px, wall_tex.get_height())
	)
	ts.add_source(wall_src, 1)
	wall_src.create_tile(Vector2i(0, 0))
	var wall_tile_data: TileData = wall_src.get_tile_data(Vector2i(0, 0), 0)
	if wall_tile_data != null:
		var hx: float = float(tex_tile_px) * 0.5
		var hy: float = float(tex_tile_px) * 0.5
		wall_tile_data.add_collision_polygon(0)
		wall_tile_data.set_collision_polygon_points(0, 0, PackedVector2Array([
			Vector2(-hx, -hy), Vector2(hx, -hy), Vector2(hx, hy), Vector2(-hx, hy)
		]))

	floor_tile_map.tile_set = ts
	wall_tile_map.tile_set = ts
	var tile_scale: float = 1.0 / float(tile_mult)
	floor_tile_map.scale = Vector2(tile_scale, tile_scale)
	wall_tile_map.scale = Vector2(tile_scale, tile_scale)
	var tile_filter: CanvasItem.TextureFilter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if tile_mult > 1 else CanvasItem.TEXTURE_FILTER_NEAREST
	floor_tile_map.texture_filter = tile_filter
	wall_tile_map.texture_filter = tile_filter
	floor_tile_map.clear()
	wall_tile_map.clear()

	var cols_half: int = ceili(half.x / float(TILE_SIZE_PX))
	var rows_half: int = ceili(half.y / float(TILE_SIZE_PX))
	_arena_playable_half = Vector2(float(cols_half * TILE_SIZE_PX), float(rows_half * TILE_SIZE_PX))

	var has_floor_variants: bool = atlas_cols >= 2 and atlas_rows >= 2
	for x: int in range(-cols_half, cols_half):
		for y: int in range(-rows_half, rows_half):
			var atlas_coord: Vector2i = Vector2i(0, 0)
			if has_floor_variants:
				atlas_coord = _pick_floor_tile_variant(x, y)
			floor_tile_map.set_cell(Vector2i(x, y), 0, atlas_coord)

	if not _infinite_vertical:
		for x: int in range(-cols_half - 1, cols_half + 1):
			wall_tile_map.set_cell(Vector2i(x, -rows_half - 1), 1, Vector2i(0, 0))
			wall_tile_map.set_cell(Vector2i(x, rows_half), 1, Vector2i(0, 0))

	for y: int in range(-rows_half, rows_half):
		wall_tile_map.set_cell(Vector2i(-cols_half - 1, y), 1, Vector2i(0, 0))
		wall_tile_map.set_cell(Vector2i(cols_half, y), 1, Vector2i(0, 0))

	return true


func _pick_floor_tile_variant(x: int, y: int) -> Vector2i:
	# Deterministic spatial hash for clean floor readability (~82% base tile, ~18% special accents):
	# (0,0) clean lab tile | (1,0) cracked/broken tile | (0,1) shattered cables | (1,1) floor grate
	var h: int = absi((x * 73856093) ^ (y * 19349663) ^ ((x + y) * 83492791)) % 100
	# Keep central spawn plaza almost entirely clean
	if absi(x) <= 2 and absi(y) <= 2:
		return Vector2i(1, 0) if h < 5 else Vector2i(0, 0)
	# Subtle sparse industrial grate accents along primary cardinal service corridors
	if (absi(x) == 5 or absi(y) == 5) and h < 16:
		return Vector2i(1, 1)
	if h < 82:
		return Vector2i(0, 0)
	elif h < 91:
		return Vector2i(1, 0)
	elif h < 95:
		return Vector2i(0, 1)
	else:
		return Vector2i(1, 1)


func _build_fallback_floor(half: Vector2) -> void:
	var parent_node: Node = floor_layer if floor_layer != null else obstacles_root
	if parent_node == null:
		return

	var bg := Polygon2D.new()
	bg.polygon = PackedVector2Array([
		Vector2(-half.x, -half.y), Vector2(half.x, -half.y),
		Vector2(half.x, half.y), Vector2(-half.x, half.y)
	])
	bg.color = Color(0.11, 0.14, 0.20, 1.0)
	parent_node.add_child(bg)

	var grid_step: float = 128.0
	var x: float = -half.x
	while x <= half.x:
		var line := Line2D.new()
		line.points = PackedVector2Array([Vector2(x, -half.y), Vector2(x, half.y)])
		line.width = 1.5
		line.default_color = Color(0.20, 0.28, 0.38, 0.45)
		parent_node.add_child(line)
		x += grid_step

	var y: float = -half.y
	while y <= half.y:
		var line := Line2D.new()
		line.points = PackedVector2Array([Vector2(-half.x, y), Vector2(half.x, y)])
		line.width = 1.5
		line.default_color = Color(0.20, 0.28, 0.38, 0.45)
		parent_node.add_child(line)
		y += grid_step


func _create_wall(center: Vector2, size: Vector2) -> void:
	if obstacles_root == null:
		return
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	body.add_child(shape)
	ContactShadow.attach(body, size.x * 0.56, size.y * 0.28, size.y * 0.42, 0.40)

	var visual := Polygon2D.new()
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	visual.polygon = PackedVector2Array([
		Vector2(-hx, -hy), Vector2(hx, -hy), Vector2(hx, hy), Vector2(-hx, hy)
	])
	visual.color = Color(0.16, 0.22, 0.32, 1.0)
	body.add_child(visual)

	obstacles_root.add_child(body)


func _create_landmark_obstacle(center: Vector2, size: Vector2, tex: Texture2D, fallback_col: Color, visual_scale_mult: float = 1.0) -> void:
	if obstacles_root == null:
		return
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	body.add_child(shape)

	if tex != null:
		var spr := Sprite2D.new()
		spr.texture = tex
		var tw: float = maxf(16.0, float(tex.get_width()))
		var th: float = maxf(16.0, float(tex.get_height()))
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if (tw >= 96.0 or th >= 96.0) else CanvasItem.TEXTURE_FILTER_NEAREST
		var uniform_s: float = maxf(size.x / tw, size.y / th) * visual_scale_mult
		spr.scale = Vector2(uniform_s, uniform_s)
		var visual_w: float = tw * uniform_s
		var visual_h: float = th * uniform_s
		ContactShadow.attach(body, maxf(size.x * 0.54, visual_w * 0.36), size.y * 0.30, size.y * 0.42, 0.44)
		# Anchor visual slightly upward so the collision footprint sits cleanly at the prop base
		if visual_h > size.y:
			spr.position.y = -(visual_h - size.y) * 0.42
		body.add_child(spr)
		var rp: String = tex.resource_path
		if rp.contains("rd_cryo_pod") or rp.contains("rd_console") or rp.contains("rd_server_rack"):
			NeoTitanLighting.attach_additive_glow(body, Color(0.05, 0.86, 1.0, 1.0), 118.0, 0.36)
	else:
		ContactShadow.attach(body, size.x * 0.56, size.y * 0.28, size.y * 0.42, 0.40)
		var hx: float = size.x * 0.5
		var hy: float = size.y * 0.5
		var visual := Polygon2D.new()
		visual.polygon = PackedVector2Array([
			Vector2(-hx, -hy), Vector2(hx, -hy), Vector2(hx, hy), Vector2(-hx, hy)
		])
		visual.color = fallback_col
		body.add_child(visual)

		var accent := Polygon2D.new()
		accent.polygon = PackedVector2Array([
			Vector2(-hx + 8.0, -hy + 8.0), Vector2(hx - 8.0, -hy + 8.0),
			Vector2(hx - 8.0, -hy + 14.0), Vector2(-hx + 8.0, -hy + 14.0)
		])
		accent.color = Color(0.32, 0.85, 1.0, 0.85)
		body.add_child(accent)

	obstacles_root.add_child(body)
	_obstacle_rects.append(Rect2(center - size * 0.5 - Vector2(28.0, 28.0), size + Vector2(56.0, 56.0)))
	_collision_obstacles.append(Rect2(center - size * 0.5, size))


func _spawn_breakable_prop(pos: Vector2) -> BreakableProp:
	if obstacles_root == null:
		return null
	var prop := BREAKABLE_PROP_SCENE.instantiate() as BreakableProp
	obstacles_root.add_child(prop)
	prop.global_position = pos
	prop.broken.connect(_on_breakable_prop_broken)
	_breakables.append(prop)
	return prop


func _on_breakable_prop_broken(world_pos: Vector2) -> void:
	var drop_count: int = _rng.randi_range(3, 4)
	var heal_chance: float = 0.55
	if run_state != null and run_state.max_hp > 0.0 and (run_state.hp / run_state.max_hp) < 0.65:
		heal_chance = 0.70
	var luck: float = float(run_state.get_computed_stats().get("luck", 1.0)) if run_state != null else 1.0
	heal_chance = clampf(heal_chance * (1.0 + (luck - 1.0) * 0.45), 0.1, 0.95)
	var drop_health: bool = _rng.randf() < heal_chance

	var base_angle: float = _rng.randf_range(0.0, TAU)
	for i: int in range(drop_count):
		var angle: float = base_angle + (TAU * float(i) / float(drop_count)) + _rng.randf_range(-0.28, 0.28)
		var dir := Vector2(cos(angle), sin(angle))
		var offset: Vector2 = dir * _rng.randf_range(16.0, 32.0)
		if drop_health:
			var hp_drop := HEALTH_PICKUP_SCENE.instantiate() as HealthPickup
			var parent_node: Node = pickups_root if pickups_root != null else self
			parent_node.add_child(hp_drop)
			hp_drop.setup(world_pos + offset * 0.4, sam, dir * _rng.randf_range(95.0, 145.0))
			hp_drop.collected.connect(func(_amt: float) -> void: _hud_force_dirty = true)
		else:
			_spawn_xp_gem(world_pos + offset, 12)


# --- Sam & UI setup ---

func _spawn_sam() -> void:
	sam = SAM_SCENE.instantiate() as SamPlayer
	actors_root.add_child(sam)
	sam.global_position = Vector2.ZERO
	var cam_half: Vector2 = _arena_playable_half + Vector2(float(TILE_SIZE_PX), float(TILE_SIZE_PX))
	sam.setup(run_state, cam_half)
	_apply_camera_limits()
	sam.set_gem_grid(_gem_grid)
	sam.set_enemy_grid(_enemy_grid)
	sam.died.connect(_on_sam_died)
	if sam.has_signal("revived"):
		sam.revived.connect(func(_cur: float, _mx: float) -> void: _hud_force_dirty = true)
	if sam.crowbar_weapon != null and not sam.crowbar_weapon.hit_landed.is_connected(_on_weapon_hit_landed):
		sam.crowbar_weapon.hit_landed.connect(_on_weapon_hit_landed)
	if sam.s_beam_weapon != null and not sam.s_beam_weapon.hit_landed.is_connected(_on_weapon_hit_landed):
		sam.s_beam_weapon.hit_landed.connect(_on_weapon_hit_landed)
	if sam.s_pen_weapon != null and sam.s_pen_weapon.has_signal("hit_landed") and not sam.s_pen_weapon.hit_landed.is_connected(_on_weapon_hit_landed):
		sam.s_pen_weapon.hit_landed.connect(_on_weapon_hit_landed)
	if sam.galaxy_ai_drone_weapon != null and sam.galaxy_ai_drone_weapon.has_signal("hit_landed") and not sam.galaxy_ai_drone_weapon.hit_landed.is_connected(_on_weapon_hit_landed):
		sam.galaxy_ai_drone_weapon.hit_landed.connect(_on_weapon_hit_landed)
	if sam.tech_arsenal != null and not sam.tech_arsenal.hit_landed.is_connected(_on_weapon_hit_landed):
		sam.tech_arsenal.hit_landed.connect(_on_weapon_hit_landed)


func refresh_player_loadout() -> void:
	if run_state != null:
		run_state.sync_permanent_upgrades()
	if sam != null:
		sam.refresh_unlocked_weapons()
		sam.invalidate_stats_cache()
	_hud_force_dirty = true
	_update_hud()


func _on_permanent_upgrade_unlocked(_upgrade_id: String) -> void:
	refresh_player_loadout()


func _setup_ui() -> void:
	if ResourceLoader.exists(HUD_SCENE_PATH):
		var hud_scene := load(HUD_SCENE_PATH) as PackedScene
		if hud_scene != null:
			_hud = hud_scene.instantiate()
			if _hud is CanvasLayer:
				add_child(_hud)
			else:
				ui_layer.add_child(_hud)
			if _hud.has_signal("pause_requested"):
				_hud.connect("pause_requested", _on_hud_pause_requested)

	var touch_joy := TouchJoystick.new()
	_touch_joystick = touch_joy
	add_child(touch_joy)
	if sam != null and sam.has_method("set_touch_move_input"):
		touch_joy.direction_changed.connect(sam.set_touch_move_input)

	_chest_open_modal = CHEST_OPEN_MODAL_SCENE.instantiate() as ChestOpenModal
	if _chest_open_modal != null:
		add_child(_chest_open_modal)
		_chest_open_modal.closed.connect(_on_chest_modal_closed)

	if ResourceLoader.exists(LEVEL_UP_SCENE_PATH):
		var lu_scene := load(LEVEL_UP_SCENE_PATH) as PackedScene
		if lu_scene != null:
			_level_up_modal = lu_scene.instantiate()
			_level_up_modal.process_mode = Node.PROCESS_MODE_ALWAYS
			if _level_up_modal is CanvasLayer:
				(_level_up_modal as CanvasLayer).visible = false
				add_child(_level_up_modal)
			else:
				modal_layer.add_child(_level_up_modal)
			if _level_up_modal.has_signal("upgrade_selected"):
				_level_up_modal.connect("upgrade_selected", _on_level_up_upgrade_selected)
			if _level_up_modal.has_signal("upgrade_skipped"):
				_level_up_modal.connect("upgrade_skipped", _on_level_up_upgrade_skipped)
			if _level_up_modal.has_signal("quiz_answered"):
				_level_up_modal.connect("quiz_answered", _on_level_up_quiz_answered)

	if ResourceLoader.exists(DIALOGUE_BOX_SCENE_PATH):
		var dlg_scene := load(DIALOGUE_BOX_SCENE_PATH) as PackedScene
		if dlg_scene != null:
			_dialogue_box = dlg_scene.instantiate()
			_dialogue_box.process_mode = Node.PROCESS_MODE_ALWAYS
			if _dialogue_box is CanvasLayer:
				(_dialogue_box as CanvasLayer).visible = false
				add_child(_dialogue_box)
			else:
				modal_layer.add_child(_dialogue_box)
			if _dialogue_box.has_signal("dialogue_finished"):
				_dialogue_box.connect("dialogue_finished", _on_dialogue_finished)

	if ResourceLoader.exists(ITEM_SHOWCASE_SCENE_PATH):
		var sc_scene := load(ITEM_SHOWCASE_SCENE_PATH) as PackedScene
		if sc_scene != null:
			_item_showcase = sc_scene.instantiate()
			_item_showcase.process_mode = Node.PROCESS_MODE_ALWAYS
			if _item_showcase is CanvasLayer:
				(_item_showcase as CanvasLayer).visible = false
				add_child(_item_showcase)
			else:
				modal_layer.add_child(_item_showcase)
			if _item_showcase.has_signal("finished"):
				_item_showcase.connect("finished", _on_item_showcase_finished)

	if ResourceLoader.exists(PERM_MODAL_SCENE_PATH):
		var pm_scene := load(PERM_MODAL_SCENE_PATH) as PackedScene
		if pm_scene != null:
			_perm_modal = pm_scene.instantiate()
			_perm_modal.process_mode = Node.PROCESS_MODE_ALWAYS
			if _perm_modal is CanvasLayer:
				(_perm_modal as CanvasLayer).visible = false
				add_child(_perm_modal)
			else:
				modal_layer.add_child(_perm_modal)
			if _perm_modal.has_signal("acknowledged"):
				_perm_modal.connect("acknowledged", _on_perm_modal_closed)

	if ResourceLoader.exists(PAUSE_MENU_SCENE_PATH):
		var pause_scene := load(PAUSE_MENU_SCENE_PATH) as PackedScene
		if pause_scene != null:
			_pause_menu = pause_scene.instantiate()
			_pause_menu.process_mode = Node.PROCESS_MODE_ALWAYS
			if _pause_menu is CanvasLayer:
				(_pause_menu as CanvasLayer).visible = false
				add_child(_pause_menu)
			else:
				modal_layer.add_child(_pause_menu)
			if _pause_menu.has_signal("resume_requested"):
				_pause_menu.connect("resume_requested", _close_pause_menu)
			if _pause_menu.has_signal("restart_requested"):
				_pause_menu.connect("restart_requested", _on_retry_requested)
			if _pause_menu.has_signal("quit_to_menu_requested"):
				_pause_menu.connect("quit_to_menu_requested", _on_menu_requested)

	if ResourceLoader.exists(RESULT_SCREEN_SCENE_PATH):
		var res_scene := load(RESULT_SCREEN_SCENE_PATH) as PackedScene
		if res_scene != null:
			_result_screen = res_scene.instantiate()
			_result_screen.process_mode = Node.PROCESS_MODE_ALWAYS
			if _result_screen is CanvasLayer:
				(_result_screen as CanvasLayer).visible = false
				add_child(_result_screen)
			else:
				modal_layer.add_child(_result_screen)
			if _result_screen.has_signal("retry_requested"):
				_result_screen.connect("retry_requested", _on_retry_requested)
			if _result_screen.has_signal("menu_requested"):
				_result_screen.connect("menu_requested", _on_menu_requested)
			if _result_screen.has_signal("mission_select_requested"):
				_result_screen.connect("mission_select_requested", _on_mission_select_requested)


func _on_hud_pause_requested() -> void:
	if not _mission_ended and _active_modal.is_empty():
		_open_pause_menu()


# --- Dialogue & hazard cleanup ---

func play_dialogue(dialogue_id: String, on_finished: Callable = Callable()) -> void:
	if _mission_ended or _active_modal == "result":
		return
	var dlg: DialogueData = CampaignCatalog.get_dialogue(dialogue_id)
	if dlg == null or _dialogue_box == null or not _dialogue_box.has_method("start_dialogue"):
		if on_finished.is_valid():
			on_finished.call()
		return

	if _active_modal == "dialogue" and _dialogue_box is CanvasLayer and (_dialogue_box as CanvasLayer).visible:
		_dialogue_box.call("_finish_dialogue", false)

	if not _active_modal.is_empty() and _active_modal != "dialogue":
		_pending_dialogue_id = dialogue_id
		_pending_dialogue_cb = on_finished
		return

	_active_modal = "dialogue"
	_pending_dialogue_callback = on_finished
	var cp: Node = _get_campaign_progress()
	var can_skip: bool = cp != null and cp.has_method("has_seen_dialogue") and bool(cp.call("has_seen_dialogue", dialogue_id))
	_dialogue_box.call("start_dialogue", dlg, can_skip)


func _on_dialogue_finished(finished_id: String, _was_skipped: bool) -> void:
	if not finished_id.is_empty():
		var cp: Node = _get_campaign_progress()
		if cp != null and cp.has_method("mark_dialogue_seen"):
			cp.call("mark_dialogue_seen", finished_id)
	_active_modal = ""
	if not _mission_ended and get_tree() != null:
		get_tree().paused = false

	var cb: Callable = _pending_dialogue_callback
	_pending_dialogue_callback = Callable()
	if cb.is_valid():
		cb.call()

	_flush_pending_modals()


func _on_modal_closed_hook() -> void:
	pass


func _flush_pending_modals() -> void:
	if _mission_ended:
		return
	if _active_modal.is_empty() and not _pending_showcases.is_empty():
		var req: Dictionary = _pending_showcases.pop_front() as Dictionary
		show_item_acquire_showcase(
			req.get("world_pos", Vector2.ZERO) as Vector2,
			str(req.get("icon_path", "")),
			str(req.get("badge_text", "")),
			str(req.get("title_text", "")),
			str(req.get("desc_text", "")),
			req.get("accent_color", Color(0.32, 0.88, 1.0, 1.0)) as Color,
			req.get("on_done", Callable()) as Callable,
			str(req.get("evolved_icon_path", "")),
			str(req.get("subtitle_text", ""))
		)
	if _active_modal.is_empty():
		_on_modal_closed_hook()
	if _active_modal.is_empty() and not _pending_dialogue_id.is_empty():
		var did: String = _pending_dialogue_id
		var dcb: Callable = _pending_dialogue_cb
		_pending_dialogue_id = ""
		_pending_dialogue_cb = Callable()
		play_dialogue(did, dcb)
	if _active_modal.is_empty() and not _pending_perm_id.is_empty():
		var pg: String = _pending_perm_gen_id
		var pp: String = _pending_perm_id
		_pending_perm_gen_id = ""
		_pending_perm_id = ""
		_open_permanent_upgrade_modal(pg, pp)
	if _active_modal.is_empty() and _pending_level_ups > 0:
		_open_level_up_modal()


func clear_all_combat_hazards() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for group_name: String in ["enemy_projectiles", "combat_hazards"]:
		for node: Node in tree.get_nodes_in_group(group_name):
			if not is_instance_valid(node):
				continue
			node.set_physics_process(false)
			if node is Area2D:
				var area := node as Area2D
				area.set_deferred("monitoring", false)
				area.set_deferred("monitorable", false)
				area.collision_layer = 0
				area.collision_mask = 0
			if node.has_method("is_pooled") and bool(node.call("is_pooled")):
				node.call("release_to_pool")
			else:
				node.queue_free()


# --- Wave spawning ---

func _update_wave_index() -> void:
	var t: float = run_state.elapsed_time
	for i: int in range(_waves.size()):
		if t >= _waves[i].start_time and t < _waves[i].end_time:
			run_state.wave_index = i
			return
	if not _waves.is_empty():
		run_state.wave_index = _waves.size() - 1


func _process_spawning(delta: float) -> void:
	if _waves.is_empty() or enemies_root == null:
		return

	# Occasional Vampire Survivors-style flock of 10 Drone Chasers flying across the screen
	_chaser_flock_timer -= delta
	if _chaser_flock_timer <= 0.0:
		_chaser_flock_timer = _rng.randf_range(26.0, 38.0)
		if _rng.randf() < 0.65:
			_spawn_chaser_flock(10)

	var wave: WaveData = _waves[clampi(run_state.wave_index, 0, _waves.size() - 1)]
	_spawn_timer -= delta
	if _spawn_timer > 0.0:
		return

	var effective_interval: float = wave.spawn_interval
	var effective_max_active: int = wave.max_active
	if run_state != null and run_state.carried_max_active > 0 and run_state.carried_spawn_interval > 0.0:
		effective_interval = minf(effective_interval, run_state.carried_spawn_interval)
		effective_max_active = maxi(effective_max_active, run_state.carried_max_active)

	var curse_mult: float = float(run_state.get_computed_stats().get("curse_multiplier", 1.0)) if run_state != null else 1.0
	var diff_cfg: Dictionary = _get_difficulty_config()
	var diff_spawn_mult: float = maxf(0.25, float(diff_cfg.get("spawn_rate_mult", 1.0)))
	var m_id: String = _get_mission_id()
	_spawn_timer = CampaignScaler.get_spawn_interval(effective_interval, diff_spawn_mult, curse_mult, m_id)
	var scaled_max_active: int = CampaignScaler.get_max_active_cap(effective_max_active, diff_spawn_mult, curse_mult, m_id)
	if enemies_root.get_child_count() >= scaled_max_active:
		return

	var enemy_id: String = _pick_weighted_enemy(wave.enemy_weights)
	var data: EnemyData = CampaignCatalog.get_enemy(enemy_id)
	if data == null:
		return

	var spawn_pos: Vector2 = _find_safe_spawn_position()
	var spawned_enemy: EnemyBase = spawn_pooled_enemy(data, spawn_pos)
	if spawned_enemy != null and run_state != null and run_state.elapsed_time >= 20.0 and _elites_spawned_count < _max_elites_per_map:
		_elite_spawn_timer -= wave.spawn_interval
		if _elite_spawn_timer <= 0.0:
			_elites_spawned_count += 1
			_elite_spawn_timer = _roll_elite_spawn_timer(false)
			spawned_enemy.set_elite(true)


func _spawn_chaser_flock(count: int = 10) -> void:
	if sam == null or not is_instance_valid(sam) or enemies_root == null:
		return
	var data: EnemyData = CampaignCatalog.get_enemy("enemy_drone_chaser")
	if data == null:
		return
	var side: float = -1.0 if _rng.randf() < 0.5 else 1.0
	var fly_dir := Vector2(-side, 0.0)
	var vis_rect: Rect2 = _get_visible_world_rect()
	var excl: Rect2 = vis_rect.grow(SPAWN_OFFSCREEN_MARGIN)
	var base_x: float = (excl.end.x + 24.0) if side > 0.0 else (excl.position.x - 24.0)
	var max_row: int = maxi(0, (count - 1) / 2)
	var max_y_offset: float = 18.0 + float(max_row) * 28.0
	var base_y: float = sam.global_position.y + _rng.randf_range(-160.0, 160.0)
	var has_y_bounds: bool = _arena_playable_half.y > 40.0
	if has_y_bounds:
		var y_margin: float = minf(_arena_playable_half.y - 20.0, max_y_offset + 20.0)
		base_y = clampf(base_y, -_arena_playable_half.y + y_margin, _arena_playable_half.y - y_margin)
	for i: int in range(count):
		var row: int = i / 2
		var lane_sign: float = -1.0 if (i % 2 == 0) else 1.0
		var dy: float = base_y + lane_sign * (18.0 + float(row) * 28.0)
		if has_y_bounds:
			dy = clampf(dy, -_arena_playable_half.y + 20.0, _arena_playable_half.y - 20.0)
		var pos := Vector2(
			base_x + side * float(row) * 38.0,
			dy
		)
		var enemy: EnemyBase = spawn_pooled_enemy(data, pos)
		if enemy != null:
			enemy.start_flock_flyby(fly_dir, 195.0, 6.2)


func spawn_pooled_enemy(data: EnemyData, spawn_pos: Vector2) -> EnemyBase:
	if data == null or enemies_root == null:
		return null
	var enemy: EnemyBase = null
	if _enemy_pool != null:
		enemy = _enemy_pool.acquire() as EnemyBase
	else:
		enemy = ENEMY_SCENE.instantiate() as EnemyBase
		enemies_root.add_child(enemy)
	if enemy == null:
		return null
	enemy.global_position = spawn_pos
	enemy.set_projectile_pool(_projectile_pool)
	enemy.set_enemy_grid(_enemy_grid)
	enemy.setup(data, sam, _rng)
	enemy.set_arena_constraints(_arena_playable_half, _collision_obstacles, _infinite_horizontal, _infinite_vertical)
	var diff_cfg: Dictionary = _get_difficulty_config()
	enemy.apply_difficulty_multipliers(
		float(diff_cfg.get("enemy_hp_mult", 1.0)),
		float(diff_cfg.get("enemy_speed_mult", 1.0)),
		float(diff_cfg.get("damage_mult", 1.0))
	)
	var m_id: String = _get_mission_id()
	enemy.apply_campaign_multipliers(
		CampaignScaler.get_enemy_hp_multiplier(m_id),
		CampaignScaler.get_enemy_damage_multiplier(m_id)
	)
	if run_state != null:
		var curse_mult: float = float(run_state.get_computed_stats().get("curse_multiplier", 1.0))
		if absf(curse_mult - 1.0) > 0.001:
			enemy.apply_curse_multiplier(curse_mult)
	if not enemy.died.is_connected(_on_enemy_died):
		enemy.died.connect(_on_enemy_died)
	if _enemy_grid != null:
		_enemy_grid.insert(enemy, spawn_pos)
	return enemy


func _pick_weighted_enemy(weights: Dictionary) -> String:
	var total: float = 0.0
	for k: String in weights.keys():
		total += float(weights[k])
	if total <= 0.0:
		return "enemy_drone_chaser"
	var roll: float = _rng.randf_range(0.0, total)
	var accum: float = 0.0
	for k: String in weights.keys():
		accum += float(weights[k])
		if roll <= accum:
			return k
	return str(weights.keys()[0])


func _get_visible_world_rect() -> Rect2:
	var vp_size: Vector2 = get_viewport_rect().size if is_inside_tree() else Vector2.ZERO
	if vp_size.x < 10.0 or vp_size.y < 10.0:
		var stretch_scale: float = maxf(0.1, float(ProjectSettings.get_setting("display/window/stretch/scale", 1.0)))
		vp_size = Vector2(
			float(ProjectSettings.get_setting("display/window/size/viewport_width", 1080)) / stretch_scale,
			float(ProjectSettings.get_setting("display/window/size/viewport_height", 1920)) / stretch_scale
		)
	var zoom: Vector2 = Vector2.ONE
	var cam_center: Vector2 = sam.global_position if sam != null else Vector2.ZERO
	if sam != null and sam.camera != null:
		zoom = sam.camera.zoom
		var vis_w_cam: float = vp_size.x / maxf(zoom.x, 0.01)
		var vis_h_cam: float = vp_size.y / maxf(zoom.y, 0.01)
		var min_cx: float = float(sam.camera.limit_left) + vis_w_cam * 0.5
		var max_cx: float = float(sam.camera.limit_right) - vis_w_cam * 0.5
		var min_cy: float = float(sam.camera.limit_top) + vis_h_cam * 0.5
		var max_cy: float = float(sam.camera.limit_bottom) - vis_h_cam * 0.5
		if min_cx <= max_cx:
			cam_center.x = clampf(cam_center.x, min_cx, max_cx)
		else:
			cam_center.x = (float(sam.camera.limit_left) + float(sam.camera.limit_right)) * 0.5
		if min_cy <= max_cy:
			cam_center.y = clampf(cam_center.y, min_cy, max_cy)
		else:
			cam_center.y = (float(sam.camera.limit_top) + float(sam.camera.limit_bottom)) * 0.5
	var vis_size: Vector2 = Vector2(vp_size.x / maxf(zoom.x, 0.01), vp_size.y / maxf(zoom.y, 0.01))
	return Rect2(cam_center - vis_size * 0.5, vis_size)


func _find_safe_spawn_position() -> Vector2:
	var half: Vector2 = _arena_playable_half - Vector2(48.0, 48.0)
	var vis_rect: Rect2 = _get_visible_world_rect()
	var excl: Rect2 = vis_rect.grow(SPAWN_OFFSCREEN_MARGIN)

	# Build valid off-screen spawn bands outside the visible camera viewport
	var bands: Array[Rect2] = []
	if _infinite_horizontal:
		var y_lo: float = clampf(excl.position.y - SPAWN_BAND_DEPTH, -half.y, half.y)
		var y_hi: float = clampf(excl.end.y + SPAWN_BAND_DEPTH, -half.y, half.y)
		if y_hi - y_lo >= 4.0:
			bands.append(Rect2(excl.position.x - SPAWN_BAND_DEPTH, y_lo, SPAWN_BAND_DEPTH, y_hi - y_lo))
			bands.append(Rect2(excl.end.x, y_lo, SPAWN_BAND_DEPTH, y_hi - y_lo))
		if excl.position.y > -half.y:
			var y_min: float = maxf(-half.y, excl.position.y - SPAWN_BAND_DEPTH)
			if excl.position.y - y_min >= 4.0:
				bands.append(Rect2(excl.position.x - SPAWN_BAND_DEPTH, y_min, excl.size.x + SPAWN_BAND_DEPTH * 2.0, excl.position.y - y_min))
		if excl.end.y < half.y:
			var y_max: float = minf(half.y, excl.end.y + SPAWN_BAND_DEPTH)
			if y_max - excl.end.y >= 4.0:
				bands.append(Rect2(excl.position.x - SPAWN_BAND_DEPTH, excl.end.y, excl.size.x + SPAWN_BAND_DEPTH * 2.0, y_max - excl.end.y))
	elif _infinite_vertical:
		var x_lo: float = clampf(excl.position.x - SPAWN_BAND_DEPTH, -half.x, half.x)
		var x_hi: float = clampf(excl.end.x + SPAWN_BAND_DEPTH, -half.x, half.x)
		if x_hi - x_lo >= 4.0:
			bands.append(Rect2(x_lo, excl.position.y - SPAWN_BAND_DEPTH, x_hi - x_lo, SPAWN_BAND_DEPTH))
			bands.append(Rect2(x_lo, excl.end.y, x_hi - x_lo, SPAWN_BAND_DEPTH))
		if excl.position.x > -half.x:
			var x_min: float = maxf(-half.x, excl.position.x - SPAWN_BAND_DEPTH)
			if excl.position.x - x_min >= 4.0:
				bands.append(Rect2(x_min, excl.position.y - SPAWN_BAND_DEPTH, excl.position.x - x_min, excl.size.y + SPAWN_BAND_DEPTH * 2.0))
		if excl.end.x < half.x:
			var x_max: float = minf(half.x, excl.end.x + SPAWN_BAND_DEPTH)
			if x_max - excl.end.x >= 4.0:
				bands.append(Rect2(excl.end.x, excl.position.y - SPAWN_BAND_DEPTH, x_max - excl.end.x, excl.size.y + SPAWN_BAND_DEPTH * 2.0))
	else:
		if excl.position.x > -half.x:
			var x_min: float = maxf(-half.x, excl.position.x - SPAWN_BAND_DEPTH)
			var y_min: float = clampf(excl.position.y - SPAWN_BAND_DEPTH, -half.y, half.y)
			var y_max: float = clampf(excl.end.y + SPAWN_BAND_DEPTH, -half.y, half.y)
			if excl.position.x - x_min >= 4.0 and y_max - y_min >= 4.0:
				bands.append(Rect2(x_min, y_min, excl.position.x - x_min, y_max - y_min))
		if excl.end.x < half.x:
			var x_max: float = minf(half.x, excl.end.x + SPAWN_BAND_DEPTH)
			var y_min: float = clampf(excl.position.y - SPAWN_BAND_DEPTH, -half.y, half.y)
			var y_max: float = clampf(excl.end.y + SPAWN_BAND_DEPTH, -half.y, half.y)
			if x_max - excl.end.x >= 4.0 and y_max - y_min >= 4.0:
				bands.append(Rect2(excl.end.x, y_min, x_max - excl.end.x, y_max - y_min))
		if excl.position.y > -half.y:
			var y_min: float = maxf(-half.y, excl.position.y - SPAWN_BAND_DEPTH)
			var x_min: float = clampf(excl.position.x - SPAWN_BAND_DEPTH, -half.x, half.x)
			var x_max: float = clampf(excl.end.x + SPAWN_BAND_DEPTH, -half.x, half.x)
			if excl.position.y - y_min >= 4.0 and x_max - x_min >= 4.0:
				bands.append(Rect2(x_min, y_min, x_max - x_min, excl.position.y - y_min))
		if excl.end.y < half.y:
			var y_max: float = minf(half.y, excl.end.y + SPAWN_BAND_DEPTH)
			var x_min: float = clampf(excl.position.x - SPAWN_BAND_DEPTH, -half.x, half.x)
			var x_max: float = clampf(excl.end.x + SPAWN_BAND_DEPTH, -half.x, half.x)
			if y_max - excl.end.y >= 4.0 and x_max - x_min >= 4.0:
				bands.append(Rect2(x_min, excl.end.y, x_max - x_min, y_max - excl.end.y))

	if not bands.is_empty():
		for _attempt: int in range(32):
			var band: Rect2 = bands[_rng.randi_range(0, bands.size() - 1)]
			var candidate := Vector2(
				_rng.randf_range(band.position.x, band.end.x),
				_rng.randf_range(band.position.y, band.end.y)
			)
			if sam != null and candidate.distance_to(sam.global_position) < MIN_SPAWN_DIST_FROM_SAM:
				continue
			if excl.has_point(candidate):
				continue
			if _is_point_in_obstacle(candidate):
				continue
			return candidate

	if _infinite_horizontal:
		var base_x: float = excl.end.x + 80.0 if (sam != null and int(floor(sam.global_position.x)) % 2 == 0) else excl.position.x - 80.0
		var base_y: float = -half.y + 80.0 if (sam != null and sam.global_position.y >= 0.0) else half.y - 80.0
		var y_offsets: Array[float] = [0.0, 72.0, -72.0, 144.0, -144.0, 216.0, -216.0]
		for dy: float in y_offsets:
			var cand := Vector2(base_x, clampf(base_y + dy, -half.y, half.y))
			if not _is_point_in_obstacle(cand):
				return _enforce_offscreen_position(cand, vis_rect, SPAWN_OFFSCREEN_MARGIN)
		return _enforce_offscreen_position(Vector2(base_x, base_y), vis_rect, SPAWN_OFFSCREEN_MARGIN)

	var fallback := Vector2(-half.x + 80.0, -half.y + 80.0)
	if sam != null and sam.global_position.x < 0.0:
		fallback.x = half.x - 80.0
	if sam != null and sam.global_position.y < 0.0:
		fallback.y = half.y - 80.0
	return _enforce_offscreen_position(fallback, vis_rect, SPAWN_OFFSCREEN_MARGIN)


func _enforce_offscreen_position(pt: Vector2, vis_rect: Rect2, margin: float = SPAWN_OFFSCREEN_MARGIN) -> Vector2:
	var excl: Rect2 = vis_rect.grow(margin)
	if not excl.has_point(pt):
		return pt
	var d_left: float = absf(pt.x - excl.position.x)
	var d_right: float = absf(excl.end.x - pt.x)
	var d_top: float = absf(pt.y - excl.position.y)
	var d_bot: float = absf(excl.end.y - pt.y)
	var min_d: float = minf(minf(d_left, d_right), minf(d_top, d_bot))
	var out: Vector2 = pt
	if _infinite_vertical:
		if d_top <= d_bot:
			out.y = excl.position.y - 12.0
		else:
			out.y = excl.end.y + 12.0
	elif _infinite_horizontal:
		if d_left <= d_right:
			out.x = excl.position.x - 12.0
		else:
			out.x = excl.end.x + 12.0
	elif min_d == d_left:
		out.x = excl.position.x - 12.0
	elif min_d == d_right:
		out.x = excl.end.x + 12.0
	elif min_d == d_top:
		out.y = excl.position.y - 12.0
	else:
		out.y = excl.end.y + 12.0
	return out


func _is_point_in_obstacle(pt: Vector2) -> bool:
	for r: Rect2 in _obstacle_rects:
		if r.has_point(pt):
			return true
	return false


# --- Combat, XP & Modals ---

func _complete_mission_victory() -> void:
	if _mission_ended:
		return
	_mission_ended = true
	var cp: Node = _get_campaign_progress()
	var next_id: String = ""
	if cp != null and cp.has_method("complete_mission"):
		var diff_id: String = run_state.difficulty_id if run_state != null else ""
		next_id = str(cp.call("complete_mission", _get_mission_id(), diff_id))
	_open_result_screen(true, next_id)


func _on_sam_died() -> void:
	if _mission_ended:
		return
	_mission_ended = true
	_open_result_screen(false, "")


func _on_enemy_died(enemy: Node2D, world_pos: Vector2, xp_value: int) -> void:
	run_state.kills += 1
	_spawn_xp_gem(world_pos, xp_value)
	if enemy is EnemyBase and (enemy as EnemyBase).is_elite():
		_spawn_elite_chest(world_pos)


func _spawn_elite_chest(world_pos: Vector2) -> void:
	var parent_node: Node = pickups_root if pickups_root != null else self
	var chest := ELITE_CHEST_SCENE.instantiate() as EliteChest
	if chest == null:
		return
	parent_node.add_child(chest)
	chest.setup(world_pos, sam)
	chest.collected.connect(_on_elite_chest_collected)


func _on_elite_chest_collected(_world_pos: Vector2) -> void:
	if _mission_ended or run_state == null or _chest_open_modal == null:
		return
	var roll: float = _rng.randf()
	var luck: float = float(run_state.get_computed_stats().get("luck", 1.0))
	var chance_3: float = clampf(0.12 * luck, 0.0, 0.45)
	var chance_2: float = clampf(0.38 * luck, chance_3, 0.78)
	var reward_count: int = 3 if roll < chance_3 else (2 if roll < chance_2 else 1)
	run_state.add_gold(20 * reward_count)
	var rewards: Array[Dictionary] = []
	var eligible_evos: Array[Dictionary] = run_state.get_eligible_evolutions()
	if not eligible_evos.is_empty():
		var evo_pick: Dictionary = eligible_evos[_rng.randi_range(0, eligible_evos.size() - 1)]
		run_state.evolve_weapon(str(evo_pick.get("ult_id", "")))
		rewards.append({
			"name": str(evo_pick.get("name", "Vũ Khí Tối Thượng")),
			"icon_path": str(evo_pick.get("icon_path", "")),
			"rarity": 4,
			"is_ultimate": true,
			"level_text": ""
		})
	for _i: int in range(maxi(0, reward_count - rewards.size())):
		var choices: Array[RunUpgradeData] = run_state.get_valid_upgrade_choices(3, _rng)
		if choices.is_empty():
			break
		var picked: RunUpgradeData = choices[_rng.randi_range(0, choices.size() - 1)]
		run_state.apply_run_upgrade(picked.id)
		var new_lvl: int = run_state.get_upgrade_level(picked.id)
		rewards.append({
			"name": picked.name,
			"icon_path": picked.icon_path,
			"rarity": picked.rarity,
			"level_text": "Cấp %d/%d" % [new_lvl, picked.max_level]
		})
	if rewards.is_empty():
		var heal_amt: float = run_state.max_hp * 0.35
		run_state.hp = minf(run_state.max_hp, run_state.hp + heal_amt)
		rewards.append({
			"name": "Hồi Phục Năng Lượng Toàn Phần",
			"icon_path": "res://assets/icons/upg_regen.png",
			"level_text": "+%d HP" % int(round(heal_amt))
		})
	if sam != null:
		sam.invalidate_stats_cache()
	_hud_force_dirty = true
	_update_hud()

	var reel_icons: Array[String] = []
	for u: RunUpgradeData in CampaignCatalog.get_run_upgrades():
		if not u.icon_path.is_empty():
			reel_icons.append(u.icon_path)

	_active_modal = "chest"
	if get_tree() != null:
		get_tree().paused = true
	_chest_open_modal.open_chest(rewards, reel_icons)


func _on_chest_modal_closed() -> void:
	if _active_modal == "chest":
		_active_modal = ""
	if _active_modal.is_empty() and not _mission_ended and get_tree() != null:
		get_tree().paused = false
	_hud_force_dirty = true
	_update_hud()


func _spawn_xp_gem(world_pos: Vector2, xp_value: int) -> void:
	var gem: XpGem = null
	if _xp_gem_pool != null:
		gem = _xp_gem_pool.acquire() as XpGem
	elif pickups_root != null:
		gem = XP_GEM_SCENE.instantiate() as XpGem
		pickups_root.add_child(gem)
	if gem == null:
		return
	gem.global_position = world_pos
	gem.set_external_magnet(true)
	gem.setup(world_pos, xp_value, sam)
	gem.reset_physics_interpolation()
	if not gem.collected.is_connected(_on_xp_collected):
		gem.collected.connect(_on_xp_collected)
	if not gem.magnetized.is_connected(_on_xp_gem_magnetized):
		gem.magnetized.connect(_on_xp_gem_magnetized)
	if _gem_grid != null:
		_gem_grid.insert(gem, world_pos)


func _on_xp_gem_magnetized(_gem: XpGem) -> void:
	pass


func _on_xp_collected(xp_amount: int) -> void:
	_gem_grid_dirty = true
	if _mission_ended:
		return
	var prev_level: int = run_state.level
	var leveled: bool = run_state.add_xp(xp_amount)
	if leveled:
		_spawn_level_up_banner()
		_pending_level_ups += maxi(1, maxi(run_state.last_levels_gained, run_state.level - prev_level))
		if _active_modal.is_empty():
			_open_level_up_modal()


func _spawn_level_up_banner() -> void:
	var screen_pos := Vector2(270.0, 420.0)
	if sam != null and is_instance_valid(sam):
		screen_pos = sam.get_global_transform_with_canvas().origin
	var banner := LevelUpBanner.new()
	add_child(banner)
	banner.show_at_screen_pos(screen_pos)


func _on_weapon_hit_landed(world_pos: Vector2, damage: float, is_heavy: bool) -> void:
	# Do not throttle global Engine.time_scale on routine crit/heavy hits in a horde survivor:
	# repeated 200ms-cooldown time_scale drops cause rhythmic whole-game hitching across movement & camera.
	if effects_root != null:
		if _damage_number_pool != null:
			var dmg_node: Node = _damage_number_pool.acquire()
			if dmg_node != null and dmg_node.has_method("setup"):
				dmg_node.call("setup", int(round(damage)), world_pos, is_heavy)
		elif _damage_number_scene != null:
			var dmg_node := _damage_number_scene.instantiate()
			var dmg_parent: Node = _damage_numbers_root if _damage_numbers_root != null else effects_root
			dmg_parent.add_child(dmg_node)
			if dmg_node.has_method("setup"):
				dmg_node.call("setup", int(round(damage)), world_pos, is_heavy)

		if _hit_spark_pool != null:
			var spark: Node = _hit_spark_pool.acquire()
			if spark != null and spark.has_method("setup"):
				var col := Color(0.45, 0.95, 1.0, 1.0) if is_heavy else Color(0.95, 0.96, 1.0, 1.0)
				spark.call("setup", world_pos, col, 1.25 if is_heavy else 1.0)
		elif _hit_spark_scene != null:
			var spark := _hit_spark_scene.instantiate()
			var spark_parent: Node = _hit_sparks_root if _hit_sparks_root != null else effects_root
			spark_parent.add_child(spark)
			if spark.has_method("setup"):
				var col := Color(0.45, 0.95, 1.0, 1.0) if is_heavy else Color(0.95, 0.96, 1.0, 1.0)
				spark.call("setup", world_pos, col, 1.25 if is_heavy else 1.0)


func _open_level_up_modal() -> void:
	if _pending_level_ups <= 0 or _mission_ended or not _active_modal.is_empty():
		return
	var choices: Array[RunUpgradeData] = run_state.get_valid_upgrade_choices(3, _rng)
	if choices.is_empty():
		_pending_level_ups = 0
		return

	_pending_level_ups -= 1
	if _level_up_modal != null and _level_up_modal.has_method("show_choices"):
		_active_modal = "level_up"
		get_tree().paused = true
		var quiz_q: QuizQuestionData = SamsungQuizCatalog.pick_question(_rng, run_state.asked_quiz_ids)
		_level_up_modal.call("show_choices", choices, run_state.run_upgrade_levels, quiz_q)
	else:
		run_state.apply_run_upgrade(choices[0].id)
		if sam != null:
			sam.invalidate_stats_cache()
		_hud_force_dirty = true


func _on_level_up_quiz_answered(is_correct: bool, _question_id: String) -> void:
	if run_state == null:
		return
	run_state.quiz_total_count += 1
	if is_correct:
		run_state.quiz_correct_count += 1


func _on_level_up_upgrade_skipped() -> void:
	_hud_force_dirty = true
	if _mission_ended:
		return
	_active_modal = ""
	get_tree().paused = false
	_flush_pending_modals()


func _on_level_up_upgrade_selected(upgrade_id: String) -> void:
	run_state.apply_run_upgrade(upgrade_id)
	if sam != null:
		sam.invalidate_stats_cache()
	_hud_force_dirty = true
	if _mission_ended:
		return
	_active_modal = ""
	get_tree().paused = false
	_flush_pending_modals()


func _open_permanent_upgrade_modal(gen_id: String = "", perm_id: String = "") -> void:
	if _mission_ended:
		return
	var target_gen_id: String = gen_id if not gen_id.is_empty() else _get_mission_id()
	var gen_data: GenerationData = CampaignCatalog.get_generation(target_gen_id)
	var target_perm_id: String = perm_id if not perm_id.is_empty() else (gen_data.permanent_upgrade_id if gen_data != null else "")
	if not _active_modal.is_empty():
		_pending_perm_gen_id = target_gen_id
		_pending_perm_id = target_perm_id
		return
	var perm_data: PermanentUpgradeData = CampaignCatalog.get_permanent_upgrade(target_perm_id)
	if _perm_modal != null and _perm_modal.has_method("show_upgrade") and gen_data != null and perm_data != null:
		_active_modal = "permanent"
		get_tree().paused = true
		var gen_label: String = _tr_l10n("Màn %02d — %s") % [gen_data.index, _tr_l10n(gen_data.code)]
		_perm_modal.call("show_upgrade", gen_label, gen_data.permanent_upgrade_name, perm_data.item_name, perm_data.description)


func _on_perm_modal_closed() -> void:
	if _mission_ended:
		return
	_active_modal = ""
	get_tree().paused = false
	_flush_pending_modals()


func show_item_acquire_showcase(
	world_pos: Vector2,
	icon_path: String,
	badge_text: String,
	title_text: String,
	desc_text: String,
	accent_color: Color = Color(0.32, 0.88, 1.0, 1.0),
	on_done: Callable = Callable(),
	evolved_icon_path: String = "",
	subtitle_text: String = ""
) -> void:
	if _mission_ended or _active_modal == "result":
		return
	if _item_showcase == null or not _item_showcase.has_method("show_item"):
		if on_done.is_valid():
			on_done.call()
		return
	if not _active_modal.is_empty():
		_pending_showcases.append({
			"world_pos": world_pos,
			"icon_path": icon_path,
			"badge_text": badge_text,
			"title_text": title_text,
			"desc_text": desc_text,
			"accent_color": accent_color,
			"on_done": on_done,
			"evolved_icon_path": evolved_icon_path,
			"subtitle_text": subtitle_text
		})
		return
	var tex: Texture2D = load(icon_path) as Texture2D if (not icon_path.is_empty() and ResourceLoader.exists(icon_path)) else null
	var evo_tex: Texture2D = load(evolved_icon_path) as Texture2D if (not evolved_icon_path.is_empty() and ResourceLoader.exists(evolved_icon_path)) else null
	var screen_pos: Vector2 = Vector2(270.0, 480.0)
	var vp: Viewport = get_viewport()
	if vp != null:
		screen_pos = vp.get_canvas_transform() * world_pos
	_active_modal = "item_showcase"
	_pending_showcase_cb = on_done
	if get_tree() != null:
		get_tree().paused = true
	_item_showcase.call("show_item", tex, screen_pos, badge_text, title_text, desc_text, accent_color, evo_tex, subtitle_text)


func _on_item_showcase_finished() -> void:
	if _mission_ended:
		return
	_active_modal = ""
	if get_tree() != null:
		get_tree().paused = false
	var cb: Callable = _pending_showcase_cb
	_pending_showcase_cb = Callable()
	if cb.is_valid():
		cb.call()
	_flush_pending_modals()


func _open_pause_menu(reason_text: String = "") -> void:
	_active_modal = "pause"
	get_tree().paused = true
	if _pause_menu != null and _pause_menu.has_method("open_pause"):
		var cp: Node = _get_campaign_progress()
		var unlocked_perms: Variant = cp.get("unlocked_permanent_upgrades") if cp != null else []
		_pause_menu.call(
			"open_pause",
			_build_run_upgrade_summary(),
			unlocked_perms,
			reason_text
		)


func _close_pause_menu() -> void:
	if _pause_menu != null and _pause_menu.has_method("close_pause"):
		_pause_menu.call("close_pause")
	if _mission_ended:
		return
	_active_modal = ""
	get_tree().paused = false
	_flush_pending_modals()


func _open_result_screen(victory: bool, next_mission_id: String) -> void:
	_pending_dialogue_id = ""
	_pending_dialogue_cb = Callable()
	_pending_perm_gen_id = ""
	_pending_perm_id = ""
	_pending_level_ups = 0
	_pending_showcases.clear()
	_pending_showcase_cb = Callable()
	for m: Node in [_level_up_modal, _perm_modal, _pause_menu, _dialogue_box, _item_showcase]:
		if m == null:
			continue
		if m.has_method("cancel"):
			m.call("cancel")
		elif m.has_method("close_pause"):
			m.call("close_pause")
		elif m is CanvasLayer:
			(m as CanvasLayer).visible = false
	_active_modal = "result"
	get_tree().paused = true
	var stats: Dictionary = {
		"elapsed_sec": run_state.elapsed_time,
		"kills": run_state.kills,
		"level": run_state.level,
		"wave": run_state.wave_index + 1,
		"damage_dealt": int(round(run_state.damage_dealt))
	}
	var newly_perm_text: String = ""
	if not _newly_unlocked_perm_id.is_empty():
		var p_data: PermanentUpgradeData = CampaignCatalog.get_permanent_upgrade(_newly_unlocked_perm_id)
		if p_data != null:
			newly_perm_text = "%s (%s)" % [_tr_l10n(p_data.name), _tr_l10n(p_data.item_name)]

	var next_label: String = ""
	if not next_mission_id.is_empty():
		var next_gen: GenerationData = CampaignCatalog.get_generation(next_mission_id)
		if next_gen != null:
			next_label = _tr_l10n("Màn %02d — %s (%s)") % [next_gen.index, _tr_l10n(next_gen.code), _tr_l10n(next_gen.region_name)]

	if _result_screen != null and _result_screen.has_method("show_result"):
		_result_screen.call("show_result", victory, stats, newly_perm_text, next_label)


func _on_retry_requested() -> void:
	var router: Node = _get_scene_router()
	if router != null and router.has_method("start_mission"):
		router.call("start_mission", _get_mission_id())


func _on_menu_requested() -> void:
	var router: Node = _get_scene_router()
	if router != null and router.has_method("go_to_main_menu"):
		router.call("go_to_main_menu")


func _on_mission_select_requested() -> void:
	var router: Node = _get_scene_router()
	if router != null and router.has_method("go_to_mission_select"):
		router.call("go_to_mission_select")


func _get_campaign_progress() -> Node:
	return get_node_or_null("/root/CampaignProgress")


func _get_scene_router() -> Node:
	return get_node_or_null("/root/SceneRouter")


func _tr_l10n(text: String) -> String:
	if text.is_empty():
		return text
	var l10n: Node = get_node_or_null("/root/L10n")
	if l10n != null and l10n.has_method("t"):
		return str(l10n.call("t", text))
	return text


func _get_difficulty_config() -> Dictionary:
	if run_state != null and run_state.has_method("get_difficulty_config"):
		return run_state.call("get_difficulty_config") as Dictionary
	var sr: Node = _get_scene_router()
	if sr != null and sr.has_method("get_difficulty_config"):
		var diff_id: String = str(sr.call("get_selected_difficulty")) if sr.has_method("get_selected_difficulty") else "normal"
		return sr.call("get_difficulty_config", diff_id) as Dictionary
	return {
		"enemy_hp_mult": 1.0,
		"boss_hp_mult": 1.0,
		"damage_mult": 1.0,
		"enemy_speed_mult": 1.0,
		"spawn_rate_mult": 1.0,
		"min_elites": 1,
		"max_elites": 2,
		"xp_gain_mult": 1.0
	}


func _roll_elite_spawn_timer(is_initial: bool) -> float:
	var pace_scale: float = minf(1.0, 2.0 / float(maxi(1, _max_elites_per_map)))
	if is_initial:
		return _rng.randf_range(24.0, 34.0) * pace_scale
	return _rng.randf_range(40.0, 52.0) * pace_scale


func _build_run_upgrade_summary() -> Array[Dictionary]:
	var summary: Array[Dictionary] = []
	var crowbar_lvl: int = 1 + run_state.get_upgrade_level("upg_crowbar_mastery")
	var crowbar_evo: Dictionary = run_state.get_evolution_for_base("weapon_crowbar")
	if not crowbar_evo.is_empty() or crowbar_lvl > 1:
		summary.append({
			"id": "weapon_crowbar",
			"name": str(crowbar_evo.get("name", "Xà Beng bảo trì")) if not crowbar_evo.is_empty() else "Xà Beng bảo trì",
			"icon_path": str(crowbar_evo.get("icon_path", "res://assets/icons/weapon_crowbar.png")) if not crowbar_evo.is_empty() else "res://assets/icons/weapon_crowbar.png",
			"level": crowbar_lvl,
			"is_evolved": not crowbar_evo.is_empty()
		})
	if run_state.active_weapon_ids.has("weapon_s_beam"):
		var s_beam_lvl: int = 1 + run_state.get_upgrade_level("upg_s_beam_mastery")
		var s_beam_evo: Dictionary = run_state.get_evolution_for_base("weapon_s_beam")
		if not s_beam_evo.is_empty() or s_beam_lvl > 1:
			summary.append({
				"id": "weapon_s_beam",
				"name": str(s_beam_evo.get("name", "Gươm S-Beam")) if not s_beam_evo.is_empty() else "Gươm S-Beam",
				"icon_path": str(s_beam_evo.get("icon_path", "res://assets/icons/weapon_s_beam.png")) if not s_beam_evo.is_empty() else "res://assets/icons/weapon_s_beam.png",
				"level": s_beam_lvl,
				"is_evolved": not s_beam_evo.is_empty()
			})
	if run_state.active_weapon_ids.has("weapon_s_pen"):
		summary.append({
			"id": "weapon_s_pen",
			"name": "Súng S-Pen",
			"icon_path": "res://assets/icons/weapon_s_pen.png",
			"level": 1,
			"is_evolved": false
		})
	if run_state.active_weapon_ids.has("weapon_galaxy_ai_drone"):
		summary.append({
			"id": "weapon_galaxy_ai_drone",
			"name": "Drone Galaxy AI",
			"icon_path": "res://assets/icons/weapon_galaxy_ai_drone.png",
			"level": 1,
			"is_evolved": false
		})

	for upg_id: String in run_state.run_upgrade_levels.keys():
		if upg_id == "upg_crowbar_mastery" or upg_id == "upg_s_beam_mastery":
			continue
		var lvl: int = int(run_state.run_upgrade_levels[upg_id])
		if lvl <= 0:
			continue
		var evo: Dictionary = run_state.get_evolution_for_base(upg_id)
		var data: RunUpgradeData = CampaignCatalog.get_run_upgrade(upg_id)
		summary.append({
			"id": upg_id,
			"name": str(evo.get("name", "")) if not evo.is_empty() else (data.name if data != null else upg_id),
			"icon_path": str(evo.get("icon_path", "")) if not evo.is_empty() else (data.icon_path if data != null else ""),
			"level": lvl,
			"is_evolved": not evo.is_empty()
		})
	return summary


func _update_hud() -> void:
	if _hud == null or run_state == null or sam == null:
		return
	var duration_sec: float = mission_data.duration_sec if mission_data != null else 105.0

	if _hud_force_dirty or absf(_hud_last_hp - run_state.hp) > 0.05 or absf(_hud_last_max_hp - run_state.max_hp) > 0.05 or _hud_last_xp != run_state.xp or _hud_last_xp_next != run_state.xp_to_next or _hud_last_level != run_state.level:
		_hud_last_hp = run_state.hp
		_hud_last_max_hp = run_state.max_hp
		_hud_last_xp = run_state.xp
		_hud_last_xp_next = run_state.xp_to_next
		_hud_last_level = run_state.level
		if _hud.has_method("update_vitals"):
			_hud.call("update_vitals", run_state.hp, run_state.max_hp, float(run_state.xp), float(run_state.xp_to_next), run_state.level)

	var sec_int: int = int(floorf(run_state.elapsed_time))
	if _hud_force_dirty or _hud_last_sec != sec_int or _hud_last_wave != run_state.wave_index or _hud_last_kills != run_state.kills or _hud_last_gold != run_state.gold:
		_hud_last_sec = sec_int
		_hud_last_wave = run_state.wave_index
		_hud_last_kills = run_state.kills
		_hud_last_gold = run_state.gold
		if _hud.has_method("update_timer"):
			_hud.call("update_timer", run_state.elapsed_time, duration_sec, run_state.wave_index + 1, run_state.kills, run_state.gold)

	if _hud_force_dirty or _hud_last_objective != _objective_text:
		_hud_last_objective = _objective_text
		if _hud.has_method("update_objective"):
			_hud.call("update_objective", _objective_text)

	var do_10hz: bool = (_hud_tick_counter % 6) == 0
	_hud_tick_counter += 1
	if _hud_force_dirty or (do_10hz and (_hud_upg_last_level != run_state.level or _hud_last_upg_count != run_state.run_upgrade_levels.size() or _hud_last_evo_count != run_state.evolved_weapon_ids.size())):
		_hud_upg_last_level = run_state.level
		_hud_last_upg_count = run_state.run_upgrade_levels.size()
		_hud_last_evo_count = run_state.evolved_weapon_ids.size()
		var upg_hash: int = run_state.run_upgrade_levels.hash() ^ run_state.active_weapon_ids.hash() ^ run_state.evolved_weapon_ids.hash()
		if _hud_force_dirty or _hud_last_upgrades_hash != upg_hash:
			_hud_last_upgrades_hash = upg_hash
			if _hud.has_method("update_upgrades"):
				_hud.call("update_upgrades", _build_run_upgrade_summary(), run_state.active_weapon_ids)

	var refresh_skills_and_beacon: bool = _hud_force_dirty or do_10hz
	_hud_force_dirty = false
	if refresh_skills_and_beacon:
		if sam.has_method("get_defense_skill_states"):
			var skill_states: Dictionary = sam.call("get_defense_skill_states") as Dictionary
			if _hud.has_method("update_skill_pips"):
				_hud.call("update_skill_pips", skill_states)
	_update_mission_hud()


func apply_campaign_boss_scaling(boss: Node) -> void:
	if boss == null:
		return
	var diff_cfg: Dictionary = _get_difficulty_config()
	if boss.has_method("apply_difficulty_multipliers"):
		boss.call(
			"apply_difficulty_multipliers",
			float(diff_cfg.get("boss_hp_mult", 1.0)),
			float(diff_cfg.get("damage_mult", 1.0))
		)
	if boss.has_method("apply_campaign_multipliers"):
		var m_id: String = _get_mission_id()
		boss.call(
			"apply_campaign_multipliers",
			CampaignScaler.get_boss_hp_multiplier(m_id),
			CampaignScaler.get_enemy_damage_multiplier(m_id)
		)


func clear_enemies_except(keep_nodes: Array = []) -> void:
	if enemies_root == null:
		return
	for child: Node in enemies_root.get_children():
		if not is_instance_valid(child) or keep_nodes.has(child):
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


func setup_amoled_color_overlay(color_overlay_rect: ColorRect) -> ShaderMaterial:
	if color_overlay_rect == null:
		return null
	var cp: Node = _get_campaign_progress()
	var unlocked: bool = cp != null and cp.has_method("is_color_world_unlocked") and bool(cp.call("is_color_world_unlocked"))
	if ResourceLoader.exists(AMOLED_COLOR_SHADER_PATH):
		var sh := load(AMOLED_COLOR_SHADER_PATH) as Shader
		if sh != null:
			var mat := ShaderMaterial.new()
			mat.shader = sh
			mat.set_shader_parameter("color_amount", 1.0 if unlocked else 0.0)
			color_overlay_rect.material = mat
			color_overlay_rect.visible = not unlocked
			return mat
	color_overlay_rect.visible = false
	return null


func find_safe_pickup_position(desired_pos: Vector2) -> Vector2:
	var half: Vector2 = Vector2(
		maxf(48.0, _arena_playable_half.x - 64.0),
		maxf(48.0, _arena_playable_half.y - 64.0)
	)
	var clamped_base := Vector2(
		clampf(desired_pos.x, -half.x, half.x),
		clampf(desired_pos.y, -half.y, half.y)
	)
	var candidates: Array[Vector2] = [clamped_base]
	var sam_pos: Vector2 = sam.global_position if sam != null else clamped_base
	var offsets: Array[Vector2] = [
		Vector2(180.0, 0.0), Vector2(-180.0, 0.0),
		Vector2(0.0, 160.0), Vector2(0.0, -160.0),
		Vector2(140.0, 120.0), Vector2(-140.0, 120.0),
		Vector2(140.0, -120.0), Vector2(-140.0, -120.0),
		Vector2(96.0, 0.0), Vector2(-96.0, 0.0),
		Vector2(0.0, 96.0), Vector2(0.0, -96.0),
		Vector2.ZERO
	]
	for off: Vector2 in offsets:
		var cand: Vector2 = sam_pos + off
		cand.x = clampf(cand.x, -half.x, half.x)
		cand.y = clampf(cand.y, -half.y, half.y)
		candidates.append(cand)
	for cand: Vector2 in candidates:
		if not _is_point_in_obstacle(cand):
			return cand
	return Vector2(clampf(sam_pos.x, -half.x, half.x), clampf(sam_pos.y, -half.y, half.y))


func configure_galaxy_ai_companion_visual(companion: Node2D) -> void:
	if companion == null or not is_instance_valid(companion) or sam == null:
		return
	var has_drone_weapon: bool = sam.has_method("get_active_weapon_ids") and sam.get_active_weapon_ids().has("weapon_galaxy_ai_drone")
	if has_drone_weapon:
		var spr: Node = companion.get("sprite") if "sprite" in companion else companion.get_node_or_null("Sprite2D")
		if spr is CanvasItem:
			(spr as CanvasItem).visible = false
		var fb: Node = companion.get("fallback_visual") if "fallback_visual" in companion else companion.get_node_or_null("FallbackVisual")
		if fb is CanvasItem:
			(fb as CanvasItem).visible = false


func spawn_galaxy_pickup(sprite_path: String, pos: Vector2, glow_color: Color, on_collected: Callable, fallback_sprite_path: String = "res://assets/sprites/item_galaxy_s5.png") -> GalaxySPickup:
	var chosen_path: String = sprite_path if ResourceLoader.exists(sprite_path) else fallback_sprite_path
	var pickup := GALAXY_S_PICKUP_SCENE.instantiate() as GalaxySPickup
	if pickup == null:
		return null
	var parent_node: Node = pickups_root if pickups_root != null else self
	parent_node.add_child(pickup)
	pickup.global_position = find_safe_pickup_position(pos)
	pickup.setup(chosen_path, glow_color, "permanent_unlock")
	if on_collected.is_valid():
		pickup.collected.connect(on_collected)
	return pickup


func spawn_campaign_boss(boss_scene: PackedScene, pos: Vector2, boss_title: String, bgm_id: String = "") -> CampaignBossBase:
	if boss_scene == null:
		return null
	var boss := boss_scene.instantiate() as CampaignBossBase
	if boss == null:
		return null
	var parent_node: Node = enemies_root if enemies_root != null else (actors_root if actors_root != null else self)
	parent_node.add_child(boss)
	boss.global_position = pos
	boss.setup(sam, effects_root, _arena_playable_half)
	apply_campaign_boss_scaling(boss)
	if not bgm_id.is_empty():
		_play_bgm_safe(bgm_id)
	show_boss_warning(boss_title)
	if _hud != null and _hud.has_method("update_boss_bar"):
		_hud.call("update_boss_bar", true, boss_title, boss.hp, boss.max_hp)
	return boss


func update_hud_beacon(target_node: Node2D, label_text: String) -> void:
	if _hud == null or sam == null or not _hud.has_method("update_beacon_indicator"):
		return
	if target_node != null and is_instance_valid(target_node):
		var delta_vec: Vector2 = target_node.global_position - sam.global_position
		_hud.call("update_beacon_indicator", true, delta_vec.normalized(), delta_vec.length(), label_text)
	else:
		_hud.call("update_beacon_indicator", false, Vector2.RIGHT, 0.0, "")


func _play_sfx_safe(sfx_name: String, pitch_variance: float = 0.08) -> void:
	var audio_node: Node = get_node_or_null("/root/AudioManager")
	if audio_node != null and audio_node.has_method("play_sfx"):
		audio_node.call("play_sfx", sfx_name, pitch_variance)


func _play_bgm_safe(track_id: String) -> void:
	var audio_node: Node = get_node_or_null("/root/AudioManager")
	if audio_node != null and audio_node.has_method("play_bgm"):
		audio_node.call("play_bgm", track_id)


func show_boss_warning(boss_name: String = "") -> void:
	_play_sfx_safe("boss_warning", 0.0)
	if _boss_warning_overlay == null or not is_instance_valid(_boss_warning_overlay):
		_boss_warning_overlay = BOSS_WARNING_OVERLAY_SCENE.instantiate() as BossWarningOverlay
		add_child(_boss_warning_overlay)
	if _boss_warning_overlay != null:
		_boss_warning_overlay.trigger_warning(boss_name)
