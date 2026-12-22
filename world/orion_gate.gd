class_name OrionGate
extends Node2D

## S26 Glowing Orion Constellation Finale Portal leading to S27 LIVEEVENT UNPACKED.

signal entered()

const SPRITE_PATH: String = "res://assets/sprites/orion_gate.png"

@onready var sprite: Sprite2D = $Sprite2D
@onready var fallback_visual: Node2D = $FallbackVisual
@onready var enter_trigger: Area2D = $EnterTrigger

var is_open: bool = false
var _triggered: bool = false
var _pulse_time: float = 0.0
var _has_sprite: bool = false


func _ready() -> void:
	if enter_trigger != null and not enter_trigger.body_entered.is_connected(_on_enter_trigger_body_entered):
		enter_trigger.body_entered.connect(_on_enter_trigger_body_entered)
	if sprite != null and ResourceLoader.exists(SPRITE_PATH):
		var tex := load(SPRITE_PATH) as Texture2D
		if tex != null:
			sprite.texture = tex
			var sf: float = 160.0 / maxf(16.0, float(tex.get_height()))
			sprite.scale = Vector2(sf, sf)
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if tex.get_height() >= 64 else CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.visible = true
			if fallback_visual != null:
				fallback_visual.visible = false
			_has_sprite = true
	if not _has_sprite:
		if sprite != null:
			sprite.visible = false
		if fallback_visual != null:
			fallback_visual.visible = true
	lock_gate()


func lock_gate() -> void:
	is_open = false
	_triggered = false
	if enter_trigger != null:
		if Engine.is_in_physics_frame():
			enter_trigger.set_deferred("monitoring", false)
			enter_trigger.set_deferred("monitorable", false)
		else:
			enter_trigger.monitoring = false
			enter_trigger.monitorable = false
	queue_redraw()


func unlock_gate() -> void:
	is_open = true
	if enter_trigger != null:
		if Engine.is_in_physics_frame():
			enter_trigger.set_deferred("monitoring", true)
			enter_trigger.set_deferred("monitorable", true)
		else:
			enter_trigger.monitoring = true
			enter_trigger.monitorable = true
	queue_redraw()


func _process(delta: float) -> void:
	_pulse_time += delta * 2.5
	queue_redraw()


func _draw() -> void:
	# Orion constellation star pattern
	var stars: Array[Vector2] = [
		Vector2(-34, -44), Vector2(30, -40),
		Vector2(-14, -4), Vector2(0, -8), Vector2(14, -12),
		Vector2(-26, 36), Vector2(34, 32)
	]
	var col: Color = Color(0.36, 0.94, 1.0, 0.92) if is_open else Color(0.55, 0.58, 0.72, 0.45)
	if is_open:
		var pulse: float = 0.5 + 0.5 * sin(_pulse_time)
		draw_circle(Vector2.ZERO, 66.0 + pulse * 8.0, Color(0.24, 0.72, 1.0, 0.22))
		draw_arc(Vector2.ZERO, 66.0 + pulse * 8.0, 0.0, TAU, 36, Color(1.0, 0.86, 0.42, 0.85), 3.0, true)
	for i: int in range(stars.size() - 1):
		draw_line(stars[i], stars[i + 1], Color(col.r, col.g, col.b, 0.45), 1.5, true)
	for st: Vector2 in stars:
		draw_circle(st, 3.5 if is_open else 2.2, col)


func _on_enter_trigger_body_entered(body: Node2D) -> void:
	if not is_open or _triggered or body == null:
		return
	if body.is_in_group("player"):
		_triggered = true
		var audio_node: Node = get_node_or_null("/root/AudioManager")
		if audio_node != null and audio_node.has_method("play_sfx"):
			audio_node.call("play_sfx", "level_up")
		entered.emit()
