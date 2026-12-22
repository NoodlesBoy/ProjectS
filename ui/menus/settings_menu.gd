extends Control

const FONT_SCALE_OPTIONS: Array[float] = [0.9, 1.0, 1.15]
const VFX_STYLE_OPTIONS: Array[String] = ["hybrid", "neon", "sprite", "pixelfx"]

@onready var _back_btn: Button = %BackButton
@onready var _master_slider: HSlider = %MasterSlider
@onready var _master_val: Label = %MasterValue
@onready var _music_slider: HSlider = %MusicSlider
@onready var _music_val: Label = %MusicValue
@onready var _sfx_slider: HSlider = %SfxSlider
@onready var _sfx_val: Label = %SfxValue
@onready var _ui_slider: HSlider = %UiSlider
@onready var _ui_val: Label = %UiValue
@onready var _dmg_check: CheckBox = %ShowDamageCheck
@onready var _flash_check: CheckBox = %ReduceFlashCheck
@onready var _shake_check: CheckBox = %ReduceShakeCheck
@onready var _auto_pause_check: CheckBox = %AutoPauseCheck
@onready var _font_option: OptionButton = %FontScaleOption
@onready var _test_sfx_btn: Button = %TestSfxButton
@onready var _unlock_all_btn: Button = %UnlockAllLevelsButton
@onready var _unlock_all_status: Label = %UnlockAllStatusLabel

var _is_loading_ui: bool = false
var _vfx_option: OptionButton = null


func _ready() -> void:
	get_tree().paused = false
	_ensure_vfx_style_row()
	_populate_font_options()
	_populate_vfx_options()
	_load_from_progress()
	_wire_controls()
	AudioManager.play_bgm("menu")
	CampaignProgress.apply_font_scale_to_tree(self)
	_back_btn.grab_focus()


func _populate_font_options() -> void:
	_font_option.clear()
	_font_option.add_item("Nhỏ (90%)", 0)
	_font_option.add_item("Vừa (100%)", 1)
	_font_option.add_item("Lớn (115%)", 2)


func _ensure_vfx_style_row() -> void:
	if _vfx_option != null or _font_option == null:
		return
	var font_row: Node = _font_option.get_parent()
	if font_row == null or font_row.get_parent() == null:
		return
	var content_vbox: Node = font_row.get_parent()
	var row := HBoxContainer.new()
	row.name = "VfxStyleRow"
	row.add_theme_constant_override("separation", 10)
	var lbl := Label.new()
	lbl.text = L10n.t("Kiểu hiệu ứng")
	lbl.custom_minimum_size = Vector2(180, 0)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(lbl)

	var opt := OptionButton.new()
	opt.name = "VfxStyleOption"
	opt.custom_minimum_size = Vector2(180, 44)
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt.fit_to_longest_item = false
	opt.add_theme_font_size_override("font_size", 16)
	for col_key: String in ["font_color", "font_hover_color"]:
		if _font_option.has_theme_color_override(col_key):
			opt.add_theme_color_override(col_key, _font_option.get_theme_color(col_key))
	for st_key: String in ["normal", "hover", "focus", "pressed", "disabled"]:
		if _font_option.has_theme_stylebox_override(st_key):
			opt.add_theme_stylebox_override(st_key, _font_option.get_theme_stylebox(st_key))
	row.add_child(opt)
	content_vbox.add_child(row)
	content_vbox.move_child(row, font_row.get_index() + 1)
	_vfx_option = opt


func _populate_vfx_options() -> void:
	if _vfx_option == null:
		return
	_vfx_option.clear()
	_vfx_option.add_item(L10n.t("Kết Hợp (Sprite + Neon)"), 0)
	_vfx_option.add_item(L10n.t("Neon"), 1)
	_vfx_option.add_item(L10n.t("Sprite Pixel (Gốc)"), 2)
	_vfx_option.add_item("PixelFX", 3)


func _load_from_progress() -> void:
	_is_loading_ui = true
	var s: Dictionary = CampaignProgress.settings

	_master_slider.value = clampf(_read_float(s, "master_vol", 0.85), 0.0, 1.0) * 100.0
	_music_slider.value = clampf(_read_float(s, "music_vol", 0.70), 0.0, 1.0) * 100.0
	_sfx_slider.value = clampf(_read_float(s, "sfx_vol", 0.85), 0.0, 1.0) * 100.0
	_ui_slider.value = clampf(_read_float(s, "ui_vol", 0.85), 0.0, 1.0) * 100.0
	_update_volume_labels()

	_dmg_check.button_pressed = _read_bool(s, "show_damage_numbers", true)
	_flash_check.button_pressed = _read_bool(s, "reduce_flash", false)
	_shake_check.button_pressed = _read_bool(s, "reduce_shake", false)
	_auto_pause_check.button_pressed = _read_bool(s, "auto_pause_on_focus_loss", true)

	var font_scale: float = _read_float(s, "font_scale", 1.0)
	var selected_idx: int = 1
	if font_scale < 0.95:
		selected_idx = 0
	elif font_scale > 1.08:
		selected_idx = 2
	_font_option.select(selected_idx)
	if _vfx_option != null:
		var vfx_id: String = str(s.get("vfx_style", "pixelfx"))
		var vfx_idx: int = maxi(0, VFX_STYLE_OPTIONS.find(vfx_id))
		_vfx_option.select(vfx_idx)
	_refresh_unlock_all_status()
	_is_loading_ui = false


func _read_float(s: Dictionary, key: String, fallback: float) -> float:
	var raw: Variant = s.get(key, fallback)
	if typeof(raw) == TYPE_FLOAT or typeof(raw) == TYPE_INT:
		var f: float = float(raw)
		if not is_nan(f) and is_finite(f):
			return f
	return fallback


func _read_bool(s: Dictionary, key: String, fallback: bool) -> bool:
	var raw: Variant = s.get(key, fallback)
	if typeof(raw) == TYPE_BOOL:
		return raw as bool
	return fallback


func _wire_controls() -> void:
	_back_btn.pressed.connect(_on_back_pressed)
	_back_btn.mouse_entered.connect(_on_hover)
	_test_sfx_btn.pressed.connect(_on_test_sfx_pressed)
	_test_sfx_btn.mouse_entered.connect(_on_hover)
	_unlock_all_btn.pressed.connect(_on_unlock_all_pressed)
	_unlock_all_btn.mouse_entered.connect(_on_hover)

	_master_slider.value_changed.connect(_on_any_setting_changed)
	_music_slider.value_changed.connect(_on_any_setting_changed)
	_sfx_slider.value_changed.connect(_on_any_setting_changed)
	_ui_slider.value_changed.connect(_on_any_setting_changed)

	_dmg_check.toggled.connect(_on_any_toggle_changed)
	_flash_check.toggled.connect(_on_any_toggle_changed)
	_shake_check.toggled.connect(_on_any_toggle_changed)
	_auto_pause_check.toggled.connect(_on_any_toggle_changed)
	_font_option.item_selected.connect(_on_font_scale_selected)
	if _vfx_option != null:
		_vfx_option.item_selected.connect(_on_font_scale_selected)


func _update_volume_labels() -> void:
	_master_val.text = "%d%%" % int(roundf(_master_slider.value))
	_music_val.text = "%d%%" % int(roundf(_music_slider.value))
	_sfx_val.text = "%d%%" % int(roundf(_sfx_slider.value))
	_ui_val.text = "%d%%" % int(roundf(_ui_slider.value))


func _commit_settings() -> void:
	if _is_loading_ui:
		return
	_update_volume_labels()
	var font_idx: int = clampi(_font_option.selected, 0, FONT_SCALE_OPTIONS.size() - 1)
	var vfx_idx: int = clampi(_vfx_option.selected if _vfx_option != null else 0, 0, VFX_STYLE_OPTIONS.size() - 1)
	var updated: Dictionary = {
		"master_vol": _master_slider.value / 100.0,
		"music_vol": _music_slider.value / 100.0,
		"sfx_vol": _sfx_slider.value / 100.0,
		"ui_vol": _ui_slider.value / 100.0,
		"show_damage_numbers": _dmg_check.button_pressed,
		"reduce_flash": _flash_check.button_pressed,
		"reduce_shake": _shake_check.button_pressed,
		"auto_pause_on_focus_loss": _auto_pause_check.button_pressed,
		"font_scale": FONT_SCALE_OPTIONS[font_idx],
		"vfx_style": VFX_STYLE_OPTIONS[vfx_idx]
	}
	CampaignProgress.update_settings(updated)
	AudioManager.apply_volume_settings(updated)


func _on_any_setting_changed(_value: float) -> void:
	_commit_settings()


func _on_any_toggle_changed(_pressed: bool) -> void:
	AudioManager.play_ui("ui_click")
	_commit_settings()


func _on_font_scale_selected(_index: int) -> void:
	AudioManager.play_ui("ui_click")
	_commit_settings()


func _on_test_sfx_pressed() -> void:
	AudioManager.play_sfx("level_up", 0.0)


func _on_unlock_all_pressed() -> void:
	CampaignProgress.unlock_all_missions()
	AudioManager.play_sfx("perm_upgrade", 0.0)
	_refresh_unlock_all_status(true)


func _refresh_unlock_all_status(just_unlocked: bool = false) -> void:
	var total: int = CampaignCatalog.get_generations().size()
	var unlocked_count: int = CampaignProgress.unlocked_missions.size()
	var all_done: bool = unlocked_count >= total
	_unlock_all_btn.disabled = all_done
	if all_done:
		_unlock_all_btn.text = L10n.t("Đã mở khóa tất cả màn chơi")
		_unlock_all_status.text = L10n.t("Đã mở khóa toàn bộ %d / %d màn (bao gồm S1, S2 có thể chơi ngay).") % [unlocked_count, total]
		_unlock_all_status.add_theme_color_override("font_color", Color(0.322, 0.941, 0.678, 1.0))
	elif just_unlocked:
		_unlock_all_status.text = L10n.t("Đã cập nhật: %d / %d màn.") % [unlocked_count, total]
	else:
		_unlock_all_btn.text = L10n.t("Mở khóa tất cả màn chơi")
		_unlock_all_status.text = L10n.t("Đang mở khóa: %d / %d màn.") % [unlocked_count, total]
		_unlock_all_status.add_theme_color_override("font_color", Color(0.745, 0.82, 0.929, 1.0))


func _on_back_pressed() -> void:
	AudioManager.play_ui("ui_click")
	SceneRouter.trigger_button_fx(_back_btn)
	SceneRouter.go_to_main_menu()


func _on_hover() -> void:
	AudioManager.play_ui("ui_hover")
