class_name S5DragonBridgeMission
extends MissionControllerBase

## Playable Mission S5: Cầu Rồng Sông Hàn (Đà Nẵng)
## - Bounded vertical Cầu Rồng layout with left/right terracotta sidewalks, vertical golden railings,
##   and shimmering Han River water flanking both left and right sides.
## - Two one-way asphalt road lanes (left lane downward +Y, right lane upward -Y) separated by a
##   crossable brick & golden-spine central median with sparse Cầu Rồng landmarks.
## - Periodic telegraphed one-way traffic hazards (moto, car, tourist bus) on both lanes.
## - Spawns Galaxy S5 pickup (perm_s5_ip67 -> Giáp thân IP67: +1 armor, +20 max HP).
## - Spawns Thủ Lĩnh Cầu Rồng (DragonBridgeBoss) at mission_data.duration_sec -> victory unlocks s6.

const S5_PICKUP_SCENE: PackedScene = preload("res://world/s5_ip67_armor.tscn")
const DRAGON_BOSS_SCENE: PackedScene = preload("res://actors/bosses/dragon_bridge_boss.tscn")

const AMOLED_SHADER_PATH: String = "res://shaders/world_color_amoled.gdshader"
const HAN_RIVER_SHADER_PATH: String = "res://shaders/han_river_flow.gdshader"
const BRIDGE_FLOOR_TILE_PATH: String = "res://assets/tiles/dn_bridge_floor_tile.png"
const BRIDGE_WALL_TILE_PATH: String = "res://assets/tiles/dn_bridge_wall_tile.png"
const HAN_RIVER_TILE_PATH: String = "res://assets/tiles/dn_han_river_tile.png"
const S5_SIDEWALK_TILE_PATH: String = "res://assets/tiles/dn_s5_sidewalk_tile.png"
const S5_ROAD_TILE_PATH: String = "res://assets/tiles/dn_s5_road_tile.png"
const S5_MEDIAN_TILE_PATH: String = "res://assets/tiles/dn_s5_median_tile.png"
const S5_DRAGON_ARCH_BODY_PATH: String = "res://assets/sprites/dn_s5_dragon_body_arch.png"
const DRAGON_ARCH_PROP_PATH: String = "res://assets/sprites/dn_dragon_arch_prop.png"
const DRAGON_HEAD_PROP_PATH: String = "res://assets/sprites/dn_dragon_head_prop.png"
const BRIDGE_LAMP_PROP_PATH: String = "res://assets/sprites/dn_bridge_lamp_prop.png"
const ITEM_GALAXY_S5_PATH: String = "res://assets/sprites/item_galaxy_s5.png"
const ITEM_S5_ARMOR_PATH: String = "res://assets/sprites/item_s5_armor.png"

const ARMOR_KILL_THRESHOLD: int = 26
const SIDE_BORDER_CAMERA_PX: int = 320
const END_BORDER_CAMERA_PX: int = 192
const CHUNK_HEIGHT_PX: float = 640.0
const ACTIVE_CHUNK_RADIUS: int = 3
const DRAGON_PERIOD_Y: float = 720.0
const DRAGON_PIER_OFFSET_Y: float = 360.0
const MEDIAN_HALF_W: float = 52.0
const SIDEWALK_INNER_X: float = 396.0
const LANE_LEFT: int = 0
const LANE_RIGHT: int = 1
const LEFT_SUBLANES: Array[float] = [-304.0, -136.0]
const RIGHT_SUBLANES: Array[float] = [136.0, 304.0]
const VEHICLE_KINDS: Array[String] = ["moto", "car", "bus"]
const DEFAULT_TELEGRAPH_SEC: float = 1.15
const INITIAL_LEFT_TRAFFIC_DELAY: float = 3.2
const INITIAL_RIGHT_TRAFFIC_DELAY: float = 4.6

@onready var color_overlay_rect: ColorRect = $ColorFilterLayer/ColorOverlay

var _armor_spawned: bool = false
var _armor_collected: bool = false
var _armor_node: S5Ip67Armor = null
var _dragon_boss: DragonBridgeBoss = null
var _boss_spawned: bool = false
var _boss_defeated: bool = false
var _victory_dialogue_done: bool = false
var _pending_boss_dialogue: bool = false
var _pending_victory_dialogue: bool = false
var _color_shader_mat: ShaderMaterial = null
var _rain_overlay: Node2D = null
var _bridge_deck_overlay: Node2D = null
var _dragon_arch_overlay: Node2D = null
var _river_left_sprite: Sprite2D = null
var _river_right_sprite: Sprite2D = null
var _river_shader_mat: ShaderMaterial = null
var _traffic_enabled: bool = true
var _left_lane_timer: float = INITIAL_LEFT_TRAFFIC_DELAY
var _right_lane_timer: float = INITIAL_RIGHT_TRAFFIC_DELAY
var _traffic_seq: int = 0
var _active_chunk_center: int = 999999
var _loaded_chunks: Dictionary = {}
var _chunk_obstacles: Dictionary = {}
var _has_river_variants: bool = false
var _wall_alt_left: int = 0
var _wall_alt_right: int = 0

var _armor_landmarks: Array[Vector2] = [
	Vector2(-220.0, -440.0),
	Vector2(220.0, -440.0),
	Vector2(-220.0, 440.0),
	Vector2(220.0, 440.0)
]


class BridgeRainOverlay extends Node2D:
	var target_sam: Node2D = null
	var _time: float = 0.0
	var _drops: Array[Vector3] = []

	func _ready() -> void:
		z_index = 8
		var rng := RandomNumberGenerator.new()
		rng.seed = 20250505
		for i: int in range(44):
			_drops.append(Vector3(
				rng.randf_range(-420.0, 420.0),
				rng.randf_range(-620.0, 620.0),
				rng.randf_range(0.75, 1.35)
			))

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _draw() -> void:
		var cp: Node = get_node_or_null("/root/CampaignProgress")
		var reduce_flash: bool = false
		if cp != null:
			var cp_settings: Variant = cp.get("settings")
			if cp_settings is Dictionary:
				var raw_rf: Variant = (cp_settings as Dictionary).get("reduce_flash", false)
				if typeof(raw_rf) == TYPE_BOOL:
					reduce_flash = bool(raw_rf)
		var origin: Vector2 = target_sam.global_position if (target_sam != null and is_instance_valid(target_sam)) else Vector2.ZERO
		var count: int = 16 if reduce_flash else _drops.size()
		var alpha: float = 0.14 if reduce_flash else 0.28
		var col := Color(0.56, 0.86, 1.0, alpha)
		for i: int in range(count):
			var d: Vector3 = _drops[i]
			var sy: float = fmod(d.y + _time * 420.0 * d.z + 620.0, 1240.0) - 620.0
			var sx: float = fmod(d.x - _time * 95.0 * d.z + 420.0, 840.0) - 420.0
			var p0: Vector2 = Vector2(origin.x + sx, origin.y + sy)
			# Smooth sleek cel-shaded diagonal rain streak (zero blocky pixel steps!)
			draw_line(p0, p0 + Vector2(-4.5, 16.0), col, 1.35, true)


class BridgeDeckOverlay extends Node2D:
	var deck_half: Vector2 = Vector2(448.0, 1280.0)
	var median_half_w: float = 52.0
	var sidewalk_inner_x: float = 396.0
	var center_y: float = 0.0
	var sidewalk_tex: Texture2D = null
	var road_tex: Texture2D = null
	var median_tex: Texture2D = null

	func _ready() -> void:
		z_index = -9
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		if ResourceLoader.exists(S5_SIDEWALK_TILE_PATH):
			sidewalk_tex = load(S5_SIDEWALK_TILE_PATH) as Texture2D
		if ResourceLoader.exists(S5_ROAD_TILE_PATH):
			road_tex = load(S5_ROAD_TILE_PATH) as Texture2D
		if ResourceLoader.exists(S5_MEDIAN_TILE_PATH):
			median_tex = load(S5_MEDIAN_TILE_PATH) as Texture2D

	func _draw() -> void:
		var half_span: float = 1920.0
		var y_top: float = snappedf(center_y - half_span, 128.0)
		var y_bot: float = snappedf(center_y + half_span, 128.0)
		var span_h: float = y_bot - y_top

		# Subtle river shadow bands flanking the bridge structure
		var river_edge_x: float = deck_half.x + 64.0
		draw_rect(Rect2(-river_edge_x - 26.0, y_top, 26.0, span_h), Color(0.02, 0.04, 0.08, 0.45))
		draw_rect(Rect2(river_edge_x, y_top, 26.0, span_h), Color(0.02, 0.04, 0.08, 0.45))

		# Two vertical asphalt carriageways repeating 1:1 horizontally & vertically (no 2.69x stretch!)
		var road_w: float = sidewalk_inner_x - median_half_w
		if road_tex != null:
			var rh: float = float(road_tex.get_height())
			var rw: float = float(road_tex.get_width())
			var r_scale: float = rh / 128.0
			var src_w: float = road_w * (rw / 128.0)
			var src_h: float = span_h * r_scale
			var y_uv: float = y_top * r_scale
			draw_texture_rect_region(road_tex, Rect2(-sidewalk_inner_x, y_top, road_w, span_h), Rect2(0.0, y_uv, src_w, src_h))
			draw_texture_rect_region(road_tex, Rect2(median_half_w, y_top, road_w, span_h), Rect2(0.0, y_uv, src_w, src_h))
		else:
			draw_rect(Rect2(-sidewalk_inner_x, y_top, road_w, span_h), Color(0.09, 0.11, 0.15, 0.46))
			draw_rect(Rect2(median_half_w, y_top, road_w, span_h), Color(0.09, 0.11, 0.15, 0.46))

		# Left and right terracotta sidewalks (vỉa hè) using sprite tile
		var sw_w: float = deck_half.x - sidewalk_inner_x
		if sidewalk_tex != null:
			var swh: float = float(sidewalk_tex.get_height())
			var sww: float = float(sidewalk_tex.get_width())
			var sw_scale: float = swh / 128.0
			draw_texture_rect_region(sidewalk_tex, Rect2(-deck_half.x, y_top, sw_w, span_h), Rect2(0.0, y_top * sw_scale, sww, span_h * sw_scale))
			draw_texture_rect_region(sidewalk_tex, Rect2(sidewalk_inner_x + sw_w, y_top, -sw_w, span_h), Rect2(0.0, y_top * sw_scale, sww, span_h * sw_scale))
		else:
			draw_rect(Rect2(-deck_half.x, y_top, sw_w, span_h), Color(0.55, 0.25, 0.20, 0.92))
			draw_rect(Rect2(sidewalk_inner_x, y_top, sw_w, span_h), Color(0.55, 0.25, 0.20, 0.92))

		# Crisp cel-shaded concrete sidewalk curbs separating terracotta walkways from the asphalt lanes
		var curb_col := Color(0.46, 0.52, 0.64, 0.96)
		var curb_ink := Color(0.08, 0.10, 0.18, 0.92)
		draw_rect(Rect2(-sidewalk_inner_x - 6.0, y_top, 6.0, span_h), curb_col)
		draw_line(Vector2(-sidewalk_inner_x, y_top), Vector2(-sidewalk_inner_x, y_bot), curb_ink, 2.0)
		draw_rect(Rect2(sidewalk_inner_x, y_top, 6.0, span_h), curb_col)
		draw_line(Vector2(sidewalk_inner_x, y_top), Vector2(sidewalk_inner_x, y_bot), curb_ink, 2.0)

		# Directional asphalt lane arrows (left lane downward +Y, right lane upward -Y)
		var arrow_col := Color(0.92, 0.94, 0.98, 0.28)
		var arrow_y: float = snappedf(y_top, 420.0)
		while arrow_y <= y_bot:
			for lx: float in LEFT_SUBLANES:
				_draw_lane_arrow(Vector2(lx, arrow_y), 1.0, arrow_col)
			for rx: float in RIGHT_SUBLANES:
				_draw_lane_arrow(Vector2(rx, arrow_y), -1.0, arrow_col)
			arrow_y += 420.0

		# Crossable central median using sprite tile
		if median_tex != null:
			var mh: float = float(median_tex.get_height())
			var mw: float = float(median_tex.get_width())
			var m_scale: float = mh / 128.0
			draw_texture_rect_region(median_tex, Rect2(-median_half_w, y_top, median_half_w * 2.0, span_h), Rect2(0.0, y_top * m_scale, mw, span_h * m_scale))
		else:
			draw_rect(Rect2(-median_half_w, y_top, median_half_w * 2.0, span_h), Color(0.56, 0.24, 0.19, 0.95))

		# Subtle dark-slate bridge pier plinths + soft shadow under raised golden dragon arch
		var cross_y: float = snappedf(y_top, DRAGON_PERIOD_Y)
		while cross_y <= y_bot:
			var pier_y: float = cross_y + DRAGON_PIER_OFFSET_Y
			draw_rect(Rect2(-46.0, pier_y - 54.0, 92.0, 108.0), Color(0.14, 0.17, 0.25, 0.88))
			draw_rect(Rect2(-46.0, pier_y - 54.0, 92.0, 108.0), Color(0.031, 0.027, 0.078, 0.92), false, 2.5)
			draw_rect(Rect2(-24.0, cross_y - 220.0, 48.0, 440.0), Color(0.04, 0.05, 0.08, 0.22))
			cross_y += DRAGON_PERIOD_Y

	func _draw_lane_arrow(center: Vector2, dir_y: float, col: Color) -> void:
		# Sleek crisp arcade chevron arrow (reads cleanly as ↓ / ↑ at HD scale)
		var cx: float = center.x
		var cy: float = center.y
		var s: float = 1.0 if dir_y > 0.0 else -1.0
		var shaft := PackedVector2Array([
			Vector2(cx - 3.0, cy - 16.0 * s),
			Vector2(cx + 3.0, cy - 16.0 * s),
			Vector2(cx + 3.0, cy + 4.0 * s),
			Vector2(cx - 3.0, cy + 4.0 * s),
		])
		var head := PackedVector2Array([
			Vector2(cx - 12.0, cy + 1.0 * s),
			Vector2(cx + 12.0, cy + 1.0 * s),
			Vector2(cx, cy + 16.0 * s),
		])
		draw_colored_polygon(shaft, col)
		draw_colored_polygon(head, col)


class DragonArchOverlay extends Node2D:
	## Draws the undulating golden steel Cầu Rồng sprite strip arching over the central median
	## (z_index = 4, above Sam's z_index = 2 so Sam visually walks underneath the raised arches!).
	var center_y: float = 0.0
	var dragon_tex: Texture2D = null

	func _ready() -> void:
		z_index = 4
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		if ResourceLoader.exists(S5_DRAGON_ARCH_BODY_PATH):
			dragon_tex = load(S5_DRAGON_ARCH_BODY_PATH) as Texture2D

	func _draw() -> void:
		var y_top: float = snappedf(center_y - 1800.0, 360.0)
		var y_bot: float = snappedf(center_y + 1800.0, 360.0)
		var span_h: float = y_bot - y_top
		if dragon_tex != null:
			var tw: float = float(dragon_tex.get_width())
			var th: float = float(dragon_tex.get_height())
			draw_texture_rect_region(
				dragon_tex,
				Rect2(-48.0, y_top, 96.0, span_h),
				Rect2(0.0, 0.0, tw, span_h * (th / 360.0)),
				Color(1.0, 1.0, 1.0, 0.90)
			)
		else:
			draw_line(Vector2(0.0, y_top), Vector2(0.0, y_bot), Color(0.96, 0.76, 0.16, 0.90), 24.0)


class BridgeTrafficTelegraph extends Node2D:
	signal completed(lane: int, lane_x: float, vehicle_kind: String)

	var lane: int = 0
	var lane_x: float = -304.0
	var vehicle_kind: String = "car"
	var arena_half_y: float = 780.0
	var center_y: float = 0.0
	var duration_sec: float = 1.15
	var elapsed: float = 0.0
	var lane_width: float = 60.0

	func _ready() -> void:
		z_index = -4
		add_to_group("combat_hazards")
		add_to_group("bridge_vehicle_telegraphs")

	func setup(p_lane: int, p_lane_x: float, p_kind: String, p_half_y: float, p_duration: float, p_center_y: float = 0.0) -> void:
		lane = p_lane
		lane_x = p_lane_x
		vehicle_kind = p_kind
		arena_half_y = p_half_y
		center_y = p_center_y
		duration_sec = maxf(0.15, p_duration)
		elapsed = 0.0
		match vehicle_kind:
			"moto":
				lane_width = 40.0
			"bus":
				lane_width = 66.0
			_:
				lane_width = 54.0
		queue_redraw()

	func _physics_process(delta: float) -> void:
		elapsed += delta
		queue_redraw()
		if elapsed >= duration_sec:
			set_physics_process(false)
			var finished_lane: int = lane
			var finished_x: float = lane_x
			var finished_kind: String = vehicle_kind
			queue_free()
			completed.emit(finished_lane, finished_x, finished_kind)

	func _draw() -> void:
		var cp: Node = get_node_or_null("/root/CampaignProgress")
		var reduce_flash: bool = false
		if cp != null:
			var cp_settings: Variant = cp.get("settings")
			if cp_settings is Dictionary:
				var raw_rf: Variant = (cp_settings as Dictionary).get("reduce_flash", false)
				if typeof(raw_rf) == TYPE_BOOL:
					reduce_flash = bool(raw_rf)

		var progress: float = clampf(elapsed / maxf(0.01, duration_sec), 0.0, 1.0)
		var pulse: float = 0.65 if reduce_flash else (0.52 + 0.48 * sin(elapsed * 16.0))
		var dir_y: float = 1.0 if lane == LANE_LEFT else -1.0
		var hw: float = lane_width * 0.5
		var y_top: float = center_y - arena_half_y
		var y_bot: float = center_y + arena_half_y
		var span_h: float = arena_half_y * 2.0

		# Translucent warning corridor along target sub-lane
		var fill_alpha: float = lerpf(0.12, 0.28, progress) * pulse
		var border_alpha: float = lerpf(0.45, 0.92, progress)
		var warn_fill := Color(1.0, 0.48, 0.12, fill_alpha)
		var warn_border := Color(1.0, 0.28, 0.16, border_alpha)
		draw_rect(Rect2(lane_x - hw, y_top, lane_width, span_h), warn_fill)
		draw_line(Vector2(lane_x - hw, y_top), Vector2(lane_x - hw, y_bot), warn_border, 2.0)
		draw_line(Vector2(lane_x + hw, y_top), Vector2(lane_x + hw, y_bot), warn_border, 2.0)

		# Directional warning chevrons moving in travel direction
		var chevron_col := Color(1.0, 0.84, 0.24, lerpf(0.55, 0.95, progress))
		var scroll: float = fmod(elapsed * 220.0, 180.0) * dir_y
		var cy: float = y_top + 90.0
		while cy <= y_bot - 90.0:
			var y_pos: float = cy + scroll
			if y_pos >= y_top + 40.0 and y_pos <= y_bot - 40.0:
				var tip := Vector2(lane_x, y_pos + 12.0 * dir_y)
				var wing_l := Vector2(lane_x - 13.0, y_pos - 6.0 * dir_y)
				var wing_r := Vector2(lane_x + 13.0, y_pos - 6.0 * dir_y)
				draw_line(wing_l, tip, chevron_col, 3.0)
				draw_line(wing_r, tip, chevron_col, 3.0)
			cy += 180.0

		# Entry-edge warning beacon near top (left lane) or bottom (right lane)
		var entry_y: float = y_top + 44.0 if lane == LANE_LEFT else y_bot - 44.0
		var beacon_r: float = lerpf(16.0, 24.0, progress)
		draw_circle(Vector2(lane_x, entry_y), beacon_r, Color(1.0, 0.22, 0.16, 0.42 * pulse))
		draw_arc(Vector2(lane_x, entry_y), beacon_r, 0.0, TAU, 24, Color(1.0, 0.86, 0.22, 0.95), 2.5)


func _is_infinite_vertical() -> bool:
	return true


func _get_mission_id() -> String:
	return "s5"


func _get_bgm_track_id() -> String:
	return "combat_danang"


func _get_floor_tile_path() -> String:
	return BRIDGE_FLOOR_TILE_PATH


func _get_wall_tile_path() -> String:
	return BRIDGE_WALL_TILE_PATH


func _get_waves() -> Array[WaveData]:
	return CampaignCatalog.get_s5_waves()


func _should_process_spawning() -> bool:
	return not _boss_spawned and not _boss_defeated


func _get_initial_objective_text() -> String:
	return "Giữ vững nhịp Cầu Rồng Sông Hàn và thu hồi Galaxy S5"


func _apply_camera_limits() -> void:
	if sam != null and sam.camera != null:
		sam.camera.limit_left = -(int(_arena_playable_half.x) + SIDE_BORDER_CAMERA_PX)
		sam.camera.limit_right = int(_arena_playable_half.x) + SIDE_BORDER_CAMERA_PX
		sam.camera.limit_top = -10000000
		sam.camera.limit_bottom = 10000000


func _on_mission_setup_visuals() -> void:
	_setup_color_shader()
	_setup_bridge_deck_overlay()
	_setup_ip67_rain_overlay()


func _on_mission_ready() -> void:
	_apply_camera_limits()
	_left_lane_timer = INITIAL_LEFT_TRAFFIC_DELAY
	_right_lane_timer = INITIAL_RIGHT_TRAFFIC_DELAY
	play_dialogue("dlg_s5_dragon_bridge_intro")


func _build_tiled_arena(half: Vector2, floor_path: String, wall_path: String) -> bool:
	var ok: bool = super._build_tiled_arena(half, floor_path, wall_path)
	if not ok or floor_tile_map == null or wall_tile_map == null:
		return ok

	var ts: TileSet = floor_tile_map.tile_set
	if ts == null:
		return ok

	# Configure vertically-transposed golden parapet railing tiles for left/right bridge edges
	var tex_tile_px: int = maxi(TILE_SIZE_PX, ts.tile_size.x)
	var wall_src: TileSetAtlasSource = ts.get_source(1) as TileSetAtlasSource
	_wall_alt_left = 0
	_wall_alt_right = 0
	if wall_src != null:
		var hx: float = float(tex_tile_px) * 0.5
		var hy: float = float(tex_tile_px) * 0.5
		var wall_poly := PackedVector2Array([
			Vector2(-hx, -hy), Vector2(hx, -hy), Vector2(hx, hy), Vector2(-hx, hy)
		])
		_wall_alt_left = wall_src.create_alternative_tile(Vector2i(0, 0))
		var td_left: TileData = wall_src.get_tile_data(Vector2i(0, 0), _wall_alt_left)
		if td_left != null:
			td_left.add_collision_polygon(0)
			td_left.set_collision_polygon_points(0, 0, wall_poly)

		_wall_alt_right = wall_src.create_alternative_tile(Vector2i(0, 0))
		var td_right: TileData = wall_src.get_tile_data(Vector2i(0, 0), _wall_alt_right)
		if td_right != null:
			td_right.flip_h = true
			td_right.add_collision_polygon(0)
			td_right.set_collision_polygon_points(0, 0, wall_poly)

	# Add Han River water TileSet source 2
	var river_tex: Texture2D = load(HAN_RIVER_TILE_PATH) as Texture2D if ResourceLoader.exists(HAN_RIVER_TILE_PATH) else null
	if river_tex != null:
		var river_src := TileSetAtlasSource.new()
		river_src.texture = river_tex
		var tile_w: int = mini(tex_tile_px, river_tex.get_width())
		var tile_h: int = mini(tex_tile_px, river_tex.get_height())
		river_src.texture_region_size = Vector2i(tile_w, tile_h)
		ts.add_source(river_src, 2)
		var r_cols: int = maxi(1, river_tex.get_width() / maxi(1, tile_w))
		var r_rows: int = maxi(1, river_tex.get_height() / maxi(1, tile_h))
		for gy: int in range(r_rows):
			for gx: int in range(r_cols):
				river_src.create_tile(Vector2i(gx, gy))
		_has_river_variants = r_cols >= 2 and r_rows >= 2

	_loaded_chunks.clear()
	_chunk_obstacles.clear()
	_active_chunk_center = 999999
	_sync_s5_chunks_around_y(0.0, true)
	return true


func _sync_s5_chunks_around_y(center_y: float, force: bool = false) -> void:
	var target_chunk: int = floori(center_y / CHUNK_HEIGHT_PX)
	if not force and target_chunk == _active_chunk_center:
		return
	_active_chunk_center = target_chunk

	var min_c: int = target_chunk - ACTIVE_CHUNK_RADIUS
	var max_c: int = target_chunk + ACTIVE_CHUNK_RADIUS
	for c_idx: int in range(min_c, max_c + 1):
		if not _loaded_chunks.has(c_idx):
			_build_s5_vertical_chunk(c_idx)
			_loaded_chunks[c_idx] = true

	var drop_keys: Array[int] = []
	for k_var: Variant in _loaded_chunks.keys():
		var k: int = int(k_var)
		if k < min_c - 1 or k > max_c + 1:
			drop_keys.append(k)
	for k: int in drop_keys:
		_clear_s5_vertical_chunk(k)
		_loaded_chunks.erase(k)


func _build_s5_vertical_chunk(chunk_idx: int) -> void:
	if floor_tile_map == null or wall_tile_map == null:
		return
	var cols_half: int = ceili(_arena_playable_half.x / float(TILE_SIZE_PX))
	var rows_per_chunk: int = int(roundf(CHUNK_HEIGHT_PX / float(TILE_SIZE_PX)))
	var row_start: int = chunk_idx * rows_per_chunk
	var row_end: int = row_start + rows_per_chunk

	for y: int in range(row_start, row_end):
		for x: int in range(-cols_half, cols_half):
			floor_tile_map.set_cell(Vector2i(x, y), 0, _pick_vertical_bridge_floor_cell(x, y, cols_half))
		wall_tile_map.set_cell(Vector2i(-cols_half - 1, y), 1, Vector2i(0, 0), _wall_alt_left)
		wall_tile_map.set_cell(Vector2i(cols_half, y), 1, Vector2i(0, 0), _wall_alt_right)
		for x: int in range(-cols_half - 7, -cols_half - 1):
			var coord := Vector2i(absi(x) % 2, absi(y) % 2) if _has_river_variants else Vector2i.ZERO
			floor_tile_map.set_cell(Vector2i(x, y), 2, coord)
		for x: int in range(cols_half + 1, cols_half + 7):
			var coord := Vector2i(absi(x) % 2, absi(y) % 2) if _has_river_variants else Vector2i.ZERO
			floor_tile_map.set_cell(Vector2i(x, y), 2, coord)

	# Spawn per-chunk outer sidewalk lamps and undulating dragon median piers
	var chunk_y0: float = float(chunk_idx) * CHUNK_HEIGHT_PX
	var chunk_y1: float = chunk_y0 + CHUNK_HEIGHT_PX
	var obs_list: Array[Dictionary] = []
	var lamp_tex: Texture2D = load(BRIDGE_LAMP_PROP_PATH) as Texture2D if ResourceLoader.exists(BRIDGE_LAMP_PROP_PATH) else null
	var arch_tex: Texture2D = load(DRAGON_ARCH_PROP_PATH) as Texture2D if ResourceLoader.exists(DRAGON_ARCH_PROP_PATH) else null
	var head_tex: Texture2D = load(DRAGON_HEAD_PROP_PATH) as Texture2D if ResourceLoader.exists(DRAGON_HEAD_PROP_PATH) else null

	# Outer sidewalk street lamps (2 per side per 640px chunk, decorative only - towering ~264px bridge lampposts!)
	for ly: float in [chunk_y0 + 160.0, chunk_y0 + 480.0]:
		for lx: float in [-426.0, 426.0]:
			var lamp_node := _create_chunk_decorative_prop(Vector2(lx, ly), Vector2(132.0, 264.0), lamp_tex, Color(0.92, 0.78, 0.34, 1.0))
			if lamp_node != null:
				NeoTitanLighting.attach_additive_glow(lamp_node, Color(1.0, 0.84, 0.44, 1.0), 190.0, 0.48)
				obs_list.append({"node": lamp_node})

	# Dragon pier touchdown obstacles at y = k * DRAGON_PERIOD_Y + DRAGON_PIER_OFFSET_Y
	# (Regions between piers remain open so Sam crosses freely under the raised dragon arch!)
	var k_min: int = floori((chunk_y0 - DRAGON_PIER_OFFSET_Y) / DRAGON_PERIOD_Y) - 1
	var k_max: int = ceili((chunk_y1 - DRAGON_PIER_OFFSET_Y) / DRAGON_PERIOD_Y) + 1
	for k: int in range(k_min, k_max + 1):
		var pier_y: float = float(k) * DRAGON_PERIOD_Y + DRAGON_PIER_OFFSET_Y
		if pier_y >= chunk_y0 and pier_y < chunk_y1:
			var is_head: bool = posmod(k, 3) == 2 or k == -1
			var tex: Texture2D = head_tex if is_head else arch_tex
			var sz: Vector2 = Vector2(108.0, 112.0) if is_head else Vector2(96.0, 86.0)
			var vmult: float = 1.25 if is_head else 1.15
			var pier_node := _create_chunk_obstacle(Vector2(0.0, pier_y), sz, tex, Color(0.94, 0.72, 0.16, 1.0), vmult)
			if pier_node != null:
				pier_node.z_index = 5
				obs_list.append({"node": pier_node, "rect": Rect2(Vector2(0.0, pier_y) - sz * 0.5, sz)})

	_chunk_obstacles[chunk_idx] = obs_list


func _clear_s5_vertical_chunk(chunk_idx: int) -> void:
	if floor_tile_map == null or wall_tile_map == null:
		return
	var cols_half: int = ceili(_arena_playable_half.x / float(TILE_SIZE_PX))
	var rows_per_chunk: int = int(roundf(CHUNK_HEIGHT_PX / float(TILE_SIZE_PX)))
	var row_start: int = chunk_idx * rows_per_chunk
	var row_end: int = row_start + rows_per_chunk

	for y: int in range(row_start, row_end):
		for x: int in range(-cols_half - 7, cols_half + 7):
			floor_tile_map.erase_cell(Vector2i(x, y))
		wall_tile_map.erase_cell(Vector2i(-cols_half - 1, y))
		wall_tile_map.erase_cell(Vector2i(cols_half, y))

	if _chunk_obstacles.has(chunk_idx):
		var obs_list: Array = _chunk_obstacles[chunk_idx] as Array
		for entry: Variant in obs_list:
			if entry is Dictionary:
				var node: Node = entry.get("node") as Node
				if node != null and is_instance_valid(node):
					if node.get_parent() != null:
						node.get_parent().remove_child(node)
					node.queue_free()
				if entry.has("rect"):
					var r: Rect2 = entry.get("rect", Rect2()) as Rect2
					var idx: int = _collision_obstacles.find(r)
					if idx >= 0:
						_collision_obstacles.remove_at(idx)
		_chunk_obstacles.erase(chunk_idx)


func _create_chunk_decorative_prop(pos: Vector2, size: Vector2, tex: Texture2D, fallback_col: Color) -> Node2D:
	if obstacles_root == null:
		return null
	var prop := Node2D.new()
	prop.position = pos
	if tex != null:
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if (tex.get_width() >= 96 or tex.get_height() >= 96) else CanvasItem.TEXTURE_FILTER_NEAREST
		var tex_size: Vector2 = tex.get_size()
		if tex_size.x > 0.0 and tex_size.y > 0.0:
			spr.scale = Vector2(size.x / tex_size.x, size.y / tex_size.y)
			if size.y >= 160.0:
				spr.position.y = -size.y * 0.24
		prop.add_child(spr)
	else:
		var poly := Polygon2D.new()
		var hw: float = size.x * 0.5
		var hh: float = size.y * 0.5
		poly.polygon = PackedVector2Array([Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw, hh), Vector2(-hw, hh)])
		poly.color = fallback_col
		prop.add_child(poly)
	obstacles_root.add_child(prop)
	return prop


func _create_chunk_obstacle(pos: Vector2, size: Vector2, tex: Texture2D, fallback_col: Color, visual_scale_mult: float = 1.0) -> StaticBody2D:
	var before_count: int = obstacles_root.get_child_count() if obstacles_root != null else 0
	_create_landmark_obstacle(pos, size, tex, fallback_col, visual_scale_mult)
	if obstacles_root != null and obstacles_root.get_child_count() > before_count:
		return obstacles_root.get_child(obstacles_root.get_child_count() - 1) as StaticBody2D
	return null


func _pick_vertical_bridge_floor_cell(x: int, y: int, cols_half: int) -> Vector2i:
	var h: int = absi((x * 73856093) ^ (y * 19349663) ^ ((x + y) * 83492791)) % 100
	if (x == -cols_half or x == cols_half - 1) and absi(y) % 4 == 0:
		return Vector2i(1, 1)
	if absi(y) % 6 == 0 and h < 35:
		return Vector2i(0, 1)
	return Vector2i(0, 0)


func _setup_bridge_deck_overlay() -> void:
	var world_node: Node = get_node_or_null("World")
	var parent_node: Node = world_node if world_node != null else self
	if _bridge_deck_overlay == null or not is_instance_valid(_bridge_deck_overlay):
		var overlay := BridgeDeckOverlay.new()
		overlay.name = "BridgeDeckOverlay"
		overlay.deck_half = _arena_playable_half
		overlay.median_half_w = MEDIAN_HALF_W
		overlay.sidewalk_inner_x = SIDEWALK_INNER_X
		parent_node.add_child(overlay)
		_bridge_deck_overlay = overlay
	if _dragon_arch_overlay == null or not is_instance_valid(_dragon_arch_overlay):
		var dragon := DragonArchOverlay.new()
		dragon.name = "DragonArchOverlay"
		parent_node.add_child(dragon)
		_dragon_arch_overlay = dragon
	_setup_animated_han_river(parent_node)


func _setup_animated_han_river(parent_node: Node) -> void:
	if _river_left_sprite != null and is_instance_valid(_river_left_sprite):
		return
	var river_tex: Texture2D = load(HAN_RIVER_TILE_PATH) as Texture2D if ResourceLoader.exists(HAN_RIVER_TILE_PATH) else null
	if river_tex == null:
		return
	var strip_w: float = 448.0
	var strip_h: float = 3840.0
	if ResourceLoader.exists(HAN_RIVER_SHADER_PATH):
		var sh := load(HAN_RIVER_SHADER_PATH) as Shader
		if sh != null:
			_river_shader_mat = ShaderMaterial.new()
			_river_shader_mat.shader = sh
			_river_shader_mat.set_shader_parameter("strip_width_px", strip_w)
			_river_shader_mat.set_shader_parameter("strip_height_px", strip_h)
			_river_shader_mat.set_shader_parameter("world_y_offset", 0.0)

	for side_idx: int in [0, 1]:
		var spr := Sprite2D.new()
		spr.name = "HanRiverFlowLeft" if side_idx == 0 else "HanRiverFlowRight"
		spr.z_index = -10
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if river_tex.get_width() >= 256 else CanvasItem.TEXTURE_FILTER_NEAREST
		spr.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		spr.texture = river_tex
		spr.scale = Vector2(strip_w / maxf(1.0, float(river_tex.get_width())), strip_h / maxf(1.0, float(river_tex.get_height())))
		spr.position = Vector2(-736.0 if side_idx == 0 else 736.0, 0.0)
		if _river_shader_mat != null:
			spr.material = _river_shader_mat
		parent_node.add_child(spr)
		if side_idx == 0:
			_river_left_sprite = spr
		else:
			_river_right_sprite = spr


func _build_mission_landmarks() -> void:
	# Landmarks (Dragon Head, Dragon Arch piers, Bridge Lamps) are streamed per vertical chunk;
	# add minimal breakable supply crates tucked near median & curbs near spawn.
	var breakable_positions: Array[Vector2] = [
		Vector2(-72.0, -520.0),
		Vector2(72.0, 520.0),
		Vector2(-372.0, 220.0),
		Vector2(372.0, -220.0)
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


func _setup_ip67_rain_overlay() -> void:
	if effects_root == null:
		return
	var overlay := BridgeRainOverlay.new()
	effects_root.add_child(overlay)
	_rain_overlay = overlay


func _spawn_sam() -> void:
	super._spawn_sam()
	if _rain_overlay != null and _rain_overlay is BridgeRainOverlay:
		(_rain_overlay as BridgeRainOverlay).target_sam = sam


func _on_mission_physics_process(delta: float) -> void:
	if sam != null and is_instance_valid(sam):
		var sy: float = sam.global_position.y
		_sync_s5_chunks_around_y(sy, false)
		if _bridge_deck_overlay != null and is_instance_valid(_bridge_deck_overlay):
			if absf(float(_bridge_deck_overlay.get("center_y")) - sy) > 128.0:
				_bridge_deck_overlay.set("center_y", sy)
				_bridge_deck_overlay.queue_redraw()
		if _dragon_arch_overlay != null and is_instance_valid(_dragon_arch_overlay):
			if absf(float(_dragon_arch_overlay.get("center_y")) - sy) > 128.0:
				_dragon_arch_overlay.set("center_y", sy)
				_dragon_arch_overlay.queue_redraw()
		if _river_left_sprite != null and is_instance_valid(_river_left_sprite):
			_river_left_sprite.position.y = sy
		if _river_right_sprite != null and is_instance_valid(_river_right_sprite):
			_river_right_sprite.position.y = sy
		if _river_shader_mat != null:
			_river_shader_mat.set_shader_parameter("world_y_offset", sy)
		_cull_distant_vertical_enemies(sy)
	_process_bridge_traffic(delta)
	_check_armor_pickup_trigger()
	_check_dragon_boss_trigger()


func _cull_distant_vertical_enemies(sam_y: float) -> void:
	if enemies_root == null:
		return
	for child: Node in enemies_root.get_children():
		if not is_instance_valid(child) or child == _dragon_boss:
			continue
		if child is Node2D:
			var n2 := child as Node2D
			var dy: float = absf(n2.global_position.y - sam_y)
			if child is EnemyBase and (child as EnemyBase).is_elite():
				if dy > 1500.0:
					var side: float = -1.0 if _rng.randf() < 0.5 else 1.0
					n2.global_position = Vector2(_rng.randf_range(-280.0, 280.0), sam_y + side * 620.0)
			elif dy > 1650.0:
				if child.has_method("is_pooled") and bool(child.call("is_pooled")):
					child.call("release_to_pool")
				else:
					child.queue_free()


# --- Periodic One-Way Vehicle Traffic Hazards ---

func set_traffic_spawning_enabled(enabled: bool) -> void:
	_traffic_enabled = enabled


func get_bridge_lane_x(lane: int, sub_lane: int = 0) -> float:
	var sub_lanes: Array[float] = LEFT_SUBLANES if lane == LANE_LEFT else RIGHT_SUBLANES
	var idx: int = clampi(sub_lane, 0, sub_lanes.size() - 1)
	return sub_lanes[idx]


func _process_bridge_traffic(delta: float) -> void:
	if not _traffic_enabled or _boss_defeated or _mission_ended:
		return

	_left_lane_timer -= delta
	if _left_lane_timer <= 0.0:
		_left_lane_timer = _roll_traffic_interval()
		_try_spawn_lane_traffic(LANE_LEFT)

	_right_lane_timer -= delta
	if _right_lane_timer <= 0.0:
		_right_lane_timer = _roll_traffic_interval()
		_try_spawn_lane_traffic(LANE_RIGHT)


func _roll_traffic_interval() -> float:
	var base_min: float = 3.2 if _boss_spawned else 3.6
	var base_max: float = 4.6 if _boss_spawned else 5.2
	return _rng.randf_range(base_min, base_max)


func _try_spawn_lane_traffic(lane: int) -> void:
	var sub_lanes: Array[float] = LEFT_SUBLANES if lane == LANE_LEFT else RIGHT_SUBLANES
	var start_sub: int = _rng.randi_range(0, sub_lanes.size() - 1)
	for offset: int in range(sub_lanes.size()):
		var sub_idx: int = (start_sub + offset) % sub_lanes.size()
		var candidate_x: float = sub_lanes[sub_idx]
		if not _is_sublane_occupied(candidate_x):
			var kind: String = VEHICLE_KINDS[_rng.randi_range(0, VEHICLE_KINDS.size() - 1)]
			spawn_bridge_vehicle_with_telegraph(lane, sub_idx, kind, DEFAULT_TELEGRAPH_SEC)
			return


func _is_sublane_occupied(target_x: float) -> bool:
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	for tg: Node in tree.get_nodes_in_group("bridge_vehicle_telegraphs"):
		if is_instance_valid(tg) and absf(float(tg.get("lane_x")) - target_x) < 24.0:
			return true
	for veh: Node in tree.get_nodes_in_group("bridge_vehicles"):
		if veh is Node2D and is_instance_valid(veh) and absf((veh as Node2D).global_position.x - target_x) < 24.0:
			return true
	return false


func spawn_bridge_vehicle_with_telegraph(
	lane: int,
	sub_lane: int = -1,
	vehicle_kind: String = "",
	telegraph_sec: float = DEFAULT_TELEGRAPH_SEC
) -> Node2D:
	var normalized_lane: int = LANE_LEFT if lane <= 0 else LANE_RIGHT
	var sub_lanes: Array[float] = LEFT_SUBLANES if normalized_lane == LANE_LEFT else RIGHT_SUBLANES
	var chosen_sub: int = sub_lane if (sub_lane >= 0 and sub_lane < sub_lanes.size()) else _rng.randi_range(0, sub_lanes.size() - 1)
	var lane_x: float = sub_lanes[chosen_sub]
	var chosen_kind: String = vehicle_kind if vehicle_kind in VEHICLE_KINDS else VEHICLE_KINDS[_rng.randi_range(0, VEHICLE_KINDS.size() - 1)]

	if telegraph_sec <= 0.0:
		return _spawn_active_bridge_vehicle(normalized_lane, lane_x, chosen_kind)

	var world_node: Node = get_node_or_null("World")
	var parent_node: Node = world_node if world_node != null else self
	var tg := BridgeTrafficTelegraph.new()
	_traffic_seq += 1
	tg.name = "BridgeTrafficTelegraph_%d" % _traffic_seq
	parent_node.add_child(tg)
	var sam_y: float = sam.global_position.y if (sam != null and is_instance_valid(sam)) else 0.0
	tg.setup(normalized_lane, lane_x, chosen_kind, 780.0, telegraph_sec, sam_y)
	tg.completed.connect(_on_traffic_telegraph_completed)
	return tg


func _on_traffic_telegraph_completed(lane: int, lane_x: float, vehicle_kind: String) -> void:
	if _mission_ended or _boss_defeated:
		return
	_spawn_active_bridge_vehicle(lane, lane_x, vehicle_kind)


func _spawn_active_bridge_vehicle(lane: int, lane_x: float, vehicle_kind: String) -> S5TrafficVehicle:
	var dir: Vector2 = Vector2.DOWN if lane == LANE_LEFT else Vector2.UP
	var sam_y: float = sam.global_position.y if (sam != null and is_instance_valid(sam)) else 0.0
	var span: float = 820.0
	var start_y: float = sam_y - span if lane == LANE_LEFT else sam_y + span
	var exit_y: float = sam_y + span + 140.0 if lane == LANE_LEFT else sam_y - span - 140.0
	var diff_cfg: Dictionary = _get_difficulty_config()
	var dmg_mult: float = float(diff_cfg.get("damage_mult", 1.0))

	var veh := S5TrafficVehicle.new()
	_traffic_seq += 1
	veh.name = "S5TrafficVehicle_%d" % _traffic_seq
	var parent_node: Node = actors_root if actors_root != null else (get_node_or_null("World") if get_node_or_null("World") != null else self)
	parent_node.add_child(veh)
	veh.setup(lane, vehicle_kind, Vector2(lane_x, start_y), dir, exit_y, dmg_mult)
	return veh


func _check_armor_pickup_trigger() -> void:
	if _armor_spawned or mission_data == null or run_state == null:
		return
	if run_state.elapsed_time >= mission_data.antenna_spawn_time or run_state.kills >= ARMOR_KILL_THRESHOLD:
		_spawn_armor_pickup()


func _spawn_armor_pickup() -> void:
	if _armor_spawned:
		return
	_armor_spawned = true
	var sam_pos: Vector2 = sam.global_position if (sam != null and is_instance_valid(sam)) else Vector2.ZERO
	var best_pos: Vector2 = Vector2(-220.0, sam_pos.y - 440.0)
	for offset: Vector2 in _armor_landmarks:
		var cand: Vector2 = Vector2(offset.x, sam_pos.y + offset.y)
		if not _is_point_in_obstacle(cand):
			best_pos = cand
			break

	_armor_node = S5_PICKUP_SCENE.instantiate() as S5Ip67Armor
	var parent_node: Node = pickups_root if pickups_root != null else self
	parent_node.add_child(_armor_node)
	_armor_node.global_position = best_pos
	_armor_node.collected.connect(_on_s5_armor_collected)

	_play_sfx_safe("beacon_alert", 0.0)
	if not _boss_spawned:
		_objective_text = "Thu hồi Galaxy S5 theo chỉ hướng!"
	_update_mission_hud()


func _on_s5_armor_collected() -> void:
	if _mission_ended or _armor_collected:
		return
	var pickup_pos: Vector2 = _armor_node.global_position if (_armor_node != null and is_instance_valid(_armor_node)) else (sam.global_position if sam != null else Vector2.ZERO)
	_armor_collected = true
	_armor_node = null

	var cp: Node = _get_campaign_progress()
	var newly_claimed: bool = false
	if cp != null and cp.has_method("claim_permanent_upgrade"):
		newly_claimed = bool(cp.call("claim_permanent_upgrade", "perm_s5_ip67", "s5_ip67_armor"))

	refresh_player_loadout()
	if sam != null and sam.has_method("_update_health_bar"):
		sam.call("_update_health_bar")

	if newly_claimed:
		_newly_unlocked_perm_id = "perm_s5_ip67"
		_objective_text = "Giáp thân IP67 đã kích hoạt! Chuẩn bị đối đầu Thủ Lĩnh Cầu Rồng!" if not _boss_spawned else "Giáp thân IP67 đã kích hoạt! Đánh bại Thủ Lĩnh Cầu Rồng!"
	else:
		_objective_text = "Giáp thân IP67 đã đồng bộ!"

	show_item_acquire_showcase(
		pickup_pos,
		ITEM_GALAXY_S5_PATH,
		"",
		"Galaxy S5",
		"Chuẩn kháng nước IP67 từ Galaxy S5 đã hợp nhất thành Giáp thân! Tăng vĩnh viễn giáp (+1) và HP tối đa (+20) cho Sam.",
		Color(0.28, 0.88, 1.0, 1.0),
		Callable(),
		ITEM_S5_ARMOR_PATH,
		"Chiếc Galaxy S đầu tiên hỗ trợ IP67. Bạn được tăng giáp"
	)


func _check_dragon_boss_trigger() -> void:
	if _boss_spawned or mission_data == null or run_state == null:
		return
	if run_state.elapsed_time >= mission_data.duration_sec:
		if not _armor_spawned:
			_spawn_armor_pickup()
		spawn_dragon_boss()


func spawn_dragon_boss() -> DragonBridgeBoss:
	if _boss_spawned and _dragon_boss != null and is_instance_valid(_dragon_boss):
		return _dragon_boss
	_boss_spawned = true
	if not _armor_spawned:
		_spawn_armor_pickup()

	var spawn_pos: Vector2 = _find_safe_spawn_position()
	spawn_pos.x = clampf(spawn_pos.x, -_arena_playable_half.x + 80.0, _arena_playable_half.x - 80.0)

	_dragon_boss = DRAGON_BOSS_SCENE.instantiate() as DragonBridgeBoss
	if enemies_root != null:
		enemies_root.add_child(_dragon_boss)
	elif actors_root != null:
		actors_root.add_child(_dragon_boss)
	else:
		add_child(_dragon_boss)
	_dragon_boss.global_position = spawn_pos
	_dragon_boss.setup(sam, effects_root, Vector2(_arena_playable_half.x, 1000000.0))
	var diff_cfg: Dictionary = _get_difficulty_config()
	_dragon_boss.apply_difficulty_multipliers(
		float(diff_cfg.get("boss_hp_mult", 1.0)),
		float(diff_cfg.get("damage_mult", 1.0))
	)
	_dragon_boss.hp_changed.connect(_on_dragon_boss_hp_changed)
	_dragon_boss.defeated.connect(_on_dragon_boss_defeated)

	_play_bgm_safe("boss_danang")
	show_boss_warning("BOSS: THỦ LĨNH CẦU RỒNG")
	_objective_text = "Đánh bại Thủ Lĩnh Cầu Rồng trên sông Hàn!"
	if _hud != null and _hud.has_method("update_boss_bar"):
		_hud.call("update_boss_bar", true, "THỦ LĨNH CẦU RỒNG — Sông Hàn", _dragon_boss.hp, _dragon_boss.max_hp)
	_hud_force_dirty = true

	if _active_modal.is_empty():
		play_dialogue("dlg_s5_dragon_bridge_boss")
	else:
		_pending_boss_dialogue = true
	return _dragon_boss


func _on_dragon_boss_hp_changed(cur_hp: float, max_hp_val: float) -> void:
	if _hud != null and _hud.has_method("update_boss_bar"):
		_hud.call("update_boss_bar", cur_hp > 0.0, "THỦ LĨNH CẦU RỒNG — Sông Hàn", cur_hp, max_hp_val)


func _on_dragon_boss_defeated(_world_pos: Vector2) -> void:
	if _mission_ended or _boss_defeated:
		return
	_boss_defeated = true
	_traffic_enabled = false
	_dragon_boss = null
	_pending_boss_dialogue = false
	if run_state != null:
		run_state.kills += 1
	clear_all_combat_hazards()
	_clear_non_boss_enemies()
	if _hud != null and _hud.has_method("update_boss_bar"):
		_hud.call("update_boss_bar", false)

	if not _active_modal.is_empty():
		_pending_victory_dialogue = true
		return
	play_dialogue("dlg_s5_dragon_bridge_victory", _on_victory_dialogue_finished)


func _on_modal_closed_hook() -> void:
	if _mission_ended or not _active_modal.is_empty():
		return
	if _pending_victory_dialogue:
		_pending_victory_dialogue = false
		play_dialogue("dlg_s5_dragon_bridge_victory", _on_victory_dialogue_finished)
	elif _pending_boss_dialogue and not _boss_defeated:
		_pending_boss_dialogue = false
		play_dialogue("dlg_s5_dragon_bridge_boss")


func _on_victory_dialogue_finished() -> void:
	_victory_dialogue_done = true
	if _armor_collected and _active_modal.is_empty() and _pending_showcases.is_empty() and _pending_dialogue_id.is_empty():
		_complete_mission_victory()
	elif not _armor_collected:
		if not _armor_spawned:
			_spawn_armor_pickup()
		_objective_text = "Thu hồi Galaxy S5 để hoàn tất Cầu Rồng!"


func _check_victory_condition() -> void:
	if _mission_ended or mission_data == null or run_state == null:
		return
	if _boss_defeated and _victory_dialogue_done and _armor_collected and _active_modal.is_empty() and _pending_showcases.is_empty() and _pending_dialogue_id.is_empty():
		_complete_mission_victory()


func _clear_non_boss_enemies() -> void:
	if enemies_root == null:
		return
	for child: Node in enemies_root.get_children():
		if not is_instance_valid(child) or child == _dragon_boss:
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
	if _armor_node != null and is_instance_valid(_armor_node):
		var delta_armor: Vector2 = _armor_node.global_position - sam.global_position
		_hud.call("update_beacon_indicator", true, delta_armor.normalized(), delta_armor.length(), "Galaxy S5")
	else:
		_hud.call("update_beacon_indicator", false, Vector2.RIGHT, 0.0, "")
