extends CanvasLayer

## Animated item-pickup & Pokemon-style evolution showcase:
## 1. Item rises to screen center while turning into a pure glowing white silhouette (hit_flash shader).
## 2. If evolved_tex is provided (e.g. Galaxy S1 -> Antenna, Galaxy S2 -> Greaves),
##    plays a 4.05s (3x extended) Pokemon-style white-silhouette evolution alternating
##    between phone and evolved gear with concentric stepped aura rings & accelerating pulse SFX.
## 3. On the final beat, plays fanfare and slowly reveals the evolved item from white silhouette
##    into full color (0.75s), then opens the notification panel.

signal finished()

const HIT_FLASH_SHADER_PATH: String = "res://shaders/hit_flash.gdshader"
const RISE_DURATION_SEC: float = 0.95
const EVOLVE_DURATION_SEC: float = 4.05
const REVEAL_DURATION_SEC: float = 0.75

@onready var _dim_backdrop: ColorRect = $Root/DimBackdrop
@onready var _anchor: Control = $Root/FloatingItemAnchor
@onready var _icon_rect: TextureRect = $Root/FloatingItemAnchor/ItemIconRect
@onready var _info_panel: PanelContainer = $Root/InfoPanel
@onready var _badge_label: Label = $Root/InfoPanel/InfoVBox/BadgeLabel
@onready var _title_label: Label = $Root/InfoPanel/InfoVBox/TitleLabel
@onready var _desc_label: Label = $Root/InfoPanel/InfoVBox/DescLabel
@onready var _continue_btn: Button = $Root/InfoPanel/InfoVBox/ContinueButton

var _active: bool = false
var _arrived: bool = false
var _evolving: bool = false
var _evolve_elapsed: float = 0.0
var _evolve_swap_timer: float = 0.0
var _evolve_showing_target: bool = false
var _base_tex: Texture2D = null
var _evolved_tex: Texture2D = null
var _accent_color: Color = Color(0.32, 0.88, 1.0, 1.0)
var _glow_time: float = 0.0
var _pulse_boost: float = 0.0
var _tween: Tween = null
var _reveal_tween: Tween = null
var _glow_drawer: Control = null
var _white_mat: ShaderMaterial = null
var _subtitle_label: Label = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	if _continue_btn != null:
		_continue_btn.pressed.connect(_on_continue_pressed)
		_continue_btn.mouse_entered.connect(_on_hover)
	_setup_glow_drawer()
	_setup_white_shader()
	if has_node("/root/CampaignProgress"):
		get_node("/root/CampaignProgress").call("apply_font_scale_to_tree", self)


func _setup_white_shader() -> void:
	if _white_mat != null:
		return
	if ResourceLoader.exists(HIT_FLASH_SHADER_PATH):
		var sh := load(HIT_FLASH_SHADER_PATH) as Shader
		if sh != null:
			_white_mat = ShaderMaterial.new()
			_white_mat.shader = sh
			_white_mat.set_shader_parameter("flash_color", Color(1.0, 1.0, 1.0, 1.0))
			_white_mat.set_shader_parameter("flash_amount", 0.0)


func _set_white_amount(v: float) -> void:
	if _white_mat != null:
		_white_mat.set_shader_parameter("flash_amount", clampf(v, 0.0, 1.0))


func _setup_glow_drawer() -> void:
	if _anchor == null:
		return
	_glow_drawer = Control.new()
	_glow_drawer.name = "GlowAura"
	_glow_drawer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow_drawer.draw.connect(_on_glow_draw)
	_anchor.add_child(_glow_drawer)
	_anchor.move_child(_glow_drawer, 0)


func _ensure_nodes() -> void:
	if _dim_backdrop == null:
		_dim_backdrop = get_node_or_null("Root/DimBackdrop") as ColorRect
	if _anchor == null:
		_anchor = get_node_or_null("Root/FloatingItemAnchor") as Control
	if _icon_rect == null:
		_icon_rect = get_node_or_null("Root/FloatingItemAnchor/ItemIconRect") as TextureRect
	if _info_panel == null:
		_info_panel = get_node_or_null("Root/InfoPanel") as PanelContainer
	if _badge_label == null:
		_badge_label = get_node_or_null("Root/InfoPanel/InfoVBox/BadgeLabel") as Label
	if _title_label == null:
		_title_label = get_node_or_null("Root/InfoPanel/InfoVBox/TitleLabel") as Label
	if _desc_label == null:
		_desc_label = get_node_or_null("Root/InfoPanel/InfoVBox/DescLabel") as Label
	if _continue_btn == null:
		_continue_btn = get_node_or_null("Root/InfoPanel/InfoVBox/ContinueButton") as Button
	_ensure_subtitle_label()
	_setup_white_shader()


func _ensure_subtitle_label() -> void:
	if _subtitle_label != null or _title_label == null or _title_label.get_parent() == null:
		return
	var info_vbox: Node = _title_label.get_parent()
	var sub := Label.new()
	sub.name = "SubtitleLabel"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_color_override("font_color", Color(1.0, 0.882, 0.302, 1.0))
	sub.add_theme_color_override("font_outline_color", UiTypography.DEFAULT_OUTLINE_COLOR)
	sub.add_theme_color_override("font_shadow_color", UiTypography.DEFAULT_OUTLINE_COLOR)
	sub.add_theme_constant_override("outline_size", 3)
	sub.add_theme_constant_override("shadow_offset_x", 2)
	sub.add_theme_constant_override("shadow_offset_y", 2)
	sub.add_theme_constant_override("shadow_outline_size", 0)
	sub.add_theme_font_override("font", UiTypography.FONT_SUBHEAD)
	sub.add_theme_font_size_override("font_size", 15)
	sub.visible = false
	info_vbox.add_child(sub)
	info_vbox.move_child(sub, _title_label.get_index() + 1)
	_subtitle_label = sub


func show_item(
	icon_tex: Texture2D,
	start_screen_pos: Vector2,
	badge_text: String,
	item_title: String,
	item_desc: String,
	accent_color: Color = Color(0.32, 0.88, 1.0, 1.0),
	evolved_tex: Texture2D = null,
	subtitle_text: String = ""
) -> void:
	_ensure_nodes()
	if _icon_rect == null or _anchor == null:
		finished.emit()
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if _reveal_tween != null and _reveal_tween.is_valid():
		_reveal_tween.kill()

	_active = true
	_arrived = false
	_evolving = false
	_evolve_elapsed = 0.0
	_evolve_swap_timer = 0.0
	_evolve_showing_target = false
	_base_tex = icon_tex
	_evolved_tex = evolved_tex
	_glow_time = 0.0
	_pulse_boost = 0.0
	_accent_color = accent_color

	_icon_rect.texture = _base_tex
	_icon_rect.modulate = Color.WHITE
	if _white_mat != null:
		_icon_rect.material = _white_mat
		_set_white_amount(0.0)
	var tr_badge: String = L10n.t(badge_text) if has_node("/root/L10n") else badge_text
	var tr_title: String = L10n.t(item_title) if has_node("/root/L10n") else item_title
	var tr_sub: String = L10n.t(subtitle_text) if has_node("/root/L10n") else subtitle_text
	var tr_desc: String = L10n.t(item_desc) if has_node("/root/L10n") else item_desc
	_badge_label.text = tr_badge
	_badge_label.visible = not tr_badge.is_empty()
	_badge_label.add_theme_color_override("font_color", accent_color)
	_title_label.text = tr_title
	if _subtitle_label != null:
		_subtitle_label.text = tr_sub
		_subtitle_label.visible = not tr_sub.is_empty()
	_desc_label.text = tr_desc

	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	if vp_size.x < 10.0 or vp_size.y < 10.0:
		vp_size = Vector2(540.0, 960.0)
	var target_pos: Vector2 = Vector2(vp_size.x * 0.5, vp_size.y * 0.35)
	var clamped_start: Vector2 = Vector2(
		clampf(start_screen_pos.x, 48.0, vp_size.x - 48.0),
		clampf(start_screen_pos.y, 48.0, vp_size.y - 48.0)
	)

	_anchor.position = clamped_start
	_icon_rect.scale = Vector2(0.65, 0.65)
	_dim_backdrop.modulate.a = 0.0
	_info_panel.visible = false
	_info_panel.modulate.a = 0.0
	visible = true

	_play_sfx_safe("item_acquire_rise", 0.0)

	var has_evo: bool = (_evolved_tex != null and _evolved_tex != _base_tex)
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.set_parallel(true)
	_tween.tween_property(_dim_backdrop, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_anchor, "position", target_pos, RISE_DURATION_SEC).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_icon_rect, "scale", Vector2(1.75, 1.75), RISE_DURATION_SEC).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if has_evo and _white_mat != null:
		# Smoothly turn into pure glowing white silhouette as it rises
		_tween.tween_method(_set_white_amount, 0.0, 1.0, RISE_DURATION_SEC * 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.set_parallel(false)
	_tween.tween_callback(_on_item_reached_center)


func _on_item_reached_center() -> void:
	if not visible or not _active:
		return
	if _evolved_tex != null and _evolved_tex != _base_tex:
		_evolving = true
		_evolve_elapsed = 0.0
		_evolve_swap_timer = 0.0
		_evolve_showing_target = false
		_set_white_amount(1.0)
		_play_sfx_safe("item_evolve_pulse", 0.0)
	else:
		_finish_evolution_and_reveal()


func _finish_evolution_and_reveal() -> void:
	if not visible or not _active:
		return
	var was_evolving: bool = _evolving
	_evolving = false
	_arrived = true
	_pulse_boost = 1.4
	if _evolved_tex != null:
		_icon_rect.texture = _evolved_tex
	_icon_rect.modulate = Color.WHITE
	_icon_rect.scale = Vector2(1.85, 1.85)
	_play_sfx_safe("item_acquire_fanfare", 0.0)

	if _reveal_tween != null and _reveal_tween.is_valid():
		_reveal_tween.kill()
	_reveal_tween = create_tween()
	_reveal_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)

	if was_evolving and _white_mat != null:
		# Final beat: slowly fade from pure white silhouette into full color!
		_set_white_amount(1.0)
		_reveal_tween.tween_method(_set_white_amount, 1.0, 0.0, REVEAL_DURATION_SEC).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_set_white_amount(0.0)

	_info_panel.visible = true
	_info_panel.modulate.a = 0.0
	_reveal_tween.tween_property(_info_panel, "modulate:a", 1.0, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _continue_btn != null:
		_continue_btn.grab_focus()


func _process(delta: float) -> void:
	if not visible or not _active:
		return
	_glow_time += delta
	if _pulse_boost > 0.0:
		_pulse_boost = maxf(0.0, _pulse_boost - delta * 1.6)

	if _evolving:
		_evolve_elapsed += delta
		var prog: float = clampf(_evolve_elapsed / EVOLVE_DURATION_SEC, 0.0, 1.0)
		# Starts slow (0.36s per swap), accelerates steadily to rapid finale (0.06s per swap)
		var swap_interval: float = lerpf(0.36, 0.06, prog * prog)
		_evolve_swap_timer += delta
		if _evolve_swap_timer >= swap_interval:
			_evolve_swap_timer -= swap_interval
			_evolve_showing_target = not _evolve_showing_target
			_icon_rect.texture = _evolved_tex if _evolve_showing_target else _base_tex
		# Pure white silhouette throughout evolution (matching Pokemon evolution style)
		_set_white_amount(1.0)
		var pulse_s: float = 1.72 + sin(prog * TAU * 8.0) * (0.10 + 0.10 * prog)
		_icon_rect.scale = Vector2(pulse_s, pulse_s)
		if _evolve_elapsed >= EVOLVE_DURATION_SEC:
			_finish_evolution_and_reveal()
	elif _arrived:
		_icon_rect.position.y = -44.0 + sin(_glow_time * 3.2) * 5.0

	if _glow_drawer != null:
		_glow_drawer.queue_redraw()


func _is_reduce_flash() -> bool:
	var cp: Node = get_node_or_null("/root/CampaignProgress")
	if cp != null and cp.get("settings") is Dictionary:
		return bool((cp.get("settings") as Dictionary).get("reduce_flash", false))
	return false


func _on_glow_draw() -> void:
	if _glow_drawer == null:
		return
	var reduce_flash: bool = _is_reduce_flash()
	var alpha_mult: float = 0.45 if reduce_flash else 1.0
	var prog: float = clampf(_evolve_elapsed / EVOLVE_DURATION_SEC, 0.0, 1.0) if _evolving else 0.0

	# Pokemon-style concentric stepped polygonal glow rings behind white silhouette
	var base_r: float = (66.0 if _arrived else 46.0) + prog * 36.0 + sin(_glow_time * 4.5) * 6.0 + _pulse_boost * 42.0
	var band_count: int = 5
	for b: int in range(band_count, 0, -1):
		var frac: float = float(b) / float(band_count)
		var r: float = base_r * (0.55 + frac * 1.45)
		var pulse_alpha: float = (0.08 + (1.0 - frac) * 0.22) * alpha_mult
		if _evolving:
			var wave_mod: float = 0.65 + 0.35 * sin(_glow_time * 6.0 - float(b) * 0.9)
			pulse_alpha *= wave_mod
		var col := Color(
			lerpf(_accent_color.r, 0.85, 1.0 - frac),
			lerpf(_accent_color.g, 0.95, 1.0 - frac),
			lerpf(_accent_color.b, 1.0, 1.0 - frac),
			pulse_alpha
		)
		_draw_star_band(_glow_drawer, r, 8, _glow_time * (0.6 if _evolving else 0.25) * (1.0 if b % 2 == 0 else -1.0), col)

	# Bright inner white-cyan core behind the item
	_glow_drawer.draw_circle(Vector2.ZERO, base_r * 0.68, Color(1.0, 1.0, 1.0, (0.42 if _evolving else 0.28) * alpha_mult))
	_glow_drawer.draw_arc(Vector2.ZERO, base_r * 1.15, 0.0, TAU, 36, Color(1.0, 0.96, 0.78, 0.65 * alpha_mult), 2.5, true)


func _draw_star_band(ctrl: Control, radius: float, points: int, rot: float, col: Color) -> void:
	var poly := PackedVector2Array()
	var total_pts: int = points * 2
	for i: int in range(total_pts):
		var ang: float = rot + TAU * float(i) / float(total_pts)
		var rr: float = radius if (i % 2 == 0) else radius * 0.82
		poly.append(Vector2(cos(ang) * rr, sin(ang) * rr))
	ctrl.draw_colored_polygon(poly, col)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _active:
		return
	if event.is_action_pressed("confirm"):
		get_viewport().set_input_as_handled()
		dismiss()


func _on_continue_pressed() -> void:
	dismiss()


func dismiss() -> void:
	if not _active:
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if _reveal_tween != null and _reveal_tween.is_valid():
		_reveal_tween.kill()
	_active = false
	_evolving = false
	_arrived = false
	_set_white_amount(0.0)
	visible = false
	_play_ui_safe("ui_click")
	finished.emit()


func cancel() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	if _reveal_tween != null and _reveal_tween.is_valid():
		_reveal_tween.kill()
	_reveal_tween = null
	_active = false
	_evolving = false
	_arrived = false
	_evolve_elapsed = 0.0
	_evolve_swap_timer = 0.0
	_evolve_showing_target = false
	_base_tex = null
	_evolved_tex = null
	_set_white_amount(0.0)
	if _info_panel != null:
		_info_panel.visible = false
		_info_panel.modulate.a = 0.0
	if _dim_backdrop != null:
		_dim_backdrop.modulate.a = 0.0
	if _continue_btn != null and _continue_btn.has_focus():
		_continue_btn.release_focus()
	visible = false


func is_active() -> bool:
	return _active and visible


func is_evolving() -> bool:
	return _active and _evolving


func _on_hover() -> void:
	_play_ui_safe("ui_hover")


func _play_sfx_safe(sfx_name: String, pitch_var: float = 0.0) -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", sfx_name, pitch_var)


func _play_ui_safe(sfx_name: String) -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_ui"):
		am.call("play_ui", sfx_name)
