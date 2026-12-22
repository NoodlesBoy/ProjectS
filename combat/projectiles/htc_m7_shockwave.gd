class_name HtcM7Shockwave
extends Node2D

## Expanding orange BoomSound shockwave ring spawned by Boss HTC M7's Leap Slam.

@export var start_radius: float = 34.0
@export var max_radius: float = 225.0
@export var duration_sec: float = 0.65
@export var ring_thickness: float = 24.0
@export var damage: float = 20.0

var target_sam: Node2D = null
var _elapsed: float = 0.0
var _current_radius: float = 34.0
var _hit_dealt: bool = false


func _ready() -> void:
	add_to_group("combat_hazards")
	_current_radius = start_radius
	queue_redraw()


func setup(p_origin: Vector2, p_target: Node2D, p_damage: float = 20.0, p_max_radius: float = 225.0) -> void:
	global_position = p_origin
	target_sam = p_target
	damage = p_damage
	max_radius = p_max_radius
	_elapsed = 0.0
	_current_radius = start_radius
	_hit_dealt = false
	queue_redraw()


func _physics_process(delta: float) -> void:
	_elapsed += delta
	var t: float = clampf(_elapsed / maxf(duration_sec, 0.05), 0.0, 1.0)
	_current_radius = lerpf(start_radius, max_radius, 1.0 - pow(1.0 - t, 2.0))

	if not _hit_dealt and target_sam != null and is_instance_valid(target_sam):
		var dist: float = global_position.distance_to(target_sam.global_position)
		if absf(dist - _current_radius) <= ring_thickness * 0.65:
			_hit_dealt = true
			if target_sam.has_method("take_damage"):
				target_sam.call("take_damage", damage, global_position, true)

	queue_redraw()
	if _elapsed >= duration_sec:
		queue_free()


func _draw() -> void:
	var t: float = clampf(_elapsed / maxf(duration_sec, 0.05), 0.0, 1.0)
	var alpha: float = clampf(1.0 - t * 0.85, 0.0, 1.0)
	# Outer glowing amber ring
	draw_arc(Vector2.ZERO, _current_radius, 0.0, TAU, 48, Color(1.0, 0.48, 0.12, alpha * 0.9), 7.0, true)
	# Inner bright hot core ring
	draw_arc(Vector2.ZERO, maxf(4.0, _current_radius - 6.0), 0.0, TAU, 48, Color(1.0, 0.86, 0.36, alpha * 0.75), 3.0, true)
	# Subtle translucent blast fill
	draw_circle(Vector2.ZERO, _current_radius, Color(1.0, 0.42, 0.08, alpha * 0.12))
