class_name Iphone18ProMaxBoss
extends CampaignBossBase

## S27 Grand Finale Boss: iPhone Duo / iPhone 18 Pro Max (boss_iphone_18_pro_max_sheet.png).
## Multi-phase finale:
## Phase 1 (> 66% HP): Dynamic Island Laser Sweep & Camera Barrage
## Phase 2 (<= 66% HP): Duo Split Illusions + Crossfire Dash
## Phase 3 (<= 33% HP): Titanium Overdrive Spiral & Rapid Slam

enum Phase {
	CHASE,
	TELEGRAPH_LASER_SWEEP,
	LASER_SWEEP,
	TELEGRAPH_CAMERA_BARRAGE,
	TELEGRAPH_DUO_DASH,
	DUO_DASH,
	TELEGRAPH_SLAM,
	RECOVER
}

const SPRITE_PATH: String = "res://assets/sprites/boss_iphone_18_pro_max_sheet.png"

var _ai_phase: Phase = Phase.CHASE
var _phase_timer: float = 0.85
var _cycle: int = 0
var _aim_dir: Vector2 = Vector2.RIGHT
var _sweep_angle: float = 0.0
var _sweep_hit_cd: float = 0.0
var _dash_hit: bool = false
var _slam_center: Vector2 = Vector2.ZERO
var _illusions: Array[Dictionary] = []


func _init() -> void:
	max_hp = 3600.0
	contact_damage = 22.0
	special_damage = 34.0
	projectile_damage = 22.0
	move_speed = 118.0
	collision_radius = 52.0


func _get_sprite_path() -> String:
	return SPRITE_PATH


func _get_target_visual_px() -> float:
	return 172.0


func _on_boss_setup() -> void:
	_ai_phase = Phase.CHASE
	_phase_timer = 0.85
	_cycle = 0
	_current_phase = 1
	_sweep_hit_cd = 0.0
	_dash_hit = false
	_illusions.clear()


func _on_damage_taken() -> void:
	var ratio: float = hp / maxf(1.0, max_hp)
	var next_p: int = 3 if ratio <= 0.33 else (2 if ratio <= 0.66 else 1)
	if next_p > _current_phase:
		_current_phase = next_p
		phase_changed.emit(_current_phase)
		if _current_phase >= 2:
			_spawn_duo_illusions()


func _spawn_duo_illusions() -> void:
	_illusions.clear()
	for i: int in range(2):
		var ang: float = PI * float(i)
		_illusions.append({
			"offset": Vector2(cos(ang), sin(ang)) * 140.0,
			"ang": ang,
			"fire_cd": 0.9 + float(i) * 0.45
		})


func _process_boss_ai(delta: float) -> void:
	if _sweep_hit_cd > 0.0:
		_sweep_hit_cd -= delta
	_update_illusions(delta)

	var to_sam: Vector2 = target_sam.global_position - global_position
	var dist: float = to_sam.length()
	var dir: Vector2 = to_sam / dist if dist > 0.5 else Vector2.RIGHT
	var cadence_mult: float = 0.74 if _current_phase == 3 else (0.86 if _current_phase == 2 else 1.0)

	match _ai_phase:
		Phase.CHASE:
			velocity = dir * (move_speed * (1.22 if _current_phase >= 2 else 1.0)) + _knockback_vel
			_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 900.0 * delta)
			move_and_slide()
			_clamp_inside_arena()
			_update_facing(dir)
			_update_walk_anim(delta, 7.5)
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_aim_dir = dir
				var slot: int = _cycle % 4
				_cycle += 1
				if slot == 0:
					_ai_phase = Phase.TELEGRAPH_LASER_SWEEP
					_sweep_angle = dir.angle() - 0.85
					_phase_timer = 0.50 * cadence_mult
				elif slot == 1:
					_ai_phase = Phase.TELEGRAPH_CAMERA_BARRAGE
					_phase_timer = 0.46 * cadence_mult
				elif slot == 2 and _current_phase >= 2:
					_ai_phase = Phase.TELEGRAPH_DUO_DASH
					_phase_timer = 0.44 * cadence_mult
				else:
					_ai_phase = Phase.TELEGRAPH_SLAM
					_slam_center = target_sam.global_position
					_phase_timer = 0.52 * cadence_mult
				queue_redraw()

		Phase.TELEGRAPH_LASER_SWEEP:
			velocity = Vector2.ZERO
			_set_frame(4)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				_ai_phase = Phase.LASER_SWEEP
				_phase_timer = 0.85
				_play_sfx_safe("electric_cleave")

		Phase.LASER_SWEEP:
			velocity = Vector2.ZERO
			_set_frame(5)
			_sweep_angle += delta * (2.5 if _current_phase == 3 else 2.0)
			var beam_dir := Vector2(cos(_sweep_angle), sin(_sweep_angle))
			var proj: float = (target_sam.global_position - global_position).dot(beam_dir)
			var perp: float = absf((target_sam.global_position - global_position).cross(beam_dir))
			if _sweep_hit_cd <= 0.0 and proj >= 0.0 and proj <= 380.0 and perp <= 28.0:
				_sweep_hit_cd = 0.32
				_deal_boss_damage_to_sam(special_damage)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				_ai_phase = Phase.RECOVER
				_phase_timer = 0.52 * cadence_mult
				queue_redraw()

		Phase.TELEGRAPH_CAMERA_BARRAGE:
			velocity = Vector2.ZERO
			_set_frame(6)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				var shots: int = 14 if _current_phase == 3 else (10 if _current_phase == 2 else 7)
				for i: int in range(shots):
					var p_dir: Vector2 = Vector2.RIGHT.rotated(TAU * float(i) / float(shots)) if _current_phase >= 2 else _aim_dir.rotated(deg_to_rad(-36.0 + float(i) * 12.0))
					_spawn_boss_projectile(global_position + p_dir * (collision_radius + 8.0), p_dir, projectile_damage, 315.0)
				_play_sfx_safe("enemy_shoot")
				_ai_phase = Phase.RECOVER
				_phase_timer = 0.50 * cadence_mult
				queue_redraw()

		Phase.TELEGRAPH_DUO_DASH:
			velocity = Vector2.ZERO
			_set_frame(7)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				_ai_phase = Phase.DUO_DASH
				_phase_timer = 0.35
				_dash_hit = false
				_play_sfx_safe("neo_dash")

		Phase.DUO_DASH:
			velocity = _aim_dir * 580.0
			move_and_slide()
			_clamp_inside_arena()
			_set_frame(7)
			if not _dash_hit and global_position.distance_to(target_sam.global_position) <= collision_radius + 26.0:
				_dash_hit = true
				_deal_boss_damage_to_sam(special_damage)
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_ai_phase = Phase.RECOVER
				_phase_timer = 0.48 * cadence_mult
				queue_redraw()

		Phase.TELEGRAPH_SLAM:
			velocity = Vector2.ZERO
			_set_frame(6)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				global_position = _slam_center
				_clamp_inside_arena()
				if global_position.distance_to(target_sam.global_position) <= 145.0:
					_deal_boss_damage_to_sam(special_damage)
				if _current_phase == 3:
					for i: int in range(8):
						var p_dir := Vector2.RIGHT.rotated(TAU * float(i) / 8.0)
						_spawn_boss_projectile(global_position + p_dir * 32.0, p_dir, projectile_damage, 295.0)
				_play_sfx_safe("crowbar_hit")
				_ai_phase = Phase.RECOVER
				_phase_timer = 0.56 * cadence_mult
				queue_redraw()

		Phase.RECOVER:
			velocity = Vector2.ZERO
			_set_frame(0)
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_ai_phase = Phase.CHASE
				_phase_timer = 0.72 * cadence_mult
				queue_redraw()


func _update_illusions(delta: float) -> void:
	if _illusions.is_empty() or not is_alive():
		return
	for ill: Dictionary in _illusions:
		var ang: float = float(ill["ang"]) + delta * 1.15
		ill["ang"] = ang
		var offset := Vector2(cos(ang), sin(ang)) * 140.0
		ill["offset"] = offset
		var fcd: float = float(ill["fire_cd"]) - delta
		if fcd <= 0.0:
			ill["fire_cd"] = 1.6 if _current_phase == 2 else 1.15
			var origin: Vector2 = global_position + offset
			var d: Vector2 = (target_sam.global_position - origin).normalized()
			if d.length_squared() > 0.001:
				_spawn_boss_projectile(origin, d, projectile_damage * 0.75, 270.0)
		else:
			ill["fire_cd"] = fcd
	queue_redraw()


func _draw() -> void:
	if not is_alive():
		return
	for ill: Dictionary in _illusions:
		var pos: Vector2 = ill["offset"] as Vector2
		draw_circle(pos, 26.0, Color(0.55, 0.25, 1.0, 0.22))
		draw_arc(pos, 26.0, 0.0, TAU, 20, Color(0.32, 0.92, 1.0, 0.72), 2.5, true)

	match _ai_phase:
		Phase.TELEGRAPH_LASER_SWEEP:
			var d := Vector2(cos(_sweep_angle), sin(_sweep_angle))
			draw_line(Vector2.ZERO, d * 380.0, Color(1.0, 0.28, 0.42, 0.55), 10.0, true)
		Phase.LASER_SWEEP:
			var d := Vector2(cos(_sweep_angle), sin(_sweep_angle))
			draw_line(Vector2.ZERO, d * 380.0, Color(1.0, 0.16, 0.36, 0.95), 16.0, true)
			draw_line(Vector2.ZERO, d * 380.0, Color(1.0, 0.96, 0.90, 0.98), 4.5, true)
		Phase.TELEGRAPH_CAMERA_BARRAGE:
			draw_arc(Vector2.ZERO, 88.0, 0.0, TAU, 28, Color(0.35, 0.92, 1.0, 0.85), 3.5, true)
		Phase.TELEGRAPH_DUO_DASH:
			draw_line(Vector2.ZERO, _aim_dir * 320.0, Color(0.82, 0.32, 1.0, 0.72), 14.0, true)
		Phase.TELEGRAPH_SLAM:
			var lp: Vector2 = to_local(_slam_center)
			draw_circle(lp, 145.0, Color(1.0, 0.35, 0.22, 0.22))
			draw_arc(lp, 145.0, 0.0, TAU, 36, Color(1.0, 0.65, 0.28, 0.92), 4.0, true)
