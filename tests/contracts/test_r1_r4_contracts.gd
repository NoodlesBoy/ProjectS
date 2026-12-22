extends TestBase

## R1-R4 Acceptance & Regression Contract Suite
## Black-box verification for:
## - R1: Removal of Dash/Parry mechanics & replacement of S6/S7 stat modifiers
## - R2: LDR 2D glow gating (NeonVfxLayer) & Sam NeoPointLight.energy == 0.0
## - R3: Held S-Beam / S-Pen sprite sheet proportions + weapon/ally slash visual scale caps
## - R4: 165 FPS / VSync off / zero jitter / physics-interpolated Camera2D / SpatialGrid.query_radius_into()

const HELD_CROWBAR_PATH := "res://assets/sprites/weapon_held_crowbar_sheet.png"
const HELD_S_BEAM_PATH := "res://assets/sprites/weapon_held_s_beam_sheet.png"
const HELD_S_PEN_PATH := "res://assets/sprites/weapon_held_s_pen_sheet.png"

const KNOWN_PERM_STAT_MOD_KEYS: Array[String] = [
	"max_hp_flat", "max_hp_pct",
	"move_speed_flat", "move_speed_pct",
	"armor_flat",
	"pickup_radius_flat", "pickup_radius_pct",
	"attack_speed_pct",
	"damage_pct",
	"knockback_pct",
	"cooldown_reduction_pct",
	"arc_deg_flat",
	"range_pct",
	"hp_regen_flat",
	"extra_strikes",
	"cleave_level",
	"execute_haste_pct",
	"camera_zoom_out",
	"crit_chance_pct",
	"crit_damage_pct",
	"s_beam_damage_pct",
	"s_beam_cooldown_reduction_pct",
	"s_beam_arc_deg_flat",
	"s_beam_range_pct",
	"gold_gain_pct",
	"crowbar_damage_pct",
	"crowbar_range_pct",
	"xp_gain_pct",
	"duration_pct",
	"projectile_speed_pct",
	"revivals",
	"luck_pct",
	"invuln_bonus_sec",
	"retaliation_pct",
	"curse_pct",
	"combo_shot_unlocked",
	"night_vision",
	"titanium_shield",
	"epoch_unlocked",
	"sam_armor_tier",
	"unlock_world_color",
	"unlock_weapon_s_beam",
	"unlock_weapon_s_pen",
	"unlock_weapon_drone"
]


class DummyCombatTarget extends Node2D:
	var hp: float = 1000.0
	var collision_radius: float = 16.0
	var hits_taken: int = 0
	var total_damage_taken: float = 0.0

	func is_alive() -> bool:
		return hp > 0.0

	func take_damage(dmg: float, _kb: Vector2 = Vector2.ZERO) -> bool:
		hits_taken += 1
		total_damage_taken += dmg
		hp -= dmg
		return hp <= 0.0


# ---------------------------------------------------------------------------
# R1 Contracts: Dash & Parry completely removed; S6/S7 grant replacement stats
# ---------------------------------------------------------------------------

func test_r1_all_18_permanent_upgrades_valid_and_no_parry_or_airdash() -> void:
	assert_eq(CampaignCatalog.PERM_UPGRADE_RESOURCE_PATHS.size(), 18, "Must have exactly 18 permanent upgrades")

	for path: String in CampaignCatalog.PERM_UPGRADE_RESOURCE_PATHS:
		assert_true(ResourceLoader.exists(path), "Missing permanent upgrade resource: %s" % path)
		var perm := load(path) as PermanentUpgradeData
		assert_not_null(perm, "Failed to load PermanentUpgradeData: %s" % path)
		if perm == null:
			continue

		assert_false(perm.stat_modifiers.has("parry_unlocked"), "%s must not define parry_unlocked" % perm.id)
		assert_false(perm.stat_modifiers.has("airdash_unlocked"), "%s must not define airdash_unlocked" % perm.id)
		assert_lte(float(perm.stat_modifiers.get("parry_unlocked", 0.0)), 0.0, "%s parry_unlocked must not be > 0" % perm.id)
		assert_lte(float(perm.stat_modifiers.get("airdash_unlocked", 0.0)), 0.0, "%s airdash_unlocked must not be > 0" % perm.id)

		for key_var: Variant in perm.stat_modifiers.keys():
			var key := str(key_var)
			assert_true(
				KNOWN_PERM_STAT_MOD_KEYS.has(key),
				"%s has unknown or removed stat modifier '%s'" % [perm.id, key]
			)


func test_r1_stat_calculator_excludes_parry_and_airdash() -> void:
	assert_false(StatCalculator.DEFAULT_BASE_STATS.has("parry_unlocked"), "DEFAULT_BASE_STATS must not contain parry_unlocked")
	assert_false(StatCalculator.DEFAULT_BASE_STATS.has("airdash_unlocked"), "DEFAULT_BASE_STATS must not contain airdash_unlocked")

	var computed_default := StatCalculator.compute({}, {}, {})
	assert_false(computed_default.has("parry_unlocked"), "Computed stats must not contain parry_unlocked")
	assert_false(computed_default.has("airdash_unlocked"), "Computed stats must not contain airdash_unlocked")

	var computed_injected := StatCalculator.compute({}, {"parry_unlocked": 1.0, "airdash_unlocked": 1.0}, {})
	assert_false(computed_injected.has("parry_unlocked"), "Computed stats must ignore injected parry_unlocked")
	assert_false(computed_injected.has("airdash_unlocked"), "Computed stats must ignore injected airdash_unlocked")


func test_r1_project_input_lacks_dash_and_parry() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://project.godot"), OK)
	assert_false(cfg.has_section_key("input", "dash"), "project.godot [input] must not define 'dash'")
	assert_false(cfg.has_section_key("input", "parry"), "project.godot [input] must not define 'parry'")


func test_r1_sam_player_and_touch_joystick_lack_dash_and_parry() -> void:
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	assert_not_null(sam)
	await step_process_frames(1)

	assert_false(sam.has_method("trigger_dash"), "SamPlayer must not expose trigger_dash()")
	assert_false(sam.has_method("trigger_parry"), "SamPlayer must not expose trigger_parry()")
	assert_false(sam.has_signal("dash_triggered"), "SamPlayer must not declare dash_triggered")
	assert_false(sam.has_signal("parry_triggered"), "SamPlayer must not declare parry_triggered")

	var states: Dictionary = sam.get_defense_skill_states()
	for k_var: Variant in states.keys():
		var k := str(k_var)
		assert_false(k.begins_with("parry_"), "Defense skill states must not include '%s'" % k)
		assert_false(k.begins_with("airdash_"), "Defense skill states must not include '%s'" % k)
		assert_false(k.begins_with("dash_"), "Defense skill states must not include '%s'" % k)
		assert_false(k.begins_with("privacy_"), "Defense skill states must not include '%s'" % k)

	for preserved_key: String in [
		"titanium_unlocked", "titanium_cd", "titanium_max_cd",
		"night_vision"
	]:
		assert_true(states.has(preserved_key), "Defense skill states must preserve '%s'" % preserved_key)

	var tj := mount_node(TouchJoystick.new()) as TouchJoystick
	assert_not_null(tj)
	await step_process_frames(1)
	assert_false(tj.has_signal("dash_pressed"), "TouchJoystick must not declare dash_pressed")
	assert_false(tj.has_signal("parry_pressed"), "TouchJoystick must not declare parry_pressed")


func test_r1_s6_and_s7_permanent_upgrades_grant_replacement_stats() -> void:
	var base := StatCalculator.compute({}, {}, {})

	var p6 := CampaignCatalog.get_permanent_upgrade("perm_s6_curved_display")
	assert_not_null(p6)
	for req_key: String in ["arc_deg_flat", "armor_flat", "max_hp_flat", "range_pct"]:
		assert_gt(float(p6.stat_modifiers.get(req_key, 0.0)), 0.0, "perm_s6_curved_display must grant %s > 0" % req_key)
	var s6_stats := StatCalculator.compute({}, p6.stat_modifiers, {})
	assert_gt(float(s6_stats["arc_bonus_deg"]), float(base["arc_bonus_deg"]))
	assert_gt(float(s6_stats["armor"]), float(base["armor"]))
	assert_gt(float(s6_stats["max_hp"]), float(base["max_hp"]))
	assert_gt(float(s6_stats["range_multiplier"]), float(base["range_multiplier"]))

	var p7 := CampaignCatalog.get_permanent_upgrade("perm_s7_dual_pixel")
	assert_not_null(p7)
	for req_key: String in ["attack_speed_pct", "move_speed_pct", "crit_chance_pct", "invuln_bonus_sec"]:
		assert_gt(float(p7.stat_modifiers.get(req_key, 0.0)), 0.0, "perm_s7_dual_pixel must grant %s > 0" % req_key)
	var s7_stats := StatCalculator.compute({}, p7.stat_modifiers, {})
	assert_gt(float(s7_stats["attack_speed"]), float(base["attack_speed"]))
	assert_gt(float(s7_stats["move_speed"]), float(base["move_speed"]))
	assert_gt(float(s7_stats["crit_chance"]), float(base["crit_chance"]))
	assert_gt(float(s7_stats["invuln_bonus_sec"]), float(base["invuln_bonus_sec"]))


# ---------------------------------------------------------------------------
# R2 Contracts: LDR 2D glow gating & Sam NeoPointLight energy == 0.0
# ---------------------------------------------------------------------------

func test_r2_neon_vfx_layer_disables_glow_in_ldr_pixelfx_mode() -> void:
	CampaignProgress.update_settings({"vfx_style": "pixelfx"})
	var vp := get_viewport()
	assert_not_null(vp)
	assert_false(vp.use_hdr_2d, "Viewport must default to LDR (use_hdr_2d == false)")

	var vfx := mount_node(NeonVfxLayer.new()) as NeonVfxLayer
	assert_not_null(vfx)
	await step_process_frames(2)

	var env := vfx.get("_env") as Environment
	assert_not_null(env, "NeonVfxLayer must initialize _env")
	if env != null:
		assert_false(env.glow_enabled, "NeonVfxLayer _env.glow_enabled must be false in LDR pixelfx mode")


func test_r2_sam_nightography_keeps_neo_point_light_energy_zero() -> void:
	CampaignProgress.claim_permanent_upgrade("perm_s23_nightography", "evt_r2_nightography")
	var rs := RunState.new()
	rs.reset_for_mission("s23", 1)

	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	assert_not_null(sam)
	sam.setup(rs, Vector2(1000.0, 1000.0))
	sam.set_nightography_active(true)
	sam.call("_update_nightography_aura")
	await step_process_frames(2)

	var pt := sam.get_node_or_null("NeoPointLight") as PointLight2D
	assert_not_null(pt, "SamPlayer must have NeoPointLight")
	if pt != null:
		assert_almost_eq(pt.energy, 0.0, 0.0001, "NeoPointLight.energy must stay 0.0 even with perm_s23_nightography active")


# ---------------------------------------------------------------------------
# R3 Contracts: Held weapon sheet framing & proportional slash VFX caps
# ---------------------------------------------------------------------------

func _measure_sheet_metrics(res_path: String) -> Dictionary:
	var abs_path := ProjectSettings.globalize_path(res_path)
	var img := Image.load_from_file(abs_path)
	var cols: int = 8
	var rows: int = 3
	var cell_w: int = 480
	var cell_h: int = 480
	var non_empty_frames: int = 0
	var min_edge_margin: int = 999999
	var max_diag: float = 0.0

	if img == null:
		return {"valid": false}

	for r: int in range(rows):
		for c: int in range(cols):
			var ox: int = c * cell_w
			var oy: int = r * cell_h
			var min_x: int = cell_w
			var min_y: int = cell_h
			var max_x: int = -1
			var max_y: int = -1
			for y: int in range(cell_h):
				for x: int in range(cell_w):
					if img.get_pixel(ox + x, oy + y).a > 0.05:
						if x < min_x:
							min_x = x
						if y < min_y:
							min_y = y
						if x > max_x:
							max_x = x
						if y > max_y:
							max_y = y
			if max_x >= min_x and max_y >= min_y:
				non_empty_frames += 1
				var margin_l: int = min_x
				var margin_t: int = min_y
				var margin_r: int = (cell_w - 1) - max_x
				var margin_b: int = (cell_h - 1) - max_y
				var frame_min_margin: int = mini(mini(margin_l, margin_t), mini(margin_r, margin_b))
				if frame_min_margin < min_edge_margin:
					min_edge_margin = frame_min_margin
				var bw: float = float(max_x - min_x + 1)
				var bh: float = float(max_y - min_y + 1)
				var diag: float = sqrt(bw * bw + bh * bh)
				if diag > max_diag:
					max_diag = diag

	return {
		"valid": true,
		"width": img.get_width(),
		"height": img.get_height(),
		"non_empty_frames": non_empty_frames,
		"min_edge_margin": min_edge_margin,
		"max_diag": max_diag
	}


func test_r3_held_s_beam_and_s_pen_sheets_dimensions_mipmaps_and_proportions() -> void:
	var crowbar_m := _measure_sheet_metrics(HELD_CROWBAR_PATH)
	assert_true(bool(crowbar_m.get("valid", false)))
	var crowbar_diag: float = float(crowbar_m.get("max_diag", 0.0))
	assert_gt(crowbar_diag, 0.0)

	for sheet_path: String in [HELD_S_BEAM_PATH, HELD_S_PEN_PATH]:
		assert_true(ResourceLoader.exists(sheet_path), "Missing held weapon sheet: %s" % sheet_path)
		var imp := ConfigFile.new()
		assert_eq(imp.load(sheet_path + ".import"), OK, "Missing .import for %s" % sheet_path)
		assert_eq(bool(imp.get_value("params", "mipmaps/generate", false)), true, "%s must enable mipmaps/generate=true" % sheet_path)

		var m := _measure_sheet_metrics(sheet_path)
		assert_true(bool(m.get("valid", false)), "Failed to load image pixels: %s" % sheet_path)
		assert_eq(int(m.get("width", 0)), 3840, "%s width must be 3840" % sheet_path)
		assert_eq(int(m.get("height", 0)), 1440, "%s height must be 1440" % sheet_path)
		assert_gt(int(m.get("non_empty_frames", 0)), 0, "%s must have non-empty frames" % sheet_path)
		assert_gte(int(m.get("min_edge_margin", 0)), 18, "%s held frames must keep >= 18px margin inside 480x480 cells" % sheet_path)
		assert_lte(float(m.get("max_diag", 0.0)), crowbar_diag * 1.45, "%s frame diagonal must stay proportional to Crowbar" % sheet_path)


func _find_max_slash_sprite_px(root: Node) -> float:
	var best: float = 0.0
	for child: Node in root.get_children():
		if child is Sprite2D:
			var spr := child as Sprite2D
			if spr.texture != null:
				var base_w: float = spr.region_rect.size.x if spr.region_enabled else (float(spr.texture.get_width()) / float(maxi(1, spr.hframes)))
				var base_h: float = spr.region_rect.size.y if spr.region_enabled else (float(spr.texture.get_height()) / float(maxi(1, spr.vframes)))
				var rendered: float = maxf(base_w * absf(spr.scale.x), base_h * absf(spr.scale.y))
				if rendered > best:
					best = rendered
		var nested: float = _find_max_slash_sprite_px(child)
		if nested > best:
			best = nested
	return best


func test_r3_s_beam_s_pen_and_neo_ally_cap_slash_visuals_while_preserving_reach() -> void:
	CampaignProgress.update_settings({"vfx_style": "sprite"})
	CampaignProgress.claim_permanent_upgrade("perm_s3_s_beam", "evt_r3_s_beam")
	CampaignProgress.claim_permanent_upgrade("perm_s21_s_pen", "evt_r3_s_pen")

	var rs := RunState.new()
	rs.reset_for_mission("s21", 42)
	rs.unlock_weapon("weapon_s_beam")
	rs.unlock_weapon("weapon_s_pen")
	rs.temp_modifiers["range_pct"] = 1.5 # 2.5x range_multiplier

	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	assert_not_null(sam)
	sam.setup(rs, Vector2(1000.0, 1000.0))
	sam.global_position = Vector2.ZERO
	await step_process_frames(1)

	# 1. SBeamWeapon: sweep_range = 104 * 2.5 = 260px -> hits target at 235px, visual capped <= 280px
	var s_beam_target := mount_node(DummyCombatTarget.new()) as DummyCombatTarget
	s_beam_target.global_position = Vector2(235.0, 0.0)
	s_beam_target.add_to_group("enemies")
	var s_beam := sam.get_node_or_null("SBeamWeapon") as SBeamWeapon
	assert_not_null(s_beam)
	s_beam.attacks_enabled = true
	s_beam.call("_execute_sweep", Vector2.RIGHT, rs.get_computed_stats())
	await step_process_frames(1)
	assert_gt(s_beam_target.hits_taken, 0, "SBeamWeapon must preserve gameplay hitbox reach at 2.5x range_multiplier")
	var s_beam_vis_px: float = _find_max_slash_sprite_px(s_beam)
	assert_gt(s_beam_vis_px, 0.0, "SBeamWeapon must spawn slash sprite in sprite mode")
	assert_lte(s_beam_vis_px, 280.0, "SBeamWeapon slash visual width must be capped proportionally")
	s_beam_target.remove_from_group("enemies")
	s_beam_target.queue_free()
	_mounted_nodes.erase(s_beam_target)
	await step_process_frames(1)

	# 2. SPenWeapon: telekinetic reach = 340 * 0.68 * 2.5 = 578px -> hits target at 500px, visual capped <= 280px
	var s_pen_target := mount_node(DummyCombatTarget.new()) as DummyCombatTarget
	s_pen_target.global_position = Vector2(500.0, 0.0)
	s_pen_target.add_to_group("enemies")
	var s_pen := sam.get_node_or_null("SPenWeapon") as SPenWeapon
	assert_not_null(s_pen)
	s_pen.attacks_enabled = true
	s_pen.call("_trigger_telekinetic_slash", Vector2.RIGHT, rs.get_computed_stats(), 1.55)
	await step_process_frames(1)
	assert_gt(s_pen_target.hits_taken, 0, "SPenWeapon telekinetic slash must preserve gameplay hitbox reach")
	var s_pen_vis_px: float = _find_max_slash_sprite_px(s_pen)
	assert_gt(s_pen_vis_px, 0.0, "SPenWeapon must spawn telekinetic slash sprite")
	assert_lte(s_pen_vis_px, 280.0, "SPenWeapon telekinetic slash visual width must be capped proportionally")
	s_pen_target.remove_from_group("enemies")
	s_pen_target.queue_free()
	_mounted_nodes.erase(s_pen_target)
	await step_process_frames(1)

	# 3. NeoAlly: power_level = 5 reach = 168px -> hits at 155px; power_level = 10 visual capped <= 220px
	var neo := mount_scene("res://actors/allies/neo_ally.tscn") as NeoAlly
	assert_not_null(neo)
	neo.global_position = Vector2.ZERO
	neo.setup(sam, null, rs, 5)
	var neo_target := mount_node(DummyCombatTarget.new()) as DummyCombatTarget
	neo_target.global_position = Vector2(155.0, 0.0)
	neo_target.add_to_group("enemies")
	neo.call("_perform_s_pen_slash", Vector2.RIGHT)
	await step_process_frames(1)
	assert_gt(neo_target.hits_taken, 0, "NeoAlly must preserve slash gameplay hitbox reach")

	neo.set_power_level(10)
	neo.call("_perform_s_pen_slash", Vector2.RIGHT)
	await step_process_frames(1)
	var neo_vis_px: float = _find_max_slash_sprite_px(neo)
	assert_gt(neo_vis_px, 0.0, "NeoAlly must spawn slash sprite")
	assert_lte(neo_vis_px, 220.0, "NeoAlly slash visual width must be capped proportionally")


# ---------------------------------------------------------------------------
# R4 Contracts: 165 FPS / VSync off / zero jitter / physics-interpolated Camera2D / SpatialGrid
# ---------------------------------------------------------------------------

func test_r4_project_settings_165fps_vsync_off_interpolation_and_aspect_keep() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://project.godot"), OK)
	assert_eq(int(cfg.get_value("application", "run/max_fps", 0)), 165, "application/run/max_fps must be 165")
	assert_eq(int(cfg.get_value("display", "window/vsync/vsync_mode", -1)), 0, "display/window/vsync/vsync_mode must be 0")
	assert_almost_eq(float(cfg.get_value("physics", "common/physics_jitter_fix", -1.0)), 0.0, 0.0001, "physics/common/physics_jitter_fix must be 0.0")
	assert_eq(bool(cfg.get_value("physics", "common/physics_interpolation", false)), true, "physics/common/physics_interpolation must be true")
	assert_eq(str(cfg.get_value("display", "window/stretch/aspect", "")), "keep", "display/window/stretch/aspect must be 'keep'")


func test_r4_sam_camera2d_uses_physics_interpolation_without_warning() -> void:
	assert_eq(bool(ProjectSettings.get_setting("physics/common/physics_interpolation", false)), true, "ProjectSettings physics_interpolation must be true")
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	assert_not_null(sam)
	await step_process_frames(1)
	assert_eq(get_errors().size(), 0, "Mounting sam.tscn with physics interpolation must emit zero engine errors/warnings")
	var cam := sam.get_node_or_null("Camera2D") as Camera2D
	assert_not_null(cam, "SamPlayer scene must contain Camera2D")
	if cam != null:
		assert_eq(cam.process_callback, Camera2D.CAMERA2D_PROCESS_PHYSICS, "Sam Camera2D must use CAMERA2D_PROCESS_PHYSICS with physics interpolation")


func test_r4_spatial_grid_query_radius_into_matches_query_radius_and_reuses_buckets() -> void:
	var grid := SpatialGrid.new(96.0)
	assert_true(grid.has_method("query_radius_into"), "SpatialGrid must expose query_radius_into()")
	if not grid.has_method("query_radius_into"):
		return

	var pts: Array[Vector2] = [
		Vector2(10.0, 10.0),
		Vector2(45.0, 30.0),
		Vector2(110.0, 20.0),
		Vector2(180.0, 180.0),
		Vector2(-40.0, 60.0),
		Vector2(300.0, 300.0),
		Vector2(95.9, 95.9)
	]
	for i: int in range(pts.size()):
		grid.insert("item_%d" % i, pts[i])

	var expected: Array = grid.query_radius(Vector2(50.0, 50.0), 140.0)
	var out: Array = ["stale_entry"]
	grid.call("query_radius_into", Vector2(50.0, 50.0), 140.0, out)

	assert_false(out.has("stale_entry"), "query_radius_into() must clear existing elements in out array")
	assert_eq(out.size(), expected.size(), "query_radius_into() must match query_radius() count")
	for item: Variant in expected:
		assert_true(out.has(item), "query_radius_into() missing expected item: %s" % str(item))

	# Bucket reuse across clear()
	var single_grid := SpatialGrid.new(96.0)
	single_grid.insert("alpha", Vector2(12.0, 12.0))
	var cell_items_before: Variant = single_grid.get("_cell_items")
	assert_true(cell_items_before is Dictionary)
	var bucket_before: Variant = (cell_items_before as Dictionary).get(Vector2i(0, 0), null)
	assert_true(bucket_before is Array)

	single_grid.clear()
	assert_eq(single_grid.get_item_count(), 0)
	assert_true((bucket_before as Array).is_empty(), "SpatialGrid.clear() must clear bucket arrays in-place for reuse")

	single_grid.call("query_radius_into", Vector2.ZERO, 200.0, out)
	assert_true(out.is_empty(), "query_radius_into() after clear() must produce empty array")

	single_grid.insert("beta", Vector2(20.0, 20.0))
	var cell_items_after: Variant = single_grid.get("_cell_items")
	var bucket_after: Variant = (cell_items_after as Dictionary).get(Vector2i(0, 0), null)
	assert_true(is_same(bucket_before, bucket_after), "SpatialGrid must reuse bucket Array across clear() + insert()")
	single_grid.call("query_radius_into", Vector2(20.0, 20.0), 50.0, out)
	assert_eq(out, ["beta"])


func test_r1_s27_boss_phase_objective_i18n_en_and_ko() -> void:
	var key := "TRÙM CUỐI GIAI ĐOẠN %d — Kết hợp Khiên Titanium & Màn Hình Riêng Tư!"
	var l10n := get_node_or_null("/root/L10n")
	assert_not_null(l10n)
	if l10n == null:
		return

	l10n.set("test_language_override", "en")
	var en_str: String = L10n.t(key) % 2
	assert_false(en_str.contains("TRÙM CUỐI"), "EN S27 phase objective must not leak raw Vietnamese")
	assert_false(en_str.contains("Airdash"), "S27 phase objective must not mention removed Airdash")
	assert_true(en_str.contains("FINAL BOSS PHASE 2"), "EN S27 phase objective must translate phase 2")

	l10n.set("test_language_override", "ko")
	var ko_str: String = L10n.t(key) % 3
	assert_false(ko_str.contains("TRÙM CUỐI"), "KO S27 phase objective must not leak raw Vietnamese")
	assert_false(ko_str.contains("Airdash"), "KO S27 phase objective must not mention removed Airdash")
	assert_true(ko_str.contains("최종 보스 페이즈 3"), "KO S27 phase objective must translate phase 3")

	var s27 := mount_scene("res://missions/s27_liveevent_unpacked.tscn")
	assert_not_null(s27)
	await step_process_frames(2)

	for lang: String in ["en", "ko"]:
		l10n.set("test_language_override", lang)
		s27.call("_on_boss_phase_changed", 2)
		await step_process_frames(1)
		var obj_text := str(s27.get("_objective_text"))
		assert_false(obj_text.contains("TRÙM CUỐI"), "S27 _objective_text in '%s' must not leak raw Vietnamese" % lang)
		assert_false(obj_text.contains("Airdash"), "S27 _objective_text in '%s' must not mention Airdash" % lang)
		if lang == "en":
			assert_true(obj_text.contains("FINAL BOSS PHASE 2"), "S27 _objective_text must translate to EN on phase 2")
		else:
			assert_true(obj_text.contains("최종 보스 페이즈 2"), "S27 _objective_text must translate to KO on phase 2")

	l10n.set("test_language_override", "vi")


func test_r4_enemy_base_grid_collision_and_contact_shadow_hygiene() -> void:
	var sam := mount_scene("res://actors/sam/sam.tscn") as SamPlayer
	assert_not_null(sam)
	sam.global_position = Vector2(200.0, 0.0)
	await step_process_frames(1)

	var grid := SpatialGrid.new(96.0)
	var enemy := mount_scene("res://actors/enemies/enemy_base.tscn") as EnemyBase
	assert_not_null(enemy)
	var chaser: EnemyData = CampaignCatalog.get_enemy("enemy_drone_chaser")
	assert_not_null(chaser)

	var bounds_half := Vector2(220.0, 180.0)
	var obs := Rect2(40.0, -40.0, 60.0, 80.0)
	var obstacles: Array[Rect2] = [obs]
	enemy.set_enemy_grid(grid)
	enemy.set_arena_constraints(bounds_half, obstacles, false, false)
	enemy.setup(chaser, sam)
	enemy.global_position = Vector2(500.0, 400.0)
	await step_physics_frames(3)

	assert_lte(absf(enemy.global_position.x), bounds_half.x, "EnemyBase must clamp within arena X bounds")
	assert_lte(absf(enemy.global_position.y), bounds_half.y, "EnemyBase must clamp within arena Y bounds")

	enemy.global_position = Vector2(70.0, 0.0) # Inside obstacle Rect2(40, -40, 60, 80)
	await step_physics_frames(3)
	var inside_obs: bool = obs.grow(enemy.collision_radius * 0.5).has_point(enemy.global_position)
	assert_false(inside_obs, "EnemyBase must resolve outside obstacle rect (%s)" % str(enemy.global_position))

	# ContactShadow.attach idempotency and zero-orphan cleanup
	await step_process_frames(2)
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var host := mount_node(Node2D.new()) as Node2D
	var s1 := ContactShadow.attach(host, 18.0, 8.0, 14.0, 0.45)
	var s2 := ContactShadow.attach(host, 24.0, 10.0, 16.0, 0.55)
	assert_not_null(s1)
	assert_true(is_same(s1, s2), "ContactShadow.attach() must reuse existing ContactShadow child idempotently")
	assert_eq(host.get_child_count(), 1, "Idempotent ContactShadow.attach() must not duplicate child nodes")
	assert_almost_eq(s2.radius_x, 24.0, 0.01)
	assert_almost_eq(s2.radius_y, 10.0, 0.01)
	assert_almost_eq(s2.offset_y, 16.0, 0.01)

	_mounted_nodes.erase(host)
	host.queue_free()
	await step_process_frames(3)
	assert_false(is_instance_valid(s1), "ContactShadow must free cleanly when host is freed")
	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	assert_lte(orphans_after, orphans_before, "ContactShadow cleanup must leave zero leaked orphan nodes")
