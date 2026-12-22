class_name GalaxySPickup
extends Area2D

## Generic S6-S27 Galaxy S Piece & Relic Pickup.
## Collision layer 7 (64), mask 2 (2: Player). Standardized to 67.2px world size.

signal collected()

const STANDARD_PICKUP_SIZE_PX: float = 67.2

@export var sprite_path: String = "res://assets/sprites/item_galaxy_s6.png"
@export var glow_color: Color = Color(0.35, 0.95, 1.0, 1.0)
@export var sfx_name: String = "permanent_unlock"

var _collected: bool = false
var _pulse_time: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var fallback_visual: Node2D = $FallbackVisual


func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	_apply_visual()


func setup(p_sprite_path: String, p_glow_color: Color = Color(0.35, 0.95, 1.0, 1.0), p_sfx: String = "permanent_unlock") -> void:
	sprite_path = p_sprite_path
	glow_color = p_glow_color
	sfx_name = p_sfx
	_collected = false
	_apply_visual()


func _apply_visual() -> void:
	if sprite == null:
		return
	if not sprite_path.is_empty() and ResourceLoader.exists(sprite_path):
		var tex := load(sprite_path) as Texture2D
		if tex != null:
			sprite.texture = tex
			var max_dim: float = maxf(float(tex.get_width()), float(tex.get_height()))
			var s: float = STANDARD_PICKUP_SIZE_PX / maxf(1.0, max_dim)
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
	_pulse_time += delta
	queue_redraw()


func _draw() -> void:
	if _collected:
		return
	var phase1: float = fmod(_pulse_time * 0.95, 1.0)
	var phase2: float = fmod(_pulse_time * 0.95 + 0.5, 1.0)
	var r1: float = lerpf(16.0, 58.0, phase1)
	var r2: float = lerpf(16.0, 58.0, phase2)
	draw_arc(Vector2.ZERO, r1, 0.0, TAU, 32, Color(glow_color.r, glow_color.g, glow_color.b, (1.0 - phase1) * 0.85), 2.5)
	draw_arc(Vector2.ZERO, r2, 0.0, TAU, 32, Color(1.0, 0.86, 0.42, (1.0 - phase2) * 0.72), 2.0)
	draw_circle(Vector2.ZERO, 22.0 + sin(_pulse_time * 4.0) * 3.0, Color(glow_color.r, glow_color.g, glow_color.b, 0.18))


func _on_body_entered(body: Node2D) -> void:
	if _collected or body == null:
		return
	if body.is_in_group("player"):
		_collected = true
		var audio_node: Node = get_node_or_null("/root/AudioManager")
		if audio_node != null and audio_node.has_method("play_sfx") and not sfx_name.is_empty():
			audio_node.call("play_sfx", sfx_name)
		collected.emit()
		queue_free()
