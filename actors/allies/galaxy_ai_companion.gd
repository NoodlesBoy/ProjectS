class_name GalaxyAiCompanion
extends Node2D

## Galaxy AI Companion — Holographic tactical AI helper active from S24–S27.

const DRONE_SHEET_PATH: String = "res://assets/sprites/galaxy_ai_drone_sheet.png"

var target_sam: Node2D = null
var _hover_phase: float = 0.0
var _pulse_timer: float = 0.0
var _pulse_color: Color = Color(0.28, 0.94, 1.0, 1.0)
var _has_sprite: bool = false

@onready var sprite: Sprite2D = $Sprite2D
@onready var fallback_visual: Node2D = $FallbackVisual


func _ready() -> void:
	z_index = 3
	_setup_visuals()


func setup(p_sam: Node2D) -> void:
	target_sam = p_sam


func pulse_comms(accent_color: Color = Color(0.28, 0.94, 1.0, 1.0)) -> void:
	_pulse_color = accent_color
	_pulse_timer = 0.55
	queue_redraw()


func _setup_visuals() -> void:
	if sprite != null and ResourceLoader.exists(DRONE_SHEET_PATH):
		var tex := load(DRONE_SHEET_PATH) as Texture2D
		if tex != null:
			sprite.texture = tex
			var hframes_est: int = clampi(roundi(float(tex.get_width()) / maxf(1.0, float(tex.get_height()))), 1, 8)
			sprite.hframes = hframes_est
			sprite.vframes = 1
			var fh: float = maxf(16.0, float(tex.get_height()))
			var sf: float = 48.0 / fh
			sprite.scale = Vector2(sf, sf)
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if fh >= 64.0 else CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.visible = true
			if fallback_visual != null:
				fallback_visual.visible = false
			_has_sprite = true
			return
	_has_sprite = false
	if sprite != null:
		sprite.visible = false
	if fallback_visual != null:
		fallback_visual.visible = true


func _process(delta: float) -> void:
	_hover_phase += delta * 3.2
	if target_sam != null and is_instance_valid(target_sam):
		var target_pos: Vector2 = target_sam.global_position + Vector2(46.0, -44.0 + sin(_hover_phase) * 5.0)
		global_position = global_position.lerp(target_pos, minf(1.0, delta * 5.2))
	if _has_sprite and sprite != null and sprite.hframes > 1:
		sprite.frame = int(_hover_phase * 2.5) % sprite.hframes
	if _pulse_timer > 0.0:
		_pulse_timer = maxf(0.0, _pulse_timer - delta)
		queue_redraw()


func _draw() -> void:
	if _pulse_timer > 0.0:
		var t: float = 1.0 - (_pulse_timer / 0.55)
		draw_arc(Vector2.ZERO, lerpf(16.0, 56.0, t), 0.0, TAU, 24, Color(_pulse_color.r, _pulse_color.g, _pulse_color.b, (1.0 - t) * 0.85), 2.5)
