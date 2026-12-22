class_name S21BitexcoTunnelMission
extends MissionControllerBase

## Playable Mission S21: Thành Phố Về Đêm — Đường Hầm Tối Bitexco
## - Dark tunnel corridor heading east toward Bitexco skyline glow.
## - NeoAlly & FAlly start alongside Sam.
## - Mid-stage massive ambush triggers NeoAlly.trigger_sacrifice_sequence()
##   (dlg_s21_ambush_sacrifice, grants weapon_s_pen mid-fight, sets neo_memory_chip_held & kcc_vanished).
## - Sam & FAlly clear remaining wave with S-Pen -> perm_s21_s_pen.

const NEO_ALLY_SCENE: PackedScene = preload("res://actors/allies/neo_ally.tscn")
const F_ALLY_SCENE: PackedScene = preload("res://actors/allies/f_ally.tscn")

const TUNNEL_FLOOR_TILE_PATH: String = "res://assets/tiles/tunnel_floor_tile.png"
const TUNNEL_WALL_TILE_PATH: String = "res://assets/tiles/tunnel_wall_tile.png"
const NIGHT_DARKNESS_SHADER_PATH: String = "res://shaders/night_darkness.gdshader"
const BARRICADE_PROP_PATH: String = "res://assets/sprites/prop_tunnel_barrier.png"
const S_PEN_SLASH_PATH: String = "res://assets/sprites/s_pen_slash.png"
const ITEM_GALAXY_S21_PATH: String = "res://assets/sprites/item_galaxy_s21.png"
const ITEM_S_PEN_RELIC_PATH: String = "res://assets/sprites/item_s_pen_relic.png"

@onready var color_overlay_rect: ColorRect = $ColorFilterLayer/ColorOverlay

var _color_shader_mat: ShaderMaterial = null
var _darkness_rect: ColorRect = null
var _darkness_mat: ShaderMaterial = null
var _neo_ally: NeoAlly = null
var _f_ally: FAlly = null
var _ambush_triggered: bool = false
var _ambush_resolved: bool = false
var _pickup_spawned: bool = false
var _pickup_collected: bool = false
var _pickup_node: GalaxySPickup = null


func _get_mission_id() -> String:
	return "s21"


func _get_bgm_track_id() -> String:
	return "combat_night_city"


func _get_floor_tile_path() -> String:
	return TUNNEL_FLOOR_TILE_PATH


func _get_wall_tile_path() -> String:
	return TUNNEL_WALL_TILE_PATH


func _get_initial_objective_text() -> String:
	return "Xuyên qua Đường Hầm Tối hướng về ánh đèn tháp Bitexco"


func _should_process_spawning() -> bool:
	return not _pickup_spawned


func _on_mission_setup_visuals() -> void:
	_color_shader_mat = setup_amoled_color_overlay(color_overlay_rect)
	_setup_tunnel_darkness()


func _setup_tunnel_darkness() -> void:
	var cfl: Node = get_node_or_null("ColorFilterLayer")
	if cfl == null or not ResourceLoader.exists(NIGHT_DARKNESS_SHADER_PATH):
		return
	var sh := load(NIGHT_DARKNESS_SHADER_PATH) as Shader
	if sh == null:
		return
	_darkness_mat = ShaderMaterial.new()
	_darkness_mat.shader = sh
	_darkness_mat.set_shader_parameter("light_radius", 0.28)
	_darkness_mat.set_shader_parameter("softness", 0.18)
	_darkness_mat.set_shader_parameter("darkness_alpha", 0.62)
	_darkness_rect = ColorRect.new()
	_darkness_rect.name = "TunnelDarknessOverlay"
	_darkness_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_darkness_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_darkness_rect.material = _darkness_mat
	cfl.add_child(_darkness_rect)


func _on_mission_ready() -> void:
	if actors_root != null and sam != null:
		_neo_ally = NEO_ALLY_SCENE.instantiate() as NeoAlly
		actors_root.add_child(_neo_ally)
		_neo_ally.global_position = sam.global_position + Vector2(68.0, -22.0)
		_neo_ally.setup(sam, _enemy_grid, run_state, 2)
		_neo_ally.sacrifice_triggered.connect(_on_neo_sacrifice_signal)

		_f_ally = F_ALLY_SCENE.instantiate() as FAlly
		actors_root.add_child(_f_ally)
		_f_ally.global_position = sam.global_position + Vector2(-68.0, -22.0)
		_f_ally.setup(sam, _enemy_grid, run_state, false)

	play_dialogue("dlg_s21_tunnel_intro")


func _build_mission_landmarks() -> void:
	var bar_tex: Texture2D = load(BARRICADE_PROP_PATH) as Texture2D if ResourceLoader.exists(BARRICADE_PROP_PATH) else null
	for p: Vector2 in [
		Vector2(-780.0, -240.0), Vector2(-780.0, 240.0),
		Vector2(-240.0, -320.0), Vector2(-240.0, 320.0),
		Vector2(360.0, -240.0), Vector2(360.0, 240.0),
		Vector2(920.0, -300.0), Vector2(920.0, 300.0)
	]:
		_create_landmark_obstacle(p, Vector2(120.0, 62.0), bar_tex, Color(0.24, 0.28, 0.34, 1.0), 1.12)

	# Glowing Bitexco exit skyline beacon in the east
	var world_node: Node = get_node_or_null("World")
	if world_node != null:
		var glow_marker := Node2D.new()
		glow_marker.position = Vector2(1420.0, 0.0)
		world_node.add_child(glow_marker)
		NeoTitanLighting.attach_additive_glow(glow_marker, Color(0.28, 0.88, 1.0, 1.0), 260.0, 0.45)

	for bp: Vector2 in [
		Vector2(-480.0, 0.0), Vector2(120.0, 0.0), Vector2(680.0, 0.0),
		Vector2(1180.0, -220.0), Vector2(1180.0, 220.0)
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
		var east_t: float = clampf((sam.global_position.x + 1200.0) / 2400.0, 0.0, 1.0)
		_darkness_mat.set_shader_parameter("darkness_alpha", lerpf(0.68, 0.32, east_t))


func _check_victory_condition() -> void:
	if _mission_ended or mission_data == null or run_state == null:
		return
	if not _ambush_triggered and run_state.elapsed_time >= mission_data.antenna_spawn_time:
		_trigger_tunnel_ambush_and_sacrifice()
	if not _pickup_spawned and _ambush_resolved and run_state.elapsed_time >= mission_data.duration_sec:
		_spawn_s21_pickup()


func _trigger_tunnel_ambush_and_sacrifice() -> void:
	if _ambush_triggered:
		return
	_ambush_triggered = true

	var mech_data: EnemyData = CampaignCatalog.get_enemy("enemy_riot_mech")
	var amb_data: EnemyData = CampaignCatalog.get_enemy("enemy_tunnel_ambusher")
	for i: int in range(6):
		var d: EnemyData = mech_data if (i < 2 and mech_data != null) else amb_data
		if d != null:
			var e: EnemyBase = spawn_pooled_enemy(d, _find_safe_spawn_position())
			if e != null and i < 2:
				e.set_elite(true)

	if _neo_ally != null and is_instance_valid(_neo_ally):
		_neo_ally.trigger_sacrifice_sequence()
	else:
		_on_neo_sacrifice_signal()


func _on_neo_sacrifice_signal() -> void:
	if effects_root != null and ResourceLoader.exists(S_PEN_SLASH_PATH):
		var slash_tex := load(S_PEN_SLASH_PATH) as Texture2D
		if slash_tex != null:
			var fx := Sprite2D.new()
			fx.texture = slash_tex
			fx.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			fx.global_position = _neo_ally.global_position if (_neo_ally != null and is_instance_valid(_neo_ally)) else (sam.global_position if sam != null else Vector2.ZERO)
			fx.scale = Vector2(0.45, 0.45)
			effects_root.add_child(fx)
			var tw := create_tween()
			tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			tw.set_parallel(true)
			tw.tween_property(fx, "scale", Vector2(0.85, 0.85), 0.45)
			tw.tween_property(fx, "modulate:a", 0.0, 0.48)
			tw.chain().tween_callback(fx.queue_free)
	var cp: Node = _get_campaign_progress()
	if cp != null:
		if cp.has_method("set_story_flag"):
			cp.call("set_story_flag", "neo_memory_chip_held", true)
			cp.call("set_story_flag", "kcc_vanished", true)
		if cp.has_method("claim_permanent_upgrade"):
			var newly: bool = bool(cp.call("claim_permanent_upgrade", "perm_s21_s_pen", "s21_s_pen"))
			if newly:
				_newly_unlocked_perm_id = "perm_s21_s_pen"
	if run_state != null:
		run_state.set_run_story_flag("neo_memory_chip_held", true)
		run_state.set_run_story_flag("kcc_vanished", true)
	refresh_player_loadout()
	_objective_text = "Tiếp nhận Súng S-Pen của Neo — Quét sạch quân phục kích!"

	play_dialogue("dlg_s21_ambush_sacrifice", _on_sacrifice_dialogue_done)


func _on_sacrifice_dialogue_done() -> void:
	_ambush_resolved = true
	if _neo_ally != null and is_instance_valid(_neo_ally):
		_neo_ally.queue_free()
		_neo_ally = null
	refresh_player_loadout()


func _spawn_s21_pickup() -> void:
	if _pickup_spawned:
		return
	_pickup_spawned = true
	clear_all_combat_hazards()
	clear_enemies_except()
	var desired: Vector2 = sam.global_position + Vector2(180.0, 0.0) if sam != null else Vector2(240.0, 0.0)
	var pos: Vector2 = find_safe_pickup_position(desired)
	_pickup_node = spawn_galaxy_pickup(
		ITEM_GALAXY_S21_PATH,
		pos,
		Color(0.28, 0.94, 1.0, 1.0),
		_on_s21_pickup_collected,
		ITEM_S_PEN_RELIC_PATH
	)
	_play_sfx_safe("beacon_alert", 0.0)
	_objective_text = "Thu hồi Di vật của Neo & mảnh Galaxy S21!"
	_update_mission_hud()


func _on_s21_pickup_collected() -> void:
	if _mission_ended or _pickup_collected:
		return
	_pickup_collected = true
	var pickup_pos: Vector2 = _pickup_node.global_position if (_pickup_node != null and is_instance_valid(_pickup_node)) else Vector2.ZERO
	_pickup_node = null

	show_item_acquire_showcase(
		pickup_pos,
		ITEM_GALAXY_S21_PATH if ResourceLoader.exists(ITEM_GALAXY_S21_PATH) else ITEM_S_PEN_RELIC_PATH,
		"GALAXY S21 — DI VẬT CỦA NEO",
		"Súng S-Pen & Mảnh S21",
		"Súng S-Pen xuyên phá (+1.5 giáp) và Chip Ký Ức của Neo đã đồng bộ với Sam!",
		Color(0.28, 0.94, 1.0, 1.0),
		func() -> void:
			play_dialogue("dlg_s21_victory", _complete_mission_victory),
		ITEM_S_PEN_RELIC_PATH if ResourceLoader.exists(ITEM_S_PEN_RELIC_PATH) else "",
		"Hãy sống tiếp và tìm sự thật, Sam..."
	)


func _update_mission_hud() -> void:
	update_hud_beacon(_pickup_node, "Di vật Neo / S21")
