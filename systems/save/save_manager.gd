extends Node

## Autoload: SaveManager
## Handles JSON persistence for campaign progress and user settings.
## Supports separate debug save path for automated tests without touching real player saves.

const SAVE_VERSION: int = 1
const SAVE_PATH_MAIN: String = "user://chronicles_of_s_save.json"
const SAVE_PATH_DEBUG: String = "user://chronicles_of_s_debug_save.json"
const SETTINGS_PATH: String = "user://chronicles_of_s_settings.json"

var use_debug_save: bool = false


func get_active_save_path() -> String:
	return SAVE_PATH_DEBUG if use_debug_save else SAVE_PATH_MAIN


func has_save() -> bool:
	return FileAccess.file_exists(get_active_save_path())


func load_save() -> Dictionary:
	var path: String = get_active_save_path()
	if not FileAccess.file_exists(path):
		return {}

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("SaveManager: Could not open save file at %s" % path)
		return {}

	var raw_text: String = file.get_as_text()
	file.close()
	if raw_text.strip_edges().is_empty():
		return {}

	var json := JSON.new()
	if json.parse(raw_text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		push_warning("SaveManager: Corrupted save JSON at %s; falling back safely." % path)
		return {}

	var dict: Dictionary = json.data as Dictionary
	var raw_ver: Variant = dict.get("save_version", 0)
	if typeof(raw_ver) not in [TYPE_INT, TYPE_FLOAT]:
		push_warning("SaveManager: Missing or invalid save_version; migrating safely.")
		dict["save_version"] = SAVE_VERSION
	else:
		var ver_f: float = float(raw_ver)
		if not is_finite(ver_f) or ver_f > float(SAVE_VERSION):
			push_warning("SaveManager: Unsupported future save_version %s > %d; falling back safely." % [str(raw_ver), SAVE_VERSION])
			return {}
		if ver_f <= 0.0 or int(ver_f) <= 0:
			push_warning("SaveManager: Missing or invalid save_version; migrating safely.")
			dict["save_version"] = SAVE_VERSION
	return dict


func write_save(data: Dictionary) -> bool:
	var payload: Dictionary = data.duplicate(true)
	payload["save_version"] = SAVE_VERSION
	payload["saved_at_unix"] = int(Time.get_unix_time_from_system())

	var path: String = get_active_save_path()
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: Failed to open save file for writing: %s" % path)
		return false

	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	return true


func delete_save() -> void:
	var path: String = get_active_save_path()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func load_settings() -> Dictionary:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return {}

	var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		return {}

	var raw_text: String = file.get_as_text()
	file.close()
	if raw_text.strip_edges().is_empty():
		return {}

	var json := JSON.new()
	if json.parse(raw_text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		push_warning("SaveManager: Corrupted settings JSON; using defaults.")
		return {}
	return json.data as Dictionary


func save_settings(settings: Dictionary) -> bool:
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: Failed to open settings file for writing.")
		return false
	file.store_string(JSON.stringify(settings, "\t"))
	file.close()
	return true
