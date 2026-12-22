class_name EliteChest
extends Node2D

## Cyberpunk Treasure Chest dropped by defeated Elite enemies.
## Pulses with a golden-cyan beacon; triggers the ChestOpenModal ceremony when Sam walks over it.

signal collected(world_pos: Vector2)

const SPRITE_PATH: String = "res://assets/sprites/elite_chest.png"
const COLLECT_RADIUS_PX: float = 34.0

var target_sam: Node2D = null
var _collected: bool = false
var _pulse_time: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D


func setup(spawn_pos: Vector2, p_target_sam: Node2D) -> void:
	global_position = spawn_pos
	target_sam = p_target_sam
	_collected = false
	_pulse_time = 0.0
	if sprite != null and ResourceLoader.exists(SPRITE_PATH):
		var tex := load(SPRITE_PATH) as Texture2D
		if tex != null:
			sprite.texture = tex
			var s: float = 54.0 / maxf(16.0, float(tex.get_width()))
			sprite.scale = Vector2(s, s)
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if tex.get_width() >= 64 else CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _collected:
		return
	_pulse_time += delta * 4.2
	if sprite != null:
		sprite.position.y = sin(_pulse_time) * 3.0
	queue_redraw()

	if target_sam != null and is_instance_valid(target_sam) and not bool(target_sam.get("is_dead")):
		if global_position.distance_squared_to(target_sam.global_position) <= COLLECT_RADIUS_PX * COLLECT_RADIUS_PX:
			_collected = true
			collected.emit(global_position)
			queue_free()


func _draw() -> void:
	if _collected:
		return
	var pulse: float = 0.5 + 0.5 * sin(_pulse_time * 1.2)
	var r_outer: float = lerpf(24.0, 32.0, pulse)
	draw_circle(Vector2.ZERO, r_outer, Color(1.0, 0.78, 0.16, 0.16 + 0.10 * pulse))
	draw_arc(Vector2.ZERO, r_outer, 0.0, TAU, 28, Color(1.0, 0.84, 0.24, 0.65 + 0.25 * pulse), 2.2)
	draw_arc(Vector2.ZERO, r_outer * 0.68, 0.0, TAU, 20, Color(0.0, 0.94, 1.0, 0.45 + 0.25 * pulse), 1.5)
