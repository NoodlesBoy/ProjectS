class_name KcdEnragedBoss
extends CampaignBossBase

## S25 Enraged KCD (boss_kcd_enraged_sheet.png).
## Non-lethal dual boss alongside NeoS25Boss: NEVER calls queue_free().
## On pacify_and_restore(), halts combat cleanly and transitions to calm restored idle.

signal pacification_threshold_reached()

enum Phase { CHASE, TELEGRAPH_CHARGE, CHARGING, TELEGRAPH_SLAM, RECOVER }

const SPRITE_PATH: String = "res://assets/sprites/boss_kcd_enraged_sheet.png"

var _ai_phase: Phase = Phase.CHASE
var _phase_timer: float = 1.05
var _cycle: int = 0
var _aim_dir: Vector2 = Vector2.RIGHT
var _charge_hit: bool = false
var _slam_center: Vector2 = Vector2.ZERO
var _threshold_emitted: bool = false


func _init() -> void:
	max_hp = 2000.0
	contact_damage = 19.0
	special_damage = 30.0
	projectile_damage = 18.0
	move_speed = 96.0
	collision_radius = 44.0
	_non_lethal = true


func _get_sprite_path() -> String:
	return SPRITE_PATH


func _get_target_visual_px() -> float:
	return 152.0


func _on_boss_setup() -> void:
	_non_lethal = true
	_pacified = false
	_threshold_emitted = false
	_ai_phase = Phase.CHASE
	_phase_timer = 1.05
	_cycle = 0
	_charge_hit = false


func _on_damage_taken() -> void:
	if not _threshold_emitted and hp <= max_hp * 0.60:
		_threshold_emitted = true
		pacification_threshold_reached.emit()


func pacify_and_restore() -> void:
	if _pacified:
		return
	_pacified = true
	velocity = Vector2.ZERO
	_knockback_vel = Vector2.ZERO
	if is_in_group("enemies"):
		remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 0
	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)
	if hitbox_area != null:
		hitbox_area.set_deferred("monitoring", false)
		hitbox_area.set_deferred("monitorable", false)
	_set_frame(0)
	if sprite != null:
		sprite.modulate = Color(0.86, 0.96, 1.0, 1.0)
	if fallback_visual != null:
		fallback_visual.modulate = Color(0.86, 0.96, 1.0, 1.0)
	queue_redraw()


func _process_pacified(_delta: float) -> void:
	if target_sam != null and is_instance_valid(target_sam):
		var dx: float = target_sam.global_position.x - global_position.x
		if absf(dx) > 8.0:
			_update_facing(Vector2(dx, 0.0))


func _process_boss_ai(delta: float) -> void:
	var to_sam: Vector2 = target_sam.global_position - global_position
	var dist: float = to_sam.length()
	var dir: Vector2 = to_sam / dist if dist > 0.5 else Vector2.RIGHT

	match _ai_phase:
		Phase.CHASE:
			velocity = dir * move_speed + _knockback_vel
			_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 900.0 * delta)
			move_and_slide()
			_clamp_inside_arena()
			_update_facing(dir)
			_update_walk_anim(delta, 6.0)
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_aim_dir = dir
				if _cycle % 2 == 0:
					_ai_phase = Phase.TELEGRAPH_CHARGE
					_phase_timer = 0.56
				else:
					_ai_phase = Phase.TELEGRAPH_SLAM
					_slam_center = target_sam.global_position
					_phase_timer = 0.60
				_cycle += 1
				queue_redraw()
		Phase.TELEGRAPH_CHARGE:
			velocity = Vector2.ZERO
			_set_frame(4)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				_ai_phase = Phase.CHARGING
				_phase_timer = 0.45
				_charge_hit = false
				_play_sfx_safe("neo_dash")
		Phase.CHARGING:
			velocity = _aim_dir * 450.0
			move_and_slide()
			_clamp_inside_arena()
			_set_frame(5)
			if not _charge_hit and global_position.distance_to(target_sam.global_position) <= collision_radius + 24.0:
				_charge_hit = true
				_deal_boss_damage_to_sam(special_damage)
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_ai_phase = Phase.RECOVER
				_phase_timer = 0.62
				queue_redraw()
		Phase.TELEGRAPH_SLAM:
			velocity = Vector2.ZERO
			_set_frame(6)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				global_position = _slam_center
				_clamp_inside_arena()
				if global_position.distance_to(target_sam.global_position) <= 130.0:
					_deal_boss_damage_to_sam(special_damage)
				_play_sfx_safe("crowbar_hit")
				_ai_phase = Phase.RECOVER
				_phase_timer = 0.68
				queue_redraw()
		Phase.RECOVER:
			velocity = Vector2.ZERO
			_set_frame(0)
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_ai_phase = Phase.CHASE
				_phase_timer = 0.90
				queue_redraw()


func _draw() -> void:
	if not is_alive():
		return
	match _ai_phase:
		Phase.TELEGRAPH_CHARGE:
			draw_line(Vector2.ZERO, _aim_dir * 260.0, Color(1.0, 0.34, 0.16, 0.72), 14.0, true)
		Phase.TELEGRAPH_SLAM:
			var lp: Vector2 = to_local(_slam_center)
			draw_circle(lp, 130.0, Color(1.0, 0.36, 0.14, 0.24))
			draw_arc(lp, 130.0, 0.0, TAU, 32, Color(1.0, 0.56, 0.18, 0.92), 4.0, true)
