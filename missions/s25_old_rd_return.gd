class_name S25OldRdReturnMission
extends MissionControllerBase

## Playable Mission S25: Hang Ổ Của iPhone — Quay Lại Phòng Nghiên Cứu Cũ
## - On first clear (not is_mission_completed("s25")), Sam starts injured (65% HP); on replay 100% HP.
## - Upgraded FAlly + GalaxyAiCompanion support Sam.
## - Non-lethal dual-boss battle vs Red-Eyed Neo (NeoS25Boss) + Enraged KCD (KcdEnragedBoss).
## - At <= 60% combined boss HP (on BOTH first run & replays), drops NeoMemoryChip.
## - Collecting chip halts fight cleanly (pacify_and_restore(), NEVER queue_free()),
##   plays dlg_s25_chip_restore_reunion, sets squad_reunited=true, claims perm_s25_titanium_shield.

const F_ALLY_SCENE: PackedScene = preload("res://actors/allies/f_ally.tscn")
const GALAXY_AI_SCENE: PackedScene = preload("res://actors/allies/galaxy_ai_companion.tscn")
const NEO_S25_BOSS_SCENE: PackedScene = preload("res://actors/bosses/neo_s25_boss.tscn")
const KCD_ENRAGED_BOSS_SCENE: PackedScene = preload("res://actors/bosses/kcd_enraged_boss.tscn")
const NEO_CHIP_SCENE: PackedScene = preload("res://world/neo_memory_chip.tscn")

const RD_FLOOR_TILE_PATH: String = "res://assets/tiles/rd_floor_tile.png"
const RD_WALL_TILE_PATH: String = "res://assets/tiles/rd_wall_tile.png"
const PILLAR_PROP_PATH: String = "res://assets/sprites/rd_pillar_prop.png"
const CRYO_POD_PROP_PATH: String = "res://assets/sprites/prop_broken_cryo_pod.png"
const CONSOLE_PROP_PATH: String = "res://assets/sprites/rd_console_prop.png"
const ITEM_GALAXY_S25_PATH: String = "res://assets/sprites/item_galaxy_s25.png"
const ITEM_TITANIUM_SHIELD_PATH: String = "res://assets/sprites/item_s25_titanium_shield.png"

@onready var color_overlay_rect: ColorRect = $ColorFilterLayer/ColorOverlay

var _color_shader_mat: ShaderMaterial = null
var _f_ally: FAlly = null
var _galaxy_ai: GalaxyAiCompanion = null
var _neo_boss: NeoS25Boss = null
var _kcd_boss: KcdEnragedBoss = null
var _bosses_spawned: bool = false
var _chip_spawned: bool = false
var _chip_collected: bool = false
var _chip_node: NeoMemoryChip = null


func _get_mission_id() -> String:
	return "s25"


func _get_bgm_track_id() -> String:
	return "combat_ip_lair"


func _get_floor_tile_path() -> String:
	return RD_FLOOR_TILE_PATH


func _get_wall_tile_path() -> String:
	return RD_WALL_TILE_PATH


func _get_initial_objective_text() -> String:
	return "Điều tra tín hiệu bất thường tại Phòng Nghiên Cứu Cũ"


func _should_process_spawning() -> bool:
	return not _bosses_spawned and not _chip_collected


func _on_mission_setup_visuals() -> void:
	_color_shader_mat = setup_amoled_color_overlay(color_overlay_rect)


func _on_mission_ready() -> void:
	var cp: Node = _get_campaign_progress()
	var is_first_clear: bool = cp == null or not cp.has_method("is_mission_completed") or not bool(cp.call("is_mission_completed", "s25"))
	if is_first_clear and run_state != null:
		run_state.hp = maxf(1.0, run_state.max_hp * 0.65)
		if sam != null and sam.has_method("_update_health_bar"):
			sam.call("_update_health_bar")
		_hud_force_dirty = true
		_update_hud()

	if actors_root != null and sam != null:
		_f_ally = F_ALLY_SCENE.instantiate() as FAlly
		actors_root.add_child(_f_ally)
		_f_ally.global_position = sam.global_position + Vector2(-72.0, -20.0)
		_f_ally.setup(sam, _enemy_grid, run_state, true)
		_f_ally.set_upgraded(true)

		_galaxy_ai = GALAXY_AI_SCENE.instantiate() as GalaxyAiCompanion
		actors_root.add_child(_galaxy_ai)
		_galaxy_ai.global_position = sam.global_position + Vector2(46.0, -44.0)
		_galaxy_ai.setup(sam)
		configure_galaxy_ai_companion_visual(_galaxy_ai)
		_galaxy_ai.pulse_comms(Color(1.0, 0.84, 0.34, 1.0))

	play_dialogue("dlg_s25_old_rd_intro")


func _build_mission_landmarks() -> void:
	var pil_tex: Texture2D = load(PILLAR_PROP_PATH) as Texture2D if ResourceLoader.exists(PILLAR_PROP_PATH) else null
	var cryo_tex: Texture2D = load(CRYO_POD_PROP_PATH) as Texture2D if ResourceLoader.exists(CRYO_POD_PROP_PATH) else null
	var con_tex: Texture2D = load(CONSOLE_PROP_PATH) as Texture2D if ResourceLoader.exists(CONSOLE_PROP_PATH) else null

	for p: Vector2 in [
		Vector2(-460.0, -340.0), Vector2(460.0, -340.0),
		Vector2(-460.0, 340.0), Vector2(460.0, 340.0)
	]:
		_create_landmark_obstacle(p, Vector2(84.0, 74.0), cryo_tex if cryo_tex != null else pil_tex, Color(0.22, 0.30, 0.42, 1.0), 1.18)

	for c: Vector2 in [
		Vector2(-820.0, 0.0), Vector2(820.0, 0.0),
		Vector2(0.0, -600.0), Vector2(0.0, 600.0)
	]:
		_create_landmark_obstacle(c, Vector2(114.0, 66.0), con_tex, Color(0.18, 0.36, 0.50, 1.0), 1.12)

	for bp: Vector2 in [
		Vector2(-260.0, -200.0), Vector2(260.0, 200.0),
		Vector2(-640.0, 240.0), Vector2(640.0, -240.0)
	]:
		_spawn_breakable_prop(bp)


func _on_mission_physics_process(_delta: float) -> void:
	if _bosses_spawned and not _chip_spawned:
		_check_combined_boss_hp_threshold()


func _check_victory_condition() -> void:
	if _mission_ended or mission_data == null or run_state == null:
		return
	if not _bosses_spawned and run_state.elapsed_time >= mission_data.duration_sec:
		_spawn_neo_kcd_dual_boss()


func _spawn_neo_kcd_dual_boss() -> void:
	if _bosses_spawned:
		return
	_bosses_spawned = true

	var neo_pos: Vector2 = Vector2(-240.0, -320.0)
	var kcd_pos: Vector2 = Vector2(240.0, -320.0)
	if sam != null and sam.global_position.y < -160.0:
		neo_pos.y = 320.0
		kcd_pos.y = 320.0

	_neo_boss = spawn_campaign_boss(NEO_S25_BOSS_SCENE, neo_pos, "NEO (Mắt Đỏ) & KCD (Cuồng Nộ)", "boss_neo") as NeoS25Boss
	if _neo_boss != null:
		_neo_boss.hp_changed.connect(_on_dual_boss_hp_changed)
		_neo_boss.pacification_threshold_reached.connect(_check_combined_boss_hp_threshold)

	_kcd_boss = KCD_ENRAGED_BOSS_SCENE.instantiate() as KcdEnragedBoss
	if _kcd_boss != null:
		var parent_node: Node = enemies_root if enemies_root != null else self
		parent_node.add_child(_kcd_boss)
		_kcd_boss.global_position = kcd_pos
		_kcd_boss.setup(sam, effects_root, _arena_playable_half)
		apply_campaign_boss_scaling(_kcd_boss)
		_kcd_boss.hp_changed.connect(_on_dual_boss_hp_changed)
		_kcd_boss.pacification_threshold_reached.connect(_check_combined_boss_hp_threshold)

	_on_dual_boss_hp_changed(0.0, 0.0)
	_objective_text = "Làm suy yếu Neo & KCD (<=60% HP) — Tuyệt đối không hạ sát!"
	play_dialogue("dlg_s25_neo_kcd_confront")


func _on_dual_boss_hp_changed(_cur: float, _max: float) -> void:
	var cur_sum: float = 0.0
	var max_sum: float = 0.0
	if _neo_boss != null and is_instance_valid(_neo_boss):
		cur_sum += _neo_boss.hp
		max_sum += _neo_boss.max_hp
	if _kcd_boss != null and is_instance_valid(_kcd_boss):
		cur_sum += _kcd_boss.hp
		max_sum += _kcd_boss.max_hp
	if _hud != null and _hud.has_method("update_boss_bar") and not _chip_collected:
		_hud.call("update_boss_bar", max_sum > 0.0, "NEO (Mắt Đỏ) & KCD (Cuồng Nộ)", cur_sum, maxf(1.0, max_sum))


func _check_combined_boss_hp_threshold() -> void:
	if _chip_spawned or _chip_collected or not _bosses_spawned:
		return
	var cur_sum: float = 0.0
	var max_sum: float = 0.0
	if _neo_boss != null and is_instance_valid(_neo_boss):
		cur_sum += _neo_boss.hp
		max_sum += _neo_boss.max_hp
	if _kcd_boss != null and is_instance_valid(_kcd_boss):
		cur_sum += _kcd_boss.hp
		max_sum += _kcd_boss.max_hp
	if max_sum > 0.0 and cur_sum <= max_sum * 0.60:
		_spawn_neo_memory_chip()


func _spawn_neo_memory_chip() -> void:
	if _chip_spawned:
		return
	_chip_spawned = true
	var parent_node: Node = pickups_root if pickups_root != null else self
	_chip_node = NEO_CHIP_SCENE.instantiate() as NeoMemoryChip
	parent_node.add_child(_chip_node)
	var desired: Vector2 = sam.global_position + Vector2(120.0, -40.0) if sam != null else Vector2(0.0, 0.0)
	var drop_pos: Vector2 = find_safe_pickup_position(desired)
	_chip_node.global_position = drop_pos
	_chip_node.collected.connect(_on_neo_chip_collected)
	_play_sfx_safe("beacon_alert", 0.0)
	_objective_text = "Nhặt Chip Ký Ức của Neo để khôi phục cả đội!"
	_update_mission_hud()


func _on_neo_chip_collected() -> void:
	if _mission_ended or _chip_collected:
		return
	_chip_collected = true
	var chip_pos: Vector2 = _chip_node.global_position if (_chip_node != null and is_instance_valid(_chip_node)) else Vector2.ZERO
	_chip_node = null

	clear_all_combat_hazards()
	var keep: Array = []
	if _neo_boss != null and is_instance_valid(_neo_boss):
		keep.append(_neo_boss)
	if _kcd_boss != null and is_instance_valid(_kcd_boss):
		keep.append(_kcd_boss)
	clear_enemies_except(keep)

	# Pacify and restore BOTH Neo and KCD (NEVER queue_free() them!)
	if _neo_boss != null and is_instance_valid(_neo_boss):
		_neo_boss.pacify_and_restore()
	if _kcd_boss != null and is_instance_valid(_kcd_boss):
		_kcd_boss.pacify_and_restore()
	if _hud != null and _hud.has_method("update_boss_bar"):
		_hud.call("update_boss_bar", false)

	var cp: Node = _get_campaign_progress()
	if cp != null:
		if cp.has_method("set_story_flag"):
			cp.call("set_story_flag", "squad_reunited", true)
		if cp.has_method("claim_permanent_upgrade"):
			var newly: bool = bool(cp.call("claim_permanent_upgrade", "perm_s25_titanium_shield", "s25_titanium_shield"))
			if newly:
				_newly_unlocked_perm_id = "perm_s25_titanium_shield"
	if run_state != null:
		run_state.set_run_story_flag("squad_reunited", true)
	refresh_player_loadout()
	_objective_text = "Cả đội Chronicles of S đã hội ngộ!"

	play_dialogue("dlg_s25_chip_restore_reunion", func() -> void:
		show_item_acquire_showcase(
			chip_pos,
			ITEM_GALAXY_S25_PATH,
			"GALAXY S25 — KHUNG VIỀN TITANIUM",
			"Khiên Kim Loại Titanium",
			"+3.0 giáp, +40 HP tối đa và giảm 50% sát thương đòn Boss mỗi 5 giây!",
			Color(1.0, 0.86, 0.34, 1.0),
			_complete_mission_victory,
			ITEM_TITANIUM_SHIELD_PATH if ResourceLoader.exists(ITEM_TITANIUM_SHIELD_PATH) else "",
			"Toàn đội đã khôi phục ký ức!"
		)
	)


func _update_mission_hud() -> void:
	update_hud_beacon(_chip_node, "Chip Ký Ức Neo")
