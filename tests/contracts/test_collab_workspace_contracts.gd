extends TestBase

## M4 Collaboration & Workspace Contract Suite
## Verifies .agents/ rules/skills/references, Vietnamese collaboration guides,
## tools/collab/ policy & CLI, project/audio/shader/stage locks, and zero
## hardcoded owner machine paths across active collaboration/config files.


func _parse_yaml_frontmatter(text: String) -> Dictionary:
	var lines: PackedStringArray = text.split("\n")
	if lines.is_empty() or lines[0].strip_edges() != "---":
		return {}
	var end_idx: int = -1
	for i: int in range(1, mini(lines.size(), 40)):
		if lines[i].strip_edges() == "---":
			end_idx = i
			break
	if end_idx < 0:
		return {}
	var meta: Dictionary = {}
	for i: int in range(1, end_idx):
		var line: String = lines[i].strip_edges()
		var colon: int = line.find(":")
		if colon > 0:
			var k: String = line.substr(0, colon).strip_edges()
			var v: String = line.substr(colon + 1).strip_edges().trim_prefix("\"").trim_suffix("\"").trim_prefix("'").trim_suffix("'")
			meta[k] = v
	return meta


func _collect_files_recursive(dir_path: String, extensions: PackedStringArray, skip_test_prefix: bool, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name: String = dir.get_next()
	while not name.is_empty():
		if name == "." or name == ".." or name == "__pycache__":
			name = dir.get_next()
			continue
		var full: String = dir_path.path_join(name) if dir_path != "res://" else "res://" + name
		if dir.current_is_dir():
			_collect_files_recursive(full, extensions, skip_test_prefix, out)
		else:
			if skip_test_prefix and name.begins_with("test_"):
				name = dir.get_next()
				continue
			var lower_name: String = name.to_lower()
			for ext: String in extensions:
				if lower_name.ends_with(ext):
					out.append(full)
					break
		name = dir.get_next()
	dir.list_dir_end()


func test_collab_agents_gdignore_and_always_on_rules() -> void:
	assert_true(FileAccess.file_exists("res://.agents/.gdignore"), ".agents/.gdignore must exist")

	for rule_name: String in ["00-chronicles-core.md", "10-collab-boundaries.md"]:
		var rule_path: String = "res://.agents/rules/" + rule_name
		assert_true(FileAccess.file_exists(rule_path), "Missing rule file: %s" % rule_path)
		var content: String = FileAccess.get_file_as_string(rule_path)
		var byte_len: int = content.to_utf8_buffer().size()
		assert_gt(byte_len, 0, "Rule file must not be empty: %s" % rule_path)
		assert_lt(byte_len, 24000, "Rule file must be < 24000 bytes: %s (%d)" % [rule_path, byte_len])
		var fm: Dictionary = _parse_yaml_frontmatter(content)
		assert_eq(str(fm.get("trigger", "")), "always_on", "Rule %s must declare trigger: always_on" % rule_path)


func test_collab_five_skills_art_script_and_references() -> void:
	var skills: Array[String] = [
		"chronicles-of-s-art-pipeline",
		"chronicles-map-design",
		"chronicles-vfx-pipeline",
		"chronicles-monster-design",
		"chronicles-audio-pipeline"
	]
	for sk: String in skills:
		var sk_path: String = "res://.agents/skills/%s/SKILL.md" % sk
		assert_true(FileAccess.file_exists(sk_path), "Missing skill file: %s" % sk_path)
		var content: String = FileAccess.get_file_as_string(sk_path)
		var fm: Dictionary = _parse_yaml_frontmatter(content)
		assert_false(str(fm.get("name", "")).is_empty(), "%s frontmatter must declare name" % sk_path)
		assert_false(str(fm.get("description", "")).is_empty(), "%s frontmatter must declare description" % sk_path)

	assert_true(
		FileAccess.file_exists("res://.agents/skills/chronicles-of-s-art-pipeline/scripts/process_art_sheet.py"),
		"Missing portable art processing script process_art_sheet.py"
	)

	for jpg: String in ["ref_sam_lv1_master.jpg", "ref_enemies_rd_4x2.jpg", "ref_rd_floor_2x2.jpg"]:
		var jpg_path: String = "res://.agents/skills/chronicles-of-s-art-pipeline/resources/" + jpg
		assert_true(FileAccess.file_exists(jpg_path), "Missing North Star reference JPG: %s" % jpg_path)

	assert_true(
		FileAccess.file_exists("res://.agents/skills/chronicles-map-design/references/stage_biome_specs.md"),
		"Missing stage_biome_specs.md reference"
	)


func test_collab_guides_and_tooling_exist() -> void:
	for doc_path: String in ["res://docs/HUONG_DAN_DONG_NGHIEP.md", "res://docs/HUONG_DAN_CHU_DU_AN.md"]:
		assert_true(FileAccess.file_exists(doc_path), "Missing Vietnamese guide: %s" % doc_path)
		assert_gt(FileAccess.get_file_as_string(doc_path).strip_edges().length(), 200, "Guide too short: %s" % doc_path)

	assert_true(FileAccess.file_exists("res://tools/collab/collab_policy.json"), "Missing collab_policy.json")
	assert_true(FileAccess.file_exists("res://tools/collab/chronicles_collab.py"), "Missing chronicles_collab.py")

	var policy_raw: String = FileAccess.get_file_as_string("res://tools/collab/collab_policy.json")
	var parsed: Variant = JSON.parse_string(policy_raw)
	assert_true(parsed is Dictionary, "collab_policy.json must parse as Dictionary")
	if parsed is Dictionary:
		var zones: Variant = (parsed as Dictionary).get("zones", {})
		assert_true(zones is Dictionary, "collab_policy.json must define zones")
		if zones is Dictionary:
			for z: String in ["A", "B", "C"]:
				assert_true((zones as Dictionary).has(z), "collab_policy.json missing zone '%s'" % z)


func test_collab_project_audio_shader_and_stage_locks() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://project.godot"), OK, "project.godot must load")
	assert_eq(int(cfg.get_value("display", "window/size/viewport_width", 0)), 1080)
	assert_eq(int(cfg.get_value("display", "window/size/viewport_height", 0)), 1920)
	assert_eq(str(cfg.get_value("display", "window/stretch/mode", "")), "canvas_items")
	assert_eq(str(cfg.get_value("display", "window/stretch/aspect", "")), "keep")
	assert_eq(str(cfg.get_value("rendering", "renderer/rendering_method", "")), "gl_compatibility")
	assert_eq(str(cfg.get_value("rendering", "renderer/rendering_method.mobile", "")), "gl_compatibility")
	assert_eq(int(cfg.get_value("application", "run/max_fps", 0)), 165)
	assert_eq(int(cfg.get_value("display", "window/vsync/vsync_mode", -1)), 0)

	assert_true(FileAccess.file_exists("res://default_bus_layout.tres"), "default_bus_layout.tres must exist")
	var bus_layout := ResourceLoader.load("res://default_bus_layout.tres") as AudioBusLayout
	assert_not_null(bus_layout, "default_bus_layout.tres must load as AudioBusLayout")
	assert_eq(AudioServer.bus_count, 4, "AudioServer must have exact 4 buses")
	var expected_buses: Array[String] = ["Master", "Music", "SFX", "UI"]
	for i: int in range(expected_buses.size()):
		assert_eq(AudioServer.get_bus_name(i), expected_buses[i], "Bus %d mismatch" % i)

	assert_true(FileAccess.file_exists("res://shaders/hit_flash.gdshader"), "hit_flash.gdshader must exist")
	var shader_txt: String = FileAccess.get_file_as_string("res://shaders/hit_flash.gdshader")
	assert_true(shader_txt.contains("vec4 base_col = COLOR;"), "hit_flash.gdshader must keep 'vec4 base_col = COLOR;'")
	assert_false(shader_txt.contains("tex * COLOR"), "hit_flash.gdshader must NOT contain 'tex * COLOR'")

	var expected_stages: Array[String] = [
		"s1", "s2", "s3", "s4", "s5", "s6", "s7", "s8", "s9", "s10",
		"s20", "s21", "s22", "s23", "s24", "s25", "s26", "s27"
	]
	assert_eq(CampaignCatalog.GENERATION_SEQUENCE, expected_stages, "CampaignCatalog must keep exact 18-stage sequence")
	for n: int in range(11, 20):
		var forbidden_id: String = "s%d" % n
		assert_false(CampaignCatalog.GENERATION_SEQUENCE.has(forbidden_id), "Forbidden stage %s in GENERATION_SEQUENCE" % forbidden_id)
		assert_null(CampaignCatalog.get_generation(forbidden_id), "Forbidden stage %s must return null" % forbidden_id)


func test_collab_zero_hardcoded_owner_machine_paths() -> void:
	var bs: String = "\\"
	var patterns: Array[RegEx] = []
	for expr: String in [
		"(?i)[a-z]:" + bs + bs + "users" + bs + bs,
		"(?i)[a-z]:" + bs + bs + "vam" + "pire" + bs + bs,
		"(?i)/users/[^/\\s\"]+/desktop",
		"(?i)" + "noo" + "dles"
	]:
		var rx := RegEx.new()
		assert_eq(rx.compile(expr), OK, "Pattern must compile: %s" % expr)
		patterns.append(rx)

	var scan_paths: Array[String] = []
	_collect_files_recursive("res://.agents", PackedStringArray([".md", ".py", ".json", ".txt", ".yaml", ".yml"]), false, scan_paths)
	_collect_files_recursive("res://tools/collab", PackedStringArray([".py", ".ps1", ".json", ".md", ".txt"]), true, scan_paths)

	for fixed_path: String in ["res://tests/run_e2e.ps1", "res://README.md"]:
		assert_true(FileAccess.file_exists(fixed_path), "Missing expected file: %s" % fixed_path)
		scan_paths.append(fixed_path)

	var docs_dir := DirAccess.open("res://docs")
	assert_not_null(docs_dir, "res://docs directory must open")
	if docs_dir != null:
		docs_dir.list_dir_begin()
		var dname: String = docs_dir.get_next()
		while not dname.is_empty():
			if dname.begins_with("HUONG_DAN_") and dname.ends_with(".md"):
				scan_paths.append("res://docs/" + dname)
			dname = docs_dir.get_next()
		docs_dir.list_dir_end()

	assert_gte(scan_paths.size(), 10, "Must scan at least 10 active collab/doc/config files")

	var violations: Array[String] = []
	for fpath: String in scan_paths:
		var text: String = FileAccess.get_file_as_string(fpath)
		var lines: PackedStringArray = text.split("\n")
		for idx: int in range(lines.size()):
			var line: String = lines[idx]
			for rx: RegEx in patterns:
				if rx.search(line) != null:
					violations.append("%s:%d matched `%s`" % [fpath, idx + 1, rx.get_pattern()])
					break

	assert_true(violations.is_empty(), "Hardcoded owner path violations found:\n" + "\n".join(violations))
