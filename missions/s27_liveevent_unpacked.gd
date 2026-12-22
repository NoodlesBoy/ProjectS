class_name S27LiveeventUnpackedMission
extends MissionControllerBase

## Playable Mission S27: Phòng Boss — LIVEEVENT UNPACKED (Grand Finale)
## - Full squad: LV3 Sam + Upgraded FAlly + NeoAlly (power_level=3) + GalaxyAiCompanion.
## - Multi-phase Final Boss: iPhone Duo / iPhone 18 Pro Max (Iphone18ProMaxBoss).
## - Victory claims perm_s27_liveevent_unpacked, sets story_flags["s27_epoch_unlocked"]=true,
##   plays dlg_s27_finale_victory, and completes the 18-stage campaign!

const F_ALLY_SCENE: PackedScene = preload("res://actors/allies/f_ally.tscn")
const NEO_ALLY_SCENE: PackedScene = preload("res://actors/allies/neo_ally.tscn")
const GALAXY_AI_SCENE: PackedScene = preload("res://actors/allies/galaxy_ai_companion.tscn")
const IPHONE_18_BOSS_SCENE: PackedScene = preload("res://actors/bosses/iphone_18_pro_max_boss.tscn")

const UNPACKED_FLOOR_TILE_PATH: String = "res://assets/tiles/unpacked_floor_tile.png"
const UNPACKED_WALL_TILE_PATH: String = "res://assets/tiles/unpacked_wall_tile.png"
const PILLAR_PROP_PATH: String = "res://assets/sprites/prop_unpacked_pillar.png"
const ITEM_GALAXY_S27_PATH: String = "res://assets/sprites/item_galaxy_s27.png"
const ITEM_UNPACKED_CORE_PATH: String = "res://assets/sprites/item_s27_unpacked_core.png"

@onready var color_overlay_rect: ColorRect = $ColorFilterLayer/ColorOverlay

var _color_shader_mat: ShaderMaterial = null
var _f_ally: FAlly = null
var _neo_ally: NeoAlly = null
var _galaxy_ai: GalaxyAiCompanion = null
var _boss: Iphone18ProMaxBoss = null
var _boss_spawned: bool = false
var _boss_defeated: bool = false
var _pickup_spawned: bool = false
var _pickup_collected: bool = false
var _pickup_node: GalaxySPickup = null


func _get_mission_id() -> String:
	return "s27"


func _get_bgm_track_id() -> String:
	return "boss_finale"


func _get_floor_tile_path() -> String:
	return UNPACKED_FLOOR_TILE_PATH


func _get_wall_tile_path() -> String:
	return UNPACKED_WALL_TILE_PATH


func _get_initial_objective_text() -> String:
	return "Sân khấu LIVEEVENT UNPACKED — Chuẩn bị cho trận chiến cuối cùng!"


func _should_process_spawning() -> bool:
	return not _boss_spawned and not _boss_defeated


func _on_mission_setup_visuals() -> void:
	_color_shader_mat = setup_amoled_color_overlay(color_overlay_rect)


func _on_mission_ready() -> void:
	if actors_root != null and sam != null:
		_f_ally = F_ALLY_SCENE.instantiate() as FAlly
		actors_root.add_child(_f_ally)
		_f_ally.global_position = sam.global_position + Vector2(-74.0, -20.0)
		_f_ally.setup(sam, _enemy_grid, run_state, true)
		_f_ally.set_upgraded(true)

		_neo_ally = NEO_ALLY_SCENE.instantiate() as NeoAlly
		actors_root.add_child(_neo_ally)
		_neo_ally.global_position = sam.global_position + Vector2(74.0, -20.0)
		_neo_ally.setup(sam, _enemy_grid, run_state, 3)

		_galaxy_ai = GALAXY_AI_SCENE.instantiate() as GalaxyAiCompanion
		actors_root.add_child(_galaxy_ai)
		_galaxy_ai.global_position = sam.global_position + Vector2(46.0, -44.0)
		_galaxy_ai.setup(sam)
		configure_galaxy_ai_companion_visual(_galaxy_ai)
		_galaxy_ai.pulse_comms(Color(1.0, 0.86, 0.34, 1.0))

	play_dialogue("dlg_s27_unpacked_intro")


func _build_mission_landmarks() -> void:
	var pil_tex: Texture2D = load(PILLAR_PROP_PATH) as Texture2D if ResourceLoader.exists(PILLAR_PROP_PATH) else null
	for p: Vector2 in [
		Vector2(-520.0, -380.0), Vector2(520.0, -380.0),
		Vector2(-520.0, 380.0), Vector2(520.0, 380.0)
	]:
		_create_landmark_obstacle(p, Vector2(88.0, 76.0), pil_tex, Color(0.22, 0.28, 0.48, 1.0), 1.18)

	var world_node: Node = get_node_or_null("World")
	if world_node != null:
		var stage_glow := Node2D.new()
		stage_glow.position = Vector2(0.0, -540.0)
		world_node.add_child(stage_glow)
		NeoTitanLighting.attach_additive_glow(stage_glow, Color(0.28, 0.88, 1.0, 1.0), 280.0, 0.55)

	for bp: Vector2 in [
		Vector2(-320.0, 0.0), Vector2(320.0, 0.0),
		Vector2(0.0, -420.0), Vector2(0.0, 420.0)
	]:
		_spawn_breakable_prop(bp)


func _check_victory_condition() -> void:
	if _mission_ended or mission_data == null or run_state == null:
		return
	if not _boss_spawned and run_state.elapsed_time >= mission_data.duration_sec:
		_spawn_final_boss()


func _spawn_final_boss() -> void:
	if _boss_spawned:
		return
	_boss_spawned = true
	_boss = spawn_campaign_boss(
		IPHONE_18_BOSS_SCENE,
		_find_safe_spawn_position(),
		"TRÙM CUỐI: iPhone Duo / iPhone 18 Pro Max",
		"boss_finale"
	) as Iphone18ProMaxBoss
	if _boss != null:
		_boss.hp_changed.connect(_on_boss_hp_changed)
		_boss.phase_changed.connect(_on_boss_phase_changed)
		_boss.defeated.connect(_on_boss_defeated)
	_objective_text = "Đánh bại iPhone Duo / iPhone 18 Pro Max!"
	play_dialogue("dlg_s27_unpacked_boss")


func _on_boss_hp_changed(cur_hp: float, max_hp_val: float) -> void:
	if _hud != null and _hud.has_method("update_boss_bar"):
		_hud.call("update_boss_bar", cur_hp > 0.0, "TRÙM CUỐI: iPhone Duo / iPhone 18 Pro Max", cur_hp, max_hp_val)


func _on_boss_phase_changed(new_phase: int) -> void:
	if _galaxy_ai != null and is_instance_valid(_galaxy_ai):
		_galaxy_ai.pulse_comms(Color(1.0, 0.34, 0.48, 1.0))
	_objective_text = _tr_l10n("TRÙM CUỐI GIAI ĐOẠN %d — Kết hợp Khiên Titanium & Bộ Đệm Pha Ngắn!") % new_phase


func _on_boss_defeated(world_pos: Vector2) -> void:
	_boss = null
	_boss_defeated = true
	clear_all_combat_hazards()
	clear_enemies_except()
	if _hud != null and _hud.has_method("update_boss_bar"):
		_hud.call("update_boss_bar", false)
	if run_state != null:
		run_state.kills += 1
	_spawn_s27_pickup(world_pos)


func _spawn_s27_pickup(pos: Vector2) -> void:
	if _pickup_spawned:
		return
	_pickup_spawned = true
	_pickup_node = spawn_galaxy_pickup(
		ITEM_GALAXY_S27_PATH,
		pos,
		Color(1.0, 0.88, 0.34, 1.0),
		_on_s27_pickup_collected,
		ITEM_UNPACKED_CORE_PATH
	)
	_play_sfx_safe("beacon_alert", 0.0)
	_objective_text = "Chạm vào Kỷ Nguyên Galaxy Mới (S27)!"
	_update_mission_hud()


func _on_s27_pickup_collected() -> void:
	if _mission_ended or _pickup_collected:
		return
	_pickup_collected = true
	var pickup_pos: Vector2 = _pickup_node.global_position if (_pickup_node != null and is_instance_valid(_pickup_node)) else Vector2.ZERO
	_pickup_node = null

	var cp: Node = _get_campaign_progress()
	if cp != null:
		if cp.has_method("set_story_flag"):
			cp.call("set_story_flag", "s27_epoch_unlocked", true)
		if cp.has_method("claim_permanent_upgrade"):
			var newly: bool = bool(cp.call("claim_permanent_upgrade", "perm_s27_liveevent_unpacked", "s27_liveevent_unpacked"))
			if newly:
				_newly_unlocked_perm_id = "perm_s27_liveevent_unpacked"
	if run_state != null:
		run_state.set_run_story_flag("s27_epoch_unlocked", true)
	refresh_player_loadout()

	show_item_acquire_showcase(
		pickup_pos,
		ITEM_GALAXY_S27_PATH if ResourceLoader.exists(ITEM_GALAXY_S27_PATH) else ITEM_UNPACKED_CORE_PATH,
		"S27 — LIVEEVENT UNPACKED",
		"Kỷ Nguyên Galaxy Mới",
		"Mở khóa Kỷ Nguyên Galaxy Mới: +20% sát thương toàn diện & +50 HP tối đa vĩnh viễn!",
		Color(1.0, 0.88, 0.34, 1.0),
		func() -> void:
			play_dialogue("dlg_s27_finale_victory", _complete_mission_victory),
		ITEM_UNPACKED_CORE_PATH if ResourceLoader.exists(ITEM_UNPACKED_CORE_PATH) else "",
		"Kỷ Nguyên Galaxy Mới đã khai mở!"
	)


func _update_mission_hud() -> void:
	update_hud_beacon(_pickup_node, "Galaxy S27")
