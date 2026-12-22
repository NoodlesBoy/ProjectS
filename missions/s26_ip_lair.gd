class_name S26IpLairMission
extends MissionControllerBase

## Playable Mission S26: Hang Ổ Của iPhone — Hang Ổ IP
## - Full squad reunited: Sam + upgraded FAlly + NeoAlly (power_level=3) + GalaxyAiCompanion.
## - Twin Lair Enforcers (CityWardenBoss "a" and "b") guard the Orion Constellation Finale Gate.
## - Defeating wardens grants perm_s26_privacy_display & unlocks OrionGate -> S27!

const F_ALLY_SCENE: PackedScene = preload("res://actors/allies/f_ally.tscn")
const NEO_ALLY_SCENE: PackedScene = preload("res://actors/allies/neo_ally.tscn")
const GALAXY_AI_SCENE: PackedScene = preload("res://actors/allies/galaxy_ai_companion.tscn")
const CITY_WARDEN_BOSS_SCENE: PackedScene = preload("res://actors/bosses/city_warden_boss.tscn")
const ORION_GATE_SCENE: PackedScene = preload("res://world/orion_gate.tscn")

const LAIR_FLOOR_TILE_PATH: String = "res://assets/tiles/ip_lair_floor_tile.png"
const LAIR_WALL_TILE_PATH: String = "res://assets/tiles/ip_lair_wall_tile.png"
const ORION_ALTAR_PROP_PATH: String = "res://assets/sprites/prop_orion_altar.png"
const MONOLITH_PROP_PATH: String = "res://assets/sprites/prop_ip_monolith.png"
const ITEM_GALAXY_S26_PATH: String = "res://assets/sprites/item_galaxy_s26.png"
const ITEM_PRIVACY_CLOAK_PATH: String = "res://assets/sprites/item_s26_privacy_cloak.png"

@onready var color_overlay_rect: ColorRect = $ColorFilterLayer/ColorOverlay

var _color_shader_mat: ShaderMaterial = null
var _f_ally: FAlly = null
var _neo_ally: NeoAlly = null
var _galaxy_ai: GalaxyAiCompanion = null
var _orion_gate: OrionGate = null
var _warden_a: CityWardenBoss = null
var _warden_b: CityWardenBoss = null
var _wardens_spawned: bool = false
var _wardens_remaining: int = 0
var _pickup_spawned: bool = false
var _pickup_collected: bool = false
var _pickup_node: GalaxySPickup = null


func _get_mission_id() -> String:
	return "s26"


func _get_bgm_track_id() -> String:
	return "combat_ip_lair"


func _get_floor_tile_path() -> String:
	return LAIR_FLOOR_TILE_PATH


func _get_wall_tile_path() -> String:
	return LAIR_WALL_TILE_PATH


func _get_initial_objective_text() -> String:
	return "Xuyên thủng Hang Ổ IP cùng F, Neo và Galaxy AI"


func _should_process_spawning() -> bool:
	return not _wardens_spawned and not _pickup_spawned


func _on_mission_setup_visuals() -> void:
	_color_shader_mat = setup_amoled_color_overlay(color_overlay_rect)


func _on_mission_ready() -> void:
	if actors_root != null and sam != null:
		_f_ally = F_ALLY_SCENE.instantiate() as FAlly
		actors_root.add_child(_f_ally)
		_f_ally.global_position = sam.global_position + Vector2(-72.0, -20.0)
		_f_ally.setup(sam, _enemy_grid, run_state, true)
		_f_ally.set_upgraded(true)

		_neo_ally = NEO_ALLY_SCENE.instantiate() as NeoAlly
		actors_root.add_child(_neo_ally)
		_neo_ally.global_position = sam.global_position + Vector2(72.0, -20.0)
		_neo_ally.setup(sam, _enemy_grid, run_state, 3)

		_galaxy_ai = GALAXY_AI_SCENE.instantiate() as GalaxyAiCompanion
		actors_root.add_child(_galaxy_ai)
		_galaxy_ai.global_position = sam.global_position + Vector2(46.0, -44.0)
		_galaxy_ai.setup(sam)
		configure_galaxy_ai_companion_visual(_galaxy_ai)
		_galaxy_ai.pulse_comms(Color(0.32, 0.94, 1.0, 1.0))

	_spawn_orion_gate()
	play_dialogue("dlg_s26_ip_lair_intro")


func _spawn_orion_gate() -> void:
	var parent_node: Node = pickups_root if pickups_root != null else self
	_orion_gate = ORION_GATE_SCENE.instantiate() as OrionGate
	parent_node.add_child(_orion_gate)
	_orion_gate.global_position = Vector2(0.0, -760.0)
	_orion_gate.lock_gate()
	_orion_gate.entered.connect(_on_orion_gate_entered)


func _build_mission_landmarks() -> void:
	var altar_tex: Texture2D = load(ORION_ALTAR_PROP_PATH) as Texture2D if ResourceLoader.exists(ORION_ALTAR_PROP_PATH) else null
	var mono_tex: Texture2D = load(MONOLITH_PROP_PATH) as Texture2D if ResourceLoader.exists(MONOLITH_PROP_PATH) else null

	for p: Vector2 in [
		Vector2(-480.0, -360.0), Vector2(480.0, -360.0),
		Vector2(-480.0, 360.0), Vector2(480.0, 360.0)
	]:
		_create_landmark_obstacle(p, Vector2(88.0, 76.0), mono_tex, Color(0.24, 0.24, 0.38, 1.0), 1.25)

	for s: Vector2 in [
		Vector2(-880.0, -180.0), Vector2(-880.0, 260.0),
		Vector2(880.0, -180.0), Vector2(880.0, 260.0)
	]:
		_create_landmark_obstacle(s, Vector2(96.0, 88.0), altar_tex if altar_tex != null else mono_tex, Color(0.18, 0.24, 0.38, 1.0), 1.22)

	for bp: Vector2 in [
		Vector2(-280.0, 0.0), Vector2(280.0, 0.0),
		Vector2(0.0, 440.0), Vector2(-680.0, -520.0), Vector2(680.0, -520.0)
	]:
		_spawn_breakable_prop(bp)


func _check_victory_condition() -> void:
	if _mission_ended or mission_data == null or run_state == null:
		return
	if not _wardens_spawned and run_state.elapsed_time >= mission_data.duration_sec:
		_spawn_lair_twin_wardens()


func _spawn_lair_twin_wardens() -> void:
	if _wardens_spawned:
		return
	_wardens_spawned = true
	_wardens_remaining = 2

	_warden_a = spawn_campaign_boss(CITY_WARDEN_BOSS_SCENE, _find_safe_spawn_position(), "BOSS: Song Vệ Hang Ổ IP", "boss_neo") as CityWardenBoss
	if _warden_a != null:
		_warden_a.set_variant("a")
		_warden_a.hp_changed.connect(_on_warden_hp_changed)
		_warden_a.defeated.connect(_on_warden_defeated)

	var pos_b: Vector2 = _find_safe_spawn_position()
	if _warden_a != null and pos_b.distance_to(_warden_a.global_position) < 220.0:
		pos_b = -_warden_a.global_position
	_warden_b = CITY_WARDEN_BOSS_SCENE.instantiate() as CityWardenBoss
	if _warden_b != null:
		var parent_node: Node = enemies_root if enemies_root != null else self
		parent_node.add_child(_warden_b)
		_warden_b.global_position = pos_b
		_warden_b.setup(sam, effects_root, _arena_playable_half)
		_warden_b.set_variant("b")
		apply_campaign_boss_scaling(_warden_b)
		_warden_b.hp_changed.connect(_on_warden_hp_changed)
		_warden_b.defeated.connect(_on_warden_defeated)
	_on_warden_hp_changed(0.0, 0.0)
	_objective_text = "Tiêu diệt Song Vệ Hang Ổ để mở Cổng Tinh Tú Orion!"


func _on_warden_hp_changed(_cur: float, _max: float) -> void:
	var cur_sum: float = 0.0
	var max_sum: float = 0.0
	for w: CityWardenBoss in [_warden_a, _warden_b]:
		if w != null and is_instance_valid(w):
			max_sum += w.max_hp
			if w.is_alive():
				cur_sum += w.hp
	if _hud != null and _hud.has_method("update_boss_bar"):
		_hud.call("update_boss_bar", cur_sum > 0.0, "BOSS: Song Vệ Hang Ổ IP", cur_sum, maxf(1.0, max_sum))


func _on_warden_defeated(world_pos: Vector2) -> void:
	_wardens_remaining = maxi(0, _wardens_remaining - 1)
	if run_state != null:
		run_state.kills += 1
	_on_warden_hp_changed(0.0, 0.0)
	if _wardens_remaining <= 0:
		_warden_a = null
		_warden_b = null
		clear_all_combat_hazards()
		clear_enemies_except()
		if _hud != null and _hud.has_method("update_boss_bar"):
			_hud.call("update_boss_bar", false)
		_spawn_s26_pickup(world_pos)


func _spawn_s26_pickup(pos: Vector2) -> void:
	if _pickup_spawned:
		return
	_pickup_spawned = true
	_pickup_node = spawn_galaxy_pickup(
		ITEM_GALAXY_S26_PATH,
		pos,
		Color(0.58, 0.88, 1.0, 1.0),
		_on_s26_pickup_collected
	)
	_play_sfx_safe("beacon_alert", 0.0)
	_objective_text = "Thu hồi Galaxy S26 (Privacy Display)!"
	_update_mission_hud()


func _on_s26_pickup_collected() -> void:
	if _mission_ended or _pickup_collected:
		return
	_pickup_collected = true
	var pickup_pos: Vector2 = _pickup_node.global_position if (_pickup_node != null and is_instance_valid(_pickup_node)) else Vector2.ZERO
	_pickup_node = null

	var cp: Node = _get_campaign_progress()
	if cp != null and cp.has_method("claim_permanent_upgrade"):
		var newly: bool = bool(cp.call("claim_permanent_upgrade", "perm_s26_privacy_display", "s26_privacy_display"))
		if newly:
			_newly_unlocked_perm_id = "perm_s26_privacy_display"
	refresh_player_loadout()

	show_item_acquire_showcase(
		pickup_pos,
		ITEM_GALAXY_S26_PATH,
		"GALAXY S26 — PRIVACY DISPLAY",
		"Bộ Đệm Pha Ngắn Vĩnh Cửu",
		"+0.45 giây bất tử sau khi trúng đòn, tránh bị sốc sát thương liên tiếp!",
		Color(0.58, 0.88, 1.0, 1.0),
		func() -> void:
			if _orion_gate != null and is_instance_valid(_orion_gate):
				_orion_gate.unlock_gate()
			_objective_text = "Bước qua Cổng Chòm Sao Orion tiến vào LIVEEVENT UNPACKED!"
			_update_mission_hud()
			play_dialogue("dlg_s26_orion_gate"),
		ITEM_PRIVACY_CLOAK_PATH if ResourceLoader.exists(ITEM_PRIVACY_CLOAK_PATH) else "",
		"Cổng Chòm Sao Orion đã mở!"
	)


func _on_orion_gate_entered() -> void:
	if _mission_ended or not _pickup_collected:
		return
	_complete_mission_victory()


func _update_mission_hud() -> void:
	if _orion_gate != null and is_instance_valid(_orion_gate) and _orion_gate.is_open:
		update_hud_beacon(_orion_gate, "Cổng Orion")
	else:
		update_hud_beacon(_pickup_node, "Galaxy S26")
