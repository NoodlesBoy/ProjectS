extends Node

## Autoload: CampaignProgress
## Stores ONLY persistent campaign progression (never per-run state).
## Deduplicates permanent rewards by stable reward_event_id and upgrade_id.

signal progress_changed()
signal permanent_upgrade_unlocked(upgrade_id: String)

var _game_theme: Theme = preload("res://ui/theme/game_theme.tres")

const DEFAULT_DIFFICULTY: String = "normal"
const VALID_DIFFICULTIES: Array[String] = ["easy", "normal", "hard", "nightmare"]

const VALID_VFX_STYLES: Array[String] = ["hybrid", "neon", "sprite", "pixelfx"]
const VALID_LANGUAGES: Array[String] = ["en", "vi", "ko"]

const DEFAULT_SETTINGS: Dictionary = {
	"master_vol": 0.85,
	"music_vol": 0.70,
	"sfx_vol": 0.85,
	"sfx_muted": false,
	"ui_vol": 0.85,
	"show_damage_numbers": true,
	"reduce_flash": false,
	"reduce_shake": false,
	"font_scale": 1.0,
	"auto_pause_on_focus_loss": true,
	"vfx_style": "pixelfx",
	"language": "en"
}

var unlocked_missions: Array[String] = ["s1"]
var completed_missions: Array[String] = []
var completed_difficulties: Dictionary = {}
var claimed_rewards: Array[String] = []
var unlocked_permanent_upgrades: Array[String] = []
var seen_dialogues: Array[String] = []
var story_flags: Dictionary = {}
var settings: Dictionary = DEFAULT_SETTINGS.duplicate(true)


func _ready() -> void:
	load_from_disk()


func _exit_tree() -> void:
	CampaignCatalog.clear_cache()


func new_campaign() -> void:
	unlocked_missions = ["s1"]
	completed_missions = []
	completed_difficulties = {}
	claimed_rewards = []
	unlocked_permanent_upgrades = []
	seen_dialogues = []
	story_flags = {}
	save_to_disk()
	progress_changed.emit()


func load_from_disk() -> void:
	var loaded_settings: Dictionary = SaveManager.load_settings()
	settings = DEFAULT_SETTINGS.duplicate(true)
	for k: String in loaded_settings.keys():
		if settings.has(k):
			settings[k] = _sanitize_setting(k, loaded_settings[k], DEFAULT_SETTINGS[k])

	var data: Dictionary = SaveManager.load_save()
	if data.is_empty():
		unlocked_missions = ["s1"]
		completed_missions = []
		completed_difficulties = {}
		claimed_rewards = []
		unlocked_permanent_upgrades = []
		seen_dialogues = []
		story_flags = {}
	else:
		unlocked_missions = _filter_valid_mission_ids(_to_string_array(data.get("unlocked_missions", ["s1"])))
		if unlocked_missions.is_empty():
			unlocked_missions = ["s1"]
		elif not unlocked_missions.has("s1"):
			unlocked_missions.insert(0, "s1")
		completed_missions = _filter_valid_mission_ids(_to_string_array(data.get("completed_missions", [])))
		completed_difficulties = _sanitize_completed_difficulties(data.get("completed_difficulties", {}))
		claimed_rewards = _to_string_array(data.get("claimed_rewards", []))
		unlocked_permanent_upgrades = _to_string_array(data.get("unlocked_permanent_upgrades", []))
		seen_dialogues = _to_string_array(data.get("seen_dialogues", []))
		var raw_flags: Variant = data.get("story_flags", {})
		story_flags = (raw_flags as Dictionary).duplicate(true) if typeof(raw_flags) == TYPE_DICTIONARY else {}

	_apply_audio_settings_safe()
	apply_font_scale_to_tree()
	progress_changed.emit()


func save_to_disk() -> void:
	var payload: Dictionary = {
		"unlocked_missions": unlocked_missions,
		"completed_missions": completed_missions,
		"completed_difficulties": completed_difficulties,
		"claimed_rewards": claimed_rewards,
		"unlocked_permanent_upgrades": unlocked_permanent_upgrades,
		"seen_dialogues": seen_dialogues,
		"story_flags": story_flags
	}
	SaveManager.write_save(payload)


func is_mission_unlocked(mission_id: String) -> bool:
	return unlocked_missions.has(mission_id)


func is_mission_completed(mission_id: String) -> bool:
	return completed_missions.has(mission_id)


func has_permanent_upgrade(upgrade_id: String) -> bool:
	return unlocked_permanent_upgrades.has(upgrade_id)


func is_color_world_unlocked() -> bool:
	return has_permanent_upgrade("perm_s1_super_amoled")


func claim_permanent_upgrade(upgrade_id: String, reward_event_id: String) -> bool:
	if upgrade_id.is_empty():
		return false
	if has_permanent_upgrade(upgrade_id):
		return false
	if not reward_event_id.is_empty() and claimed_rewards.has(reward_event_id):
		return false

	unlocked_permanent_upgrades.append(upgrade_id)
	if not reward_event_id.is_empty() and not claimed_rewards.has(reward_event_id):
		claimed_rewards.append(reward_event_id)

	save_to_disk()
	permanent_upgrade_unlocked.emit(upgrade_id)
	progress_changed.emit()
	return true


func complete_mission(mission_id: String, difficulty_id: String = "") -> String:
	if not CampaignCatalog.GENERATION_SEQUENCE.has(mission_id):
		return ""
	if not completed_missions.has(mission_id):
		completed_missions.append(mission_id)

	var resolved_diff: String = _resolve_difficulty_id(difficulty_id)
	var existing: Array[String] = get_cleared_difficulties(mission_id)
	if not existing.has(resolved_diff):
		existing.append(resolved_diff)
	completed_difficulties[mission_id] = _sort_valid_difficulties(existing)

	var next_id: String = CampaignCatalog.get_next_mission_id(mission_id)
	if not next_id.is_empty() and not unlocked_missions.has(next_id):
		unlocked_missions.append(next_id)

	save_to_disk()
	progress_changed.emit()
	return next_id


func is_difficulty_cleared(mission_id: String, difficulty_id: String) -> bool:
	if not VALID_DIFFICULTIES.has(difficulty_id) or not completed_difficulties.has(mission_id):
		return false
	return get_cleared_difficulties(mission_id).has(difficulty_id)


func get_cleared_difficulties(mission_id: String) -> Array[String]:
	if not completed_difficulties.has(mission_id):
		return []
	var raw: Variant = completed_difficulties.get(mission_id, [])
	if typeof(raw) != TYPE_ARRAY:
		return []
	return _sort_valid_difficulties(_to_string_array(raw))


func unlock_all_missions() -> int:
	var added: int = 0
	for gen: GenerationData in CampaignCatalog.get_generations():
		if not unlocked_missions.has(gen.id):
			unlocked_missions.append(gen.id)
			added += 1
	if not has_permanent_upgrade("perm_s1_super_amoled"):
		unlocked_permanent_upgrades.append("perm_s1_super_amoled")
		if not claimed_rewards.has("s1_amoled_antenna"):
			claimed_rewards.append("s1_amoled_antenna")
		permanent_upgrade_unlocked.emit("perm_s1_super_amoled")
	save_to_disk()
	progress_changed.emit()
	return added


func mark_dialogue_seen(dialogue_id: String) -> void:
	if not dialogue_id.is_empty() and not seen_dialogues.has(dialogue_id):
		seen_dialogues.append(dialogue_id)
		save_to_disk()


func has_seen_dialogue(dialogue_id: String) -> bool:
	return seen_dialogues.has(dialogue_id)


func set_story_flag(flag_key: String, value: Variant = true) -> void:
	if flag_key.is_empty():
		return
	story_flags[flag_key] = value
	save_to_disk()
	progress_changed.emit()


func get_story_flag(flag_key: String, default_value: Variant = false) -> Variant:
	return story_flags.get(flag_key, default_value)


func get_permanent_stat_modifiers() -> Dictionary:
	var combined: Dictionary = {}
	for upgrade_id: String in unlocked_permanent_upgrades:
		var data: PermanentUpgradeData = CampaignCatalog.get_permanent_upgrade(upgrade_id)
		if data == null:
			continue
		for stat_key: String in data.stat_modifiers.keys():
			var val: float = float(data.stat_modifiers[stat_key])
			combined[stat_key] = float(combined.get(stat_key, 0.0)) + val
	return combined


func update_settings(new_settings: Dictionary) -> void:
	for k: String in new_settings.keys():
		if settings.has(k):
			settings[k] = _sanitize_setting(k, new_settings[k], DEFAULT_SETTINGS[k])
	SaveManager.save_settings(settings)
	_apply_audio_settings_safe()
	apply_font_scale_to_tree()
	progress_changed.emit()


func get_font_scale() -> float:
	var raw: Variant = settings.get("font_scale", 1.0)
	if typeof(raw) == TYPE_FLOAT or typeof(raw) == TYPE_INT:
		var f: float = float(raw)
		if not is_nan(f) and is_finite(f):
			return clampf(f, 0.85, 1.25)
	return 1.0


func get_scaled_font_size(base_size: int) -> int:
	return maxi(10, int(roundf(float(base_size) * get_font_scale())))


func apply_font_scale_to_tree(root_node: Node = null) -> void:
	if _game_theme != null:
		_game_theme.default_font_size = get_scaled_font_size(16)

	var target: Node = root_node
	if target == null:
		var main_loop: MainLoop = Engine.get_main_loop()
		if main_loop is SceneTree:
			target = (main_loop as SceneTree).root
	if target == null:
		return
	_apply_font_scale_recursive(target)


func _apply_font_scale_recursive(node: Node) -> void:
	if node is Control:
		var ctrl := node as Control
		if ctrl.has_meta("_base_font_size"):
			var base_sz: int = int(ctrl.get_meta("_base_font_size"))
			ctrl.add_theme_font_size_override("font_size", get_scaled_font_size(base_sz))
		elif ctrl.has_theme_font_size_override("font_size"):
			var current_sz: int = ctrl.get_theme_font_size("font_size")
			ctrl.set_meta("_base_font_size", current_sz)
			ctrl.add_theme_font_size_override("font_size", get_scaled_font_size(current_sz))

	for child: Node in node.get_children():
		_apply_font_scale_recursive(child)


func _apply_audio_settings_safe() -> void:
	var audio_node: Node = get_node_or_null("/root/AudioManager")
	if audio_node != null and audio_node.has_method("apply_volume_settings"):
		audio_node.call("apply_volume_settings", settings)


func get_vfx_style() -> String:
	var raw: String = str(settings.get("vfx_style", "pixelfx"))
	return raw if VALID_VFX_STYLES.has(raw) else "pixelfx"


func get_language() -> String:
	var raw: String = str(settings.get("language", "en"))
	return raw if VALID_LANGUAGES.has(raw) else "en"


func is_sfx_muted() -> bool:
	return bool(settings.get("sfx_muted", false))


func set_sfx_muted(muted: bool) -> void:
	update_settings({"sfx_muted": muted})


func toggle_sfx_muted() -> bool:
	var next_muted: bool = not is_sfx_muted()
	set_sfx_muted(next_muted)
	return next_muted


func _sanitize_setting(key: String, val: Variant, fallback: Variant) -> Variant:
	if typeof(fallback) == TYPE_STRING:
		var s: String = str(val)
		if key == "vfx_style" and VALID_VFX_STYLES.has(s):
			return s
		if key == "language" and VALID_LANGUAGES.has(s):
			return s
		return fallback
	if typeof(fallback) == TYPE_BOOL:
		if typeof(val) == TYPE_BOOL:
			return val
		return fallback
	if typeof(fallback) == TYPE_FLOAT:
		if typeof(val) == TYPE_FLOAT or typeof(val) == TYPE_INT:
			var f: float = float(val)
			if not is_nan(f) and is_finite(f):
				if key == "font_scale":
					return clampf(f, 0.85, 1.25)
				return clampf(f, 0.0, 1.0)
		return fallback
	return fallback


func _resolve_difficulty_id(difficulty_id: String) -> String:
	var candidate: String = difficulty_id
	if candidate.is_empty():
		var sr: Node = get_node_or_null("/root/SceneRouter")
		if sr != null:
			if sr.has_method("get_selected_difficulty"):
				candidate = str(sr.call("get_selected_difficulty"))
			else:
				candidate = str(sr.get("selected_difficulty"))
	return candidate if VALID_DIFFICULTIES.has(candidate) else DEFAULT_DIFFICULTY


func _sort_valid_difficulties(raw_list: Array[String]) -> Array[String]:
	var ordered: Array[String] = []
	for diff_id: String in VALID_DIFFICULTIES:
		if raw_list.has(diff_id) and not ordered.has(diff_id):
			ordered.append(diff_id)
	return ordered


func _sanitize_completed_difficulties(raw: Variant) -> Dictionary:
	var sanitized: Dictionary = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return sanitized
	var raw_dict: Dictionary = raw as Dictionary
	for raw_key: Variant in raw_dict.keys():
		if typeof(raw_key) != TYPE_STRING:
			continue
		var mission_id: String = raw_key as String
		if not CampaignCatalog.GENERATION_SEQUENCE.has(mission_id):
			continue
		var raw_val: Variant = raw_dict[raw_key]
		if typeof(raw_val) != TYPE_ARRAY:
			continue
		var valid_diffs: Array[String] = _sort_valid_difficulties(_to_string_array(raw_val))
		if not valid_diffs.is_empty():
			sanitized[mission_id] = valid_diffs
	return sanitized


func _filter_valid_mission_ids(ids: Array[String]) -> Array[String]:
	var filtered: Array[String] = []
	for id: String in ids:
		if CampaignCatalog.GENERATION_SEQUENCE.has(id) and not filtered.has(id):
			filtered.append(id)
	return filtered


func _to_string_array(raw: Variant) -> Array[String]:
	var result: Array[String] = []
	if typeof(raw) == TYPE_ARRAY:
		for item: Variant in raw:
			if typeof(item) != TYPE_STRING:
				continue
			var s: String = item as String
			if not s.is_empty() and not result.has(s):
				result.append(s)
	return result
