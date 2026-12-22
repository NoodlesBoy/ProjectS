class_name HealthPickup
extends Node2D

## Collectible healing drop spawned from breakable map objects.
## Rendered as a glowing translucent green cross; heals 8% of Sam's max HP on pickup.

signal collected(heal_amount: float)

const HEAL_MAX_HP_RATIO: float = 0.08
const COLLECT_RADIUS_PX: float = 24.0
const MIN_MAGNET_RADIUS_PX: float = 84.0
const MAGNET_SPEED: float = 340.0

var target_sam: Node2D = null
var _collected: bool = false
var _magnetized: bool = false
var _pop_vel: Vector2 = Vector2.ZERO
var _bob_phase: float = 0.0


func setup(spawn_pos: Vector2, p_target_sam: Node2D, scatter_vel: Vector2 = Vector2.ZERO) -> void:
	global_position = spawn_pos
	target_sam = p_target_sam
	_pop_vel = scatter_vel
	_bob_phase = randf_range(0.0, TAU)
	_collected = false
	_magnetized = false
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _collected:
		return

	_bob_phase += delta * 5.0

	if _pop_vel.length_squared() > 4.0:
		global_position += _pop_vel * delta
		_pop_vel = _pop_vel.move_toward(Vector2.ZERO, 420.0 * delta)

	if target_sam != null and is_instance_valid(target_sam) and not bool(target_sam.get("is_dead")):
		var to_sam: Vector2 = target_sam.global_position - global_position
		var dist: float = to_sam.length()
		var magnet_r: float = MIN_MAGNET_RADIUS_PX
		var rs_var: Variant = target_sam.get("run_state")
		if rs_var is RunState:
			var stats: Dictionary = (rs_var as RunState).get_computed_stats()
			magnet_r = maxf(MIN_MAGNET_RADIUS_PX, float(stats.get("pickup_radius", 72.0)))

		if dist <= COLLECT_RADIUS_PX:
			_collect()
			return
		elif _magnetized or dist <= magnet_r:
			_magnetized = true
			if dist > 0.5:
				global_position += (to_sam / dist) * MAGNET_SPEED * delta

	queue_redraw()


func _collect() -> void:
	if _collected:
		return
	_collected = true

	var heal_amount: float = 0.0
	if target_sam != null and is_instance_valid(target_sam):
		var rs_var: Variant = target_sam.get("run_state")
		if rs_var is RunState:
			var rs := rs_var as RunState
			heal_amount = rs.max_hp * HEAL_MAX_HP_RATIO
			rs.hp = minf(rs.max_hp, rs.hp + heal_amount)

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_sfx"):
		audio.call("play_sfx", "xp_pickup", 0.0)

	collected.emit(heal_amount)
	queue_free()


func _draw() -> void:
	var bob_y: float = sin(_bob_phase) * 2.5
	var pulse: float = 0.85 + 0.15 * sin(_bob_phase * 1.4)
	var center := Vector2(0.0, bob_y)

	# Soft translucent emerald aura
	draw_circle(center, 13.0 * pulse, Color(0.16, 0.92, 0.44, 0.18))
	draw_circle(center, 9.0 * pulse, Color(0.24, 0.98, 0.52, 0.24))

	# Transparent green medical cross (+)
	var arm_len: float = 8.5
	var arm_thick: float = 4.2
	var cross_col := Color(0.18, 0.96, 0.46, 0.72)
	var border_col := Color(0.72, 1.0, 0.82, 0.62)

	var v_rect := Rect2(center - Vector2(arm_thick * 0.5, arm_len), Vector2(arm_thick, arm_len * 2.0))
	var h_rect := Rect2(center - Vector2(arm_len, arm_thick * 0.5), Vector2(arm_len * 2.0, arm_thick))
	draw_rect(v_rect, cross_col, true)
	draw_rect(h_rect, cross_col, true)

	# Inner translucent highlight core
	var inner_v := Rect2(center - Vector2(arm_thick * 0.24, arm_len - 2.0), Vector2(arm_thick * 0.48, (arm_len - 2.0) * 2.0))
	var inner_h := Rect2(center - Vector2(arm_len - 2.0, arm_thick * 0.24), Vector2((arm_len - 2.0) * 2.0, arm_thick * 0.48))
	draw_rect(inner_v, border_col, true)
	draw_rect(inner_h, border_col, true)
