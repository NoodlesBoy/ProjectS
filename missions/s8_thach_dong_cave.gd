class_name S8ThachDongCaveMission
extends MissionControllerBase

## Playable Mission S8: Miền Tây — Hang Đá Cổ Thạch Động Hà Tiên
## - Spacious multi-chamber limestone cavern: South Entrance -> Dual Path around Stalagmite Pillar
##   (Center Stone Stairs & Left Winding Path) -> Grand North Boss Chamber -> North Exit Tunnel to S9.
## - NeoAlly fights alongside Sam.
## - Mid-stage KCD triggers FOV / camera zoom-out expansion (dlg_s8_kcd_fov).
## - Boss iPhone 8 spawns in the Grand North Chamber (or at duration_sec); defeating drops Galaxy S8
##   (perm_s8_infinity_display) & unlocks the North Exit Tunnel to S9.

const NEO_ALLY_SCENE: PackedScene = preload("res://actors/allies/neo_ally.tscn")
const IPHONE_8_BOSS_SCENE: PackedScene = preload("res://actors/bosses/iphone_8_boss.tscn")

const TERRAIN_ART_PATH: String = "res://assets/sprites/prop_thach_dong_terrain.png"
const CAVE_FLOOR_TILE_PATH: String = "res://assets/tiles/thach_dong_floor_tile.png"
const CAVE_WALL_TILE_PATH: String = "res://assets/tiles/thach_dong_wall_tile.png"
const STALAGMITE_PROP_PATH: String = "res://assets/sprites/prop_cave_stalagmite.png"
const CRYSTAL_PROP_PATH: String = "res://assets/sprites/prop_cave_crystal.png"
const ITEM_GALAXY_S8_PATH: String = "res://assets/sprites/item_galaxy_s8.png"
const ITEM_S8_VISOR_PATH: String = "res://assets/sprites/item_s8_visor.png"
const CAVE_BAT_SPRITE_PATH: String = "res://assets/sprites/enemy_cave_bat.png"
const BOSS_IPHONE_8_ART_PATH: String = "res://assets/sprites/boss_iphone_8_thach_dong.png"

const ARENA_HALF: Vector2 = Vector2(768.0, 1365.0)
const START_SPAWN_POS: Vector2 = Vector2(-210.0, 1225.0)
const BOSS_SPAWN_POS: Vector2 = Vector2(0.0, -790.0)
const CAVE_CELL_PX: float = 16.0

@onready var color_overlay_rect: ColorRect = $ColorFilterLayer/ColorOverlay

var _color_shader_mat: ShaderMaterial = null
var _neo_ally: NeoAlly = null
var _walkable_rects: Array[Rect2] = []
var _outer_floor_poly: PackedVector2Array = PackedVector2Array()
var _interior_rock_polys: Array[PackedVector2Array] = []
var _fov_expanded: bool = false
var _boss_spawned: bool = false
var _boss_defeated: bool = false
var _boss: Iphone8Boss = null
var _pickup_spawned: bool = false
var _pickup_collected: bool = false
var _pickup_node: GalaxySPickup = null
var _north_chamber_marker: Node2D = null


func _get_mission_id() -> String:
	return "s8"


func _get_bgm_track_id() -> String:
	return "combat_mekong"


func _get_floor_tile_path() -> String:
	return CAVE_FLOOR_TILE_PATH


func _get_wall_tile_path() -> String:
	return CAVE_WALL_TILE_PATH


func _get_initial_objective_text() -> String:
	return "Cùng Neo vượt bầy Dơi tiến sâu vào Hang Đá Cổ Thạch Động Hà Tiên!"


func _should_process_spawning() -> bool:
	return not _boss_spawned and not _boss_defeated


func _spawn_chaser_flock(_count: int = 10) -> void:
	# S8 Thach Dong Cave uses cave enemies only (no generic robot chaser flocks).
	return


func _on_mission_setup_visuals() -> void:
	_color_shader_mat = setup_amoled_color_overlay(color_overlay_rect)
	_setup_thach_dong_backdrop()


func _build_tiled_arena(_half: Vector2, _floor_path: String, _wall_path: String) -> bool:
	_arena_playable_half = ARENA_HALF
	return true


func _setup_thach_dong_backdrop() -> void:
	var world_node: Node = get_node_or_null("World")
	var parent_node: Node = world_node if world_node != null else self

	if ResourceLoader.exists(TERRAIN_ART_PATH):
		var tex := load(TERRAIN_ART_PATH) as Texture2D
		if tex != null:
			var spr := Sprite2D.new()
			spr.name = "ThachDongTerrainBackdrop"
			spr.z_index = -10
			spr.texture = tex
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			spr.scale = Vector2(
				(ARENA_HALF.x * 2.0) / maxf(16.0, float(tex.get_width())),
				(ARENA_HALF.y * 2.0) / maxf(16.0, float(tex.get_height()))
			)
			parent_node.add_child(spr)

	# Warm flickering cave lantern glows matching the 3 lanterns along the right cliff
	var lamp_positions: Array[Vector2] = [
		Vector2(465.0, -270.0),
		Vector2(560.0, 130.0),
		Vector2(635.0, 715.0),
	]
	for idx: int in range(lamp_positions.size()):
		var glow := Polygon2D.new()
		glow.name = "CaveLampGlow_%d" % idx
		glow.z_index = -4
		glow.color = Color(1.0, 0.78, 0.36, 0.24)
		var pts := PackedVector2Array()
		for i: int in range(20):
			var a: float = (float(i) / 20.0) * TAU
			pts.append(Vector2(cos(a) * 72.0, sin(a) * 72.0))
		glow.polygon = pts
		glow.position = lamp_positions[idx]
		parent_node.add_child(glow)
		var tw := create_tween().set_loops()
		tw.tween_property(glow, "modulate:a", 0.65, 0.9 + float(idx) * 0.2).set_trans(Tween.TRANS_SINE)
		tw.tween_property(glow, "modulate:a", 1.0, 0.9 + float(idx) * 0.2).set_trans(Tween.TRANS_SINE)

	# Subtle shimmering highlights on the two underground limestone pools in the North Chamber
	for p_idx: int in range(2):
		var ppos: Vector2 = Vector2(-485.0, -745.0) if p_idx == 0 else Vector2(485.0, -665.0)
		var pool := Polygon2D.new()
		pool.name = "CavePoolShimmer_%d" % p_idx
		pool.z_index = -8
		pool.color = Color(0.45, 0.78, 0.92, 0.16)
		var ppts := PackedVector2Array()
		for i: int in range(20):
			var a: float = (float(i) / 20.0) * TAU
			ppts.append(Vector2(cos(a) * 86.0, sin(a) * 44.0))
		pool.polygon = ppts
		pool.position = ppos
		parent_node.add_child(pool)


func _build_mission_landmarks() -> void:
	var world_node: Node = get_node_or_null("World")
	var parent_node: Node = world_node if world_node != null else self

	_walkable_rects.clear()
	# Exact outer walkable cave floor polygon traced 1:1 from prop_thach_dong_terrain.png (1536x2730)
	_outer_floor_poly = PackedVector2Array([
		Vector2(-35.0, -1210.0), Vector2(115.0, -1210.0), Vector2(145.0, -1060.0),
		Vector2(265.0, -1055.0), Vector2(375.0, -1005.0), Vector2(495.0, -985.0),
		Vector2(545.0, -915.0), Vector2(505.0, -830.0), Vector2(515.0, -750.0),
		Vector2(645.0, -725.0), Vector2(655.0, -585.0), Vector2(585.0, -500.0),
		Vector2(535.0, -405.0), Vector2(405.0, -365.0), Vector2(405.0, -285.0),
		Vector2(585.0, -220.0), Vector2(650.0, -110.0), Vector2(600.0, 50.0),
		Vector2(515.0, 120.0), Vector2(525.0, 250.0), Vector2(575.0, 325.0),
		Vector2(560.0, 455.0), Vector2(565.0, 585.0), Vector2(605.0, 675.0),
		Vector2(545.0, 745.0), Vector2(430.0, 815.0), Vector2(485.0, 905.0),
		Vector2(475.0, 985.0), Vector2(445.0, 1085.0), Vector2(335.0, 1180.0),
		Vector2(190.0, 1255.0), Vector2(115.0, 1355.0), Vector2(-285.0, 1355.0),
		Vector2(-295.0, 1255.0), Vector2(-365.0, 1150.0), Vector2(-410.0, 1075.0),
		Vector2(-345.0, 1020.0), Vector2(-355.0, 935.0), Vector2(-415.0, 880.0),
		Vector2(-425.0, 775.0), Vector2(-535.0, 745.0), Vector2(-595.0, 620.0),
		Vector2(-590.0, 465.0), Vector2(-455.0, 345.0), Vector2(-535.0, 255.0),
		Vector2(-635.0, 130.0), Vector2(-660.0, 0.0), Vector2(-640.0, -115.0),
		Vector2(-535.0, -215.0), Vector2(-425.0, -315.0), Vector2(-445.0, -420.0),
		Vector2(-575.0, -535.0), Vector2(-640.0, -620.0), Vector2(-605.0, -700.0),
		Vector2(-410.0, -835.0), Vector2(-380.0, -920.0), Vector2(-250.0, -955.0),
		Vector2(-285.0, -1035.0), Vector2(-155.0, -1060.0), Vector2(-65.0, -1065.0),
	])

	# Exact interior rock & pool obstacle polygons traced 1:1 so Sam walks around rocks, never onto them
	_interior_rock_polys = [
		# 1. Left underground water pool
		PackedVector2Array([
			Vector2(-625.0, -835.0), Vector2(-415.0, -835.0), Vector2(-330.0, -765.0),
			Vector2(-365.0, -680.0), Vector2(-515.0, -665.0), Vector2(-625.0, -710.0),
		]),
		# 2. Right underground water pool
		PackedVector2Array([
			Vector2(425.0, -740.0), Vector2(600.0, -745.0), Vector2(675.0, -675.0),
			Vector2(640.0, -590.0), Vector2(465.0, -580.0), Vector2(340.0, -650.0),
		]),
		# 3. Central stalagmite pillar (between left path, north floor, and center stairs)
		PackedVector2Array([
			Vector2(-335.0, -370.0), Vector2(-235.0, -375.0), Vector2(-115.0, -370.0),
			Vector2(20.0, -245.0), Vector2(75.0, -185.0), Vector2(-65.0, -135.0),
			Vector2(-55.0, -35.0), Vector2(-205.0, 195.0), Vector2(-305.0, 255.0),
			Vector2(-440.0, 170.0), Vector2(-570.0, 25.0), Vector2(-550.0, -65.0),
			Vector2(-440.0, -140.0), Vector2(-395.0, -300.0),
		]),
		# 4. Mossy rock ridge right of center stone stairs
		PackedVector2Array([
			Vector2(85.0, 15.0), Vector2(200.0, 10.0), Vector2(335.0, 115.0),
			Vector2(530.0, 175.0), Vector2(520.0, 260.0), Vector2(380.0, 350.0),
			Vector2(260.0, 420.0), Vector2(80.0, 460.0), Vector2(-100.0, 430.0),
			Vector2(-110.0, 335.0), Vector2(15.0, 190.0),
		]),
		# 5. Lower-center boulder cluster (with wide open cobble & sandy passages all around it)
		PackedVector2Array([
			Vector2(125.0, 780.0), Vector2(230.0, 830.0), Vector2(315.0, 950.0),
			Vector2(290.0, 1030.0), Vector2(155.0, 1060.0), Vector2(15.0, 1145.0),
			Vector2(-85.0, 1130.0), Vector2(-125.0, 1020.0), Vector2(-35.0, 905.0),
			Vector2(40.0, 810.0),
		]),
	]

	# Bounding candidate boxes for fast enemy spawn sampling (filtered by _is_point_walkable)
	_walkable_rects.append(Rect2(Vector2(-560.0, 480.0), Vector2(1100.0, 820.0)))
	_walkable_rects.append(Rect2(Vector2(-640.0, -320.0), Vector2(1240.0, 780.0)))
	_walkable_rects.append(Rect2(Vector2(-610.0, -1020.0), Vector2(1200.0, 700.0)))

	# 5. Build invisible cave wall, rock pillar, stalagmite & underground pool colliders
	_build_cave_wall_colliders(parent_node)

	# 6. Decorative cave crystals (original cyan color) & stalagmites tucked along reachable alcoves
	var stal_tex: Texture2D = load(STALAGMITE_PROP_PATH) as Texture2D if ResourceLoader.exists(STALAGMITE_PROP_PATH) else null
	var crys_tex: Texture2D = load(CRYSTAL_PROP_PATH) as Texture2D if ResourceLoader.exists(CRYSTAL_PROP_PATH) else null
	for cp: Vector2 in [
		Vector2(-635.0, -565.0), Vector2(595.0, -455.0),
		Vector2(575.0, 585.0),
	]:
		if crys_tex != null:
			var cspr := Sprite2D.new()
			cspr.name = "CaveCrystalAccent_%d_%d" % [int(cp.x), int(cp.y)]
			cspr.z_index = -3
			cspr.texture = crys_tex
			cspr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			var cs: float = 62.0 / maxf(16.0, float(crys_tex.get_height()))
			cspr.scale = Vector2(cs, cs)
			cspr.position = cp
			parent_node.add_child(cspr)
	if stal_tex != null:
		for sp: Vector2 in [Vector2(-520.0, -955.0), Vector2(465.0, -945.0)]:
			var sspr := Sprite2D.new()
			sspr.name = "CaveStalagmiteAccent_%d" % int(sp.x)
			sspr.z_index = -3
			sspr.texture = stal_tex
			sspr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			sspr.modulate = Color(0.86, 0.78, 0.64, 0.88)
			var ss: float = 72.0 / maxf(16.0, float(stal_tex.get_height()))
			sspr.scale = Vector2(ss, ss)
			sspr.position = sp
			parent_node.add_child(sspr)

	# 7. HUD marker for North Boss Chamber
	_north_chamber_marker = Node2D.new()
	_north_chamber_marker.name = "NorthBossChamberMarker"
	_north_chamber_marker.position = BOSS_SPAWN_POS
	parent_node.add_child(_north_chamber_marker)

	# 8. Glowing cave crystal supply props distributed across open floor in all 3 cave chambers
	for bp: Vector2 in [
		Vector2(360.0, 720.0), Vector2(-280.0, 660.0),
		Vector2(-580.0, -40.0), Vector2(360.0, -60.0),
		Vector2(-320.0, -510.0), Vector2(320.0, -510.0),
		Vector2(-240.0, -830.0), Vector2(240.0, -830.0),
	]:
		_spawn_crystal_supply_prop(bp)


func _spawn_crystal_supply_prop(pos: Vector2) -> void:
	var prop: BreakableProp = _spawn_breakable_prop(pos)
	if prop == null:
		return
	if ResourceLoader.exists(CRYSTAL_PROP_PATH):
		var ctex := load(CRYSTAL_PROP_PATH) as Texture2D
		if ctex != null:
			var spr: Sprite2D = prop.get_node_or_null("Sprite2D") as Sprite2D
			if spr == null:
				for ch: Node in prop.get_children():
					if ch is Sprite2D:
						spr = ch as Sprite2D
						break
			if spr != null:
				spr.texture = ctex
				spr.hframes = 1
				spr.vframes = 1
				spr.frame = 0
				var sf: float = 58.0 / maxf(16.0, float(ctex.get_height()))
				spr.scale = Vector2(sf, sf)
				spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# Add pulsing glowing aura beneath the cave crystal
	var glow := Polygon2D.new()
	glow.name = "CrystalSupplyGlow"
	glow.z_index = -1
	glow.color = Color(0.28, 0.92, 1.0, 0.34)
	var gpts := PackedVector2Array()
	for i: int in range(20):
		var a: float = (float(i) / 20.0) * TAU
		gpts.append(Vector2(cos(a) * 34.0, 8.0 + sin(a) * 16.0))
	glow.polygon = gpts
	prop.add_child(glow)
	var tw := prop.create_tween().set_loops()
	tw.tween_property(glow, "modulate:a", 0.45, 0.8).set_trans(Tween.TRANS_SINE)
	tw.tween_property(glow, "modulate:a", 1.0, 0.8).set_trans(Tween.TRANS_SINE)


func _is_point_walkable(pt: Vector2) -> bool:
	if _outer_floor_poly.is_empty():
		return true
	if not Geometry2D.is_point_in_polygon(pt, _outer_floor_poly):
		return false
	for rpoly: PackedVector2Array in _interior_rock_polys:
		if Geometry2D.is_point_in_polygon(pt, rpoly):
			return false
	return true


func _build_cave_wall_colliders(parent_node: Node) -> void:
	var wall_body := StaticBody2D.new()
	wall_body.name = "ThachDongCaveWalls"
	wall_body.collision_layer = 1
	wall_body.collision_mask = 0
	parent_node.add_child(wall_body)

	var cols: int = int(ceil((ARENA_HALF.x * 2.0) / CAVE_CELL_PX))
	var rows: int = int(ceil((ARENA_HALF.y * 2.0) / CAVE_CELL_PX))
	for row: int in range(rows):
		var cy: float = -ARENA_HALF.y + (float(row) + 0.5) * CAVE_CELL_PX
		var run_start: int = -1
		for col: int in range(cols + 1):
			var is_wall: bool = false
			if col < cols:
				var cx: float = -ARENA_HALF.x + (float(col) + 0.5) * CAVE_CELL_PX
				is_wall = not _is_point_walkable(Vector2(cx, cy))
			if is_wall and run_start < 0:
				run_start = col
			elif not is_wall and run_start >= 0:
				var span: int = col - run_start
				var w: float = float(span) * CAVE_CELL_PX
				var center_x: float = -ARENA_HALF.x + (float(run_start) + float(span) * 0.5) * CAVE_CELL_PX
				var shape_node := CollisionShape2D.new()
				var rect_shape := RectangleShape2D.new()
				rect_shape.size = Vector2(w, CAVE_CELL_PX)
				shape_node.shape = rect_shape
				shape_node.position = Vector2(center_x, cy)
				wall_body.add_child(shape_node)
				run_start = -1


func _spawn_sam() -> void:
	super._spawn_sam()
	if sam != null:
		sam.global_position = START_SPAWN_POS
		if sam.camera != null:
			sam.camera.position = Vector2.ZERO
			sam.camera.reset_smoothing()
			sam.camera.force_update_scroll()


func _on_mission_ready() -> void:
	if sam != null:
		sam.global_position = START_SPAWN_POS
		if sam.camera != null:
			var was_smooth: bool = sam.camera.position_smoothing_enabled
			sam.camera.position_smoothing_enabled = false
			sam.camera.limit_left = int(-ARENA_HALF.x)
			sam.camera.limit_right = int(ARENA_HALF.x)
			sam.camera.limit_top = int(-ARENA_HALF.y)
			sam.camera.limit_bottom = int(ARENA_HALF.y)
			sam.camera.position = Vector2.ZERO
			sam.camera.reset_smoothing()
			sam.camera.force_update_scroll()
			sam.camera.position_smoothing_enabled = was_smooth
	if actors_root != null and sam != null:
		_neo_ally = NEO_ALLY_SCENE.instantiate() as NeoAlly
		actors_root.add_child(_neo_ally)
		_neo_ally.global_position = sam.global_position + Vector2(68.0, -24.0)
		_neo_ally.setup(sam, _enemy_grid, run_state, 1)
	play_dialogue("dlg_s8_thach_dong_intro")
	_attach_bat_portrait_watcher()


func _find_safe_spawn_position() -> Vector2:
	var sam_pos: Vector2 = sam.global_position if sam != null else START_SPAWN_POS
	var vis_rect: Rect2 = _get_visible_world_rect()
	var excl: Rect2 = vis_rect.grow(SPAWN_OFFSCREEN_MARGIN)
	if _walkable_rects.is_empty():
		return _enforce_offscreen_position(BOSS_SPAWN_POS, vis_rect, SPAWN_OFFSCREEN_MARGIN)
	for _attempt: int in range(48):
		var rect: Rect2 = _walkable_rects[_rng.randi_range(0, _walkable_rects.size() - 1)]
		var pad: float = 36.0
		if rect.size.x <= pad * 2.0 or rect.size.y <= pad * 2.0:
			continue
		var cand := Vector2(
			_rng.randf_range(rect.position.x + pad, rect.end.x - pad),
			_rng.randf_range(rect.position.y + pad, rect.end.y - pad)
		)
		if not _is_point_walkable(cand):
			continue
		var d: float = cand.distance_to(sam_pos)
		if d >= 280.0 and d <= 900.0 and not excl.has_point(cand):
			return cand
	return _enforce_offscreen_position(sam_pos + Vector2(0.0, -560.0), vis_rect, SPAWN_OFFSCREEN_MARGIN)


func _attach_bat_portrait_watcher() -> void:
	if _dialogue_box == null or not is_instance_valid(_dialogue_box):
		return
	var spk: Label = _dialogue_box.get_node_or_null("%SpeakerLabel") as Label
	var prt: TextureRect = _dialogue_box.get_node_or_null("%PortraitRect") as TextureRect
	var badge: Control = _dialogue_box.get_node_or_null("%FallbackPortraitBadge") as Control
	if spk == null or prt == null or not ResourceLoader.exists(CAVE_BAT_SPRITE_PATH):
		return
	var btex := load(CAVE_BAT_SPRITE_PATH) as Texture2D
	if btex == null:
		return
	var atlas := AtlasTexture.new()
	atlas.atlas = btex
	atlas.region = Rect2(0.0, 0.0, 256.0, 256.0)
	spk.draw.connect(func() -> void:
		if _dialogue_box == null or not is_instance_valid(_dialogue_box) or not _dialogue_box.visible:
			return
		var is_bat: bool = spk.text == "Dơi Đầu Đàn" or spk.text == L10n.t("Dơi Đầu Đàn")
		if is_bat:
			if badge != null:
				badge.visible = false
			if prt.texture != atlas:
				prt.texture = atlas
				prt.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				prt.visible = true
	)


func _on_mission_physics_process(_delta: float) -> void:
	if not _fov_expanded and run_state != null:
		var reached_mid: bool = sam != null and sam.global_position.y <= 120.0 and run_state.elapsed_time >= 14.0
		if run_state.elapsed_time >= 45.0 or reached_mid:
			_trigger_kcd_fov_expansion()

	if _fov_expanded and not _boss_spawned and not _mission_ended and sam != null:
		if sam.global_position.y <= -620.0:
			_spawn_iphone8_boss()


func _trigger_kcd_fov_expansion() -> void:
	_fov_expanded = true
	if run_state != null:
		run_state.temp_modifiers["camera_zoom_out"] = 0.14
	if sam != null:
		sam.invalidate_stats_cache()
	_objective_text = "KCD đã mở rộng góc nhìn! Tiến lên đại sảnh phía Bắc đối đầu Boss!"
	_update_mission_hud()
	play_dialogue("dlg_s8_kcd_fov")


func _check_victory_condition() -> void:
	if _mission_ended or mission_data == null or run_state == null:
		return
	if not _boss_spawned and run_state.elapsed_time >= mission_data.duration_sec:
		_spawn_iphone8_boss()


func _spawn_iphone8_boss() -> void:
	if _boss_spawned:
		return
	_boss_spawned = true
	var spawn_at: Vector2 = BOSS_SPAWN_POS
	if sam != null and sam.global_position.distance_to(BOSS_SPAWN_POS) < 220.0:
		spawn_at = BOSS_SPAWN_POS + Vector2(0.0, -220.0)
	_boss = spawn_campaign_boss(IPHONE_8_BOSS_SCENE, spawn_at, "BOSS: iPhone 8", "boss_neo") as Iphone8Boss
	if _boss != null:
		if _boss.sprite != null and ResourceLoader.exists(BOSS_IPHONE_8_ART_PATH):
			var btex := load(BOSS_IPHONE_8_ART_PATH) as Texture2D
			if btex != null:
				_boss.sprite.texture = btex
				_boss.sprite.hframes = 1
				_boss.sprite.vframes = 1
				_boss.sprite.frame = 0
				var sf: float = 190.0 / maxf(16.0, float(btex.get_height()))
				_boss.sprite.scale = Vector2(sf, sf)
				_boss.sprite.offset = Vector2(0.0, -34.0 / sf)
				_boss.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				_boss.sprite.visible = true
				_boss._has_sprite_sheet = true
		_boss.hp_changed.connect(_on_boss_hp_changed)
		_boss.defeated.connect(_on_boss_defeated)
	_objective_text = "Cùng Neo đánh bại Boss iPhone 8 trong Đại Sảnh Thạch Động!"
	_update_mission_hud()
	play_dialogue("dlg_s8_iphone8_boss")


func _on_boss_hp_changed(cur_hp: float, max_hp_val: float) -> void:
	if _hud != null and _hud.has_method("update_boss_bar"):
		_hud.call("update_boss_bar", cur_hp > 0.0, "BOSS: iPhone 8", cur_hp, max_hp_val)


func _on_boss_defeated(world_pos: Vector2) -> void:
	_boss = null
	_boss_defeated = true
	clear_all_combat_hazards()
	clear_enemies_except()
	if _hud != null and _hud.has_method("update_boss_bar"):
		_hud.call("update_boss_bar", false)
	if run_state != null:
		run_state.kills += 1
	_spawn_s8_pickup(world_pos)


func _spawn_s8_pickup(pos: Vector2) -> void:
	if _pickup_spawned:
		return
	_pickup_spawned = true
	_pickup_node = spawn_galaxy_pickup(
		ITEM_GALAXY_S8_PATH,
		pos,
		Color(0.32, 0.88, 1.0, 1.0),
		_on_s8_pickup_collected
	)
	_play_sfx_safe("beacon_alert", 0.0)
	_objective_text = "Thu hồi mảnh Galaxy S8 (Màn Hình Vô Cực)!"
	_update_mission_hud()


func _on_s8_pickup_collected() -> void:
	if _mission_ended or _pickup_collected:
		return
	_pickup_collected = true
	var pickup_pos: Vector2 = _pickup_node.global_position if (_pickup_node != null and is_instance_valid(_pickup_node)) else BOSS_SPAWN_POS
	_pickup_node = null

	var cp: Node = _get_campaign_progress()
	var newly_claimed: bool = false
	if cp != null and cp.has_method("claim_permanent_upgrade"):
		newly_claimed = bool(cp.call("claim_permanent_upgrade", "perm_s8_infinity_display", "s8_infinity_display"))
	if newly_claimed:
		_newly_unlocked_perm_id = "perm_s8_infinity_display"
	if run_state != null:
		run_state.temp_modifiers.erase("camera_zoom_out")
	refresh_player_loadout()

	show_item_acquire_showcase(
		pickup_pos,
		ITEM_GALAXY_S8_PATH,
		"GALAXY S8",
		"Màn Hình Vô Cực",
		"Mở rộng vĩnh viễn góc nhìn camera chiến trường (+0.14 zoom out)!",
		Color(0.32, 0.88, 1.0, 1.0),
		func() -> void:
			play_dialogue("dlg_s8_victory", _on_victory_dialogue_finished),
		ITEM_S8_VISOR_PATH if ResourceLoader.exists(ITEM_S8_VISOR_PATH) else "",
		"Mở rộng góc nhìn"
	)


func _on_victory_dialogue_finished() -> void:
	_complete_mission_victory()


func _update_mission_hud() -> void:
	if _pickup_node != null and is_instance_valid(_pickup_node):
		update_hud_beacon(_pickup_node, "Galaxy S8")
	elif _fov_expanded and not _boss_spawned and _north_chamber_marker != null and is_instance_valid(_north_chamber_marker):
		update_hud_beacon(_north_chamber_marker, "Đại Sảnh Boss")
	else:
		update_hud_beacon(null, "")
