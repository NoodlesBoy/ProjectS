extends CanvasLayer

signal upgrade_selected(upgrade_id: String)
signal upgrade_skipped()
signal quiz_answered(is_correct: bool, question_id: String)

@onready var _quiz_view: VBoxContainer = %QuizView
@onready var _quiz_topic_label: Label = %QuizTopicLabel
@onready var _quiz_question_label: Label = %QuizQuestionLabel
@onready var _quiz_options_box: VBoxContainer = %QuizOptionsBox
@onready var _quiz_feedback_box: VBoxContainer = %QuizFeedbackBox
@onready var _quiz_result_label: Label = %QuizResultLabel
@onready var _quiz_explanation_label: Label = %QuizExplanationLabel
@onready var _quiz_continue_btn: Button = %QuizContinueButton

@onready var _upgrade_view: VBoxContainer = %UpgradeView
@onready var _cards_box: BoxContainer = %CardsContainer

const AUTO_ADVANCE_CORRECT_SEC: float = 1.0
const AUTO_ADVANCE_WRONG_SEC: float = 1.15

var _active_choice_ids: Array[String] = []
var _current_question: QuizQuestionData = null
var _quiz_mode_active: bool = false
var _quiz_has_answered: bool = false
var _quiz_was_correct: bool = false
var _auto_advance_countdown: float = -1.0
var _option_buttons: Array[Button] = []

var _style_opt_normal: StyleBoxFlat = null
var _style_opt_hover: StyleBoxFlat = null
var _style_opt_pressed: StyleBoxFlat = null
var _style_correct: StyleBoxFlat = null
var _style_wrong: StyleBoxFlat = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_process(false)
	_init_feedback_styles()
	if _quiz_continue_btn != null:
		_quiz_continue_btn.visible = false
		_quiz_continue_btn.pressed.connect(_on_quiz_continue_pressed)
		_quiz_continue_btn.mouse_entered.connect(_on_hover)
	if has_node("/root/CampaignProgress"):
		get_node("/root/CampaignProgress").call("apply_font_scale_to_tree", self)


func _process(delta: float) -> void:
	if not visible:
		return
	if _auto_advance_countdown > 0.0:
		_auto_advance_countdown -= delta
		if _auto_advance_countdown <= 0.0:
			_auto_advance_countdown = -1.0
			set_process(false)
			_complete_quiz_transition()
	else:
		set_process(false)


func _init_feedback_styles() -> void:
	_style_opt_normal = StyleBoxFlat.new()
	_style_opt_normal.bg_color = Color(0.118, 0.137, 0.286, 0.98)
	_style_opt_normal.border_width_left = 2
	_style_opt_normal.border_width_top = 2
	_style_opt_normal.border_width_right = 2
	_style_opt_normal.border_width_bottom = 2
	_style_opt_normal.border_color = Color(0.306, 0.337, 0.518, 1.0)
	_style_opt_normal.shadow_color = UiTypography.DEFAULT_OUTLINE_COLOR
	_style_opt_normal.shadow_size = 0
	_style_opt_normal.shadow_offset = Vector2(2, 2)
	_style_opt_normal.content_margin_left = 12.0
	_style_opt_normal.content_margin_right = 12.0
	_style_opt_normal.content_margin_top = 8.0
	_style_opt_normal.content_margin_bottom = 8.0

	_style_opt_hover = StyleBoxFlat.new()
	_style_opt_hover.bg_color = Color(0.18, 0.21, 0.42, 1.0)
	_style_opt_hover.border_width_left = 2
	_style_opt_hover.border_width_top = 2
	_style_opt_hover.border_width_right = 2
	_style_opt_hover.border_width_bottom = 2
	_style_opt_hover.border_color = Color(0.176, 0.886, 0.902, 1.0)
	_style_opt_hover.shadow_color = UiTypography.DEFAULT_OUTLINE_COLOR
	_style_opt_hover.shadow_size = 0
	_style_opt_hover.shadow_offset = Vector2(2, 2)
	_style_opt_hover.content_margin_left = 12.0
	_style_opt_hover.content_margin_right = 12.0
	_style_opt_hover.content_margin_top = 8.0
	_style_opt_hover.content_margin_bottom = 8.0

	_style_opt_pressed = StyleBoxFlat.new()
	_style_opt_pressed.bg_color = Color(0.086, 0.227, 0.369, 1.0)
	_style_opt_pressed.border_width_left = 2
	_style_opt_pressed.border_width_top = 2
	_style_opt_pressed.border_width_right = 2
	_style_opt_pressed.border_width_bottom = 2
	_style_opt_pressed.border_color = Color(1.0, 0.882, 0.302, 1.0)
	_style_opt_pressed.content_margin_left = 12.0
	_style_opt_pressed.content_margin_right = 12.0
	_style_opt_pressed.content_margin_top = 8.0
	_style_opt_pressed.content_margin_bottom = 8.0

	_style_correct = StyleBoxFlat.new()
	_style_correct.bg_color = Color(0.055, 0.29, 0.19, 0.98)
	_style_correct.border_width_left = 2
	_style_correct.border_width_top = 2
	_style_correct.border_width_right = 2
	_style_correct.border_width_bottom = 2
	_style_correct.border_color = Color(0.118, 0.788, 0.42, 1.0)
	_style_correct.content_margin_left = 12.0
	_style_correct.content_margin_right = 12.0
	_style_correct.content_margin_top = 8.0
	_style_correct.content_margin_bottom = 8.0

	_style_wrong = StyleBoxFlat.new()
	_style_wrong.bg_color = Color(0.38, 0.075, 0.17, 0.98)
	_style_wrong.border_width_left = 2
	_style_wrong.border_width_top = 2
	_style_wrong.border_width_right = 2
	_style_wrong.border_width_bottom = 2
	_style_wrong.border_color = Color(0.902, 0.224, 0.388, 1.0)
	_style_wrong.content_margin_left = 12.0
	_style_wrong.content_margin_right = 12.0
	_style_wrong.content_margin_top = 8.0
	_style_wrong.content_margin_bottom = 8.0


func show_choices(choices: Array, current_levels: Dictionary, quiz_question: QuizQuestionData = null) -> void:
	for child: Node in _cards_box.get_children():
		child.queue_free()
	_active_choice_ids.clear()

	for idx: int in range(choices.size()):
		var item: Variant = choices[idx]
		if item == null:
			continue
		if typeof(item) == TYPE_OBJECT and not is_instance_valid(item):
			continue
		if not (item is Dictionary) and not (item is Object):
			continue
		var card_idx: int = _active_choice_ids.size()
		var upg_id: String = _read_str(item, "id", "")
		var upg_name: String = _read_str(item, "name", upg_id)
		var upg_desc: String = _read_str(item, "description_template", _read_str(item, "description", ""))
		var max_lvl: int = maxi(1, _read_int(item, "max_level", 3))
		var rarity: int = clampi(_read_int(item, "rarity", 0), 0, 3)
		var icon_path: String = _read_str(item, "icon_path", "")
		var raw_cur: Variant = current_levels.get(upg_id, 0)
		var cur_lvl: int = int(raw_cur) if (typeof(raw_cur) == TYPE_INT or typeof(raw_cur) == TYPE_FLOAT) else 0
		var next_lvl: int = mini(cur_lvl + 1, max_lvl)

		_active_choice_ids.append(upg_id)
		var card_btn: Button = _create_choice_card(card_idx, upg_id, upg_name, upg_desc, next_lvl, max_lvl, icon_path, rarity)
		_cards_box.add_child(card_btn)

	visible = true
	AudioManager.play_sfx("level_up", 0.0)

	if quiz_question != null and not quiz_question.options.is_empty():
		_show_quiz_phase(quiz_question)
	else:
		_show_upgrade_phase()

	if has_node("/root/CampaignProgress"):
		get_node("/root/CampaignProgress").call("apply_font_scale_to_tree", self)


func _show_quiz_phase(q: QuizQuestionData) -> void:
	_current_question = q
	_quiz_mode_active = true
	_quiz_has_answered = false
	_quiz_was_correct = false
	_auto_advance_countdown = -1.0
	set_process(false)

	_quiz_view.visible = true
	_upgrade_view.visible = false
	_quiz_feedback_box.visible = false
	if _quiz_continue_btn != null:
		_quiz_continue_btn.visible = false

	_quiz_topic_label.text = L10n.t(q.topic)
	_quiz_question_label.text = L10n.t(q.question)

	for child: Node in _quiz_options_box.get_children():
		child.queue_free()
	_option_buttons.clear()

	var prefixes: PackedStringArray = PackedStringArray(["A", "B", "C", "D"])
	for i: int in range(q.options.size()):
		var btn: Button = Button.new()
		var prefix: String = prefixes[i] if i < prefixes.size() else str(i + 1)
		btn.text = "%s.  %s" % [prefix, L10n.t(q.options[i])]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.custom_minimum_size = Vector2(0, 48)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 14)
		btn.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(0.75, 0.98, 1.0, 1.0))
		btn.add_theme_color_override("font_focus_color", Color(0.75, 0.98, 1.0, 1.0))
		if _style_opt_normal != null:
			btn.add_theme_stylebox_override("normal", _style_opt_normal)
		if _style_opt_hover != null:
			btn.add_theme_stylebox_override("hover", _style_opt_hover)
			btn.add_theme_stylebox_override("focus", _style_opt_hover)
		if _style_opt_pressed != null:
			btn.add_theme_stylebox_override("pressed", _style_opt_pressed)
		var opt_idx: int = i
		btn.pressed.connect(func() -> void: answer_quiz(opt_idx))
		btn.mouse_entered.connect(_on_hover)
		_quiz_options_box.add_child(btn)
		_option_buttons.append(btn)

	if not _option_buttons.is_empty():
		_option_buttons[0].grab_focus()


func answer_quiz(option_index: int) -> void:
	if not _quiz_mode_active or _quiz_has_answered or _current_question == null:
		return
	if option_index < 0 or option_index >= _current_question.options.size():
		return

	_quiz_has_answered = true
	_quiz_was_correct = (option_index == _current_question.correct_index)

	for i: int in range(_option_buttons.size()):
		var b: Button = _option_buttons[i]
		b.disabled = true
		if i == _current_question.correct_index:
			b.add_theme_stylebox_override("disabled", _style_correct)
			b.add_theme_color_override("font_disabled_color", Color(0.95, 1.0, 0.96, 1.0))
		elif i == option_index and not _quiz_was_correct:
			b.add_theme_stylebox_override("disabled", _style_wrong)
			b.add_theme_color_override("font_disabled_color", Color(1.0, 0.92, 0.92, 1.0))
		elif _style_opt_normal != null:
			b.add_theme_stylebox_override("disabled", _style_opt_normal)
			b.add_theme_color_override("font_disabled_color", Color(0.55, 0.58, 0.72, 0.8))

	if _quiz_was_correct:
		AudioManager.play_sfx("perm_upgrade", 0.0)
		_quiz_result_label.text = L10n.t("Chính xác!")
		_quiz_result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_quiz_result_label.add_theme_color_override("font_color", Color(0.18, 0.98, 0.78, 1.0))
		_quiz_explanation_label.visible = false
		_auto_advance_countdown = AUTO_ADVANCE_CORRECT_SEC
	else:
		AudioManager.play_sfx("defeat", 0.0)
		_quiz_result_label.text = L10n.t("Chưa chính xác!")
		_quiz_result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_quiz_result_label.add_theme_color_override("font_color", Color(1.0, 0.34, 0.62, 1.0))
		_quiz_explanation_label.text = L10n.t(_current_question.explanation)
		_quiz_explanation_label.visible = true
		_auto_advance_countdown = AUTO_ADVANCE_WRONG_SEC

	_quiz_feedback_box.visible = true
	if _quiz_continue_btn != null:
		_quiz_continue_btn.visible = false
	set_process(true)
	quiz_answered.emit(_quiz_was_correct, _current_question.id)


func _complete_quiz_transition() -> void:
	if not visible or not _quiz_mode_active or not _quiz_has_answered:
		return
	_auto_advance_countdown = -1.0
	set_process(false)
	if _quiz_was_correct:
		_show_upgrade_phase()
	else:
		_quiz_mode_active = false
		_current_question = null
		visible = false
		_active_choice_ids.clear()
		upgrade_skipped.emit()


func cancel() -> void:
	_auto_advance_countdown = -1.0
	_quiz_mode_active = false
	_quiz_has_answered = false
	_quiz_was_correct = false
	_current_question = null
	set_process(false)
	_active_choice_ids.clear()
	_option_buttons.clear()
	var vp: Viewport = get_viewport()
	if vp != null:
		var focus_owner: Control = vp.gui_get_focus_owner()
		if focus_owner != null and is_ancestor_of(focus_owner):
			focus_owner.release_focus()
	if _quiz_view != null:
		_quiz_view.visible = false
	if _upgrade_view != null:
		_upgrade_view.visible = false
	if _quiz_feedback_box != null:
		_quiz_feedback_box.visible = false
	if _quiz_continue_btn != null:
		_quiz_continue_btn.visible = false
	visible = false


func _on_quiz_continue_pressed() -> void:
	if not _quiz_mode_active or not _quiz_has_answered:
		return
	AudioManager.play_ui("ui_click")
	_complete_quiz_transition()


func _show_upgrade_phase() -> void:
	_quiz_mode_active = false
	_current_question = null
	_quiz_view.visible = false
	_upgrade_view.visible = true
	if _cards_box.get_child_count() > 0:
		var first_btn: Control = _cards_box.get_child(0) as Control
		if first_btn != null:
			first_btn.grab_focus()


func is_in_quiz_phase() -> bool:
	return visible and _quiz_mode_active


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _quiz_mode_active:
		if _quiz_has_answered:
			if event.is_action_pressed("confirm"):
				get_viewport().set_input_as_handled()
				_on_quiz_continue_pressed()
			return
		if event.is_action_pressed("choose_1"):
			get_viewport().set_input_as_handled()
			answer_quiz(0)
		elif event.is_action_pressed("choose_2"):
			get_viewport().set_input_as_handled()
			answer_quiz(1)
		elif event.is_action_pressed("choose_3"):
			get_viewport().set_input_as_handled()
			answer_quiz(2)
		elif event is InputEventKey:
			var key_ev := event as InputEventKey
			if key_ev.pressed and not key_ev.echo and key_ev.physical_keycode == KEY_4:
				get_viewport().set_input_as_handled()
				answer_quiz(3)
		return

	if _active_choice_ids.is_empty():
		return
	if event.is_action_pressed("choose_1") and _active_choice_ids.size() >= 1:
		get_viewport().set_input_as_handled()
		_select_upgrade(_active_choice_ids[0])
	elif event.is_action_pressed("choose_2") and _active_choice_ids.size() >= 2:
		get_viewport().set_input_as_handled()
		_select_upgrade(_active_choice_ids[1])
	elif event.is_action_pressed("choose_3") and _active_choice_ids.size() >= 3:
		get_viewport().set_input_as_handled()
		_select_upgrade(_active_choice_ids[2])


func _create_choice_card(
	idx: int,
	upg_id: String,
	upg_name: String,
	upg_desc: String,
	next_lvl: int,
	max_lvl: int,
	icon_path: String,
	rarity: int = 0
) -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(400, 114)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.clip_contents = true
	var rarity_col: Color = RunUpgradeData.get_rarity_color(rarity)
	var card_border: Color = Color(0.306, 0.337, 0.518, 1.0) if rarity == 0 else rarity_col
	var card_norm := StyleBoxFlat.new()
	card_norm.bg_color = Color(0.055, 0.063, 0.149, 0.96)
	card_norm.border_width_left = 2
	card_norm.border_width_top = 2
	card_norm.border_width_right = 2
	card_norm.border_width_bottom = 2
	card_norm.border_color = card_border
	card_norm.shadow_color = UiTypography.DEFAULT_OUTLINE_COLOR
	card_norm.shadow_size = 0
	card_norm.shadow_offset = Vector2(2, 2)
	var card_hover := StyleBoxFlat.new()
	card_hover.bg_color = Color(0.118, 0.137, 0.286, 1.0)
	card_hover.border_width_left = 2
	card_hover.border_width_top = 2
	card_hover.border_width_right = 2
	card_hover.border_width_bottom = 2
	card_hover.border_color = Color(1.0, 0.882, 0.302, 1.0)
	card_hover.shadow_color = UiTypography.DEFAULT_OUTLINE_COLOR
	card_hover.shadow_size = 0
	card_hover.shadow_offset = Vector2(2, 2)
	btn.add_theme_stylebox_override("normal", card_norm)
	btn.add_theme_stylebox_override("hover", card_hover)
	btn.add_theme_stylebox_override("focus", card_hover)
	btn.add_theme_stylebox_override("pressed", card_hover)
	btn.pressed.connect(func() -> void: _select_upgrade(upg_id))
	btn.mouse_entered.connect(_on_hover)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 10)
	btn.add_child(margin)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 12)
	margin.add_child(hbox)

	# Left column: icon + hotkey badge
	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(62, 0)
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.add_theme_constant_override("separation", 4)
	hbox.add_child(left_col)

	var icon_rect: TextureRect = TextureRect.new()
	icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon_rect.custom_minimum_size = Vector2(46, 46)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		var tex: Texture2D = load(icon_path) as Texture2D
		if tex != null:
			icon_rect.texture = tex
	left_col.add_child(icon_rect)

	var key_lbl: Label = Label.new()
	key_lbl.text = L10n.t("[Phím %d]") % (idx + 1)
	key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key_lbl.add_theme_font_override("font", UiTypography.FONT_SUBHEAD)
	key_lbl.add_theme_font_size_override("font_size", 11)
	key_lbl.add_theme_color_override("font_color", Color(0.176, 0.886, 0.902, 1.0))
	key_lbl.add_theme_color_override("font_outline_color", UiTypography.DEFAULT_OUTLINE_COLOR)
	key_lbl.add_theme_constant_override("outline_size", 2)
	key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.add_child(key_lbl)

	# Right column: title + level, description, scope tag
	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.add_theme_constant_override("separation", 4)
	hbox.add_child(right_col)

	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_theme_constant_override("separation", 8)
	right_col.add_child(header_row)

	var name_lbl: Label = Label.new()
	name_lbl.text = L10n.t(upg_name)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTypography.apply_subhead(name_lbl, 20, 3)
	name_lbl.add_theme_color_override("font_color", RunUpgradeData.get_rarity_color(rarity))
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_child(name_lbl)

	var lvl_lbl: Label = Label.new()
	lvl_lbl.text = L10n.t("Cấp %d / %d") % [next_lvl, max_lvl]
	lvl_lbl.add_theme_font_size_override("font_size", 13)
	lvl_lbl.add_theme_color_override("font_color", Color(0.988, 0.855, 0.42, 1.0))
	lvl_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_child(lvl_lbl)

	var desc_lbl: Label = Label.new()
	desc_lbl.text = L10n.t(upg_desc)
	desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_lbl.add_theme_font_size_override("font_size", 13)
	desc_lbl.add_theme_color_override("font_color", Color(0.816, 0.886, 0.969, 1.0))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.add_child(desc_lbl)

	return btn


func _select_upgrade(upgrade_id: String) -> void:
	AudioManager.play_ui("ui_click")
	visible = false
	_active_choice_ids.clear()
	upgrade_selected.emit(upgrade_id)


func _on_hover() -> void:
	AudioManager.play_ui("ui_hover")


func _read_str(item: Variant, key: String, fallback: String) -> String:
	if item is Dictionary:
		var val: Variant = (item as Dictionary).get(key, null)
		if val != null:
			return str(val)
		return fallback
	if typeof(item) == TYPE_OBJECT and is_instance_valid(item):
		var val: Variant = (item as Object).get(key)
		if val != null:
			return str(val)
	return fallback


func _read_int(item: Variant, key: String, fallback: int) -> int:
	if item is Dictionary:
		var val: Variant = (item as Dictionary).get(key, null)
		if typeof(val) == TYPE_INT or typeof(val) == TYPE_FLOAT:
			var f: float = float(val)
			if not is_nan(f) and is_finite(f):
				return int(f)
		return fallback
	if typeof(item) == TYPE_OBJECT and is_instance_valid(item):
		var val: Variant = (item as Object).get(key)
		if typeof(val) == TYPE_INT or typeof(val) == TYPE_FLOAT:
			var f: float = float(val)
			if not is_nan(f) and is_finite(f):
				return int(f)
	return fallback
