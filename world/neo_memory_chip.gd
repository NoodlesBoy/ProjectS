class_name NeoMemoryChip
extends Area2D

## S25 Mid-Fight Drop: Neo's Memory Chip (Chip Ký Ức của Neo).
## Halts S25 dual-boss battle cleanly when collected by Sam.

signal collected()

const SPRITE_PATH: String = "res://assets/sprites/neo_memory_chip.png"
const FALLBACK_SPRITE_PATH: String = "res://assets/sprites/item_s_pen_relic.png"

var _collected: bool = false
var _pulse_time: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var fallback_visual: Node2D = $FallbackVisual


func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	_apply_visual()


func _apply_visual() -> void:
	if sprite == null:
		return
	var path: String = SPRITE_PATH if ResourceLoader.exists(SPRITE_PATH) else (FALLBACK_SPRITE_PATH if ResourceLoader.exists(FALLBACK_SPRITE_PATH) else "")
	if not path.is_empty():
		var tex := load(path) as Texture2D
		if tex != null:
			sprite.texture = tex
			var max_dim: float = maxf(float(tex.get_width()), float(tex.get_height()))
			var s: float = 58.0 / maxf(1.0, max_dim)
			sprite.scale = Vector2(s, s)
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if max_dim >= 64.0 else CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.visible = true
			if fallback_visual != null:
				fallback_visual.visible = false
			return
	sprite.visible = false
	if fallback_visual != null:
		fallback_visual.visible = true


func _process(delta: float) -> void:
	if _collected:
		return
	_pulse_time += delta * 3.4
	queue_redraw()


func _draw() -> void:
	if _collected:
		return
	var p: float = 0.5 + 0.5 * sin(_pulse_time)
	draw_circle(Vector2.ZERO, 24.0 + p * 6.0, Color(0.28, 0.94, 1.0, 0.22))
	draw_arc(Vector2.ZERO, 26.0 + p * 6.0, 0.0, TAU, 28, Color(0.32, 0.96, 1.0, 0.92), 2.8, true)
	draw_arc(Vector2.ZERO, 16.0, 0.0, TAU, 20, Color(1.0, 0.86, 0.34, 0.85), 2.0, true)


func _on_body_entered(body: Node2D) -> void:
	if _collected or body == null:
		return
	if body.is_in_group("player"):
		_collected = true
		var audio_node: Node = get_node_or_null("/root/AudioManager")
		if audio_node != null and audio_node.has_method("play_sfx"):
			audio_node.call("play_sfx", "chip_restore")
		collected.emit()
		queue_free()
