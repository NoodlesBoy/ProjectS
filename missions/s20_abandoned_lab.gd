class_name S20AbandonedLabMission
extends MissionControllerBase

## Playable Mission S20: Chợ Điện Tử — Phòng Nghiên Cứu Bỏ Hoang
## - Leveled NeoAlly (power_level=2) + FAlly fight alongside Sam.
## - S20LockedChest: pre-S22 shows dlg_s20_chest_locked; post-S22 opens ChestOpenModal
##   (+150 gold, full heal, +10% run damage, story_flags["s20_hidden_chest_opened"]=true).
## - Boss iPhone SE 2020 -> Galaxy S20 -> perm_s20_120hz (+15% atk spd).

const NEO_ALLY_SCENE: PackedScene = preload("res://actors/allies/neo_ally.tscn")
const F_ALLY_SCENE: PackedScene = preload("res://actors/allies/f_ally.tscn")
const S20_CHEST_SCENE: PackedScene = preload("res://world/s20_locked_chest.tscn")
const IPHONE_SE_BOSS_SCENE: PackedScene = preload("res://actors/bosses/iphone_se_2020_boss.tscn")

const LAB_FLOOR_TILE_PATH: String = "res://assets/tiles/abandoned_lab_floor_tile.png"
const LAB_WALL_TILE_PATH: String = "res://assets/tiles/abandoned_lab_wall_tile.png"
const CRYO_POD_PROP_PATH: String = "res://assets/sprites/prop_broken_cryo_pod.png"
const LOCKED_VAULT_CHEST_PATH: String = "res://assets/sprites/prop_locked_vault_chest.png"
const CONSOLE_PROP_PATH: String = "res://assets/sprites/rd_console_prop.png"
const ITEM_GALAXY_S20_PATH: String = "res://assets/sprites/item_galaxy_s20.png"
const ITEM_S20_CHIP_PATH: String = "res://assets/sprites/item_s20_chip.png"

@onready var color_overlay_rect: ColorRect = $ColorFilterLayer/ColorOverlay

var _color_shader_mat: ShaderMaterial = null
var _neo_ally: NeoAlly = null
var _f_ally: FAlly = null
var _hidden_chest: S20LockedChest = null
var _boss: IphoneSe2020Boss = null
var _boss_spawned: bool = false
var _boss_defeated: bool = false
var _pickup_spawned: bool = false
var _pickup_collected: bool = false
var _pickup_node: GalaxySPickup = null


func _get_mission_id() -> String:
	return "s20"


func _get_bgm_track_id() -> String:
	return "combat_market"


func _get_floor_tile_path() -> String:
	return LAB_FLOOR_TILE_PATH


func _get_wall_tile_path() -> String:
	return LAB_WALL_TILE_PATH


func _get_initial_objective_text() -> String:
	return "Khôi phục ký ức tại Phòng Nghiên Cứu Bỏ Hoang cùng Neo & F"


func _should_process_spawning() -> bool:
	return not _boss_spawned and not _boss_defeated


func _on_mission_setup_visuals() -> void:
	_color_shader_mat = setup_amoled_color_overlay(color_overlay_rect)


func _on_mission_ready() -> void:
	if actors_root != null and sam != null:
		_neo_ally = NEO_ALLY_SCENE.instantiate() as NeoAlly
		actors_root.add_child(_neo_ally)
		_neo_ally.global_position = sam.global_position + Vector2(68.0, -22.0)
		_neo_ally.setup(sam, _enemy_grid, run_state, 2)

		_f_ally = F_ALLY_SCENE.instantiate() as FAlly
		actors_root.add_child(_f_ally)
		_f_ally.global_position = sam.global_position + Vector2(-68.0, -22.0)
		_f_ally.setup(sam, _enemy_grid, run_state, false)

	_spawn_s20_locked_chest()
	play_dialogue("dlg_s20_lab_intro")


func _spawn_s20_locked_chest() -> void:
	var parent_node: Node = pickups_root if pickups_root != null else self
	_hidden_chest = S20_CHEST_SCENE.instantiate() as S20LockedChest
	parent_node.add_child(_hidden_chest)
	_hidden_chest.global_position = Vector2(840.0, -540.0)
	if _hidden_chest.sprite != null and ResourceLoader.exists(LOCKED_VAULT_CHEST_PATH):
		var c_tex := load(LOCKED_VAULT_CHEST_PATH) as Texture2D
		if c_tex != null:
			_hidden_chest.sprite.texture = c_tex
			var sf: float = 64.0 / maxf(16.0, float(c_tex.get_width()))
			_hidden_chest.sprite.scale = Vector2(sf, sf)
			_hidden_chest.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			_hidden_chest.sprite.visible = true
			if _hidden_chest.fallback_visual != null:
				_hidden_chest.fallback_visual.visible = false
	_hidden_chest.locked_interacted.connect(_on_locked_chest_interacted)
	_hidden_chest.opened.connect(_on_locked_chest_opened)

	var cp: Node = _get_campaign_progress()
	if cp != null and cp.has_method("get_story_flag") and bool(cp.call("get_story_flag", "s20_hidden_chest_opened", false)):
		_hidden_chest.mark_already_opened()


func _on_locked_chest_interacted() -> void:
	play_dialogue("dlg_s20_chest_locked")


func _on_locked_chest_opened() -> void:
	var cp: Node = _get_campaign_progress()
	if cp != null and cp.has_method("set_story_flag"):
		cp.call("set_story_flag", "s20_hidden_chest_opened", true)
	if run_state != null:
		run_state.add_gold(150)
		run_state.hp = run_state.max_hp
		run_state.temp_modifiers["damage_pct"] = float(run_state.temp_modifiers.get("damage_pct", 0.0)) + 0.10
	if sam != null:
		sam.invalidate_stats_cache()
		if sam.has_method("_update_health_bar"):
			sam.call("_update_health_bar")
	_hud_force_dirty = true
	_update_hud()

	if _chest_open_modal != null:
		var rewards: Array[Dictionary] = [
			{
				"name": "+150 Vàng Thí Nghiệm",
				"icon_path": "res://assets/icons/hud_gold.png",
				"rarity": 3,
				"level_text": "+150"
			},
			{
				"name": "Hồi Phục Toàn Bộ HP",
				"icon_path": "res://assets/icons/upg_regen.png",
				"rarity": 3,
				"level_text": "100% HP"
			},
			{
				"name": "Tăng Sát Thương Trận (+10%)",
				"icon_path": "res://assets/icons/upg_damage.png",
				"rarity": 4,
				"level_text": "+10% DMG"
			}
		]
		var reel_icons: Array[String] = [
			"res://assets/icons/hud_gold.png",
			"res://assets/icons/upg_regen.png",
			"res://assets/icons/upg_damage.png"
		]
		_active_modal = "chest"
		if get_tree() != null:
			get_tree().paused = true
		_chest_open_modal.open_chest(rewards, reel_icons)


func _build_mission_landmarks() -> void:
	var cryo_tex: Texture2D = load(CRYO_POD_PROP_PATH) as Texture2D if ResourceLoader.exists(CRYO_POD_PROP_PATH) else null
	var console_tex: Texture2D = load(CONSOLE_PROP_PATH) as Texture2D if ResourceLoader.exists(CONSOLE_PROP_PATH) else null

	for p: Vector2 in [
		Vector2(-460.0, -340.0), Vector2(460.0, -340.0),
		Vector2(-460.0, 340.0), Vector2(460.0, 340.0)
	]:
		_create_landmark_obstacle(p, Vector2(76.0, 74.0), cryo_tex, Color(0.18, 0.44, 0.50, 1.0), 1.12)

	for c: Vector2 in [
		Vector2(-860.0, 0.0), Vector2(860.0, 0.0),
		Vector2(0.0, -640.0), Vector2(0.0, 640.0)
	]:
		_create_landmark_obstacle(c, Vector2(114.0, 66.0), console_tex, Color(0.18, 0.34, 0.48, 1.0), 1.12)

	for bp: Vector2 in [
		Vector2(-260.0, -220.0), Vector2(260.0, 220.0),
		Vector2(-680.0, -360.0), Vector2(680.0, 360.0),
		Vector2(0.0, 420.0)
	]:
		_spawn_breakable_prop(bp)


func _check_victory_condition() -> void:
	if _mission_ended or mission_data == null or run_state == null:
		return
	if not _boss_spawned and run_state.elapsed_time >= mission_data.duration_sec:
		_spawn_se2020_boss()


func _spawn_se2020_boss() -> void:
	if _boss_spawned:
		return
	_boss_spawned = true
	_boss = spawn_campaign_boss(IPHONE_SE_BOSS_SCENE, _find_safe_spawn_position(), "BOSS: iPhone SE 2020", "boss_neo") as IphoneSe2020Boss
	if _boss != null:
		_boss.hp_changed.connect(_on_boss_hp_changed)
		_boss.defeated.connect(_on_boss_defeated)
	_objective_text = "Cùng Neo & F đánh bại iPhone SE 2020!"
	play_dialogue("dlg_s20_boss_se2020")


func _on_boss_hp_changed(cur_hp: float, max_hp_val: float) -> void:
	if _hud != null and _hud.has_method("update_boss_bar"):
		_hud.call("update_boss_bar", cur_hp > 0.0, "BOSS: iPhone SE 2020", cur_hp, max_hp_val)


func _on_boss_defeated(world_pos: Vector2) -> void:
	_boss = null
	_boss_defeated = true
	clear_all_combat_hazards()
	clear_enemies_except()
	if _hud != null and _hud.has_method("update_boss_bar"):
		_hud.call("update_boss_bar", false)
	if run_state != null:
		run_state.kills += 1
	_spawn_s20_pickup(world_pos)


func _spawn_s20_pickup(pos: Vector2) -> void:
	if _pickup_spawned:
		return
	_pickup_spawned = true
	_pickup_node = spawn_galaxy_pickup(
		ITEM_GALAXY_S20_PATH,
		pos,
		Color(0.32, 0.94, 1.0, 1.0),
		_on_s20_pickup_collected
	)
	_play_sfx_safe("beacon_alert", 0.0)
	_objective_text = "Thu hồi mảnh Galaxy S20 & Chip 120Hz!"
	_update_mission_hud()


func _on_s20_pickup_collected() -> void:
	if _mission_ended or _pickup_collected:
		return
	_pickup_collected = true
	var pickup_pos: Vector2 = _pickup_node.global_position if (_pickup_node != null and is_instance_valid(_pickup_node)) else Vector2.ZERO
	_pickup_node = null

	var cp: Node = _get_campaign_progress()
	var newly_claimed: bool = false
	if cp != null and cp.has_method("claim_permanent_upgrade"):
		newly_claimed = bool(cp.call("claim_permanent_upgrade", "perm_s20_120hz", "s20_120hz"))
	if newly_claimed:
		_newly_unlocked_perm_id = "perm_s20_120hz"
	refresh_player_loadout()

	show_item_acquire_showcase(
		pickup_pos,
		ITEM_GALAXY_S20_PATH,
		"GALAXY S20 — 120Hz",
		"Galaxy S20 & Chip 120Hz",
		"Đồng bộ tần số quét 120Hz: tăng +15% tốc độ tấn công cho mọi vũ khí!",
		Color(0.32, 0.94, 1.0, 1.0),
		func() -> void:
			play_dialogue("dlg_s20_victory", _complete_mission_victory),
		ITEM_S20_CHIP_PATH if ResourceLoader.exists(ITEM_S20_CHIP_PATH) else "",
		"Đã mở khóa 120Hz!"
	)


func _update_mission_hud() -> void:
	update_hud_beacon(_pickup_node, "Galaxy S20")
