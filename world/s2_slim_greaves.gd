class_name S2SlimGreaves
extends Area2D

## S2 Permanent Upgrade Interactable: Giáp chân (Thiết kế mỏng).
## Collision layer 7 (64), mask 2 (2: Player).
## High-contrast pulsing beacon readable in both monochrome and full color.

signal collected()

const SPRITE_PATH: String = "res://assets/sprites/item_galaxy_s2.png"
const STANDARD_PICKUP_SIZE_PX: float = 67.2 # Match Galaxy S1 world size standard

var _collected: bool = false
var _pulse_time: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var fallback_visual: Node2D = $FallbackVisual


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if ResourceLoader.exists(SPRITE_PATH):
		var tex := load(SPRITE_PATH) as Texture2D
		if tex != null:
			sprite.texture = tex
			var max_dim: float = maxf(float(tex.get_width()), float(tex.get_height()))
			var s: float = STANDARD_PICKUP_SIZE_PX / maxf(1.0, max_dim)
			sprite.scale = Vector2(s, s)
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if max_dim >= 64.0 else CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.visible = true
			fallback_visual.visible = false
			return
	sprite.visible = false
	fallback_visual.visible = true


func _process(delta: float) -> void:
	if _collected:
		return
	_pulse_time += delta
	queue_redraw()


func _physics_process(_delta: float) -> void:
	if _collected:
		return
	for body: Node2D in get_overlapping_bodies():
		if body != null and body.is_in_group("player"):
			_collect_now()
			return


func _draw() -> void:
	if _collected:
		return
	var phase1: float = fmod(_pulse_time * 0.9, 1.0)
	var phase2: float = fmod(_pulse_time * 0.9 + 0.5, 1.0)
	var r1: float = lerpf(16.0, 58.0, phase1)
	var r2: float = lerpf(16.0, 58.0, phase2)
	draw_arc(Vector2.ZERO, r1, 0.0, TAU, 32, Color(0.35, 0.95, 0.85, (1.0 - phase1) * 0.85), 2.5)
	draw_arc(Vector2.ZERO, r2, 0.0, TAU, 32, Color(1.0, 0.92, 0.55, (1.0 - phase2) * 0.72), 2.0)
	draw_circle(Vector2.ZERO, 22.0 + sin(_pulse_time * 4.0) * 3.0, Color(0.28, 0.92, 0.85, 0.18))


func _on_body_entered(body: Node2D) -> void:
	if _collected or body == null:
		return
	if body.is_in_group("player"):
		_collect_now()


func _collect_now() -> void:
	if _collected:
		return
	_collected = true
	var audio_node: Node = get_node_or_null("/root/AudioManager")
	if audio_node != null and audio_node.has_method("play_sfx"):
		audio_node.call("play_sfx", "permanent_unlock")
	collected.emit()
	queue_free()
