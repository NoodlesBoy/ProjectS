class_name Iphone15Boss
extends CampaignBossBase

## S23 Ben Thanh Night Boss: iPhone 15 (boss_iphone_15_sheet.png).
## Titanium slam, USB-C dual beam bursts, and Dynamic Island pulse waves.

enum Phase { CHASE, TELEGRAPH_SLAM, TELEGRAPH_BEAMS, TELEGRAPH_PULSE, RECOVER }

const SPRITE_PATH: String = "res://assets/sprites/boss_iphone_15_sheet.png"

var _ai_phase: Phase = Phase.CHASE
var _phase_timer: float = 0.9
var _cycle: int = 0
var _aim_dir: Vector2 = Vector2.RIGHT
var _slam_center: Vector2 = Vector2.ZERO


func _init() -> void:
	max_hp = 1950.0
	contact_damage = 18.0
	special_damage = 30.0
	projectile_damage = 20.0
	move_speed = 112.0
	collision_radius = 44.0


func _get_sprite_path() -> String:
	return SPRITE_PATH


func _get_target_visual_px() -> float:
	return 154.0


func _on_boss_setup() -> void:
	_ai_phase = Phase.CHASE
	_phase_timer = 0.9
	_cycle = 0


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
			_update_walk_anim(delta)
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_aim_dir = dir
				var slot: int = _cycle % 3
				_cycle += 1
				if slot == 0:
					_ai_phase = Phase.TELEGRAPH_BEAMS
					_phase_timer = 0.45
				elif slot == 1:
					_ai_phase = Phase.TELEGRAPH_SLAM
					_slam_center = target_sam.global_position
					_phase_timer = 0.54
				else:
					_ai_phase = Phase.TELEGRAPH_PULSE
					_phase_timer = 0.50
				queue_redraw()
		Phase.TELEGRAPH_BEAMS:
			velocity = Vector2.ZERO
			_set_frame(4)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				# Dual USB-C beam bursts
				var perp := Vector2(-_aim_dir.y, _aim_dir.x) * 20.0
				for sign_v: float in [-1.0, 1.0]:
					for deg: float in [-12.0, 0.0, 12.0]:
						var d: Vector2 = _aim_dir.rotated(deg_to_rad(deg))
						_spawn_boss_projectile(global_position + perp * sign_v + d * 24.0, d, projectile_damage, 330.0)
				_play_sfx_safe("enemy_shoot")
				_ai_phase = Phase.RECOVER
				_phase_timer = 0.52
				queue_redraw()
		Phase.TELEGRAPH_SLAM:
			velocity = Vector2.ZERO
			_set_frame(5)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				global_position = _slam_center
				_clamp_inside_arena()
				if global_position.distance_to(target_sam.global_position) <= 130.0:
					_deal_boss_damage_to_sam(special_damage)
				_play_sfx_safe("crowbar_hit")
				_ai_phase = Phase.RECOVER
				_phase_timer = 0.60
				queue_redraw()
		Phase.TELEGRAPH_PULSE:
			velocity = Vector2.ZERO
			_set_frame(6)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				for i: int in range(12):
					var d := Vector2.RIGHT.rotated(TAU * float(i) / 12.0)
					_spawn_boss_projectile(global_position + d * 26.0, d, projectile_damage * 0.9, 285.0)
				_play_sfx_safe("electric_cleave")
				_ai_phase = Phase.RECOVER
				_phase_timer = 0.58
				queue_redraw()
		Phase.RECOVER:
			velocity = Vector2.ZERO
			_set_frame(0)
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_ai_phase = Phase.CHASE
				_phase_timer = 0.78
				queue_redraw()


func _draw() -> void:
	if not is_alive():
		return
	match _ai_phase:
		Phase.TELEGRAPH_BEAMS:
			var perp := Vector2(-_aim_dir.y, _aim_dir.x) * 20.0
			draw_line(perp, perp + _aim_dir * 260.0, Color(0.32, 0.92, 1.0, 0.78), 4.0, true)
			draw_line(-perp, -perp + _aim_dir * 260.0, Color(0.32, 0.92, 1.0, 0.78), 4.0, true)
		Phase.TELEGRAPH_SLAM:
			var lp: Vector2 = to_local(_slam_center)
			draw_circle(lp, 130.0, Color(1.0, 0.45, 0.22, 0.22))
			draw_arc(lp, 130.0, 0.0, TAU, 32, Color(1.0, 0.72, 0.28, 0.90), 3.5, true)
		Phase.TELEGRAPH_PULSE:
			draw_arc(Vector2.ZERO, 96.0, 0.0, TAU, 28, Color(0.35, 0.88, 1.0, 0.85), 3.5, true)
