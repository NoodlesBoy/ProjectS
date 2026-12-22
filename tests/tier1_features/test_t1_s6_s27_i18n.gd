extends TestBase

## Milestone M6 — Tier 1 Localization & Glyph Coverage Check for S6–S27:
## Confirms every new stage (s6..s27), region, perm upgrade, item, enemy, boss,
## weapon, Sam tier label, and dialogue (dlg_s6_*..dlg_s27_*) has non-empty
## en, vi, and ko entries in data/i18n/translations.json and 100% glyph coverage
## in res://assets/fonts/Galmuri11.ttf.

const TRANSLATIONS_PATH: String = "res://data/i18n/translations.json"
const GALMURI_FONT_PATH: String = "res://assets/fonts/Galmuri11.ttf"
const S6_TO_S27_IDS: Array[String] = [
	"s6", "s7", "s8", "s9", "s10", "s20", "s21", "s22", "s23", "s24", "s25", "s26", "s27"
]


func _assert_glyphs(font: Font, text_val: String, ctx: String) -> void:
	for i: int in range(text_val.length()):
		var cp: int = text_val.unicode_at(i)
		if cp < 32:
			continue
		assert_true(font.has_char(cp), "Missing Galmuri11 glyph U+%04X ('%s') in %s: %s" % [cp, text_val[i], ctx, text_val])


func _assert_translated_key(table: Dictionary, font: Font, vi_key: String, ctx: String) -> void:
	assert_false(vi_key.strip_edges().is_empty(), "Empty VI source key for %s" % ctx)
	assert_true(table.has(vi_key), "Missing key in translations.json (%s): '%s'" % [ctx, vi_key])
	_assert_glyphs(font, vi_key, "%s[vi]" % ctx)
	if not table.has(vi_key):
		return
	var entry: Variant = table[vi_key]
	assert_true(entry is Dictionary, "Translation entry must be Dictionary for %s" % ctx)
	if not (entry is Dictionary):
		return
	var d := entry as Dictionary
	for lang: String in ["en", "ko"]:
		var val: String = str(d.get(lang, "")).strip_edges()
		assert_false(val.is_empty(), "Empty '%s' translation for %s ('%s')" % [lang, ctx, vi_key])
		_assert_glyphs(font, val, "%s[%s]" % [ctx, lang])


func test_s6_to_s27_all_catalog_entities_and_dialogues_localized_en_vi_ko() -> void:
	var raw: String = FileAccess.get_file_as_string(TRANSLATIONS_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	assert_true(parsed is Dictionary, "translations.json must parse as Dictionary")
	var table := parsed as Dictionary

	var galmuri := load(GALMURI_FONT_PATH) as FontFile
	assert_not_null(galmuri, "Galmuri11.ttf must load as FontFile")

	# 1. Generations, Missions & Permanent Upgrades for S6..S27
	for sid: String in S6_TO_S27_IDS:
		var gen: GenerationData = CampaignCatalog.get_generation(sid)
		assert_not_null(gen, "Missing GenerationData: %s" % sid)
		_assert_translated_key(table, galmuri, gen.region_name, "gen(%s).region_name" % sid)
		_assert_translated_key(table, galmuri, gen.feature_name, "gen(%s).feature_name" % sid)
		_assert_translated_key(table, galmuri, gen.suggested_item, "gen(%s).suggested_item" % sid)

		var m: MissionData = CampaignCatalog.get_mission(sid)
		assert_not_null(m, "Missing MissionData: %s" % sid)
		_assert_translated_key(table, galmuri, m.title, "mission(%s).title" % sid)
		_assert_translated_key(table, galmuri, m.subtitle, "mission(%s).subtitle" % sid)
		_assert_translated_key(table, galmuri, m.region_name, "mission(%s).region_name" % sid)

		var p: PermanentUpgradeData = CampaignCatalog.get_permanent_upgrade(gen.permanent_upgrade_id)
		assert_not_null(p, "Missing PermanentUpgradeData: %s" % gen.permanent_upgrade_id)
		_assert_translated_key(table, galmuri, p.name, "perm(%s).name" % p.id)
		_assert_translated_key(table, galmuri, p.item_name, "perm(%s).item_name" % p.id)
		_assert_translated_key(table, galmuri, p.description, "perm(%s).description" % p.id)

	# 2. Weapons (S-Pen & Galaxy AI Drone) + Enemies (all 43)
	for wid: String in ["weapon_crowbar", "weapon_s_beam", "weapon_s_pen", "weapon_galaxy_ai_drone"]:
		var w: WeaponData = CampaignCatalog.get_weapon(wid)
		assert_not_null(w, "Missing WeaponData: %s" % wid)
		_assert_translated_key(table, galmuri, w.name, "weapon(%s).name" % wid)

	var enemies: Array[EnemyData] = CampaignCatalog.get_all_enemies()
	assert_eq(enemies.size(), 52)
	for e: EnemyData in enemies:
		_assert_translated_key(table, galmuri, e.name, "enemy(%s).name" % e.id)

	# 3. Dialogues dlg_s6_*..dlg_s27_*
	var checked_dlgs: int = 0
	for path: String in CampaignCatalog.DIALOGUE_RESOURCE_PATHS:
		var fname: String = path.get_file()
		var matches_s6_27: bool = false
		for sid: String in S6_TO_S27_IDS:
			if fname.begins_with("dlg_%s_" % sid):
				matches_s6_27 = true
				break
		if not matches_s6_27:
			continue
		var dlg: DialogueData = load(path) as DialogueData
		assert_not_null(dlg, "Failed to load dialogue: %s" % path)
		assert_gt(dlg.lines.size(), 0)
		checked_dlgs += 1
		for idx: int in range(dlg.lines.size()):
			var line: Dictionary = dlg.lines[idx]
			var spk: String = str(line.get("speaker", ""))
			var txt: String = str(line.get("text", ""))
			_assert_translated_key(table, galmuri, spk, "%s[%d].speaker" % [dlg.id, idx])
			_assert_translated_key(table, galmuri, txt, "%s[%d].text" % [dlg.id, idx])
	assert_gte(checked_dlgs, 30, "Expected >= 30 S6..S27 dialogue resources")

	# 4. Key Sam Tier, Boss & HUD Strings
	for ui_key: String in [
		"Giáp LV1", "Giáp LV2", "Giáp LV3",
		"iPhone 8",
		"BOSS: Hộ Vệ Thành Phố A & B",
		"NEO (Mắt Đỏ) & KCD (Cuồng Nộ)", "BOSS: Song Vệ Hang Ổ IP",
		"TRÙM CUỐI: iPhone Duo / iPhone 18 Pro Max",
		"Độ bền Thuyền Trái Cây"
	]:
		_assert_translated_key(table, galmuri, ui_key, "ui_key")
