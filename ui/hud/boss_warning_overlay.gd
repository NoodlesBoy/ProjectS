class_name BossWarningOverlay
extends CanvasLayer

## Mega Man X-style flashing red WARNING alert overlay shown when a Boss enters.

const TOTAL_DURATION_SEC: float = 2.6

@onready var _draw_control: Control = $DrawControl

var _active: bool = false
var _elapsed: float = 0.0
var _boss_name: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	visible = false
	set_process(false)
	if _draw_control != null and not _draw_control.draw.is_connected(_on_draw_control):
		_draw_control.draw.connect(_on_draw_control)


func trigger_warning(boss_name: String = "") -> void:
	_boss_name = boss_name
	_elapsed = 0.0
	_active = true
	visible = true
	set_process(true)
	if _draw_control != null:
		_draw_control.queue_redraw()


func _process(delta: float) -> void:
	if not _active:
		set_process(false)
		return
	_elapsed += delta
	if _elapsed >= TOTAL_DURATION_SEC:
		_active = false
		visible = false
		set_process(false)
		return
	if _draw_control != null:
		_draw_control.queue_redraw()


func _on_draw_control() -> void:
	if not _active or _draw_control == null:
		return
	var sz: Vector2 = _draw_control.size
	if sz.x <= 1.0 or sz.y <= 1.0:
		sz = Vector2(540.0, 960.0)

	# Strobe flash ~5 Hz
	var pulse: float = 0.5 + 0.5 * sin(_elapsed * TAU * 3.8)
	var fade_out: float = clampf((TOTAL_DURATION_SEC - _elapsed) / 0.35, 0.0, 1.0)
	var fade_in: float = clampf(_elapsed / 0.12, 0.0, 1.0)
	var env: float = fade_in * fade_out

	# Red screen edge flash + dark pixel-arcade tactical band across center
	var tint_alpha: float = (0.08 + 0.20 * pulse) * env
	_draw_control.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.902, 0.12, 0.24, tint_alpha), true)

	# Pixel border frame
	var border_a: float = (0.45 + 0.50 * pulse) * env
	_draw_control.draw_rect(Rect2(Vector2(4.0, 4.0), sz - Vector2(8.0, 8.0)), Color(0.902, 0.224, 0.388, border_a), false, 8.0)

	# Center warning banner
	var band_h: float = 116.0
	var band_y: float = sz.y * 0.34 - band_h * 0.5
	_draw_control.draw_rect(Rect2(Vector2(0.0, band_y), Vector2(sz.x, band_h)), Color(0.031, 0.027, 0.078, 0.92 * env), true)

	# Pixel hazard stripes (alternating arcade yellow/crimson & ink black) top & bottom
	var stripe_h: float = 8.0
	var stripe_w: float = 18.0
	var scroll_off: float = fmod(_elapsed * 72.0, stripe_w * 2.0)
	var hazard_hi := Color(1.0, 0.882, 0.302, (0.72 + 0.28 * pulse) * env)
	var hazard_lo := Color(0.902, 0.224, 0.388, (0.72 + 0.28 * pulse) * env)
	var x_pos: float = -stripe_w * 2.0 + scroll_off
	var idx: int = 0
	while x_pos < sz.x + stripe_w:
		var col: Color = hazard_hi if (idx % 2 == 0) else hazard_lo
		_draw_control.draw_rect(Rect2(Vector2(x_pos, band_y), Vector2(stripe_w * 0.65, stripe_h)), col, true)
		_draw_control.draw_rect(Rect2(Vector2(x_pos + stripe_w * 0.5, band_y + band_h - stripe_h), Vector2(stripe_w * 0.65, stripe_h)), col, true)
		x_pos += stripe_w
		idx += 1

	var font: Font = UiTypography.FONT_HEAD
	if font != null:
		var shadow_col := Color(0.031, 0.027, 0.078, 0.95 * env)
		var warn_col := Color(0.96, 0.24, 0.36, (0.65 + 0.35 * pulse) * env)
		var warn_text: String = "⚠  WARNING  ⚠"
		_draw_control.draw_string(font, Vector2(2.0, band_y + 54.0), warn_text, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 32, shadow_col)
		_draw_control.draw_string(font, Vector2(0.0, band_y + 52.0), warn_text, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 32, warn_col)
		var raw_sub: String = _boss_name if not _boss_name.is_empty() else "BOSS ĐANG XUẤT HIỆN!"
		var sub_text: String = L10n.t(raw_sub) if has_node("/root/L10n") else raw_sub
		var sub_col := Color(1.0, 0.882, 0.302, 0.98 * env)
		_draw_control.draw_string(font, Vector2(2.0, band_y + 90.0), sub_text, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 18, shadow_col)
		_draw_control.draw_string(font, Vector2(0.0, band_y + 88.0), sub_text, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 18, sub_col)
