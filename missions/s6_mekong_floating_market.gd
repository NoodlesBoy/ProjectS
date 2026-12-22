class_name S6MekongFloatingMarketMission
extends MissionControllerBase

## Playable Mission S6: Miền Tây — Chợ Nổi
## 1. West Riverbank (Start): Grassy earth bank, trees, white egrets, start gate, fruit crates & pearl clams.
## 2. Interconnected Bridges, Stairs, Floating Planks, Basket Boats & Ghe -> Boarding Dock where Old Man waits.
## 3. Meet Old Man at Boarding Dock -> dlg_s6_old_man_meet -> Old Man & Sam board the new Mekong Fishing Boat.
## 4. Long River Escort (4 Waves + Mini-Boss Cá Tra Khổng Lồ "2 Râu"):
##    - Wave 1: Cá Rô Máy + Muỗi Drone
##    - Wave 2: Cá Rô Máy + Muỗi Drone + Cóc Pháo (ranged)
##    - Wave 3: Cá Sấu Máy (0.5s water ripple telegraph) + Cóc Pháo + Muỗi Drone
##    - Wave 4: Mini-Boss Cá Tra Khổng Lồ "2 Râu" (3 alternating attacks: boat ram, water-jet sweep, summon Cá Rô Máy)
##    Clearing each wave sails the boat 380px eastward until docking at the East Bank.
## 5. East Bank Gift & Exit Gate:
##    Old Man gifts Galaxy S6 piece + Parry Shield -> Showcase + dlg_s6_boat_victory -> ExitHallGate unlocks to S7.

enum StagePhase {
	EXPLORE,
	MEET_OLD_MAN,
	BOARDING_BOAT,
	ESCORT_FIGHT,
	ESCORT_SAILING,
	DOCKED_EAST
}

const BOAT_SCENE: PackedScene = preload("res://world/mekong_fruit_boat.tscn")
const OLD_MAN_SCENE: PackedScene = preload("res://actors/allies/old_man_boat_npc.tscn")

const MEKONG_RIVER_SHADER_PATH: String = "res://shaders/mekong_river.gdshader"
const MEKONG_RIVER_TILE_PATH: String = "res://assets/tiles/mekong_river_tile.png"
const MEKONG_DECK_TILE_PATH: String = "res://assets/tiles/mekong_boat_deck_tile.png"
const WEST_BANK_SPRITE_PATH: String = "res://assets/sprites/prop_mekong_west_bank.png"
const EAST_BANK_SPRITE_PATH: String = "res://assets/sprites/prop_mekong_east_bank.png"
const WOODEN_BRIDGE_PROP_PATH: String = "res://assets/sprites/prop_mekong_wooden_bridge.png"
const LOG_RAFT_PROP_PATH: String = "res://assets/sprites/prop_mekong_log_raft.png"
const BOARDING_DOCK_PROP_PATH: String = "res://assets/sprites/prop_mekong_boarding_dock.png"
const ROUND_RAFT_PROP_PATH: String = "res://assets/sprites/prop_mekong_round_raft.png"
const BASKET_BOAT_PROP_PATH: String = "res://assets/sprites/prop_mekong_basket_boat.png"
const FULL_HEAL_PROP_PATH: String = "res://assets/sprites/prop_mekong_full_heal.png"
const BANK_GRASS_TILE_PATH: String = "res://assets/tiles/mekong_bank_floor_tile.png"
const HULL_PROP_PATH: String = "res://assets/sprites/prop_mekong_wooden_hull.png"
const FISHING_BOAT_PROP_PATH: String = "res://assets/sprites/prop_mekong_fishing_boat.png"
const MARKET_BOAT_PROP_PATH: String = "res://assets/sprites/prop_mekong_market_boat.png"
const MARKET_BOAT_EAST_PATH: String = "res://assets/sprites/prop_mekong_market_boat_east.png"
const MARKET_BOAT_WEST_PATH: String = "res://assets/sprites/prop_mekong_market_boat_west.png"
const ISLET_PROP_PATH: String = "res://assets/sprites/prop_mekong_islet.png"
const ISLET_V2_PROP_PATH: String = "res://assets/sprites/prop_mekong_islet_v2.png"
const ISLET_V3_PROP_PATH: String = "res://assets/sprites/prop_mekong_islet_v3.png"
const FRUIT_CRATE_PROP_PATH: String = "res://assets/sprites/prop_mekong_fruit_crate.png"
const EGRET_PROP_PATH: String = "res://assets/sprites/prop_mekong_egret_sheet.png"
const RIVER_FISH_PROP_PATH: String = "res://assets/sprites/prop_mekong_river_fish.png"
const PEARL_WHITE_PATH: String = "res://assets/sprites/prop_mekong_pearl_white.png"
const PEARL_GOLD_PATH: String = "res://assets/sprites/prop_mekong_pearl_gold.png"
const PEARL_BLACK_PATH: String = "res://assets/sprites/prop_mekong_pearl_black.png"
const PALM_PROP_PATH: String = "res://assets/sprites/prop_mekong_palm.png"
const TREE_PROP_PATH: String = "res://assets/sprites/prop_tra_su_tree.png"
const LILYPAD_PROP_PATH: String = "res://assets/sprites/prop_mekong_lilypad.png"
const OLD_MAN_BOAT_SHEET_PATH: String = "res://assets/sprites/old_man_boat_sheet.png"
const S6_GIFT_SPRITE_PATH: String = "res://assets/sprites/prop_mekong_s6_gift.png"
const SHIELD_PARRY_SPRITE_PATH: String = "res://assets/sprites/prop_mekong_shield_parry.png"
const ITEM_GALAXY_S6_PATH: String = "res://assets/sprites/item_galaxy_s6.png"

const ARENA_HALF: Vector2 = Vector2(3080.0, 1080.0)
const MAIN_DECK_HALF_SIZE: Vector2 = Vector2(280.0, 76.0)
const BOAT_START_POS: Vector2 = Vector2(335.0, 62.0)
const BOAT_END_POS: Vector2 = Vector2(1720.0, 62.0)
const OLD_MAN_DOCK_POS: Vector2 = Vector2(-240.0, 48.0)
const OLD_MAN_HELM_OFFSET: Vector2 = Vector2(422.0, -5.0)
const OLD_MAN_EAST_POS: Vector2 = Vector2(2230.0, 28.0)

const ESCORT_TOTAL_WAVES: int = 5
const ESCORT_WAVE_INTERVAL: float = 14.0
const SAIL_CRUISE_SPEED_PX: float = 42.0
const SAIL_SURGE_SPEED_PX: float = 145.0

const START_SPAWN_POS: Vector2 = Vector2(-1840.0, 50.0)
const S6_PICKUP_POS: Vector2 = Vector2(2460.0, 20.0)
const SHIELD_PICKUP_POS: Vector2 = Vector2(1890.0, 62.0)
const BOAT_MAX_HP: float = 250.0
const WATER_CELL_PX: float = 16.0

@onready var color_overlay_rect: ColorRect = $ColorFilterLayer/ColorOverlay

var _color_shader_mat: ShaderMaterial = null
var _boat_node: MekongFruitBoat = null
var _old_man_npc: OldManBoatNpc = null
var _water_body: StaticBody2D = null
var _east_dock_body: StaticBody2D = null
var _east_gangplank_vis: Node2D = null
var _boarding_bridge_vis: Node2D = null
var _shield_gift_node: GalaxySPickup = null
var _shield_collected: bool = false
var _river_sprite: Sprite2D = null
var _river_shader_mat: ShaderMaterial = null

var _drifting_boats: Array[Dictionary] = []
var _river_props_layer: Node2D = null
var _fish_schools: Array[Dictionary] = []
var _egret_nodes: Array[Dictionary] = []
var _floating_rafts: Array[Dictionary] = []
var _walkable_rects: Array[Rect2] = []
var _walkable_ellipses: Array[Dictionary] = []
var _spawnable_rects: Array[Rect2] = []
var _last_safe_sam_pos: Vector2 = START_SPAWN_POS
var _boat_deck_breakables: Array[BreakableProp] = []
var _boat_full_heals: Array[Area2D] = []
var _pending_croc_spawns: Array[Dictionary] = []

var _phase: StagePhase = StagePhase.EXPLORE
var _escort_wave_idx: int = 0
var _escort_next_wave_timer: float = 0.0
var _escort_wave_enemies: Array[EnemyBase] = []
var _mini_boss: EnemyBase = null
var _mini_boss_spawned: bool = false
var _boss_skill_timer: float = 3.8
var _boss_skill_step: int = 0
var _boat_shake_timer: float = 0.0
var _boat_heal_timer: float = 16.0
var _explore_wave_timer: float = 5.5
var _sail_target_x: float = 200.0
var _scenery_time: float = 0.0
var _boat_attack_timer: float = 1.75
var _pickup_spawned: bool = false
var _pickup_collected: bool = false
var _pickup_node: GalaxySPickup = null


func _get_mission_id() -> String:
	return "s6"


func _get_bgm_track_id() -> String:
	return "combat_mekong"


func _get_initial_objective_text() -> String:
	return "Chiến đấu dọc bờ sông và lần theo cầu gỗ, thuyền thúng tìm Ông Lão ở đầu bến thuyền"


func _should_process_spawning() -> bool:
	return (_phase == StagePhase.EXPLORE or _phase == StagePhase.BOARDING_BOAT) and not _pickup_spawned and not _mission_ended


func _on_mission_setup_visuals() -> void:
	_color_shader_mat = setup_amoled_color_overlay(color_overlay_rect)
	_setup_mekong_river_backdrop()


func _build_tiled_arena(_half: Vector2, _floor_path: String, _wall_path: String) -> bool:
	_arena_playable_half = ARENA_HALF
	return true


func _build_mission_landmarks() -> void:
	var world_node: Node = get_node_or_null("World")
	var parent_node: Node = world_node if world_node != null else self

	_walkable_rects.clear()
	_walkable_ellipses.clear()
	_spawnable_rects.clear()
	_boat_deck_breakables.clear()
	_boat_full_heals.clear()
	_egret_nodes.clear()
	_floating_rafts.clear()
	_pending_croc_spawns.clear()

	# --- 1. Walkable Zones ---
	var west_bank := Rect2(Vector2(-2520.0, -720.0), Vector2(1180.0, 1440.0))
	var east_bank := Rect2(Vector2(2020.0, -640.0), Vector2(960.0, 1280.0))

	var plank_n1 := Rect2(Vector2(-1200.0, -410.0), Vector2(260.0, 110.0))
	var plank_s1 := Rect2(Vector2(-1190.0, 413.0), Vector2(260.0, 110.0))

	var basket_n := Rect2(Vector2(-910.0, -455.0), Vector2(190.0, 190.0))
	var basket_s := Rect2(Vector2(-890.0, 373.0), Vector2(190.0, 190.0))

	var ghe_north := Rect2(Vector2(-640.0, -480.0), Vector2(360.0, 230.0))
	var ghe_south := Rect2(Vector2(-630.0, 353.0), Vector2(360.0, 230.0))
	var boarding_dock := Rect2(Vector2(-420.0, -45.0), Vector2(360.0, 225.0))

	var main_boat_rect := Rect2(BOAT_START_POS - Vector2(280.0, 76.0), Vector2(560.0, 152.0))

	# Continuous center wooden bridge chain from West Bank (banana plant edge) to Boarding Dock
	# Walkable strip (y: 76..104) aligns Sam's boots squarely on top of the flat wooden plank surface!
	var center_bridges: Array[Rect2] = [
		Rect2(Vector2(-1375.0, 76.0), Vector2(335.0, 28.0)),
		Rect2(Vector2(-1060.0, 76.0), Vector2(360.0, 28.0)),
		Rect2(Vector2(-730.0, 76.0), Vector2(340.0, 28.0)),
	]
	var center_bridge_visuals: Array[Rect2] = [
		Rect2(Vector2(-1375.0, 42.0), Vector2(335.0, 116.0)),
		Rect2(Vector2(-1060.0, 42.0), Vector2(360.0, 116.0)),
		Rect2(Vector2(-730.0, 42.0), Vector2(340.0, 116.0)),
	]
	# North diagonal raft (-1425,-165)->(-1195,-330) meets PlankN1 left edge cleanly without overlapping on top!
	var north_diag_rect := Rect2(Vector2(-1452.0, -295.5), Vector2(284.0, 96.0))
	var south_entry_rect := Rect2(Vector2(-1405.0, 420.0), Vector2(225.0, 96.0))
	var side_raft_entries: Array[Rect2] = [north_diag_rect, south_entry_rect]
	var bridges: Array[Rect2] = [
		Rect2(Vector2(-970.0, -395.0), Vector2(90.0, 80.0)),
		Rect2(Vector2(-950.0, 428.0), Vector2(85.0, 80.0)),
		Rect2(Vector2(-855.0, -280.0), Vector2(80.0, 385.0)),
		Rect2(Vector2(-845.0, 105.0), Vector2(80.0, 290.0)),
		Rect2(Vector2(-740.0, -400.0), Vector2(120.0, 80.0)),
		Rect2(Vector2(-720.0, 428.0), Vector2(110.0, 80.0)),
		Rect2(Vector2(-520.0, -270.0), Vector2(82.0, 375.0)),
		Rect2(Vector2(-510.0, 105.0), Vector2(82.0, 270.0)),
		Rect2(Vector2(-410.0, -315.0), Vector2(85.0, 280.0)),
		Rect2(Vector2(-410.0, 155.0), Vector2(85.0, 260.0)),
	]
	var boarding_bridge := Rect2(Vector2(-85.0, 10.0), Vector2(175.0, 104.0))

	_spawnable_rects = [west_bank, plank_n1, plank_s1, basket_n, basket_s, ghe_north, ghe_south, boarding_dock]
	# Use exact organic ellipses for riverbanks, round rafts, and oval basket boats so Sam NEVER walks on corner water!
	_walkable_ellipses = [
		{"center": Vector2(-1910.0, 60.0), "rx": 545.0, "ry": 560.0},
		{"center": basket_n.get_center(), "rx": 86.0, "ry": 86.0},
		{"center": basket_s.get_center(), "rx": 86.0, "ry": 86.0},
		{"center": ghe_north.get_center(), "rx": 162.0, "ry": 96.0},
		{"center": ghe_south.get_center(), "rx": 162.0, "ry": 96.0},
	]
	_walkable_rects.append_array([plank_n1, plank_s1, boarding_dock])
	_walkable_rects.append_array(center_bridges)
	_walkable_rects.append(Rect2(Vector2(-1450.0, 72.0), Vector2(120.0, 40.0)))
	_walkable_rects.append(south_entry_rect)
	_walkable_rects.append(Rect2(Vector2(-1590.0, 395.0), Vector2(210.0, 125.0)))
	# Diagonal walkable steps along North diagonal raft (-1425,-165) -> (-1185,-335)
	for step_i: int in range(7):
		var t: float = float(step_i) / 6.0
		var pt := Vector2(lerpf(-1425.0, -1185.0, t), lerpf(-165.0, -335.0, t))
		_walkable_rects.append(Rect2(pt - Vector2(46.0, 46.0), Vector2(92.0, 92.0)))
	_walkable_rects.append_array(bridges)
	_walkable_rects.append(boarding_bridge)

	# --- 2. Build Riverbanks ---
	_build_mekong_riverbank(parent_node, west_bank, "WestRiverbank", true)
	_build_mekong_riverbank(parent_node, east_bank, "EastRiverbank", false)

	# --- 3. Build Center Wooden Bridges, Side Floating Log Rafts, Basket Boats & Satellite Ghe ---
	for i: int in range(center_bridge_visuals.size()):
		_build_bridge_visual(parent_node, center_bridge_visuals[i], "CenterBridge_%d" % i)
	_build_floating_plank_visual(parent_node, north_diag_rect, "SideRaftEntry_0", -3, -0.585)
	_build_floating_plank_visual(parent_node, south_entry_rect, "SideRaftEntry_1", -2, 0.0)
	for i: int in range(bridges.size()):
		_build_raft_connector_visual(parent_node, bridges[i], "RaftConnector_%d" % i)
	_boarding_bridge_vis = _build_raft_connector_visual(parent_node, boarding_bridge, "BoardingBridge")

	for p_info: Array in [[plank_n1, "PlankN1"], [plank_s1, "PlankS1"]]:
		_build_floating_plank_visual(parent_node, p_info[0] as Rect2, String(p_info[1]))
	_build_boarding_dock_visual(parent_node, boarding_dock, "BoardingDock")

	for b_info: Array in [[basket_n, "RoundRaftN"], [basket_s, "RoundRaftS"]]:
		_build_round_raft_visual(parent_node, b_info[0] as Rect2, String(b_info[1]))

	_build_satellite_boat(parent_node, ghe_north, "BasketBoatNorth")
	_build_satellite_boat(parent_node, ghe_south, "BasketBoatSouth")

	var east_gangplank_rect := Rect2(Vector2(2000.0, 6.0), Vector2(100.0, 112.0))
	_east_gangplank_vis = _build_bridge_visual(parent_node, east_gangplank_rect, "EastDockGangplank")
	if _east_gangplank_vis != null:
		_east_gangplank_vis.visible = false

	# --- 4. Build New Mekong Fishing Boat (clean PNG sprite, z_index=-3 so East Bank trees overlap naturally) ---
	_boat_node = BOAT_SCENE.instantiate() as MekongFruitBoat
	parent_node.add_child(_boat_node)
	_boat_node.z_index = -3
	_boat_node.global_position = BOAT_START_POS
	_boat_node.set_deck_size(MAIN_DECK_HALF_SIZE)
	_set_main_boat_hull_walls(false)
	if _boat_node.sprite != null:
		var boat_art_path: String = FISHING_BOAT_PROP_PATH if ResourceLoader.exists(FISHING_BOAT_PROP_PATH) else HULL_PROP_PATH
		if ResourceLoader.exists(boat_art_path):
			var b_tex := load(boat_art_path) as Texture2D
			if b_tex != null:
				_boat_node.sprite.texture = b_tex
				_boat_node.sprite.scale = Vector2(
					960.0 / maxf(16.0, float(b_tex.get_width())),
					360.0 / maxf(16.0, float(b_tex.get_height()))
				)
				_boat_node.sprite.position = Vector2(0.0, -34.0)
				_boat_node.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				_boat_node.sprite.visible = true

	# --- 5. Old Man NPC waiting at the Boarding Dock (NOT on the boat yet!) ---
	_old_man_npc = OLD_MAN_SCENE.instantiate() as OldManBoatNpc
	if actors_root != null:
		actors_root.add_child(_old_man_npc)
	else:
		parent_node.add_child(_old_man_npc)
	_old_man_npc.global_position = OLD_MAN_DOCK_POS
	_old_man_npc.setup_boat(BOAT_MAX_HP)
	if _old_man_npc.sprite != null and not _old_man_npc.sprite.visible and ResourceLoader.exists(OLD_MAN_BOAT_SHEET_PATH):
		var om_tex := load(OLD_MAN_BOAT_SHEET_PATH) as Texture2D
		if om_tex != null:
			_old_man_npc.sprite.texture = om_tex
			_old_man_npc.sprite.hframes = clampi(roundi(float(om_tex.get_width()) / maxf(1.0, float(om_tex.get_height()))), 1, 8)
			_old_man_npc.sprite.vframes = 1
			var sf: float = 98.0 / maxf(16.0, float(om_tex.get_height()))
			_old_man_npc.sprite.scale = Vector2(sf, sf)
			_old_man_npc.sprite.offset = Vector2(0.0, -20.0 / sf)
			_old_man_npc.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			_old_man_npc.sprite.visible = true
			if _old_man_npc.fallback_visual != null:
				_old_man_npc.fallback_visual.visible = false
	_old_man_npc.boat_hp_changed.connect(_on_boat_hp_changed)
	_old_man_npc.boat_destroyed.connect(_on_boat_destroyed)

	# --- 6. Riverbank Trees, Mossy Islets, Decorative Egrets & Fish Schools ---
	_setup_mekong_scenery(parent_node)

	# --- 8. Breakables (Fruit Crates & Pearl Clams) ---
	_spawn_zone_breakables_and_crates()

	# --- 9. Water Colliders (active during EXPLORE & BOARDING_BOAT) ---
	_build_water_colliders(parent_node)


func _set_main_boat_hull_walls(enabled: bool, open_right: bool = false) -> void:
	if _boat_node == null:
		return
	var dis: bool = not enabled
	if _boat_node.top_wall != null:
		_boat_node.top_wall.set_deferred("disabled", dis)
	if _boat_node.bottom_wall != null:
		_boat_node.bottom_wall.set_deferred("disabled", dis)
	if _boat_node.left_wall != null:
		_boat_node.left_wall.set_deferred("disabled", dis)
	if _boat_node.right_wall != null:
		_boat_node.right_wall.set_deferred("disabled", dis or open_right)


func _set_water_colliders_enabled(enabled: bool) -> void:
	if _water_body == null:
		return
	for child: Node in _water_body.get_children():
		if child is CollisionShape2D:
			(child as CollisionShape2D).set_deferred("disabled", not enabled)


func _add_tiled_deck_sprite(parent_node: Node, pos: Vector2, deck_size: Vector2, tex_path: String, z_ord: int) -> void:
	if not ResourceLoader.exists(tex_path):
		return
	var tex := load(tex_path) as Texture2D
	if tex == null:
		return
	var spr := Sprite2D.new()
	spr.z_index = z_ord
	spr.position = pos
	spr.texture = tex
	spr.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	spr.region_enabled = true
	spr.region_rect = Rect2(0, 0, deck_size.x, deck_size.y)
	parent_node.add_child(spr)


func _build_mekong_riverbank(parent_node: Node, rect: Rect2, node_name: String, is_west: bool) -> void:
	var bank := Node2D.new()
	bank.name = node_name
	bank.position = rect.get_center()
	bank.z_index = -2
	parent_node.add_child(bank)

	var bank_art_path: String = WEST_BANK_SPRITE_PATH if (is_west or not ResourceLoader.exists(EAST_BANK_SPRITE_PATH)) else EAST_BANK_SPRITE_PATH
	if ResourceLoader.exists(bank_art_path):
		var wb_tex := load(bank_art_path) as Texture2D
		if wb_tex != null:
			var spr := Sprite2D.new()
			spr.texture = wb_tex
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			spr.flip_h = (not is_west and bank_art_path == WEST_BANK_SPRITE_PATH)
			spr.scale = Vector2(
				(rect.size.x * 1.12) / maxf(16.0, float(wb_tex.get_width())),
				(rect.size.y * 1.08) / maxf(16.0, float(wb_tex.get_height()))
			)
			spr.z_index = 0
			bank.add_child(spr)
			return

	var hw: float = rect.size.x * 0.5
	var hh: float = rect.size.y * 0.5

	var mud_pts := _build_organic_bank_polygon(hw + 22.0, hh + 18.0, 96.0, is_west)
	var mud := Polygon2D.new()
	mud.polygon = mud_pts
	mud.color = Color(0.32, 0.25, 0.16, 0.92)
	bank.add_child(mud)

	var grass_rim_pts := _build_organic_bank_polygon(hw + 10.0, hh + 8.0, 88.0, is_west)
	var grass_rim := Polygon2D.new()
	grass_rim.polygon = grass_rim_pts
	grass_rim.color = Color(0.28, 0.44, 0.22, 1.0)
	bank.add_child(grass_rim)

	var inner_pts := _build_organic_bank_polygon(hw, hh, 82.0, is_west)
	var grass_fill := Polygon2D.new()
	grass_fill.polygon = inner_pts
	grass_fill.uv = inner_pts
	grass_fill.z_index = -3
	var tile_path: String = BANK_GRASS_TILE_PATH if ResourceLoader.exists(BANK_GRASS_TILE_PATH) else MEKONG_DECK_TILE_PATH
	if ResourceLoader.exists(tile_path):
		var g_tex := load(tile_path) as Texture2D
		if g_tex != null:
			grass_fill.texture = g_tex
			grass_fill.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
			grass_fill.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	else:
		grass_fill.color = Color(0.34, 0.50, 0.24, 1.0)
	bank.add_child(grass_fill)


func _build_organic_bank_polygon(hw: float, hh: float, corner_r: float, is_west: bool) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var r: float = minf(corner_r, minf(hw * 0.45, hh * 0.45))
	var corners: Array[Array] = [
		[Vector2(-hw + r, -hh + r), PI, PI * 1.5],
		[Vector2(hw - r, -hh + r), PI * 1.5, TAU],
		[Vector2(hw - r, hh - r), 0.0, PI * 0.5],
		[Vector2(-hw + r, hh - r), PI * 0.5, PI],
	]
	for c_info: Array in corners:
		var center: Vector2 = c_info[0] as Vector2
		var a0: float = float(c_info[1])
		var a1: float = float(c_info[2])
		for s: int in range(8):
			var t: float = float(s) / 7.0
			var a: float = lerpf(a0, a1, t)
			var p: Vector2 = center + Vector2(cos(a) * r, sin(a) * r)
			# Gentle organic shoreline wave along the river-facing edge
			if (is_west and p.x > 0.0) or (not is_west and p.x < 0.0):
				p.x += sin(p.y * 0.014) * 14.0
			pts.append(p)
	return pts


func _build_stair_ramp_visual(parent_node: Node, rect: Rect2, node_name: String) -> void:
	var ramp := Node2D.new()
	ramp.name = node_name
	ramp.position = rect.get_center()
	ramp.z_index = -2
	parent_node.add_child(ramp)
	_add_tiled_deck_sprite(ramp, Vector2.ZERO, rect.size, MEKONG_DECK_TILE_PATH, -2)

	var hw: float = rect.size.x * 0.5
	var hh: float = rect.size.y * 0.5
	var step_x: float = -hw + 18.0
	while step_x < hw - 10.0:
		var step_line := Line2D.new()
		step_line.points = PackedVector2Array([Vector2(step_x, -hh + 4.0), Vector2(step_x, hh - 4.0)])
		step_line.width = 3.0
		step_line.default_color = Color(0.24, 0.14, 0.06, 0.85)
		ramp.add_child(step_line)
		step_x += 22.0
	for sy: float in [-hh, hh]:
		var rail := Line2D.new()
		rail.points = PackedVector2Array([Vector2(-hw, sy), Vector2(hw, sy)])
		rail.width = 5.0
		rail.default_color = Color(0.22, 0.12, 0.05, 0.95)
		ramp.add_child(rail)


func _build_bridge_visual(parent_node: Node, rect: Rect2, node_name: String) -> Node2D:
	var bridge := Node2D.new()
	bridge.name = node_name
	bridge.position = rect.get_center()
	bridge.z_index = -2
	parent_node.add_child(bridge)
	if rect.size.x >= rect.size.y and ResourceLoader.exists(WOODEN_BRIDGE_PROP_PATH):
		var br_tex := load(WOODEN_BRIDGE_PROP_PATH) as Texture2D
		if br_tex != null:
			var spr := Sprite2D.new()
			spr.texture = br_tex
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			spr.scale = Vector2(
				(rect.size.x * 1.06) / maxf(16.0, float(br_tex.get_width())),
				(rect.size.y * 1.38) / maxf(16.0, float(br_tex.get_height()))
			)
			spr.position = Vector2(0.0, 26.0)
			bridge.add_child(spr)
			return bridge
	return _build_raft_connector_visual(parent_node, rect, node_name + "_Fallback")


func _build_raft_connector_visual(parent_node: Node, rect: Rect2, node_name: String) -> Node2D:
	var conn := Node2D.new()
	conn.name = node_name
	conn.position = rect.get_center()
	conn.z_index = -4
	parent_node.add_child(conn)
	if not ResourceLoader.exists(LOG_RAFT_PROP_PATH):
		return conn
	var lr_tex := load(LOG_RAFT_PROP_PATH) as Texture2D
	if lr_tex == null:
		return conn
	# Keep rafts strictly horizontal (rotation = 0) so they lie flat on the water; never draw logs touching bridge pilings (y: 44..216)
	var is_vertical: bool = rect.size.y > rect.size.x * 1.1
	var y_start: float = -rect.size.y * 0.5
	var y_span: float = rect.size.y
	if is_vertical:
		var world_top: float = rect.position.y
		var world_bot: float = rect.end.y
		if world_top < 44.0 and world_bot > 44.0:
			world_bot = 44.0
		elif world_top >= 44.0 and world_top < 216.0 and world_bot > 216.0:
			world_top = 216.0
		y_start = world_top - rect.get_center().y
		y_span = maxf(48.0, world_bot - world_top)
	var rows: int = maxi(1, int(ceil(y_span / 92.0))) if is_vertical else 1
	var row_h: float = y_span / float(rows)
	for r_idx: int in range(rows):
		var spr := Sprite2D.new()
		spr.texture = lr_tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		spr.scale = Vector2(
			(rect.size.x * 1.18) / maxf(16.0, float(lr_tex.get_width())),
			(row_h * 1.24) / maxf(16.0, float(lr_tex.get_height()))
		)
		spr.position = Vector2(0.0, y_start + (float(r_idx) + 0.5) * row_h)
		conn.add_child(spr)
	return conn


func _build_floating_plank_visual(parent_node: Node, rect: Rect2, node_name: String, z_ord: int = -3, rot_rad: float = 0.0) -> void:
	var plank := Node2D.new()
	plank.name = node_name
	plank.position = rect.get_center()
	plank.rotation = rot_rad
	plank.z_index = z_ord
	parent_node.add_child(plank)

	var hw: float = rect.size.x * 0.5
	var hh: float = rect.size.y * 0.5
	var foam := Polygon2D.new()
	var oval_pts := PackedVector2Array()
	for i: int in range(24):
		var a: float = (TAU * float(i)) / 24.0
		oval_pts.append(Vector2(cos(a) * (hw + 6.0), sin(a) * (hh + 4.0)))
	foam.polygon = oval_pts
	foam.color = Color(0.58, 0.94, 0.90, 0.16)
	plank.add_child(foam)

	if ResourceLoader.exists(LOG_RAFT_PROP_PATH):
		var lr_tex := load(LOG_RAFT_PROP_PATH) as Texture2D
		if lr_tex != null:
			var spr := Sprite2D.new()
			spr.texture = lr_tex
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			spr.scale = Vector2(
				(rect.size.x * 1.06) / maxf(16.0, float(lr_tex.get_width())),
				(rect.size.y * 1.10) / maxf(16.0, float(lr_tex.get_height()))
			)
			plank.add_child(spr)

	_floating_rafts.append({
		"node": plank, "foam": foam, "rect": rect,
		"base_y": rect.get_center().y, "sink": 0.0, "phase": float(_floating_rafts.size()) * 1.1
	})


func _build_boarding_dock_visual(parent_node: Node, rect: Rect2, node_name: String) -> void:
	var dock := Node2D.new()
	dock.name = node_name
	dock.position = rect.get_center()
	dock.z_index = -3
	parent_node.add_child(dock)

	var hw: float = rect.size.x * 0.5
	var hh: float = rect.size.y * 0.5
	var foam := Polygon2D.new()
	var oval_pts := PackedVector2Array()
	for i: int in range(24):
		var a: float = (TAU * float(i)) / 24.0
		oval_pts.append(Vector2(cos(a) * (hw + 8.0), sin(a) * (hh + 6.0)))
	foam.polygon = oval_pts
	foam.color = Color(0.58, 0.94, 0.90, 0.16)
	dock.add_child(foam)

	var dock_path: String = BOARDING_DOCK_PROP_PATH if ResourceLoader.exists(BOARDING_DOCK_PROP_PATH) else LOG_RAFT_PROP_PATH
	if ResourceLoader.exists(dock_path):
		var d_tex := load(dock_path) as Texture2D
		if d_tex != null:
			var spr := Sprite2D.new()
			spr.texture = d_tex
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			spr.scale = Vector2(
				(rect.size.x * 1.12) / maxf(16.0, float(d_tex.get_width())),
				(rect.size.y * 1.14) / maxf(16.0, float(d_tex.get_height()))
			)
			dock.add_child(spr)

	_floating_rafts.append({
		"node": dock, "foam": foam, "rect": rect,
		"base_y": rect.get_center().y, "sink": 0.0, "phase": float(_floating_rafts.size()) * 1.1
	})


func _build_round_raft_visual(parent_node: Node, rect: Rect2, node_name: String) -> void:
	var raft := Node2D.new()
	raft.name = node_name
	raft.position = rect.get_center()
	raft.z_index = -3
	parent_node.add_child(raft)

	var rad: float = minf(rect.size.x, rect.size.y) * 0.48
	if ResourceLoader.exists(ROUND_RAFT_PROP_PATH):
		var rr_tex := load(ROUND_RAFT_PROP_PATH) as Texture2D
		if rr_tex != null:
			var spr := Sprite2D.new()
			spr.texture = rr_tex
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			spr.scale = Vector2(
				(rect.size.x * 1.14) / maxf(16.0, float(rr_tex.get_width())),
				(rect.size.y * 1.14) / maxf(16.0, float(rr_tex.get_height()))
			)
			raft.add_child(spr)
			return
	var disc := Polygon2D.new()
	var pts := PackedVector2Array()
	for i: int in range(32):
		var a: float = (TAU * float(i)) / 32.0
		pts.append(Vector2(cos(a) * rad, sin(a) * rad))
	disc.polygon = pts
	disc.color = Color(0.56, 0.42, 0.27, 1.0)
	raft.add_child(disc)


func _build_satellite_boat(parent_node: Node, rect: Rect2, node_name: String) -> void:
	var boat := Node2D.new()
	boat.name = node_name
	boat.position = rect.get_center()
	boat.z_index = -3
	parent_node.add_child(boat)

	var art_path: String = BASKET_BOAT_PROP_PATH if ResourceLoader.exists(BASKET_BOAT_PROP_PATH) else HULL_PROP_PATH
	if ResourceLoader.exists(art_path):
		var h_tex := load(art_path) as Texture2D
		if h_tex != null:
			var hull_spr := Sprite2D.new()
			hull_spr.z_index = 0
			hull_spr.texture = h_tex
			hull_spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			hull_spr.scale = Vector2(
				(rect.size.x * 1.15) / maxf(16.0, float(h_tex.get_width())),
				(rect.size.y * 1.15) / maxf(16.0, float(h_tex.get_height()))
			)
			boat.add_child(hull_spr)


func _setup_mekong_scenery(parent_node: Node) -> void:
	var palm_tex: Texture2D = load(PALM_PROP_PATH) as Texture2D if ResourceLoader.exists(PALM_PROP_PATH) else null
	var tree_tex: Texture2D = load(TREE_PROP_PATH) as Texture2D if ResourceLoader.exists(TREE_PROP_PATH) else null
	var lily_tex: Texture2D = load(LILYPAD_PROP_PATH) as Texture2D if ResourceLoader.exists(LILYPAD_PROP_PATH) else null
	var egret_tex: Texture2D = load(EGRET_PROP_PATH) as Texture2D if ResourceLoader.exists(EGRET_PROP_PATH) else null

	for p_pos: Vector2 in []:
		var t_tex: Texture2D = palm_tex if palm_tex != null else tree_tex
		if t_tex != null:
			_create_landmark_obstacle(p_pos, Vector2(52.0, 40.0), t_tex, Color(0.22, 0.55, 0.24, 1.0), 4.6)

	for m_pos: Vector2 in []:
		if tree_tex != null:
			_create_landmark_obstacle(m_pos, Vector2(46.0, 36.0), tree_tex, Color(0.18, 0.48, 0.22, 1.0), 3.4)

	var islet_positions: Array[Vector2] = [
		Vector2(-1060.0, -760.0), Vector2(360.0, -340.0), Vector2(960.0, -330.0),
		Vector2(1540.0, -340.0), Vector2(1860.0, -760.0),
		Vector2(-1020.0, 770.0), Vector2(420.0, 340.0), Vector2(1020.0, 330.0),
		Vector2(1580.0, 340.0), Vector2(1880.0, 770.0)
	]
	var islet_parent: Node = _river_props_layer if _river_props_layer != null else parent_node
	for i: int in range(islet_positions.size()):
		_build_mossy_islet(islet_parent, islet_positions[i], 84.0 + float((i * 2) % 3) * 20.0, tree_tex, lily_tex, i)

	if egret_tex != null:
		var egret_spots: Array[Dictionary] = [
			{"pos": Vector2(-1990.0, 310.0), "flip": false},
			{"pos": Vector2(-1635.0, 235.0), "flip": true},
			{"pos": Vector2(-1725.0, -145.0), "flip": false},
			{"pos": Vector2(-1095.0, -762.0), "flip": false},
			{"pos": Vector2(-995.0, 772.0), "flip": true},
			{"pos": Vector2(395.0, -352.0), "flip": true},
			{"pos": Vector2(920.0, -322.0), "flip": false},
			{"pos": Vector2(1575.0, -342.0), "flip": true},
			{"pos": Vector2(1510.0, -355.0), "flip": false},
			{"pos": Vector2(1825.0, -760.0), "flip": false},
			{"pos": Vector2(385.0, 326.0), "flip": false},
			{"pos": Vector2(455.0, 342.0), "flip": true},
			{"pos": Vector2(1048.0, 315.0), "flip": true},
			{"pos": Vector2(1555.0, 345.0), "flip": false},
			{"pos": Vector2(1905.0, 756.0), "flip": true},
			{"pos": Vector2(2460.0, -195.0), "flip": true},
			{"pos": Vector2(2610.0, 210.0), "flip": false}
		]
		for j: int in range(egret_spots.size()):
			var info: Dictionary = egret_spots[j]
			var eg := Sprite2D.new()
			eg.name = "MekongEgret_%d" % j
			eg.texture = egret_tex
			eg.hframes = 4
			eg.vframes = 1
			eg.frame = j % 4
			eg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			var esf: float = 96.0 / maxf(16.0, float(egret_tex.get_height()))
			eg.scale = Vector2(esf, esf)
			eg.flip_h = bool(info.get("flip", false))
			eg.position = info.get("pos", Vector2.ZERO) as Vector2
			eg.z_index = 1
			parent_node.add_child(eg)
			_egret_nodes.append({"node": eg, "base_y": eg.position.y, "phase": float(j) * 1.15})

	var fish_tex: Texture2D = load(RIVER_FISH_PROP_PATH) as Texture2D if ResourceLoader.exists(RIVER_FISH_PROP_PATH) else null
	_fish_schools.clear()
	for f_idx: int in range(12):
		var school := Node2D.new()
		school.name = "FishSchool_%d" % f_idx
		school.z_index = -7
		# Keep fish strictly inside open river channels (never crossing West or East Riverbanks!)
		var sy: float = -720.0 + float(f_idx) * 125.0
		if absf(sy) < 160.0:
			sy += 300.0
		school.position = Vector2(-1240.0 + float(f_idx) * 260.0, sy)
		var fish_sprites: Array[Node2D] = []
		for k: int in range(4):
			var f_node: Node2D = null
			if fish_tex != null:
				var fspr := Sprite2D.new()
				fspr.texture = fish_tex
				fspr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				var fsf: float = (42.0 + float(k % 2) * 8.0) / maxf(16.0, float(fish_tex.get_width()))
				fspr.scale = Vector2(fsf, fsf)
				fspr.modulate = Color(0.78, 0.96, 0.95, 0.85)
				f_node = fspr
			else:
				var fish := Polygon2D.new()
				fish.polygon = PackedVector2Array([
					Vector2(-15.0, -5.0), Vector2(-7.0, 0.0), Vector2(4.0, -5.5),
					Vector2(14.0, 0.0), Vector2(4.0, 5.5), Vector2(-7.0, 0.0), Vector2(-15.0, 5.0)
				])
				fish.color = Color(0.72, 0.96, 0.92, 0.72)
				f_node = fish
			f_node.position = Vector2(float(k) * 32.0 - 48.0, sin(float(k) * 1.4) * 20.0)
			school.add_child(f_node)
			fish_sprites.append(f_node)
		# Water ripple ring trailing the swimming school
		var ripple := Polygon2D.new()
		var rpts := PackedVector2Array()
		for ri: int in range(20):
			var ra: float = (TAU * float(ri)) / 20.0
			rpts.append(Vector2(cos(ra) * 58.0, sin(ra) * 24.0))
		ripple.polygon = rpts
		ripple.color = Color(0.55, 0.95, 0.92, 0.14)
		ripple.z_index = -1
		school.add_child(ripple)
		parent_node.add_child(school)
		_fish_schools.append({
			"node": school, "fish": fish_sprites, "ripple": ripple, "base_y": sy,
			"speed": 64.0 + float(f_idx % 4) * 18.0, "phase": float(f_idx) * 0.9
		})


func _build_mossy_islet(parent_node: Node, pos: Vector2, rad: float, _tree_tex: Texture2D, _lily_tex: Texture2D, variant_idx: int = 0) -> void:
	var islet := Node2D.new()
	islet.position = pos
	parent_node.add_child(islet)

	var islet_paths: Array[String] = [ISLET_PROP_PATH, ISLET_V2_PROP_PATH, ISLET_V3_PROP_PATH]
	var chosen_path: String = islet_paths[variant_idx % islet_paths.size()]
	if not ResourceLoader.exists(chosen_path):
		chosen_path = ISLET_PROP_PATH
	if ResourceLoader.exists(chosen_path):
		var itex := load(chosen_path) as Texture2D
		if itex != null:
			var spr := Sprite2D.new()
			spr.texture = itex
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			spr.flip_h = (variant_idx % 2 == 1 and chosen_path == ISLET_V3_PROP_PATH)
			var sf: float = (rad * 2.65) / maxf(16.0, float(itex.get_width()))
			spr.scale = Vector2(sf, sf)
			islet.add_child(spr)
			return

	var pts_outer := PackedVector2Array()
	for i: int in range(20):
		var a: float = (TAU * float(i)) / 20.0
		pts_outer.append(Vector2(cos(a) * rad, sin(a) * rad * 0.62))
	var soil := Polygon2D.new()
	soil.polygon = pts_outer
	soil.color = Color(0.24, 0.52, 0.22, 1.0)
	islet.add_child(soil)


func _spawn_zone_breakables_and_crates() -> void:
	var crate_tex: Texture2D = load(FRUIT_CRATE_PROP_PATH) as Texture2D if ResourceLoader.exists(FRUIT_CRATE_PROP_PATH) else null
	var pw_tex: Texture2D = load(PEARL_WHITE_PATH) as Texture2D if ResourceLoader.exists(PEARL_WHITE_PATH) else null
	var pg_tex: Texture2D = load(PEARL_GOLD_PATH) as Texture2D if ResourceLoader.exists(PEARL_GOLD_PATH) else null
	var pb_tex: Texture2D = load(PEARL_BLACK_PATH) as Texture2D if ResourceLoader.exists(PEARL_BLACK_PATH) else null

	for cp_pos: Vector2 in [
		Vector2(-1960.0, -160.0), Vector2(-1780.0, 210.0), Vector2(-1540.0, -120.0)
	]:
		_create_landmark_obstacle(cp_pos, Vector2(44.0, 40.0), crate_tex, Color(0.62, 0.42, 0.22, 1.0), 1.02)

	var breakable_specs: Array[Dictionary] = [
		{"pos": Vector2(-1920.0, 140.0), "kind": "crate"},
		{"pos": Vector2(-1810.0, -110.0), "kind": "pearl_white"},
		{"pos": Vector2(-1520.0, 180.0), "kind": "pearl_gold"},
		{"pos": Vector2(-1180.0, -8.0), "kind": "pearl_white"},
		{"pos": Vector2(-840.0, -8.0), "kind": "pearl_white"},
		{"pos": Vector2(-1080.0, -355.0), "kind": "crate"},
		{"pos": Vector2(-1040.0, 365.0), "kind": "pearl_gold"},
		{"pos": Vector2(-460.0, -365.0), "kind": "pearl_black"},
		{"pos": Vector2(-285.0, 78.0), "kind": "pearl_white"},
		# Extra HP Pearls & crates on Old Man's Sailing Boat (move with the boat!)
		{"pos": BOAT_START_POS + Vector2(-210.0, -72.0), "kind": "pearl_white", "on_boat": true},
		{"pos": BOAT_START_POS + Vector2(-210.0, 56.0), "kind": "pearl_white", "on_boat": true},
		{"pos": BOAT_START_POS + Vector2(-60.0, 62.0), "kind": "pearl_white", "on_boat": true},
		{"pos": BOAT_START_POS + Vector2(95.0, 58.0), "kind": "pearl_gold", "on_boat": true},
		{"pos": BOAT_START_POS + Vector2(95.0, -72.0), "kind": "pearl_black", "on_boat": true},
		{"pos": Vector2(2360.0, 160.0), "kind": "pearl_gold"}
	]
	for spec: Dictionary in breakable_specs:
		var bpos: Vector2 = spec.get("pos", Vector2.ZERO) as Vector2
		var kind: String = String(spec.get("kind", "crate"))
		var bp: BreakableProp = _spawn_breakable_prop(bpos)
		if bp == null:
			continue
		var tex: Texture2D = crate_tex
		var target_px: float = 56.0
		match kind:
			"pearl_white":
				tex = pw_tex if pw_tex != null else crate_tex
				target_px = 62.0
				bp.broken.connect(_on_pearl_white_broken)
			"pearl_gold":
				tex = pg_tex if pg_tex != null else crate_tex
				target_px = 62.0
				bp.broken.connect(_on_pearl_gold_broken)
			"pearl_black":
				tex = pb_tex if pb_tex != null else crate_tex
				target_px = 64.0
				bp.broken.connect(_on_pearl_black_broken)
		if tex != null and bp.sprite != null:
			bp.sprite.texture = tex
			var bs: float = target_px / maxf(16.0, float(tex.get_width()))
			bp.sprite.scale = Vector2(bs, bs)
		if bool(spec.get("on_boat", false)):
			_boat_deck_breakables.append(bp)


func _on_pearl_white_broken(world_pos: Vector2) -> void:
	var parent_node: Node = pickups_root if pickups_root != null else self
	for _i: int in range(2):
		var a: float = _rng.randf_range(0.0, TAU)
		var dir := Vector2(cos(a), sin(a))
		var hp_drop := HEALTH_PICKUP_SCENE.instantiate() as HealthPickup
		parent_node.add_child(hp_drop)
		hp_drop.setup(world_pos + dir * 12.0, sam, dir * _rng.randf_range(90.0, 130.0))
		hp_drop.collected.connect(func(_amt: float) -> void: _hud_force_dirty = true)


func _on_pearl_gold_broken(world_pos: Vector2) -> void:
	for i: int in range(4):
		var a: float = (TAU * float(i)) / 4.0 + _rng.randf_range(-0.2, 0.2)
		_spawn_xp_gem(world_pos + Vector2(cos(a), sin(a)) * 22.0, 18)


func _on_pearl_black_broken(world_pos: Vector2) -> void:
	_on_pearl_white_broken(world_pos)
	for i: int in range(4):
		var a: float = (TAU * float(i)) / 4.0
		_spawn_xp_gem(world_pos + Vector2(cos(a), sin(a)) * 26.0, 24)


func _get_boat_deck_half_y(rel_x: float) -> float:
	if rel_x <= 180.0:
		return 72.0
	var t: float = clampf((rel_x - 180.0) / 110.0, 0.0, 1.0)
	return lerpf(72.0, 44.0, t)


func _is_point_on_boat_deck(pt: Vector2, boat_center: Vector2) -> bool:
	var rel: Vector2 = pt - boat_center
	if rel.x < -265.0 or rel.x > 285.0:
		return false
	return absf(rel.y - (-10.0)) <= _get_boat_deck_half_y(rel.x)


func _clamp_point_to_boat_deck(pt: Vector2, boat_center: Vector2) -> Vector2:
	var rel_x: float = clampf(pt.x - boat_center.x, -258.0, 278.0)
	var max_y: float = _get_boat_deck_half_y(rel_x) - 4.0
	var rel_y: float = clampf((pt.y - boat_center.y) - (-10.0), -max_y, max_y)
	return Vector2(boat_center.x + rel_x, boat_center.y - 10.0 + rel_y)


func _is_point_walkable(pt: Vector2) -> bool:
	if _is_point_on_boat_deck(pt, BOAT_START_POS):
		return true
	for r: Rect2 in _walkable_rects:
		if r.has_point(pt):
			return true
	for el: Dictionary in _walkable_ellipses:
		var c: Vector2 = el.get("center", Vector2.ZERO) as Vector2
		var rx: float = maxf(1.0, float(el.get("rx", 1.0)))
		var ry: float = maxf(1.0, float(el.get("ry", 1.0)))
		var dx: float = (pt.x - c.x) / rx
		var dy: float = (pt.y - c.y) / ry
		if dx * dx + dy * dy <= 1.0:
			return true
	return false


func _is_point_walkable_east(pt: Vector2) -> bool:
	if _is_point_on_boat_deck(pt, BOAT_END_POS):
		return true
	var gangplank := Rect2(Vector2(1940.0, 0.0), Vector2(200.0, 124.0))
	if gangplank.has_point(pt):
		return true
	var ec := Vector2(2500.0, 40.0)
	var dx: float = (pt.x - ec.x) / 425.0
	var dy: float = (pt.y - ec.y) / 465.0
	return dx * dx + dy * dy <= 1.0


func _build_water_colliders(parent_node: Node) -> void:
	_water_body = StaticBody2D.new()
	_water_body.name = "RiverWaterBoundaries"
	_water_body.collision_layer = 1
	_water_body.collision_mask = 0
	parent_node.add_child(_water_body)

	var cols: int = int(ceil((ARENA_HALF.x * 2.0) / WATER_CELL_PX))
	var rows: int = int(ceil((ARENA_HALF.y * 2.0) / WATER_CELL_PX))
	for row: int in range(rows):
		var cy: float = -ARENA_HALF.y + (float(row) + 0.5) * WATER_CELL_PX
		var run_start: int = -1
		for col: int in range(cols + 1):
			var is_water: bool = false
			if col < cols:
				var cx: float = -ARENA_HALF.x + (float(col) + 0.5) * WATER_CELL_PX
				is_water = not _is_point_walkable(Vector2(cx, cy))
			if is_water and run_start < 0:
				run_start = col
			elif not is_water and run_start >= 0:
				var span: int = col - run_start
				var w: float = float(span) * WATER_CELL_PX
				var center_x: float = -ARENA_HALF.x + (float(run_start) + float(span) * 0.5) * WATER_CELL_PX
				var shape_node := CollisionShape2D.new()
				var rect_shape := RectangleShape2D.new()
				rect_shape.size = Vector2(w, WATER_CELL_PX)
				shape_node.shape = rect_shape
				shape_node.position = Vector2(center_x, cy)
				_water_body.add_child(shape_node)
				run_start = -1


func _setup_mekong_river_backdrop() -> void:
	var world_node: Node = get_node_or_null("World")
	var parent_node: Node = world_node if world_node != null else self
	_river_sprite = Sprite2D.new()
	_river_sprite.name = "MekongRiverBackdrop"
	_river_sprite.z_index = -10
	_river_sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var river_tex: Texture2D = load(MEKONG_RIVER_TILE_PATH) as Texture2D if ResourceLoader.exists(MEKONG_RIVER_TILE_PATH) else null
	if river_tex != null:
		_river_sprite.texture = river_tex
		_river_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_river_sprite.scale = Vector2(6000.0 / maxf(1.0, float(river_tex.get_width())), 2600.0 / maxf(1.0, float(river_tex.get_height())))
	else:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.14, 0.42, 0.38, 1.0))
		_river_sprite.texture = ImageTexture.create_from_image(img)
		_river_sprite.scale = Vector2(6000.0 / 64.0, 2600.0 / 64.0)

	if ResourceLoader.exists(MEKONG_RIVER_SHADER_PATH):
		var sh := load(MEKONG_RIVER_SHADER_PATH) as Shader
		if sh != null:
			_river_shader_mat = ShaderMaterial.new()
			_river_shader_mat.shader = sh
			_river_shader_mat.set_shader_parameter("flow_speed", 42.0)
			_river_shader_mat.set_shader_parameter("strip_width_px", 6000.0)
			_river_shader_mat.set_shader_parameter("strip_height_px", 2600.0)
			_river_sprite.material = _river_shader_mat
	parent_node.add_child(_river_sprite)

	_river_props_layer = Node2D.new()
	_river_props_layer.name = "RiverPropsLayer"
	_river_props_layer.z_index = -5
	_river_props_layer.y_sort_enabled = true
	parent_node.add_child(_river_props_layer)

	var drifting_boats_layer := Node2D.new()
	drifting_boats_layer.name = "DriftingBoatsLayer"
	drifting_boats_layer.z_index = -3
	parent_node.add_child(drifting_boats_layer)

	_drifting_boats.clear()
	var mboat_west: Texture2D = load(MARKET_BOAT_WEST_PATH) as Texture2D if ResourceLoader.exists(MARKET_BOAT_WEST_PATH) else null
	var mboat_east: Texture2D = load(MARKET_BOAT_EAST_PATH) as Texture2D if ResourceLoader.exists(MARKET_BOAT_EAST_PATH) else null
	var mboat_legacy: Texture2D = load(MARKET_BOAT_PROP_PATH) as Texture2D if ResourceLoader.exists(MARKET_BOAT_PROP_PATH) else null
	# Upper & lower river boat lanes pushed clear outside expanded West/East banks & islets!
	var boat_lanes: Array[Dictionary] = [
		{"pos": Vector2(-2100.0, -945.0), "speed": 42.0, "tex": mboat_east, "w": 220.0, "min_x": -2750.0, "max_x": 2750.0},
		{"pos": Vector2(-300.0, -945.0), "speed": 42.0, "tex": mboat_east, "w": 220.0, "min_x": -2750.0, "max_x": 2750.0},
		{"pos": Vector2(1500.0, -945.0), "speed": 42.0, "tex": mboat_legacy, "w": 205.0, "min_x": -2750.0, "max_x": 2750.0},
		{"pos": Vector2(-1800.0, 955.0), "speed": -42.0, "tex": mboat_west, "w": 220.0, "min_x": -2750.0, "max_x": 2750.0},
		{"pos": Vector2(0.0, 955.0), "speed": -42.0, "tex": mboat_west, "w": 220.0, "min_x": -2750.0, "max_x": 2750.0},
		{"pos": Vector2(1800.0, 955.0), "speed": -42.0, "tex": mboat_legacy, "w": 205.0, "min_x": -2750.0, "max_x": 2750.0},
	]
	for i: int in range(boat_lanes.size()):
		var lane: Dictionary = boat_lanes[i]
		var btex := lane.get("tex") as Texture2D
		if btex == null:
			btex = mboat_west if mboat_west != null else (mboat_east if mboat_east != null else mboat_legacy)
		var boat_vis: Node2D = null
		if btex != null:
			var spr := Sprite2D.new()
			spr.texture = btex
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			var sf: float = float(lane.get("w", 215.0)) / maxf(16.0, float(btex.get_width()))
			spr.scale = Vector2(sf, sf)
			spr.position = lane.get("pos", Vector2.ZERO) as Vector2
			spr.z_index = 0
			drifting_boats_layer.add_child(spr)
			boat_vis = spr
		if boat_vis != null:
			_drifting_boats.append({
				"node": boat_vis,
				"speed": float(lane.get("speed", -45.0)),
				"min_x": float(lane.get("min_x", -2500.0)),
				"max_x": float(lane.get("max_x", 2500.0))
			})


func _spawn_chaser_flock(count: int = 10) -> void:
	if sam == null or not is_instance_valid(sam) or enemies_root == null:
		return
	var data: EnemyData = CampaignCatalog.get_enemy("enemy_mekong_bird")
	if data == null:
		data = CampaignCatalog.get_enemy("enemy_mekong_mosquito")
	if data == null:
		return
	var side: float = -1.0 if _rng.randf() < 0.5 else 1.0
	var fly_dir := Vector2(-side, 0.0)
	var vis_rect: Rect2 = _get_visible_world_rect()
	var base_x: float = (vis_rect.end.x + 80.0) if side > 0.0 else (vis_rect.position.x - 80.0)
	var base_y: float = clampf(sam.global_position.y + _rng.randf_range(-140.0, 140.0), -_arena_playable_half.y + 80.0, _arena_playable_half.y - 80.0)
	for i: int in range(count):
		var row: int = i / 2
		var lane_sign: float = -1.0 if (i % 2 == 0) else 1.0
		var dy: float = clampf(base_y + lane_sign * (18.0 + float(row) * 28.0), -_arena_playable_half.y + 20.0, _arena_playable_half.y - 20.0)
		var pos := Vector2(base_x + side * float(row) * 38.0, dy)
		var enemy: EnemyBase = spawn_pooled_enemy(data, pos)
		if enemy != null:
			enemy.start_flock_flyby(fly_dir, 185.0, 6.2)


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
			sam.camera.limit_left = int(-ARENA_HALF.x - 64.0)
			sam.camera.limit_right = int(ARENA_HALF.x + 64.0)
			sam.camera.limit_top = int(-ARENA_HALF.y - 64.0)
			sam.camera.limit_bottom = int(ARENA_HALF.y + 64.0)
			sam.camera.position = Vector2.ZERO
			sam.camera.reset_smoothing()
			sam.camera.force_update_scroll()
			sam.camera.position_smoothing_enabled = was_smooth
	_on_boat_hp_changed(BOAT_MAX_HP, BOAT_MAX_HP)
	_sharpen_dialogue_fonts()
	await get_tree().process_frame
	if not _mission_ended:
		play_dialogue("dlg_s6_mekong_intro")


func _sharpen_dialogue_fonts() -> void:
	if _dialogue_box == null or not is_instance_valid(_dialogue_box):
		return
	var txt := _dialogue_box.find_child("DialogueText", true, false) as Label
	if txt != null:
		if ResourceLoader.exists("res://ui/theme/font_subhead.tres"):
			var f := load("res://ui/theme/font_subhead.tres") as Font
			if f != null:
				txt.add_theme_font_override("font", f)
		txt.add_theme_font_size_override("font_size", 17)
		txt.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _find_safe_spawn_position() -> Vector2:
	var sam_pos: Vector2 = sam.global_position if sam != null else START_SPAWN_POS
	var vis_rect: Rect2 = _get_visible_world_rect()
	var excl: Rect2 = vis_rect.grow(SPAWN_OFFSCREEN_MARGIN)
	if _spawnable_rects.is_empty():
		return _enforce_offscreen_position(sam_pos + Vector2(360.0, 0.0), vis_rect, SPAWN_OFFSCREEN_MARGIN)
	for _attempt: int in range(36):
		var rect: Rect2 = _spawnable_rects[_rng.randi_range(0, _spawnable_rects.size() - 1)]
		var pad: float = 42.0
		if rect.size.x <= pad * 2.0 or rect.size.y <= pad * 2.0:
			continue
		var cand := Vector2(
			_rng.randf_range(rect.position.x + pad, rect.end.x - pad),
			_rng.randf_range(rect.position.y + pad, rect.end.y - pad)
		)
		var d: float = cand.distance_to(sam_pos)
		if d >= 280.0 and d <= 900.0 and not excl.has_point(cand) and not _is_point_blocked(cand):
			return cand
	return _enforce_offscreen_position(sam_pos + Vector2(360.0, 0.0), vis_rect, SPAWN_OFFSCREEN_MARGIN)


func _is_point_blocked(pt: Vector2) -> bool:
	for obs: Rect2 in _obstacle_rects:
		if obs.grow(18.0).has_point(pt):
			return true
	return false


func _on_mission_physics_process(delta: float) -> void:
	_scenery_time += delta
	_animate_scenery(delta)

	if _boat_shake_timer > 0.0:
		_boat_shake_timer = maxf(0.0, _boat_shake_timer - delta)
		if _boat_node != null and is_instance_valid(_boat_node):
			_boat_node.position.y = sin(_boat_shake_timer * 55.0) * 6.0 * (_boat_shake_timer / 0.45)
		if _boat_shake_timer <= 0.0 and _boat_node != null and is_instance_valid(_boat_node):
			_boat_node.position.y = 0.0

	if _mission_ended:
		return

	match _phase:
		StagePhase.EXPLORE:
			_tick_explore_continuous_waves(delta)
			# Trigger Old Man dialogue when Sam approaches him at the Boarding Dock!
			if sam != null and _old_man_npc != null and is_instance_valid(_old_man_npc):
				if sam.global_position.distance_to(_old_man_npc.global_position) <= 135.0:
					_trigger_meet_old_man_at_dock()

		StagePhase.BOARDING_BOAT:
			_tick_explore_continuous_waves(delta)
			# Wait until Sam steps onto the fishing boat deck, then start waves!
			if sam != null and _boat_node != null and is_instance_valid(_boat_node):
				if _is_point_on_boat_deck(sam.global_position, _boat_node.global_position):
					var rel: Vector2 = sam.global_position - _boat_node.global_position
					if rel.x >= -240.0:
						_start_boat_escort()

		StagePhase.ESCORT_FIGHT:
			_tick_pending_croc_spawns(delta)
			_tick_mini_boss_skills(delta)
			_tick_boat_damage(delta)
			_tick_boat_supply_heal(delta)
			var alive_count: int = _pending_croc_spawns.size()
			for e: EnemyBase in _escort_wave_enemies:
				if e != null and is_instance_valid(e) and e.is_alive():
					alive_count += 1
			if _mini_boss != null and is_instance_valid(_mini_boss) and _mini_boss.is_alive():
				alive_count += 1
			elif _mini_boss_spawned:
				# Mini-Boss Cá Tra Khổng Lồ defeated -> clear stragglers & sail straight to East Bank!
				if _mini_boss != null and is_instance_valid(_mini_boss):
					var bar := _mini_boss.get_node_or_null("MiniBossHpBar") as Control
					if bar != null:
						bar.visible = false
				_mini_boss = null
				if _hud != null and _hud.has_method("update_boss_bar"):
					_hud.call("update_boss_bar", false)
				clear_all_combat_hazards()
				clear_enemies_except()
				_escort_wave_enemies.clear()
				_pending_croc_spawns.clear()
				_phase = StagePhase.ESCORT_SAILING
				_objective_text = "Đã hạ gục Cá Tra Khổng Lồ! Thuyền đang tiến sang bờ Đông..."
				_update_mission_hud()
				return

			if _escort_wave_idx < ESCORT_TOTAL_WAVES:
				_escort_next_wave_timer -= delta
				if _escort_next_wave_timer <= 0.0 or alive_count <= 2:
					_spawn_next_escort_wave()

			var sail_spd: float = SAIL_SURGE_SPEED_PX if alive_count == 0 else SAIL_CRUISE_SPEED_PX
			if _boat_node != null and is_instance_valid(_boat_node) and _boat_node.global_position.x < BOAT_END_POS.x:
				var max_x_allowed: float = BOAT_END_POS.x - (16.0 if alive_count > 0 else 0.0)
				if _boat_node.global_position.x < max_x_allowed:
					var step_x: float = minf(sail_spd * delta, max_x_allowed - _boat_node.global_position.x)
					_advance_boat_by(step_x)
			_clamp_actors_inside_moving_boat()

		StagePhase.ESCORT_SAILING:
			_tick_boat_sailing(delta)
			_clamp_actors_inside_moving_boat()

		StagePhase.DOCKED_EAST:
			pass

	_enforce_sam_stay_off_water()


func _enforce_sam_stay_off_water() -> void:
	if sam == null or not is_instance_valid(sam):
		return
	match _phase:
		StagePhase.EXPLORE, StagePhase.MEET_OLD_MAN, StagePhase.BOARDING_BOAT:
			if _is_point_walkable(sam.global_position):
				_last_safe_sam_pos = sam.global_position
			else:
				sam.global_position = _last_safe_sam_pos
		StagePhase.ESCORT_FIGHT, StagePhase.ESCORT_SAILING:
			_last_safe_sam_pos = sam.global_position
		StagePhase.DOCKED_EAST:
			if _is_point_walkable_east(sam.global_position):
				_last_safe_sam_pos = sam.global_position
			else:
				sam.global_position = _last_safe_sam_pos


func _animate_scenery(delta: float) -> void:
	for entry: Dictionary in _drifting_boats:
		var node := entry.get("node") as Node2D
		if node != null and is_instance_valid(node):
			var spd: float = float(entry.get("speed", -42.0))
			var min_x: float = float(entry.get("min_x", -2750.0))
			var max_x: float = float(entry.get("max_x", 2750.0))
			node.position.x += spd * delta
			if spd < 0.0 and node.position.x < min_x:
				node.position.x = max_x
			elif spd > 0.0 and node.position.x > max_x:
				node.position.x = min_x
			node.modulate.a = 1.0

	for f_entry: Dictionary in _fish_schools:
		var fn := f_entry.get("node") as Node2D
		if fn != null and is_instance_valid(fn):
			var ph: float = float(f_entry.get("phase", 0.0))
			fn.position.x += float(f_entry.get("speed", 64.0)) * delta
			fn.position.y = float(f_entry.get("base_y", 0.0)) + sin(_scenery_time * 1.4 + ph) * 22.0
			if fn.position.x > 1920.0:
				fn.position.x = -1260.0
			var fish_list: Array = f_entry.get("fish", [])
			for k: int in range(fish_list.size()):
				var fnode := fish_list[k] as Node2D
				if fnode != null and is_instance_valid(fnode):
					fnode.rotation = sin(_scenery_time * 6.5 + ph + float(k)) * 0.14
			var rip := f_entry.get("ripple") as Polygon2D
			if rip != null and is_instance_valid(rip):
				var rsc: float = 0.92 + 0.18 * sin(_scenery_time * 3.0 + ph)
				rip.scale = Vector2(rsc, rsc)

	var preen_seq: Array[int] = [0, 0, 1, 2, 3, 2, 3, 1]
	for eg_entry: Dictionary in _egret_nodes:
		var en := eg_entry.get("node") as Sprite2D
		if en != null and is_instance_valid(en):
			var ph: float = float(eg_entry.get("phase", 0.0))
			var step: int = int(floor((_scenery_time + ph) * 2.4)) % preen_seq.size()
			en.frame = preen_seq[step]
			en.position.y = float(eg_entry.get("base_y", 0.0)) + sin(_scenery_time * 1.8 + ph) * 1.5

	# Floating log rafts sink gently into the river & ripple when Sam steps onto them
	var sam_pos: Vector2 = sam.global_position if sam != null else Vector2(99999.0, 99999.0)
	for rf: Dictionary in _floating_rafts:
		var rnode := rf.get("node") as Node2D
		var foam := rf.get("foam") as Polygon2D
		var rrect: Rect2 = rf.get("rect", Rect2()) as Rect2
		if rnode == null or not is_instance_valid(rnode):
			continue
		var stepped: bool = rrect.has_point(sam_pos)
		var target_sink: float = 8.0 if stepped else 0.0
		var cur_sink: float = lerpf(float(rf.get("sink", 0.0)), target_sink, minf(1.0, delta * 9.0))
		rf["sink"] = cur_sink
		var bob: float = sin(_scenery_time * 2.4 + float(rf.get("phase", 0.0))) * 2.0
		rnode.position.y = float(rf.get("base_y", 0.0)) + bob + cur_sink
		if foam != null and is_instance_valid(foam):
			var s_mult: float = 1.12 if stepped else 1.0
			foam.scale = Vector2(s_mult, s_mult)
			foam.modulate.a = 0.85 if stepped else 0.45


func _trigger_meet_old_man_at_dock() -> void:
	if _phase != StagePhase.EXPLORE:
		return
	_phase = StagePhase.MEET_OLD_MAN
	clear_all_combat_hazards()
	clear_enemies_except()
	play_dialogue("dlg_s6_old_man_meet", _on_old_man_dock_dialogue_finished)


func _on_old_man_dock_dialogue_finished() -> void:
	_phase = StagePhase.BOARDING_BOAT
	# Old Man steps aboard the fishing boat to take the helm
	if _old_man_npc != null and is_instance_valid(_old_man_npc) and _boat_node != null:
		var target_pos: Vector2 = _boat_node.global_position + OLD_MAN_HELM_OFFSET
		var tw := create_tween()
		tw.tween_property(_old_man_npc, "global_position", target_pos, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_objective_text = "Bước lên boong thuyền chài cùng Ông Lão để bắt đầu vượt sông!"
	_update_mission_hud()


func _start_boat_escort() -> void:
	_set_water_colliders_enabled(false)
	_set_main_boat_hull_walls(true, false)
	if _old_man_npc != null and is_instance_valid(_old_man_npc):
		_old_man_npc.set_rowing(true)
	if _boarding_bridge_vis != null:
		_boarding_bridge_vis.visible = false
	_escort_wave_idx = 0
	var boat_c: Vector2 = _boat_node.global_position if _boat_node != null else BOAT_START_POS
	_spawn_full_heal_pickup(boat_c + Vector2(-140.0, 0.0))
	_spawn_next_escort_wave()


func _spawn_next_escort_wave() -> void:
	_escort_wave_idx += 1
	_phase = StagePhase.ESCORT_FIGHT
	_escort_next_wave_timer = ESCORT_WAVE_INTERVAL
	# Prune dead references while keeping surviving enemies chasing Sam across overlapping waves!
	var survivors: Array[EnemyBase] = []
	for e: EnemyBase in _escort_wave_enemies:
		if e != null and is_instance_valid(e) and e.is_alive():
			survivors.append(e)
	_escort_wave_enemies = survivors

	var perch_data: EnemyData = CampaignCatalog.get_enemy("enemy_mekong_perch")
	var mosquito_data: EnemyData = CampaignCatalog.get_enemy("enemy_mekong_mosquito")
	var toad_data: EnemyData = CampaignCatalog.get_enemy("enemy_mekong_cannon_toad")
	var croc_data: EnemyData = CampaignCatalog.get_enemy("enemy_mekong_mecha_croc")
	var catfish_data: EnemyData = CampaignCatalog.get_enemy("enemy_mekong_giant_catfish")
	var fallback_data: EnemyData = CampaignCatalog.get_enemy("enemy_river_snapper")

	var center: Vector2 = _boat_node.global_position if _boat_node != null else BOAT_START_POS
	var max_x: float = MAIN_DECK_HALF_SIZE.x - 42.0
	var max_y: float = MAIN_DECK_HALF_SIZE.y - 36.0

	match _escort_wave_idx:
		1:
			# Wave 1: Cá Rô Máy (x2) + Muỗi Drone (x3)
			_spawn_deck_group(perch_data if perch_data != null else fallback_data, 2, center, max_x, max_y, 0.0)
			_spawn_deck_group(mosquito_data if mosquito_data != null else fallback_data, 3, center, max_x, max_y, 0.5)
			_objective_text = "Đợt 1/5: Đánh lui Cá Rô Máy & đàn Muỗi Drone trên boong!"
		2:
			# Wave 2: Cá Rô Máy (x2) + Muỗi Drone (x2) + Cóc Pháo (x1)
			_spawn_deck_group(perch_data if perch_data != null else fallback_data, 2, center, max_x, max_y, 0.1)
			_spawn_deck_group(mosquito_data if mosquito_data != null else fallback_data, 2, center, max_x, max_y, 0.6)
			_spawn_deck_group(toad_data if toad_data != null else fallback_data, 1, center, max_x - 16.0, max_y - 12.0, 1.57)
			_objective_text = "Đợt 2/5: Cóc Pháo đã xuất hiện bắn đạn nước từ mạn thuyền!"
		3:
			# Wave 3: Cá Rô Máy (x2) + Muỗi Drone (x2) + Cóc Pháo (x1) + Cá Sấu Máy (x1) + Full Heal
			_spawn_full_heal_pickup(center + Vector2(-120.0, -45.0))
			_spawn_deck_group(perch_data if perch_data != null else fallback_data, 2, center, max_x, max_y, 0.2)
			_spawn_deck_group(mosquito_data if mosquito_data != null else fallback_data, 2, center, max_x, max_y, 0.8)
			_spawn_deck_group(toad_data if toad_data != null else fallback_data, 1, center, max_x - 16.0, max_y - 12.0, 0.0)
			_queue_croc_lunge_spawn(croc_data if croc_data != null else fallback_data, center + Vector2(-140.0, -max_y + 10.0), 0.55)
			_objective_text = "Đợt 3/5: Cá Sấu Máy đang lao lên boong — nhặt Bình Sen nếu cần hồi máu!"
		4:
			# Wave 4: Cóc Pháo (x1) + Muỗi Drone (x2) + Cá Sấu Máy (x2)
			_spawn_deck_group(toad_data if toad_data != null else fallback_data, 1, center, max_x - 16.0, max_y - 12.0, 1.0)
			_spawn_deck_group(mosquito_data if mosquito_data != null else fallback_data, 2, center, max_x, max_y, 0.4)
			_queue_croc_lunge_spawn(croc_data if croc_data != null else fallback_data, center + Vector2(-130.0, -max_y + 10.0), 0.55)
			_queue_croc_lunge_spawn(croc_data if croc_data != null else fallback_data, center + Vector2(130.0, max_y - 10.0), 1.15)
			_objective_text = "Đợt 4/5: Quái ập tới liên tục — trụ vững trước khi Boss xuất hiện!"
		_:
			# Wave 5: MINI-BOSS Cá Tra Khổng Lồ "2 Râu" + 2 Cá Rô Máy hộ tống + Full Heal
			_spawn_full_heal_pickup(center + Vector2(-140.0, 45.0))
			var boss_d: EnemyData = catfish_data if catfish_data != null else fallback_data
			if boss_d != null:
				_mini_boss = spawn_pooled_enemy(boss_d, center + Vector2(max_x - 24.0, 0.0))
				if _mini_boss != null:
					_mini_boss_spawned = true
					_mini_boss.set_elite(true)
					if _mini_boss.sprite != null:
						_mini_boss.sprite.scale *= 1.18
					_boss_skill_timer = 3.2
					_boss_skill_step = 0
			_spawn_deck_group(perch_data if perch_data != null else fallback_data, 2, center, max_x, max_y, 1.57)
			_objective_text = "Đợt cuối 5/5 — MINI-BOSS: Hạ gục Cá Tra Khổng Lồ \"2 Râu\" để sang bờ!"
	_update_mission_hud()


func _attach_mini_boss_overhead_bar(boss: EnemyBase) -> void:
	if boss == null or not is_instance_valid(boss):
		return
	var existing := boss.get_node_or_null("MiniBossHpBar") as Control
	if existing != null:
		existing.visible = true
		return
	var holder := Control.new()
	holder.name = "MiniBossHpBar"
	holder.position = Vector2(-46.0, -76.0)
	holder.size = Vector2(92.0, 10.0)
	holder.z_index = 10
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.08, 0.12, 0.88)
	bg.size = Vector2(92.0, 10.0)
	holder.add_child(bg)
	var fill := ColorRect.new()
	fill.name = "Fill"
	fill.color = Color(0.95, 0.24, 0.28, 1.0)
	fill.position = Vector2(2.0, 2.0)
	fill.size = Vector2(88.0, 6.0)
	holder.add_child(fill)
	boss.add_child(holder)


func _update_mini_boss_overhead_bar(boss: EnemyBase) -> void:
	if boss == null or not is_instance_valid(boss):
		return
	var holder := boss.get_node_or_null("MiniBossHpBar") as Control
	if holder == null:
		return
	var fill := holder.get_node_or_null("Fill") as ColorRect
	if fill != null:
		var ratio: float = clampf(boss.hp / maxf(1.0, boss.max_hp), 0.0, 1.0)
		fill.size.x = 88.0 * ratio


func _tick_explore_continuous_waves(delta: float) -> void:
	_explore_wave_timer -= delta
	if _explore_wave_timer > 0.0:
		return
	_explore_wave_timer = 6.5
	if enemies_root == null or sam == null:
		return
	var active_explore: int = 0
	for child: Node in enemies_root.get_children():
		if child is EnemyBase and (child as EnemyBase).is_alive():
			active_explore += 1
	if active_explore >= 8:
		return
	var rat_d: EnemyData = CampaignCatalog.get_enemy("enemy_mekong_rat")
	var snake_d: EnemyData = CampaignCatalog.get_enemy("enemy_mekong_snake")
	var croc_d: EnemyData = CampaignCatalog.get_enemy("enemy_mekong_croc")
	var pool_list: Array[EnemyData] = []
	for d: EnemyData in [rat_d, snake_d, croc_d]:
		if d != null:
			pool_list.append(d)
	if pool_list.is_empty():
		return
	var to_spawn: int = mini(3, 8 - active_explore)
	for _i: int in range(to_spawn):
		var ed: EnemyData = pool_list[_rng.randi_range(0, pool_list.size() - 1)]
		var sp_pos: Vector2 = _find_safe_spawn_position()
		spawn_pooled_enemy(ed, sp_pos)


func _clamp_actors_inside_moving_boat() -> void:
	if _boat_node == null or not is_instance_valid(_boat_node):
		return
	var center: Vector2 = _boat_node.global_position
	if _old_man_npc != null and is_instance_valid(_old_man_npc):
		_old_man_npc.global_position = center + OLD_MAN_HELM_OFFSET
	if sam != null and is_instance_valid(sam):
		sam.global_position = _clamp_point_to_boat_deck(sam.global_position, center)
	for e: EnemyBase in _escort_wave_enemies:
		if e != null and is_instance_valid(e) and e.is_alive():
			e.global_position = _clamp_point_to_boat_deck(e.global_position, center)
	if _mini_boss != null and is_instance_valid(_mini_boss) and _mini_boss.is_alive():
		_mini_boss.global_position = _clamp_point_to_boat_deck(_mini_boss.global_position, center)


func _tick_boat_supply_heal(delta: float) -> void:
	_boat_heal_timer -= delta
	if _boat_heal_timer > 0.0:
		return
	_boat_heal_timer = 15.0
	var center: Vector2 = _boat_node.global_position if _boat_node != null else BOAT_START_POS
	var parent_node: Node = pickups_root if pickups_root != null else self
	var hp_drop := HEALTH_PICKUP_SCENE.instantiate() as HealthPickup
	parent_node.add_child(hp_drop)
	var drop_pos: Vector2 = center + Vector2(_rng.randf_range(-110.0, 110.0), _rng.randf_range(-65.0, 65.0))
	hp_drop.setup(drop_pos, sam, Vector2(0.0, -65.0))
	hp_drop.collected.connect(func(_amt: float) -> void: _hud_force_dirty = true)


func _spawn_deck_group(edata: EnemyData, count: int, center: Vector2, max_x: float, max_y: float, angle_offset: float) -> void:
	if edata == null or count <= 0:
		return
	for i: int in range(count):
		var a: float = angle_offset + (TAU * float(i)) / float(count)
		var pos: Vector2 = center + Vector2(cos(a) * max_x, sin(a) * max_y)
		var spawned: EnemyBase = spawn_pooled_enemy(edata, pos)
		if spawned != null:
			_escort_wave_enemies.append(spawned)


func _queue_croc_lunge_spawn(edata: EnemyData, target_pos: Vector2, delay_sec: float) -> void:
	if edata == null:
		return
	var ripple := Polygon2D.new()
	var pts := PackedVector2Array()
	for i: int in range(20):
		var a: float = (TAU * float(i)) / 20.0
		pts.append(Vector2(cos(a) * 42.0, sin(a) * 26.0))
	ripple.polygon = pts
	ripple.color = Color(0.98, 0.35, 0.25, 0.52)
	ripple.global_position = target_pos
	ripple.z_index = 4
	if effects_root != null:
		effects_root.add_child(ripple)
	else:
		add_child(ripple)
	_pending_croc_spawns.append({
		"data": edata, "pos": target_pos, "timer": delay_sec, "ripple": ripple
	})


func _tick_pending_croc_spawns(delta: float) -> void:
	for i: int in range(_pending_croc_spawns.size() - 1, -1, -1):
		var item: Dictionary = _pending_croc_spawns[i]
		var t: float = float(item.get("timer", 0.0)) - delta
		item["timer"] = t
		var rip := item.get("ripple") as Polygon2D
		if rip != null and is_instance_valid(rip):
			var sc: float = 0.75 + 0.45 * sin(maxf(0.0, t) * 14.0)
			rip.scale = Vector2(sc, sc)
		if t <= 0.0:
			if rip != null and is_instance_valid(rip):
				rip.queue_free()
			var ed := item.get("data") as EnemyData
			var sp_pos: Vector2 = item.get("pos", Vector2.ZERO) as Vector2
			var croc: EnemyBase = spawn_pooled_enemy(ed, sp_pos)
			if croc != null:
				_escort_wave_enemies.append(croc)
			_pending_croc_spawns.remove_at(i)


func _tick_mini_boss_skills(delta: float) -> void:
	if _mini_boss == null or not is_instance_valid(_mini_boss) or not _mini_boss.is_alive():
		return
	_boss_skill_timer -= delta
	if _boss_skill_timer > 0.0:
		return
	_boss_skill_timer = 4.2
	var step: int = _boss_skill_step % 3
	_boss_skill_step += 1
	var center: Vector2 = _boat_node.global_position if _boat_node != null else BOAT_START_POS
	match step:
		0:
			# Skill 1: Húc mạn thuyền (boat shakes, -8 boat HP)
			_boat_shake_timer = 0.45
			if _old_man_npc != null and is_instance_valid(_old_man_npc):
				_old_man_npc.take_boat_damage(8.0)
			_play_sfx_safe("enemy_die", -2.0)
		1:
			# Skill 2: Phun cột nước quét ngang boong (fan of 5 water projectiles)
			var base_dir: Vector2 = (sam.global_position - _mini_boss.global_position).normalized() if sam != null else Vector2.LEFT
			for k: int in range(-2, 3):
				var dir: Vector2 = base_dir.rotated(float(k) * 0.24)
				var proj: EnemyProjectile = _projectile_pool.acquire() as EnemyProjectile if _projectile_pool != null else ENEMY_PROJECTILE_SCENE.instantiate() as EnemyProjectile
				if proj != null:
					if proj.get_parent() == null and effects_root != null:
						effects_root.add_child(proj)
					proj.setup(_mini_boss.global_position, dir, 12.0, 235.0, true)
		_:
			# Skill 3: Gọi đàn Cá Rô Máy x4 nhảy lên boong
			var perch_d: EnemyData = CampaignCatalog.get_enemy("enemy_mekong_perch")
			if perch_d == null:
				perch_d = CampaignCatalog.get_enemy("enemy_river_snapper")
			_spawn_deck_group(perch_d, 4, center, MAIN_DECK_HALF_SIZE.x - 42.0, MAIN_DECK_HALF_SIZE.y - 36.0, 0.5)


func _advance_boat_by(step_x: float) -> void:
	if _boat_node != null and is_instance_valid(_boat_node):
		_boat_node.global_position.x += step_x
	if _old_man_npc != null and is_instance_valid(_old_man_npc):
		_old_man_npc.global_position.x += step_x
	if sam != null and is_instance_valid(sam):
		sam.global_position.x += step_x
	for e: EnemyBase in _escort_wave_enemies:
		if e != null and is_instance_valid(e) and e.is_alive():
			e.global_position.x += step_x
	if _mini_boss != null and is_instance_valid(_mini_boss) and _mini_boss.is_alive():
		_mini_boss.global_position.x += step_x
	for item: Dictionary in _pending_croc_spawns:
		item["pos"] = (item.get("pos", Vector2.ZERO) as Vector2) + Vector2(step_x, 0.0)
		var rip := item.get("ripple") as Polygon2D
		if rip != null and is_instance_valid(rip):
			rip.global_position.x += step_x
	for bp: BreakableProp in _boat_deck_breakables:
		if bp != null and is_instance_valid(bp) and bp.is_alive():
			bp.global_position.x += step_x
	for fh: Area2D in _boat_full_heals:
		if fh != null and is_instance_valid(fh):
			fh.global_position.x += step_x


func _spawn_full_heal_pickup(pos: Vector2) -> void:
	var area := Area2D.new()
	area.name = "MekongFullHealElixir"
	area.global_position = pos
	area.collision_layer = 0
	area.collision_mask = 2
	area.z_index = 4
	var col := CollisionShape2D.new()
	var cshape := CircleShape2D.new()
	cshape.radius = 34.0
	col.shape = cshape
	area.add_child(col)

	var glow := Polygon2D.new()
	var gpts := PackedVector2Array()
	for i: int in range(20):
		var a: float = (TAU * float(i)) / 20.0
		gpts.append(Vector2(cos(a) * 32.0, sin(a) * 32.0))
	glow.polygon = gpts
	glow.color = Color(0.24, 0.96, 0.48, 0.28)
	area.add_child(glow)

	if ResourceLoader.exists(FULL_HEAL_PROP_PATH):
		var tex := load(FULL_HEAL_PROP_PATH) as Texture2D
		if tex != null:
			var spr := Sprite2D.new()
			spr.texture = tex
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			var sf: float = 56.0 / maxf(16.0, float(tex.get_height()))
			spr.scale = Vector2(sf, sf)
			area.add_child(spr)

	area.body_entered.connect(func(body: Node2D) -> void:
		if body != null and body.is_in_group("player"):
			if run_state != null:
				run_state.hp = run_state.max_hp
			if _old_man_npc != null and is_instance_valid(_old_man_npc):
				_old_man_npc.heal_boat(60.0)
			_play_sfx_safe("beacon_alert", 2.0)
			_hud_force_dirty = true
			area.queue_free()
	)
	if pickups_root != null:
		pickups_root.add_child(area)
	else:
		add_child(area)
	_boat_full_heals.append(area)


func _tick_boat_sailing(delta: float) -> void:
	if _boat_node == null or not is_instance_valid(_boat_node):
		return
	var rem: float = BOAT_END_POS.x - _boat_node.global_position.x
	if rem <= 2.0:
		_dock_at_east_bank()
		return
	_advance_boat_by(minf(SAIL_SURGE_SPEED_PX * delta, rem))


func _dock_at_east_bank() -> void:
	if _phase == StagePhase.DOCKED_EAST:
		return
	_phase = StagePhase.DOCKED_EAST
	if _hud != null and _hud.has_method("update_boss_bar"):
		_hud.call("update_boss_bar", false)
	clear_all_combat_hazards()
	clear_enemies_except()
	if _boat_node != null and is_instance_valid(_boat_node):
		_boat_node.global_position.x = BOAT_END_POS.x
	if sam != null and is_instance_valid(sam):
		sam.global_position = _clamp_point_to_boat_deck(sam.global_position, BOAT_END_POS)
		_last_safe_sam_pos = sam.global_position
	if _old_man_npc != null and is_instance_valid(_old_man_npc):
		_old_man_npc.set_rowing(false)
		_old_man_npc.global_position = OLD_MAN_EAST_POS
	_set_main_boat_hull_walls(true, true)
	if _east_gangplank_vis != null:
		_east_gangplank_vis.visible = true
	_build_east_bank_colliders()
	_spawn_parry_shield_pickup()
	_spawn_s6_pickup()
	play_dialogue("dlg_s6_boat_victory", func() -> void:
		_objective_text = "Nhặt Khiên Giáp cạnh Ông Lão, rồi lên bờ nhặt mảnh Galaxy S6 để hoàn thành màn!"
		_update_mission_hud()
	)


func _build_east_bank_colliders() -> void:
	if _east_dock_body != null and is_instance_valid(_east_dock_body):
		return
	var world_node: Node = get_node_or_null("World")
	var parent_node: Node = world_node if world_node != null else self
	_east_dock_body = StaticBody2D.new()
	_east_dock_body.name = "EastBankBoundaries"
	_east_dock_body.collision_layer = 1
	_east_dock_body.collision_mask = 0
	parent_node.add_child(_east_dock_body)

	var min_x: float = 1320.0
	var max_x: float = 3080.0
	var min_y: float = -720.0
	var max_y: float = 720.0
	var cols: int = int(ceil((max_x - min_x) / WATER_CELL_PX))
	var rows: int = int(ceil((max_y - min_y) / WATER_CELL_PX))
	for row: int in range(rows):
		var cy: float = min_y + (float(row) + 0.5) * WATER_CELL_PX
		var run_start: int = -1
		for col: int in range(cols + 1):
			var is_water: bool = false
			if col < cols:
				var cx: float = min_x + (float(col) + 0.5) * WATER_CELL_PX
				is_water = not _is_point_walkable_east(Vector2(cx, cy))
			if is_water and run_start < 0:
				run_start = col
			elif not is_water and run_start >= 0:
				var span: int = col - run_start
				var w: float = float(span) * WATER_CELL_PX
				var center_x: float = min_x + (float(run_start) + float(span) * 0.5) * WATER_CELL_PX
				var shape_node := CollisionShape2D.new()
				var rect_shape := RectangleShape2D.new()
				rect_shape.size = Vector2(w, WATER_CELL_PX)
				shape_node.shape = rect_shape
				shape_node.position = Vector2(center_x, cy)
				_east_dock_body.add_child(shape_node)
				run_start = -1


func _tick_boat_damage(delta: float) -> void:
	if _pickup_spawned or _mission_ended or _old_man_npc == null or not is_instance_valid(_old_man_npc):
		return
	_boat_attack_timer -= delta
	if _boat_attack_timer <= 0.0:
		_boat_attack_timer = 1.85
		var attackers: int = 0
		for e: EnemyBase in _escort_wave_enemies:
			if e != null and is_instance_valid(e) and e.is_alive():
				attackers += 1
		if attackers > 0:
			var dmg: float = minf(10.0, 2.0 + float(attackers) * 0.75)
			_old_man_npc.take_boat_damage(dmg)


func _on_boat_hp_changed(cur_hp: float, max_hp_val: float) -> void:
	if _hud != null and _hud.has_method("update_boat_hp"):
		_hud.call("update_boat_hp", true, cur_hp, max_hp_val)


func _on_boat_destroyed() -> void:
	if _mission_ended:
		return
	_mission_ended = true
	clear_all_combat_hazards()
	clear_enemies_except()
	_open_result_screen(false, "")


func _check_victory_condition() -> void:
	if _mission_ended or mission_data == null or run_state == null:
		return
	# Fallback timer only in EXPLORE so it never cuts off the Mini-Boss fight on the boat!
	if not _pickup_spawned and _phase == StagePhase.EXPLORE and run_state.elapsed_time >= mission_data.duration_sec:
		_dock_at_east_bank()


func _spawn_parry_shield_pickup() -> void:
	if _shield_gift_node != null and is_instance_valid(_shield_gift_node):
		return
	var sh_icon: String = SHIELD_PARRY_SPRITE_PATH if ResourceLoader.exists(SHIELD_PARRY_SPRITE_PATH) else ITEM_GALAXY_S6_PATH
	_shield_gift_node = spawn_galaxy_pickup(
		sh_icon,
		SHIELD_PICKUP_POS,
		Color(0.28, 0.85, 1.0, 1.0),
		_on_shield_pickup_collected
	)


func _on_shield_pickup_collected() -> void:
	if _mission_ended or _shield_collected:
		return
	_shield_collected = true
	var p_pos: Vector2 = _shield_gift_node.global_position if (_shield_gift_node != null and is_instance_valid(_shield_gift_node)) else SHIELD_PICKUP_POS
	_shield_gift_node = null
	if run_state != null:
		run_state.hp = run_state.max_hp
	_hud_force_dirty = true
	var sh_icon: String = SHIELD_PARRY_SPRITE_PATH if ResourceLoader.exists(SHIELD_PARRY_SPRITE_PATH) else ITEM_GALAXY_S6_PATH
	show_item_acquire_showcase(
		p_pos,
		sh_icon,
		"KHIÊN GIÁP — BẢO VỆ",
		"Khiên Giáp Miền Tây",
		"Trang bị Khiên Giáp Miền Tây (Giáp Vai LV2) & hồi đầy 100% HP! Tiến lên bờ nhặt mảnh Galaxy S6!",
		Color(0.32, 0.94, 1.0, 1.0),
		func() -> void:
			_objective_text = "Đã nhận Khiên Giáp! Tiến lên bờ nhặt mảnh Galaxy S6!"
			_update_mission_hud(),
		sh_icon,
		"Khiên Giáp đã trang bị!"
	)


func _spawn_s6_pickup() -> void:
	if _pickup_spawned:
		return
	_pickup_spawned = true
	clear_all_combat_hazards()
	clear_enemies_except()
	var s6_icon: String = S6_GIFT_SPRITE_PATH if ResourceLoader.exists(S6_GIFT_SPRITE_PATH) else ITEM_GALAXY_S6_PATH
	_pickup_node = spawn_galaxy_pickup(
		s6_icon,
		S6_PICKUP_POS,
		Color(0.28, 0.94, 1.0, 1.0),
		_on_s6_pickup_collected
	)
	_play_sfx_safe("beacon_alert", 0.0)
	_update_mission_hud()


func _on_s6_pickup_collected() -> void:
	if _mission_ended or _pickup_collected:
		return
	_pickup_collected = true
	var pickup_pos: Vector2 = _pickup_node.global_position if (_pickup_node != null and is_instance_valid(_pickup_node)) else S6_PICKUP_POS
	_pickup_node = null

	var cp: Node = _get_campaign_progress()
	var newly_claimed: bool = false
	if cp != null and cp.has_method("claim_permanent_upgrade"):
		newly_claimed = bool(cp.call("claim_permanent_upgrade", "perm_s6_curved_display", "s6_curved_display"))
	if newly_claimed:
		_newly_unlocked_perm_id = "perm_s6_curved_display"
	refresh_player_loadout()

	var primary_icon: String = S6_GIFT_SPRITE_PATH if ResourceLoader.exists(S6_GIFT_SPRITE_PATH) else ITEM_GALAXY_S6_PATH
	show_item_acquire_showcase(
		pickup_pos,
		primary_icon,
		"GALAXY S6 — MÀN HÌNH CONG",
		"Mảnh ghép Galaxy S6",
		"Mở khóa Quét Rộng 360° (+245° góc quét), +2 giáp, +25 HP tối đa và +12% tầm đánh!",
		Color(0.28, 0.94, 1.0, 1.0),
		_on_victory_dialogue_finished,
		primary_icon,
		"Hoàn thành Chợ Nổi Miền Tây!"
	)


func _on_victory_dialogue_finished() -> void:
	_complete_mission_victory()


func _update_mission_hud() -> void:
	if _pickup_node != null and is_instance_valid(_pickup_node):
		if _shield_gift_node != null and is_instance_valid(_shield_gift_node) and not _shield_collected:
			update_hud_beacon(_shield_gift_node, "Khiên Giáp")
		else:
			update_hud_beacon(_pickup_node, "Mảnh Galaxy S6")
	elif _phase == StagePhase.BOARDING_BOAT and _boat_node != null and is_instance_valid(_boat_node):
		update_hud_beacon(_boat_node, "Lên Thuyền Chài")
	elif _phase == StagePhase.EXPLORE and _old_man_npc != null and is_instance_valid(_old_man_npc):
		update_hud_beacon(_old_man_npc, "Gặp Ông Lão")
	else:
		update_hud_beacon(null, "")
