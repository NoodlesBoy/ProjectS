class_name S3DanangBeachMission
extends MissionControllerBase

## Playable Mission S3: Bãi biển Mỹ Khê (Đà Nẵng) — Infinite Horizontal Scroll
## - Unbounded horizontal beach scroll with deterministic chunked sand tiles, wooden beach chairs,
##   swim rings, coconut palms, and breakable supply crates.
## - Playable Y span is exact 1100px (y in [-550, +550]); camera scrolls vertically at top/bottom
##   edges to reveal the sidewalk & 2-lane coastal road with moving traffic above, and animated
##   sunlit ocean waves lapping onto the wet sand below.
## - Spawns Galaxy S3 pickup (perm_s3_s_beam) -> unlocks Gươm S-Beam immediately mid-run.
## - Victory requires surviving mission_data.duration_sec AND collecting Galaxy S3 -> unlocks s4.

const S3_PICKUP_SCENE: PackedScene = preload("res://world/s3_beam_pickup.tscn")

const AMOLED_SHADER_PATH: String = "res://shaders/world_color_amoled.gdshader"
const BEACH_WAVES_SHADER_PATH: String = "res://shaders/beach_waves.gdshader"

const BEACH_FLOOR_TILE_PATH: String = "res://assets/tiles/dn_beach_floor_tile.png"
const BEACH_SIDEWALK_TILE_PATH: String = "res://assets/tiles/dn_beach_sidewalk_tile.png"
const BEACH_ROAD_TILE_PATH: String = "res://assets/tiles/dn_beach_road_tile.png"
const BEACH_SEA_TILE_PATH: String = "res://assets/tiles/dn_beach_sea_tile.png"

const PALM_PROP_PATH: String = "res://assets/sprites/dn_palm_prop.png"
const BEACH_CHAIR_PROP_PATH: String = "res://assets/sprites/dn_beach_chair_prop.png"
const SWIM_RING_PROP_PATH: String = "res://assets/sprites/dn_swim_ring_prop.png"
const VOLLEYBALL_NET_PROP_PATH: String = "res://assets/sprites/dn_volleyball_net_prop.png"
const VOLLEYBALL_PROP_PATH: String = "res://assets/sprites/dn_volleyball_prop.png"

const VEHICLE_CAR_PATH: String = "res://assets/sprites/dn_vehicle_car.png"
const VEHICLE_BUS_PATH: String = "res://assets/sprites/dn_vehicle_bus.png"
const VEHICLE_MOTO_PATH: String = "res://assets/sprites/dn_vehicle_moto.png"

const ITEM_GALAXY_S3_PATH: String = "res://assets/sprites/item_galaxy_s3.png"
const ITEM_S_BEAM_SWORD_PATH: String = "res://assets/sprites/item_s_beam_sword.png"

const BEAM_KILL_THRESHOLD: int = 20

const BEACH_HALF_Y: float = 550.0
const CAMERA_LIMIT_X: int = 10000000
const CAMERA_LIMIT_Y: int = 950

const CHUNK_TILE_COLS: int = 8
const CHUNK_WIDTH_PX: float = 512.0
const ACTIVE_CHUNK_RADIUS: int = 3
const FLOOR_ROW_MIN: int = -9
const FLOOR_ROW_MAX: int = 9

const BOUNDARY_WIDTH_PX: float = 4096.0
const BOUNDARY_THICKNESS_PX: float = 64.0
const BOUNDARY_CENTER_Y: float = BEACH_HALF_Y + BOUNDARY_THICKNESS_PX * 0.5 # 582.0 -> inner edge at exact +-550.0

const SCENIC_STRIP_WIDTH_PX: float = 2200.0
const TRAFFIC_WRAP_HALF_X: float = 960.0
const ENEMY_CULL_DIST_X: float = 1350.0

@onready var color_overlay_rect: ColorRect = $ColorFilterLayer/ColorOverlay

var _beam_spawned: bool = false
var _beam_collected: bool = false
var _beam_node: S3BeamPickup = null
var _color_shader_mat: ShaderMaterial = null

var _world_node: Node2D = null
var _top_boundary: StaticBody2D = null
var _bottom_boundary: StaticBody2D = null

var _upper_backdrop: Node2D = null
var _upper_verge: Polygon2D = null
var _road_strip: Sprite2D = null
var _sidewalk_strip: Sprite2D = null
var _road_tex_mult: float = 1.0
var _sw_tex_mult: float = 1.0
var _road_traffic_root: Node2D = null
var _traffic_vehicles: Array[Dictionary] = []

var _ocean_shore_sprite: Sprite2D = null
var _ocean_shader_mat: ShaderMaterial = null
var _wave_time: float = 0.0

var _has_floor_variants: bool = false
var _active_chunks: Dictionary = {} # int chunk_x -> Dictionary
var _depleted_breakables: Dictionary = {} # int chunk_x -> Dictionary[int slot_idx, bool]
var _current_center_chunk: int = 999999
var _scenery_built: bool = false

var _palm_tex: Texture2D = null
var _chair_tex: Texture2D = null
var _volleyball_net_tex: Texture2D = null
var _volleyball_tex: Texture2D = null
var _ring_tex: Texture2D = null


func _get_mission_id() -> String:
	return "s3"


func _get_bgm_track_id() -> String:
	return "combat_danang"


func _get_floor_tile_path() -> String:
	return BEACH_FLOOR_TILE_PATH


func _get_wall_tile_path() -> String:
	return ""


func _get_waves() -> Array[WaveData]:
	return CampaignCatalog.get_s3_waves()


func _get_initial_objective_text() -> String:
	return "Đẩy lùi dị vật Bãi biển Mỹ Khê và thu hồi Galaxy S3"


func _is_infinite_horizontal() -> bool:
	return true


func _apply_camera_limits() -> void:
	if sam != null and sam.camera != null:
		sam.camera.limit_left = -CAMERA_LIMIT_X
		sam.camera.limit_right = CAMERA_LIMIT_X
		sam.camera.limit_top = -CAMERA_LIMIT_Y
		sam.camera.limit_bottom = CAMERA_LIMIT_Y


func _on_mission_setup_visuals() -> void:
	_setup_color_shader()


func _on_mission_ready() -> void:
	_apply_camera_limits()
	if sam != null:
		var pl: Node = sam.get_node_or_null("NeoPointLight")
		if pl is PointLight2D:
			(pl as PointLight2D).energy = 0.0
	play_dialogue("dlg_s3_beach_intro")


func _build_tiled_arena(half: Vector2, floor_path: String, _wall_path: String) -> bool:
	if floor_tile_map == null:
		return false

	var floor_tex: Texture2D = load(floor_path) as Texture2D if ResourceLoader.exists(floor_path) else null
	if floor_tex == null:
		return false

	var tile_mult: int = 4 if floor_tex.get_width() >= 256 else 1
	var tex_tile_px: int = TILE_SIZE_PX * tile_mult
	var tile_sz: Vector2i = Vector2i(tex_tile_px, tex_tile_px)
	var ts := TileSet.new()
	ts.tile_size = tile_sz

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

	floor_tile_map.tile_set = ts
	var tile_scale: float = 1.0 / float(tile_mult)
	floor_tile_map.scale = Vector2(tile_scale, tile_scale)
	var tile_filter: CanvasItem.TextureFilter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if tile_mult > 1 else CanvasItem.TEXTURE_FILTER_NEAREST
	floor_tile_map.texture_filter = tile_filter
	floor_tile_map.clear()
	if wall_tile_map != null:
		wall_tile_map.scale = Vector2(tile_scale, tile_scale)
		wall_tile_map.texture_filter = tile_filter
		wall_tile_map.clear()

	_has_floor_variants = atlas_cols >= 2 and atlas_rows >= 2
	_arena_playable_half = Vector2(maxf(512.0, half.x), BEACH_HALF_Y)
	_depleted_breakables.clear()

	_ensure_scenery_and_boundaries()
	_sync_chunks_around_x(0.0, true)
	return true


func _build_mission_landmarks() -> void:
	_ensure_scenery_and_boundaries()
	if _active_chunks.is_empty():
		_sync_chunks_around_x(0.0, true)


func _ensure_scenery_and_boundaries() -> void:
	if _scenery_built:
		return
	_scenery_built = true
	_world_node = get_node_or_null("World") as Node2D
	if _world_node == null:
		_world_node = self

	_palm_tex = load(PALM_PROP_PATH) as Texture2D if ResourceLoader.exists(PALM_PROP_PATH) else null
	_chair_tex = load(BEACH_CHAIR_PROP_PATH) as Texture2D if ResourceLoader.exists(BEACH_CHAIR_PROP_PATH) else null
	_ring_tex = load(SWIM_RING_PROP_PATH) as Texture2D if ResourceLoader.exists(SWIM_RING_PROP_PATH) else null
	_volleyball_net_tex = load(VOLLEYBALL_NET_PROP_PATH) as Texture2D if ResourceLoader.exists(VOLLEYBALL_NET_PROP_PATH) else null
	_volleyball_tex = load(VOLLEYBALL_PROP_PATH) as Texture2D if ResourceLoader.exists(VOLLEYBALL_PROP_PATH) else null

	_build_vertical_boundaries()
	_build_upper_sidewalk_and_road()
	_build_lower_ocean_shoreline()


func _build_vertical_boundaries() -> void:
	_top_boundary = _create_horizontal_boundary("TopBeachBoundary", Vector2(0.0, -BOUNDARY_CENTER_Y))
	_bottom_boundary = _create_horizontal_boundary("BottomBeachBoundary", Vector2(0.0, BOUNDARY_CENTER_Y))


func _create_horizontal_boundary(node_name: String, center: Vector2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = node_name
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(BOUNDARY_WIDTH_PX, BOUNDARY_THICKNESS_PX)
	shape.shape = rect
	body.add_child(shape)

	_world_node.add_child(body)
	return body


func _build_upper_sidewalk_and_road() -> void:
	_upper_backdrop = Node2D.new()
	_upper_backdrop.name = "UpperBackdrop"
	_upper_backdrop.z_index = -9
	_world_node.add_child(_upper_backdrop)

	# Coastal palm park verge / upper shoulder above the road (y in [-1200, -834]) with cel-shaded lawn & stone curb
	_upper_verge = Polygon2D.new()
	_upper_verge.name = "UpperVerge"
	var hw: float = SCENIC_STRIP_WIDTH_PX * 0.5
	_upper_verge.polygon = PackedVector2Array([
		Vector2(-hw, -1200.0), Vector2(hw, -1200.0),
		Vector2(hw, -834.0), Vector2(-hw, -834.0)
	])
	_upper_verge.color = Color(0.22, 0.49, 0.31, 1.0)
	_upper_backdrop.add_child(_upper_verge)

	var verge_shade := Polygon2D.new()
	verge_shade.polygon = PackedVector2Array([
		Vector2(-hw, -1040.0), Vector2(hw, -1040.0),
		Vector2(hw, -860.0), Vector2(-hw, -860.0)
	])
	verge_shade.color = Color(0.28, 0.58, 0.36, 1.0)
	_upper_backdrop.add_child(verge_shade)

	var verge_curb := Polygon2D.new()
	verge_curb.polygon = PackedVector2Array([
		Vector2(-hw, -854.0), Vector2(hw, -854.0),
		Vector2(hw, -834.0), Vector2(-hw, -834.0)
	])
	verge_curb.color = Color(0.76, 0.78, 0.80, 1.0)
	_upper_backdrop.add_child(verge_curb)

	var verge_ink := Polygon2D.new()
	verge_ink.polygon = PackedVector2Array([
		Vector2(-hw, -858.0), Vector2(hw, -858.0),
		Vector2(hw, -854.0), Vector2(-hw, -854.0)
	])
	verge_ink.color = Color(0.10, 0.16, 0.18, 0.72)
	_upper_backdrop.add_child(verge_ink)

	# Stylized cel-shaded mown coastal park lawn bands along the upper grass strip
	for stripe_i: int in range(-18, 19, 2):
		var sx0: float = float(stripe_i) * 96.0
		var lawn_band := Polygon2D.new()
		lawn_band.polygon = PackedVector2Array([
			Vector2(sx0, -1040.0), Vector2(sx0 + 52.0, -1040.0),
			Vector2(sx0 + 18.0, -858.0), Vector2(sx0 - 34.0, -858.0)
		])
		lawn_band.color = Color(0.34, 0.66, 0.40, 0.55)
		_upper_backdrop.add_child(lawn_band)

	# 2-lane coastal asphalt road (y in [-834, -654], height 180px)
	var road_tex: Texture2D = load(BEACH_ROAD_TILE_PATH) as Texture2D if ResourceLoader.exists(BEACH_ROAD_TILE_PATH) else null
	_road_strip = Sprite2D.new()
	_road_strip.name = "RoadStrip"
	_road_strip.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_road_strip.centered = true
	_road_strip.position = Vector2(0.0, -744.0)
	if road_tex != null:
		var rh: float = float(road_tex.get_height())
		_road_tex_mult = maxf(1.0, rh / 180.0)
		_road_strip.texture = road_tex
		_road_strip.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if _road_tex_mult > 1.1 else CanvasItem.TEXTURE_FILTER_NEAREST
		_road_strip.region_enabled = true
		_road_strip.region_rect = Rect2(-hw * _road_tex_mult, 0.0, SCENIC_STRIP_WIDTH_PX * _road_tex_mult, rh)
		_road_strip.scale = Vector2(1.0 / _road_tex_mult, 180.0 / maxf(1.0, rh))
	_upper_backdrop.add_child(_road_strip)

	# Sidewalk promenade (vỉa hè) bordering the beach (y in [-654, -550], height 104px)
	var sw_tex: Texture2D = load(BEACH_SIDEWALK_TILE_PATH) as Texture2D if ResourceLoader.exists(BEACH_SIDEWALK_TILE_PATH) else null
	_sidewalk_strip = Sprite2D.new()
	_sidewalk_strip.name = "SidewalkStrip"
	_sidewalk_strip.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_sidewalk_strip.centered = true
	_sidewalk_strip.position = Vector2(0.0, -602.0)
	if sw_tex != null:
		var swh: float = float(sw_tex.get_height())
		_sw_tex_mult = maxf(1.0, swh / 104.0)
		_sidewalk_strip.texture = sw_tex
		_sidewalk_strip.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if _sw_tex_mult > 1.1 else CanvasItem.TEXTURE_FILTER_NEAREST
		_sidewalk_strip.region_enabled = true
		_sidewalk_strip.region_rect = Rect2(-hw * _sw_tex_mult, 0.0, SCENIC_STRIP_WIDTH_PX * _sw_tex_mult, swh)
		_sidewalk_strip.scale = Vector2(1.0 / _sw_tex_mult, 104.0 / maxf(1.0, swh))
	_upper_backdrop.add_child(_sidewalk_strip)

	# Visual-only ambient vehicles on the 2 road lanes (ZERO CollisionObject2D!)
	_road_traffic_root = Node2D.new()
	_road_traffic_root.name = "RoadTraffic"
	_road_traffic_root.z_index = -8
	_world_node.add_child(_road_traffic_root)

	var car_tex: Texture2D = load(VEHICLE_CAR_PATH) as Texture2D if ResourceLoader.exists(VEHICLE_CAR_PATH) else null
	var bus_tex: Texture2D = load(VEHICLE_BUS_PATH) as Texture2D if ResourceLoader.exists(VEHICLE_BUS_PATH) else null
	var moto_tex: Texture2D = load(VEHICLE_MOTO_PATH) as Texture2D if ResourceLoader.exists(VEHICLE_MOTO_PATH) else null

	var vehicle_specs: Array[Dictionary] = [
		{"tex": bus_tex, "w": 232.0, "x": -620.0, "y": -794.0, "speed": -142.0, "scale": 1.05},
		{"tex": car_tex, "w": 166.0, "x": -110.0, "y": -794.0, "speed": -185.0, "scale": 1.0},
		{"tex": moto_tex, "w": 92.0, "x": 380.0, "y": -790.0, "speed": -210.0, "scale": 1.05},
		{"tex": car_tex, "w": 166.0, "x": 790.0, "y": -794.0, "speed": -172.0, "scale": 1.0},
		{"tex": car_tex, "w": 166.0, "x": -740.0, "y": -704.0, "speed": 168.0, "scale": 1.0},
		{"tex": moto_tex, "w": 92.0, "x": -220.0, "y": -704.0, "speed": 215.0, "scale": 1.05},
		{"tex": bus_tex, "w": 232.0, "x": 260.0, "y": -704.0, "speed": 136.0, "scale": 1.05},
		{"tex": moto_tex, "w": 92.0, "x": 720.0, "y": -704.0, "speed": 198.0, "scale": 1.05}
	]
	_traffic_vehicles.clear()
	for i: int in range(vehicle_specs.size()):
		var spec: Dictionary = vehicle_specs[i]
		var spr := Sprite2D.new()
		spr.name = "Vehicle_%d" % i
		var vtex: Texture2D = spec["tex"] as Texture2D
		spr.texture = vtex
		var spd: float = float(spec["speed"])
		var scl: float = float(spec["scale"])
		var target_w: float = float(spec["w"])
		if vtex != null and vtex.get_width() > 0:
			var vs: float = scl * (target_w / float(vtex.get_width()))
			spr.scale = Vector2(vs, vs)
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if vtex.get_width() >= 96 else CanvasItem.TEXTURE_FILTER_NEAREST
		else:
			spr.scale = Vector2(scl, scl)
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.flip_h = spd < 0.0
		var wx: float = float(spec["x"])
		var ly: float = float(spec["y"])
		spr.position = Vector2(wx, ly)
		_road_traffic_root.add_child(spr)
		_traffic_vehicles.append({
			"sprite": spr,
			"world_x": wx,
			"lane_y": ly,
			"speed": spd
		})


func _build_lower_ocean_shoreline() -> void:
	var sea_tex: Texture2D = load(BEACH_SEA_TILE_PATH) as Texture2D if ResourceLoader.exists(BEACH_SEA_TILE_PATH) else null
	_ocean_shore_sprite = Sprite2D.new()
	_ocean_shore_sprite.name = "OceanShore"
	_ocean_shore_sprite.z_index = -8
	_ocean_shore_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ocean_shore_sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_ocean_shore_sprite.centered = true
	var rect_h: float = 540.0
	_ocean_shore_sprite.position = Vector2(0.0, 532.0 + rect_h * 0.5) # spans y in [532, 1072]

	if sea_tex != null:
		_ocean_shore_sprite.texture = sea_tex
		_ocean_shore_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if sea_tex.get_width() >= 256 else CanvasItem.TEXTURE_FILTER_NEAREST
		_ocean_shore_sprite.scale = Vector2(
			SCENIC_STRIP_WIDTH_PX / maxf(1.0, float(sea_tex.get_width())),
			rect_h / maxf(1.0, float(sea_tex.get_height()))
		)

	if ResourceLoader.exists(BEACH_WAVES_SHADER_PATH):
		var sh := load(BEACH_WAVES_SHADER_PATH) as Shader
		if sh != null:
			_ocean_shader_mat = ShaderMaterial.new()
			_ocean_shader_mat.shader = sh
			_ocean_shader_mat.set_shader_parameter("wave_phase", 0.0)
			_ocean_shader_mat.set_shader_parameter("world_x_offset", 0.0)
			_ocean_shader_mat.set_shader_parameter("rect_width_px", SCENIC_STRIP_WIDTH_PX)
			_ocean_shader_mat.set_shader_parameter("rect_height_px", rect_h)
			_ocean_shore_sprite.material = _ocean_shader_mat

	_world_node.add_child(_ocean_shore_sprite)


func _sync_chunks_around_x(center_x: float, force: bool) -> void:
	var target_chunk: int = floori(center_x / CHUNK_WIDTH_PX)
	if not force and target_chunk == _current_center_chunk:
		return
	_current_center_chunk = target_chunk

	var min_cx: int = target_chunk - ACTIVE_CHUNK_RADIUS
	var max_cx: int = target_chunk + ACTIVE_CHUNK_RADIUS

	var to_remove: Array[int] = []
	for existing_cx_var: Variant in _active_chunks.keys():
		var existing_cx: int = int(existing_cx_var)
		if existing_cx < min_cx or existing_cx > max_cx:
			to_remove.append(existing_cx)

	var changed: bool = false
	for cx_rem: int in to_remove:
		_unload_chunk(cx_rem)
		changed = true

	for cx_add: int in range(min_cx, max_cx + 1):
		if not _active_chunks.has(cx_add):
			_load_chunk(cx_add)
			changed = true

	if changed:
		_rebuild_active_obstacle_arrays()


func _load_chunk(cx: int) -> void:
	var start_col: int = cx * CHUNK_TILE_COLS
	if floor_tile_map != null:
		for local_col: int in range(CHUNK_TILE_COLS):
			var gx: int = start_col + local_col
			for gy: int in range(FLOOR_ROW_MIN, FLOOR_ROW_MAX + 1):
				var coord: Vector2i = _pick_beach_sand_tile(gx, gy) if _has_floor_variants else Vector2i.ZERO
				floor_tile_map.set_cell(Vector2i(gx, gy), 0, coord)

	var chunk_obs_nodes: Array[Node2D] = []
	var chunk_breakables: Array[Node2D] = []
	var chunk_obs_rects: Array[Rect2] = []
	var chunk_col_rects: Array[Rect2] = []

	var rng := RandomNumberGenerator.new()
	var seed_hash: int = hash("s3_beach_chunk_%d" % cx)
	rng.seed = maxi(1, int(absi(seed_hash)))

	# Deterministic permutation of the 5 beach obstacles:
	# 0 = wooden beach chair, 1 = swim ring, 2 = larger coconut palm, 3 = volleyball net, 4 = volleyball
	var types: Array[int] = [0, 1, 2, 3, 4]
	for idx: int in range(types.size() - 1, 0, -1):
		var swap_i: int = rng.randi_range(0, idx)
		var tmp: int = types[idx]
		types[idx] = types[swap_i]
		types[swap_i] = tmp

	var placed_centers: Array[Vector2] = []
	var chunk_origin_x: float = float(cx) * CHUNK_WIDTH_PX

	for obs_type: int in types:
		var obs_size: Vector2 = Vector2(76.0, 72.0)
		var obs_tex: Texture2D = _palm_tex
		var fallback_col := Color(0.18, 0.68, 0.28, 1.0)
		if obs_type == 0:
			obs_size = Vector2(74.0, 56.0)
			obs_tex = _chair_tex
			fallback_col = Color(0.72, 0.46, 0.24, 1.0)
		elif obs_type == 1:
			obs_size = Vector2(54.0, 52.0)
			obs_tex = _ring_tex
			fallback_col = Color(0.95, 0.45, 0.25, 1.0)
		elif obs_type == 3:
			obs_size = Vector2(160.0, 48.0)
			obs_tex = _volleyball_net_tex
			fallback_col = Color(0.95, 0.92, 0.35, 1.0)
		elif obs_type == 4:
			obs_size = Vector2(34.0, 34.0)
			obs_tex = _volleyball_tex
			fallback_col = Color(0.96, 0.96, 0.98, 1.0)

		for _attempt: int in range(18):
			var cand := Vector2(
				chunk_origin_x + rng.randf_range(76.0, CHUNK_WIDTH_PX - 76.0),
				rng.randf_range(-445.0, 445.0)
			)
			# Keep central spawn plaza symmetric around (0,0) across chunks -1 and 0
			if absf(cand.x) < 260.0 and absf(cand.y) < 160.0:
				continue
			var too_close: bool = false
			for prev: Vector2 in placed_centers:
				if cand.distance_to(prev) < 225.0:
					too_close = true
					break
			if too_close:
				continue

			placed_centers.append(cand)
			var body: StaticBody2D = _create_chunk_obstacle_node(cand, obs_size, obs_tex, fallback_col)
			if body != null:
				chunk_obs_nodes.append(body)
				chunk_obs_rects.append(Rect2(cand - obs_size * 0.5 - Vector2(28.0, 28.0), obs_size + Vector2(56.0, 56.0)))
				chunk_col_rects.append(Rect2(cand - obs_size * 0.5, obs_size))
			break

	# Spawn 1-2 breakable energy crates per chunk away from obstacles and spawn plaza
	var brk_count: int = rng.randi_range(1, 2)
	for b_idx: int in range(brk_count):
		for _attempt: int in range(10):
			var bpos := Vector2(
				chunk_origin_x + rng.randf_range(64.0, CHUNK_WIDTH_PX - 64.0),
				rng.randf_range(-430.0, 430.0)
			)
			if absf(bpos.x) < 240.0 and absf(bpos.y) < 150.0:
				continue
			var clear: bool = true
			for prev: Vector2 in placed_centers:
				if bpos.distance_to(prev) < 135.0:
					clear = false
					break
			if clear:
				if not _is_chunk_breakable_depleted(cx, b_idx):
					var prop: BreakableProp = _spawn_breakable_prop(bpos)
					if prop != null:
						prop.broken.connect(_on_s3_chunk_breakable_broken.bind(cx, b_idx))
						chunk_breakables.append(prop)
				break

	_active_chunks[cx] = {
		"obs_nodes": chunk_obs_nodes,
		"breakables": chunk_breakables,
		"obs_rects": chunk_obs_rects,
		"col_rects": chunk_col_rects
	}


func _is_chunk_breakable_depleted(cx: int, slot_idx: int) -> bool:
	if not _depleted_breakables.has(cx):
		return false
	var slots: Dictionary = _depleted_breakables[cx] as Dictionary
	return bool(slots.get(slot_idx, false))


func _on_s3_chunk_breakable_broken(_world_pos: Vector2, cx: int, slot_idx: int) -> void:
	if not _depleted_breakables.has(cx):
		_depleted_breakables[cx] = {}
	var slots: Dictionary = _depleted_breakables[cx] as Dictionary
	slots[slot_idx] = true


func _unload_chunk(cx: int) -> void:
	var start_col: int = cx * CHUNK_TILE_COLS
	if floor_tile_map != null:
		for local_col: int in range(CHUNK_TILE_COLS):
			var gx: int = start_col + local_col
			for gy: int in range(FLOOR_ROW_MIN, FLOOR_ROW_MAX + 1):
				floor_tile_map.erase_cell(Vector2i(gx, gy))

	if not _active_chunks.has(cx):
		return
	var chunk_data: Dictionary = _active_chunks[cx] as Dictionary
	for obs: Variant in chunk_data.get("obs_nodes", []):
		if is_instance_valid(obs) and obs is Node:
			var obs_node := obs as Node
			if obs_node.get_parent() != null:
				obs_node.get_parent().remove_child(obs_node)
			obs_node.queue_free()
	for prop: Variant in chunk_data.get("breakables", []):
		if is_instance_valid(prop) and prop is Node:
			var prop_node := prop as Node
			if prop_node.get_parent() != null:
				prop_node.get_parent().remove_child(prop_node)
			prop_node.queue_free()
	_active_chunks.erase(cx)


func _rebuild_active_obstacle_arrays() -> void:
	# Mutate arrays in-place so active EnemyBase references stay synchronized
	_obstacle_rects.clear()
	_collision_obstacles.clear()
	var keys: Array = _active_chunks.keys()
	keys.sort()
	for cx_var: Variant in keys:
		var chunk_data: Dictionary = _active_chunks[cx_var] as Dictionary
		for r_obs: Variant in chunk_data.get("obs_rects", []):
			if r_obs is Rect2:
				_obstacle_rects.append(r_obs as Rect2)
		for r_col: Variant in chunk_data.get("col_rects", []):
			if r_col is Rect2:
				_collision_obstacles.append(r_col as Rect2)


func _create_chunk_obstacle_node(center: Vector2, size: Vector2, tex: Texture2D, fallback_col: Color) -> StaticBody2D:
	if obstacles_root == null:
		return null
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	body.add_child(shape)
	var is_palm: bool = (tex != null and tex == _palm_tex)
	var is_net: bool = (tex != null and tex == _volleyball_net_tex)
	if is_palm:
		ContactShadow.attach(body, 36.0, 13.0, size.y * 0.34, 0.50)
	elif is_net:
		# Subtle slim bar shadow under the net posts instead of a heavy dark oval blob!
		ContactShadow.attach(body, size.x * 0.44, 5.5, size.y * 0.36, 0.24)
	else:
		ContactShadow.attach(body, size.x * 0.50, size.y * 0.26, size.y * 0.40, 0.48)

	if tex != null:
		var spr := Sprite2D.new()
		spr.texture = tex
		var target_h: float = float(tex.get_height())
		if tex == _palm_tex:
			target_h = 264.0
		elif tex == _chair_tex:
			target_h = 94.0
		elif tex == _ring_tex:
			target_h = 62.0
		elif tex == _volleyball_net_tex:
			target_h = 148.0
		elif tex == _volleyball_tex:
			target_h = 32.0
		var sf: float = target_h / maxf(16.0, float(tex.get_height()))
		spr.scale = Vector2(sf, sf)
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if (tex.get_height() >= 72 or sf < 0.8) else CanvasItem.TEXTURE_FILTER_NEAREST
		var visual_h: float = float(tex.get_height()) * sf
		if visual_h > size.y:
			spr.position.y = -(visual_h - size.y) * 0.44
		body.add_child(spr)
	else:
		var hx: float = size.x * 0.5
		var hy: float = size.y * 0.5
		var visual := Polygon2D.new()
		visual.polygon = PackedVector2Array([
			Vector2(-hx, -hy), Vector2(hx, -hy), Vector2(hx, hy), Vector2(-hx, hy)
		])
		visual.color = fallback_col
		body.add_child(visual)

	obstacles_root.add_child(body)
	return body


func _pick_beach_sand_tile(gx: int, gy: int) -> Vector2i:
	# dn_beach_floor_tile.png 2x2 atlas:
	# (0,0) clean sand | (1,0) shells/pebbles | (0,1) sand swirl | (1,1) wooden boardwalk (excluded)
	var h: int = absi((gx * 73856093) ^ (gy * 19349663) ^ ((gx + gy) * 83492791)) % 100
	if absi(gx) <= 2 and absi(gy) <= 2:
		return Vector2i(1, 0) if h < 8 else Vector2i(0, 0)
	if h < 76:
		return Vector2i(0, 0)
	elif h < 90:
		return Vector2i(1, 0)
	else:
		return Vector2i(0, 1)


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


func _on_mission_pre_grid_physics(_delta: float) -> void:
	var sam_x: float = sam.global_position.x if (sam != null and is_instance_valid(sam)) else 0.0
	_sync_chunks_around_x(sam_x, false)
	_cull_far_offscreen_enemies(sam_x)


func _on_mission_physics_process(delta: float) -> void:
	var sam_x: float = sam.global_position.x if (sam != null and is_instance_valid(sam)) else 0.0
	_sync_chunks_around_x(sam_x, false)
	_update_boundaries_and_scenery(sam_x, delta)
	_update_traffic(sam_x, delta)
	_check_beam_pickup_trigger()


func _update_boundaries_and_scenery(sam_x: float, delta: float) -> void:
	if _top_boundary != null and is_instance_valid(_top_boundary):
		_top_boundary.position.x = sam_x
	if _bottom_boundary != null and is_instance_valid(_bottom_boundary):
		_bottom_boundary.position.x = sam_x

	var hw: float = SCENIC_STRIP_WIDTH_PX * 0.5
	if _upper_verge != null and is_instance_valid(_upper_verge):
		_upper_verge.position.x = sam_x
	if _road_strip != null and is_instance_valid(_road_strip):
		_road_strip.position.x = sam_x
		if _road_strip.region_enabled:
			var r: Rect2 = _road_strip.region_rect
			r.position.x = (sam_x - hw) * _road_tex_mult
			_road_strip.region_rect = r
	if _sidewalk_strip != null and is_instance_valid(_sidewalk_strip):
		_sidewalk_strip.position.x = sam_x
		if _sidewalk_strip.region_enabled:
			var sr: Rect2 = _sidewalk_strip.region_rect
			sr.position.x = (sam_x - hw) * _sw_tex_mult
			_sidewalk_strip.region_rect = sr

	_wave_time += delta
	if _ocean_shore_sprite != null and is_instance_valid(_ocean_shore_sprite):
		_ocean_shore_sprite.position.x = sam_x
	if _ocean_shader_mat != null:
		_ocean_shader_mat.set_shader_parameter("wave_phase", _wave_time)
		_ocean_shader_mat.set_shader_parameter("world_x_offset", sam_x)


func _update_traffic(sam_x: float, delta: float) -> void:
	var span: float = TRAFFIC_WRAP_HALF_X * 2.0
	for v: Dictionary in _traffic_vehicles:
		var spr_var: Variant = v.get("sprite", null)
		if not is_instance_valid(spr_var) or not (spr_var is Sprite2D):
			continue
		var spr: Sprite2D = spr_var as Sprite2D
		var wx: float = float(v.get("world_x", 0.0)) + float(v.get("speed", 0.0)) * delta
		var rel_x: float = fposmod((wx - sam_x) + TRAFFIC_WRAP_HALF_X, span) - TRAFFIC_WRAP_HALF_X
		wx = sam_x + rel_x
		v["world_x"] = wx
		spr.position = Vector2(wx, float(v.get("lane_y", -744.0)))


func _cull_far_offscreen_enemies(sam_x: float) -> void:
	if enemies_root == null:
		return
	for child: Node in enemies_root.get_children():
		if not is_instance_valid(child) or not (child is EnemyBase):
			continue
		var eb := child as EnemyBase
		if not eb.is_alive():
			continue
		if absf(eb.global_position.x - sam_x) > ENEMY_CULL_DIST_X:
			if eb.is_elite():
				_relocate_offscreen_elite(eb)
			else:
				eb.release_to_pool()


func _relocate_offscreen_elite(eb: EnemyBase) -> void:
	var vis_rect: Rect2 = _get_visible_world_rect()
	var excl: Rect2 = vis_rect.grow(SPAWN_OFFSCREEN_MARGIN)
	var half_y: float = maxf(64.0, _arena_playable_half.y - 48.0)
	var prefer_dir: float = 0.0
	if sam != null and is_instance_valid(sam):
		if sam.velocity.x > 10.0:
			prefer_dir = 1.0
		elif sam.velocity.x < -10.0:
			prefer_dir = -1.0
	if prefer_dir != 0.0:
		var band_x: float = excl.end.x if prefer_dir > 0.0 else (excl.position.x - SPAWN_BAND_DEPTH)
		for _attempt: int in range(12):
			var cand := Vector2(
				_rng.randf_range(band_x, band_x + SPAWN_BAND_DEPTH),
				_rng.randf_range(-half_y, half_y)
			)
			if not vis_rect.grow(SPAWN_OFFSCREEN_MARGIN * 0.5).has_point(cand) and not _is_point_in_obstacle(cand):
				eb.global_position = cand
				return
	var pos: Vector2 = _find_safe_spawn_position()
	pos.y = clampf(pos.y, -half_y, half_y)
	eb.global_position = pos


func _check_beam_pickup_trigger() -> void:
	if _beam_spawned or mission_data == null or run_state == null:
		return
	if run_state.elapsed_time >= mission_data.antenna_spawn_time or run_state.kills >= BEAM_KILL_THRESHOLD:
		_spawn_beam_pickup()


func _spawn_beam_pickup() -> void:
	if _beam_spawned:
		return
	_beam_spawned = true
	var sam_pos: Vector2 = sam.global_position if (sam != null and is_instance_valid(sam)) else Vector2.ZERO
	var best_pos: Vector2 = Vector2(sam_pos.x + 620.0, 0.0)
	var candidate_offsets: Array[Vector2] = [
		Vector2(620.0, -240.0),
		Vector2(620.0, 240.0),
		Vector2(-620.0, -240.0),
		Vector2(-620.0, 240.0),
		Vector2(520.0, 0.0),
		Vector2(-520.0, 0.0),
		Vector2(700.0, -340.0),
		Vector2(-700.0, 340.0)
	]
	for off: Vector2 in candidate_offsets:
		var cand := Vector2(sam_pos.x + off.x, clampf(off.y, -420.0, 420.0))
		if not _is_point_in_obstacle(cand):
			best_pos = cand
			break

	_beam_node = S3_PICKUP_SCENE.instantiate() as S3BeamPickup
	var parent_node: Node = pickups_root if pickups_root != null else self
	parent_node.add_child(_beam_node)
	_beam_node.global_position = best_pos
	_beam_node.collected.connect(_on_s3_beam_collected)

	_play_sfx_safe("beacon_alert", 0.0)
	_objective_text = "Thu hồi Galaxy S3 theo chỉ hướng!"
	_update_mission_hud()


func _on_s3_beam_collected() -> void:
	if _mission_ended or _beam_collected:
		return
	var pickup_pos: Vector2 = _beam_node.global_position if (_beam_node != null and is_instance_valid(_beam_node)) else (sam.global_position if sam != null else Vector2.ZERO)
	_beam_collected = true
	_beam_node = null

	var cp: Node = _get_campaign_progress()
	var newly_claimed: bool = false
	if cp != null and cp.has_method("claim_permanent_upgrade"):
		newly_claimed = bool(cp.call("claim_permanent_upgrade", "perm_s3_s_beam", "s3_galaxy_s3_s_beam"))

	if run_state != null:
		run_state.unlock_weapon("weapon_s_beam")
	if sam != null:
		sam.refresh_unlocked_weapons()
	refresh_player_loadout()

	if newly_claimed:
		_newly_unlocked_perm_id = "perm_s3_s_beam"
		_objective_text = "Gươm S-Beam đã kích hoạt! Sống sót hết đợt tấn công!"
	else:
		_objective_text = "Gươm S-Beam đã đồng bộ! Sống sót hết đợt tấn công!"

	var on_done: Callable = (func() -> void: play_dialogue("dlg_s3_s_beam_unlock")) if newly_claimed else Callable()
	show_item_acquire_showcase(
		pickup_pos,
		ITEM_GALAXY_S3_PATH,
		"",
		"Galaxy S3",
		"Sức mạnh S Beam thức tỉnh, kết nối chỉ bằng một cú chạm. Biết lắng nghe qua S Voice, thấu hiểu ánh nhìn với Smart Stay, khai mở kỷ nguyên kết nối mới.",
		Color(0.28, 0.92, 1.0, 1.0),
		on_done,
		ITEM_S_BEAM_SWORD_PATH,
		"S-Beam chia sẻ siêu nhanh. Bạn unlock vũ khí mới"
	)


func _check_victory_condition() -> void:
	if _mission_ended or mission_data == null or run_state == null:
		return
	if run_state.elapsed_time >= mission_data.duration_sec:
		if not _beam_spawned:
			_spawn_beam_pickup()
		if _beam_collected and _active_modal.is_empty() and _pending_showcases.is_empty() and _pending_dialogue_id.is_empty():
			clear_all_combat_hazards()
			_clear_remaining_enemies()
			_complete_mission_victory()
		elif not _beam_collected:
			_objective_text = "Nhặt Galaxy S3 để hoàn thành màn S3!"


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
	if _beam_node != null and is_instance_valid(_beam_node):
		var delta_beam: Vector2 = _beam_node.global_position - sam.global_position
		_hud.call("update_beacon_indicator", true, delta_beam.normalized(), delta_beam.length(), "Galaxy S3")
	else:
		_hud.call("update_beacon_indicator", false, Vector2.RIGHT, 0.0, "")
