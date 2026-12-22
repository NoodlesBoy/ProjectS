extends CanvasLayer

signal dialogue_finished(dialogue_id: String, was_skipped: bool)

const CHARS_PER_SEC: float = 48.0

const PORTRAIT_PATHS: Dictionary = {
	"sam": "res://assets/sprites/sam_portrait.png",
	"kcc": "res://assets/sprites/kcc_portrait.png",
	"kcd": "res://assets/sprites/kcc_portrait.png",
	"neo": "res://assets/sprites/neo_portrait.png",
	"neo_red_eye": "res://assets/sprites/neo_red_eye_portrait.png",
	"f": "res://assets/sprites/f_portrait.png",
	"f_upgraded": "res://assets/sprites/f_upgraded_portrait.png",
	"old_man": "res://assets/sprites/old_man_portrait.png",
	"galaxy_ai": "res://assets/sprites/galaxy_ai_portrait.png",
	"iphone8": "res://assets/sprites/boss_iphone_8_portrait.png",
	"iphonese": "res://assets/sprites/boss_iphone_se_2020_portrait.png",
	"xiaomi": "res://assets/sprites/boss_xiaomi_13_ultra_portrait.png",
	"iphone15": "res://assets/sprites/boss_iphone_15_portrait.png",
	"iphone18": "res://assets/sprites/boss_iphone_18_pro_max_portrait.png",
	"city_warden_a": "res://assets/sprites/boss_city_warden_a_portrait.png",
	"city_warden_b": "res://assets/sprites/boss_city_warden_b_portrait.png",
	"kcd_enraged": "res://assets/sprites/boss_kcd_enraged_portrait.png"
}

@onready var _portrait_rect: TextureRect = %PortraitRect
@onready var _fallback_badge: CenterContainer = %FallbackPortraitBadge
@onready var _fallback_label: Label = %FallbackPortraitLabel
@onready var _speaker_label: Label = %SpeakerLabel
@onready var _tag_label: Label = %TagLabel
@onready var _text_label: Label = %DialogueText
@onready var _next_btn: Button = %NextButton
@onready var _skip_btn: Button = %SkipButton

var _dialogue_id: String = ""
var _is_canon: bool = true
var _lines: Array[Dictionary] = []
var _current_index: int = 0
var _full_text: String = ""
var _visible_chars_f: float = 0.0
var _is_revealing: bool = false
var _was_paused_before: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_next_btn.focus_mode = Control.FOCUS_NONE
	_skip_btn.focus_mode = Control.FOCUS_NONE
	_next_btn.pressed.connect(_on_next_pressed)
	_skip_btn.pressed.connect(_on_skip_pressed)
	_next_btn.mouse_entered.connect(_on_hover)
	_skip_btn.mouse_entered.connect(_on_hover)
	if has_node("/root/CampaignProgress"):
		get_node("/root/CampaignProgress").call("apply_font_scale_to_tree", self)


func start_dialogue(dialogue_source: Variant, can_skip: bool = false) -> void:
	if visible and not _lines.is_empty():
		_finish_dialogue(false)

	_lines.clear()
	_dialogue_id = ""
	_is_canon = true

	if dialogue_source is DialogueData:
		var data := dialogue_source as DialogueData
		_dialogue_id = data.id
		_is_canon = data.is_canon
		_lines = data.lines.duplicate(true)
	elif typeof(dialogue_source) == TYPE_ARRAY:
		for item: Variant in (dialogue_source as Array):
			if item is Dictionary:
				_lines.append((item as Dictionary).duplicate(true))

	if _lines.is_empty():
		var was_paused: bool = get_tree().paused if get_tree() != null else false
		var empty_id: String = _dialogue_id
		visible = false
		_dialogue_id = ""
		if get_tree() != null:
			get_tree().paused = was_paused
		dialogue_finished.emit(empty_id, false)
		return

	_was_paused_before = get_tree().paused if get_tree() != null else false
	_current_index = 0
	_skip_btn.visible = can_skip
	visible = true
	if get_tree() != null:
		get_tree().paused = true
	_show_current_line()
	var vp: Viewport = get_viewport()
	if vp != null:
		var focus_owner: Control = vp.gui_get_focus_owner()
		if focus_owner != null:
			focus_owner.release_focus()


func _process(delta: float) -> void:
	if not visible or not _is_revealing:
		return
	_visible_chars_f += CHARS_PER_SEC * delta
	var total_chars: int = _full_text.length()
	if int(_visible_chars_f) >= total_chars:
		_text_label.visible_characters = -1
		_is_revealing = false
		_update_next_button_label()
	else:
		_text_label.visible_characters = int(_visible_chars_f)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("confirm") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_on_next_pressed()


func _show_current_line() -> void:
	var line: Dictionary = _lines[_current_index]
	var speaker: String = str(line.get("speaker", ""))
	_speaker_label.text = L10n.t(speaker) if has_node("/root/L10n") else speaker

	var tag_text: String = str(line.get("tag", ""))
	if tag_text.is_empty() and ((not _is_canon) or bool(line.get("is_proposal", false))):
		tag_text = "[Đề xuất tạm]"
	_tag_label.visible = not tag_text.is_empty()
	_tag_label.text = L10n.t(tag_text) if has_node("/root/L10n") else tag_text

	_update_portrait(str(line.get("portrait", "")), speaker)

	var raw_text: String = str(line.get("text", ""))
	_full_text = L10n.t(raw_text) if has_node("/root/L10n") else raw_text
	_text_label.text = _full_text
	_text_label.visible_characters = 0
	_visible_chars_f = 0.0
	_is_revealing = true
	_update_next_button_label()


func _update_portrait(portrait_key: String, speaker: String) -> void:
	var key_lower: String = portrait_key.to_lower()
	var path: String = str(PORTRAIT_PATHS.get(key_lower, ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			_portrait_rect.texture = tex
			_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			_portrait_rect.visible = true
			_fallback_badge.visible = false
			return

	_portrait_rect.texture = null
	_portrait_rect.visible = false
	_fallback_badge.visible = true

	match key_lower:
		"sam":
			_fallback_label.text = "SAM"
			_fallback_label.add_theme_color_override("font_color", Color(0.176, 0.886, 0.902, 1.0))
		"kcc":
			_fallback_label.text = "KCC"
			_fallback_label.add_theme_color_override("font_color", Color(1.0, 0.882, 0.302, 1.0))
		"neo":
			_fallback_label.text = "NEO"
			_fallback_label.add_theme_color_override("font_color", Color(0.902, 0.224, 0.388, 1.0))
		"neo_red_eye":
			_fallback_label.text = "NEO!"
			_fallback_label.add_theme_color_override("font_color", Color(1.0, 0.22, 0.26, 1.0))
		"f", "f_upgraded":
			_fallback_label.text = "F"
			_fallback_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.78, 1.0))
		"old_man":
			_fallback_label.text = "LÃO"
			_fallback_label.add_theme_color_override("font_color", Color(0.96, 0.84, 0.44, 1.0))
		"galaxy_ai":
			_fallback_label.text = "AI"
			_fallback_label.add_theme_color_override("font_color", Color(0.28, 0.94, 1.0, 1.0))
		"iphone8", "iphonese", "iphone15", "iphone18", "city_warden_a", "city_warden_b":
			_fallback_label.text = "iP"
			_fallback_label.add_theme_color_override("font_color", Color(1.0, 0.32, 0.42, 1.0))
		"kcd_enraged":
			_fallback_label.text = "KCD!"
			_fallback_label.add_theme_color_override("font_color", Color(1.0, 0.36, 0.18, 1.0))
		"xiaomi":
			_fallback_label.text = "MI"
			_fallback_label.add_theme_color_override("font_color", Color(1.0, 0.56, 0.24, 1.0))
		_:
			var short_name: String = speaker.strip_edges().left(3).to_upper()
			_fallback_label.text = short_name if not short_name.is_empty() else "..."
			_fallback_label.add_theme_color_override("font_color", Color(0.82, 0.88, 0.98, 1.0))


func _update_next_button_label() -> void:
	if _is_revealing:
		_next_btn.text = L10n.t("Hiện toàn bộ [Enter]")
	elif _current_index >= _lines.size() - 1:
		_next_btn.text = L10n.t("Tiếp tục [Enter]")
	else:
		_next_btn.text = L10n.t("Tiếp theo [Enter]")


func _on_next_pressed() -> void:
	if not visible or _lines.is_empty():
		return
	AudioManager.play_ui("ui_click")
	if _is_revealing:
		_text_label.visible_characters = -1
		_is_revealing = false
		_update_next_button_label()
		return

	_current_index += 1
	if _current_index >= _lines.size():
		_finish_dialogue(false)
	else:
		_show_current_line()


func _on_skip_pressed() -> void:
	if not visible or _lines.is_empty():
		return
	AudioManager.play_ui("ui_click")
	_finish_dialogue(true)


func _finish_dialogue(was_skipped: bool) -> void:
	if not visible and _lines.is_empty():
		return
	var finished_id: String = _dialogue_id
	visible = false
	_lines.clear()
	_dialogue_id = ""
	_is_revealing = false
	if get_tree() != null:
		get_tree().paused = _was_paused_before
	dialogue_finished.emit(finished_id, was_skipped)


func cancel() -> void:
	visible = false
	_lines.clear()
	_dialogue_id = ""
	_is_revealing = false


func _on_hover() -> void:
	AudioManager.play_ui("ui_hover")
