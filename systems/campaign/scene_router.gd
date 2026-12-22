extends Node

## Autoload: SceneRouter
## Manages top-level scene transitions between menus and playable missions.

const MAIN_MENU_SCENE: String = "res://ui/menus/main_menu.tscn"
const MISSION_SELECT_SCENE: String = "res://ui/menus/mission_select.tscn"
const SAM_PROFILE_SCENE: String = "res://ui/menus/sam_profile.tscn"
const SETTINGS_SCENE: String = "res://ui/menus/settings_menu.tscn"

const MISSION_SCENES: Dictionary = {
	"s1": "res://missions/s1_rd_center.tscn",
	"s2": "res://missions/s2_rd_center.tscn",
	"s3": "res://missions/s3_danang_beach.tscn",
	"s4": "res://missions/s4_son_tra_coast.tscn",
	"s5": "res://missions/s5_dragon_bridge.tscn",
	"s6": "res://missions/s6_mekong_floating_market.tscn",
	"s7": "res://missions/s7_tra_su_forest.tscn",
	"s8": "res://missions/s8_thach_dong_cave.tscn",
	"s9": "res://missions/s9_scrapyard.tscn",
	"s10": "res://missions/s10_component_market.tscn",
	"s20": "res://missions/s20_abandoned_lab.tscn",
	"s21": "res://missions/s21_bitexco_tunnel.tscn",
	"s22": "res://missions/s22_city_rooftops.tscn",
	"s23": "res://missions/s23_ben_thanh_night.tscn",
	"s24": "res://missions/s24_lair_approach.tscn",
	"s25": "res://missions/s25_old_rd_return.tscn",
	"s26": "res://missions/s26_ip_lair.tscn",
	"s27": "res://missions/s27_liveevent_unpacked.tscn"
}

const DEFAULT_DIFFICULTY: String = "normal"
const DIFFICULTY_ORDER: Array[String] = ["easy", "normal", "hard", "nightmare"]
const DIFFICULTY_CONFIGS: Dictionary = {
	"easy": {
		"id": "easy",
		"label": "Dễ (Thử Nghiệm)",
		"short_label": "Dễ",
		"enemy_hp_mult": 0.75,
		"boss_hp_mult": 0.75,
		"damage_mult": 0.75,
		"enemy_speed_mult": 0.9,
		"spawn_rate_mult": 0.85,
		"min_elites": 1,
		"max_elites": 1,
		"xp_gain_mult": 1.15
	},
	"normal": {
		"id": "normal",
		"label": "Bình Thường (Chuẩn)",
		"short_label": "Bình Thường",
		"enemy_hp_mult": 1.0,
		"boss_hp_mult": 1.0,
		"damage_mult": 1.0,
		"enemy_speed_mult": 1.0,
		"spawn_rate_mult": 1.0,
		"min_elites": 1,
		"max_elites": 2,
		"xp_gain_mult": 1.0
	},
	"hard": {
		"id": "hard",
		"label": "Khó (Quá Tải)",
		"short_label": "Khó",
		"enemy_hp_mult": 1.35,
		"boss_hp_mult": 1.4,
		"damage_mult": 1.25,
		"enemy_speed_mult": 1.12,
		"spawn_rate_mult": 1.25,
		"min_elites": 2,
		"max_elites": 3,
		"xp_gain_mult": 1.2
	},
	"nightmare": {
		"id": "nightmare",
		"label": "Ác Mộng (Hủy Diệt)",
		"short_label": "Ác Mộng",
		"enemy_hp_mult": 1.8,
		"boss_hp_mult": 2.0,
		"damage_mult": 1.6,
		"enemy_speed_mult": 1.25,
		"spawn_rate_mult": 1.5,
		"min_elites": 3,
		"max_elites": 4,
		"xp_gain_mult": 1.4
	}
}

var selected_mission_id: String = "s1"
var selected_difficulty: String = DEFAULT_DIFFICULTY
var pending_carried_run_state: RunState = null
var pending_s1_return_ceremony: bool = false
var return_ceremony_source_mission: String = ""
var pending_newly_unlocked_perm_id: String = ""
var transition_enabled: bool = true

var _fx_layer: CanvasLayer = null
var _fx_canvas: Control = null
var _wipe_active: bool = false
var _wipe_preview_hold: bool = false
var _wipe_phase: String = "in"
var _wipe_progress: float = 0.0
var _pending_scene_path: String = ""
var _fx_particles: Array[Dictionary] = []

const WIPE_STRIPS: int = 36
const WIPE_SPEED: float = 3.8
const WIPE_BG_COL: Color = Color(0.035, 0.027, 0.078, 1.0)
const WIPE_GOLD_EDGE: Color = Color(1.0, 0.835, 0.310, 1.0)
const WIPE_CYAN_EDGE: Color = Color(0.173, 0.965, 1.0, 1.0)
const DEFAULT_BURST_COLORS: Array[Color] = [
	Color(1.0, 0.961, 0.616, 1.0),
	Color(1.0, 0.718, 0.169, 1.0),
	Color(1.0, 0.278, 0.494, 1.0),
	Color(0.173, 0.965, 1.0, 1.0)
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_fx_overlay()


func _ensure_fx_overlay() -> void:
	if _fx_layer != null and is_instance_valid(_fx_layer):
		return
	_fx_layer = CanvasLayer.new()
	_fx_layer.name = "MenuTransitionFxLayer"
	_fx_layer.layer = 120
	_fx_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_fx_layer)

	_fx_canvas = Control.new()
	_fx_canvas.name = "TransitionFxCanvas"
	_fx_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fx_canvas.draw.connect(_on_fx_canvas_draw)
	_fx_layer.add_child(_fx_canvas)


func _process(delta: float) -> void:
	var dirty: bool = false
	if not _fx_particles.is_empty():
		dirty = true
		var i: int = _fx_particles.size() - 1
		while i >= 0:
			var p: Dictionary = _fx_particles[i]
			var life: float = float(p["life"]) - delta
			if life <= 0.0:
				_fx_particles.remove_at(i)
			else:
				p["life"] = life
				p["vy"] = float(p["vy"]) + float(p["gravity"]) * delta
				p["x"] = float(p["x"]) + float(p["vx"]) * delta
				p["y"] = float(p["y"]) + float(p["vy"]) * delta
			i -= 1

	if _wipe_active and not _wipe_preview_hold:
		dirty = true
		_wipe_progress += delta * WIPE_SPEED
		if _wipe_phase == "in":
			if _wipe_progress >= 1.05:
				var target: String = _pending_scene_path
				_pending_scene_path = ""
				if not target.is_empty() and ResourceLoader.exists(target):
					get_tree().change_scene_to_file(target)
				_wipe_phase = "out"
				_wipe_progress = 0.0
		else:
			if _wipe_progress >= 1.05:
				_wipe_active = false
				_wipe_progress = 0.0

	if dirty and _fx_canvas != null and is_instance_valid(_fx_canvas):
		_fx_canvas.queue_redraw()


func _on_fx_canvas_draw() -> void:
	if _fx_canvas == null:
		return
	var sz: Vector2 = _fx_canvas.size
	var vw: float = sz.x if sz.x > 1.0 else 540.0
	var vh: float = sz.y if sz.y > 1.0 else 960.0

	# 1. Kick Off 36-strip alternating cyberpunk shutter wipe (gold & cyan laser edge)
	if _wipe_active:
		var strip_h: float = ceilf(vh / float(WIPE_STRIPS))
		var t: float = minf(1.0, _wipe_progress)
		for i: int in range(WIPE_STRIPS):
			if _wipe_phase == "in":
				var local_t: float = clampf(t * 1.38 - float(i % 6) * 0.06, 0.0, 1.0)
				var w: float = ceilf(vw * local_t)
				var from_left: bool = (i % 2 == 0)
				var rx: float = 0.0 if from_left else (vw - w)
				_fx_canvas.draw_rect(Rect2(rx, float(i) * strip_h, w, strip_h + 1.0), WIPE_BG_COL)
				if w > 8.0 and w < vw:
					var edge_col: Color = WIPE_GOLD_EDGE if from_left else WIPE_CYAN_EDGE
					var ex: float = (w - 8.0) if from_left else (vw - w)
					_fx_canvas.draw_rect(Rect2(ex, float(i) * strip_h, 8.0, strip_h + 1.0), edge_col)
			else:
				var local_t: float = clampf(1.0 - (t * 1.38 - float(i % 6) * 0.06), 0.0, 1.0)
				var w: float = ceilf(vw * local_t)
				var from_right: bool = (i % 2 == 0)
				var rx: float = (vw - w) if from_right else 0.0
				_fx_canvas.draw_rect(Rect2(rx, float(i) * strip_h, w, strip_h + 1.0), WIPE_BG_COL)
				if w > 8.0 and w < vw:
					var edge_col: Color = WIPE_CYAN_EDGE if from_right else WIPE_GOLD_EDGE
					var ex: float = (vw - w) if from_right else (w - 8.0)
					_fx_canvas.draw_rect(Rect2(ex, float(i) * strip_h, 8.0, strip_h + 1.0), edge_col)

	# 2. Global Kick Off pixel-outlined UI burst particles (drawn ON TOP of shutter strips)
	for p: Dictionary in _fx_particles:
		var max_l: float = maxf(0.01, float(p["max_life"]))
		var alpha: float = clampf(float(p["life"]) / (max_l * 0.6), 0.0, 1.0)
		var px: float = roundf(float(p["x"]))
		var py: float = roundf(float(p["y"]))
		var ps: float = float(p["size"])
		var col: Color = p["color"] as Color
		_fx_canvas.draw_rect(Rect2(px - 1.0, py - 1.0, ps + 2.0, ps + 2.0), Color(0.035, 0.024, 0.071, alpha))
		_fx_canvas.draw_rect(Rect2(px, py, ps, ps), Color(col.r, col.g, col.b, alpha))


func spawn_ui_burst(screen_pos: Vector2, colors: Array[Color] = [], count: int = 22) -> void:
	_ensure_fx_overlay()
	var palette: Array[Color] = colors if not colors.is_empty() else DEFAULT_BURST_COLORS
	for i: int in range(count):
		var ang: float = (TAU * float(i)) / float(maxi(1, count)) + randf_range(-0.18, 0.18)
		var spd: float = randf_range(140.0, 310.0)
		var max_life: float = 0.68
		_fx_particles.append({
			"x": screen_pos.x,
			"y": screen_pos.y,
			"vx": cos(ang) * spd,
			"vy": sin(ang) * spd - 42.0,
			"size": float(randi_range(5, 8)),
			"color": palette[i % palette.size()],
			"life": randf_range(0.45, 0.68),
			"max_life": max_life,
			"gravity": 440.0
		})
	if _fx_canvas != null:
		_fx_canvas.queue_redraw()


func trigger_button_fx(ctrl: Control, colors: Array[Color] = []) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	var rect: Rect2 = ctrl.get_global_rect()
	spawn_ui_burst(rect.get_center(), colors, 22)


func play_pop_in(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl) or DisplayServer.get_name() == "headless":
		return
	ctrl.pivot_offset = ctrl.size * 0.5
	ctrl.scale = Vector2(0.88, 0.88)
	ctrl.modulate.a = 0.0
	var tw: Tween = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(ctrl, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "modulate:a", 1.0, 0.14)


func start_wipe_preview(phase: String = "in", progress_val: float = 0.55) -> void:
	_ensure_fx_overlay()
	_wipe_preview_hold = true
	_wipe_active = true
	_wipe_phase = phase
	_wipe_progress = progress_val
	_pending_scene_path = ""
	if _fx_canvas != null:
		_fx_canvas.queue_redraw()


func clear_wipe_preview() -> void:
	_wipe_preview_hold = false
	_wipe_active = false
	_wipe_progress = 0.0
	_pending_scene_path = ""
	_fx_particles.clear()
	if _fx_canvas != null:
		_fx_canvas.queue_redraw()


func is_wipe_active() -> bool:
	return _wipe_active


func set_selected_difficulty(diff_id: String) -> void:
	selected_difficulty = diff_id if is_valid_difficulty(diff_id) else DEFAULT_DIFFICULTY


func get_selected_difficulty() -> String:
	return selected_difficulty if is_valid_difficulty(selected_difficulty) else DEFAULT_DIFFICULTY


static func is_valid_difficulty(diff_id: String) -> bool:
	return DIFFICULTY_CONFIGS.has(diff_id)


static func get_difficulty_config(diff_id: String) -> Dictionary:
	var key: String = diff_id if DIFFICULTY_CONFIGS.has(diff_id) else DEFAULT_DIFFICULTY
	return (DIFFICULTY_CONFIGS[key] as Dictionary).duplicate(true)


static func get_all_difficulties() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for diff_id: String in DIFFICULTY_ORDER:
		list.append(get_difficulty_config(diff_id))
	return list


func go_to_main_menu() -> void:
	pending_carried_run_state = null
	pending_s1_return_ceremony = false
	return_ceremony_source_mission = ""
	pending_newly_unlocked_perm_id = ""
	get_tree().paused = false
	_change_scene_safe(MAIN_MENU_SCENE)


func go_to_mission_select() -> void:
	pending_carried_run_state = null
	pending_s1_return_ceremony = false
	return_ceremony_source_mission = ""
	pending_newly_unlocked_perm_id = ""
	get_tree().paused = false
	_change_scene_safe(MISSION_SELECT_SCENE)


func go_to_sam_profile() -> void:
	pending_carried_run_state = null
	pending_s1_return_ceremony = false
	return_ceremony_source_mission = ""
	pending_newly_unlocked_perm_id = ""
	get_tree().paused = false
	_change_scene_safe(SAM_PROFILE_SCENE)


func go_to_settings() -> void:
	pending_carried_run_state = null
	pending_s1_return_ceremony = false
	return_ceremony_source_mission = ""
	pending_newly_unlocked_perm_id = ""
	get_tree().paused = false
	_change_scene_safe(SETTINGS_SCENE)


func start_mission(mission_id: String) -> void:
	pending_carried_run_state = null
	pending_s1_return_ceremony = false
	return_ceremony_source_mission = ""
	pending_newly_unlocked_perm_id = ""
	selected_mission_id = mission_id
	get_tree().paused = false
	if MISSION_SCENES.has(mission_id):
		var path: String = str(MISSION_SCENES[mission_id])
		_change_scene_safe(path)
	else:
		push_warning("SceneRouter: Mission '%s' is not playable in this build yet." % mission_id)
		_change_scene_safe(MISSION_SELECT_SCENE)


func transition_to_chained_mission(mission_id: String, carried_state: RunState) -> void:
	pending_carried_run_state = carried_state
	selected_mission_id = mission_id
	get_tree().paused = false
	if MISSION_SCENES.has(mission_id):
		var path: String = str(MISSION_SCENES[mission_id])
		_change_scene_safe(path)
	else:
		pending_carried_run_state = null
		push_warning("SceneRouter: Chained mission '%s' is not playable in this build yet." % mission_id)
		_change_scene_safe(MISSION_SELECT_SCENE)


func consume_carried_run_state() -> RunState:
	var st: RunState = pending_carried_run_state
	pending_carried_run_state = null
	return st


func _change_scene_safe(scene_path: String) -> void:
	if not ResourceLoader.exists(scene_path):
		push_warning("SceneRouter: Target scene not found on disk: %s" % scene_path)
		return
	var is_headless: bool = DisplayServer.get_name() == "headless"
	var reduce_flash: bool = false
	var cp: Node = get_node_or_null("/root/CampaignProgress")
	if cp != null:
		var cp_s: Variant = cp.get("settings")
		if cp_s is Dictionary:
			reduce_flash = bool((cp_s as Dictionary).get("reduce_flash", false))
	if transition_enabled and not is_headless and not reduce_flash and get_tree().current_scene != null:
		_ensure_fx_overlay()
		if _wipe_active:
			_pending_scene_path = scene_path
			return
		_wipe_preview_hold = false
		_wipe_active = true
		_wipe_phase = "in"
		_wipe_progress = 0.0
		_pending_scene_path = scene_path
		if _fx_canvas != null:
			_fx_canvas.queue_redraw()
		return
	if Engine.is_in_physics_frame():
		get_tree().call_deferred("change_scene_to_file", scene_path)
	else:
		get_tree().change_scene_to_file(scene_path)
