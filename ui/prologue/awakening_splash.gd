extends CanvasLayer

signal finished()

const FRAME_PATHS: Array[String] = [
	"res://assets/sprites/s1_awakening_1.png",
	"res://assets/sprites/s1_awakening_2.png",
	"res://assets/sprites/s1_awakening_3.png",
]
const SPEAKER_TEXT: String = "Sam"
const OPENING_TEXT: String = "Đây là đâu ? Tôi là ai ?"
const FADE_IN_SEC: float = 0.85
const FRAME1_HOLD_SEC: float = 2.10
const CROSSFADE_SEC: float = 0.75
const FRAME2_HOLD_SEC: float = 2.15

@onready var _splash_image: TextureRect = %SplashImage
@onready var _splash_next: TextureRect = %SplashImageNext
@onready var _speaker_label: Label = %SpeakerLabel
@onready var _splash_text: Label = %SplashText
@onready var _continue_btn: Button = %ContinueButton

var _frames: Array[Texture2D] = []
var _is_active: bool = false
var _was_paused_before: bool = false
var _anim_tween: Tween = null
var _zoom_tween: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	visible = false
	_continue_btn.focus_mode = Control.FOCUS_NONE
	_continue_btn.pressed.connect(_on_continue_pressed)
	_continue_btn.mouse_entered.connect(_on_hover)
	_load_frames()
	if has_node("/root/CampaignProgress"):
		get_node("/root/CampaignProgress").call("apply_font_scale_to_tree", self)


func _load_frames() -> void:
	_frames.clear()
	for p: String in FRAME_PATHS:
		if ResourceLoader.exists(p):
			var tex := load(p) as Texture2D
			if tex != null:
				_frames.append(tex)


func _kill_tweens() -> void:
	if _anim_tween != null and _anim_tween.is_valid():
		_anim_tween.kill()
		_anim_tween = null
	if _zoom_tween != null and _zoom_tween.is_valid():
		_zoom_tween.kill()
		_zoom_tween = null


func _start_gentle_zoom(rect: TextureRect, from_scale: float, to_scale: float, dur: float) -> void:
	if rect == null:
		return
	if _zoom_tween != null and _zoom_tween.is_valid():
		_zoom_tween.kill()
	var sz: Vector2 = rect.size
	if sz.x <= 1.0 or sz.y <= 1.0:
		sz = Vector2(540.0, 960.0)
	rect.pivot_offset = sz * 0.5
	rect.scale = Vector2(from_scale, from_scale)
	_zoom_tween = create_tween()
	_zoom_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_zoom_tween.tween_property(rect, "scale", Vector2(to_scale, to_scale), dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func start_sequence() -> void:
	_kill_tweens()

	if not _is_active:
		_was_paused_before = get_tree().paused if get_tree() != null else false

	_is_active = true
	var has_l10n: bool = has_node("/root/L10n")
	_speaker_label.text = L10n.t(SPEAKER_TEXT) if has_l10n else SPEAKER_TEXT
	_splash_text.text = L10n.t(OPENING_TEXT) if has_l10n else OPENING_TEXT
	visible = true

	if get_tree() != null:
		get_tree().paused = true

	if _frames.is_empty():
		_load_frames()

	if _splash_next != null:
		_splash_next.visible = false
		_splash_next.texture = null
		_splash_next.modulate = Color(1.0, 1.0, 1.0, 0.0)
		_splash_next.scale = Vector2.ONE

	if not _frames.is_empty():
		_splash_image.texture = _frames[0]
		_splash_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_splash_image.modulate = Color(1.0, 1.0, 1.0, 0.0)
		_splash_image.visible = true
		_start_gentle_zoom(_splash_image, 1.0, 1.035, FADE_IN_SEC + FRAME1_HOLD_SEC)

		_anim_tween = create_tween()
		_anim_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_anim_tween.tween_property(_splash_image, "modulate:a", 1.0, FADE_IN_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if _frames.size() >= 2:
			_anim_tween.tween_interval(FRAME1_HOLD_SEC)
			_anim_tween.tween_callback(func() -> void:
				if not is_instance_valid(_splash_next) or _frames.size() < 2:
					return
				_splash_next.texture = _frames[1]
				_splash_next.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				_splash_next.modulate = Color(1.0, 1.0, 1.0, 0.0)
				_splash_next.scale = Vector2.ONE
				_splash_next.visible = true
			)
			_anim_tween.tween_property(_splash_next, "modulate:a", 1.0, CROSSFADE_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_anim_tween.tween_callback(func() -> void:
				if is_instance_valid(_splash_image) and _frames.size() >= 2:
					_splash_image.texture = _frames[1]
					_splash_image.modulate = Color(1.0, 1.0, 1.0, 1.0)
					_start_gentle_zoom(_splash_image, 1.0, 1.035, FRAME2_HOLD_SEC)
				if is_instance_valid(_splash_next):
					_splash_next.visible = false
					_splash_next.modulate.a = 0.0
			)
		if _frames.size() >= 3:
			_anim_tween.tween_interval(FRAME2_HOLD_SEC)
			_anim_tween.tween_callback(func() -> void:
				if not is_instance_valid(_splash_next) or _frames.size() < 3:
					return
				_splash_next.texture = _frames[2]
				_splash_next.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				_splash_next.modulate = Color(1.0, 1.0, 1.0, 0.0)
				_splash_next.scale = Vector2(1.025, 1.025)
				_splash_next.visible = true
			)
			_anim_tween.tween_property(_splash_next, "modulate:a", 1.0, CROSSFADE_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_anim_tween.tween_callback(func() -> void:
				if is_instance_valid(_splash_image) and _frames.size() >= 3:
					_splash_image.texture = _frames[2]
					_splash_image.modulate = Color(1.0, 1.0, 1.0, 1.0)
					_start_gentle_zoom(_splash_image, 1.025, 1.0, 1.8)
				if is_instance_valid(_splash_next):
					_splash_next.visible = false
					_splash_next.modulate.a = 0.0
			)
	else:
		_splash_image.visible = false

	var vp: Viewport = get_viewport()
	if vp != null:
		var focus_owner: Control = vp.gui_get_focus_owner()
		if focus_owner != null:
			focus_owner.release_focus()


func dismiss_for_test() -> void:
	_finish_sequence()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_active or not visible:
		return
	if event.is_action_pressed("confirm") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_on_continue_pressed()


func _on_continue_pressed() -> void:
	if not _is_active:
		return
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_ui"):
		am.call("play_ui", "ui_click")
	_finish_sequence()


func _finish_sequence() -> void:
	if not _is_active:
		return
	_is_active = false
	_kill_tweens()
	if _splash_next != null:
		_splash_next.visible = false
		_splash_next.modulate.a = 0.0
		_splash_next.scale = Vector2.ONE
	if _splash_image != null:
		_splash_image.scale = Vector2.ONE
	visible = false
	if get_tree() != null:
		get_tree().paused = _was_paused_before
	finished.emit()


func _on_hover() -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_ui"):
		am.call("play_ui", "ui_hover")
