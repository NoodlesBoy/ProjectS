extends Control

const STAGE_SELECT_BG_PATH: String = "res://assets/ui/stage_select_bg.png"
const CYBER_FRAME_PATH: String = "res://assets/ui/quiz_cyberpunk_frame.png"
const ICON_LOCK_PATH: String = "res://assets/ui/icon_lock_pixel.png"
const ICON_SKULL_PATH: String = "res://assets/ui/icon_skull_pixel.png"

const STAGE_PREVIEW_PATHS: Dictionary = {
	"s1": "res://assets/ui/stage_preview_s1.png",
	"s2": "res://assets/ui/stage_preview_s2.png",
	"s3": "res://assets/ui/stage_preview_s3.png",
	"s4": "res://assets/ui/stage_preview_s4.png",
	"s5": "res://assets/ui/stage_preview_s5.png",
	"s6": "res://assets/ui/stage_preview_s6.png",
	"s7": "res://assets/ui/stage_preview_s7.png",
	"s8": "res://assets/ui/stage_preview_s8.png",
	"s9": "res://assets/ui/stage_preview_s9.png",
	"s10": "res://assets/ui/stage_preview_s10.png",
	"s20": "res://assets/ui/stage_preview_s20.png",
	"s21": "res://assets/ui/stage_preview_s21.png",
	"s22": "res://assets/ui/stage_preview_s22.png",
	"s23": "res://assets/ui/stage_preview_s23.png",
	"s24": "res://assets/ui/stage_preview_s24.png",
	"s25": "res://assets/ui/stage_preview_s25.png",
	"s26": "res://assets/ui/stage_preview_s26.png",
	"s27": "res://assets/ui/stage_preview_s27.png"
}

const STAGE_STRIP_ICON_PATHS: Dictionary = {
	"s1": [
		"res://assets/sprites/sam_portrait.png",
		"res://assets/sprites/kcc_portrait.png",
		"res://assets/sprites/item_galaxy_s1.png",
		"res://assets/sprites/item_crowbar_pickup.png"
	],
	"s2": [
		"res://assets/sprites/sam_portrait.png",
		"res://assets/sprites/neo_portrait.png",
		"res://assets/sprites/item_galaxy_s2.png",
		"res://assets/sprites/item_greaves_s2.png"
	],
	"s3": [
		"res://assets/sprites/sam_portrait.png",
		"res://assets/sprites/item_galaxy_s3.png",
		"res://assets/sprites/item_s_beam_sword.png",
		"res://assets/icons/ult_s_beam.png"
	],
	"s4": [
		"res://assets/sprites/sam_portrait.png",
		"res://assets/sprites/item_galaxy_s4.png",
		"res://assets/sprites/item_s4_helmet.png",
		"res://assets/icons/ult_crowbar.png"
	],
	"s5": [
		"res://assets/sprites/sam_portrait.png",
		"res://assets/sprites/item_galaxy_s5.png",
		"res://assets/sprites/item_s5_armor.png",
		"res://assets/icons/ult_s_beam.png"
	],
	"s6": [
		"res://assets/sprites/sam_lv2_portrait.png",
		"res://assets/sprites/old_man_portrait.png",
		"res://assets/sprites/item_galaxy_s6.png",
		"res://assets/sprites/item_vr_glasses.png"
	],
	"s7": [
		"res://assets/sprites/sam_lv2_portrait.png",
		"res://assets/sprites/kcc_portrait.png",
		"res://assets/sprites/item_galaxy_s7.png",
		"res://assets/sprites/item_s7_boots.png"
	],
	"s8": [
		"res://assets/sprites/sam_lv2_portrait.png",
		"res://assets/sprites/neo_portrait.png",
		"res://assets/sprites/boss_iphone_8_portrait.png",
		"res://assets/sprites/item_galaxy_s8.png"
	],
	"s9": [
		"res://assets/sprites/sam_lv2_portrait.png",
		"res://assets/sprites/kcc_portrait.png",
		"res://assets/sprites/item_galaxy_s9.png",
		"res://assets/sprites/item_s9_hip_blades.png"
	],
	"s10": [
		"res://assets/sprites/sam_lv2_portrait.png",
		"res://assets/sprites/f_portrait.png",
		"res://assets/sprites/item_galaxy_s10.png",
		"res://assets/sprites/item_s10_gauntlets.png"
	],
	"s20": [
		"res://assets/sprites/sam_lv2_portrait.png",
		"res://assets/sprites/boss_iphone_se_2020_portrait.png",
		"res://assets/sprites/f_portrait.png",
		"res://assets/sprites/item_galaxy_s20.png"
	],
	"s21": [
		"res://assets/sprites/sam_lv2_portrait.png",
		"res://assets/sprites/neo_portrait.png",
		"res://assets/sprites/f_portrait.png",
		"res://assets/icons/weapon_s_pen.png"
	],
	"s22": [
		"res://assets/sprites/sam_lv3_portrait.png",
		"res://assets/sprites/boss_xiaomi_13_ultra_portrait.png",
		"res://assets/sprites/item_galaxy_s22.png",
		"res://assets/sprites/item_s22_lv3_armor.png"
	],
	"s23": [
		"res://assets/sprites/sam_lv3_portrait.png",
		"res://assets/sprites/f_upgraded_portrait.png",
		"res://assets/sprites/boss_iphone_15_portrait.png",
		"res://assets/sprites/item_galaxy_s23.png"
	],
	"s24": [
		"res://assets/sprites/sam_lv3_portrait.png",
		"res://assets/sprites/boss_city_warden_a_portrait.png",
		"res://assets/sprites/boss_city_warden_b_portrait.png",
		"res://assets/sprites/galaxy_ai_portrait.png"
	],
	"s25": [
		"res://assets/sprites/sam_lv3_portrait.png",
		"res://assets/sprites/neo_red_eye_portrait.png",
		"res://assets/sprites/boss_kcd_enraged_portrait.png",
		"res://assets/sprites/item_galaxy_s25.png"
	],
	"s26": [
		"res://assets/sprites/sam_lv3_portrait.png",
		"res://assets/sprites/neo_portrait.png",
		"res://assets/sprites/f_upgraded_portrait.png",
		"res://assets/sprites/galaxy_ai_portrait.png"
	],
	"s27": [
		"res://assets/sprites/sam_lv3_portrait.png",
		"res://assets/sprites/boss_iphone_18_pro_max_portrait.png",
		"res://assets/sprites/f_upgraded_portrait.png",
		"res://assets/sprites/galaxy_ai_portrait.png"
	]
}

const DIFFICULTY_BUTTON_PATHS: Dictionary = {
	"easy": "EasyButton",
	"normal": "NormalButton",
	"hard": "HardButton",
	"nightmare": "NightmareButton"
}

const BADGE_NODE_NAMES: Dictionary = {
	"easy": "BadgeEasy",
	"normal": "BadgeNormal",
	"hard": "BadgeHard",
	"nightmare": "BadgeNightmare"
}

const DIFFICULTY_ICON_PATHS: Dictionary = {
	"easy": "res://assets/icons/badge_medal_bronze.png",
	"normal": "res://assets/icons/badge_medal_silver.png",
	"hard": "res://assets/icons/badge_medal_gold.png",
	"nightmare": "res://assets/icons/badge_trophy_diamond.png"
}

const DIFFICULTY_ACCENTS: Dictionary = {
	"easy": {
		"border": Color(0.118, 0.788, 0.420, 1.0),
		"bg": Color(0.04, 0.20, 0.14, 0.96),
		"text": Color(0.76, 1.0, 0.88, 1.0)
	},
	"normal": {
		"border": Color(0.176, 0.886, 0.902, 1.0),
		"bg": Color(0.05, 0.16, 0.28, 0.96),
		"text": Color(0.78, 0.98, 1.0, 1.0)
	},
	"hard": {
		"border": Color(1.0, 0.776, 0.180, 1.0),
		"bg": Color(0.24, 0.14, 0.04, 0.96),
		"text": Color(1.0, 0.92, 0.68, 1.0)
	},
	"nightmare": {
		"border": Color(0.902, 0.224, 0.388, 1.0),
		"bg": Color(0.26, 0.05, 0.14, 0.96),
		"text": Color(1.0, 0.80, 0.88, 1.0)
	}
}

const CARD_WIDTH: float = 440.0
const CARD_STEP: float = 460.0

@onready var _back_btn: Button = %BackButton
@onready var _sfx_btn: Button = %SfxTogglePill
@onready var _eyebrow_label: Label = %EyebrowLabel
@onready var _title_label: Label = %TitleLabel
@onready var _summary_label: Label = %SummaryLabel
@onready var _difficulty_panel: PanelContainer = $MarginContainer/MainVBox/MainFrame/BodyVBox/DifficultyPanel
@onready var _selected_diff_label: Label = %SelectedDifficultyLabel
@onready var _diff_grid: GridContainer = %DifficultyGrid
@onready var _diff_stats_label: Label = %DifficultyStatsLabel
@onready var _prev_btn: Button = %CarouselPrevButton
@onready var _counter_label: Label = %CarouselCounterLabel
@onready var _next_btn: Button = %CarouselNextButton
@onready var _scroll: ScrollContainer = %MissionScroll
@onready var _grid: GridContainer = %MissionGrid

var _selected_difficulty: String = SceneRouter.DEFAULT_DIFFICULTY
var _difficulty_buttons: Dictionary = {}
var _modal_diff_buttons: Dictionary = {}
var _play_buttons: Array[Button] = []
var _diff_modal_overlay: ColorRect = null
var _diff_modal_title: Label = null
var _diff_modal_stage_lbl: Label = null
var _diff_modal_stats_lbl: Label = null
var _diff_modal_cancel_btn: Button = null
var _diff_modal_start_btn: Button = null
var _pending_mission_id: String = ""
var _icon_cache: Dictionary = {}
var _tex_cache: Dictionary = {}
var _cta_styles_cache: Dictionary = {}
var _stripe_tex_cache: Dictionary = {}
var _current_card_index: int = 0


func _ready() -> void:
	get_tree().paused = false
	if _back_btn != null:
		_back_btn.set_meta("_l10n_ignore", true)
		_back_btn.pressed.connect(_on_back_pressed)
		_back_btn.mouse_entered.connect(_on_hover)
	if _sfx_btn != null:
		_sfx_btn.set_meta("_l10n_ignore", true)
		_sfx_btn.pressed.connect(_on_sfx_toggle_pressed)
		_sfx_btn.mouse_entered.connect(_on_hover)
	if _eyebrow_label != null:
		_eyebrow_label.set_meta("_l10n_ignore", true)
	if _counter_label != null:
		_counter_label.set_meta("_l10n_ignore", true)
	if _prev_btn != null:
		_prev_btn.set_meta("_l10n_ignore", true)
		_prev_btn.pressed.connect(_on_carousel_prev_pressed)
		_prev_btn.mouse_entered.connect(_on_hover)
	if _next_btn != null:
		_next_btn.set_meta("_l10n_ignore", true)
		_next_btn.pressed.connect(_on_carousel_next_pressed)
		_next_btn.mouse_entered.connect(_on_hover)
	if _scroll != null:
		_scroll.gui_input.connect(_on_mission_scroll_gui_input)
		var hbar: HScrollBar = _scroll.get_h_scroll_bar()
		if hbar != null:
			hbar.value_changed.connect(_on_scroll_value_changed)

	_init_difficulty_selector()
	_build_difficulty_popup()
	select_difficulty(SceneRouter.get_selected_difficulty())

	if not CampaignProgress.progress_changed.is_connected(_on_progress_changed):
		CampaignProgress.progress_changed.connect(_on_progress_changed)
	if has_node("/root/L10n") and not L10n.language_changed.is_connected(_on_language_changed):
		L10n.language_changed.connect(_on_language_changed)

	_refresh_header_controls()
	_populate_missions()
	AudioManager.play_bgm("menu")
	CampaignProgress.apply_font_scale_to_tree(self)
	_configure_focus_neighbors()
	if _summary_label != null:
		_summary_label.visible = false
	_update_carousel_counter()
	_back_btn.grab_focus()


func _exit_tree() -> void:
	if CampaignProgress.progress_changed.is_connected(_on_progress_changed):
		CampaignProgress.progress_changed.disconnect(_on_progress_changed)
	if has_node("/root/L10n") and L10n.language_changed.is_connected(_on_language_changed):
		L10n.language_changed.disconnect(_on_language_changed)


func _apply_head_style(lbl: Label, size_px: int = 22) -> void:
	UiTypography.apply_head(lbl, size_px, 4)


func _apply_subhead_style(lbl: Label, size_px: int = 18) -> void:
	UiTypography.apply_subhead(lbl, size_px, 3)


func _refresh_header_controls() -> void:
	if _back_btn != null:
		_back_btn.text = "◄ " + L10n.t("Quay lại")
	if _title_label != null:
		_title_label.text = L10n.t("CHỌN MÀN")
		UiTypography.apply_head(_title_label, 28, 4)
	_refresh_sfx_pill()


func _refresh_sfx_pill() -> void:
	if _sfx_btn == null:
		return
	var muted: bool = CampaignProgress.is_sfx_muted()
	_sfx_btn.text = L10n.t("SFX: TẮT") if muted else L10n.t("SFX: BẬT")
	if muted:
		_sfx_btn.add_theme_color_override("font_color", Color(0.66, 0.72, 0.86, 0.92))
	else:
		_sfx_btn.add_theme_color_override("font_color", Color(0.957, 0.969, 1.0, 1.0))


func _on_sfx_toggle_pressed() -> void:
	var muted: bool = CampaignProgress.toggle_sfx_muted()
	if not muted:
		AudioManager.play_ui("ui_click")
	SceneRouter.trigger_button_fx(_sfx_btn)
	_refresh_sfx_pill()


func _on_language_changed(_lang: String) -> void:
	_refresh_header_controls()
	_populate_missions()
	_update_difficulty_ui()
	if _diff_modal_title != null:
		_diff_modal_title.text = L10n.t("CHỌN ĐỘ KHÓ")
	if _diff_modal_cancel_btn != null:
		_diff_modal_cancel_btn.text = L10n.t("Hủy")
	if _diff_modal_start_btn != null:
		_diff_modal_start_btn.text = "» " + L10n.t("Bắt đầu")
	CampaignProgress.apply_font_scale_to_tree(self)
	_configure_focus_neighbors()
	_update_carousel_counter()


func select_difficulty(diff_id: String) -> void:
	SceneRouter.set_selected_difficulty(diff_id)
	_selected_difficulty = SceneRouter.get_selected_difficulty()
	_update_difficulty_ui()


func get_selected_difficulty() -> String:
	return _selected_difficulty


func _init_difficulty_selector() -> void:
	var diff_title: Label = get_node_or_null("%DiffTitle") as Label
	if diff_title != null:
		diff_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_apply_head_style(diff_title, 20)
	if _selected_diff_label != null:
		_selected_diff_label.visible = false
	_difficulty_buttons.clear()
	for diff_id: String in SceneRouter.DIFFICULTY_ORDER:
		var node_name: String = str(DIFFICULTY_BUTTON_PATHS.get(diff_id, ""))
		if node_name.is_empty():
			continue
		var btn: Button = _diff_grid.get_node_or_null(node_name) as Button
		if btn == null:
			continue
		var cfg: Dictionary = SceneRouter.get_difficulty_config(diff_id)
		btn.text = L10n.t(str(cfg.get("label", diff_id)))
		btn.disabled = false
		var captured_id: String = diff_id
		btn.pressed.connect(func() -> void: _on_difficulty_button_pressed(captured_id))
		btn.mouse_entered.connect(_on_hover)
		_difficulty_buttons[diff_id] = btn


func _update_difficulty_ui() -> void:
	var cfg: Dictionary = SceneRouter.get_difficulty_config(_selected_difficulty)
	var accent: Dictionary = DIFFICULTY_ACCENTS.get(_selected_difficulty, DIFFICULTY_ACCENTS["normal"])

	if _selected_diff_label != null:
		_selected_diff_label.text = L10n.t(str(cfg.get("label", "Bình Thường (Chuẩn)")))
		_selected_diff_label.add_theme_color_override("font_color", accent["border"] as Color)

	var min_e: int = int(cfg.get("min_elites", 1))
	var max_e: int = int(cfg.get("max_elites", 1))
	var elite_text: String = "%d" % min_e if min_e == max_e else "%d-%d" % [min_e, max_e]
	var line1: String = L10n.t("HP Quái x%.2f  •  HP Boss x%.2f  •  Sát thương x%.2f") % [
		float(cfg.get("enemy_hp_mult", 1.0)),
		float(cfg.get("boss_hp_mult", 1.0)),
		float(cfg.get("damage_mult", 1.0))
	]
	var line2: String = L10n.t("Tốc độ x%.2f  •  Mật độ x%.2f  •  Tinh anh %s  •  XP x%.2f") % [
		float(cfg.get("enemy_speed_mult", 1.0)),
		float(cfg.get("spawn_rate_mult", 1.0)),
		elite_text,
		float(cfg.get("xp_gain_mult", 1.0))
	]
	var stats_text: String = "%s\n%s" % [line1, line2]
	if _diff_stats_label != null:
		_diff_stats_label.text = stats_text
	if _diff_modal_stats_lbl != null:
		_diff_modal_stats_lbl.text = stats_text

	for btn_dict: Dictionary in [_difficulty_buttons, _modal_diff_buttons]:
		for diff_id: String in SceneRouter.DIFFICULTY_ORDER:
			var btn: Button = btn_dict.get(diff_id, null) as Button
			if btn == null:
				continue
			var cfg_item: Dictionary = SceneRouter.get_difficulty_config(diff_id)
			btn.text = L10n.t(str(cfg_item.get("label", diff_id)))

			var is_active: bool = (diff_id == _selected_difficulty)
			var btn_accent: Dictionary = DIFFICULTY_ACCENTS.get(diff_id, DIFFICULTY_ACCENTS["normal"])
			var accent_col: Color = btn_accent["border"] as Color
			var active_bg: Color = btn_accent["bg"] as Color

			var normal_style := StyleBoxFlat.new()
			normal_style.content_margin_left = 6.0
			normal_style.content_margin_top = 6.0
			normal_style.content_margin_right = 6.0
			normal_style.content_margin_bottom = 6.0
			normal_style.set_border_width_all(2)
			if is_active:
				normal_style.bg_color = active_bg
				normal_style.border_color = accent_col
				btn.add_theme_color_override("font_color", Color(1.0, 0.984, 0.882, 1.0))
			else:
				normal_style.bg_color = Color(0.086, 0.102, 0.220, 0.96)
				normal_style.border_color = Color(0.286, 0.314, 0.486, 1.0)
				btn.add_theme_color_override("font_color", Color(0.84, 0.90, 0.98, 1.0))

			var hover_style := StyleBoxFlat.new()
			hover_style.content_margin_left = 6.0
			hover_style.content_margin_top = 6.0
			hover_style.content_margin_right = 6.0
			hover_style.content_margin_bottom = 6.0
			hover_style.set_border_width_all(2)
			hover_style.bg_color = active_bg.lightened(0.08) if is_active else Color(0.149, 0.184, 0.388, 0.98)
			hover_style.border_color = accent_col if is_active else Color(0.176, 0.886, 0.902, 1.0)

			var pressed_style := StyleBoxFlat.new()
			pressed_style.content_margin_left = 6.0
			pressed_style.content_margin_top = 6.0
			pressed_style.content_margin_right = 6.0
			pressed_style.content_margin_bottom = 6.0
			pressed_style.set_border_width_all(2)
			pressed_style.bg_color = Color(0.071, 0.212, 0.349, 1.0)
			pressed_style.border_color = Color(1.0, 0.882, 0.302, 1.0)

			btn.add_theme_stylebox_override("normal", normal_style)
			btn.add_theme_stylebox_override("hover", hover_style)
			btn.add_theme_stylebox_override("focus", hover_style)
			btn.add_theme_stylebox_override("pressed", pressed_style)
			btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.88, 1.0))
			btn.add_theme_color_override("font_focus_color", Color(1.0, 0.98, 0.88, 1.0))


func _populate_missions() -> void:
	_play_buttons.clear()
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()

	var generations: Array[GenerationData] = CampaignCatalog.get_generations()
	_grid.columns = maxi(1, generations.size())
	var completed_count: int = CampaignProgress.completed_missions.size()
	var perm_count: int = CampaignProgress.unlocked_permanent_upgrades.size()
	_summary_label.text = L10n.t("Hoàn thành: %d / %d màn  •  Nâng cấp vĩnh viễn đã nhận: %d / %d") % [
		completed_count,
		generations.size(),
		perm_count,
		generations.size()
	]

	for gen: GenerationData in generations:
		var card: Control = _build_generation_card(gen)
		_grid.add_child(card)


func _load_texture_cached(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		_tex_cache[path] = tex
		return tex
	return null


func _get_diagonal_stripe_texture(is_boss: bool) -> ImageTexture:
	var key: String = "boss" if is_boss else "locked"
	if _stripe_tex_cache.has(key):
		return _stripe_tex_cache[key] as ImageTexture
	var sz: int = 16
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var bg := Color(0.110, 0.055, 0.118, 1.0) if is_boss else Color(0.071, 0.078, 0.165, 1.0)
	var stripe := Color(0.180, 0.078, 0.165, 1.0) if is_boss else Color(0.110, 0.122, 0.243, 1.0)
	for y: int in range(sz):
		for x: int in range(sz):
			var band: int = (x + y) % 8
			img.set_pixel(x, y, stripe if band < 3 else bg)
	var tex := ImageTexture.create_from_image(img)
	_stripe_tex_cache[key] = tex
	return tex


func _build_glossy_arcade_stylebox(variant: String) -> StyleBoxTexture:
	if _cta_styles_cache.has(variant):
		return _cta_styles_cache[variant] as StyleBoxTexture

	var w: int = 24
	var h: int = 32
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var outer := Color(0.031, 0.027, 0.078, 1.0)
	var shine := Color(1.0, 0.953, 0.612, 1.0)
	var top_col := Color(1.0, 0.776, 0.180, 1.0)
	var mid_col := Color(1.0, 0.518, 0.102, 1.0)
	var bot_col := Color(0.820, 0.259, 0.039, 1.0)
	if variant == "hover":
		outer = Color(1.0, 0.882, 0.302, 1.0)
		shine = Color(1.0, 0.988, 0.780, 1.0)
		top_col = Color(1.0, 0.850, 0.280, 1.0)
		mid_col = Color(1.0, 0.610, 0.160, 1.0)
		bot_col = Color(0.880, 0.330, 0.070, 1.0)
	elif variant == "pressed":
		outer = Color(1.0, 0.882, 0.302, 1.0)
		shine = Color(0.820, 0.259, 0.039, 1.0)
		top_col = Color(0.880, 0.380, 0.070, 1.0)
		mid_col = Color(0.960, 0.510, 0.100, 1.0)
		bot_col = Color(1.0, 0.760, 0.200, 1.0)
	elif variant == "disabled":
		outer = Color(0.220, 0.251, 0.392, 0.85)
		shine = Color(0.149, 0.169, 0.290, 0.90)
		top_col = Color(0.102, 0.114, 0.220, 0.90)
		mid_col = Color(0.082, 0.094, 0.184, 0.90)
		bot_col = Color(0.059, 0.067, 0.141, 0.90)

	for y: int in range(h):
		for x: int in range(w):
			var c: Color = mid_col
			if x < 2 or x >= w - 2 or y < 2 or y >= h - 2:
				c = outer
			elif y < 4:
				c = shine
			else:
				var t: float = clampf(float(y - 4) / float(maxi(1, h - 7)), 0.0, 1.0)
				c = top_col.lerp(mid_col, t * 2.0) if t < 0.5 else mid_col.lerp(bot_col, (t - 0.5) * 2.0)
			img.set_pixel(x, y, c)

	var tex := ImageTexture.create_from_image(img)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 4.0
	sb.texture_margin_top = 6.0
	sb.texture_margin_right = 4.0
	sb.texture_margin_bottom = 6.0
	sb.content_margin_left = 10.0
	sb.content_margin_top = 6.0
	sb.content_margin_right = 10.0
	sb.content_margin_bottom = 6.0
	_cta_styles_cache[variant] = sb
	return sb


func _build_generation_card(gen: GenerationData) -> Control:
	var unlocked: bool = CampaignProgress.is_mission_unlocked(gen.id)
	var completed: bool = CampaignProgress.is_mission_completed(gen.id)
	var perm_claimed: bool = CampaignProgress.has_permanent_upgrade(gen.permanent_upgrade_id)
	var is_playable_active: bool = unlocked and gen.is_playable_in_build
	var is_final_boss: bool = (gen.id == "s27")

	var card_slot := MarginContainer.new()
	card_slot.name = "CardSlot_%s" % gen.id
	card_slot.custom_minimum_size = Vector2(CARD_WIDTH, 646.0)
	card_slot.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	card_slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card_slot.clip_contents = false
	card_slot.add_theme_constant_override("margin_left", 0)
	card_slot.add_theme_constant_override("margin_top", 16)
	card_slot.add_theme_constant_override("margin_right", 0)
	card_slot.add_theme_constant_override("margin_bottom", 4)

	var card := PanelContainer.new()
	card.name = "CardPanel_%s" % gen.id
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.clip_contents = false

	var style := StyleBoxFlat.new()
	style.content_margin_left = 12.0
	style.content_margin_top = 10.0
	style.content_margin_right = 12.0
	style.content_margin_bottom = 12.0
	if is_playable_active:
		style.bg_color = Color(0.067, 0.078, 0.173, 0.98)
		style.border_color = Color(1.0, 0.882, 0.302, 1.0)
		style.set_border_width_all(3)
	elif is_final_boss:
		style.bg_color = Color(0.086, 0.051, 0.110, 0.96)
		style.border_color = Color(0.620, 0.165, 0.294, 1.0)
		style.set_border_width_all(2)
	else:
		style.bg_color = Color(0.055, 0.063, 0.133, 0.95)
		style.border_color = Color(0.263, 0.286, 0.420, 1.0)
		style.set_border_width_all(2)
	card.add_theme_stylebox_override("panel", style)
	card_slot.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 11)
	card.add_child(vbox)

	# Floating top-right status badge anchored inside card_slot's 16px top margin
	var badge_anchor := Control.new()
	badge_anchor.custom_minimum_size = Vector2(0, 4)
	badge_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_anchor.clip_contents = false
	vbox.add_child(badge_anchor)

	var status_badge := PanelContainer.new()
	status_badge.name = "StatusBadge"
	status_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	status_badge.offset_top = -25.0
	status_badge.offset_bottom = 0.0
	status_badge.offset_right = -2.0
	status_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN

	var badge_style := StyleBoxFlat.new()
	badge_style.content_margin_left = 12.0
	badge_style.content_margin_top = 3.0
	badge_style.content_margin_right = 12.0
	badge_style.content_margin_bottom = 3.0
	badge_style.set_border_width_all(2)

	var status_lbl := Label.new()
	status_lbl.add_theme_font_size_override("font_size", 13)
	status_lbl.add_theme_font_override("font", UiTypography.FONT_SUBHEAD)
	status_lbl.add_theme_color_override("font_outline_color", Color(0.031, 0.027, 0.078, 1.0))
	status_lbl.add_theme_constant_override("outline_size", 2)

	if completed:
		badge_style.bg_color = Color(0.118, 0.788, 0.420, 1.0)
		badge_style.border_color = Color(0.96, 0.98, 1.0, 1.0)
		status_lbl.text = L10n.t("[Đã hoàn thành]")
		status_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	elif is_final_boss and not unlocked:
		badge_style.bg_color = Color(0.902, 0.224, 0.388, 1.0)
		badge_style.border_color = Color(0.96, 0.98, 1.0, 1.0)
		status_lbl.text = L10n.t("TRÙM CUỐI")
		status_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	elif unlocked:
		badge_style.bg_color = Color(0.118, 0.788, 0.420, 1.0)
		badge_style.border_color = Color(0.96, 0.98, 1.0, 1.0)
		status_lbl.text = L10n.t("[Đã mở khóa]")
		status_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	else:
		badge_style.bg_color = Color(0.192, 0.212, 0.329, 1.0)
		badge_style.border_color = Color(0.545, 0.576, 0.769, 1.0)
		status_lbl.text = L10n.t("[Chưa mở khóa]")
		status_lbl.add_theme_color_override("font_color", Color(0.89, 0.92, 1.0, 1.0))
	status_badge.add_theme_stylebox_override("panel", badge_style)
	status_badge.add_child(status_lbl)
	badge_anchor.add_child(status_badge)

	# Framed Stage Preview Thumbnail
	var preview_frame := PanelContainer.new()
	preview_frame.custom_minimum_size = Vector2(0, 232)
	preview_frame.clip_contents = true
	preview_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pf_style := StyleBoxFlat.new()
	pf_style.set_content_margin_all(0)
	pf_style.set_border_width_all(2)
	pf_style.bg_color = Color(0.031, 0.027, 0.078, 1.0)
	if is_playable_active:
		pf_style.border_color = Color(0.290, 0.325, 0.529, 1.0)
	elif is_final_boss:
		pf_style.border_color = Color(0.620, 0.165, 0.294, 1.0)
	else:
		pf_style.border_color = Color(0.263, 0.286, 0.420, 1.0)
	preview_frame.add_theme_stylebox_override("panel", pf_style)
	vbox.add_child(preview_frame)

	var preview_stack := Control.new()
	preview_stack.set_anchors_preset(Control.PRESET_FULL_RECT)
	preview_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_frame.add_child(preview_stack)

	var stage_pill_text: String = L10n.t("MÀN %02d • %s") % [gen.index, gen.code]

	if is_playable_active and STAGE_PREVIEW_PATHS.has(gen.id):
		var preview_tex: Texture2D = _load_texture_cached(str(STAGE_PREVIEW_PATHS[gen.id]))
		if preview_tex != null:
			var bg_tex := TextureRect.new()
			bg_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
			bg_tex.texture = preview_tex
			bg_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
			preview_stack.add_child(bg_tex)
		else:
			var fallback_bg := TextureRect.new()
			fallback_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
			fallback_bg.texture = _get_diagonal_stripe_texture(is_final_boss)
			fallback_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			fallback_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			fallback_bg.stretch_mode = TextureRect.STRETCH_TILE
			fallback_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			preview_stack.add_child(fallback_bg)

		# Subtle dark bottom gradient bar behind mini-portraits
		var strip_backdrop := ColorRect.new()
		strip_backdrop.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		strip_backdrop.offset_top = -54.0
		strip_backdrop.color = Color(0.031, 0.027, 0.078, 0.62)
		strip_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview_stack.add_child(strip_backdrop)

		# Top-left stage code pill
		var stage_pill := _make_stage_code_pill(stage_pill_text, Color(1.0, 0.882, 0.302, 1.0))
		stage_pill.position = Vector2(8, 8)
		preview_stack.add_child(stage_pill)

		# Bottom mini-portrait strip (Sam + stage boss/NPC/item icons)
		var loaded_strip_textures: Array[Texture2D] = []
		var icon_paths: Array = STAGE_STRIP_ICON_PATHS.get(gen.id, []) as Array
		for icon_path_v: Variant in icon_paths:
			var p_tex: Texture2D = _load_texture_cached(str(icon_path_v))
			if p_tex != null:
				loaded_strip_textures.append(p_tex)

		if not loaded_strip_textures.is_empty():
			var strip := HBoxContainer.new()
			strip.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
			strip.offset_left = 8.0
			strip.offset_top = -48.0
			strip.offset_bottom = -6.0
			strip.add_theme_constant_override("separation", 6)
			strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			preview_stack.add_child(strip)

			for p_tex: Texture2D in loaded_strip_textures:
				var tile := PanelContainer.new()
				tile.custom_minimum_size = Vector2(42, 42)
				tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var ts := StyleBoxFlat.new()
				ts.bg_color = Color(0.055, 0.067, 0.165, 0.94)
				ts.border_color = Color(0.031, 0.027, 0.078, 1.0)
				ts.set_border_width_all(2)
				ts.set_content_margin_all(2)
				tile.add_theme_stylebox_override("panel", ts)
				var tr := TextureRect.new()
				tr.texture = p_tex
				tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if p_tex.get_width() >= 64 else CanvasItem.TEXTURE_FILTER_NEAREST
				tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
				tile.add_child(tr)
				strip.add_child(tile)
	else:
		var stripe_rect := TextureRect.new()
		stripe_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		stripe_rect.texture = _get_diagonal_stripe_texture(is_final_boss)
		stripe_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		stripe_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stripe_rect.stretch_mode = TextureRect.STRETCH_TILE
		stripe_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview_stack.add_child(stripe_rect)

		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview_stack.add_child(center)

		var lock_vbox := VBoxContainer.new()
		lock_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		lock_vbox.add_theme_constant_override("separation", 8)
		lock_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center.add_child(lock_vbox)

		var icon_path: String = ICON_SKULL_PATH if is_final_boss else ICON_LOCK_PATH
		var emblem_tex: Texture2D = _load_texture_cached(icon_path)
		if emblem_tex != null:
			var emblem_center := CenterContainer.new()
			emblem_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var emblem := TextureRect.new()
			emblem.custom_minimum_size = Vector2(48, 48)
			emblem.texture = emblem_tex
			emblem.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
			emblem_center.add_child(emblem)
			lock_vbox.add_child(emblem_center)

		var pill_col: Color = Color(0.902, 0.224, 0.388, 1.0) if is_final_boss else Color(0.45, 0.49, 0.68, 1.0)
		var locked_pill := _make_stage_code_pill(stage_pill_text, pill_col)
		lock_vbox.add_child(locked_pill)

	# Title row: S1 — Viện Nghiên Cứu Hà Nội
	var title_lbl := Label.new()
	title_lbl.text = "%s — %s" % [gen.code, L10n.t(gen.region_name)]
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_subhead_style(title_lbl, 21)
	if is_playable_active:
		title_lbl.add_theme_color_override("font_color", Color(1.0, 0.882, 0.302, 1.0))
	elif is_final_boss:
		title_lbl.add_theme_color_override("font_color", Color(1.0, 0.39, 0.56, 1.0))
	else:
		title_lbl.add_theme_color_override("font_color", Color(0.176, 0.886, 0.902, 1.0))
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(title_lbl)

	# Description / Feature line
	var desc_lbl := Label.new()
	desc_lbl.text = "%s: %s\n%s" % [L10n.t(gen.feature_name), L10n.t(gen.suggested_item), L10n.t(gen.permanent_upgrade_desc)]
	desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 13)
	desc_lbl.add_theme_color_override("font_color", Color(0.769, 0.812, 0.910, 1.0))
	vbox.add_child(desc_lbl)

	# Playable stages: 2x2 Clear Badges Grid
	if gen.is_playable_in_build:
		vbox.add_child(_build_clear_badges_row(gen.id))

	# Permanent upgrade claim status
	var claim_lbl := Label.new()
	claim_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	claim_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	claim_lbl.add_theme_font_size_override("font_size", 15)
	if perm_claimed:
		claim_lbl.text = L10n.t("Trạng thái nâng cấp: Đã nhận")
		claim_lbl.add_theme_color_override("font_color", Color(1.0, 0.882, 0.302, 1.0))
	else:
		claim_lbl.text = L10n.t("Trạng thái nâng cấp: Chưa nhận")
		claim_lbl.add_theme_color_override("font_color", Color(0.588, 0.663, 0.776, 1.0))
	vbox.add_child(claim_lbl)

	var bottom_spacer := Control.new()
	bottom_spacer.custom_minimum_size = Vector2(2, 2)
	bottom_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bottom_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(bottom_spacer)

	# Bottom Primary CTA Button
	if gen.is_playable_in_build:
		var play_btn := Button.new()
		play_btn.name = "PlayButton_%s" % gen.id
		play_btn.custom_minimum_size = Vector2(0, 52)
		play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		play_btn.text = ("» " + L10n.t("Chơi lại màn")) if completed else ("» " + L10n.t("Chơi màn"))
		play_btn.disabled = not unlocked
		_apply_play_button_styles(play_btn, unlocked)
		var gen_id: String = gen.id
		play_btn.pressed.connect(func() -> void: _on_play_mission(gen_id))
		play_btn.mouse_entered.connect(_on_hover)
		vbox.add_child(play_btn)
		if not play_btn.disabled:
			_play_buttons.append(play_btn)
	else:
		var upcoming_btn := Button.new()
		upcoming_btn.name = "UpcomingButton_%s" % gen.id
		upcoming_btn.custom_minimum_size = Vector2(0, 52)
		upcoming_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		upcoming_btn.text = L10n.t("★ Chưa triển khai (Giai đoạn sau)")
		upcoming_btn.disabled = true
		_apply_play_button_styles(upcoming_btn, false)
		upcoming_btn.pressed.connect(_on_upcoming_stage_pressed)
		vbox.add_child(upcoming_btn)

	return card_slot


func _make_stage_code_pill(text_val: String, border_col: Color) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.031, 0.027, 0.078, 0.92)
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.content_margin_left = 8.0
	sb.content_margin_top = 2.0
	sb.content_margin_right = 8.0
	sb.content_margin_bottom = 2.0
	pill.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.text = text_val
	lbl.add_theme_font_override("font", UiTypography.FONT_SUBHEAD)
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.945, 0.722, 1.0))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pill.add_child(lbl)
	return pill


func _load_diff_icon(diff_id: String) -> Texture2D:
	if _icon_cache.has(diff_id):
		return _icon_cache[diff_id] as Texture2D
	var path: String = str(DIFFICULTY_ICON_PATHS.get(diff_id, ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		_icon_cache[diff_id] = tex
		return tex
	return null


func _build_clear_badges_row(mission_id: String) -> GridContainer:
	var row := GridContainer.new()
	row.name = "BadgeRow"
	row.columns = 2
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)

	for diff_id: String in SceneRouter.DIFFICULTY_ORDER:
		var cfg: Dictionary = SceneRouter.get_difficulty_config(diff_id)
		var cleared: bool = CampaignProgress.is_difficulty_cleared(mission_id, diff_id)
		var accent: Dictionary = DIFFICULTY_ACCENTS.get(diff_id, DIFFICULTY_ACCENTS["normal"])
		var accent_col: Color = accent["border"] as Color

		var pill := PanelContainer.new()
		pill.name = str(BADGE_NODE_NAMES.get(diff_id, "Badge" + diff_id.capitalize()))
		pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pill.clip_contents = false
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.tooltip_text = "%s: %s" % [
			L10n.t(str(cfg.get("label", diff_id))),
			L10n.t("Đã vượt qua") if cleared else L10n.t("Chưa vượt qua")
		]

		var pill_style := StyleBoxFlat.new()
		pill_style.content_margin_left = 8.0
		pill_style.content_margin_top = 7.0
		pill_style.content_margin_right = 8.0
		pill_style.content_margin_bottom = 7.0
		pill_style.set_border_width_all(2 if cleared else 1)
		if cleared:
			pill_style.bg_color = accent["bg"] as Color
			pill_style.border_color = accent_col
		else:
			pill_style.bg_color = Color(0.067, 0.078, 0.165, 0.90)
			pill_style.border_color = Color(0.353, 0.392, 0.565, 0.85)
		pill.add_theme_stylebox_override("panel", pill_style)

		var inner := HBoxContainer.new()
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		inner.add_theme_constant_override("separation", 4)
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_child(inner)

		var icon_tex: Texture2D = _load_diff_icon(diff_id)
		if icon_tex != null:
			var icon_rect := TextureRect.new()
			icon_rect.name = "MedalIcon"
			icon_rect.texture = icon_tex
			icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			icon_rect.custom_minimum_size = Vector2(20, 20)
			icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon_rect.modulate = Color.WHITE if cleared else Color(0.72, 0.78, 0.90, 0.76)
			inner.add_child(icon_rect)

		var lbl := Label.new()
		lbl.name = "BadgeLabel"
		lbl.text = L10n.t(str(cfg.get("short_label", diff_id)))
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.clip_contents = false
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override(
			"font_color",
			(accent["text"] as Color) if cleared else Color(0.74, 0.80, 0.92, 0.96)
		)
		inner.add_child(lbl)
		row.add_child(pill)

	return row


func _apply_play_button_styles(play_btn: Button, is_active: bool = true) -> void:
	play_btn.add_theme_stylebox_override("normal", _build_glossy_arcade_stylebox("normal" if is_active else "disabled"))
	play_btn.add_theme_stylebox_override("hover", _build_glossy_arcade_stylebox("hover" if is_active else "disabled"))
	play_btn.add_theme_stylebox_override("focus", _build_glossy_arcade_stylebox("hover" if is_active else "disabled"))
	play_btn.add_theme_stylebox_override("pressed", _build_glossy_arcade_stylebox("pressed" if is_active else "disabled"))
	play_btn.add_theme_stylebox_override("disabled", _build_glossy_arcade_stylebox("disabled"))
	play_btn.add_theme_font_override("font", UiTypography.FONT_HEAD)
	play_btn.add_theme_font_size_override("font_size", 19 if is_active else 14)
	if is_active:
		var ink := Color(0.078, 0.035, 0.016, 1.0)
		play_btn.add_theme_color_override("font_color", ink)
		play_btn.add_theme_color_override("font_hover_color", ink)
		play_btn.add_theme_color_override("font_focus_color", ink)
		play_btn.add_theme_color_override("font_pressed_color", ink)
		play_btn.add_theme_constant_override("outline_size", 0)
	else:
		play_btn.add_theme_color_override("font_disabled_color", Color(0.52, 0.58, 0.72, 0.84))
		play_btn.add_theme_constant_override("outline_size", 2)


func _configure_focus_neighbors() -> void:
	if not is_inside_tree():
		return
	var first_play: Button = _play_buttons[0] if not _play_buttons.is_empty() else null
	var last_play: Button = _play_buttons[_play_buttons.size() - 1] if not _play_buttons.is_empty() else null

	# Skip hidden DifficultyPanel controls while DifficultyPanel is hidden
	if _difficulty_panel != null and _difficulty_panel.visible:
		var easy_btn: Button = _difficulty_buttons.get("easy", null) as Button
		var normal_btn: Button = _difficulty_buttons.get("normal", null) as Button
		var hard_btn: Button = _difficulty_buttons.get("hard", null) as Button
		var nightmare_btn: Button = _difficulty_buttons.get("nightmare", null) as Button
		if easy_btn != null and normal_btn != null and hard_btn != null and nightmare_btn != null:
			easy_btn.focus_neighbor_top = easy_btn.get_path_to(_back_btn)
			easy_btn.focus_neighbor_right = easy_btn.get_path_to(normal_btn)
			easy_btn.focus_neighbor_bottom = easy_btn.get_path_to(hard_btn)
			normal_btn.focus_neighbor_top = normal_btn.get_path_to(_back_btn)
			normal_btn.focus_neighbor_left = normal_btn.get_path_to(easy_btn)
			normal_btn.focus_neighbor_bottom = normal_btn.get_path_to(nightmare_btn)
			hard_btn.focus_neighbor_top = hard_btn.get_path_to(easy_btn)
			hard_btn.focus_neighbor_right = hard_btn.get_path_to(nightmare_btn)
			hard_btn.focus_neighbor_bottom = hard_btn.get_path_to(first_play if first_play != null else _back_btn)
			nightmare_btn.focus_neighbor_top = nightmare_btn.get_path_to(normal_btn)
			nightmare_btn.focus_neighbor_left = nightmare_btn.get_path_to(hard_btn)
			nightmare_btn.focus_neighbor_bottom = nightmare_btn.get_path_to(first_play if first_play != null else _back_btn)

	if _back_btn != null:
		if _sfx_btn != null:
			_back_btn.focus_neighbor_right = _back_btn.get_path_to(_sfx_btn)
			_sfx_btn.focus_neighbor_left = _sfx_btn.get_path_to(_back_btn)
		if first_play != null:
			_back_btn.focus_neighbor_bottom = _back_btn.get_path_to(first_play)
			_back_btn.focus_neighbor_top = _back_btn.get_path_to(last_play)
			if _sfx_btn != null:
				_sfx_btn.focus_neighbor_bottom = _sfx_btn.get_path_to(first_play)
				_sfx_btn.focus_neighbor_top = _sfx_btn.get_path_to(last_play)
		else:
			var fallback: Control = _prev_btn if _prev_btn != null else _back_btn
			_back_btn.focus_neighbor_bottom = _back_btn.get_path_to(fallback)
			_back_btn.focus_neighbor_top = _back_btn.get_path_to(fallback)

	if _prev_btn != null and _next_btn != null:
		_prev_btn.focus_neighbor_right = _prev_btn.get_path_to(_next_btn)
		_next_btn.focus_neighbor_left = _next_btn.get_path_to(_prev_btn)
		_prev_btn.focus_neighbor_top = _prev_btn.get_path_to(_back_btn)
		_next_btn.focus_neighbor_top = _next_btn.get_path_to(_sfx_btn if _sfx_btn != null else _back_btn)
		if first_play != null:
			_prev_btn.focus_neighbor_bottom = _prev_btn.get_path_to(first_play)
			_next_btn.focus_neighbor_bottom = _next_btn.get_path_to(first_play)

	var n: int = _play_buttons.size()
	for i: int in range(n):
		var btn: Button = _play_buttons[i]
		var prev_btn: Button = _play_buttons[(i - 1 + n) % n]
		var next_btn: Button = _play_buttons[(i + 1) % n]
		btn.focus_neighbor_left = btn.get_path_to(prev_btn)
		btn.focus_neighbor_right = btn.get_path_to(next_btn)
		btn.focus_neighbor_top = btn.get_path_to(_back_btn)
		btn.focus_neighbor_bottom = btn.get_path_to(next_btn if i + 1 < n else _back_btn)


func _on_mission_scroll_gui_input(event: InputEvent) -> void:
	if _scroll == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var delta: int = -72 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 72
			_scroll.scroll_horizontal = maxi(0, _scroll.scroll_horizontal + delta)
			_update_carousel_counter()
			get_viewport().set_input_as_handled()


func _on_scroll_value_changed(_val: float) -> void:
	_update_carousel_counter()


func _on_carousel_prev_pressed() -> void:
	AudioManager.play_ui("ui_click")
	_nudge_carousel(-1)


func _on_carousel_next_pressed() -> void:
	AudioManager.play_ui("ui_click")
	_nudge_carousel(1)


func _nudge_carousel(dir: int) -> void:
	if _scroll == null or _grid == null:
		return
	var total: int = _grid.get_child_count()
	if total <= 0:
		return
	_current_card_index = clampi(_current_card_index + dir, 0, total - 1)
	var target_node: Control = _grid.get_child(_current_card_index) as Control
	if target_node != null:
		var target_x: int = maxi(0, int(roundf(float(_current_card_index) * CARD_STEP)))
		var reduce_flash: bool = bool(CampaignProgress.settings.get("reduce_flash", false))
		if DisplayServer.get_name() == "headless" or reduce_flash:
			_scroll.scroll_horizontal = target_x
		else:
			var tw: Tween = create_tween()
			tw.tween_property(_scroll, "scroll_horizontal", target_x, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_update_carousel_counter()


func _update_carousel_counter() -> void:
	if _counter_label == null or _grid == null:
		return
	var total: int = maxi(1, _grid.get_child_count())
	if _scroll != null:
		_current_card_index = clampi(int(roundf(float(_scroll.scroll_horizontal) / CARD_STEP)), 0, total - 1)
	_counter_label.text = L10n.t("Màn %d / %d") % [_current_card_index + 1, total]


func _on_difficulty_button_pressed(diff_id: String) -> void:
	AudioManager.play_ui("ui_click")
	select_difficulty(diff_id)


func _on_upcoming_stage_pressed() -> void:
	AudioManager.play_ui("ui_hover")


func _on_progress_changed() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_populate_missions()
	CampaignProgress.apply_font_scale_to_tree(_grid)
	_configure_focus_neighbors()
	_update_carousel_counter()


func _unhandled_input(event: InputEvent) -> void:
	if _diff_modal_overlay != null and _diff_modal_overlay.visible and event.is_action_pressed("pause_game"):
		get_viewport().set_input_as_handled()
		_on_cancel_difficulty_popup()


func _build_difficulty_popup() -> void:
	if _diff_modal_overlay != null:
		return
	_diff_modal_overlay = ColorRect.new()
	_diff_modal_overlay.name = "DifficultySelectOverlay"
	_diff_modal_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_diff_modal_overlay.color = Color(0.02, 0.02, 0.07, 0.86)
	_diff_modal_overlay.visible = false
	_diff_modal_overlay.z_index = 40
	add_child(_diff_modal_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_diff_modal_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "DifficultyModalPanel"
	panel.custom_minimum_size = Vector2(484.0, 0.0)
	var frame_tex: Texture2D = _load_texture_cached(CYBER_FRAME_PATH)
	if frame_tex != null:
		var sb := StyleBoxTexture.new()
		sb.texture = frame_tex
		sb.texture_margin_left = 16.0
		sb.texture_margin_top = 16.0
		sb.texture_margin_right = 16.0
		sb.texture_margin_bottom = 16.0
		sb.content_margin_left = 14.0
		sb.content_margin_top = 16.0
		sb.content_margin_right = 14.0
		sb.content_margin_bottom = 16.0
		panel.add_theme_stylebox_override("panel", sb)
	else:
		var fallback_sb := StyleBoxFlat.new()
		fallback_sb.bg_color = Color(0.055, 0.063, 0.149, 0.98)
		fallback_sb.border_color = Color(0.176, 0.886, 0.902, 1.0)
		fallback_sb.set_border_width_all(2)
		fallback_sb.set_content_margin_all(14)
		panel.add_theme_stylebox_override("panel", fallback_sb)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	_diff_modal_title = Label.new()
	_diff_modal_title.text = L10n.t("CHỌN ĐỘ KHÓ")
	_diff_modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_head_style(_diff_modal_title, 26)
	_diff_modal_title.add_theme_color_override("font_color", Color(1.0, 0.882, 0.302, 1.0))
	vbox.add_child(_diff_modal_title)

	_diff_modal_stage_lbl = Label.new()
	_diff_modal_stage_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_diff_modal_stage_lbl.add_theme_color_override("font_color", Color(0.714, 0.984, 1.0, 1.0))
	_diff_modal_stage_lbl.add_theme_font_override("font", UiTypography.FONT_SUBHEAD)
	_diff_modal_stage_lbl.add_theme_font_size_override("font_size", 17)
	_diff_modal_stage_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_diff_modal_stage_lbl)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	vbox.add_child(grid)

	_modal_diff_buttons.clear()
	for diff_id: String in SceneRouter.DIFFICULTY_ORDER:
		var cfg: Dictionary = SceneRouter.get_difficulty_config(diff_id)
		var btn := Button.new()
		btn.name = "ModalDiff_%s" % diff_id
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 50.0)
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		btn.text = L10n.t(str(cfg.get("label", diff_id)))
		btn.icon = _load_diff_icon(diff_id)
		btn.expand_icon = true
		btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.add_theme_constant_override("icon_max_width", 22)
		btn.add_theme_constant_override("h_separation", 5)
		btn.add_theme_font_size_override("font_size", 12)
		var captured: String = diff_id
		btn.pressed.connect(func() -> void: _on_difficulty_button_pressed(captured))
		btn.mouse_entered.connect(_on_hover)
		grid.add_child(btn)
		_modal_diff_buttons[diff_id] = btn

	_diff_modal_stats_lbl = Label.new()
	_diff_modal_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_diff_modal_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_diff_modal_stats_lbl.add_theme_color_override("font_color", Color(0.769, 0.835, 0.941, 0.96))
	_diff_modal_stats_lbl.add_theme_font_size_override("font_size", 13)
	vbox.add_child(_diff_modal_stats_lbl)

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	vbox.add_child(action_row)

	_diff_modal_cancel_btn = Button.new()
	_diff_modal_cancel_btn.name = "ModalCancelButton"
	_diff_modal_cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_diff_modal_cancel_btn.custom_minimum_size = Vector2(0.0, 48.0)
	_diff_modal_cancel_btn.add_theme_font_size_override("font_size", 16)
	_diff_modal_cancel_btn.text = L10n.t("Hủy")
	_diff_modal_cancel_btn.pressed.connect(_on_cancel_difficulty_popup)
	_diff_modal_cancel_btn.mouse_entered.connect(_on_hover)
	action_row.add_child(_diff_modal_cancel_btn)

	_diff_modal_start_btn = Button.new()
	_diff_modal_start_btn.name = "ModalStartButton"
	_diff_modal_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_diff_modal_start_btn.custom_minimum_size = Vector2(0.0, 48.0)
	_diff_modal_start_btn.text = "» " + L10n.t("Bắt đầu")
	_apply_play_button_styles(_diff_modal_start_btn, true)
	_diff_modal_start_btn.pressed.connect(_on_confirm_start_mission)
	_diff_modal_start_btn.mouse_entered.connect(_on_hover)
	action_row.add_child(_diff_modal_start_btn)

	var m_easy := _modal_diff_buttons.get("easy", null) as Button
	var m_norm := _modal_diff_buttons.get("normal", null) as Button
	var m_hard := _modal_diff_buttons.get("hard", null) as Button
	var m_nm := _modal_diff_buttons.get("nightmare", null) as Button
	if m_easy != null and m_norm != null and m_hard != null and m_nm != null:
		m_easy.focus_neighbor_left = m_easy.get_path_to(m_norm)
		m_easy.focus_neighbor_right = m_easy.get_path_to(m_norm)
		m_easy.focus_neighbor_top = m_easy.get_path_to(_diff_modal_cancel_btn)
		m_easy.focus_neighbor_bottom = m_easy.get_path_to(m_hard)
		m_norm.focus_neighbor_left = m_norm.get_path_to(m_easy)
		m_norm.focus_neighbor_right = m_norm.get_path_to(m_easy)
		m_norm.focus_neighbor_top = m_norm.get_path_to(_diff_modal_start_btn)
		m_norm.focus_neighbor_bottom = m_norm.get_path_to(m_nm)
		m_hard.focus_neighbor_left = m_hard.get_path_to(m_nm)
		m_hard.focus_neighbor_right = m_hard.get_path_to(m_nm)
		m_hard.focus_neighbor_top = m_hard.get_path_to(m_easy)
		m_hard.focus_neighbor_bottom = m_hard.get_path_to(_diff_modal_cancel_btn)
		m_nm.focus_neighbor_left = m_nm.get_path_to(m_hard)
		m_nm.focus_neighbor_right = m_nm.get_path_to(m_hard)
		m_nm.focus_neighbor_top = m_nm.get_path_to(m_norm)
		m_nm.focus_neighbor_bottom = m_nm.get_path_to(_diff_modal_start_btn)
		_diff_modal_cancel_btn.focus_neighbor_left = _diff_modal_cancel_btn.get_path_to(_diff_modal_start_btn)
		_diff_modal_cancel_btn.focus_neighbor_right = _diff_modal_cancel_btn.get_path_to(_diff_modal_start_btn)
		_diff_modal_cancel_btn.focus_neighbor_top = _diff_modal_cancel_btn.get_path_to(m_hard)
		_diff_modal_cancel_btn.focus_neighbor_bottom = _diff_modal_cancel_btn.get_path_to(m_easy)
		_diff_modal_start_btn.focus_neighbor_left = _diff_modal_start_btn.get_path_to(_diff_modal_cancel_btn)
		_diff_modal_start_btn.focus_neighbor_right = _diff_modal_start_btn.get_path_to(_diff_modal_cancel_btn)
		_diff_modal_start_btn.focus_neighbor_top = _diff_modal_start_btn.get_path_to(m_nm)
		_diff_modal_start_btn.focus_neighbor_bottom = _diff_modal_start_btn.get_path_to(m_norm)


func _on_play_mission(mission_id: String) -> void:
	if not CampaignProgress.is_mission_unlocked(mission_id):
		return
	var gen_check: GenerationData = CampaignCatalog.get_generation(mission_id)
	if gen_check != null and not gen_check.is_playable_in_build:
		return
	AudioManager.play_ui("ui_click")
	_pending_mission_id = mission_id
	if _diff_modal_overlay != null:
		var gen: GenerationData = CampaignCatalog.get_generation(mission_id)
		if _diff_modal_stage_lbl != null:
			_diff_modal_stage_lbl.text = ("%s — %s" % [gen.code, L10n.t(gen.region_name)]) if gen != null else mission_id.to_upper()
		_update_difficulty_ui()
		_diff_modal_overlay.visible = true
		var mpanel: Control = _diff_modal_overlay.find_child("DifficultyModalPanel", true, false) as Control
		SceneRouter.play_pop_in(mpanel)
		if _diff_modal_start_btn != null:
			_diff_modal_start_btn.grab_focus()
		return
	SceneRouter.set_selected_difficulty(_selected_difficulty)
	SceneRouter.start_mission(mission_id)


func _on_confirm_start_mission() -> void:
	AudioManager.play_ui("ui_click")
	SceneRouter.trigger_button_fx(_diff_modal_start_btn)
	if _diff_modal_overlay != null:
		_diff_modal_overlay.visible = false
	if not _pending_mission_id.is_empty():
		var target_id: String = _pending_mission_id
		_pending_mission_id = ""
		SceneRouter.set_selected_difficulty(_selected_difficulty)
		SceneRouter.start_mission(target_id)


func _on_cancel_difficulty_popup() -> void:
	AudioManager.play_ui("ui_click")
	_pending_mission_id = ""
	if _diff_modal_overlay != null:
		_diff_modal_overlay.visible = false


func _on_back_pressed() -> void:
	AudioManager.play_ui("ui_click")
	SceneRouter.trigger_button_fx(_back_btn)
	SceneRouter.go_to_main_menu()


func _on_hover() -> void:
	AudioManager.play_ui("ui_hover")
