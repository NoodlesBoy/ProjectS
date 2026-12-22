class_name TestBase
extends GutTest

## Base class for Chronicles of S E2E tests.
## Enforces SaveManager.use_debug_save = true, isolates CampaignProgress.settings,
## cleans up mounted scenes and InputMap actions, and resets SceneTree.paused.

var _saved_settings_snapshot: Dictionary = {}
var _settings_existed_before: bool = false
var _settings_raw_before: String = ""
var _each_settings_existed: bool = false
var _each_settings_raw: String = ""
var _mounted_nodes: Array[Node] = []


func before_all() -> void:
	SaveManager.use_debug_save = true
	var cp := get_node_or_null("/root/CampaignProgress")
	if cp != null and cp.get("settings") is Dictionary:
		_saved_settings_snapshot = (cp.get("settings") as Dictionary).duplicate(true)
	var settings_path: String = SaveManager.SETTINGS_PATH
	_settings_existed_before = FileAccess.file_exists(settings_path)
	if _settings_existed_before:
		var f := FileAccess.open(settings_path, FileAccess.READ)
		if f != null:
			_settings_raw_before = f.get_as_text()
			f.close()
		# Never snapshot/restore corrupted settings JSON from a prior crashed run
		var parsed: Variant = JSON.parse_string(_settings_raw_before)
		if typeof(parsed) != TYPE_DICTIONARY:
			_settings_existed_before = false
			_settings_raw_before = ""
			DirAccess.remove_absolute(ProjectSettings.globalize_path(settings_path))


func before_each() -> void:
	SaveManager.use_debug_save = true
	SaveManager.delete_save()
	var settings_path: String = SaveManager.SETTINGS_PATH
	_each_settings_existed = FileAccess.file_exists(settings_path)
	_each_settings_raw = ""
	if _each_settings_existed:
		var f := FileAccess.open(settings_path, FileAccess.READ)
		if f != null:
			_each_settings_raw = f.get_as_text()
			f.close()
	var l10n_node := get_node_or_null("/root/L10n")
	if l10n_node != null:
		l10n_node.set("test_language_override", "vi")
		var parsed: Variant = JSON.parse_string(_each_settings_raw)
		if typeof(parsed) != TYPE_DICTIONARY:
			_each_settings_existed = false
			_each_settings_raw = ""
			DirAccess.remove_absolute(ProjectSettings.globalize_path(settings_path))

	var defaults_variant: Variant = CampaignProgress.get("DEFAULT_SETTINGS")
	if defaults_variant is Dictionary:
		CampaignProgress.settings = (defaults_variant as Dictionary).duplicate(true)
		CampaignProgress.apply_font_scale_to_tree()
		AudioManager.apply_volume_settings(CampaignProgress.settings)
	var cp := get_node_or_null("/root/CampaignProgress")
	if cp != null:
		if cp.has_method("new_campaign"):
			cp.call("new_campaign")
		if cp.get("story_flags") is Dictionary:
			(cp.get("story_flags") as Dictionary).clear()
		if cp.get("completed_difficulties") is Dictionary:
			(cp.get("completed_difficulties") as Dictionary).clear()
	var sr := get_node_or_null("/root/SceneRouter")
	if sr != null:
		if sr.has_method("set_selected_difficulty"):
			sr.call("set_selected_difficulty", "normal")
		else:
			sr.set("selected_difficulty", "normal")
		sr.set("selected_mission_id", "s1")
		sr.set("pending_carried_run_state", null)
	get_tree().paused = false


func after_each() -> void:
	InputSim.release_all(get_tree())
	get_tree().paused = false
	for group_name: String in ["enemy_projectiles", "combat_hazards"]:
		for hazard: Node in get_tree().get_nodes_in_group(group_name):
			if is_instance_valid(hazard):
				if hazard.get_parent() != null:
					hazard.get_parent().remove_child(hazard)
				hazard.queue_free()

	if get_tree().current_scene != null:
		var cs: Node = get_tree().current_scene
		get_tree().unload_current_scene()
		if is_instance_valid(cs):
			cs.queue_free()

	for node: Node in _mounted_nodes:
		if is_instance_valid(node):
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			node.queue_free()
	_mounted_nodes.clear()
	_stop_and_clear_audio_players()
	await get_tree().process_frame
	await get_tree().process_frame

	# Restore SETTINGS_PATH cleanly after every test so corruption never leaks across tests
	var settings_path: String = SaveManager.SETTINGS_PATH
	var global_settings_path: String = ProjectSettings.globalize_path(settings_path)
	if _each_settings_existed:
		var f := FileAccess.open(settings_path, FileAccess.WRITE)
		if f != null:
			f.store_string(_each_settings_raw)
			f.close()
	elif FileAccess.file_exists(settings_path):
		DirAccess.remove_absolute(global_settings_path)
	var defaults_variant: Variant = CampaignProgress.get("DEFAULT_SETTINGS")
	if defaults_variant is Dictionary:
		CampaignProgress.settings = (defaults_variant as Dictionary).duplicate(true)
		CampaignProgress.apply_font_scale_to_tree()
		AudioManager.apply_volume_settings(CampaignProgress.settings)
	SaveManager.use_debug_save = true
	SaveManager.delete_save()
	var sr := get_node_or_null("/root/SceneRouter")
	if sr != null:
		if sr.has_method("set_selected_difficulty"):
			sr.call("set_selected_difficulty", "normal")
		else:
			sr.set("selected_difficulty", "normal")
		sr.set("selected_mission_id", "s1")
		sr.set("pending_carried_run_state", null)


func after_all() -> void:
	SaveManager.use_debug_save = true
	SaveManager.delete_save()
	var cp := get_node_or_null("/root/CampaignProgress")
	if cp != null and cp.has_method("update_settings") and not _saved_settings_snapshot.is_empty():
		cp.call("update_settings", _saved_settings_snapshot)
	var global_settings_path: String = ProjectSettings.globalize_path(SaveManager.SETTINGS_PATH)
	if _settings_existed_before:
		var f := FileAccess.open(SaveManager.SETTINGS_PATH, FileAccess.WRITE)
		if f != null:
			f.store_string(_settings_raw_before)
			f.close()
	elif FileAccess.file_exists(SaveManager.SETTINGS_PATH):
		DirAccess.remove_absolute(global_settings_path)
	_stop_and_clear_audio_players()
	var sr := get_node_or_null("/root/SceneRouter")
	if sr != null:
		if sr.has_method("set_selected_difficulty"):
			sr.call("set_selected_difficulty", "normal")
		else:
			sr.set("selected_difficulty", "normal")
		sr.set("pending_carried_run_state", null)
	SaveManager.use_debug_save = false


func _stop_and_clear_audio_players() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am == null:
		return
	if am.has_method("stop_bgm"):
		am.call("stop_bgm")
	var bgm_player: Variant = am.get("_bgm_player")
	if bgm_player is AudioStreamPlayer:
		(bgm_player as AudioStreamPlayer).stop()
		(bgm_player as AudioStreamPlayer).stream = null
	for pool_name: String in ["_sfx_pool", "_ui_pool"]:
		var pool: Variant = am.get(pool_name)
		if pool is Array:
			for p: Variant in (pool as Array):
				if p is AudioStreamPlayer:
					(p as AudioStreamPlayer).stop()
					(p as AudioStreamPlayer).stream = null
	am.set("_last_xp_play_ms", -1000)
	am.set("_last_enemy_die_ms", -1000)


func mount_scene(scene_path: String) -> Node:
	var packed := load(scene_path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate()
	add_child(inst)
	_mounted_nodes.append(inst)
	return inst


func mount_s1_active_combat() -> S1RdCenterMission:
	var s1 := mount_scene("res://missions/s1_rd_center.tscn") as S1RdCenterMission
	if s1 != null and s1.has_method("skip_prologue_for_combat"):
		s1.call("skip_prologue_for_combat")
	return s1


func mount_node(node: Node) -> Node:
	if node == null:
		return null
	add_child(node)
	_mounted_nodes.append(node)
	return node


func step_physics_frames(count: int) -> void:
	for _i: int in range(count):
		await get_tree().physics_frame


func step_process_frames(count: int) -> void:
	for _i: int in range(count):
		await get_tree().process_frame


func reset_settings_to_defaults() -> void:
	var defaults_variant: Variant = CampaignProgress.get("DEFAULT_SETTINGS")
	if defaults_variant is Dictionary:
		CampaignProgress.update_settings((defaults_variant as Dictionary).duplicate(true))


func consume_json_parse_engine_error() -> void:
	for err in get_errors():
		if err.contains_text("error != Error::OK"):
			err.handled = true


func find_node_with_method(root: Node, method_name: String) -> Node:
	if root == null:
		return null
	if root.has_method(method_name):
		return root
	for child: Node in root.get_children():
		var found: Node = find_node_with_method(child, method_name)
		if found != null:
			return found
	return null


func find_node_by_scene_fragment(root: Node, fragment: String) -> Node:
	if root == null:
		return null
	if root.scene_file_path.contains(fragment):
		return root
	for child: Node in root.get_children():
		var found: Node = find_node_by_scene_fragment(child, fragment)
		if found != null:
			return found
	return null


func ensure_s2_boss_neo(s2: Node) -> Node:
	var neo: Node = find_node_with_method(s2, "is_hostile")
	if neo != null:
		return neo
	var rs: Variant = s2.get("run_state")
	var md: Variant = s2.get("mission_data")
	if rs is RunState:
		var dur: float = float(md.get("duration_sec")) if md != null else 105.0
		for t: float in [dur * 0.5, dur * 0.85, dur + 1.0]:
			(rs as RunState).elapsed_time = maxf((rs as RunState).elapsed_time, t)
			await step_physics_frames(3)
			neo = find_node_with_method(s2, "is_hostile")
			if neo != null:
				return neo
	return null


func ensure_s2_greaves(s2: Node) -> Node:
	var greaves: Node = find_node_by_scene_fragment(s2, "s2_slim_greaves")
	if greaves != null:
		return greaves
	var rs: Variant = s2.get("run_state")
	var md: Variant = s2.get("mission_data")
	if rs is RunState:
		var spawn_t: float = float(md.get("antenna_spawn_time")) if md != null else 35.0
		(rs as RunState).elapsed_time = maxf((rs as RunState).elapsed_time, spawn_t + 1.0)
		(rs as RunState).kills = maxi((rs as RunState).kills, 35)
		await step_physics_frames(3)
		greaves = find_node_by_scene_fragment(s2, "s2_slim_greaves")
	return greaves


func collect_s2_greaves_in_mission(s2: Node) -> bool:
	var greaves: Node = await ensure_s2_greaves(s2)
	if greaves == null:
		return false
	var sam_node: Node2D = s2.get("sam") as Node2D
	if sam_node == null:
		return false
	if greaves is Node2D:
		(greaves as Node2D).global_position = sam_node.global_position
	await step_physics_frames(4)
	var pm: CanvasLayer = s2.get("_perm_modal") as CanvasLayer
	if pm != null and pm.visible:
		InputSim.tap_action_event(get_tree(), "confirm")
		await step_process_frames(2)
	var sc: CanvasLayer = s2.get("_item_showcase") as CanvasLayer
	if sc != null and sc.visible:
		InputSim.tap_action_event(get_tree(), "confirm")
		await step_process_frames(2)
	return CampaignProgress.has_permanent_upgrade("perm_s2_slim_design")


func advance_neo_dialogue_with_confirm(dlg_box: CanvasLayer) -> void:
	var safety: int = 0
	while is_instance_valid(dlg_box) and dlg_box.visible and safety < 20:
		InputSim.tap_action_event(get_tree(), "confirm")
		await step_process_frames(2)
		safety += 1


func pass_samsung_quiz_if_active(mission: Node) -> void:
	var modal: CanvasLayer = mission.get("_level_up_modal") as CanvasLayer
	if modal != null and modal.visible and modal.has_method("is_in_quiz_phase") and bool(modal.call("is_in_quiz_phase")):
		var q: QuizQuestionData = modal.get("_current_question") as QuizQuestionData
		if q != null:
			modal.call("answer_quiz", q.correct_index)
			modal.call("_on_quiz_continue_pressed")


func dismiss_item_showcase_if_active(mission: Node) -> void:
	var sc: CanvasLayer = mission.get("_item_showcase") as CanvasLayer
	if sc != null and sc.visible and sc.has_method("dismiss"):
		sc.call("dismiss")
