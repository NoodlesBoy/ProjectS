class_name S23BenThanhNightMission
extends MissionControllerBase

## Playable Mission S23: Thành Phố Về Đêm — Chợ Bến Thành
## - Night market darkness shader clears within Sam's Nightography aura once activated.
## - LV3 Sam + Upgraded FAlly (f_upgraded = true) fight Boss iPhone 15.
## - Claiming Galaxy S23 reveals the glowing signal tower leading to the iPhone lair.

const F_ALLY_SCENE: PackedScene = preload("res://actors/allies/f_ally.tscn")
const IPHONE_15_BOSS_SCENE: PackedScene = preload("res://actors/bosses/iphone_15_boss.tscn")

const MARKET_FLOOR_TILE_PATH: String = "res://assets/tiles/ben_thanh_floor_tile.png"
const MARKET_WALL_TILE_PATH: String = "res://assets/tiles/market_wall_tile.png"
const NIGHT_DARKNESS_SHADER_PATH: String = "res://shaders/night_darkness.gdshader"
const MARKET_STALL_PROP_PATH: String = "res://assets/sprites/prop_ben_thanh_stall.png"
const CLOCKTOWER_PROP_PATH: String = "res://assets/sprites/prop_ben_thanh_clocktower.png"
const SIGNAL_TOWER_PROP_PATH: String = "res://assets/sprites/prop_signal_tower.png"
const ITEM_GALAXY_S23_PATH: String = "res://assets/sprites/item_galaxy_s23.png"
const ITEM_NIGHT_LENS_PATH: String = "res://assets/sprites/item_s23_night_lens.png"

@onready var color_overlay_rect: ColorRect = $ColorFilterLayer/ColorOverlay

var _color_shader_mat: ShaderMaterial = null
var _darkness_rect: ColorRect = null
var _darkness_mat: ShaderMaterial = null
var _f_ally: FAlly = null
var _nightography_triggered: bool = false
var _boss: Iphone15Boss = null
var _boss_spawned: bool = false
var _boss_defeated: bool = false
var _pickup_spawned: bool = false
var _pickup_collected: bool = false
var _pickup_node: GalaxySPickup = null
var _signal_tower_node: Node2D = null


func _get_mission_id() -> String:
	return "s23"


func _get_bgm_track_id() -> String:
	return "combat_night_city"


func _get_floor_tile_path() -> String:
	return MARKET_FLOOR_TILE_PATH


func _get_wall_tile_path() -> String:
	return MARKET_WALL_TILE_PATH


func _get_initial_objective_text() -> String:
	return "Tìm lõi Galaxy S23 (200MP) giữa màn đêm Chợ Bến Thành"


func _should_process_spawning() -> bool:
	return not _boss_spawned and not _boss_defeated


func _on_mission_setup_visuals() -> void:
	_color_shader_mat = setup_amoled_color_overlay(color_overlay_rect)
	_setup_night_darkness()


func _setup_night_darkness() -> void:
	var cfl: Node = get_node_or_null("ColorFilterLayer")
	if cfl == null or not ResourceLoader.exists(NIGHT_DARKNESS_SHADER_PATH):
		return
	var sh := load(NIGHT_DARKNESS_SHADER_PATH) as Shader
	if sh == null:
		return
	_darkness_mat = ShaderMaterial.new()
	_darkness_mat.shader = sh
	_darkness_mat.set_shader_parameter("light_radius", 0.22)
	_darkness_mat.set_shader_parameter("softness", 0.14)
	_darkness_mat.set_shader_parameter("darkness_alpha", 0.80)
	_darkness_rect = ColorRect.new()
	_darkness_rect.name = "NightDarknessOverlay"
	_darkness_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_darkness_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_darkness_rect.material = _darkness_mat
	cfl.add_child(_darkness_rect)


func _on_mission_ready() -> void:
	if actors_root != null and sam != null:
		_f_ally = F_ALLY_SCENE.instantiate() as FAlly
		actors_root.add_child(_f_ally)
		_f_ally.global_position = sam.global_position + Vector2(-72.0, -20.0)
		_f_ally.setup(sam, _enemy_grid, run_state, true)
		_f_ally.set_upgraded(true)

	var cp: Node = _get_campaign_progress()
	if cp != null and cp.has_method("has_permanent_upgrade") and bool(cp.call("has_permanent_upgrade", "perm_s23_nightography")):
		_activate_nightography_aura(false)

	play_dialogue("dlg_s23_ben_thanh_intro")


func _build_mission_landmarks() -> void:
	var stall_tex: Texture2D = load(MARKET_STALL_PROP_PATH) as Texture2D if ResourceLoader.exists(MARKET_STALL_PROP_PATH) else null
	var clock_tex: Texture2D = load(CLOCKTOWER_PROP_PATH) as Texture2D if ResourceLoader.exists(CLOCKTOWER_PROP_PATH) else null
	_create_landmark_obstacle(Vector2(0.0, -680.0), Vector2(124.0, 96.0), clock_tex, Color(0.76, 0.64, 0.42, 1.0), 1.65)
	for p: Vector2 in [
		Vector2(-460.0, -340.0), Vector2(460.0, -340.0),
		Vector2(-460.0, 340.0), Vector2(460.0, 340.0),
		Vector2(-880.0, 0.0), Vector2(880.0, 0.0),
		Vector2(0.0, 680.0)
	]:
		_create_landmark_obstacle(p, Vector2(124.0, 72.0), stall_tex, Color(0.24, 0.20, 0.36, 1.0), 1.18)

	for bp: Vector2 in [
		Vector2(-260.0, 0.0), Vector2(260.0, 0.0),
		Vector2(-680.0, -480.0), Vector2(680.0, 480.0)
	]:
		_spawn_breakable_prop(bp)


func _process(_delta: float) -> void:
	if _darkness_mat != null and sam != null and is_instance_valid(sam):
		var vp: Viewport = get_viewport()
		var vp_sz: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(540.0, 960.0)
		var screen_pos: Vector2 = sam.get_global_transform_with_canvas().origin
		var uv := Vector2(
			clampf(screen_pos.x / maxf(1.0, vp_sz.x), 0.0, 1.0),
			clampf(screen_pos.y / maxf(1.0, vp_sz.y), 0.0, 1.0)
		)
		_darkness_mat.set_shader_parameter("sam_screen_uv", uv)


func _on_mission_physics_process(_delta: float) -> void:
	if not _nightography_triggered and mission_data != null and run_state != null and run_state.elapsed_time >= mission_data.antenna_spawn_time:
		_activate_nightography_aura(true)


func _activate_nightography_aura(play_story: bool) -> void:
	if _nightography_triggered:
		return
	_nightography_triggered = true
	if sam != null:
		sam.set_nightography_active(true)
	if _darkness_mat != null:
		_darkness_mat.set_shader_parameter("light_radius", 0.56)
		_darkness_mat.set_shader_parameter("softness", 0.28)
		_darkness_mat.set_shader_parameter("darkness_alpha", 0.16)
	var cp: Node = _get_campaign_progress()
	if cp != null and cp.has_method("claim_permanent_upgrade"):
		var newly: bool = bool(cp.call("claim_permanent_upgrade", "perm_s23_nightography", "s23_nightography"))
		if newly:
			_newly_unlocked_perm_id = "perm_s23_nightography"
	refresh_player_loadout()
	_objective_text = "Chiến Thần Bóng Đêm đã kích hoạt! Cảnh giác cổng chợ phía trước!"
	if play_story:
		play_dialogue("dlg_s23_nightography_unlock")


func _check_victory_condition() -> void:
	if _mission_ended or mission_data == null or run_state == null:
		return
	if not _boss_spawned and run_state.elapsed_time >= mission_data.duration_sec:
		_spawn_iphone15_boss()


func _spawn_iphone15_boss() -> void:
	if _boss_spawned:
		return
	_boss_spawned = true
	_boss = spawn_campaign_boss(IPHONE_15_BOSS_SCENE, _find_safe_spawn_position(), "BOSS: iPhone 15", "boss_neo") as Iphone15Boss
	if _boss != null:
		_boss.hp_changed.connect(_on_boss_hp_changed)
		_boss.defeated.connect(_on_boss_defeated)
	_objective_text = "Cùng F nâng cấp đánh bại Boss iPhone 15!"
	play_dialogue("dlg_s23_iphone15_boss")


func _on_boss_hp_changed(cur_hp: float, max_hp_val: float) -> void:
	if _hud != null and _hud.has_method("update_boss_bar"):
		_hud.call("update_boss_bar", cur_hp > 0.0, "BOSS: iPhone 15", cur_hp, max_hp_val)


func _on_boss_defeated(world_pos: Vector2) -> void:
	_boss = null
	_boss_defeated = true
	clear_all_combat_hazards()
	clear_enemies_except()
	if _hud != null and _hud.has_method("update_boss_bar"):
		_hud.call("update_boss_bar", false)
	if run_state != null:
		run_state.kills += 1
	_reveal_signal_tower()
	_spawn_s23_pickup(world_pos)


func _reveal_signal_tower() -> void:
	var world_node: Node = get_node_or_null("World")
	if world_node == null or _signal_tower_node != null:
		return
	_signal_tower_node = Node2D.new()
	_signal_tower_node.position = Vector2(0.0, -760.0)
	if ResourceLoader.exists(SIGNAL_TOWER_PROP_PATH):
		var t_tex := load(SIGNAL_TOWER_PROP_PATH) as Texture2D
		if t_tex != null:
			var spr := Sprite2D.new()
			spr.texture = t_tex
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			var sf: float = 210.0 / maxf(16.0, float(t_tex.get_height()))
			spr.scale = Vector2(sf, sf)
			spr.position.y = -72.0
			_signal_tower_node.add_child(spr)
	world_node.add_child(_signal_tower_node)
	NeoTitanLighting.attach_additive_glow(_signal_tower_node, Color(0.32, 0.94, 1.0, 1.0), 220.0, 0.72)


func _spawn_s23_pickup(pos: Vector2) -> void:
	if _pickup_spawned:
		return
	_pickup_spawned = true
	_pickup_node = spawn_galaxy_pickup(
		ITEM_GALAXY_S23_PATH,
		pos,
		Color(0.38, 0.96, 1.0, 1.0),
		_on_s23_pickup_collected
	)
	_play_sfx_safe("beacon_alert", 0.0)
	_objective_text = "Thu hồi mảnh Galaxy S23 & định vị tháp tín hiệu!"
	_update_mission_hud()


func _on_s23_pickup_collected() -> void:
	if _mission_ended or _pickup_collected:
		return
	_pickup_collected = true
	var pickup_pos: Vector2 = _pickup_node.global_position if (_pickup_node != null and is_instance_valid(_pickup_node)) else Vector2.ZERO
	_pickup_node = null

	show_item_acquire_showcase(
		pickup_pos,
		ITEM_GALAXY_S23_PATH,
		"GALAXY S23 — CHIẾN THẦN BÓNG ĐÊM",
		"Galaxy S23 & 200MP",
		"Quầng sáng Chiến Thần Bóng Đêm xua tan màn đêm và tăng +5% tỉ lệ chí mạng!",
		Color(0.38, 0.96, 1.0, 1.0),
		func() -> void:
			play_dialogue("dlg_s23_victory", _complete_mission_victory),
		ITEM_NIGHT_LENS_PATH if ResourceLoader.exists(ITEM_NIGHT_LENS_PATH) else "",
		"Phát hiện ngọn tháp tín hiệu dẫn vào Hang Ổ iPhone!"
	)


func _update_mission_hud() -> void:
	update_hud_beacon(_pickup_node, "Galaxy S23")
