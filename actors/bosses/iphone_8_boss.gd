class_name Iphone8Boss
extends CampaignBossBase

## S8 Cave Boss: iPhone 8 (boss_iphone_8_sheet.png).
## Glass-chassis sentinel: Home-button shockwave slam, Glass-shatter fan burst, and Dash charge.

enum Phase { CHASE, TELEGRAPH_DASH, DASHING, TELEGRAPH_BURST, TELEGRAPH_SLAM, RECOVER }

const SPRITE_PATH: String = "res://assets/sprites/boss_iphone_8_sheet.png"

var _ai_phase: Phase = Phase.CHASE
var _phase_timer: float = 1.0
var _cycle: int = 0
var _aim_dir: Vector2 = Vector2.RIGHT
var _dash_hit: bool = false
var _slam_center: Vector2 = Vector2.ZERO


func _init() -> void:
	max_hp = 920.0
	contact_damage = 14.0
	special_damage = 22.0
	projectile_damage = 15.0
	move_speed = 98.0
	collision_radius = 40.0


func _get_sprite_path() -> String:
	return SPRITE_PATH


func _get_target_visual_px() -> float:
	return 144.0


func _on_boss_setup() -> void:
	_ai_phase = Phase.CHASE
	_phase_timer = 1.0
	_cycle = 0
	_dash_hit = false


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
					_ai_phase = Phase.TELEGRAPH_DASH
					_phase_timer = 0.52
				elif slot == 1:
					_ai_phase = Phase.TELEGRAPH_BURST
					_phase_timer = 0.48
				else:
					_ai_phase = Phase.TELEGRAPH_SLAM
					_slam_center = target_sam.global_position
					_phase_timer = 0.62
				queue_redraw()
		Phase.TELEGRAPH_DASH:
			velocity = Vector2.ZERO
			_set_frame(4)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				_ai_phase = Phase.DASHING
				_phase_timer = 0.36
				_dash_hit = false
				_play_sfx_safe("neo_dash")
		Phase.DASHING:
			velocity = _aim_dir * 460.0
			move_and_slide()
			_clamp_inside_arena()
			_set_frame(5)
			if not _dash_hit and global_position.distance_to(target_sam.global_position) <= collision_radius + 22.0:
				_dash_hit = true
				_deal_boss_damage_to_sam(special_damage)
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_ai_phase = Phase.RECOVER
				_phase_timer = 0.60
				queue_redraw()
		Phase.TELEGRAPH_BURST:
			velocity = Vector2.ZERO
			_set_frame(6)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				for deg: float in [-28.0, -14.0, 0.0, 14.0, 28.0]:
					var p_dir: Vector2 = _aim_dir.rotated(deg_to_rad(deg))
					_spawn_boss_projectile(global_position + p_dir * (collision_radius + 8.0), p_dir, projectile_damage, 275.0)
				_play_sfx_safe("enemy_shoot")
				_ai_phase = Phase.RECOVER
				_phase_timer = 0.58
				queue_redraw()
		Phase.TELEGRAPH_SLAM:
			velocity = Vector2.ZERO
			_set_frame(7)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				global_position = _slam_center
				_clamp_inside_arena()
				if global_position.distance_to(target_sam.global_position) <= 108.0:
					_deal_boss_damage_to_sam(special_damage)
				for i: int in range(6):
					var p_dir := Vector2.RIGHT.rotated(TAU * float(i) / 6.0)
					_spawn_boss_projectile(global_position + p_dir * 26.0, p_dir, projectile_damage * 0.85, 240.0)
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
				_phase_timer = 0.95
				queue_redraw()


func _draw() -> void:
	if not is_alive():
		return
	match _ai_phase:
		Phase.TELEGRAPH_DASH:
			draw_line(Vector2.ZERO, _aim_dir * 260.0, Color(1.0, 0.42, 0.24, 0.65), 10.0, true)
		Phase.TELEGRAPH_BURST:
			for deg: float in [-28.0, 0.0, 28.0]:
				draw_line(Vector2.ZERO, _aim_dir.rotated(deg_to_rad(deg)) * 160.0, Color(0.92, 0.78, 0.42, 0.72), 3.0, true)
		Phase.TELEGRAPH_SLAM:
			var lp: Vector2 = to_local(_slam_center)
			draw_circle(lp, 108.0, Color(1.0, 0.48, 0.22, 0.22))
			draw_arc(lp, 108.0, 0.0, TAU, 32, Color(1.0, 0.72, 0.32, 0.90), 3.5, true)
