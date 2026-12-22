extends Control

const FONT_KO_PIXEL: Font = preload("res://assets/fonts/Galmuri11.ttf")
const DIFFICULTY_ICON_PATHS: Dictionary = {
	"easy": "res://assets/icons/badge_medal_bronze.png",
	"normal": "res://assets/icons/badge_medal_silver.png",
	"hard": "res://assets/icons/badge_medal_gold.png",
	"nightmare": "res://assets/icons/badge_trophy_diamond.png"
}
const DIFFICULTY_ACCENTS: Dictionary = {
	"easy": {"border": Color(0.118, 0.788, 0.420, 1.0), "bg": Color(0.04, 0.20, 0.14, 0.96)},
	"normal": {"border": Color(0.176, 0.886, 0.902, 1.0), "bg": Color(0.05, 0.16, 0.28, 0.96)},
	"hard": {"border": Color(1.0, 0.776, 0.180, 1.0), "bg": Color(0.24, 0.14, 0.04, 0.96)},
	"nightmare": {"border": Color(0.902, 0.224, 0.388, 1.0), "bg": Color(0.26, 0.05, 0.14, 0.96)}
}

@onready var _continue_btn: Button = %ContinueButton
@onready var _new_game_btn: Button = %NewGameButton
@onready var _mission_select_btn: Button = %MissionSelectButton
@onready var _profile_btn: Button = %ProfileButton
@onready var _settings_btn: Button = %SettingsButton
@onready var _quit_btn: Button = %QuitButton
@onready var _status_label: Label = %StatusLabel
@onready var _confirm_overlay: ColorRect = %ConfirmNewGameOverlay
@onready var _confirm_vbox: VBoxContainer = %ConfirmVBox
@onready var _confirm_title: Label = %ConfirmTitle
@onready var _confirm_body: Label = %ConfirmBody
@onready var _cancel_new_game_btn: Button = %CancelNewGameButton
@onready var _confirm_new_game_btn: Button = %ConfirmNewGameButton
@onready var _sfx_btn: Button = %SfxTogglePill
@onready var _title_stack: VBoxContainer = %TitleStack
@onready var _title_logo_stage: Control = %TitleLogoStage
@onready var _title_logo_rig: Node2D = %TitleLogoRig
@onready var _title_logo_sprite: Sprite2D = %TitleLogoSprite
@onready var _title_line_1: Label = %TitleLine1
@onready var _hero_s_label: Label = %HeroSLabel
@onready var _tagline_label: Label = %TaglineLabel
@onready var _cta_hint_label: Label = %CtaHintLabel

var _lang_btn: Button = null
var _lang_popup: PanelContainer = null
var _cta_styles_cache: Dictionary = {}
var _ambience_time: float = 0.0
var _logo_base_scale: Vector2 = Vector2(0.515, 0.515)
var _logo_glow_sprite: Sprite2D = null
var _fireflies: Array[Dictionary] = []
var _ambience_layer: Control = null
var _new_game_difficulty: String = SceneRouter.DEFAULT_DIFFICULTY
var _new_game_diff_buttons: Dictionary = {}
var _new_game_diff_header: Label = null
var _new_game_diff_stats: Label = null
var _diff_icon_cache: Dictionary = {}


func _ready() -> void:
	get_tree().paused = false
	if _title_line_1 != null:
		_title_line_1.set_meta("_l10n_ignore", true)
	if _hero_s_label != null:
		_hero_s_label.set_meta("_l10n_ignore", true)
	_continue_btn.set_meta("_l10n_ignore", true)
	_new_game_btn.set_meta("_l10n_ignore", true)
	if _sfx_btn != null:
		_sfx_btn.set_meta("_l10n_ignore", true)
	if _cta_hint_label != null:
		_cta_hint_label.set_meta("_l10n_ignore", true)
	if _confirm_title != null:
		_confirm_title.set_meta("_l10n_ignore", true)
	if _confirm_new_game_btn != null:
		_confirm_new_game_btn.set_meta("_l10n_ignore", true)

	_wire_buttons()
	_build_language_flag_switcher()
	_build_new_game_difficulty_selector()
	_apply_glossy_cta_styles(_confirm_new_game_btn, true)
	_set_confirm_overlay_visible(false)
	_refresh_state()
	AudioManager.play_bgm("menu")
	CampaignProgress.apply_font_scale_to_tree(self)
	if has_node("/root/L10n"):
		L10n.apply_to_tree(self)
		if not L10n.language_changed.is_connected(_on_language_changed):
			L10n.language_changed.connect(_on_language_changed)
	if _continue_btn.disabled:
		_new_game_btn.grab_focus()
	else:
		_continue_btn.grab_focus()
	_setup_mmx_logo_rig()
	_setup_kickoff_ambience()


func _setup_mmx_logo_rig() -> void:
	if _title_logo_rig == null or _title_logo_sprite == null:
		return
	_title_logo_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_logo_base_scale = _title_logo_sprite.scale
	# Add soft radial neon cyan-gold back-glow behind the Mega Man X emblem
	if _logo_glow_sprite == null:
		var glow_tex := GradientTexture2D.new()
		glow_tex.width = 128
		glow_tex.height = 128
		glow_tex.fill = GradientTexture2D.FILL_RADIAL
		glow_tex.fill_from = Vector2(0.5, 0.5)
		glow_tex.fill_to = Vector2(0.5, 0.0)
		var grad := Gradient.new()
		grad.colors = PackedColorArray([
			Color(0.22, 0.86, 1.0, 0.42),
			Color(1.0, 0.52, 0.14, 0.16),
			Color(0.06, 0.14, 0.34, 0.0)
		])
		grad.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
		glow_tex.gradient = grad
		_logo_glow_sprite = Sprite2D.new()
		_logo_glow_sprite.name = "TitleLogoAura"
		_logo_glow_sprite.texture = glow_tex
		_logo_glow_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_logo_glow_sprite.scale = Vector2(4.4, 2.05)
		_logo_glow_sprite.z_index = -1
		var add_mat := CanvasItemMaterial.new()
		add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_logo_glow_sprite.material = add_mat
		_title_logo_rig.add_child(_logo_glow_sprite)
		_title_logo_rig.move_child(_logo_glow_sprite, 0)
	_sync_logo_rig_transform()


func _sync_logo_rig_transform() -> void:
	if _title_logo_rig == null or _title_logo_stage == null:
		return
	var stage_sz: Vector2 = _title_logo_stage.size
	if stage_sz.x <= 1.0:
		stage_sz = Vector2(512.0, 224.0)
	# Continuous sub-pixel GPU transform (bypasses Control integer pixel snapping)
	var hover_y: float = sin(_ambience_time * TAU / 3.4) * 9.0
	var breath: float = 1.0 + sin(_ambience_time * TAU / 6.8 + 0.5) * 0.014
	var fit_scale: float = clampf((stage_sz.x * 0.97) / 960.0, 0.35, 0.56)
	_logo_base_scale = Vector2(fit_scale, fit_scale)
	_title_logo_rig.position = Vector2(stage_sz.x * 0.5, stage_sz.y * 0.5 + hover_y)
	if _title_logo_sprite != null:
		_title_logo_sprite.scale = _logo_base_scale * breath
	if _logo_glow_sprite != null:
		var pulse: float = 0.72 + 0.28 * sin(_ambience_time * TAU / 2.6)
		_logo_glow_sprite.modulate = Color(1.0, 1.0, 1.0, pulse)


func _setup_kickoff_ambience() -> void:
	_fireflies.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261210
	for i: int in range(18):
		_fireflies.append({
			"x": rng.randf_range(24.0, 516.0),
			"y": rng.randf_range(90.0, 620.0),
			"vx": rng.randf_range(-12.0, 12.0),
			"vy": rng.randf_range(-16.0, -7.0),
			"color": Color(0.173, 0.965, 1.0, 1.0) if (i % 2 == 0) else Color(1.0, 0.871, 0.349, 1.0),
			"phase": rng.randf_range(0.0, TAU)
		})
	_ambience_layer = Control.new()
	_ambience_layer.name = "CyberAmbienceLayer"
	_ambience_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ambience_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ambience_layer.z_index = 2
	_ambience_layer.draw.connect(_on_ambience_draw)
	add_child(_ambience_layer)
	move_child(_ambience_layer, 2)


func _process(delta: float) -> void:
	_ambience_time += delta
	# Silky sub-pixel Mega Man X title hover (~3.4s continuous sine wave on Node2D/Sprite2D)
	_sync_logo_rig_transform()
	# Smooth pulsing press hint (~1.4s cycle)
	if _cta_hint_label != null:
		_cta_hint_label.modulate.a = 0.76 + 0.24 * (0.5 + 0.5 * sin(_ambience_time * TAU / 1.4))
	# Update ambient cyberpunk data motes
	for f: Dictionary in _fireflies:
		f["x"] = wrapf(float(f["x"]) + float(f["vx"]) * delta, 12.0, 528.0)
		f["y"] = float(f["y"]) + float(f["vy"]) * delta
		if float(f["y"]) < 70.0:
			f["y"] = 635.0
	if _ambience_layer != null:
		_ambience_layer.queue_redraw()


func _on_ambience_draw() -> void:
	if _ambience_layer == null:
		return
	for f: Dictionary in _fireflies:
		var pulse: float = 0.45 + 0.55 * sin(_ambience_time * 3.1 + float(f["phase"]))
		var col: Color = f["color"] as Color
		var pos := Vector2(float(f["x"]), float(f["y"]))
		_ambience_layer.draw_circle(pos, 4.2, Color(col.r, col.g, col.b, pulse * 0.18))
		_ambience_layer.draw_circle(pos, 1.6, Color(col.r, col.g, col.b, pulse * 0.88))


func _unhandled_input(event: InputEvent) -> void:
	if _confirm_overlay.visible:
		if event.is_action_pressed("pause_game"):
			get_viewport().set_input_as_handled()
			_on_cancel_new_game_pressed()
		elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			var kc: int = (event as InputEventKey).keycode
			if kc == KEY_1:
				_on_new_game_diff_pressed("easy")
				get_viewport().set_input_as_handled()
			elif kc == KEY_2:
				_on_new_game_diff_pressed("normal")
				get_viewport().set_input_as_handled()
			elif kc == KEY_3:
				_on_new_game_diff_pressed("hard")
				get_viewport().set_input_as_handled()
			elif kc == KEY_4:
				_on_new_game_diff_pressed("nightmare")
				get_viewport().set_input_as_handled()


func _wire_buttons() -> void:
	_continue_btn.pressed.connect(_on_continue_pressed)
	_new_game_btn.pressed.connect(_on_new_game_pressed)
	_mission_select_btn.pressed.connect(_on_mission_select_pressed)
	_profile_btn.pressed.connect(_on_profile_pressed)
	_settings_btn.pressed.connect(_on_settings_pressed)
	_quit_btn.pressed.connect(_on_quit_pressed)
	_cancel_new_game_btn.pressed.connect(_on_cancel_new_game_pressed)
	_confirm_new_game_btn.pressed.connect(_on_confirm_new_game_pressed)
	if _sfx_btn != null:
		_sfx_btn.pressed.connect(_on_sfx_toggle_pressed)
		_sfx_btn.mouse_entered.connect(_on_button_hover)

	var buttons: Array[Button] = [
		_continue_btn,
		_new_game_btn,
		_mission_select_btn,
		_profile_btn,
		_settings_btn,
		_quit_btn,
		_cancel_new_game_btn,
		_confirm_new_game_btn
	]
	for btn: Button in buttons:
		btn.mouse_entered.connect(_on_button_hover)


func _refresh_state() -> void:
	var has_save: bool = SaveManager.has_save()
	_continue_btn.disabled = not has_save
	_continue_btn.text = "» " + L10n.t("Tiếp tục") + " «"
	_new_game_btn.text = "» " + L10n.t("Chơi mới") + " «"

	if has_save:
		_apply_glossy_cta_styles(_continue_btn, true)
		_apply_secondary_cta_styles(_new_game_btn)
		var completed_count: int = CampaignProgress.completed_missions.size()
		var color_state: String = L10n.t("Đã mở") if CampaignProgress.is_color_world_unlocked() else L10n.t("Chưa mở (Đơn sắc)")
		_status_label.text = L10n.t("Tiến độ chiến dịch: %d / 17 thế hệ  •  Thế giới màu Super AMOLED: %s") % [completed_count, color_state]
	else:
		_apply_glossy_cta_styles(_continue_btn, false)
		_apply_glossy_cta_styles(_new_game_btn, true)
		_status_label.text = L10n.t("Chưa có dữ liệu lưu. Nhấn 'Chơi mới' để bắt đầu Màn 01 — S1 (Viện Nghiên Cứu Hà Nội).")
	if _cta_hint_label != null:
		_cta_hint_label.text = L10n.t("Nhấn Tiếp tục hoặc Enter") if has_save else L10n.t("Nhấn Chơi mới hoặc Enter")
	_refresh_locale_fonts()
	_refresh_sfx_pill()
	_refresh_language_flag_button()


func _refresh_locale_fonts() -> void:
	var is_ko: bool = has_node("/root/L10n") and L10n.get_language() == "ko"
	if _tagline_label != null:
		if is_ko:
			_tagline_label.add_theme_font_override("font", FONT_KO_PIXEL)
			_tagline_label.add_theme_font_size_override("font_size", 16)
		else:
			_tagline_label.add_theme_font_override("font", UiTypography.FONT_SUBHEAD)
			_tagline_label.add_theme_font_size_override("font_size", 16)
	if _cta_hint_label != null:
		if is_ko:
			_cta_hint_label.add_theme_font_override("font", FONT_KO_PIXEL)
			_cta_hint_label.add_theme_font_size_override("font_size", 15)
		else:
			_cta_hint_label.add_theme_font_override("font", UiTypography.FONT_SUBHEAD)
			_cta_hint_label.add_theme_font_size_override("font_size", 15)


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
	_refresh_sfx_pill()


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
		outer = Color(0.220, 0.251, 0.392, 0.75)
		shine = Color(0.149, 0.169, 0.290, 0.82)
		top_col = Color(0.086, 0.098, 0.196, 0.82)
		mid_col = Color(0.067, 0.075, 0.149, 0.82)
		bot_col = Color(0.047, 0.055, 0.114, 0.82)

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
	sb.content_margin_left = 14.0
	sb.content_margin_top = 8.0
	sb.content_margin_right = 14.0
	sb.content_margin_bottom = 8.0
	_cta_styles_cache[variant] = sb
	return sb


func _apply_glossy_cta_styles(btn: Button, is_enabled: bool) -> void:
	if btn == null:
		return
	btn.add_theme_stylebox_override("normal", _build_glossy_arcade_stylebox("normal"))
	btn.add_theme_stylebox_override("hover", _build_glossy_arcade_stylebox("hover"))
	btn.add_theme_stylebox_override("focus", _build_glossy_arcade_stylebox("hover"))
	btn.add_theme_stylebox_override("pressed", _build_glossy_arcade_stylebox("pressed"))
	btn.add_theme_stylebox_override("disabled", _build_glossy_arcade_stylebox("disabled"))
	if is_enabled:
		var ink := Color(0.078, 0.035, 0.016, 1.0)
		btn.add_theme_color_override("font_color", ink)
		btn.add_theme_color_override("font_hover_color", ink)
		btn.add_theme_color_override("font_focus_color", ink)
		btn.add_theme_color_override("font_pressed_color", ink)
		btn.add_theme_constant_override("outline_size", 0)
	else:
		btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.52, 0.68, 0.78))
		btn.add_theme_constant_override("outline_size", 2)


func _apply_secondary_cta_styles(btn: Button) -> void:
	if btn == null:
		return
	var norm := StyleBoxFlat.new()
	norm.bg_color = Color(0.098, 0.118, 0.259, 0.96)
	norm.border_color = Color(0.306, 0.337, 0.518, 1.0)
	norm.set_border_width_all(2)
	norm.set_content_margin_all(8)
	norm.content_margin_left = 14.0
	norm.content_margin_right = 14.0

	var hov := StyleBoxFlat.new()
	hov.bg_color = Color(0.149, 0.184, 0.388, 0.98)
	hov.border_color = Color(0.176, 0.886, 0.902, 1.0)
	hov.set_border_width_all(2)
	hov.set_content_margin_all(8)
	hov.content_margin_left = 14.0
	hov.content_margin_right = 14.0

	var prs := StyleBoxFlat.new()
	prs.bg_color = Color(0.071, 0.212, 0.349, 1.0)
	prs.border_color = Color(1.0, 0.882, 0.302, 1.0)
	prs.set_border_width_all(2)
	prs.set_content_margin_all(8)
	prs.content_margin_left = 14.0
	prs.content_margin_right = 14.0

	btn.add_theme_stylebox_override("normal", norm)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("focus", hov)
	btn.add_theme_stylebox_override("pressed", prs)
	btn.add_theme_color_override("font_color", Color(0.957, 0.969, 1.0, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.953, 0.659, 1.0))
	btn.add_theme_color_override("font_focus_color", Color(1.0, 0.953, 0.659, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(0.722, 0.988, 1.0, 1.0))
	btn.add_theme_constant_override("outline_size", 2)


func _build_language_flag_switcher() -> void:
	if _lang_btn != null:
		return
	var holder: Control = get_node_or_null("TopHudBar/LanguageFlagHolder") as Control
	if holder == null:
		holder = Control.new()
		holder.name = "LanguageFlagHolder"
		holder.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		holder.offset_left = -100.0
		holder.offset_top = 12.0
		holder.offset_right = -12.0
		holder.offset_bottom = 48.0
		holder.z_index = 20
		add_child(holder)

	_lang_btn = Button.new()
	_lang_btn.name = "LanguageFlagButton"
	_lang_btn.set_meta("_l10n_ignore", true)
	_lang_btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_lang_btn.custom_minimum_size = Vector2(106, 42)
	_lang_btn.size = Vector2(106, 42)
	_lang_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lang_btn.expand_icon = true
	_lang_btn.add_theme_constant_override("icon_max_width", 28)
	_lang_btn.add_theme_font_size_override("font_size", 13)
	_lang_btn.pressed.connect(_on_lang_btn_pressed)
	_lang_btn.mouse_entered.connect(_on_button_hover)
	holder.add_child(_lang_btn)

	_lang_popup = PanelContainer.new()
	_lang_popup.name = "LanguageFlagPopup"
	_lang_popup.visible = false
	_lang_popup.position = Vector2(-50.0, 46.0)
	_lang_popup.custom_minimum_size = Vector2(156.0, 138.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.043, 0.051, 0.125, 0.98)
	sb.border_color = Color(0.176, 0.886, 0.902, 1.0)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(6)
	_lang_popup.add_theme_stylebox_override("panel", sb)
	holder.add_child(_lang_popup)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_lang_popup.add_child(vbox)

	var entries: Array[Array] = [
		["en", "English"],
		["vi", "Tiếng Việt"],
		["ko", "한국어"]
	]
	for item: Array in entries:
		var code: String = str(item[0])
		var label_txt: String = str(item[1])
		var b := Button.new()
		b.name = "LangOption_%s" % code
		b.set_meta("_l10n_ignore", true)
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		b.text = " " + label_txt
		b.icon = L10n.get_flag_texture(code)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 26)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(142.0, 38.0)
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(_on_select_language.bind(code))
		b.mouse_entered.connect(_on_button_hover)
		vbox.add_child(b)

	_refresh_language_flag_button()


func _refresh_language_flag_button() -> void:
	if _lang_btn == null or not has_node("/root/L10n"):
		return
	var cur: String = L10n.get_language()
	_lang_btn.icon = L10n.get_flag_texture(cur)
	match cur:
		"vi":
			_lang_btn.text = " VI"
		"ko":
			_lang_btn.text = " KO"
		_:
			_lang_btn.text = " EN"


func _on_lang_btn_pressed() -> void:
	AudioManager.play_ui("ui_click")
	if _lang_popup != null:
		_lang_popup.visible = not _lang_popup.visible


func _on_select_language(code: String) -> void:
	AudioManager.play_ui("ui_click")
	if _lang_popup != null:
		_lang_popup.visible = false
	if has_node("/root/L10n"):
		L10n.set_language(code)


func _on_language_changed(_lang: String) -> void:
	_refresh_state()
	_refresh_new_game_modal_copy()
	_update_new_game_difficulty_ui()
	if has_node("/root/L10n"):
		L10n.apply_to_tree(self)


func _load_diff_icon(diff_id: String) -> Texture2D:
	if _diff_icon_cache.has(diff_id):
		return _diff_icon_cache[diff_id] as Texture2D
	var path: String = str(DIFFICULTY_ICON_PATHS.get(diff_id, ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		_diff_icon_cache[diff_id] = tex
		return tex
	return null


func _build_new_game_difficulty_selector() -> void:
	if _confirm_vbox == null or not _new_game_diff_buttons.is_empty():
		return
	var btn_row: Node = _confirm_vbox.get_node_or_null("ConfirmButtons")
	var insert_idx: int = btn_row.get_index() if btn_row != null else _confirm_vbox.get_child_count()

	_new_game_diff_header = Label.new()
	_new_game_diff_header.name = "NewGameDiffHeader"
	_new_game_diff_header.set_meta("_l10n_ignore", true)
	_new_game_diff_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_new_game_diff_header.add_theme_color_override("font_color", Color(0.176, 0.886, 0.902, 1.0))
	_new_game_diff_header.add_theme_color_override("font_outline_color", Color(0.031, 0.027, 0.078, 1.0))
	_new_game_diff_header.add_theme_constant_override("outline_size", 3)
	_new_game_diff_header.add_theme_font_override("font", UiTypography.FONT_SUBHEAD)
	_new_game_diff_header.add_theme_font_size_override("font_size", 15)
	_confirm_vbox.add_child(_new_game_diff_header)
	_confirm_vbox.move_child(_new_game_diff_header, insert_idx)
	insert_idx += 1

	var grid := GridContainer.new()
	grid.name = "NewGameDiffGrid"
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_confirm_vbox.add_child(grid)
	_confirm_vbox.move_child(grid, insert_idx)
	insert_idx += 1

	for diff_id: String in SceneRouter.DIFFICULTY_ORDER:
		var cfg: Dictionary = SceneRouter.get_difficulty_config(diff_id)
		var btn := Button.new()
		btn.name = "NewGameDiff_%s" % diff_id
		btn.set_meta("_l10n_ignore", true)
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 48.0)
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		btn.text = L10n.t(str(cfg.get("label", diff_id)))
		btn.icon = _load_diff_icon(diff_id)
		btn.expand_icon = true
		btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.add_theme_constant_override("icon_max_width", 20)
		btn.add_theme_constant_override("h_separation", 5)
		btn.add_theme_font_size_override("font_size", 12)
		var captured: String = diff_id
		btn.pressed.connect(func() -> void: _on_new_game_diff_pressed(captured))
		btn.mouse_entered.connect(_on_button_hover)
		grid.add_child(btn)
		_new_game_diff_buttons[diff_id] = btn

	_new_game_diff_stats = Label.new()
	_new_game_diff_stats.name = "NewGameDiffStats"
	_new_game_diff_stats.set_meta("_l10n_ignore", true)
	_new_game_diff_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_new_game_diff_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_new_game_diff_stats.add_theme_color_override("font_color", Color(0.769, 0.855, 0.961, 0.96))
	_new_game_diff_stats.add_theme_font_size_override("font_size", 13)
	_confirm_vbox.add_child(_new_game_diff_stats)
	_confirm_vbox.move_child(_new_game_diff_stats, insert_idx)

	_new_game_difficulty = SceneRouter.get_selected_difficulty()
	_update_new_game_difficulty_ui()


func select_new_game_difficulty(diff_id: String) -> void:
	SceneRouter.set_selected_difficulty(diff_id)
	_new_game_difficulty = SceneRouter.get_selected_difficulty()
	_update_new_game_difficulty_ui()


func _on_new_game_diff_pressed(diff_id: String) -> void:
	AudioManager.play_ui("ui_click")
	select_new_game_difficulty(diff_id)


func _refresh_new_game_modal_copy() -> void:
	var has_save: bool = SaveManager.has_save()
	if _confirm_title != null:
		_confirm_title.text = L10n.t("XÁC NHẬN CHƠI MỚI") if has_save else L10n.t("CHỌN ĐỘ KHÓ")
	if _confirm_body != null:
		_confirm_body.visible = has_save
	if _new_game_diff_header != null:
		_new_game_diff_header.text = L10n.t("ĐỘ KHÓ CHIẾN DỊCH")
		_new_game_diff_header.visible = has_save
	if _confirm_new_game_btn != null:
		_confirm_new_game_btn.text = L10n.t("Xóa & Chơi mới") if has_save else ("» " + L10n.t("Bắt đầu"))


func _update_new_game_difficulty_ui() -> void:
	var cfg: Dictionary = SceneRouter.get_difficulty_config(_new_game_difficulty)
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
	if _new_game_diff_stats != null:
		_new_game_diff_stats.text = "%s\n%s" % [line1, line2]

	for diff_id: String in SceneRouter.DIFFICULTY_ORDER:
		var btn: Button = _new_game_diff_buttons.get(diff_id, null) as Button
		if btn == null:
			continue
		var cfg_item: Dictionary = SceneRouter.get_difficulty_config(diff_id)
		btn.text = L10n.t(str(cfg_item.get("label", diff_id)))
		var is_active: bool = (diff_id == _new_game_difficulty)
		var accent: Dictionary = DIFFICULTY_ACCENTS.get(diff_id, DIFFICULTY_ACCENTS["normal"])
		var border_col: Color = accent["border"] as Color
		var active_bg: Color = accent["bg"] as Color

		var normal_style := StyleBoxFlat.new()
		normal_style.content_margin_left = 6.0
		normal_style.content_margin_top = 6.0
		normal_style.content_margin_right = 6.0
		normal_style.content_margin_bottom = 6.0
		normal_style.set_border_width_all(2)
		if is_active:
			normal_style.bg_color = active_bg
			normal_style.border_color = border_col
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
		hover_style.border_color = border_col if is_active else Color(0.176, 0.886, 0.902, 1.0)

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


func _on_button_hover() -> void:
	AudioManager.play_ui("ui_hover")


func _on_continue_pressed() -> void:
	AudioManager.play_ui("ui_click")
	SceneRouter.trigger_button_fx(_continue_btn)
	CampaignProgress.load_from_disk()
	SceneRouter.go_to_mission_select()


func _on_new_game_pressed() -> void:
	AudioManager.play_ui("ui_click")
	SceneRouter.trigger_button_fx(_new_game_btn)
	_new_game_difficulty = SceneRouter.get_selected_difficulty()
	_refresh_new_game_modal_copy()
	_update_new_game_difficulty_ui()
	_set_confirm_overlay_visible(true)
	var panel: Control = _confirm_overlay.find_child("ConfirmPanel", true, false) as Control
	SceneRouter.play_pop_in(panel)
	if SaveManager.has_save():
		_cancel_new_game_btn.grab_focus()
	else:
		_confirm_new_game_btn.grab_focus()


func _on_cancel_new_game_pressed() -> void:
	AudioManager.play_ui("ui_click")
	_set_confirm_overlay_visible(false)
	_new_game_btn.grab_focus()


func _on_confirm_new_game_pressed() -> void:
	AudioManager.play_ui("ui_click")
	SceneRouter.trigger_button_fx(_confirm_new_game_btn)
	_set_confirm_overlay_visible(false)
	_start_fresh_campaign()


func _set_confirm_overlay_visible(show_overlay: bool) -> void:
	_confirm_overlay.visible = show_overlay
	if show_overlay and _lang_popup != null:
		_lang_popup.visible = false
	var bg_focus: Control.FocusMode = Control.FOCUS_NONE if show_overlay else Control.FOCUS_ALL
	for btn: Button in [
		_continue_btn,
		_new_game_btn,
		_mission_select_btn,
		_profile_btn,
		_settings_btn,
		_quit_btn,
		_sfx_btn,
		_lang_btn
	]:
		if btn != null:
			btn.focus_mode = bg_focus
	if _cancel_new_game_btn != null and _confirm_new_game_btn != null:
		_cancel_new_game_btn.focus_neighbor_left = _cancel_new_game_btn.get_path_to(_confirm_new_game_btn)
		_cancel_new_game_btn.focus_neighbor_right = _cancel_new_game_btn.get_path_to(_confirm_new_game_btn)
		_cancel_new_game_btn.focus_neighbor_top = NodePath(".")
		_cancel_new_game_btn.focus_neighbor_bottom = NodePath(".")
		_confirm_new_game_btn.focus_neighbor_left = _confirm_new_game_btn.get_path_to(_cancel_new_game_btn)
		_confirm_new_game_btn.focus_neighbor_right = _confirm_new_game_btn.get_path_to(_cancel_new_game_btn)
		_confirm_new_game_btn.focus_neighbor_top = NodePath(".")
		_confirm_new_game_btn.focus_neighbor_bottom = NodePath(".")


func _start_fresh_campaign() -> void:
	CampaignProgress.new_campaign()
	SceneRouter.set_selected_difficulty(_new_game_difficulty)
	SceneRouter.start_mission("s1")


func _on_mission_select_pressed() -> void:
	AudioManager.play_ui("ui_click")
	SceneRouter.trigger_button_fx(_mission_select_btn)
	SceneRouter.go_to_mission_select()


func _on_profile_pressed() -> void:
	AudioManager.play_ui("ui_click")
	SceneRouter.trigger_button_fx(_profile_btn)
	SceneRouter.go_to_sam_profile()


func _on_settings_pressed() -> void:
	AudioManager.play_ui("ui_click")
	SceneRouter.trigger_button_fx(_settings_btn)
	SceneRouter.go_to_settings()


func _on_quit_pressed() -> void:
	AudioManager.play_ui("ui_click")
	get_tree().quit()
