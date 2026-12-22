extends Control

const SAM_LV1_PORTRAIT_PATH: String = "res://assets/sprites/sam_master.png"
const SAM_LV2_PORTRAIT_PATH: String = "res://assets/sprites/sam_lv2_portrait.png"
const SAM_LV3_PORTRAIT_PATH: String = "res://assets/sprites/sam_lv3_portrait.png"

@onready var _back_btn: Button = %BackButton
@onready var _portrait_rect: TextureRect = %PortraitRect
@onready var _sam_name_label: Label = $MarginContainer/MainVBox/MainFrame/BodySplit/LeftPanel/LeftVBox/IdentityRow/IdentityText/SamName
@onready var _sam_desc_label: Label = $MarginContainer/MainVBox/MainFrame/BodySplit/LeftPanel/LeftVBox/IdentityRow/IdentityText/SamDesc
@onready var _progress_label: Label = %ProgressLabel
@onready var _progress_bar: ProgressBar = %ProgressBar
@onready var _amoled_status_label: Label = %AmoledStatusLabel
@onready var _stats_list: VBoxContainer = %StatsList
@onready var _perm_list: VBoxContainer = %PermanentUpgradeList


func _ready() -> void:
	get_tree().paused = false
	_back_btn.pressed.connect(_on_back_pressed)
	_back_btn.mouse_entered.connect(_on_hover)
	_load_portrait()
	_populate_profile()
	AudioManager.play_bgm("menu")
	CampaignProgress.apply_font_scale_to_tree(self)
	_back_btn.grab_focus()


func _resolve_armor_tier() -> String:
	if CampaignProgress.has_permanent_upgrade("perm_s22_armor_combo") or bool(CampaignProgress.get_story_flag("sam_lv3_equipped", false)):
		return "lv3"
	for pid: String in [
		"perm_s6_curved_display",
		"perm_s7_dual_pixel",
		"perm_s8_infinity_display",
		"perm_s9_dual_aperture",
		"perm_s10_powershare"
	]:
		if CampaignProgress.has_permanent_upgrade(pid):
			return "lv2"
	return "lv1"


func _load_portrait() -> void:
	var tier: String = _resolve_armor_tier()
	var path: String = SAM_LV1_PORTRAIT_PATH
	if tier == "lv3" and ResourceLoader.exists(SAM_LV3_PORTRAIT_PATH):
		path = SAM_LV3_PORTRAIT_PATH
	elif tier == "lv2" and ResourceLoader.exists(SAM_LV2_PORTRAIT_PATH):
		path = SAM_LV2_PORTRAIT_PATH
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path) as Texture2D
		if tex != null:
			_portrait_rect.texture = tex
			_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if _sam_name_label != null:
		var tier_label: String = L10n.t("Giáp LV3") if tier == "lv3" else (L10n.t("Giáp LV2") if tier == "lv2" else L10n.t("Giáp LV1"))
		_sam_name_label.text = "SAM — %s" % tier_label
	if _sam_desc_label != null:
		if tier == "lv3":
			_sam_desc_label.text = L10n.t("Chiến binh cyborg — Giáp 3 xanh-vàng, đai đỏ & vỏ kiếm S-Beam.")
		elif tier == "lv2":
			_sam_desc_label.text = L10n.t("Chiến binh cyborg — Giáp LV2 nâng cấp qua S6–S10.")
		else:
			_sam_desc_label.text = L10n.t("Chiến binh cyborg — Giáp trắng, xanh dương & tím than.")


func _populate_profile() -> void:
	var all_gens: Array[GenerationData] = CampaignCatalog.get_generations()
	var total_gens: int = all_gens.size()
	var completed_count: int = CampaignProgress.completed_missions.size()
	_progress_label.text = L10n.t("Tiến độ chiến dịch: %d / %d thế hệ Galaxy S") % [completed_count, total_gens]
	_progress_bar.max_value = float(maxi(total_gens, 1))
	_progress_bar.value = float(completed_count)

	if CampaignProgress.is_color_world_unlocked():
		_amoled_status_label.text = L10n.t("Thế giới màu Super AMOLED: Đã mở (Vĩnh viễn)")
		_amoled_status_label.add_theme_color_override("font_color", Color(0.118, 0.788, 0.42, 1.0))
	else:
		_amoled_status_label.text = L10n.t("Thế giới màu Super AMOLED: Chưa mở (Đơn sắc)")
		_amoled_status_label.add_theme_color_override("font_color", Color(0.753, 0.816, 0.91, 1.0))

	_populate_stats()
	_populate_permanent_upgrades()


func _populate_stats() -> void:
	for child: Node in _stats_list.get_children():
		child.queue_free()

	var perm_mods: Dictionary = CampaignProgress.get_permanent_stat_modifiers()
	var computed: Dictionary = StatCalculator.compute({}, perm_mods, {})

	var weapons_list: Array[String] = [L10n.t("Xà Beng")]
	if CampaignProgress.has_permanent_upgrade("perm_s3_s_beam"):
		weapons_list.append(L10n.t("Gươm S-Beam"))
	if CampaignProgress.has_permanent_upgrade("perm_s21_s_pen"):
		weapons_list.append(L10n.t("Súng S-Pen"))
	if CampaignProgress.has_permanent_upgrade("perm_s24_galaxy_ai_drone"):
		weapons_list.append(L10n.t("Drone Galaxy AI"))

	var rows: Array[Array] = [
		[L10n.t("HP tối đa"), "%d" % int(roundf(float(computed.get("max_hp", 100.0))))],
		[L10n.t("Tốc độ di chuyển"), "%d px/s" % int(roundf(float(computed.get("move_speed", 185.0))))],
		[L10n.t("Giáp (Giảm sát thương)"), "%.1f" % float(computed.get("armor", 0.0))],
		[L10n.t("Tốc độ đánh"), "%.2fx" % float(computed.get("attack_speed", 1.0))],
		[L10n.t("Sát thương"), "%.0f%%" % (float(computed.get("damage_multiplier", 1.0)) * 100.0)],
		[L10n.t("Hồi máu"), L10n.t("%.1f HP/giây") % float(computed.get("hp_regen", 0.0))],
		[L10n.t("Vũ khí kích hoạt"), ", ".join(weapons_list)]
	]

	for entry: Array in rows:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var key_lbl: Label = Label.new()
		key_lbl.text = str(entry[0])
		key_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		key_lbl.size_flags_stretch_ratio = 0.85
		key_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		key_lbl.add_theme_font_size_override("font_size", 14)
		key_lbl.add_theme_color_override("font_color", Color(0.82, 0.88, 0.98, 1.0))
		key_lbl.add_theme_color_override("font_outline_color", UiTypography.DEFAULT_OUTLINE_COLOR)
		key_lbl.add_theme_constant_override("outline_size", 2)
		row.add_child(key_lbl)

		var val_lbl: Label = Label.new()
		val_lbl.text = str(entry[1])
		val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		val_lbl.size_flags_stretch_ratio = 1.15
		val_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_lbl.add_theme_font_override("font", UiTypography.FONT_SUBHEAD)
		val_lbl.add_theme_font_size_override("font_size", 14)
		val_lbl.add_theme_color_override("font_color", Color(0.176, 0.886, 0.902, 1.0))
		val_lbl.add_theme_color_override("font_outline_color", UiTypography.DEFAULT_OUTLINE_COLOR)
		val_lbl.add_theme_constant_override("outline_size", 2)
		row.add_child(val_lbl)
		_stats_list.add_child(row)


func _populate_permanent_upgrades() -> void:
	for child: Node in _perm_list.get_children():
		child.queue_free()

	var unlocked_ids: Array[String] = CampaignProgress.unlocked_permanent_upgrades
	if unlocked_ids.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.text = L10n.t("Chưa có nâng cấp vĩnh viễn nào.\nThu hồi Galaxy S1 tại Màn 01 (S1) để mở màu thế giới vĩnh viễn!")
		empty_lbl.add_theme_color_override("font_color", Color(0.659, 0.729, 0.839, 1.0))
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_perm_list.add_child(empty_lbl)
		return

	var card_style: StyleBoxFlat = StyleBoxFlat.new()
	card_style.bg_color = Color(0.055, 0.063, 0.149, 0.96)
	card_style.border_width_left = 2
	card_style.border_width_top = 2
	card_style.border_width_right = 2
	card_style.border_width_bottom = 2
	card_style.border_color = Color(1.0, 0.882, 0.302, 0.95)
	card_style.shadow_color = UiTypography.DEFAULT_OUTLINE_COLOR
	card_style.shadow_size = 0
	card_style.shadow_offset = Vector2(2, 2)
	card_style.content_margin_left = 10.0
	card_style.content_margin_top = 8.0
	card_style.content_margin_right = 10.0
	card_style.content_margin_bottom = 8.0

	for upg_id: String in unlocked_ids:
		var data: PermanentUpgradeData = CampaignCatalog.get_permanent_upgrade(upg_id)
		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", card_style)
		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 4)
		card.add_child(vbox)

		var title: Label = Label.new()
		if data != null:
			title.text = L10n.t("%s — Vật phẩm: %s") % [L10n.t(data.name), L10n.t(data.item_name)]
		else:
			title.text = upg_id
		UiTypography.apply_subhead(title, 18, 2)
		title.add_theme_color_override("font_color", Color(1.0, 0.882, 0.302, 1.0))
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(title)

		var desc: Label = Label.new()
		desc.text = L10n.t(data.description) if data != null else L10n.t("Nâng cấp vĩnh viễn đã mở khóa.")
		desc.add_theme_color_override("font_color", Color(0.847, 0.902, 0.976, 1.0))
		desc.add_theme_font_size_override("font_size", 15)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(desc)

		_perm_list.add_child(card)


func _on_back_pressed() -> void:
	AudioManager.play_ui("ui_click")
	SceneRouter.trigger_button_fx(_back_btn)
	SceneRouter.go_to_main_menu()


func _on_hover() -> void:
	AudioManager.play_ui("ui_hover")
