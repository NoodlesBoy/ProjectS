class_name S1ReturnPortal
extends Area2D

## S22 Marina Rooftop Portal back to S1 R&D Center for LV3 Armor Return Ceremony.

signal entered()

const SPRITE_PATH: String = "res://assets/sprites/s1_return_portal.png"

var _triggered: bool = false
var _pulse_time: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var fallback_visual: Node2D = $FallbackVisual


func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if sprite != null and ResourceLoader.exists(SPRITE_PATH):
		var tex := load(SPRITE_PATH) as Texture2D
		if tex != null:
			sprite.texture = tex
			var sf: float = 128.0 / maxf(16.0, float(tex.get_height()))
			sprite.scale = Vector2(sf, sf)
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if tex.get_height() >= 64 else CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.visible = true
			if fallback_visual != null:
				fallback_visual.visible = false
			return
	if sprite != null:
		sprite.visible = false
	if fallback_visual != null:
		fallback_visual.visible = true


func _process(delta: float) -> void:
	_pulse_time += delta * 2.8
	queue_redraw()


func _draw() -> void:
	var p1: float = 0.5 + 0.5 * sin(_pulse_time)
	draw_circle(Vector2.ZERO, 46.0 + p1 * 6.0, Color(0.24, 0.88, 1.0, 0.20))
	draw_arc(Vector2.ZERO, 48.0 + p1 * 6.0, 0.0, TAU, 36, Color(0.32, 0.96, 1.0, 0.92), 3.5, true)
	draw_arc(Vector2.ZERO, 32.0, 0.0, TAU, 28, Color(1.0, 0.84, 0.34, 0.85), 2.5, true)


func _on_body_entered(body: Node2D) -> void:
	if _triggered or body == null:
		return
	if body.is_in_group("player"):
		_triggered = true
		var audio_node: Node = get_node_or_null("/root/AudioManager")
		if audio_node != null and audio_node.has_method("play_sfx"):
			audio_node.call("play_sfx", "level_up")
		entered.emit()
