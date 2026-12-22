extends CanvasLayer

signal resume_requested()
signal restart_requested()
signal quit_to_menu_requested()

@onready var _main_panel: PanelContainer = %MainPanel
@onready var _title_label: Label = %TitleLabel
@onready var _reason_label: Label = %ReasonLabel
@onready var _body_scroll: ScrollContainer = %BodyScroll
@onready var _body_vbox: VBoxContainer = %BodyVBox
@onready var _run_upgrades_label: Label = %RunUpgradesLabel
@onready var _perm_upgrades_label: Label = %PermUpgradesLabel
@onready var _buttons_row: GridContainer = %ButtonsRow
@onready var _resume_btn: Button = %ResumeButton
@onready var _settings_toggle_btn: Button = %SettingsToggleButton
@onready var _restart_btn: Button = %RestartButton
@onready var _quit_btn: Button = %QuitButton
@onready var _inline_settings_panel: PanelContainer = %InlineSettingsPanel

@onready var _master_slider: HSlider = %PauseMasterSlider
@onready var _music_slider: HSlider = %PauseMusicSlider
@onready var _sfx_slider: HSlider = %PauseSfxSlider
@onready var _ui_slider: HSlider = %PauseUiSlider
@onready var _dmg_check: CheckBox = %PauseShowDamageCheck
@onready var _flash_check: CheckBox = %PauseReduceFlashCheck
@onready var _shake_check: CheckBox = %PauseReduceShakeCheck

var _loading_settings: bool = false
var _updating_scroll_height: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_inline_settings_panel.visible = false

	_resume_btn.pressed.connect(_on_resume_pressed)
	_settings_toggle_btn.pressed.connect(_on_settings_toggle_pressed)
	_restart_btn.pressed.connect(_on_restart_pressed)
	_quit_btn.pressed.connect(_on_quit_pressed)

	for btn: Button in [_resume_btn, _settings_toggle_btn, _restart_btn, _quit_btn]:
		btn.mouse_entered.connect(_on_hover)

	_master_slider.value_changed.connect(_on_slider_changed)
	_music_slider.value_changed.connect(_on_slider_changed)
	_sfx_slider.value_changed.connect(_on_slider_changed)
	_ui_slider.value_changed.connect(_on_slider_changed)
	_dmg_check.toggled.connect(_on_toggle_changed)
	_flash_check.toggled.connect(_on_toggle_changed)
	_shake_check.toggled.connect(_on_toggle_changed)

	if _body_vbox != null:
		if not _body_vbox.minimum_size_changed.is_connected(_update_body_scroll_height):
			_body_vbox.minimum_size_changed.connect(_update_body_scroll_height)
		if not _body_vbox.resized.is_connected(_update_body_scroll_height):
			_body_vbox.resized.connect(_update_body_scroll_height)
	if _body_scroll != null and not _body_scroll.resized.is_connected(_update_body_scroll_height):
		_body_scroll.resized.connect(_update_body_scroll_height)

	if has_node("/root/CampaignProgress"):
		get_node("/root/CampaignProgress").call("apply_font_scale_to_tree", self)


func open_pause(run_upgrades: Array[Dictionary], perm_upgrades: Array[String], reason_text: String = "") -> void:
	if _body_scroll != null:
		_body_scroll.custom_minimum_size.y = 140.0

	_reason_label.visible = not reason_text.is_empty()
	_reason_label.text = L10n.t(reason_text)

	if run_upgrades.is_empty():
		_run_upgrades_label.text = L10n.t("Chưa có nâng cấp trong lượt này.")
	else:
		var lines: PackedStringArray = PackedStringArray()
		for item: Dictionary in run_upgrades:
			var u_name: String = L10n.t(str(item.get("name", item.get("id", ""))))
			var u_lvl: int = int(item.get("level", 1))
			lines.append(L10n.t("• %s (Cấp %d)") % [u_name, u_lvl])
		_run_upgrades_label.text = "\n".join(lines)

	if perm_upgrades.is_empty():
		_perm_upgrades_label.text = L10n.t("Chưa mở khóa nâng cấp vĩnh viễn nào.")
	else:
		var p_lines: PackedStringArray = PackedStringArray()
		for p_id: String in perm_upgrades:
			var data: PermanentUpgradeData = CampaignCatalog.get_permanent_upgrade(p_id)
			if data != null:
				p_lines.append("★ %s (%s)" % [L10n.t(data.name), L10n.t(data.item_name)])
			else:
				p_lines.append("★ %s" % p_id)
		_perm_upgrades_label.text = "\n".join(p_lines)

	_sync_inline_settings()
	_inline_settings_panel.visible = false
	visible = true
	_update_body_scroll_height()
	call_deferred("_update_body_scroll_height")
	_resume_btn.grab_focus()


func close_pause() -> void:
	visible = false
	_inline_settings_panel.visible = false


func _update_body_scroll_height() -> void:
	if _updating_scroll_height or not visible or _body_scroll == null or _body_vbox == null:
		return
	_updating_scroll_height = true
	if _body_vbox.size.x < 300.0:
		if not is_equal_approx(_body_scroll.custom_minimum_size.y, 140.0):
			_body_scroll.custom_minimum_size.y = 140.0
		_updating_scroll_height = false
		return
	var vp_h: float = 960.0
	var vp: Viewport = get_viewport()
	if vp != null:
		var r_h: float = vp.get_visible_rect().size.y
		if r_h > 100.0:
			vp_h = r_h
	var chrome_h: float = 160.0
	if _title_label != null and _buttons_row != null:
		var reason_h: float = _reason_label.get_combined_minimum_size().y + 10.0 if _reason_label.visible else 0.0
		chrome_h = 74.0 + 32.0 + 20.0 + _title_label.get_combined_minimum_size().y + reason_h + _buttons_row.get_combined_minimum_size().y
	var max_scroll_h: float = maxf(160.0, vp_h - chrome_h)
	var desired_h: float = _body_vbox.get_combined_minimum_size().y + 4.0
	var target_h: float = clampf(desired_h, 140.0, max_scroll_h)
	if not is_equal_approx(_body_scroll.custom_minimum_size.y, target_h):
		_body_scroll.custom_minimum_size.y = target_h
	_updating_scroll_height = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause_game"):
		get_viewport().set_input_as_handled()
		_on_resume_pressed()


func _sync_inline_settings() -> void:
	_loading_settings = true
	var s: Dictionary = CampaignProgress.settings
	_master_slider.value = clampf(_read_float(s, "master_vol", 0.85), 0.0, 1.0) * 100.0
	_music_slider.value = clampf(_read_float(s, "music_vol", 0.70), 0.0, 1.0) * 100.0
	_sfx_slider.value = clampf(_read_float(s, "sfx_vol", 0.85), 0.0, 1.0) * 100.0
	_ui_slider.value = clampf(_read_float(s, "ui_vol", 0.85), 0.0, 1.0) * 100.0
	_dmg_check.button_pressed = _read_bool(s, "show_damage_numbers", true)
	_flash_check.button_pressed = _read_bool(s, "reduce_flash", false)
	_shake_check.button_pressed = _read_bool(s, "reduce_shake", false)
	_loading_settings = false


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


func _commit_inline_settings() -> void:
	if _loading_settings:
		return
	var updated: Dictionary = {
		"master_vol": _master_slider.value / 100.0,
		"music_vol": _music_slider.value / 100.0,
		"sfx_vol": _sfx_slider.value / 100.0,
		"ui_vol": _ui_slider.value / 100.0,
		"show_damage_numbers": _dmg_check.button_pressed,
		"reduce_flash": _flash_check.button_pressed,
		"reduce_shake": _shake_check.button_pressed
	}
	CampaignProgress.update_settings(updated)
	AudioManager.apply_volume_settings(CampaignProgress.settings)


func _on_slider_changed(_value: float) -> void:
	_commit_inline_settings()


func _on_toggle_changed(_pressed: bool) -> void:
	AudioManager.play_ui("ui_click")
	_commit_inline_settings()


func _on_resume_pressed() -> void:
	AudioManager.play_ui("ui_click")
	close_pause()
	resume_requested.emit()


func _on_settings_toggle_pressed() -> void:
	AudioManager.play_ui("ui_click")
	_inline_settings_panel.visible = not _inline_settings_panel.visible
	if _inline_settings_panel.visible:
		_sync_inline_settings()
	_update_body_scroll_height()
	call_deferred("_update_body_scroll_height")


func _on_restart_pressed() -> void:
	AudioManager.play_ui("ui_click")
	close_pause()
	restart_requested.emit()


func _on_quit_pressed() -> void:
	AudioManager.play_ui("ui_click")
	close_pause()
	quit_to_menu_requested.emit()


func _on_hover() -> void:
	AudioManager.play_ui("ui_hover")
