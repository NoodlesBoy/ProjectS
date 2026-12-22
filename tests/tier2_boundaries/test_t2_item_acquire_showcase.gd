extends TestBase


func test_item_acquire_sfx_registered_in_audio_manager() -> void:
	var clips: Dictionary = AudioManager.get("_clips") as Dictionary
	assert_true(clips.has("item_acquire_rise"), "AudioManager must register item_acquire_rise SFX")
	assert_true(clips.has("item_evolve_pulse"), "AudioManager must register item_evolve_pulse SFX")
	assert_true(clips.has("item_acquire_fanfare"), "AudioManager must register item_acquire_fanfare SFX")
	assert_true(ResourceLoader.exists("res://assets/sprites/sam_portrait.png"), "Sam bust portrait must exist")
	assert_true(ResourceLoader.exists("res://assets/sprites/item_galaxy_s2.png"), "Galaxy S2 phone sprite must exist")
	assert_true(ResourceLoader.exists("res://assets/sprites/item_s1_antenna.png"), "S1 Antenna evolved sprite must exist")


func test_galaxy_s1_pickup_triggers_glowing_showcase_then_alarm_dialogue() -> void:
	var s1 := mount_scene("res://missions/s1_rd_center.tscn") as S1RdCenterMission
	await step_physics_frames(2)

	# Dismiss Awakening Splash -> approach KCC -> close dialogue -> Galaxy S1 spawns
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(2)
	s1.call("_on_kcc_approached")
	await step_process_frames(2)
	var dlg: CanvasLayer = s1.get("_dialogue_box") as CanvasLayer
	await advance_neo_dialogue_with_confirm(dlg)
	await step_process_frames(2)

	# Collect Galaxy S1 -> ItemAcquireShowcase opens and pauses game
	s1.call("_on_galaxy_s1_collected")
	await step_process_frames(2)
	var sc: CanvasLayer = s1.get("_item_showcase") as CanvasLayer
	assert_not_null(sc)
	assert_true(sc.visible, "ItemAcquireShowcase must open when picking up Galaxy S1")
	assert_true(get_tree().paused, "Game must pause during item acquire showcase")
	assert_eq(str(s1.get("_active_modal")), "item_showcase")

	# Dismiss showcase -> chains cleanly into KCC alarm dialogue
	InputSim.tap_action_event(get_tree(), "confirm")
	await step_process_frames(2)
	assert_false(sc.visible)
	assert_true(dlg.visible, "KCC alarm dialogue must follow Galaxy S1 showcase")
