class_name S7TraSuForestMission
extends MissionControllerBase

## Playable Mission S7: Miền Tây — Rừng Tràm Trà Sư An Giang
## - Full 2048x3072 scenic Rừng Tràm Trà Sư terrain: curved bamboo bridge over lotus-filled
##   flooded forest leading to a spacious upper grassy clearing beneath the Giant Ancient Tree.
## - Defeating snakes, mosquitoes & bees + the Tree Guardian Swarm beneath the giant tree
##   unlocks the S7 chest (Galaxy S7 Dual Pixel + Boots / Airdash passive) & triggers KCC warning.
## - North ExitHallGate unlocks after victory dialogue and transitions directly to S8.

const CURVED_BRIDGE_PROP_PATH: String = "res://assets/sprites/prop_tra_su_curved_bridge.png"
const ITEM_GALAXY_S7_PATH: String = "res://assets/sprites/item_galaxy_s7.png"
const ITEM_S7_BOOTS_PATH: String = "res://assets/sprites/item_s7_boots.png"
const FOREST_FLOOR_TILE_PATH: String = "res://assets/tiles/tra_su_floor_tile.png"
const FOREST_WATER_TILE_PATH: String = "res://assets/tiles/tra_su_water_tile.png"
const GIANT_TREE_PROP_PATH: String = "res://assets/sprites/prop_tra_su_giant_tree.png"
const LILYPAD_PROP_PATH: String = "res://assets/sprites/prop_tra_su_lilypad.png"
const LOTUS_CLUSTER_PROP_PATH: String = "res://assets/sprites/prop_tra_su_lotus_cluster.png"
const LOTUS_CLUSTER_2_PROP_PATH: String = "res://assets/sprites/prop_tra_su_lotus_cluster_2.png"
const LOTUS_SUPPLY_PROP_PATH: String = "res://assets/sprites/prop_tra_su_lotus_supply.png"
const CLEARING_ISLAND_PROP_PATH: String = "res://assets/sprites/prop_tra_su_clearing_island.png"
const GROVE_0_PATH: String = "res://assets/sprites/prop_tra_su_grove_0.png"
const GROVE_1_PATH: String = "res://assets/sprites/prop_tra_su_grove_1.png"
const GROVE_2_PATH: String = "res://assets/sprites/prop_tra_su_grove_2.png"
const GROVE_3_PATH: String = "res://assets/sprites/prop_tra_su_grove_3.png"
const GROVE_4_PATH: String = "res://assets/sprites/prop_tra_su_grove_4.png"
const GROVE_5_PATH: String = "res://assets/sprites/prop_tra_su_grove_5.png"
const BUSH_2_PATH: String = "res://assets/sprites/prop_tra_su_bush_2.png"
const SAMPAN_PROP_PATH: String = "res://assets/sprites/prop_tra_su_sampan.png"
const CHEST_PROP_PATH: String = "res://assets/sprites/elite_chest.png"

const ARENA_HALF: Vector2 = Vector2(768.0, 1152.0)
const START_SPAWN_POS: Vector2 = Vector2(-238.0, 975.0)
const WATER_CELL_PX: float = 24.0
const BRIDGE_CENTER_POS: Vector2 = Vector2(0.0, 505.0)
const BRIDGE_SCALE: Vector2 = Vector2(1.28, 1.32)
const S7_CAMERA_ZOOM: Vector2 = Vector2(0.90, 0.90)

@onready var color_overlay_rect: ColorRect = $ColorFilterLayer/ColorOverlay

var _color_shader_mat: ShaderMaterial = null
var _giant_tree_pos: Vector2 = Vector2(0.0, -540.0)
var _giant_tree_marker: Node2D = null
var _giant_tree_sprite: Sprite2D = null
var _trunk_collider_shape: CollisionShape2D = null
var _walkable_rects: Array[Rect2] = []
var _bridge_points: Array[Vector2] = []
var _guardians_spawned: bool = false
var _guardians_cleared: bool = false
var _tree_waves_spawned: int = 0
var _tree_wave_timer: float = 0.0
var _miniboss_spawned: bool = false
var _guardians: Array[EnemyBase] = []
var _miniboss_ref: EnemyBase = null
var _miniboss_hp_fill: ColorRect = null
var _miniboss_hp_label: Label = null
var _chest_node: Node2D = null
var _chest_opened: bool = false
var _chest_open_cooldown: float = 0.0
var _pickup_spawned: bool = false
var _pickup_collected: bool = false
var _pickup_node: GalaxySPickup = null
var _boots_pickup_node: GalaxySPickup = null
var _boots_collected: bool = false
var _victory_dialogue_started: bool = false


func _get_mission_id() -> String:
	return "s7"


func _get_bgm_track_id() -> String:
	return "combat_mekong"


func _get_floor_tile_path() -> String:
	return FOREST_FLOOR_TILE_PATH


func _get_wall_tile_path() -> String:
	return FOREST_WATER_TILE_PATH


func _get_initial_objective_text() -> String:
	return "Men theo cầu tre xuyên rừng tràm tiến lên bãi đất rộng dưới gốc cây cổ thụ!"


func _should_process_spawning() -> bool:
	return not _guardians_spawned and not _guardians_cleared and not _pickup_spawned


func _spawn_chaser_flock(_count: int = 10) -> void:
	# S7 Tra Su Forest uses forest enemies only (no generic robot chaser flocks).
	return


func _on_mission_setup_visuals() -> void:
	_color_shader_mat = setup_amoled_color_overlay(color_overlay_rect)
	_setup_tra_su_terrain_backdrop()


func _build_tiled_arena(_half: Vector2, _floor_path: String, _wall_path: String) -> bool:
	_arena_playable_half = ARENA_HALF
	return true


func _setup_tra_su_terrain_backdrop() -> void:
	var world_node: Node = get_node_or_null("World")
	var parent_node: Node = world_node if world_node != null else self

	# 1. Crisp tiled flooded water across the entire arena (256x256 world repeat matching S6 ripple scale)
	if ResourceLoader.exists(FOREST_WATER_TILE_PATH):
		var water_tex := load(FOREST_WATER_TILE_PATH) as Texture2D
		if water_tex != null:
			var water_spr := Sprite2D.new()
			water_spr.name = "TraSuWaterTiled"
			water_spr.z_index = -12
			water_spr.texture = water_tex
			water_spr.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
			water_spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			water_spr.region_enabled = true
			water_spr.scale = Vector2(0.5, 0.5)
			water_spr.region_rect = Rect2(0.0, 0.0, ARENA_HALF.x * 4.0, ARENA_HALF.y * 4.0)
			water_spr.position = Vector2.ZERO
			parent_node.add_child(water_spr)

	# 2. Crisp grassy island clearing scaled proportionally to Sam
	if ResourceLoader.exists(CLEARING_ISLAND_PROP_PATH):
		var island_tex := load(CLEARING_ISLAND_PROP_PATH) as Texture2D
		if island_tex != null:
			var island_spr := Sprite2D.new()
			island_spr.name = "TraSuClearingIsland"
			island_spr.z_index = -9
			island_spr.texture = island_tex
			island_spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			island_spr.position = Vector2(0.0, -560.0)
			island_spr.scale = Vector2(
				1080.0 / maxf(16.0, float(island_tex.get_width())),
				1040.0 / maxf(16.0, float(island_tex.get_height()))
			)
			parent_node.add_child(island_spr)

	# 3. Crisp Curved Bamboo Bridge over the flooded lotus swamp
	if ResourceLoader.exists(CURVED_BRIDGE_PROP_PATH):
		var bridge_tex := load(CURVED_BRIDGE_PROP_PATH) as Texture2D
		if bridge_tex != null:
			var bridge_spr := Sprite2D.new()
			bridge_spr.name = "TraSuCurvedBridge"
			bridge_spr.z_index = -5
			bridge_spr.texture = bridge_tex
			bridge_spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			bridge_spr.position = BRIDGE_CENTER_POS
			bridge_spr.scale = BRIDGE_SCALE
			parent_node.add_child(bridge_spr)

	# 4. Crisp Lotus & Lilypad clusters flanking both sides of the bridge
	_spawn_lotus_clusters(parent_node)

	# 4b. Wooden Sampans (Xuồng ba lá) moored beside the bridge entrance
	_spawn_start_sampan_dock(parent_node)

	# 5. Crisp Melaleuca (Tràm) trees framing the forest & clearing water edges
	_spawn_melaleuca_trees(parent_node)

	# 6. Crisp Giant Ancient Tree with grounded root shadow (Sam & enemies render on top of roots)
	var tree_shadow := Polygon2D.new()
	tree_shadow.name = "TraSuGiantTreeShadow"
	tree_shadow.z_index = -3
	tree_shadow.color = Color(0.05, 0.09, 0.03, 0.44)
	var tsh_pts := PackedVector2Array()
	for i: int in range(24):
		var a: float = (float(i) / 24.0) * TAU
		tsh_pts.append(_giant_tree_pos + Vector2(cos(a) * 168.0, 44.0 + sin(a) * 56.0))
	tree_shadow.polygon = tsh_pts
	parent_node.add_child(tree_shadow)

	var root_shadow := Polygon2D.new()
	root_shadow.name = "TraSuGiantRootShadow"
	root_shadow.z_index = -2
	root_shadow.color = Color(0.03, 0.06, 0.02, 0.36)
	var rsh_pts := PackedVector2Array()
	for i: int in range(20):
		var a: float = (float(i) / 20.0) * TAU
		rsh_pts.append(_giant_tree_pos + Vector2(cos(a) * 114.0, 32.0 + sin(a) * 38.0))
	root_shadow.polygon = rsh_pts
	parent_node.add_child(root_shadow)

	if ResourceLoader.exists(GIANT_TREE_PROP_PATH):
		var gtree_tex := load(GIANT_TREE_PROP_PATH) as Texture2D
		if gtree_tex != null:
			var gtree_spr := Sprite2D.new()
			gtree_spr.name = "TraSuGiantAncientTree"
			gtree_spr.z_index = -1
			gtree_spr.texture = gtree_tex
			gtree_spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			var gscale: float = 375.0 / maxf(16.0, float(gtree_tex.get_height()))
			gtree_spr.scale = Vector2(gscale, gscale)
			gtree_spr.position = _giant_tree_pos - Vector2(0.0, 45.0)
			parent_node.add_child(gtree_spr)
			_giant_tree_sprite = gtree_spr


func _spawn_lotus_clusters(parent_node: Node) -> void:
	var lotus_tex: Texture2D = load(LOTUS_CLUSTER_PROP_PATH) as Texture2D if ResourceLoader.exists(LOTUS_CLUSTER_PROP_PATH) else null
	var lotus2_tex: Texture2D = load(LOTUS_CLUSTER_2_PROP_PATH) as Texture2D if ResourceLoader.exists(LOTUS_CLUSTER_2_PROP_PATH) else null
	var lily_tex: Texture2D = load(LILYPAD_PROP_PATH) as Texture2D if ResourceLoader.exists(LILYPAD_PROP_PATH) else null
	var lotus_positions: Array[Vector3] = [
		Vector3(-562.0, 866.0, 87.0), Vector3(-463.0, 684.0, 95.0),
		Vector3(-422.0, 388.0, 90.0), Vector3(-293.0, 175.0, 83.0),
		Vector3(-381.0, 20.0, 88.0), Vector3(-185.0, 22.0, 80.0),
		Vector3(129.0, 945.0, 92.0), Vector3(300.0, 753.0, 96.0),
		Vector3(99.0, 567.0, 85.0), Vector3(361.0, 464.0, 94.0),
		Vector3(446.0, 237.0, 90.0), Vector3(569.0, -38.0, 84.0),
		Vector3(-20.0, 718.0, 81.0), Vector3(-133.0, 258.0, 82.0),
	]
	for idx: int in range(lotus_positions.size()):
		var spec: Vector3 = lotus_positions[idx]
		var cpos := Vector2(spec.x, spec.y)
		if lily_tex != null and idx % 2 == 1:
			var lspr := Sprite2D.new()
			lspr.name = "TraSuLilypad_%d" % idx
			lspr.z_index = -7
			lspr.texture = lily_tex
			lspr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			var ls: float = 50.0 / maxf(16.0, float(lily_tex.get_height()))
			lspr.scale = Vector2(ls, ls)
			lspr.rotation = float((idx * 43) % 360) * 0.01745
			lspr.position = cpos + Vector2(38.0 if idx % 4 == 1 else -38.0, 22.0)
			parent_node.add_child(lspr)
		var active_tex: Texture2D = lotus2_tex if (idx % 2 == 1 and lotus2_tex != null) else lotus_tex
		if active_tex != null:
			var spr := Sprite2D.new()
			spr.name = "TraSuLotusCluster_%d" % idx
			spr.z_index = -6
			spr.texture = active_tex
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			var s: float = spec.z / maxf(16.0, float(active_tex.get_height()))
			spr.scale = Vector2(s if idx % 3 != 0 else -s, s)
			spr.position = cpos
			parent_node.add_child(spr)


func _spawn_start_sampan_dock(parent_node: Node) -> void:
	if not ResourceLoader.exists(SAMPAN_PROP_PATH):
		return
	var sampan_tex := load(SAMPAN_PROP_PATH) as Texture2D
	if sampan_tex == null:
		return
	# Moored sampans floating cleanly beside the bridge scaled proportionally to Sam
	var boats: Array[Dictionary] = [
		{"pos": Vector2(-439.0, 962.0), "rot": -0.26, "w": 200.0, "flip": false},
		{"pos": Vector2(158.0, 108.0), "rot": -0.22, "w": 185.0, "flip": false},
		{"pos": Vector2(-58.0, 62.0), "rot": -0.18, "w": 181.0, "flip": false},
		{"pos": Vector2(466.0, 41.0), "rot": 0.22, "w": 189.0, "flip": true},
	]
	for idx: int in range(boats.size()):
		var b: Dictionary = boats[idx]
		var bpos: Vector2 = b["pos"]
		var bw: float = b["w"]
		var brot: float = b["rot"]

		var shadow := Polygon2D.new()
		shadow.name = "TraSuSampanShadow_%d" % idx
		shadow.z_index = -7
		shadow.color = Color(0.02, 0.08, 0.09, 0.38)
		var sh_pts := PackedVector2Array()
		for i: int in range(20):
			var a: float = (float(i) / 20.0) * TAU
			sh_pts.append(Vector2(cos(a) * (bw * 0.46), sin(a) * (bw * 0.14)))
		shadow.polygon = sh_pts
		shadow.position = bpos + Vector2(0.0, 11.0)
		shadow.rotation = brot
		parent_node.add_child(shadow)

		var spr := Sprite2D.new()
		spr.name = "TraSuStartSampan_%d" % idx
		spr.z_index = -6
		spr.texture = sampan_tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var ss: float = bw / maxf(16.0, float(sampan_tex.get_width()))
		spr.scale = Vector2(-ss if bool(b["flip"]) else ss, ss)
		spr.rotation = brot
		spr.position = bpos
		parent_node.add_child(spr)


func _spawn_melaleuca_trees(parent_node: Node) -> void:
	# 1. Intact Melaleuca groves (never cropped!) wrapping the northern grassy island water edges
	var grove_paths: Array[String] = [
		GROVE_0_PATH, GROVE_1_PATH, GROVE_2_PATH, GROVE_3_PATH, GROVE_4_PATH, GROVE_5_PATH
	]
	var grove_texs: Array[Texture2D] = []
	for p: String in grove_paths:
		if ResourceLoader.exists(p):
			var t := load(p) as Texture2D
			if t != null:
				grove_texs.append(t)

	if not grove_texs.is_empty():
		# North shoreline stays behind TraSuClearingIsland (-9) so north bank leaves/rocks stay in front of trunks
		var north_container := Node2D.new()
		north_container.name = "TraSuNorthGroveYSort"
		north_container.z_index = -10
		north_container.y_sort_enabled = true
		parent_node.add_child(north_container)

		# Left & Right shoreline Melaleuca rows sit ABOVE the bank (z_index = 2) at realistic ~3.5x Sam height (274-306px)
		# so the Giant Ancient Tree (375px) towers cleanly above them!
		var side_container := Node2D.new()
		side_container.name = "TraSuSideGroveYSort"
		side_container.z_index = 2
		side_container.y_sort_enabled = true
		parent_node.add_child(side_container)

		var side_grove_spots: Array[Dictionary] = [
			# Left shoreline — dense trunks hugging the water edge
			{"pos": Vector2(-570.0, -945.0), "h": 278.0, "idx": 2, "flip": false},
			{"pos": Vector2(-580.0, -850.0), "h": 282.0, "idx": 1, "flip": false},
			{"pos": Vector2(-588.0, -755.0), "h": 288.0, "idx": 4, "flip": false},
			{"pos": Vector2(-590.0, -660.0), "h": 285.0, "idx": 5, "flip": false},
			{"pos": Vector2(-590.0, -565.0), "h": 290.0, "idx": 1, "flip": false},
			{"pos": Vector2(-590.0, -470.0), "h": 288.0, "idx": 2, "flip": false},
			{"pos": Vector2(-585.0, -375.0), "h": 284.0, "idx": 4, "flip": false},
			{"pos": Vector2(-578.0, -280.0), "h": 280.0, "idx": 5, "flip": false},
			{"pos": Vector2(-568.0, -185.0), "h": 274.0, "idx": 1, "flip": false},
			# Outer left water row — taller backdrop
			{"pos": Vector2(-670.0, -895.0), "h": 300.0, "idx": 0, "flip": false},
			{"pos": Vector2(-682.0, -705.0), "h": 306.0, "idx": 3, "flip": false},
			{"pos": Vector2(-682.0, -515.0), "h": 306.0, "idx": 0, "flip": false},
			{"pos": Vector2(-674.0, -325.0), "h": 300.0, "idx": 3, "flip": false},
			# Right shoreline — dense trunks hugging the water edge
			{"pos": Vector2(570.0, -945.0), "h": 278.0, "idx": 2, "flip": true},
			{"pos": Vector2(580.0, -850.0), "h": 282.0, "idx": 1, "flip": true},
			{"pos": Vector2(588.0, -755.0), "h": 288.0, "idx": 4, "flip": true},
			{"pos": Vector2(590.0, -660.0), "h": 285.0, "idx": 5, "flip": true},
			{"pos": Vector2(590.0, -565.0), "h": 290.0, "idx": 1, "flip": true},
			{"pos": Vector2(590.0, -470.0), "h": 288.0, "idx": 2, "flip": true},
			{"pos": Vector2(585.0, -375.0), "h": 284.0, "idx": 4, "flip": true},
			{"pos": Vector2(578.0, -280.0), "h": 280.0, "idx": 5, "flip": true},
			{"pos": Vector2(568.0, -185.0), "h": 274.0, "idx": 1, "flip": true},
			# Outer right water row — taller backdrop
			{"pos": Vector2(670.0, -895.0), "h": 300.0, "idx": 0, "flip": true},
			{"pos": Vector2(682.0, -705.0), "h": 306.0, "idx": 3, "flip": true},
			{"pos": Vector2(682.0, -515.0), "h": 306.0, "idx": 0, "flip": true},
			{"pos": Vector2(674.0, -325.0), "h": 300.0, "idx": 3, "flip": true},
		]
		var north_grove_spots: Array[Dictionary] = [
			{"pos": Vector2(-435.0, -960.0), "h": 255.0, "idx": 1, "flip": false},
			{"pos": Vector2(-326.0, -972.0), "h": 262.0, "idx": 4, "flip": false},
			{"pos": Vector2(-218.0, -980.0), "h": 266.0, "idx": 2, "flip": false},
			{"pos": Vector2(-109.0, -985.0), "h": 270.0, "idx": 5, "flip": false},
			{"pos": Vector2(0.0, -988.0), "h": 274.0, "idx": 1, "flip": false},
			{"pos": Vector2(109.0, -985.0), "h": 270.0, "idx": 5, "flip": true},
			{"pos": Vector2(218.0, -980.0), "h": 266.0, "idx": 2, "flip": true},
			{"pos": Vector2(326.0, -972.0), "h": 262.0, "idx": 4, "flip": true},
			{"pos": Vector2(435.0, -960.0), "h": 255.0, "idx": 1, "flip": true},
		]
		for i: int in range(side_grove_spots.size()):
			var spec: Dictionary = side_grove_spots[i]
			var tex: Texture2D = grove_texs[int(spec["idx"]) % grove_texs.size()]
			var spr := Sprite2D.new()
			spr.name = "TraSuSideGrove_%d" % i
			spr.texture = tex
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			spr.offset = Vector2(0.0, -float(tex.get_height()) * 0.42)
			var s: float = float(spec["h"]) / maxf(16.0, float(tex.get_height()))
			spr.scale = Vector2(-s if bool(spec["flip"]) else s, s)
			spr.position = spec["pos"]
			side_container.add_child(spr)
		for i: int in range(north_grove_spots.size()):
			var spec: Dictionary = north_grove_spots[i]
			var tex: Texture2D = grove_texs[int(spec["idx"]) % grove_texs.size()]
			var spr := Sprite2D.new()
			spr.name = "TraSuNorthGrove_%d" % i
			spr.texture = tex
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			spr.offset = Vector2(0.0, -float(tex.get_height()) * 0.42)
			var s: float = float(spec["h"]) / maxf(16.0, float(tex.get_height()))
			spr.scale = Vector2(-s if bool(spec["flip"]) else s, s)
			spr.position = spec["pos"]
			north_container.add_child(spr)


func _build_mission_landmarks() -> void:
	var world_node: Node = get_node_or_null("World")
	var parent_node: Node = world_node if world_node != null else self

	_walkable_rects.clear()
	# 1. Spacious Upper Forest Clearing Island around the Giant Tree
	var top_clearing := Rect2(Vector2(-434.0, -889.0), Vector2(868.0, 714.0))
	_walkable_rects.append(top_clearing)

	# 2. Curved Bamboo Bridge from South Entry up into the Forest Clearing
	_bridge_points = [
		Vector2(-210.0, 1103.0),
		Vector2(-236.0, 1020.0),
		Vector2(-259.0, 915.0),
		Vector2(-265.0, 809.0),
		Vector2(-252.0, 704.0),
		Vector2(-220.0, 598.0),
		Vector2(-155.0, 493.0),
		Vector2(-52.0, 387.0),
		Vector2(76.0, 282.0),
		Vector2(196.0, 176.0),
		Vector2(294.0, 71.0),
		Vector2(322.0, -35.0),
		Vector2(278.0, -141.0),
	]
	for i: int in range(_bridge_points.size() - 1):
		var p0: Vector2 = _bridge_points[i]
		var p1: Vector2 = _bridge_points[i + 1]
		var steps: int = 4
		for s: int in range(steps + 1):
			var pt: Vector2 = p0.lerp(p1, float(s) / float(steps))
			_walkable_rects.append(Rect2(pt - Vector2(63.0, 50.0), Vector2(126.0, 100.0)))

	# 3. Giant Tree invisible trunk collision & HUD marker (scaled to Sam & trunk base)
	var trunk_body := StaticBody2D.new()
	trunk_body.name = "TraSuGiantTreeTrunkCollider"
	trunk_body.collision_layer = 1
	trunk_body.collision_mask = 0
	trunk_body.position = _giant_tree_pos + Vector2(0.0, -20.0)
	var trunk_shape := CollisionShape2D.new()
	var trunk_rect := RectangleShape2D.new()
	trunk_rect.size = Vector2(92.0, 46.0)
	trunk_shape.shape = trunk_rect
	trunk_body.add_child(trunk_shape)
	_trunk_collider_shape = trunk_shape
	parent_node.add_child(trunk_body)
	_obstacle_rects.append(Rect2(_giant_tree_pos + Vector2(-46.0, -43.0), Vector2(92.0, 46.0)))
	_giant_tree_marker = Node2D.new()
	_giant_tree_marker.name = "GiantTreeBeaconMarker"
	_giant_tree_marker.position = _giant_tree_pos + Vector2(0.0, 90.0)
	parent_node.add_child(_giant_tree_marker)

	# 4. Water/Swamp perimeter colliders outside the clearing and curved bridge
	_build_water_colliders(parent_node)

	# 5. Glowing lotus-pad supply props distributed along the bridge & spacious clearing (drop HP / rewards)
	for bp: Vector2 in [
		Vector2(-242.0, 718.0), Vector2(-120.0, 456.0), Vector2(216.0, 154.0),
		Vector2(-294.0, -371.0), Vector2(294.0, -371.0),
		Vector2(-364.0, -679.0), Vector2(364.0, -679.0),
		Vector2(0.0, -315.0)
	]:
		_spawn_lotus_supply_prop(bp)


func _spawn_lotus_supply_prop(pos: Vector2) -> void:
	var prop: BreakableProp = _spawn_breakable_prop(pos)
	if prop == null:
		return
	if ResourceLoader.exists(LOTUS_SUPPLY_PROP_PATH):
		var ltex := load(LOTUS_SUPPLY_PROP_PATH) as Texture2D
		if ltex != null:
			var spr: Sprite2D = prop.get_node_or_null("Sprite2D") as Sprite2D
			if spr == null:
				for ch: Node in prop.get_children():
					if ch is Sprite2D:
						spr = ch as Sprite2D
						break
			if spr != null:
				spr.texture = ltex
				spr.hframes = 1
				spr.vframes = 1
				spr.frame = 0
				var sf: float = 54.0 / maxf(16.0, float(ltex.get_height()))
				spr.scale = Vector2(sf, sf)
				spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				spr.modulate = Color(1.06, 1.06, 1.06, 1.0)
	var glow := Polygon2D.new()
	glow.name = "LotusSupplyGlow"
	glow.show_behind_parent = true
	glow.z_index = -1
	glow.color = Color(0.35, 0.98, 0.62, 0.30)
	var gpts := PackedVector2Array()
	for i: int in range(20):
		var a: float = (float(i) / 20.0) * TAU
		gpts.append(Vector2(cos(a) * 28.0, 10.0 + sin(a) * 12.0))
	glow.polygon = gpts
	prop.add_child(glow)
	var tw := prop.create_tween().set_loops()
	tw.tween_property(glow, "modulate:a", 0.50, 0.85).set_trans(Tween.TRANS_SINE)
	tw.tween_property(glow, "modulate:a", 1.0, 0.85).set_trans(Tween.TRANS_SINE)


func _is_point_walkable(pt: Vector2) -> bool:
	for r: Rect2 in _walkable_rects:
		if r.has_point(pt):
			return true
	return false


func _build_water_colliders(parent_node: Node) -> void:
	var water_body := StaticBody2D.new()
	water_body.name = "TraSuWaterBoundaries"
	water_body.collision_layer = 1
	water_body.collision_mask = 0
	parent_node.add_child(water_body)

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
				water_body.add_child(shape_node)
				run_start = -1


func _spawn_sam() -> void:
	super._spawn_sam()
	if sam != null:
		sam.global_position = START_SPAWN_POS
		if sam.camera != null:
			sam.camera.zoom = S7_CAMERA_ZOOM
			sam.camera.position = Vector2.ZERO
			sam.camera.reset_smoothing()
			sam.camera.force_update_scroll()


func _on_mission_ready() -> void:
	if sam != null:
		sam.global_position = START_SPAWN_POS
		if sam.camera != null:
			var was_smooth: bool = sam.camera.position_smoothing_enabled
			sam.camera.position_smoothing_enabled = false
			sam.camera.zoom = S7_CAMERA_ZOOM
			sam.camera.limit_left = int(-ARENA_HALF.x)
			sam.camera.limit_right = int(ARENA_HALF.x)
			sam.camera.limit_top = int(-ARENA_HALF.y)
			sam.camera.limit_bottom = int(ARENA_HALF.y)
			sam.camera.position = Vector2.ZERO
			sam.camera.reset_smoothing()
			sam.camera.force_update_scroll()
			sam.camera.position_smoothing_enabled = was_smooth
	await get_tree().process_frame
	if not _mission_ended:
		play_dialogue("dlg_s7_tra_su_intro")


func _find_safe_spawn_position() -> Vector2:
	var sam_pos: Vector2 = sam.global_position if sam != null else START_SPAWN_POS
	var vis_rect: Rect2 = _get_visible_world_rect()
	var excl: Rect2 = vis_rect.grow(SPAWN_OFFSCREEN_MARGIN)
	if _walkable_rects.is_empty():
		return _enforce_offscreen_position(_giant_tree_pos + Vector2(0.0, 220.0), vis_rect, SPAWN_OFFSCREEN_MARGIN)
	for _attempt: int in range(36):
		var rect: Rect2 = _walkable_rects[_rng.randi_range(0, _walkable_rects.size() - 1)]
		var pad: float = 36.0
		if rect.size.x <= pad * 2.0 or rect.size.y <= pad * 2.0:
			continue
		var cand := Vector2(
			_rng.randf_range(rect.position.x + pad, rect.end.x - pad),
			_rng.randf_range(rect.position.y + pad, rect.end.y - pad)
		)
		var d: float = cand.distance_to(sam_pos)
		if d >= 280.0 and d <= 860.0 and not excl.has_point(cand):
			return cand
	return _enforce_offscreen_position(sam_pos + Vector2(360.0, 0.0), vis_rect, SPAWN_OFFSCREEN_MARGIN)


func _on_mission_physics_process(delta: float) -> void:
	if _miniboss_ref != null and is_instance_valid(_miniboss_ref) and _miniboss_ref.is_alive():
		if _miniboss_hp_fill != null and is_instance_valid(_miniboss_hp_fill):
			var ratio: float = clampf(_miniboss_ref.hp / maxf(1.0, _miniboss_ref.max_hp), 0.0, 1.0)
			_miniboss_hp_fill.size.x = 128.0 * ratio
		if _miniboss_hp_label != null and is_instance_valid(_miniboss_hp_label):
			_miniboss_hp_label.text = "ONG CHÚA: %d / %d" % [maxi(0, int(ceil(_miniboss_ref.hp))), int(ceil(_miniboss_ref.max_hp))]

	if not _guardians_spawned and not _mission_ended and sam != null and run_state != null:
		if sam.global_position.y <= -310.0 and run_state.elapsed_time >= 10.0:
			_spawn_tree_guardian_swarm()

	if _guardians_spawned and not _guardians_cleared:
		# Spawn waves 2 & 3 every 3 seconds (6 enemies per wave)
		if _tree_waves_spawned < 3:
			_tree_wave_timer -= delta
			if _tree_wave_timer <= 0.0:
				_spawn_tree_wave(_tree_waves_spawned + 1)
				if _tree_waves_spawned < 3:
					_tree_wave_timer = 3.0
		elif not _miniboss_spawned:
			# Once all 3 waves (18 enemies) have spawned, trigger Queen Bee when <= 20% remain (<= 4 alive)
			var alive_count: int = 0
			for g: EnemyBase in _guardians:
				if g != null and is_instance_valid(g) and g.is_alive():
					alive_count += 1
			if alive_count <= 4:
				_spawn_tra_su_miniboss()
		else:
			# Mini-Boss defeated -> drop Treasure Chest
			if _miniboss_ref == null or not is_instance_valid(_miniboss_ref) or not _miniboss_ref.is_alive():
				_guardians_cleared = true
				_spawn_treasure_chest()

	if _chest_node != null and is_instance_valid(_chest_node) and not _chest_opened and sam != null:
		if _chest_open_cooldown > 0.0:
			_chest_open_cooldown = maxf(0.0, _chest_open_cooldown - delta)
		elif sam.global_position.distance_to(_chest_node.global_position) <= 68.0:
			_open_treasure_chest()


func _check_victory_condition() -> void:
	if _mission_ended or mission_data == null or run_state == null:
		return
	if not _guardians_spawned and run_state.elapsed_time >= mission_data.duration_sec * 0.72:
		_spawn_tree_guardian_swarm()
	if _chest_node == null and not _chest_opened and not _pickup_spawned and run_state.elapsed_time >= mission_data.duration_sec and _guardians_cleared:
		_spawn_treasure_chest()


func _spawn_tree_guardian_swarm() -> void:
	if _guardians_spawned:
		return
	_guardians_spawned = true
	_tree_waves_spawned = 0
	_miniboss_spawned = false
	_guardians.clear()
	_spawn_tree_wave(1)
	_tree_wave_timer = 3.0


func _spawn_tree_wave(wave_num: int) -> void:
	_tree_waves_spawned = wave_num
	var snake_data: EnemyData = CampaignCatalog.get_enemy("enemy_tra_su_snake")
	var bee_data: EnemyData = CampaignCatalog.get_enemy("enemy_tra_su_bee")
	var mosquito_data: EnemyData = CampaignCatalog.get_enemy("enemy_tra_su_mosquito")
	var offsets: Array[Vector2] = [
		Vector2(-230.0, 70.0),
		Vector2(230.0, 70.0),
		Vector2(-165.0, 165.0),
		Vector2(165.0, 165.0),
		Vector2(-75.0, 210.0),
		Vector2(75.0, 210.0),
	]
	for i: int in range(offsets.size()):
		var kind_idx: int = (i + wave_num) % 3
		var d: EnemyData = snake_data if kind_idx == 0 else (bee_data if kind_idx == 1 else mosquito_data)
		if d == null:
			d = snake_data if snake_data != null else bee_data
		if d == null:
			continue
		var guard: EnemyBase = spawn_pooled_enemy(d, _giant_tree_pos + offsets[i])
		if guard != null:
			_guardians.append(guard)
	_play_sfx_safe("beacon_alert", 0.0)
	_objective_text = "Đợt %d/3 dưới gốc Cây Cổ Thụ! Hạ ~80%% bầy quái để dụ Ong Chúa!" % wave_num
	_update_mission_hud()


func _spawn_tra_su_miniboss() -> void:
	if _miniboss_spawned:
		return
	_miniboss_spawned = true
	var boss_data: EnemyData = CampaignCatalog.get_enemy("enemy_tra_su_bee")
	if boss_data == null:
		boss_data = CampaignCatalog.get_enemy("enemy_tra_su_snake")
	if boss_data == null:
		_guardians_cleared = true
		_spawn_treasure_chest()
		return
	var boss: EnemyBase = spawn_pooled_enemy(boss_data, _giant_tree_pos + Vector2(0.0, 110.0))
	if boss != null:
		boss.set_elite(true)
		boss.scale = Vector2(1.38, 1.38)
		boss.max_hp *= 2.0
		boss.hp = boss.max_hp
		boss._speed_mult *= 0.85
		_miniboss_ref = boss
		_attach_miniboss_hp_bar(boss)
		_guardians.append(boss)
	_play_sfx_safe("beacon_alert", 0.0)
	_objective_text = "Mini-Boss Ong Chúa xuất hiện! Hạ gục để rơi Rương Báu!"
	_update_mission_hud()


func _attach_miniboss_hp_bar(boss: EnemyBase) -> void:
	var holder := Node2D.new()
	holder.name = "MiniBossHPBar"
	holder.position = Vector2(0.0, -56.0)
	holder.z_index = 20

	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.08, 0.10, 0.88)
	bg.position = Vector2(-66.0, -10.0)
	bg.size = Vector2(132.0, 12.0)
	holder.add_child(bg)

	var fill := ColorRect.new()
	fill.color = Color(0.96, 0.25, 0.22, 1.0)
	fill.position = Vector2(-64.0, -8.0)
	fill.size = Vector2(128.0, 8.0)
	holder.add_child(fill)
	_miniboss_hp_fill = fill

	var lbl := Label.new()
	lbl.text = "ONG CHÚA: %d / %d" % [int(ceil(boss.hp)), int(ceil(boss.max_hp))]
	lbl.position = Vector2(-80.0, -28.0)
	lbl.size = Vector2(160.0, 18.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	lbl.add_theme_constant_override("outline_size", 3)
	holder.add_child(lbl)
	_miniboss_hp_label = lbl

	boss.add_child(holder)


func _spawn_treasure_chest() -> void:
	if _chest_node != null or _pickup_spawned:
		return
	clear_all_combat_hazards()
	clear_enemies_except()
	var parent_node: Node = pickups_root if pickups_root != null else self
	var chest := Node2D.new()
	chest.name = "TraSuTreasureChest"
	chest.position = _giant_tree_pos + Vector2(0.0, 110.0)
	chest.z_index = 0

	var glow := Polygon2D.new()
	glow.z_index = -1
	glow.color = Color(0.95, 0.86, 0.32, 0.40)
	var gpts := PackedVector2Array()
	for i: int in range(20):
		var a: float = (float(i) / 20.0) * TAU
		gpts.append(Vector2(cos(a) * 38.0, 10.0 + sin(a) * 15.0))
	glow.polygon = gpts
	chest.add_child(glow)

	if ResourceLoader.exists(CHEST_PROP_PATH):
		var ctex := load(CHEST_PROP_PATH) as Texture2D
		if ctex != null:
			var cspr := Sprite2D.new()
			cspr.texture = ctex
			cspr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			var cs: float = 58.0 / maxf(16.0, float(ctex.get_height()))
			cspr.scale = Vector2(cs, cs)
			cspr.modulate = Color(0.86, 1.0, 0.78, 1.0)
			chest.add_child(cspr)

	if ResourceLoader.exists(BUSH_2_PATH):
		var ftex := load(BUSH_2_PATH) as Texture2D
		if ftex != null:
			var fspr := Sprite2D.new()
			fspr.z_index = -1
			fspr.texture = ftex
			fspr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			var fs: float = 32.0 / maxf(16.0, float(ftex.get_height()))
			fspr.scale = Vector2(fs, fs)
			fspr.position = Vector2(-20.0, 12.0)
			chest.add_child(fspr)

	var clbl := Label.new()
	clbl.text = "MỞ RƯƠNG BÁU S7"
	clbl.position = Vector2(-95.0, -52.0)
	clbl.size = Vector2(190.0, 22.0)
	clbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clbl.add_theme_font_size_override("font_size", 13)
	clbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42, 1.0))
	clbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	clbl.add_theme_constant_override("outline_size", 3)
	chest.add_child(clbl)

	chest.scale = Vector2(0.25, 0.25)
	parent_node.add_child(chest)
	var drop_tw := create_tween()
	drop_tw.tween_property(chest, "scale", Vector2(1.0, 1.0), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_chest_node = chest
	_chest_open_cooldown = 0.85
	_play_sfx_safe("beacon_alert", 0.0)
	_objective_text = "Ong Chúa đã gục! Lại gần mở Rương Báu dưới gốc cây!"
	_update_mission_hud()


func _open_treasure_chest() -> void:
	if _chest_opened:
		return
	_chest_opened = true
	if _chest_node != null and is_instance_valid(_chest_node):
		var tw := create_tween()
		tw.tween_property(_chest_node, "scale", Vector2(1.35, 1.35), 0.18)
		tw.tween_property(_chest_node, "modulate:a", 0.0, 0.22)
		tw.tween_callback(_chest_node.queue_free)
		_chest_node = null
	_spawn_s7_pickup()


func _spawn_s7_pickup() -> void:
	if _pickup_spawned:
		return
	_pickup_spawned = true
	clear_all_combat_hazards()
	clear_enemies_except()
	_pickup_node = spawn_galaxy_pickup(
		ITEM_GALAXY_S7_PATH,
		_giant_tree_pos + Vector2(-90.0, 130.0),
		Color(0.32, 0.96, 0.62, 1.0),
		_on_s7_pickup_collected
	)
	_boots_pickup_node = spawn_galaxy_pickup(
		ITEM_S7_BOOTS_PATH,
		_giant_tree_pos + Vector2(90.0, 130.0),
		Color(0.28, 0.85, 1.0, 1.0),
		_on_s7_boots_collected
	)
	_play_sfx_safe("beacon_alert", 0.0)
	_objective_text = "Rương báu đã mở! Nhặt Mảnh Ký Ức S7 và Giày Dual Pixel!"
	_update_mission_hud()


func _on_s7_pickup_collected() -> void:
	if _mission_ended or _pickup_collected:
		return
	_pickup_collected = true
	var pickup_pos: Vector2 = _pickup_node.global_position if (_pickup_node != null and is_instance_valid(_pickup_node)) else _giant_tree_pos
	_pickup_node = null

	var cp: Node = _get_campaign_progress()
	var newly_claimed: bool = false
	if cp != null and cp.has_method("claim_permanent_upgrade"):
		newly_claimed = bool(cp.call("claim_permanent_upgrade", "perm_s7_dual_pixel", "s7_dual_pixel_boots"))
	if newly_claimed:
		_newly_unlocked_perm_id = "perm_s7_dual_pixel"
	refresh_player_loadout()

	show_item_acquire_showcase(
		pickup_pos,
		ITEM_GALAXY_S7_PATH,
		"MẢNH KÝ ỨC S7 — DUAL PIXEL",
		"Galaxy S7 Dual Pixel",
		"Tăng +12% tốc đánh, +4% chí mạng và khai mở sức mạnh Dual Pixel!",
		Color(0.32, 0.96, 0.62, 1.0),
		_maybe_trigger_s7_victory_dialogue
	)


func _on_s7_boots_collected() -> void:
	if _mission_ended or _boots_collected:
		return
	_boots_collected = true
	var bpos: Vector2 = _boots_pickup_node.global_position if (_boots_pickup_node != null and is_instance_valid(_boots_pickup_node)) else _giant_tree_pos
	_boots_pickup_node = null
	refresh_player_loadout()

	show_item_acquire_showcase(
		bpos,
		ITEM_S7_BOOTS_PATH,
		"GIÀY DUAL PIXEL — GIÁP CHÂN LV2",
		"Giáp Chân LV2",
		"Đồng bộ Giáp Chân LV2 (+15% tốc độ chạy & +0.15s bất tử khi nhận sát thương)!",
		Color(0.28, 0.85, 1.0, 1.0),
		_maybe_trigger_s7_victory_dialogue
	)


func _maybe_trigger_s7_victory_dialogue() -> void:
	if _victory_dialogue_started or _mission_ended:
		return
	if _pickup_collected and (_boots_collected or _boots_pickup_node == null or not is_instance_valid(_boots_pickup_node)):
		_victory_dialogue_started = true
		call_deferred("_start_s7_victory_dialogue")
	else:
		_update_mission_hud()


func _start_s7_victory_dialogue() -> void:
	if _mission_ended:
		return
	play_dialogue("dlg_s7_kcc_warning", _on_victory_dialogue_finished)


func _on_victory_dialogue_finished() -> void:
	_complete_mission_victory()


func _update_mission_hud() -> void:
	if _chest_node != null and is_instance_valid(_chest_node):
		update_hud_beacon(_chest_node, "Rương Báu S7")
	elif _pickup_node != null and is_instance_valid(_pickup_node):
		update_hud_beacon(_pickup_node, "Galaxy S7")
	elif _boots_pickup_node != null and is_instance_valid(_boots_pickup_node):
		update_hud_beacon(_boots_pickup_node, "Giày Dual Pixel")
	elif not _guardians_spawned and _giant_tree_marker != null and is_instance_valid(_giant_tree_marker):
		update_hud_beacon(_giant_tree_marker, "Cây Cổ Thụ")
	else:
		update_hud_beacon(null, "")
