class_name CampaignCatalog
extends RefCounted

## Central static catalog for Chronicles of S.
## Loads concrete .tres resources via explicit ordered const paths (export .pck safe).
## Enforces exact 18-generation canon sequence: S1..S10, S20..S27 (NEVER S11..S19).

const GENERATION_SEQUENCE: Array[String] = [
	"s1", "s2", "s3", "s4", "s5", "s6", "s7", "s8", "s9", "s10",
	"s20", "s21", "s22", "s23", "s24", "s25", "s26", "s27"
]

const GENERATION_RESOURCE_PATHS: Array[String] = [
	"res://data/generations/gen_01_s1.tres",
	"res://data/generations/gen_02_s2.tres",
	"res://data/generations/gen_03_s3.tres",
	"res://data/generations/gen_04_s4.tres",
	"res://data/generations/gen_05_s5.tres",
	"res://data/generations/gen_06_s6.tres",
	"res://data/generations/gen_07_s7.tres",
	"res://data/generations/gen_08_s8.tres",
	"res://data/generations/gen_09_s9.tres",
	"res://data/generations/gen_10_s10.tres",
	"res://data/generations/gen_11_s20.tres",
	"res://data/generations/gen_12_s21.tres",
	"res://data/generations/gen_13_s22.tres",
	"res://data/generations/gen_14_s23.tres",
	"res://data/generations/gen_15_s24.tres",
	"res://data/generations/gen_16_s25.tres",
	"res://data/generations/gen_17_s26.tres",
	"res://data/generations/gen_18_s27.tres"
]

const PERM_UPGRADE_RESOURCE_PATHS: Array[String] = [
	"res://data/upgrades/perm_s1_super_amoled.tres",
	"res://data/upgrades/perm_s2_slim_design.tres",
	"res://data/upgrades/perm_s3_s_beam.tres",
	"res://data/upgrades/perm_s4_gorilla_glass.tres",
	"res://data/upgrades/perm_s5_ip67.tres",
	"res://data/upgrades/perm_s6_curved_display.tres",
	"res://data/upgrades/perm_s7_dual_pixel.tres",
	"res://data/upgrades/perm_s8_infinity_display.tres",
	"res://data/upgrades/perm_s9_dual_aperture.tres",
	"res://data/upgrades/perm_s10_powershare.tres",
	"res://data/upgrades/perm_s20_120hz.tres",
	"res://data/upgrades/perm_s21_s_pen.tres",
	"res://data/upgrades/perm_s22_armor_combo.tres",
	"res://data/upgrades/perm_s23_nightography.tres",
	"res://data/upgrades/perm_s24_galaxy_ai_drone.tres",
	"res://data/upgrades/perm_s25_titanium_shield.tres",
	"res://data/upgrades/perm_s26_privacy_display.tres",
	"res://data/upgrades/perm_s27_liveevent_unpacked.tres"
]

const MISSION_RESOURCE_PATHS: Array[String] = [
	"res://data/missions/s1.tres",
	"res://data/missions/s2.tres",
	"res://data/missions/s3.tres",
	"res://data/missions/s4.tres",
	"res://data/missions/s5.tres",
	"res://data/missions/s6.tres",
	"res://data/missions/s7.tres",
	"res://data/missions/s8.tres",
	"res://data/missions/s9.tres",
	"res://data/missions/s10.tres",
	"res://data/missions/s20.tres",
	"res://data/missions/s21.tres",
	"res://data/missions/s22.tres",
	"res://data/missions/s23.tres",
	"res://data/missions/s24.tres",
	"res://data/missions/s25.tres",
	"res://data/missions/s26.tres",
	"res://data/missions/s27.tres"
]

const WEAPON_RESOURCE_PATHS: Array[String] = [
	"res://data/weapons/weapon_crowbar.tres",
	"res://data/weapons/weapon_s_beam.tres",
	"res://data/weapons/weapon_s_pen.tres",
	"res://data/weapons/weapon_galaxy_ai_drone.tres"
]

const RUN_UPGRADE_RESOURCE_PATHS: Array[String] = [
	"res://data/upgrades/run_upg_crowbar_force.tres",
	"res://data/upgrades/run_upg_crowbar_tempo.tres",
	"res://data/upgrades/run_upg_crowbar_arc.tres",
	"res://data/upgrades/run_upg_crowbar_double.tres",
	"res://data/upgrades/run_upg_crowbar_cleave.tres",
	"res://data/upgrades/run_upg_crowbar_execute.tres",
	"res://data/upgrades/run_upg_armor_plate.tres",
	"res://data/upgrades/run_upg_magnet_coil.tres",
	"res://data/upgrades/run_upg_emergency_repair.tres",
	"res://data/upgrades/run_upg_crit_strike.tres",
	"res://data/upgrades/run_upg_s_beam_surge.tres",
	"res://data/upgrades/run_upg_s_beam_arc.tres",
	"res://data/upgrades/run_upg_orbit_chips.tres",
	"res://data/upgrades/run_upg_emp_aura.tres",
	"res://data/upgrades/run_upg_ricochet_beam.tres",
	"res://data/upgrades/run_upg_thermal_core.tres",
	"res://data/upgrades/run_upg_neural_overclock.tres",
	"res://data/upgrades/run_upg_capacitor_bank.tres",
	"res://data/upgrades/run_upg_accelerator_rail.tres",
	"res://data/upgrades/run_upg_graphene_cell.tres",
	"res://data/upgrades/run_upg_hyperthread_bus.tres",
	"res://data/upgrades/run_upg_vapor_chamber.tres",
	"res://data/upgrades/run_upg_wideband_emitter.tres",
	"res://data/upgrades/run_upg_overvolt_core.tres",
	"res://data/upgrades/run_upg_backup_firmware.tres",
	"res://data/upgrades/run_upg_quantum_rng.tres",
	"res://data/upgrades/run_upg_phase_buffer.tres",
	"res://data/upgrades/run_upg_reactive_plating.tres",
	"res://data/upgrades/run_upg_signal_beacon.tres",
	"res://data/upgrades/run_upg_plasma_axe.tres",
	"res://data/upgrades/run_upg_signal_pillar.tres",
	"res://data/upgrades/run_upg_laser_knife.tres",
	"res://data/upgrades/run_upg_arc_lightning.tres",
	"res://data/upgrades/run_upg_gold_scraper.tres",
	"res://data/upgrades/run_upg_thruster_boots.tres",
	"res://data/upgrades/run_upg_crowbar_mastery.tres",
	"res://data/upgrades/run_upg_s_beam_mastery.tres"
]

const ENEMY_RESOURCE_PATHS: Array[String] = [
	"res://data/enemies/enemy_drone_chaser.tres",
	"res://data/enemies/enemy_spark_runner.tres",
	"res://data/enemies/enemy_chassis_heavy.tres",
	"res://data/enemies/enemy_turret_probe.tres",
	"res://data/enemies/enemy_danang_crab.tres",
	"res://data/enemies/enemy_danang_skimmer.tres",
	"res://data/enemies/enemy_danang_golem.tres",
	"res://data/enemies/enemy_danang_lantern.tres",
	"res://data/enemies/enemy_mekong_skimmer.tres",
	"res://data/enemies/enemy_river_snapper.tres",
	"res://data/enemies/enemy_market_drone.tres",
	"res://data/enemies/enemy_mekong_rat.tres",
	"res://data/enemies/enemy_mekong_snake.tres",
	"res://data/enemies/enemy_mekong_croc.tres",
	"res://data/enemies/enemy_mekong_perch.tres",
	"res://data/enemies/enemy_mekong_mosquito.tres",
	"res://data/enemies/enemy_mekong_cannon_toad.tres",
	"res://data/enemies/enemy_mekong_mecha_croc.tres",
	"res://data/enemies/enemy_mekong_giant_catfish.tres",
	"res://data/enemies/enemy_mekong_bird.tres",
	"res://data/enemies/enemy_tra_su_snake.tres",
	"res://data/enemies/enemy_tra_su_mosquito.tres",
	"res://data/enemies/enemy_tra_su_bee.tres",
	"res://data/enemies/enemy_cave_bat.tres",
	"res://data/enemies/enemy_cavern_stalker.tres",
	"res://data/enemies/enemy_stalagmite_turret.tres",
	"res://data/enemies/enemy_headless_scrapper.tres",
	"res://data/enemies/enemy_scrap_hound.tres",
	"res://data/enemies/enemy_arc_welder.tres",
	"res://data/enemies/enemy_rogue_merchant.tres",
	"res://data/enemies/enemy_market_enforcer.tres",
	"res://data/enemies/enemy_coil_turret.tres",
	"res://data/enemies/enemy_lab_phantom.tres",
	"res://data/enemies/enemy_cryo_husk.tres",
	"res://data/enemies/enemy_tesla_sentry.tres",
	"res://data/enemies/enemy_tunnel_ambusher.tres",
	"res://data/enemies/enemy_shadow_drone.tres",
	"res://data/enemies/enemy_riot_mech.tres",
	"res://data/enemies/enemy_rooftop_glider.tres",
	"res://data/enemies/enemy_cyber_ninja.tres",
	"res://data/enemies/enemy_sniper_drone.tres",
	"res://data/enemies/enemy_night_stalker.tres",
	"res://data/enemies/enemy_neon_phantom.tres",
	"res://data/enemies/enemy_signal_turret.tres",
	"res://data/enemies/enemy_ip_sentinel.tres",
	"res://data/enemies/enemy_firewall_hound.tres",
	"res://data/enemies/enemy_orbital_turret.tres",
	"res://data/enemies/enemy_corrupted_guard.tres",
	"res://data/enemies/enemy_titan_drone.tres",
	"res://data/enemies/enemy_pulse_turret.tres",
	"res://data/enemies/enemy_titanium_golem.tres",
	"res://data/enemies/enemy_prism_turret.tres"
]

const WAVE_RESOURCE_PATHS: Array[String] = [
	"res://data/waves/s1_wave_1.tres",
	"res://data/waves/s1_wave_2.tres",
	"res://data/waves/s1_wave_3.tres",
	"res://data/waves/s2_wave_1.tres",
	"res://data/waves/s2_wave_2.tres",
	"res://data/waves/s2_wave_3.tres",
	"res://data/waves/s3_wave_1.tres",
	"res://data/waves/s3_wave_2.tres",
	"res://data/waves/s3_wave_3.tres",
	"res://data/waves/s4_wave_1.tres",
	"res://data/waves/s4_wave_2.tres",
	"res://data/waves/s4_wave_3.tres",
	"res://data/waves/s5_wave_1.tres",
	"res://data/waves/s5_wave_2.tres",
	"res://data/waves/s5_wave_3.tres",
	"res://data/waves/wave_s6_1.tres",
	"res://data/waves/wave_s6_2.tres",
	"res://data/waves/wave_s6_3.tres",
	"res://data/waves/wave_s7_1.tres",
	"res://data/waves/wave_s7_2.tres",
	"res://data/waves/wave_s7_3.tres",
	"res://data/waves/wave_s8_1.tres",
	"res://data/waves/wave_s8_2.tres",
	"res://data/waves/wave_s8_3.tres",
	"res://data/waves/wave_s9_1.tres",
	"res://data/waves/wave_s9_2.tres",
	"res://data/waves/wave_s9_3.tres",
	"res://data/waves/wave_s10_1.tres",
	"res://data/waves/wave_s10_2.tres",
	"res://data/waves/wave_s10_3.tres",
	"res://data/waves/wave_s20_1.tres",
	"res://data/waves/wave_s20_2.tres",
	"res://data/waves/wave_s20_3.tres",
	"res://data/waves/wave_s21_1.tres",
	"res://data/waves/wave_s21_2.tres",
	"res://data/waves/wave_s21_3.tres",
	"res://data/waves/wave_s22_1.tres",
	"res://data/waves/wave_s22_2.tres",
	"res://data/waves/wave_s22_3.tres",
	"res://data/waves/wave_s23_1.tres",
	"res://data/waves/wave_s23_2.tres",
	"res://data/waves/wave_s23_3.tres",
	"res://data/waves/wave_s24_1.tres",
	"res://data/waves/wave_s24_2.tres",
	"res://data/waves/wave_s24_3.tres",
	"res://data/waves/wave_s25_1.tres",
	"res://data/waves/wave_s25_2.tres",
	"res://data/waves/wave_s25_3.tres",
	"res://data/waves/wave_s26_1.tres",
	"res://data/waves/wave_s26_2.tres",
	"res://data/waves/wave_s26_3.tres",
	"res://data/waves/wave_s27_1.tres",
	"res://data/waves/wave_s27_2.tres",
	"res://data/waves/wave_s27_3.tres"
]

const DIALOGUE_RESOURCE_PATHS: Array[String] = [
	"res://data/dialogue/dlg_s1_kcc_meeting.tres",
	"res://data/dialogue/dlg_s1_kcc_alarm.tres",
	"res://data/dialogue/dlg_neo_post_battle.tres",
	"res://data/dialogue/dlg_s3_beach_intro.tres",
	"res://data/dialogue/dlg_s3_s_beam_unlock.tres",
	"res://data/dialogue/dlg_s4_son_tra_intro.tres",
	"res://data/dialogue/dlg_s4_helmet_unlock.tres",
	"res://data/dialogue/dlg_s5_dragon_bridge_intro.tres",
	"res://data/dialogue/dlg_s5_dragon_bridge_boss.tres",
	"res://data/dialogue/dlg_s5_dragon_bridge_victory.tres",
	"res://data/dialogue/dlg_s6_mekong_intro.tres",
	"res://data/dialogue/dlg_s6_old_man_meet.tres",
	"res://data/dialogue/dlg_s6_boat_victory.tres",
	"res://data/dialogue/dlg_s7_tra_su_intro.tres",
	"res://data/dialogue/dlg_s7_kcc_warning.tres",
	"res://data/dialogue/dlg_s8_thach_dong_intro.tres",
	"res://data/dialogue/dlg_s8_kcd_fov.tres",
	"res://data/dialogue/dlg_s8_iphone8_boss.tres",
	"res://data/dialogue/dlg_s8_victory.tres",
	"res://data/dialogue/dlg_s9_scrapyard_intro.tres",
	"res://data/dialogue/dlg_s9_victory.tres",
	"res://data/dialogue/dlg_s10_market_intro.tres",
	"res://data/dialogue/dlg_s10_f_rescue.tres",
	"res://data/dialogue/dlg_s10_victory.tres",
	"res://data/dialogue/dlg_s20_lab_intro.tres",
	"res://data/dialogue/dlg_s20_boss_se2020.tres",
	"res://data/dialogue/dlg_s20_chest_locked.tres",
	"res://data/dialogue/dlg_s20_victory.tres",
	"res://data/dialogue/dlg_s21_tunnel_intro.tres",
	"res://data/dialogue/dlg_s21_ambush_sacrifice.tres",
	"res://data/dialogue/dlg_s21_victory.tres",
	"res://data/dialogue/dlg_s22_rooftops_intro.tres",
	"res://data/dialogue/dlg_s22_xiaomi_boss.tres",
	"res://data/dialogue/dlg_s22_portal_s1.tres",
	"res://data/dialogue/dlg_s22_s1_return_ceremony.tres",
	"res://data/dialogue/dlg_s23_ben_thanh_intro.tres",
	"res://data/dialogue/dlg_s23_nightography_unlock.tres",
	"res://data/dialogue/dlg_s23_iphone15_boss.tres",
	"res://data/dialogue/dlg_s23_victory.tres",
	"res://data/dialogue/dlg_s24_lair_approach_intro.tres",
	"res://data/dialogue/dlg_s24_galaxy_ai_unlock.tres",
	"res://data/dialogue/dlg_s25_old_rd_intro.tres",
	"res://data/dialogue/dlg_s25_neo_kcd_confront.tres",
	"res://data/dialogue/dlg_s25_chip_restore_reunion.tres",
	"res://data/dialogue/dlg_s26_ip_lair_intro.tres",
	"res://data/dialogue/dlg_s26_orion_gate.tres",
	"res://data/dialogue/dlg_s27_unpacked_intro.tres",
	"res://data/dialogue/dlg_s27_unpacked_boss.tres",
	"res://data/dialogue/dlg_s27_finale_victory.tres"
]

static var _generations_cache: Array[GenerationData] = []
static var _perm_upgrades_cache: Dictionary = {} # String -> PermanentUpgradeData
static var _missions_cache: Dictionary = {} # String -> MissionData
static var _weapons_cache: Dictionary = {} # String -> WeaponData
static var _weapons_ordered: Array[WeaponData] = []
static var _run_upgrades_cache: Dictionary = {} # String -> RunUpgradeData
static var _run_upgrades_ordered: Array[RunUpgradeData] = []
static var _enemies_cache: Dictionary = {} # String -> EnemyData
static var _waves_cache: Array[WaveData] = []
static var _dialogues_cache: Dictionary = {} # String -> DialogueData


static func clear_cache() -> void:
	_generations_cache.clear()
	_perm_upgrades_cache.clear()
	_missions_cache.clear()
	_weapons_cache.clear()
	_weapons_ordered.clear()
	_run_upgrades_cache.clear()
	_run_upgrades_ordered.clear()
	_enemies_cache.clear()
	_waves_cache.clear()
	_dialogues_cache.clear()


static func get_generations() -> Array[GenerationData]:
	if _generations_cache.is_empty():
		_load_generations()
	return _generations_cache


static func get_generation(gen_id: String) -> GenerationData:
	for g: GenerationData in get_generations():
		if g.id == gen_id:
			return g
	return null


static func get_next_mission_id(mission_id: String) -> String:
	var idx: int = GENERATION_SEQUENCE.find(mission_id)
	if idx < 0 or idx >= GENERATION_SEQUENCE.size() - 1:
		return ""
	return GENERATION_SEQUENCE[idx + 1]


static func get_permanent_upgrades() -> Dictionary:
	if _perm_upgrades_cache.is_empty():
		_load_permanent_upgrades()
	return _perm_upgrades_cache


static func get_permanent_upgrade(upgrade_id: String) -> PermanentUpgradeData:
	var all_u: Dictionary = get_permanent_upgrades()
	if all_u.has(upgrade_id):
		return all_u[upgrade_id] as PermanentUpgradeData
	return null


static func get_mission(mission_id: String) -> MissionData:
	if _missions_cache.is_empty():
		_load_missions()
	if _missions_cache.has(mission_id):
		return _missions_cache[mission_id] as MissionData
	return null


static func get_weapon(weapon_id: String) -> WeaponData:
	if _weapons_cache.is_empty():
		_load_weapons()
	if _weapons_cache.has(weapon_id):
		return _weapons_cache[weapon_id] as WeaponData
	return null


static func get_all_weapons() -> Array[WeaponData]:
	if _weapons_ordered.is_empty():
		_load_weapons()
	return _weapons_ordered.duplicate()


static func get_unlocked_weapons(unlocked_perm_ids: Array[String]) -> Array[WeaponData]:
	var result: Array[WeaponData] = []
	for w: WeaponData in get_all_weapons():
		if w.required_permanent_upgrade_id.is_empty() or unlocked_perm_ids.has(w.required_permanent_upgrade_id):
			result.append(w)
	return result


static func get_run_upgrades() -> Array[RunUpgradeData]:
	if _run_upgrades_ordered.is_empty():
		_load_run_upgrades()
	return _run_upgrades_ordered.duplicate()


static func get_run_upgrade(upgrade_id: String) -> RunUpgradeData:
	if _run_upgrades_cache.is_empty():
		_load_run_upgrades()
	if _run_upgrades_cache.has(upgrade_id):
		return _run_upgrades_cache[upgrade_id] as RunUpgradeData
	return null


static func get_enemy(enemy_id: String) -> EnemyData:
	if _enemies_cache.is_empty():
		_load_enemies()
	if _enemies_cache.has(enemy_id):
		return _enemies_cache[enemy_id] as EnemyData
	return null


static func get_all_enemies() -> Array[EnemyData]:
	if _enemies_cache.is_empty():
		_load_enemies()
	var result: Array[EnemyData] = []
	for k: String in _enemies_cache.keys():
		result.append(_enemies_cache[k] as EnemyData)
	return result


static func get_waves_for_mission(mission_id: String) -> Array[WaveData]:
	if _waves_cache.is_empty():
		_load_waves()
	var result: Array[WaveData] = []
	for w: WaveData in _waves_cache:
		if w.mission_id == mission_id:
			result.append(w)
	result.sort_custom(func(a: WaveData, b: WaveData) -> bool: return a.wave_index < b.wave_index)
	return result


static func get_s1_waves() -> Array[WaveData]:
	return get_waves_for_mission("s1")


static func get_s2_waves() -> Array[WaveData]:
	return get_waves_for_mission("s2")


static func get_s3_waves() -> Array[WaveData]:
	return get_waves_for_mission("s3")


static func get_s4_waves() -> Array[WaveData]:
	return get_waves_for_mission("s4")


static func get_s5_waves() -> Array[WaveData]:
	return get_waves_for_mission("s5")


static func get_dialogue(dialogue_id: String) -> DialogueData:
	if _dialogues_cache.is_empty():
		_load_dialogues()
	if _dialogues_cache.has(dialogue_id):
		return _dialogues_cache[dialogue_id] as DialogueData
	return null


static func validate_catalog() -> Array[String]:
	var errors: Array[String] = []
	var gens: Array[GenerationData] = get_generations()
	if gens.size() != 18:
		errors.append("Expected 18 generations, found %d" % gens.size())

	var regions: Dictionary = {}
	for i: int in range(mini(gens.size(), GENERATION_SEQUENCE.size())):
		var g: GenerationData = gens[i]
		if g == null:
			errors.append("Null generation at index %d" % i)
			continue
		if g.id != GENERATION_SEQUENCE[i]:
			errors.append("Generation order mismatch at %d: got '%s', expected '%s'" % [i, g.id, GENERATION_SEQUENCE[i]])
		if g.index != i + 1:
			errors.append("Generation '%s' index mismatch: got %d, expected %d" % [g.id, g.index, i + 1])
		if not g.region_name.is_empty():
			regions[g.region_name] = true
		var perm: PermanentUpgradeData = get_permanent_upgrade(g.permanent_upgrade_id)
		if perm == null:
			errors.append("Missing PermanentUpgradeData '%s' for generation '%s'" % [g.permanent_upgrade_id, g.id])
		elif perm.generation_id != g.id:
			errors.append("PermanentUpgradeData '%s' generation_id '%s' != '%s'" % [perm.id, perm.generation_id, g.id])

		var mission: MissionData = get_mission(g.id)
		if mission == null:
			errors.append("Missing MissionData '%s'" % g.id)
		else:
			if mission.generation_id != g.id:
				errors.append("Mission '%s' generation_id mismatch: '%s'" % [g.id, mission.generation_id])
			if not g.region_name.is_empty() and mission.region_name != g.region_name:
				errors.append("Mission '%s' region_name mismatch: '%s' != '%s'" % [g.id, mission.region_name, g.region_name])
		var waves: Array[WaveData] = get_waves_for_mission(g.id)
		if waves.size() < 3:
			errors.append("Expected >= 3 waves for mission '%s', got %d" % [g.id, waves.size()])
		for w: WaveData in waves:
			for eid_var: Variant in w.enemy_weights.keys():
				var eid: String = str(eid_var)
				if get_enemy(eid) == null:
					errors.append("Wave %d for '%s' references missing EnemyData '%s'" % [w.wave_index, g.id, eid])

	if regions.size() != 7:
		errors.append("Expected 7 distinct regions across 18 generations, found %d" % regions.size())

	var expected_locks: Dictionary = {
		"weapon_crowbar": "",
		"weapon_s_beam": "perm_s3_s_beam",
		"weapon_s_pen": "perm_s21_s_pen",
		"weapon_galaxy_ai_drone": "perm_s24_galaxy_ai_drone"
	}
	for w_id: String in expected_locks.keys():
		var w: WeaponData = get_weapon(w_id)
		if w == null:
			errors.append("Missing WeaponData '%s'" % w_id)
		elif w.required_permanent_upgrade_id != str(expected_locks[w_id]):
			errors.append("Weapon '%s' lock mismatch: got '%s', expected '%s'" % [w_id, w.required_permanent_upgrade_id, str(expected_locks[w_id])])

	if get_run_upgrades().size() != 37:
		errors.append("Expected 37 RunUpgradeData resources, found %d" % get_run_upgrades().size())
	if get_all_enemies().is_empty():
		errors.append("Missing EnemyData resources")
	for e_path: String in ENEMY_RESOURCE_PATHS:
		var e_id: String = e_path.get_file().get_basename()
		if get_enemy(e_id) == null:
			errors.append("Missing EnemyData '%s'" % e_id)

	for dn_did: String in [
		"dlg_s3_beach_intro",
		"dlg_s3_s_beam_unlock",
		"dlg_s4_son_tra_intro",
		"dlg_s4_helmet_unlock",
		"dlg_s5_dragon_bridge_intro",
		"dlg_s5_dragon_bridge_boss",
		"dlg_s5_dragon_bridge_victory"
	]:
		var dn_dlg: DialogueData = get_dialogue(dn_did)
		if dn_dlg == null:
			errors.append("Missing Da Nang DialogueData '%s'" % dn_did)
		elif dn_dlg.is_canon:
			errors.append("Da Nang DialogueData '%s' must have is_canon == false" % dn_did)

	for d_path: String in DIALOGUE_RESOURCE_PATHS:
		var d_id: String = d_path.get_file().get_basename()
		var dlg: DialogueData = get_dialogue(d_id)
		if dlg == null:
			errors.append("Missing DialogueData '%s'" % d_id)
		elif dlg.lines.is_empty():
			errors.append("DialogueData '%s' has no lines" % d_id)

	var neo_dlg: DialogueData = get_dialogue("dlg_neo_post_battle")
	if neo_dlg == null:
		errors.append("Missing DialogueData 'dlg_neo_post_battle'")
	else:
		if not neo_dlg.is_canon:
			errors.append("'dlg_neo_post_battle' must have is_canon == true")
		if neo_dlg.lines.size() != 3:
			errors.append("'dlg_neo_post_battle' must have exactly 3 R2 canon lines, got %d" % neo_dlg.lines.size())

	var kcc_meeting_dlg: DialogueData = get_dialogue("dlg_s1_kcc_meeting")
	if kcc_meeting_dlg == null:
		errors.append("Missing DialogueData 'dlg_s1_kcc_meeting'")
	else:
		if not kcc_meeting_dlg.is_canon:
			errors.append("'dlg_s1_kcc_meeting' must have is_canon == true")
		if kcc_meeting_dlg.lines.size() != 2:
			errors.append("'dlg_s1_kcc_meeting' must have exactly 2 canon lines, got %d" % kcc_meeting_dlg.lines.size())

	var kcc_alarm_dlg: DialogueData = get_dialogue("dlg_s1_kcc_alarm")
	if kcc_alarm_dlg == null:
		errors.append("Missing DialogueData 'dlg_s1_kcc_alarm'")
	else:
		if not kcc_alarm_dlg.is_canon:
			errors.append("'dlg_s1_kcc_alarm' must have is_canon == true")
		if kcc_alarm_dlg.lines.size() != 1:
			errors.append("'dlg_s1_kcc_alarm' must have exactly 1 canon line, got %d" % kcc_alarm_dlg.lines.size())

	return errors


static func _load_generations() -> void:
	_generations_cache.clear()
	for path: String in GENERATION_RESOURCE_PATHS:
		if ResourceLoader.exists(path):
			var g := load(path) as GenerationData
			if g != null:
				_generations_cache.append(g)
			else:
				push_error("CampaignCatalog: Failed casting GenerationData at %s" % path)
		else:
			push_error("CampaignCatalog: Missing GenerationData resource at %s" % path)


static func _load_permanent_upgrades() -> void:
	_perm_upgrades_cache.clear()
	for path: String in PERM_UPGRADE_RESOURCE_PATHS:
		if ResourceLoader.exists(path):
			var p := load(path) as PermanentUpgradeData
			if p != null and not p.id.is_empty():
				_perm_upgrades_cache[p.id] = p
			else:
				push_error("CampaignCatalog: Failed loading PermanentUpgradeData at %s" % path)
		else:
			push_error("CampaignCatalog: Missing PermanentUpgradeData resource at %s" % path)


static func _load_missions() -> void:
	_missions_cache.clear()
	for path: String in MISSION_RESOURCE_PATHS:
		if ResourceLoader.exists(path):
			var m := load(path) as MissionData
			if m != null and not m.id.is_empty():
				_missions_cache[m.id] = m
			else:
				push_error("CampaignCatalog: Failed loading MissionData at %s" % path)
		else:
			push_error("CampaignCatalog: Missing MissionData resource at %s" % path)


static func _load_weapons() -> void:
	_weapons_cache.clear()
	_weapons_ordered.clear()
	for path: String in WEAPON_RESOURCE_PATHS:
		if ResourceLoader.exists(path):
			var w := load(path) as WeaponData
			if w != null and not w.id.is_empty():
				_weapons_cache[w.id] = w
				_weapons_ordered.append(w)
			else:
				push_error("CampaignCatalog: Failed loading WeaponData at %s" % path)
		else:
			push_error("CampaignCatalog: Missing WeaponData resource at %s" % path)


static func _load_run_upgrades() -> void:
	_run_upgrades_cache.clear()
	_run_upgrades_ordered.clear()
	for path: String in RUN_UPGRADE_RESOURCE_PATHS:
		if ResourceLoader.exists(path):
			var u := load(path) as RunUpgradeData
			if u != null and not u.id.is_empty():
				_run_upgrades_cache[u.id] = u
				_run_upgrades_ordered.append(u)
			else:
				push_error("CampaignCatalog: Failed loading RunUpgradeData at %s" % path)
		else:
			push_error("CampaignCatalog: Missing RunUpgradeData resource at %s" % path)


static func _load_enemies() -> void:
	_enemies_cache.clear()
	for path: String in ENEMY_RESOURCE_PATHS:
		if ResourceLoader.exists(path):
			var e := load(path) as EnemyData
			if e != null and not e.id.is_empty():
				_enemies_cache[e.id] = e
			else:
				push_error("CampaignCatalog: Failed loading EnemyData at %s" % path)
		else:
			push_error("CampaignCatalog: Missing EnemyData resource at %s" % path)


static func _load_waves() -> void:
	_waves_cache.clear()
	for path: String in WAVE_RESOURCE_PATHS:
		if ResourceLoader.exists(path):
			var w := load(path) as WaveData
			if w != null:
				_waves_cache.append(w)
			else:
				push_error("CampaignCatalog: Failed loading WaveData at %s" % path)
		else:
			push_error("CampaignCatalog: Missing WaveData resource at %s" % path)


static func _load_dialogues() -> void:
	_dialogues_cache.clear()
	for path: String in DIALOGUE_RESOURCE_PATHS:
		if ResourceLoader.exists(path):
			var d := load(path) as DialogueData
			if d != null and not d.id.is_empty():
				_dialogues_cache[d.id] = d
			else:
				push_error("CampaignCatalog: Failed loading DialogueData at %s" % path)
		else:
			push_error("CampaignCatalog: Missing DialogueData resource at %s" % path)
