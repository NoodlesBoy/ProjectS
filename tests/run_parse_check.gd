extends SceneTree

## In-process SceneTree GDScript parse checker.
## Runs inside the real autoload + class_name environment and avoids --check-only false positives.
## Excludes res://addons/ and res://tests/run_parse_check.gd (self).

const OUT_DIR := "res://.agent_out/tests"
const OUT_FILE := "res://.agent_out/tests/parse_check.json"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var gdignore_path := ProjectSettings.globalize_path("res://.agent_out/.gdignore")
	if not FileAccess.file_exists(gdignore_path):
		var ig := FileAccess.open(gdignore_path, FileAccess.WRITE)
		if ig != null:
			ig.store_string("")
			ig.close()

	var files: Array[String] = []
	_collect_gd_files("res://", files)
	files.sort()

	var passed: Array[String] = []
	var failed: Array[Dictionary] = []

	for path: String in files:
		var res: Resource = ResourceLoader.load(path, "GDScript", ResourceLoader.CACHE_MODE_IGNORE)
		if res == null or not (res is GDScript):
			failed.append({"path": path, "reason": "ResourceLoader.load returned null or non-GDScript"})
			continue
		var script := res as GDScript
		# Note: static/abstract scripts still validate syntax; check reload/source availability
		if script.source_code.is_empty():
			failed.append({"path": path, "reason": "Empty source_code"})
			continue
		if not script.can_instantiate():
			# Wait: scripts with parse errors cannot instantiate; check if it's purely abstract or actually broken
			# Try inspecting script methods/base; broken GDScript has empty method list and null base_script in 4.7
			var base: Script = script.get_base_script()
			var methods: Array[Dictionary] = script.get_script_method_list()
			if base == null and methods.is_empty():
				failed.append({"path": path, "reason": "Script failed parse/compilation (cannot instantiate)"})
				continue
		passed.append(path)

	var report := {
		"total": files.size(),
		"passed_count": passed.size(),
		"failed_count": failed.size(),
		"passed": passed,
		"failed": failed
	}

	var f := FileAccess.open(OUT_FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "\t"))
		f.close()

	print("PARSE_CHECK total=%d passed=%d failed=%d" % [files.size(), passed.size(), failed.size()])
	for entry: Dictionary in failed:
		printerr("PARSE_CHECK_FAIL %s: %s" % [entry.get("path", ""), entry.get("reason", "")])

	quit(0 if failed.is_empty() else 1)


func _collect_gd_files(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while not name.is_empty():
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var full := dir_path.path_join(name) if dir_path != "res://" else "res://" + name
		if dir.current_is_dir():
			if full != "res://addons" and full != "res://builds":
				_collect_gd_files(full, out)
		elif name.ends_with(".gd"):
			if full != "res://tests/run_parse_check.gd":
				out.append(full)
		name = dir.get_next()
	dir.list_dir_end()
