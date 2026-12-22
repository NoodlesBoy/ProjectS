extends CanvasLayer

signal retry_requested()
signal mission_select_requested()
signal menu_requested()

@onready var _title_label: Label = %TitleLabel
@onready var _subtitle_label: Label = %SubtitleLabel
@onready var _stats_label: Label = %StatsLabel
@onready var _perm_panel: PanelContainer = %PermUnlockPanel
@onready var _perm_label: Label = %PermUnlockLabel
@onready var _next_mission_label: Label = %NextMissionLabel
@onready var _retry_btn: Button = %RetryButton
@onready var _mission_select_btn: Button = %MissionSelectButton
@onready var _menu_btn: Button = %MenuButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_retry_btn.pressed.connect(_on_retry_pressed)
	_mission_select_btn.pressed.connect(_on_mission_select_pressed)
	_menu_btn.pressed.connect(_on_menu_pressed)
	for btn: Button in [_retry_btn, _mission_select_btn, _menu_btn]:
		btn.mouse_entered.connect(_on_hover)
	if has_node("/root/CampaignProgress"):
		get_node("/root/CampaignProgress").call("apply_font_scale_to_tree", self)


func show_result(
	victory: bool,
	stats: Dictionary,
	newly_unlocked_perm: String,
	next_mission_label: String
) -> void:
	if victory:
		var epoch_unlocked: bool = next_mission_label.is_empty() and has_node("/root/CampaignProgress") and bool(get_node("/root/CampaignProgress").call("get_story_flag", "s27_epoch_unlocked", false))
		if epoch_unlocked:
			_title_label.text = L10n.t("HOÀN THÀNH CHIẾN DỊCH")
			_title_label.add_theme_color_override("font_color", Color(1.0, 0.882, 0.302, 1.0))
			_subtitle_label.text = L10n.t("Kỷ Nguyên Galaxy Mới đã mở khóa hoàn toàn!")
		else:
			_title_label.text = L10n.t("HOÀN THÀNH NHIỆM VỤ")
			_title_label.add_theme_color_override("font_color", Color(0.118, 0.788, 0.42, 1.0))
			_subtitle_label.text = L10n.t("Sam đã vượt qua thử thách thành công!")
		AudioManager.play_sfx("victory", 0.0)
	else:
		_title_label.text = L10n.t("NHIỆM VỤ THẤT BẠI")
		_title_label.add_theme_color_override("font_color", Color(0.902, 0.224, 0.388, 1.0))
		_subtitle_label.text = L10n.t("Hệ thống giáp quá tải. Hãy thử lại với chiến thuật khác!")
		AudioManager.play_sfx("defeat", 0.0)

	var elapsed: float = float(stats.get("elapsed_sec", 0.0))
	var kills: int = int(stats.get("kills", 0))
	var level: int = int(stats.get("level", 1))
	var wave: int = int(stats.get("wave", 1))

	var total_sec: int = int(floorf(maxf(elapsed, 0.0)))
	var time_str: String = "%02d:%02d" % [total_sec / 60, total_sec % 60]
	_stats_label.text = L10n.t("Thời gian sống sót: %s   •   Hạ gục: %d   •   Cấp đạt được: %d   •   Đợt: %d") % [
		time_str,
		kills,
		level,
		wave
	]

	_perm_panel.visible = not newly_unlocked_perm.is_empty()
	if not newly_unlocked_perm.is_empty():
		var resolved_perm: String = newly_unlocked_perm
		var p_data: PermanentUpgradeData = CampaignCatalog.get_permanent_upgrade(newly_unlocked_perm)
		if p_data != null:
			resolved_perm = "%s (%s)" % [L10n.t(p_data.name), L10n.t(p_data.item_name)]
		else:
			resolved_perm = L10n.t(newly_unlocked_perm)
		_perm_label.text = L10n.t("NÂNG CẤP VĨNH VIỄN MỚI: %s") % resolved_perm

	_next_mission_label.visible = not next_mission_label.is_empty()
	if not next_mission_label.is_empty():
		var resolved_next: String = next_mission_label
		var next_gen: GenerationData = CampaignCatalog.get_generation(next_mission_label)
		if next_gen != null:
			resolved_next = L10n.t("Màn %02d — %s (%s)") % [next_gen.index, next_gen.code, L10n.t(next_gen.region_name)]
		else:
			resolved_next = L10n.t(next_mission_label)
		_next_mission_label.text = L10n.t("Mở khóa màn tiếp theo: %s") % resolved_next

	visible = true
	_retry_btn.grab_focus()


func _on_retry_pressed() -> void:
	AudioManager.play_ui("ui_click")
	visible = false
	retry_requested.emit()


func _on_mission_select_pressed() -> void:
	AudioManager.play_ui("ui_click")
	visible = false
	mission_select_requested.emit()


func _on_menu_pressed() -> void:
	AudioManager.play_ui("ui_click")
	visible = false
	menu_requested.emit()


func _on_hover() -> void:
	AudioManager.play_ui("ui_hover")
