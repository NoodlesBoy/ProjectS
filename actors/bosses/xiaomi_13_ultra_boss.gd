class_name Xiaomi13UltraBoss
extends CampaignBossBase

## S22 Marina Rooftop Mini-Boss: Xiaomi 13 Ultra (boss_xiaomi_13_ultra_sheet.png).
## Leica camera-module boss: Camera-flash radial burst, rotating lens laser sweep, and heavy slam.

enum Phase { CHASE, TELEGRAPH_FLASH, TELEGRAPH_SWEEP, SWEEP_FIRE, TELEGRAPH_SLAM, RECOVER }

const SPRITE_PATH: String = "res://assets/sprites/boss_xiaomi_13_ultra_sheet.png"

var _ai_phase: Phase = Phase.CHASE
var _phase_timer: float = 0.95
var _cycle: int = 0
var _aim_dir: Vector2 = Vector2.RIGHT
var _sweep_angle: float = 0.0
var _sweep_hit_cd: float = 0.0
var _slam_center: Vector2 = Vector2.ZERO


func _init() -> void:
	max_hp = 1650.0
	contact_damage = 17.0
	special_damage = 27.0
	projectile_damage = 18.0
	move_speed = 104.0
	collision_radius = 44.0


func _get_sprite_path() -> String:
	return SPRITE_PATH


func _get_target_visual_px() -> float:
	return 154.0


func _on_boss_setup() -> void:
	_ai_phase = Phase.CHASE
	_phase_timer = 0.95
	_cycle = 0
	_sweep_hit_cd = 0.0


func _process_boss_ai(delta: float) -> void:
	if _sweep_hit_cd > 0.0:
		_sweep_hit_cd -= delta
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
			_update_walk_anim(delta)
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_aim_dir = dir
				var slot: int = _cycle % 3
				_cycle += 1
				if slot == 0:
					_ai_phase = Phase.TELEGRAPH_FLASH
					_phase_timer = 0.50
				elif slot == 1:
					_ai_phase = Phase.TELEGRAPH_SWEEP
					_sweep_angle = dir.angle() - 0.75
					_phase_timer = 0.55
				else:
					_ai_phase = Phase.TELEGRAPH_SLAM
					_slam_center = target_sam.global_position
					_phase_timer = 0.55
				queue_redraw()
		Phase.TELEGRAPH_FLASH:
			velocity = Vector2.ZERO
			_set_frame(4)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				# Camera flash radial ring + stun shockwave
				if global_position.distance_to(target_sam.global_position) <= 155.0:
					_deal_boss_damage_to_sam(special_damage)
				for i: int in range(10):
					var p_dir := Vector2.RIGHT.rotated(TAU * float(i) / 10.0)
					_spawn_boss_projectile(global_position + p_dir * 28.0, p_dir, projectile_damage, 290.0)
				_play_sfx_safe("electric_cleave")
				_ai_phase = Phase.RECOVER
				_phase_timer = 0.55
				queue_redraw()
		Phase.TELEGRAPH_SWEEP:
			velocity = Vector2.ZERO
			_set_frame(6)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				_ai_phase = Phase.SWEEP_FIRE
				_phase_timer = 0.75
				_play_sfx_safe("neo_dash")
		Phase.SWEEP_FIRE:
			velocity = Vector2.ZERO
			_set_frame(7)
			_sweep_angle += delta * 2.1
			var beam_dir := Vector2(cos(_sweep_angle), sin(_sweep_angle))
			var proj: float = (target_sam.global_position - global_position).dot(beam_dir)
			var perp: float = absf((target_sam.global_position - global_position).cross(beam_dir))
			if _sweep_hit_cd <= 0.0 and proj >= 0.0 and proj <= 320.0 and perp <= 26.0:
				_sweep_hit_cd = 0.35
				_deal_boss_damage_to_sam(special_damage * 0.85)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				_ai_phase = Phase.RECOVER
				_phase_timer = 0.58
				queue_redraw()
		Phase.TELEGRAPH_SLAM:
			velocity = Vector2.ZERO
			_set_frame(5)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				global_position = _slam_center
				_clamp_inside_arena()
				if global_position.distance_to(target_sam.global_position) <= 122.0:
					_deal_boss_damage_to_sam(special_damage)
				_play_sfx_safe("crowbar_hit")
				_ai_phase = Phase.RECOVER
				_phase_timer = 0.62
				queue_redraw()
		Phase.RECOVER:
			velocity = Vector2.ZERO
			_set_frame(0)
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_ai_phase = Phase.CHASE
				_phase_timer = 0.85
				queue_redraw()


func _draw() -> void:
	if not is_alive():
		return
	match _ai_phase:
		Phase.TELEGRAPH_FLASH:
			draw_circle(Vector2.ZERO, 155.0, Color(1.0, 0.96, 0.62, 0.16))
			draw_arc(Vector2.ZERO, 155.0, 0.0, TAU, 36, Color(1.0, 0.92, 0.35, 0.90), 3.5, true)
		Phase.TELEGRAPH_SWEEP:
			var d := Vector2(cos(_sweep_angle), sin(_sweep_angle))
			draw_line(Vector2.ZERO, d * 320.0, Color(1.0, 0.32, 0.42, 0.55), 8.0, true)
		Phase.SWEEP_FIRE:
			var d := Vector2(cos(_sweep_angle), sin(_sweep_angle))
			draw_line(Vector2.ZERO, d * 320.0, Color(1.0, 0.22, 0.34, 0.95), 14.0, true)
			draw_line(Vector2.ZERO, d * 320.0, Color(1.0, 0.95, 0.88, 0.98), 4.0, true)
		Phase.TELEGRAPH_SLAM:
			var lp: Vector2 = to_local(_slam_center)
			draw_circle(lp, 122.0, Color(1.0, 0.42, 0.22, 0.22))
			draw_arc(lp, 122.0, 0.0, TAU, 32, Color(1.0, 0.68, 0.28, 0.90), 3.5, true)
