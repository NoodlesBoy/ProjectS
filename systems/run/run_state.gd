class_name RunState
extends RefCounted

## Per-run ephemeral state. Always reset at the start of every mission run.
## Never persisted into CampaignProgress.

const MAX_WEAPON_SLOTS: int = 6
const MAX_PASSIVE_SLOTS: int = 6
const DEFAULT_DIFFICULTY: String = "normal"
const DIFFICULTY_ORDER: Array[String] = ["easy", "normal", "hard", "nightmare"]
const FALLBACK_DIFFICULTY_CONFIGS: Dictionary = {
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

var mission_id: String = "s1"
var difficulty_id: String = DEFAULT_DIFFICULTY
var hp: float = 200.0
var max_hp: float = 200.0
var xp: int = 0
var xp_to_next: int = 60 # 2x XP curve
var level: int = 1
var last_levels_gained: int = 0
var run_upgrade_levels: Dictionary = {} # upgrade_id: String -> int
var active_weapon_ids: Array[String] = ["weapon_crowbar"]
var kills: int = 0
var gold: int = 0
var damage_dealt: float = 0.0
var elapsed_time: float = 0.0
var wave_index: int = 0
var galaxy_s1_collected: bool = false
var crowbar_collected: bool = false
var rng_seed: int = 0
var temp_modifiers: Dictionary = {} # e.g. execute haste buff
var asked_quiz_ids: Array[String] = []
var quiz_correct_count: int = 0
var quiz_total_count: int = 0
var carried_spawn_interval: float = 0.0
var carried_max_active: int = 0
var revivals_used: int = 0
var _xp_fraction: float = 0.0
var _gold_fraction: float = 0.0
var evolved_weapon_ids: Array[String] = []
var soul_eater_bonus: float = 0.0
var _soul_eater_heal_accum: float = 0.0
var story_flags: Dictionary = {}

const EVOLUTION_RECIPES: Array[Dictionary] = [
	{
		"ult_id": "ult_crowbar",
		"name": "Xà Beng Hồ Quang Phá Giáp",
		"base_id": "weapon_crowbar",
		"passive_id": "upg_crowbar_cleave",
		"icon_path": "res://assets/icons/ult_crowbar.png",
		"desc": "Vòng cung 360° điện từ xanh-trắng, tự động phóng sét lan & bóng ảnh xung kích!"
	},
	{
		"ult_id": "ult_s_beam",
		"name": "Thần Kiếm S-Beam Vĩnh Cửu",
		"base_id": "weapon_s_beam",
		"passive_id": "upg_s_beam_surge",
		"icon_path": "res://assets/icons/ult_s_beam.png",
		"desc": "Chém liên hoàn chữ X 0.42s, phóng kiếm khí 280px & chớp tinh vân mỗi đòn thứ 5!"
	},
	{
		"ult_id": "ult_orbit_chips",
		"name": "Vòng Xoay Lượng Tử Vĩnh Cửu",
		"base_id": "upg_orbit_chips",
		"passive_id": "upg_capacitor_bank",
		"icon_path": "res://assets/icons/ult_orbit_chips.png",
		"desc": "Thêm vòng trong quay ngược chiều + tia laser nối vi mạch, tốc độ +35%!"
	},
	{
		"ult_id": "ult_emp_aura",
		"name": "Trường Thực Thể Hấp Thụ",
		"base_id": "upg_emp_aura",
		"passive_id": "upg_emergency_repair",
		"icon_path": "res://assets/icons/ult_emp_aura.png",
		"desc": "Mở rộng +35%, tick 0.30s & tích lũy +1 DMG vĩnh viễn mỗi 60 HP hồi!"
	},
	{
		"ult_id": "ult_ricochet_beam",
		"name": "Pháo Tuyến NO-FUTURE",
		"base_id": "upg_ricochet_beam",
		"passive_id": "upg_reactive_plating",
		"icon_path": "res://assets/icons/ult_ricochet_beam.png",
		"desc": "Tia laser cầu vồng phát nổ 54px mỗi khi nảy tường & bắn phản đòn khi bị đánh!"
	},
	{
		"ult_id": "ult_thermal_core",
		"name": "Lò Phản Ứng Di Động La Borra",
		"base_id": "upg_thermal_core",
		"passive_id": "upg_magnet_coil",
		"icon_path": "res://assets/icons/ult_thermal_core.png",
		"desc": "Vùng plasma phình to 1.65× theo thời gian và trôi theo vị trí Sam!"
	},
	{
		"ult_id": "ult_plasma_axe",
		"name": "Vòng Xoáy Tử Thần",
		"base_id": "upg_plasma_axe",
		"passive_id": "upg_wideband_emitter",
		"icon_path": "res://assets/icons/ult_plasma_axe.png",
		"desc": "Phóng vòng tròn 9 lưỡi hái plasma tỏa 360° xuyên vô hạn toàn màn hình!"
	},
	{
		"ult_id": "ult_signal_pillar",
		"name": "Hồi Âm Tần Số Mannajja",
		"base_id": "upg_signal_pillar",
		"passive_id": "upg_signal_beacon",
		"icon_path": "res://assets/icons/ult_signal_pillar.png",
		"desc": "Sóng giao thoa cực rộng phát nhịp liên hồi & làm chậm vĩnh viễn kẻ địch!"
	},
	{
		"ult_id": "ult_laser_knife",
		"name": "Vạn Nhẫn Quang Học",
		"base_id": "upg_laser_knife",
		"passive_id": "upg_accelerator_rail",
		"icon_path": "res://assets/icons/ult_laser_knife.png",
		"desc": "Xả dòng dao laser bất tận siêu thanh 820 px/s xuyên 3 mục tiêu!"
	},
	{
		"ult_id": "ult_arc_lightning",
		"name": "Vòng Lặp Thiên Lôi",
		"base_id": "upg_arc_lightning",
		"passive_id": "upg_hyperthread_bus",
		"icon_path": "res://assets/icons/ult_arc_lightning.png",
		"desc": "Mỗi điểm sét đánh 2 lần liên tiếp kèm vòng sóng điện thứ cấp sau 0.25s!"
	}
]


func reset_for_mission(p_mission_id: String = "s1", p_seed: int = 0, p_difficulty_id: String = "") -> void:
	mission_id = p_mission_id
	difficulty_id = _resolve_difficulty_id(p_difficulty_id)
	level = 1
	last_levels_gained = 0
	xp = 0
	xp_to_next = _xp_required_for_level(level)
	run_upgrade_levels.clear()
	active_weapon_ids = ["weapon_crowbar"]
	temp_modifiers.clear()
	kills = 0
	gold = 0
	damage_dealt = 0.0
	elapsed_time = 0.0
	wave_index = 0
	galaxy_s1_collected = false
	crowbar_collected = false
	asked_quiz_ids.clear()
	quiz_correct_count = 0
	quiz_total_count = 0
	carried_spawn_interval = 0.0
	carried_max_active = 0
	revivals_used = 0
	_xp_fraction = 0.0
	_gold_fraction = 0.0
	evolved_weapon_ids.clear()
	soul_eater_bonus = 0.0
	_soul_eater_heal_accum = 0.0
	story_flags.clear()
	rng_seed = p_seed if p_seed != 0 else int(Time.get_ticks_usec() & 0x7FFFFFFF)

	var stats: Dictionary = get_computed_stats()
	max_hp = float(stats["max_hp"])
	hp = max_hp
	_auto_unlock_story_weapons()


func continue_into_mission(p_mission_id: String) -> void:
	## Seamless room-to-room carry-over (e.g. S1 R&D Lab -> top hatch -> S2 Neo's Chamber).
	## Preserves level, XP, run upgrades, active weapons, HP, kills, gold, damage dealt, and difficulty_id.
	mission_id = p_mission_id
	if not DIFFICULTY_ORDER.has(difficulty_id):
		difficulty_id = DEFAULT_DIFFICULTY
	elapsed_time = 0.0
	wave_index = 0
	last_levels_gained = 0
	temp_modifiers.clear()
	var stats: Dictionary = get_computed_stats()
	max_hp = float(stats["max_hp"])
	hp = clampf(hp, 1.0, max_hp)
	_auto_unlock_story_weapons()


func _resolve_difficulty_id(override_id: String) -> String:
	if not override_id.is_empty():
		return override_id if DIFFICULTY_ORDER.has(override_id) else DEFAULT_DIFFICULTY
	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		var sr: Node = (main_loop as SceneTree).root.get_node_or_null("SceneRouter")
		if sr != null:
			var sel: String = str(sr.call("get_selected_difficulty")) if sr.has_method("get_selected_difficulty") else str(sr.get("selected_difficulty"))
			if DIFFICULTY_ORDER.has(sel):
				return sel
	return DEFAULT_DIFFICULTY


func get_difficulty_config() -> Dictionary:
	var safe_id: String = difficulty_id if DIFFICULTY_ORDER.has(difficulty_id) else DEFAULT_DIFFICULTY
	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		var sr: Node = (main_loop as SceneTree).root.get_node_or_null("SceneRouter")
		if sr != null and sr.has_method("get_difficulty_config"):
			return sr.call("get_difficulty_config", safe_id) as Dictionary
	return (FALLBACK_DIFFICULTY_CONFIGS[safe_id] as Dictionary).duplicate(true)


func _xp_required_for_level(lvl: int) -> int:
	# 2x XP curve for paced level-ups with denser enemy waves
	return (30 + (lvl - 1) * 22 + int(pow(float(lvl - 1), 1.35) * 6.0)) * 2


func add_xp(amount: int) -> bool:
	last_levels_gained = 0
	if amount <= 0:
		return false
	var stats: Dictionary = get_computed_stats()
	var diff_xp_mult: float = maxf(0.1, float(get_difficulty_config().get("xp_gain_mult", 1.0)))
	var xp_mult: float = maxf(0.1, float(stats.get("xp_gain_multiplier", 1.0))) * diff_xp_mult
	var raw_gain: float = float(amount) * xp_mult + _xp_fraction
	var gained: int = maxi(1, int(floorf(raw_gain + 0.00001)))
	_xp_fraction = maxf(0.0, raw_gain - float(gained))
	xp += gained
	while xp >= xp_to_next:
		xp -= xp_to_next
		level += 1
		last_levels_gained += 1
		xp_to_next = _xp_required_for_level(level)
	return last_levels_gained > 0


func get_remaining_revivals() -> int:
	return maxi(0, int(get_computed_stats().get("revivals", 0)) - revivals_used)


func add_gold(base_amount: int) -> int:
	if base_amount <= 0:
		return 0
	var gold_mult: float = maxf(0.5, float(get_computed_stats().get("gold_gain_multiplier", 1.0)))
	var raw: float = float(base_amount) * gold_mult + _gold_fraction
	var gained: int = maxi(1, int(floorf(raw + 0.00001)))
	_gold_fraction = maxf(0.0, raw - float(gained))
	gold += gained
	return gained


func is_evolved(ult_id: String) -> bool:
	return evolved_weapon_ids.has(ult_id)


func get_evolution_for_base(base_id: String) -> Dictionary:
	for rec: Dictionary in EVOLUTION_RECIPES:
		if str(rec.get("base_id", "")) == base_id and is_evolved(str(rec.get("ult_id", ""))):
			return rec
	return {}


func record_soul_eater_heal(heal_amount: float) -> void:
	if heal_amount <= 0.0 or not is_evolved("ult_emp_aura"):
		return
	_soul_eater_heal_accum += heal_amount
	while _soul_eater_heal_accum >= 60.0 and soul_eater_bonus < 60.0:
		_soul_eater_heal_accum -= 60.0
		soul_eater_bonus += 1.0


func _is_base_weapon_maxed_for_evo(base_id: String) -> bool:
	if base_id == "weapon_crowbar":
		if get_upgrade_level("upg_crowbar_mastery") >= 4:
			return true
		var crowbar_upgs: int = 0
		for k: String in run_upgrade_levels.keys():
			if k.begins_with("upg_crowbar_") and int(run_upgrade_levels[k]) > 0:
				crowbar_upgs += 1
		return crowbar_upgs >= 3
	if base_id == "weapon_s_beam":
		if not is_weapon_unlocked("weapon_s_beam"):
			return false
		return get_upgrade_level("upg_s_beam_mastery") >= 4 or get_upgrade_level("upg_s_beam_arc") >= 1
	var data: RunUpgradeData = CampaignCatalog.get_run_upgrade(base_id)
	if data == null:
		return false
	return get_upgrade_level(base_id) >= data.max_level


func get_eligible_evolutions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rec: Dictionary in EVOLUTION_RECIPES:
		var ult_id: String = str(rec.get("ult_id", ""))
		if is_evolved(ult_id):
			continue
		var base_id: String = str(rec.get("base_id", ""))
		var passive_id: String = str(rec.get("passive_id", ""))
		if _is_base_weapon_maxed_for_evo(base_id) and get_upgrade_level(passive_id) >= 1:
			out.append(rec)
	return out


func evolve_weapon(ult_id: String) -> Dictionary:
	for rec: Dictionary in EVOLUTION_RECIPES:
		if str(rec.get("ult_id", "")) == ult_id:
			if not evolved_weapon_ids.has(ult_id):
				evolved_weapon_ids.append(ult_id)
			return rec
	return {}


func _is_active_weapon_mastery(upgrade_id: String) -> bool:
	return (upgrade_id == "upg_crowbar_mastery" and active_weapon_ids.has("weapon_crowbar")) or (upgrade_id == "upg_s_beam_mastery" and active_weapon_ids.has("weapon_s_beam"))


func _is_weapon_upgrade(u: RunUpgradeData) -> bool:
	if u == null:
		return false
	return u.category == "weapon" or not u.unlocks_weapon_id.is_empty()


func get_weapon_slot_count() -> int:
	var count: int = active_weapon_ids.size()
	for upgrade_id: String in run_upgrade_levels.keys():
		if int(run_upgrade_levels[upgrade_id]) <= 0:
			continue
		if _is_active_weapon_mastery(upgrade_id):
			continue
		var data: RunUpgradeData = CampaignCatalog.get_run_upgrade(upgrade_id)
		if data != null and _is_weapon_upgrade(data):
			if data.unlocks_weapon_id.is_empty() or not active_weapon_ids.has(data.unlocks_weapon_id):
				count += 1
	return count


func get_passive_slot_count() -> int:
	var count: int = 0
	for upgrade_id: String in run_upgrade_levels.keys():
		if int(run_upgrade_levels[upgrade_id]) <= 0:
			continue
		var data: RunUpgradeData = CampaignCatalog.get_run_upgrade(upgrade_id)
		if data != null and not _is_weapon_upgrade(data):
			count += 1
	return count


func get_upgrade_level(upgrade_id: String) -> int:
	return int(run_upgrade_levels.get(upgrade_id, 0))


func _resolve_unlocked_perm_ids(unlocked_perm_ids_override: Variant = null) -> Array[String]:
	var perm_ids: Array[String] = []
	if unlocked_perm_ids_override != null and typeof(unlocked_perm_ids_override) == TYPE_ARRAY:
		for item: Variant in (unlocked_perm_ids_override as Array):
			var s: String = str(item)
			if not s.is_empty() and not perm_ids.has(s):
				perm_ids.append(s)
		return perm_ids

	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		var cp: Node = (main_loop as SceneTree).root.get_node_or_null("CampaignProgress")
		if cp != null:
			var raw: Variant = cp.get("unlocked_permanent_upgrades")
			if typeof(raw) == TYPE_ARRAY:
				for item: Variant in (raw as Array):
					var s: String = str(item)
					if not s.is_empty() and not perm_ids.has(s):
						perm_ids.append(s)
	return perm_ids


func _resolve_perm_mods(perm_mods_override: Variant = null) -> Dictionary:
	if perm_mods_override != null and typeof(perm_mods_override) == TYPE_DICTIONARY:
		return perm_mods_override as Dictionary
	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		var cp: Node = (main_loop as SceneTree).root.get_node_or_null("CampaignProgress")
		if cp != null and cp.has_method("get_permanent_stat_modifiers"):
			return cp.call("get_permanent_stat_modifiers") as Dictionary
	return {}


func unlock_weapon(weapon_id: String) -> bool:
	if weapon_id.is_empty():
		return false
	var weapon: WeaponData = CampaignCatalog.get_weapon(weapon_id)
	if weapon == null:
		return false
	if not active_weapon_ids.has(weapon_id):
		active_weapon_ids.append(weapon_id)
	return true


func sync_permanent_upgrades() -> void:
	var stats: Dictionary = get_computed_stats()
	var old_max: float = max_hp
	var new_max: float = float(stats["max_hp"])
	max_hp = new_max
	var hp_gain: float = maxf(0.0, new_max - old_max)
	if hp_gain > 0.0:
		hp = minf(max_hp, hp + hp_gain)
	else:
		hp = minf(max_hp, hp)
	_auto_unlock_story_weapons()


func _auto_unlock_story_weapons() -> void:
	for w_id: String in ["weapon_s_beam", "weapon_s_pen", "weapon_galaxy_ai_drone"]:
		if is_weapon_unlocked(w_id):
			unlock_weapon(w_id)


func set_run_story_flag(flag_key: String, value: Variant = true) -> void:
	if not flag_key.is_empty():
		story_flags[flag_key] = value


func get_run_story_flag(flag_key: String, default_value: Variant = false) -> Variant:
	return story_flags.get(flag_key, default_value)


func is_weapon_unlocked(weapon_id: String, unlocked_perm_ids_override: Variant = null) -> bool:
	var weapon: WeaponData = CampaignCatalog.get_weapon(weapon_id)
	if weapon == null:
		return false
	if weapon.required_permanent_upgrade_id.is_empty():
		return true
	if unlocked_perm_ids_override == null and active_weapon_ids.has(weapon_id):
		return true
	var perm_ids: Array[String] = _resolve_unlocked_perm_ids(unlocked_perm_ids_override)
	return perm_ids.has(weapon.required_permanent_upgrade_id)


func get_available_weapons(unlocked_perm_ids_override: Variant = null) -> Array[WeaponData]:
	var perm_ids: Array[String] = _resolve_unlocked_perm_ids(unlocked_perm_ids_override)
	return CampaignCatalog.get_unlocked_weapons(perm_ids)


func get_valid_upgrade_choices(
	count: int,
	rng: RandomNumberGenerator,
	perm_mods_override: Variant = null,
	unlocked_perm_ids_override: Variant = null
) -> Array[RunUpgradeData]:
	var perm_ids: Array[String] = _resolve_unlocked_perm_ids(unlocked_perm_ids_override)
	var perm_mods: Dictionary = _resolve_perm_mods(perm_mods_override)
	var cur_run_mods: Dictionary = get_run_stat_modifiers()
	var cur_stats: Dictionary = StatCalculator.compute(
		StatCalculator.DEFAULT_BASE_STATS,
		perm_mods,
		cur_run_mods,
		temp_modifiers
	)

	var weapon_slots: int = get_weapon_slot_count()
	var passive_slots: int = get_passive_slot_count()
	var pool: Array[RunUpgradeData] = []
	for u: RunUpgradeData in CampaignCatalog.get_run_upgrades():
		var cur_lvl: int = get_upgrade_level(u.id)
		if cur_lvl >= u.max_level:
			continue
		if cur_lvl <= 0:
			if _is_weapon_upgrade(u):
				if not _is_active_weapon_mastery(u.id) and weapon_slots >= MAX_WEAPON_SLOTS:
					continue
			elif passive_slots >= MAX_PASSIVE_SLOTS:
				continue
		if not u.required_permanent_upgrade_id.is_empty() and not perm_ids.has(u.required_permanent_upgrade_id):
			continue
		if not u.unlocks_weapon_id.is_empty():
			if active_weapon_ids.has(u.unlocks_weapon_id):
				continue
			if not is_weapon_unlocked(u.unlocks_weapon_id, perm_ids):
				continue
		if not _would_upgrade_have_effect(u, perm_mods, cur_stats):
			continue
		pool.append(u)

	# Fisher-Yates shuffle with provided RNG for deterministic testing
	for i: int in range(pool.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: RunUpgradeData = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp

	var result: Array[RunUpgradeData] = []
	var take: int = mini(count, pool.size())
	for idx: int in range(take):
		result.append(pool[idx])
	return result


func _would_upgrade_have_effect(u: RunUpgradeData, perm_mods: Dictionary, cur_stats: Dictionary) -> bool:
	if not u.unlocks_weapon_id.is_empty() and not active_weapon_ids.has(u.unlocks_weapon_id):
		return true

	var heal_amount: float = float(u.effects_per_level.get("instant_heal", 0.0))
	if heal_amount > 0.0 and hp < max_hp - 0.01:
		return true

	var simulated_levels: Dictionary = run_upgrade_levels.duplicate()
	simulated_levels[u.id] = get_upgrade_level(u.id) + 1
	var next_run_mods: Dictionary = _compute_run_modifiers_for_levels(simulated_levels)
	var next_stats: Dictionary = _apply_stage_power_scaling(
		StatCalculator.compute(
			StatCalculator.DEFAULT_BASE_STATS,
			perm_mods,
			next_run_mods,
			temp_modifiers
		)
	)

	for key: String in next_stats.keys():
		var old_val: Variant = cur_stats.get(key)
		var new_val: Variant = next_stats[key]
		if typeof(new_val) == TYPE_INT or typeof(old_val) == TYPE_INT:
			if int(new_val) != int(old_val):
				return true
		elif absf(float(new_val) - float(old_val)) > 0.0001:
			return true
	return false


func apply_run_upgrade(upgrade_id: String) -> void:
	var data: RunUpgradeData = CampaignCatalog.get_run_upgrade(upgrade_id)
	if data == null:
		push_warning("RunState: Unknown run upgrade '%s'" % upgrade_id)
		return

	var current: int = get_upgrade_level(upgrade_id)
	if current >= data.max_level:
		return
	if current <= 0:
		if _is_weapon_upgrade(data):
			var already_active_unlock: bool = (not data.unlocks_weapon_id.is_empty() and active_weapon_ids.has(data.unlocks_weapon_id)) or _is_active_weapon_mastery(upgrade_id)
			if not already_active_unlock and get_weapon_slot_count() >= MAX_WEAPON_SLOTS:
				return
		elif get_passive_slot_count() >= MAX_PASSIVE_SLOTS:
			return
	if not data.required_permanent_upgrade_id.is_empty():
		var perm_ids: Array[String] = _resolve_unlocked_perm_ids()
		if not perm_ids.has(data.required_permanent_upgrade_id):
			push_warning("RunState: Upgrade '%s' requires '%s'" % [upgrade_id, data.required_permanent_upgrade_id])
			return

	run_upgrade_levels[upgrade_id] = current + 1
	if not data.unlocks_weapon_id.is_empty() and is_weapon_unlocked(data.unlocks_weapon_id):
		if not active_weapon_ids.has(data.unlocks_weapon_id):
			active_weapon_ids.append(data.unlocks_weapon_id)

	var stats: Dictionary = get_computed_stats()
	var old_max: float = max_hp
	max_hp = float(stats["max_hp"])
	var instant_heal: float = float(data.effects_per_level.get("instant_heal", 0.0)) * CampaignScaler.get_player_hp_multiplier(mission_id)
	var hp_gain: float = maxf(0.0, max_hp - old_max)
	if instant_heal > 0.0:
		hp = minf(max_hp, hp + instant_heal)
	elif hp_gain > 0.0:
		hp = minf(max_hp, hp + hp_gain)


func get_run_stat_modifiers() -> Dictionary:
	return _compute_run_modifiers_for_levels(run_upgrade_levels)


func _compute_run_modifiers_for_levels(levels_dict: Dictionary) -> Dictionary:
	var mods: Dictionary = {}
	for upgrade_id: String in levels_dict.keys():
		var lvl: int = int(levels_dict[upgrade_id])
		if lvl <= 0:
			continue
		var data: RunUpgradeData = CampaignCatalog.get_run_upgrade(upgrade_id)
		if data == null:
			continue
		for k: String in data.effects_per_level.keys():
			if k == "instant_heal":
				continue
			var delta: float = float(data.effects_per_level[k]) * float(lvl)
			mods[k] = float(mods.get(k, 0.0)) + delta
	return mods


func _apply_stage_power_scaling(stats: Dictionary, perm_ids_override: Variant = null) -> Dictionary:
	var dmg_scale: float = CampaignScaler.get_player_damage_multiplier(mission_id, perm_ids_override)
	var hp_scale: float = CampaignScaler.get_player_hp_multiplier(mission_id, perm_ids_override)
	if dmg_scale != 1.0:
		stats["damage_multiplier"] = float(stats.get("damage_multiplier", 1.0)) * dmg_scale
	if hp_scale != 1.0:
		stats["max_hp"] = float(stats.get("max_hp", 200.0)) * hp_scale
		stats["hp_regen"] = float(stats.get("hp_regen", 0.0)) * hp_scale
	return stats


func get_computed_stats(perm_mods_override: Variant = null) -> Dictionary:
	var perm_mods: Dictionary = _resolve_perm_mods(perm_mods_override)
	var computed: Dictionary = StatCalculator.compute(
		StatCalculator.DEFAULT_BASE_STATS,
		perm_mods,
		get_run_stat_modifiers(),
		temp_modifiers
	)
	return _apply_stage_power_scaling(computed)
