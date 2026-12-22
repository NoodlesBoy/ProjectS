extends TestBase

## Tests for Batch 1 Weapons, Passives, Mastery Upgrades, Weapon Evolution (CORE-EVO),
## Gold Scraper, Thruster Boots, Soul Eater stacking, and HUD ULT badge rendering.


func _spawn_sam_with_run_state(seed_val: int = 1001) -> Array:
	var rs := RunState.new()
	rs.reset_for_mission("s3", seed_val)
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	assert_not_null(sam)
	sam.global_position = Vector2.ZERO
	sam.setup(rs, Vector2(1024.0, 720.0))
	return [sam, rs]


func _spawn_enemy(enemy_id: String, pos: Vector2, target: Node2D) -> EnemyBase:
	var data := CampaignCatalog.get_enemy(enemy_id)
	assert_not_null(data)
	var enemy := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	assert_not_null(enemy)
	enemy.global_position = pos
	enemy.setup(data, target)
	return enemy


func _collect_slot_badge_texts(slot: Control) -> Array[String]:
	var out: Array[String] = []
	for child: Node in slot.get_children():
		if child is Label:
			out.append((child as Label).text)
		else:
			for grand: Node in child.get_children():
				if grand is Label:
					out.append((grand as Label).text)
	return out


func test_batch1_resources_and_evolution_icons_exist() -> void:
	var batch1_ids: Array[String] = [
		"upg_plasma_axe",
		"upg_signal_pillar",
		"upg_laser_knife",
		"upg_arc_lightning",
		"upg_gold_scraper",
		"upg_thruster_boots",
		"upg_crowbar_mastery",
		"upg_s_beam_mastery",
	]
	for uid: String in batch1_ids:
		var u: RunUpgradeData = CampaignCatalog.get_run_upgrade(uid)
		assert_not_null(u, "Missing RunUpgradeData for %s" % uid)
		assert_true(ResourceLoader.exists(u.icon_path), "Missing icon texture for %s: %s" % [uid, u.icon_path])

	assert_eq(RunState.EVOLUTION_RECIPES.size(), 10, "Expected 10 Batch 1 evolution recipes")
	for recipe: Dictionary in RunState.EVOLUTION_RECIPES:
		var evo_id: String = str(recipe.get("ult_id", ""))
		var icon_path: String = str(recipe.get("icon_path", ""))
		assert_true(ResourceLoader.exists(icon_path), "Missing evolution icon for %s: %s" % [evo_id, icon_path])

	assert_true(ResourceLoader.exists("res://assets/vfx/weapon_vfx_atlas.png"), "Missing unified weapon VFX atlas")
	var vfx_tex := load("res://assets/vfx/weapon_vfx_atlas.png") as Texture2D
	assert_not_null(vfx_tex)
	assert_eq(vfx_tex.get_size(), Vector2(256, 640), "Weapon VFX atlas must be 256x640 (4 frames x 10 weapons)")


func _has_eligible_evo(rs: RunState, ult_id: String) -> bool:
	for rec: Dictionary in rs.get_eligible_evolutions():
		if str(rec.get("ult_id", "")) == ult_id:
			return true
	return false


func test_mastery_exempt_from_extra_weapon_slots_and_new_weapons_count() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s3", 1002)
	rs.active_weapon_ids = ["weapon_crowbar", "weapon_s_beam"]

	# Starter run with both weapon_crowbar + weapon_s_beam has 2 weapon slots.
	assert_eq(rs.get_weapon_slot_count(), 2)

	# Adding starter mastery must NOT increase weapon slot count.
	rs.apply_run_upgrade("upg_crowbar_mastery")
	assert_eq(rs.get_weapon_slot_count(), 2, "Starter masteries must not double-count weapon slots")

	# Adding 4 Batch 1 active weapons brings weapon slots to 6 (MAX_WEAPON_SLOTS).
	for wid: String in ["upg_plasma_axe", "upg_signal_pillar", "upg_laser_knife", "upg_arc_lightning"]:
		rs.apply_run_upgrade(wid)
	assert_eq(rs.get_weapon_slot_count(), RunState.MAX_WEAPON_SLOTS)

	# Gold scraper and thruster boots count toward passive slots.
	rs.apply_run_upgrade("upg_gold_scraper")
	rs.apply_run_upgrade("upg_thruster_boots")
	assert_eq(rs.get_passive_slot_count(), 2)


func test_weapon_evolution_eligibility_zero_extra_slots_and_stat_effects() -> void:
	var rs := RunState.new()
	rs.reset_for_mission("s1", 1003)

	# Crowbar evolution requires upg_crowbar_mastery Lv4+ + upg_crowbar_cleave Lv1.
	for _i in range(5):
		rs.apply_run_upgrade("upg_crowbar_mastery")
	assert_false(_has_eligible_evo(rs, "ult_crowbar"), "Cannot evolve without passive catalyst")
	rs.apply_run_upgrade("upg_crowbar_cleave")
	assert_true(_has_eligible_evo(rs, "ult_crowbar"), "ult_crowbar should be eligible")

	var slots_before: int = rs.get_weapon_slot_count()
	var evo_recipe: Dictionary = rs.evolve_weapon("ult_crowbar")
	assert_false(evo_recipe.is_empty(), "evolve_weapon should return recipe")
	assert_true(rs.is_evolved("ult_crowbar"))
	var base_evo: Dictionary = rs.get_evolution_for_base("weapon_crowbar")
	assert_eq(str(base_evo.get("ult_id", "")), "ult_crowbar")
	assert_eq(rs.get_weapon_slot_count(), slots_before, "Evolution must take 0 extra weapon slots")
	assert_false(_has_eligible_evo(rs, "ult_crowbar"), "Already evolved weapon must not re-trigger")

	# Gold scraper multiplier: Lv3 -> +36% gold gain.
	for _i in range(3):
		rs.apply_run_upgrade("upg_gold_scraper")
	var stats: Dictionary = rs.get_computed_stats()
	assert_almost_eq(float(stats.get("gold_gain_multiplier", 1.0)), 1.36, 0.01)
	var gained: int = rs.add_gold(100)
	assert_eq(gained, 136)
	assert_eq(rs.gold, 136)

	# Soul Eater healing bonus only stacks when ult_emp_aura is evolved (+1.0 per 60 HP healed, capped at 60.0).
	rs.record_soul_eater_heal(60.0)
	assert_almost_eq(rs.soul_eater_bonus, 0.0, 0.001)
	for _i in range(5):
		rs.apply_run_upgrade("upg_emp_aura")
	rs.apply_run_upgrade("upg_emergency_repair")
	rs.evolve_weapon("ult_emp_aura")
	rs.record_soul_eater_heal(60.0)
	assert_almost_eq(rs.soul_eater_bonus, 1.0, 0.001)
	rs.record_soul_eater_heal(4000.0)
	assert_almost_eq(rs.soul_eater_bonus, 60.0, 0.001, "Soul Eater bonus must cap at 60.0")


func test_game_hud_displays_ult_badge_for_evolved_weapons() -> void:
	var hud := mount_scene("res://ui/hud/game_hud.tscn") as CanvasLayer
	assert_not_null(hud)
	await step_process_frames(2)

	var summary: Array[Dictionary] = [
		{
			"id": "weapon_crowbar",
			"name": "Xà Beng Hồ Quang Phá Giáp",
			"icon_path": "res://assets/icons/ult_crowbar.png",
			"level": 5,
			"is_evolved": true,
			"category": "weapon",
		},
		{
			"id": "upg_gold_scraper",
			"name": "Chip Đào Vàng",
			"icon_path": "res://assets/icons/upg_gold_scraper.png",
			"level": 2,
			"is_evolved": false,
			"category": "utility",
		},
	]
	hud.call("update_upgrades", summary)
	await step_process_frames(1)

	var grid := hud.get_node("%ItemIconsGrid") as GridContainer
	assert_not_null(grid)
	var slot0 := grid.get_child(0) as Control
	assert_not_null(slot0)
	assert_true(_collect_slot_badge_texts(slot0).has("ULT"), "Evolved weapon must show 'ULT' badge")


func test_batch1_weapons_and_evolutions_execute_cleanly_in_combat() -> void:
	var spawned: Array = _spawn_sam_with_run_state(1004)
	var sam: SamPlayer = spawned[0]
	var rs: RunState = spawned[1]

	for wid: String in ["upg_plasma_axe", "upg_signal_pillar", "upg_laser_knife", "upg_arc_lightning"]:
		for _i in range(5):
			rs.apply_run_upgrade(wid)
	for pid: String in ["upg_crowbar_cleave", "upg_s_beam_arc", "upg_wideband_emitter", "upg_hyperthread_bus", "upg_overvolt_core", "upg_accelerator_rail"]:
		rs.apply_run_upgrade(pid)
	for evo_id: String in ["ult_plasma_axe", "ult_signal_pillar", "ult_laser_knife", "ult_arc_lightning"]:
		rs.evolve_weapon(evo_id)
	sam.invalidate_stats_cache()

	var enemy := _spawn_enemy("enemy_drone_chaser", Vector2(110.0, 0.0), sam)
	var start_hp: float = enemy.hp
	await step_physics_frames(90)
	assert_true(
		not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.hp < start_hp,
		"Batch 1 evolved weapons should damage or defeat nearby enemies"
	)


func test_chest_open_modal_ultimate_rainbow_no_suffix() -> void:
	var modal := mount_scene("res://ui/hud/chest_open_modal.tscn") as ChestOpenModal
	assert_not_null(modal)
	var rewards: Array[Dictionary] = [{
		"name": "Xà Beng Hồ Quang Phá Giáp",
		"icon_path": "res://assets/icons/ult_crowbar.png",
		"rarity": 4,
		"is_ultimate": true,
		"level_text": "",
	}]
	modal.open_chest(rewards)
	modal.call("_trigger_reveal")
	await step_process_frames(2)

	var box := modal.get_node("%RewardsBox") as VBoxContainer
	assert_not_null(box)
	assert_eq(box.get_child_count(), 1)
	var row := box.get_child(0) as HBoxContainer
	var lbl := row.get_child(1) as Label
	assert_eq(lbl.text, L10n.t("Xà Beng Hồ Quang Phá Giáp"), "Ultimate reward must not show () suffix")
	assert_not_null(lbl.material, "Ultimate reward must apply rainbow ShaderMaterial")


func test_vfx_style_toggle_and_neon_vfx_layer_pool() -> void:
	CampaignProgress.update_settings({"vfx_style": "neon"})
	assert_eq(CampaignProgress.get_vfx_style(), "neon")
	CampaignProgress.update_settings({"vfx_style": "sprite"})
	assert_eq(CampaignProgress.get_vfx_style(), "sprite")
	CampaignProgress.update_settings({"vfx_style": "pixelfx"})
	assert_eq(CampaignProgress.get_vfx_style(), "pixelfx")
	for effect_id: String in PixelFxLibrary.SPECS.keys():
		assert_not_null(PixelFxLibrary.get_texture(effect_id), "PixelFX texture must load: %s" % effect_id)
	CampaignProgress.update_settings({"vfx_style": "invalid_mode"})
	assert_eq(CampaignProgress.get_vfx_style(), "pixelfx")

	var layer := NeonVfxLayer.new()
	add_child(layer)
	await step_process_frames(1)
	assert_not_null(layer.glow_tex, "NeonVfxLayer must synthesize procedural radial glow texture")
	layer.spawn_explosion(Vector2(50, 50), 32.0)
	layer.spawn_shockwave(Vector2(20, 20), 24.0)
	await step_process_frames(3)
	layer.queue_free()


func test_neo_titan_contact_shadow_and_lighting_guards() -> void:
	var host := Node2D.new()
	add_child(host)
	var shadow := ContactShadow.attach(host, 18.0, 8.0, 14.0, 0.45)
	assert_not_null(shadow, "ContactShadow must attach to Node2D")
	assert_eq(ContactShadow.attach(host, 20.0, 9.0, 14.0, 0.45), shadow, "ContactShadow.attach must be idempotent")

	var lighting := NeoTitanLighting.new()
	host.add_child(lighting)
	var p_light := NeoTitanLighting.attach_point_light(host, Color(0.4, 0.9, 1.0, 1.0), 160.0, 0.7)
	assert_not_null(p_light, "NeoTitanLighting must attach PointLight2D")
	assert_not_null(p_light.texture, "PointLight2D must have cached radial texture")

	CampaignProgress.update_settings({"reduce_flash": true})
	assert_false(NeoTitanLighting.trigger_hit_stop(get_tree(), 0.02, 0.2), "Hit-stop must respect reduce_flash")
	CampaignProgress.update_settings({"reduce_flash": false, "reduce_shake": false})
	NeoTitanLighting.reset_hit_stop()
	assert_almost_eq(Engine.time_scale, 1.0, 0.001)
	host.queue_free()


func test_l10n_default_en_vi_ko_and_flags() -> void:
	L10n.test_language_override = ""
	assert_eq(str(CampaignProgress.DEFAULT_SETTINGS.get("language", "")), "en", "Default language in DEFAULT_SETTINGS must be English (en)")
	L10n.set_language("en")
	assert_eq(L10n.get_language(), "en", "Language must switch to English (en)")
	assert_ne(L10n.t("Chơi mới"), "Chơi mới", "English translation must be active")
	L10n.set_language("vi")
	assert_eq(L10n.t("Chơi mới"), "Chơi mới", "Vietnamese must return original text")
	L10n.set_language("ko")
	assert_ne(L10n.t("Chơi mới"), "Chơi mới", "Korean translation must return Hangul text")
	for code: String in ["en", "vi", "ko"]:
		assert_not_null(L10n.get_flag_texture(code), "Flag texture must exist for %s" % code)
	L10n.set_language("en")
	var mm := mount_scene("res://ui/menus/main_menu.tscn")
	assert_not_null(mm)
	await step_process_frames(2)
	var flag_btn := mm.find_child("LanguageFlagButton", true, false) as Button
	assert_not_null(flag_btn, "MainMenu must render LanguageFlagButton")
	assert_not_null(flag_btn.icon, "LanguageFlagButton must display active flag icon")
	assert_true(flag_btn.text.contains("EN"), "LanguageFlagButton must show EN when English is active")
	for code: String in ["en", "vi", "ko"]:
		assert_not_null(mm.find_child("LangOption_%s" % code, true, false), "MainMenu must have flag option for %s" % code)
