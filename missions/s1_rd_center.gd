class_name S1RdCenterMission
extends MissionControllerBase

## Playable Mission S1: Viện Nghiên Cứu Hà Nội (Ha Noi R&D Center)
## - First run (perm_s1_super_amoled locked): scripted awakening prologue:
##   SPLASH (AwakeningSplash) -> MEET_KCC (Kiên Cún Con) -> FIND_GALAXY_S1 (color unlock)
##   -> ALARM_FIND_CROWBAR (alarm dialogue + enemies + Crowbar pickup) -> COMBAT_ACTIVE (HUD + weapons + timer).
## - Replaying S1 after perm_s1_super_amoled is unlocked skips the prologue directly to full-color COMBAT_ACTIVE.

enum PrologueState {
	SPLASH,
	MEET_KCC,
	FIND_GALAXY_S1,
	ALARM_FIND_CROWBAR,
	COMBAT_ACTIVE,
}

const AWAKENING_SPLASH_SCENE: PackedScene = preload("res://ui/prologue/awakening_splash.tscn")
const OBJECTIVE_POINTER_SCENE: PackedScene = preload("res://ui/hud/objective_pointer.tscn")
const KCC_NPC_SCENE: PackedScene = preload("res://world/kcc_npc.tscn")
const GALAXY_S1_SCENE: PackedScene = preload("res://world/galaxy_s1_amoled.tscn")
const CROWBAR_PICKUP_SCENE: PackedScene = preload("res://world/crowbar_pickup.tscn")
const HTC_M7_BOSS_SCENE: PackedScene = preload("res://actors/bosses/htc_m7_boss.tscn")
const EXIT_GATE_SCENE: PackedScene = preload("res://world/exit_hall_gate.tscn")
const F_ALLY_SCENE: PackedScene = preload("res://actors/allies/f_ally.tscn")

const AMOLED_SHADER_PATH: String = "res://shaders/world_color_amoled.gdshader"
const CONSOLE_PROP_PATH: String = "res://assets/sprites/rd_console_prop.png"
const PILLAR_PROP_PATH: String = "res://assets/sprites/rd_pillar_prop.png"
const SERVER_RACK_PROP_PATH: String = "res://assets/sprites/rd_server_rack_prop.png"
const CRATE_STACK_PROP_PATH: String = "res://assets/sprites/rd_crate_stack_prop.png"
const CRYO_POD_PROP_PATH: String = "res://assets/sprites/rd_cryo_pod_prop.png"
const BARRICADE_PROP_PATH: String = "res://assets/sprites/rd_barricade_prop.png"

const KCC_SPAWN_POS: Vector2 = Vector2(0.0, -176.0)
const TOP_HATCH_POS: Vector2 = Vector2(0.0, -1456.0)
const PICKUP_LANDMARKS: Array[Vector2] = [
	Vector2(-760.0, -460.0),
	Vector2(760.0, -460.0),
	Vector2(-760.0, 460.0),
	Vector2(760.0, 460.0)
]

@onready var color_overlay_rect: ColorRect = $ColorFilterLayer/ColorOverlay

var _prologue_state: PrologueState = PrologueState.COMBAT_ACTIVE
var _awakening_splash: Node = null
var _objective_pointer: Node = null
var _kcc_npc: KccNpc = null
var _galaxy_s1_node: GalaxyS1Amoled = null
var _crowbar_node: CrowbarPickup = null
var _htc_m7_boss: HtcM7Boss = null
var _top_hatch: ExitHallGate = null
var _boss_spawned: bool = false
var _boss_defeated: bool = false
var _transitioning_to_s2: bool = false
var _color_shader_mat: ShaderMaterial = null
var _pending_crowbar_collect: bool = false
var _return_ceremony_mode: bool = false
var _return_ceremony_source: String = "s22"
var _return_f_ally: FAlly = null


func _get_mission_id() -> String:
	return "s1"


func _get_bgm_track_id() -> String:
	return "combat_rd"


func _get_waves() -> Array[WaveData]:
	return CampaignCatalog.get_s1_waves()


func _should_process_spawning() -> bool:
	if _return_ceremony_mode or _boss_spawned:
		return false
	return _prologue_state == PrologueState.ALARM_FIND_CROWBAR or _prologue_state == PrologueState.COMBAT_ACTIVE


func _should_advance_mission_timer() -> bool:
	if _return_ceremony_mode:
		return false
	return _prologue_state == PrologueState.COMBAT_ACTIVE


func _get_initial_objective_text() -> String:
	var sr: Node = _get_scene_router()
	if sr != null and bool(sr.get("pending_s1_return_ceremony")):
		return "Nghi thức đồng bộ Giáp 3 tại Viện Nghiên Cứu Hà Nội"
	if _is_color_world_unlocked():
		return "Sống sót qua các đợt máy lỗi tại Viện Nghiên Cứu Hà Nội"
	return "Tìm hiểu tình hình tại Viện Nghiên Cứu Hà Nội"


func _on_mission_setup_visuals() -> void:
	_setup_color_shader()


func _on_mission_ready() -> void:
	var sr: Node = _get_scene_router()
	if sr != null and bool(sr.get("pending_s1_return_ceremony")):
		var src_id: String = str(sr.get("return_ceremony_source_mission"))
		var carried_perm_id: String = str(sr.get("pending_newly_unlocked_perm_id"))
		_return_ceremony_source = src_id if not src_id.is_empty() else "s22"
		sr.set("pending_s1_return_ceremony", false)
		sr.set("return_ceremony_source_mission", "")
		sr.set("pending_newly_unlocked_perm_id", "")
		_start_s22_return_ceremony(carried_perm_id)
		return

	_spawn_top_hatch()
	_objective_pointer = OBJECTIVE_POINTER_SCENE.instantiate()
	add_child(_objective_pointer)
	if _objective_pointer.has_method("update_pointer"):
		_objective_pointer.call("update_pointer", false, Vector2.RIGHT, 0.0, "")

	if _is_color_world_unlocked():
		_prologue_state = PrologueState.COMBAT_ACTIVE
		if sam != null:
			sam.set_attacks_enabled(true)
		if _hud != null and _hud is CanvasLayer:
			(_hud as CanvasLayer).visible = true
		return

	_prologue_state = PrologueState.SPLASH
	if _hud != null and _hud is CanvasLayer:
		(_hud as CanvasLayer).visible = false
	if sam != null:
		sam.set_attacks_enabled(false)

	_kcc_npc = KCC_NPC_SCENE.instantiate() as KccNpc
	if actors_root != null:
		actors_root.add_child(_kcc_npc)
	else:
		add_child(_kcc_npc)
	_kcc_npc.global_position = KCC_SPAWN_POS
	_kcc_npc.sam_approached.connect(_on_kcc_approached)

	_awakening_splash = AWAKENING_SPLASH_SCENE.instantiate()
	add_child(_awakening_splash)
	if _awakening_splash.has_signal("finished"):
		_awakening_splash.connect("finished", _on_awakening_splash_finished)
	_active_modal = "splash"
	if _awakening_splash.has_method("start_sequence"):
		_awakening_splash.call("start_sequence")


func _start_s22_return_ceremony(carried_perm_id: String = "") -> void:
	_return_ceremony_mode = true
	if not carried_perm_id.is_empty():
		_newly_unlocked_perm_id = carried_perm_id
	_prologue_state = PrologueState.COMBAT_ACTIVE
	_boss_spawned = true
	_boss_defeated = true
	if color_overlay_rect != null:
		color_overlay_rect.visible = false
	if _hud != null and _hud is CanvasLayer:
		(_hud as CanvasLayer).visible = true

	var cp: Node = _get_campaign_progress()
	if cp != null:
		if cp.has_method("set_story_flag"):
			cp.call("set_story_flag", "sam_lv3_equipped", true)
		if cp.has_method("claim_permanent_upgrade"):
			var newly: bool = bool(cp.call("claim_permanent_upgrade", "perm_s22_armor_combo", "s22_lv3_armor"))
			if newly:
				_newly_unlocked_perm_id = "perm_s22_armor_combo"

	if run_state != null:
		run_state.set_run_story_flag("sam_lv3_equipped", true)
		run_state.sync_permanent_upgrades()
		run_state.hp = run_state.max_hp

	if sam != null:
		sam.set_attacks_enabled(false)
		sam.invalidate_stats_cache()
		sam.refresh_unlocked_weapons()
		sam.refresh_visual_loadout()
		if sam.has_method("_update_health_bar"):
			sam.call("_update_health_bar")
		_spawn_lv3_ceremony_fx(sam.global_position)

	if actors_root != null and sam != null:
		_return_f_ally = F_ALLY_SCENE.instantiate() as FAlly
		actors_root.add_child(_return_f_ally)
		_return_f_ally.global_position = sam.global_position + Vector2(-72.0, -18.0)
		_return_f_ally.setup(sam, _enemy_grid, run_state, false)
		_return_f_ally.set_combat_enabled(false)

	_objective_text = "Nghi thức đồng bộ Giáp 3 tại Viện Nghiên Cứu Hà Nội"
	_hud_force_dirty = true
	_update_hud()
	_play_sfx_safe("level_up", 0.0)
	play_dialogue("dlg_s22_s1_return_ceremony", _on_s22_return_ceremony_finished)


func _spawn_lv3_ceremony_fx(center: Vector2) -> void:
	if effects_root == null:
		return
	for i: int in range(2):
		var ring := Line2D.new()
		ring.closed = true
		ring.width = 4.5 if i == 0 else 3.0
		ring.default_color = Color(0.26, 0.94, 1.0, 0.95) if i == 0 else Color(1.0, 0.84, 0.30, 0.92)
		var pts := PackedVector2Array()
		for k: int in range(24):
			var ang: float = TAU * float(k) / 24.0
			pts.append(Vector2(cos(ang), sin(ang)) * (34.0 + float(i) * 16.0))
		ring.points = pts
		ring.global_position = center
		effects_root.add_child(ring)
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.set_parallel(true)
		tw.tween_property(ring, "scale", Vector2(2.4, 2.4), 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(ring, "modulate:a", 0.0, 0.78)
		tw.chain().tween_callback(ring.queue_free)


func _on_s22_return_ceremony_finished() -> void:
	if _mission_ended:
		return
	_mission_ended = true
	var cp: Node = _get_campaign_progress()
	var next_id: String = "s23"
	if cp != null and cp.has_method("complete_mission"):
		var diff_id: String = run_state.difficulty_id if run_state != null else ""
		var res: String = str(cp.call("complete_mission", _return_ceremony_source, diff_id))
		if not res.is_empty():
			next_id = res
	_open_result_screen(true, next_id)


func _on_retry_requested() -> void:
	if _return_ceremony_mode:
		var router: Node = _get_scene_router()
		if router != null and router.has_method("start_mission"):
			router.call("start_mission", _return_ceremony_source)
			return
	super._on_retry_requested()


func skip_prologue_for_combat() -> void:
	_prologue_state = PrologueState.COMBAT_ACTIVE
	if _awakening_splash != null and is_instance_valid(_awakening_splash):
		if _awakening_splash.has_signal("finished") and _awakening_splash.is_connected("finished", _on_awakening_splash_finished):
			_awakening_splash.disconnect("finished", _on_awakening_splash_finished)
		_awakening_splash.set("_is_active", false)
		var tw: Variant = _awakening_splash.get("_anim_tween")
		if tw is Tween and (tw as Tween).is_valid():
			(tw as Tween).kill()
		if _awakening_splash is CanvasLayer:
			(_awakening_splash as CanvasLayer).visible = false
		if _awakening_splash.get_parent() != null:
			_awakening_splash.get_parent().remove_child(_awakening_splash)
		_awakening_splash.queue_free()
	_awakening_splash = null

	if _active_modal == "splash" or _active_modal == "dialogue":
		_active_modal = ""
		_pending_dialogue_callback = Callable()
		_pending_dialogue_id = ""
		_pending_dialogue_cb = Callable()
		if _dialogue_box != null and is_instance_valid(_dialogue_box) and _dialogue_box is CanvasLayer:
			(_dialogue_box as CanvasLayer).visible = false

	if not _mission_ended and get_tree() != null:
		get_tree().paused = false

	for n: Node in [_kcc_npc, _galaxy_s1_node, _crowbar_node]:
		if n != null and is_instance_valid(n):
			if n.get_parent() != null:
				n.get_parent().remove_child(n)
			n.queue_free()
	_kcc_npc = null
	_galaxy_s1_node = null
	_crowbar_node = null
	_pending_crowbar_collect = false

	if _objective_pointer != null and is_instance_valid(_objective_pointer) and _objective_pointer.has_method("update_pointer"):
		_objective_pointer.call("update_pointer", false, Vector2.RIGHT, 0.0, "")

	if _hud != null and _hud is CanvasLayer:
		(_hud as CanvasLayer).visible = true
	if sam != null:
		sam.set_attacks_enabled(true)

	if run_state != null:
		run_state.elapsed_time = 0.0
		run_state.wave_index = 0
	_spawn_timer = 0.4
	_hud_force_dirty = true
	_objective_text = "Sống sót qua các đợt máy lỗi tại Viện Nghiên Cứu Hà Nội"
	_update_hud()


func _build_mission_landmarks() -> void:
	# Expanded 4096x2944 R01 Ha Noi R&D Main Lab:
	# - Central Awakening Plaza (radius >= 340px around (0,0) & KCC) kept completely open
	# - 4 Research Quadrants with wide kiting lanes (>= 260px clearance) & 6 obstacle prop types
	var console_tex: Texture2D = load(CONSOLE_PROP_PATH) as Texture2D if ResourceLoader.exists(CONSOLE_PROP_PATH) else null
	var pillar_tex: Texture2D = load(PILLAR_PROP_PATH) as Texture2D if ResourceLoader.exists(PILLAR_PROP_PATH) else null
	var server_tex: Texture2D = load(SERVER_RACK_PROP_PATH) as Texture2D if ResourceLoader.exists(SERVER_RACK_PROP_PATH) else null
	var crate_tex: Texture2D = load(CRATE_STACK_PROP_PATH) as Texture2D if ResourceLoader.exists(CRATE_STACK_PROP_PATH) else null
	var cryo_tex: Texture2D = load(CRYO_POD_PROP_PATH) as Texture2D if ResourceLoader.exists(CRYO_POD_PROP_PATH) else null
	var barricade_tex: Texture2D = load(BARRICADE_PROP_PATH) as Texture2D if ResourceLoader.exists(BARRICADE_PROP_PATH) else null

	# Inner ring structural pillars framing the Awakening Plaza
	var pillar_positions: Array[Vector2] = [
		Vector2(-460.0, -320.0), Vector2(460.0, -320.0),
		Vector2(-460.0, 320.0), Vector2(460.0, 320.0),
		Vector2(-1280.0, -680.0), Vector2(1280.0, -680.0),
		Vector2(-1280.0, 680.0), Vector2(1280.0, 680.0)
	]
	for p: Vector2 in pillar_positions:
		_create_landmark_obstacle(p, Vector2(80.0, 74.0), pillar_tex, Color(0.22, 0.30, 0.42, 1.0), 1.15)

	# R&D diagnostic consoles along east/west & north/south corridors
	var console_positions: Array[Vector2] = [
		Vector2(-920.0, 0.0), Vector2(920.0, 0.0),
		Vector2(0.0, -820.0), Vector2(0.0, 820.0)
	]
	for c: Vector2 in console_positions:
		_create_landmark_obstacle(c, Vector2(114.0, 66.0), console_tex, Color(0.18, 0.36, 0.50, 1.0), 1.12)

	# Server rack banks in the outer research wings
	var server_positions: Array[Vector2] = [
		Vector2(-1560.0, -260.0), Vector2(-1560.0, 260.0),
		Vector2(1560.0, -260.0), Vector2(1560.0, 260.0),
		Vector2(-680.0, -1040.0), Vector2(680.0, -1040.0),
		Vector2(-680.0, 1040.0), Vector2(680.0, 1040.0)
	]
	for s: Vector2 in server_positions:
		_create_landmark_obstacle(s, Vector2(78.0, 82.0), server_tex, Color(0.16, 0.24, 0.34, 1.0), 1.12)

	# Cracked android test cryo-pods framing Awakening Plaza corners (416px from origin, edge >= 380px >= 340px) + 4 lab bays
	var cryo_positions: Array[Vector2] = [
		Vector2(-225.0, -350.0), Vector2(225.0, -350.0),
		Vector2(-960.0, -760.0), Vector2(960.0, -760.0),
		Vector2(-960.0, 760.0), Vector2(960.0, 760.0)
	]
	for cp: Vector2 in cryo_positions:
		_create_landmark_obstacle(cp, Vector2(72.0, 70.0), cryo_tex, Color(0.18, 0.48, 0.52, 1.0), 1.08)

	# Armored supply crate clusters near outer storage corners
	var crate_positions: Array[Vector2] = [
		Vector2(-1620.0, -1020.0), Vector2(1620.0, -1020.0),
		Vector2(-1620.0, 1020.0), Vector2(1620.0, 1020.0)
	]
	for cr: Vector2 in crate_positions:
		_create_landmark_obstacle(cr, Vector2(104.0, 82.0), crate_tex, Color(0.24, 0.28, 0.32, 1.0), 1.10)

	# Damaged security barricades creating tactical cover in mid-lanes
	var barricade_positions: Array[Vector2] = [
		Vector2(-1240.0, -180.0), Vector2(1240.0, 180.0),
		Vector2(-320.0, -1060.0), Vector2(320.0, 1060.0)
	]
	for b: Vector2 in barricade_positions:
		_create_landmark_obstacle(b, Vector2(130.0, 62.0), barricade_tex, Color(0.32, 0.34, 0.36, 1.0), 1.08)

	# Destructible glowing energy crates scattered along R01 kiting lanes (drop 3-4 XP or 8% Max HP crosses)
	var breakable_positions: Array[Vector2] = [
		Vector2(-620.0, -120.0), Vector2(620.0, 120.0),
		Vector2(-240.0, -560.0), Vector2(240.0, 560.0),
		Vector2(-1120.0, -460.0), Vector2(1120.0, -460.0),
		Vector2(-1120.0, 460.0), Vector2(1120.0, 460.0),
		Vector2(-1760.0, 0.0), Vector2(1760.0, 0.0),
		Vector2(-480.0, -1220.0), Vector2(480.0, -1220.0),
		Vector2(-480.0, 1220.0), Vector2(480.0, 1220.0)
	]
	for bp: Vector2 in breakable_positions:
		_spawn_breakable_prop(bp)


func _setup_color_shader() -> void:
	if color_overlay_rect == null:
		return
	var unlocked: bool = _is_color_world_unlocked()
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


func _reveal_world_color() -> void:
	if _color_shader_mat == null:
		return
	var current_amt: float = float(_color_shader_mat.get_shader_parameter("color_amount"))
	if current_amt >= 0.99:
		_color_shader_mat.set_shader_parameter("color_amount", 1.0)
		return
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_method(
		func(v: float) -> void:
			if _color_shader_mat != null:
				_color_shader_mat.set_shader_parameter("color_amount", v),
		current_amt, 1.0, 1.5
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		if is_instance_valid(color_overlay_rect):
			color_overlay_rect.visible = false
	)


func _on_awakening_splash_finished() -> void:
	if _active_modal == "splash":
		_active_modal = ""
	if _prologue_state != PrologueState.SPLASH:
		return
	if not _mission_ended and get_tree() != null:
		get_tree().paused = false
	_prologue_state = PrologueState.MEET_KCC
	_objective_text = "Tiếp cận Kiên Cún Con"
	_flush_pending_modals()


func _on_kcc_approached() -> void:
	if _mission_ended or _prologue_state != PrologueState.MEET_KCC:
		return
	play_dialogue("dlg_s1_kcc_meeting", _on_kcc_meeting_dialogue_finished)


func _on_kcc_meeting_dialogue_finished() -> void:
	if _mission_ended or _prologue_state != PrologueState.MEET_KCC:
		return
	_prologue_state = PrologueState.FIND_GALAXY_S1
	_spawn_galaxy_s1()
	_play_sfx_safe("beacon_alert", 0.0)
	_objective_text = "Nhặt màn hình Galaxy S1"
	_update_mission_hud()


func _spawn_galaxy_s1() -> void:
	if _galaxy_s1_node != null and is_instance_valid(_galaxy_s1_node):
		return
	if run_state != null and run_state.galaxy_s1_collected:
		return
	var spawn_pos: Vector2 = _pick_pickup_landmark(300.0)
	_galaxy_s1_node = GALAXY_S1_SCENE.instantiate() as GalaxyS1Amoled
	if pickups_root != null:
		pickups_root.add_child(_galaxy_s1_node)
	else:
		add_child(_galaxy_s1_node)
	_galaxy_s1_node.global_position = spawn_pos
	_galaxy_s1_node.collected.connect(_on_galaxy_s1_collected)


func _on_galaxy_s1_collected() -> void:
	if _mission_ended or run_state == null or run_state.galaxy_s1_collected:
		return
	var pickup_pos: Vector2 = _galaxy_s1_node.global_position if (_galaxy_s1_node != null and is_instance_valid(_galaxy_s1_node)) else (sam.global_position if sam != null else Vector2.ZERO)
	run_state.galaxy_s1_collected = true
	_galaxy_s1_node = null

	var cp: Node = _get_campaign_progress()
	var newly_claimed: bool = false
	if cp != null and cp.has_method("claim_permanent_upgrade"):
		newly_claimed = bool(cp.call("claim_permanent_upgrade", "perm_s1_super_amoled", "s1_galaxy_s1_super_amoled"))
	if newly_claimed:
		_newly_unlocked_perm_id = "perm_s1_super_amoled"
	_reveal_world_color()

	_prologue_state = PrologueState.ALARM_FIND_CROWBAR
	_spawn_timer = 0.6
	_objective_text = "Tìm Xà Beng bảo trì để tự vệ!"
	call_deferred("_spawn_alarm_phase_nodes")
	show_item_acquire_showcase(
		pickup_pos,
		"res://assets/sprites/item_galaxy_s1.png",
		"",
		"Galaxy S1",
		"Thuở sơ khai, ánh sáng Super AMOLED bừng lên giữa màn đêm. Mang trong mình sức mạnh 1 GHz cùng đôi mắt 5 MP, kẻ tiên phong đã khai mở kỷ nguyên Galaxy S.",
		Color(0.32, 0.88, 1.0, 1.0),
		func() -> void: play_dialogue("dlg_s1_kcc_alarm"),
		"res://assets/sprites/item_s1_antenna.png",
		"Đắm chìm trong thế giới đầy màu sắc của Super AMOLED, từ giờ bạn nhìn đâu cũng thấy màu sắc"
	)


func _spawn_alarm_phase_nodes() -> void:
	if _mission_ended or _prologue_state != PrologueState.ALARM_FIND_CROWBAR:
		return
	_spawn_initial_alarm_enemies(3)
	_spawn_crowbar_pickup()
	_update_mission_hud()


func _spawn_initial_alarm_enemies(count: int) -> void:
	if _waves.is_empty() or enemies_root == null:
		return
	var wave: WaveData = _waves[0]
	var diff_spawn_mult: float = maxf(0.25, float(_get_difficulty_config().get("spawn_rate_mult", 1.0)))
	var max_alarm_active: int = ceili(float(wave.max_active) * 1.4 * diff_spawn_mult)
	for _i: int in range(count):
		if enemies_root.get_child_count() >= max_alarm_active:
			break
		var enemy_id: String = _pick_weighted_enemy(wave.enemy_weights)
		var data: EnemyData = CampaignCatalog.get_enemy(enemy_id)
		if data == null:
			continue
		var spawn_pos: Vector2 = _find_safe_spawn_position()
		spawn_pooled_enemy(data, spawn_pos)


func _spawn_crowbar_pickup() -> void:
	if _crowbar_node != null and is_instance_valid(_crowbar_node):
		return
	if run_state != null and run_state.crowbar_collected:
		return
	var spawn_pos: Vector2 = _pick_pickup_landmark(280.0)
	_crowbar_node = CROWBAR_PICKUP_SCENE.instantiate() as CrowbarPickup
	if pickups_root != null:
		pickups_root.add_child(_crowbar_node)
	else:
		add_child(_crowbar_node)
	_crowbar_node.global_position = spawn_pos
	_crowbar_node.set_collection_enabled(_active_modal.is_empty())
	_crowbar_node.collected.connect(_on_crowbar_collected)


func _on_modal_closed_hook() -> void:
	if _mission_ended or _prologue_state != PrologueState.ALARM_FIND_CROWBAR:
		return
	if _pending_crowbar_collect and _active_modal.is_empty():
		_pending_crowbar_collect = false
		if _crowbar_node != null and is_instance_valid(_crowbar_node):
			if _crowbar_node.get_parent() != null:
				_crowbar_node.get_parent().remove_child(_crowbar_node)
			_crowbar_node.queue_free()
			_crowbar_node = null
		_on_crowbar_collected()
		return
	if _crowbar_node != null and is_instance_valid(_crowbar_node):
		_crowbar_node.set_collection_enabled(_active_modal.is_empty())


func _on_crowbar_collected() -> void:
	if _mission_ended or run_state == null or run_state.crowbar_collected:
		return
	if not _active_modal.is_empty():
		if _crowbar_node == null or not is_instance_valid(_crowbar_node) or _crowbar_node.is_queued_for_deletion() or bool(_crowbar_node.get("_collected")):
			_pending_crowbar_collect = true
		return
	_pending_crowbar_collect = false
	var pickup_pos: Vector2 = _crowbar_node.global_position if (_crowbar_node != null and is_instance_valid(_crowbar_node)) else (sam.global_position if sam != null else Vector2.ZERO)
	run_state.crowbar_collected = true
	_crowbar_node = null
	_prologue_state = PrologueState.COMBAT_ACTIVE

	if _objective_pointer != null and is_instance_valid(_objective_pointer) and _objective_pointer.has_method("update_pointer"):
		_objective_pointer.call("update_pointer", false, Vector2.RIGHT, 0.0, "")
	if _hud != null and _hud is CanvasLayer:
		(_hud as CanvasLayer).visible = true
	if sam != null:
		sam.set_attacks_enabled(true)

	run_state.elapsed_time = 0.0
	run_state.wave_index = 0
	_spawn_timer = 0.4
	_hud_force_dirty = true
	_objective_text = "Sống sót qua các đợt máy lỗi tại Viện Nghiên Cứu Hà Nội"
	_update_hud()
	show_item_acquire_showcase(
		pickup_pos,
		"res://assets/sprites/item_crowbar_pickup.png",
		"VŨ KHÍ CHÍNH — R&D CENTER",
		"Xà Beng bảo trì",
		"Vũ khí cận chiến tự động quét đánh robot bảo vệ xung quanh Sam!",
		Color(0.988, 0.855, 0.42, 1.0)
	)


func _pick_pickup_landmark(min_dist_from_sam: float) -> Vector2:
	var sam_pos: Vector2 = sam.global_position if sam != null else Vector2.ZERO
	var best_pos: Vector2 = PICKUP_LANDMARKS[0]
	var best_dist: float = -1.0
	for landmark: Vector2 in PICKUP_LANDMARKS:
		if _is_point_in_obstacle(landmark):
			continue
		if landmark.distance_to(KCC_SPAWN_POS) < 120.0:
			continue
		var d: float = landmark.distance_to(sam_pos)
		if d >= min_dist_from_sam and d > best_dist:
			best_dist = d
			best_pos = landmark
	if best_dist >= 0.0:
		return best_pos
	for landmark: Vector2 in PICKUP_LANDMARKS:
		var d: float = landmark.distance_to(sam_pos)
		if d > best_dist:
			best_dist = d
			best_pos = landmark
	return best_pos


func _is_color_world_unlocked() -> bool:
	var cp: Node = _get_campaign_progress()
	return cp != null and cp.has_method("is_color_world_unlocked") and bool(cp.call("is_color_world_unlocked"))


func _check_victory_condition() -> void:
	if _mission_ended or _prologue_state != PrologueState.COMBAT_ACTIVE or mission_data == null:
		return
	if not _boss_spawned and run_state.elapsed_time >= mission_data.duration_sec:
		_spawn_htc_m7_boss()


func _spawn_top_hatch() -> void:
	if _top_hatch != null and is_instance_valid(_top_hatch):
		return
	var parent_node: Node = pickups_root if pickups_root != null else self
	_top_hatch = EXIT_GATE_SCENE.instantiate() as ExitHallGate
	parent_node.add_child(_top_hatch)
	_top_hatch.global_position = TOP_HATCH_POS
	_top_hatch.entered_exit_hall.connect(_on_top_hatch_entered)
	_obstacle_rects.append(Rect2(TOP_HATCH_POS - Vector2(76.0, 56.0), Vector2(152.0, 112.0)))


func _spawn_htc_m7_boss() -> void:
	if _boss_spawned or _mission_ended:
		return
	_boss_spawned = true
	_htc_m7_boss = HTC_M7_BOSS_SCENE.instantiate() as HtcM7Boss
	if enemies_root != null:
		enemies_root.add_child(_htc_m7_boss)
	elif actors_root != null:
		actors_root.add_child(_htc_m7_boss)
	else:
		add_child(_htc_m7_boss)
	_htc_m7_boss.global_position = _find_safe_spawn_position()
	_htc_m7_boss.setup(sam, effects_root, _arena_playable_half)
	var diff_cfg: Dictionary = _get_difficulty_config()
	_htc_m7_boss.apply_difficulty_multipliers(
		float(diff_cfg.get("boss_hp_mult", 1.0)),
		float(diff_cfg.get("damage_mult", 1.0))
	)
	_htc_m7_boss.hp_changed.connect(_on_htc_m7_hp_changed)
	_htc_m7_boss.defeated.connect(_on_htc_m7_defeated)
	_objective_text = "Đánh bại Boss HTC M7!"
	show_boss_warning("BOSS: HTC M7")
	_play_bgm_safe("boss_neo")
	if _hud != null and _hud.has_method("update_boss_bar"):
		_hud.call("update_boss_bar", true, "BOSS: HTC M7", _htc_m7_boss.hp, _htc_m7_boss.max_hp)
	_hud_force_dirty = true


func _on_htc_m7_hp_changed(cur_hp: float, max_hp_val: float) -> void:
	if _hud != null and _hud.has_method("update_boss_bar"):
		_hud.call("update_boss_bar", cur_hp > 0.0, "BOSS: HTC M7", cur_hp, max_hp_val)


func _clear_remaining_enemies() -> void:
	if enemies_root == null:
		return
	for child: Node in enemies_root.get_children():
		if not is_instance_valid(child):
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


func _on_htc_m7_defeated(_world_pos: Vector2) -> void:
	_htc_m7_boss = null
	_boss_defeated = true
	clear_all_combat_hazards()
	_clear_remaining_enemies()
	if _hud != null and _hud.has_method("update_boss_bar"):
		_hud.call("update_boss_bar", false)
	if run_state != null:
		run_state.kills += 1
	var cp: Node = _get_campaign_progress()
	if cp != null and cp.has_method("complete_mission"):
		var diff_id: String = run_state.difficulty_id if run_state != null else ""
		cp.call("complete_mission", "s1", diff_id)
	if _top_hatch == null or not is_instance_valid(_top_hatch):
		_spawn_top_hatch()
	if _top_hatch != null and is_instance_valid(_top_hatch):
		_top_hatch.unlock_gate()
	_play_sfx_safe("beacon_alert", 0.0)
	_play_bgm_safe(_get_bgm_track_id())
	_objective_text = "Đi sang phòng tiếp theo"
	_hud_force_dirty = true
	_update_mission_hud()


func _on_top_hatch_entered() -> void:
	if _mission_ended or not _boss_defeated or _transitioning_to_s2:
		return
	_transitioning_to_s2 = true
	_play_sfx_safe("beacon_alert", 0.0)
	if run_state != null and not _waves.is_empty():
		var last_wave: WaveData = _waves[_waves.size() - 1]
		run_state.carried_spawn_interval = last_wave.spawn_interval
		run_state.carried_max_active = last_wave.max_active
	var sr: Node = get_node_or_null("/root/SceneRouter")
	if sr != null and sr.has_method("transition_to_chained_mission"):
		sr.call("transition_to_chained_mission", "s2", run_state)
	else:
		_complete_mission_victory()


func _open_result_screen(victory: bool, next_mission_id: String) -> void:
	if _awakening_splash != null and is_instance_valid(_awakening_splash) and _awakening_splash is CanvasLayer:
		(_awakening_splash as CanvasLayer).visible = false
	if _objective_pointer != null and is_instance_valid(_objective_pointer) and _objective_pointer.has_method("update_pointer"):
		_objective_pointer.call("update_pointer", false, Vector2.RIGHT, 0.0, "")
	super._open_result_screen(victory, next_mission_id)


func _update_mission_hud() -> void:
	if _boss_defeated and _top_hatch != null and is_instance_valid(_top_hatch) and _top_hatch.is_unlocked() and sam != null and is_instance_valid(sam):
		var d_hatch: Vector2 = _top_hatch.global_position - sam.global_position
		if _hud != null and _hud.has_method("update_beacon_indicator"):
			_hud.call("update_beacon_indicator", true, d_hatch.normalized(), d_hatch.length(), "Phòng tiếp theo")
		if _objective_pointer != null and is_instance_valid(_objective_pointer) and _objective_pointer.has_method("update_pointer"):
			_objective_pointer.call("update_pointer", false, Vector2.RIGHT, 0.0, "")
		return

	if _hud != null and _hud.has_method("update_beacon_indicator"):
		_hud.call("update_beacon_indicator", false, Vector2.RIGHT, 0.0, "")
	if _objective_pointer == null or not is_instance_valid(_objective_pointer) or not _objective_pointer.has_method("update_pointer"):
		return
	if sam == null or not is_instance_valid(sam):
		_objective_pointer.call("update_pointer", false, Vector2.RIGHT, 0.0, "")
		return

	if _prologue_state == PrologueState.FIND_GALAXY_S1 and _galaxy_s1_node != null and is_instance_valid(_galaxy_s1_node):
		var d1: Vector2 = _galaxy_s1_node.global_position - sam.global_position
		_objective_pointer.call("update_pointer", true, d1.normalized(), d1.length(), "Galaxy S1")
	elif _prologue_state == PrologueState.ALARM_FIND_CROWBAR and _crowbar_node != null and is_instance_valid(_crowbar_node):
		var d2: Vector2 = _crowbar_node.global_position - sam.global_position
		_objective_pointer.call("update_pointer", true, d2.normalized(), d2.length(), "Xà Beng")
	else:
		_objective_pointer.call("update_pointer", false, Vector2.RIGHT, 0.0, "")
